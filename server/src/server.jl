module Server

using HTTP
using Oxygen
using JSON
using Dates
import TOML
import RocksDB.RocksFS
# The two base libraries, module-only: every name this file takes from them is written
# `SimilaritySearch.X`/`TextSearch.X`, for the same reason `SSE` is qualified below -- a
# reader can see which package owns a type without knowing what 153 and 149 exported names
# happen to contain, and it is what caught `BeamSearch`/`SearchGraph` being imported *from
# TextSearch* when both are SimilaritySearch's own, re-exported there only by accident of
# TextSearch's own `using`.
import SimilaritySearch
import TextSearch
import CodecZlib
using ..Schema
using ..Project
using ..IndexEngine
using ..Jobs
using ..Executors
using ..Persistence
using ..Telemetry
using ..DatasetTree

# The engine's *public* surface, qualified rather than `using`-ed: `search`, `index!` and
# `append_items!` are exported by SimilaritySearch too, and a bare import would make every
# one of them ambiguous here. Qualifying also keeps the boundary visible -- everything this
# module calls through `SSE.` is API the engine promises, while the `..IndexEngine`/`..Project`
# imports above are internals it still reaches for (see PLAN.md, "The Users of the Engine"; that list
# should only ever shrink).
import SimilaritySearchEngine as SSE
using SparseArrays: SparseArrays

export run_server, AppState, reload_datasets!, parse_index_kind, dataset_spec, parse_distance, start_follower_task!
export load_plugins!, PluginLoadError

const JSON_HEADERS = ["Content-Type" => "application/json"]

json_response(status::Int, body; extra_headers=[]) = HTTP.Response(status, vcat(JSON_HEADERS, extra_headers), JSON.json(body))

"""
`id` values are interpolated directly into filesystem paths (dataset directories,
descriptor sidecar files) — CHANGELOG.md §4.6 flags exactly this class of risk. Whitelist
before it ever touches a path.
"""
const DATASET_ID_PATTERN = r"^[A-Za-z0-9_-]{1,128}$"
valid_project_id(id::AbstractString) = occursin(DATASET_ID_PATTERN, id)

"""
    BEAMSEARCH_SAFETY_MULTIPLIER

The §3 Core execution barrier's safety multiplier: a per-request `beamsearch_overrides`
(§3/§7) may not exceed this factor times the index's own calibrated baseline (or
`IndexEngine.DEFAULT_BEAMSEARCH` if `calibrate!`/`POST .../calibrate` was never called) —
anchored to a real, per-index baseline rather than the arbitrary global constants
(`bsize<=20`, `Δ<1.7`) CHANGELOG.md's own §3 warning flags as unjustified.
"""
const BEAMSEARCH_SAFETY_MULTIPLIER = 3.0

"""
    _resolve_beamsearch_override(engine, overrides) -> (bs_or_nothing, warn_or_errmsg)

Validates a caller-supplied `beamsearch_overrides` dict against `BEAMSEARCH_SAFETY_MULTIPLIER`
times the index's current baseline (CHANGELOG.md §3). Unspecified fields default to the
baseline's own value, so a caller only needs to name the field(s) it actually wants to
raise. Returns:
- `(bs::BeamSearch, exceeds_baseline::Bool)` on success — `exceeds_baseline` is `true`
  when the (still-allowed, sub-cap) override asks for more than the baseline itself, the
  signal `handle_search` uses to attach a `WARN`/response-header (CHANGELOG.md §3's "log a WARN
  event and return an HTTP warning header" for elevated-but-allowed parameters).
- `(nothing, error_message::String)` if the override exceeds the hard safety cap, or if
  `engine`'s index has no `BeamSearch` to override at all (text/exact indices).
"""
function _resolve_beamsearch_override(engine::AbstractSearchEngine, overrides::AbstractDict)
    baseline = IndexEngine.current_beamsearch(engine)
    baseline === nothing && return (nothing, "beamsearch_overrides only applies to a searchgraph (approximate dense) index")

    bsize = Int32(get(overrides, "bsize", baseline.bsize))
    delta = Float32(get(overrides, "delta", baseline.Δ))
    maxvisits = Int64(get(overrides, "maxvisits", baseline.maxvisits))

    cap_bsize = baseline.bsize * BEAMSEARCH_SAFETY_MULTIPLIER
    cap_delta = baseline.Δ * BEAMSEARCH_SAFETY_MULTIPLIER
    cap_maxvisits = baseline.maxvisits * BEAMSEARCH_SAFETY_MULTIPLIER

    if bsize > cap_bsize || delta > cap_delta || maxvisits > cap_maxvisits
        return (nothing, "beamsearch_overrides exceed the $(BEAMSEARCH_SAFETY_MULTIPLIER)x safety multiplier over the calibrated baseline " *
            "(bsize<=$(round(Int, cap_bsize)), delta<=$(round(cap_delta, digits=3)), maxvisits<=$(round(Int, cap_maxvisits)))")
    end

    exceeds_baseline = bsize > baseline.bsize || delta > baseline.Δ || maxvisits > baseline.maxvisits
    return (SimilaritySearch.BeamSearch(bsize=bsize, Δ=delta, maxvisits=maxvisits), exceeds_baseline)
end

"""
    _parse_offset_limit(params, total) -> (offset, limit)

Plain, stateless `offset`/`limit` pagination (CHANGELOG.md §5.4) for listing endpoints cheap
enough to recompute per request (`GET /api/v1/datasets`, `GET /api/v1/jobs`). A search has
no pagination: it answers its `k` results in one response (CHANGELOG.md §5.16). `offset` clamps
to `0`; `limit` defaults to `total` (i.e. "no limit") when absent or unparseable.
"""
function _parse_offset_limit(params::AbstractDict, total::Int)
    offset = max(0, something(tryparse(Int, get(params, "offset", "0")), 0))
    limit = something(tryparse(Int, get(params, "limit", string(total))), total)
    return offset, limit
end

"""
    FollowerRegistry

What `serve` keeps about the followers of its datasets, besides the followers themselves, which
their leader handles hold: the last error of each follower that could not be opened or
processed, by canonical name; the time of its last processing by the periodic task; and how
often that task wakes up (`[followers] check_seconds`).
"""
mutable struct FollowerRegistry
    errors::Dict{String,String}
    last_sync::Dict{String,Float64}
    check_seconds::Float64
    lock::ReentrantLock
end
FollowerRegistry(check_seconds::Real) =
    FollowerRegistry(Dict{String,String}(), Dict{String,Float64}(), Float64(check_seconds), ReentrantLock())

"""
    AppState

Holds the global application state for the server.

# Fields
- `workdir::String`: Root working directory for data and jobs.
- `job_mgr::Any`: Job manager instance.
- `executor::Any`: Job executor backend.
- `datasets::Dict{String, ProjectManager}`: Cache of open datasets.
- `engines::Dict{String, AbstractSearchEngine}`: Cache of open search engines.
- `lock::ReentrantLock`: Thread-safe lock for modifying caches.
"""
struct AppState
    workdir::String
    job_mgr::Any # JobManager
    executor::Any # AbstractJobExecutor
    # One open project per dataset id. This used to be two maps -- a ProjectManager and an
    # AbstractSearchEngine, opened and wired by hand here -- which is how this module ended up
    # depending on the engine's internals and breaking every time they moved. An
    # `SSE.EmbeddedEngine` is the engine's own handle for exactly this pair, and it keeps them
    # consistent (a project opened, its engine restored, its staged backlog intact).
    handles::Dict{String, SSE.EmbeddedEngine}

    lock::ReentrantLock

    # What `/metrics` reports, accumulated as requests are recorded in the operation log.
    metrics::Telemetry.MetricsRegistry

    # How many searches may run at once (CHANGELOG.md §2), and how many are waiting for a slot.
    # See `_with_query_slot`.
    query_slots::Base.Semaphore
    queries_running::Threads.Atomic{Int}
    queries_waiting::Threads.Atomic{Int}

    # How far an operation that runs in this process may spread over threads, as a cap on the
    # batch count of the engine's contexts. See `inprocess_batch_cap`.
    batch_cap::Int

    # The errors and the periodic processing of the followers of the datasets (CHANGELOG.md §5.12).
    followers::FollowerRegistry

    # The `max_k` of each loaded dataset (CHANGELOG.md §5.16), read from its `descriptor.json` when
    # the dataset is created or opened. A dataset that is not here has `DEFAULT_MAX_K`.
    max_k::Dict{String,Int}
end

AppState(workdir, job_mgr, executor, handles, lock,
         query_slots::Int=query_slot_count(Threads.nthreads(), 20, 0),
         batch_cap::Int=inprocess_batch_cap(Threads.nthreads(), 20)) =
    AppState(workdir, job_mgr, executor, handles, lock,
             Telemetry.MetricsRegistry(), Base.Semaphore(query_slots),
             Threads.Atomic{Int}(0), Threads.Atomic{Int}(0), batch_cap, FollowerRegistry(DEFAULT_FOLLOWER_CHECK_SECONDS),
             Dict{String,Int}())

"""
    DEFAULT_MAX_K

The `max_k` of a dataset created without one, and of a dataset whose `descriptor.json` has
none (CHANGELOG.md §5.16). `max_k` is the largest `k` that a search of the dataset can ask for: a
search answers its `k` results in one response. A dataset that needs more sets `max_k` when
it is created (`"max_k"` of `POST /api/v1/datasets`, or `build --max-k`), or changes it with
`POST /api/v1/admin/datasets/{id}/reload` and the body `{"max_k": n}`.
"""
const DEFAULT_MAX_K = 100

"""
    dataset_max_k(app, id) -> Int

The `max_k` of the dataset `id` (CHANGELOG.md §5.16), or [`DEFAULT_MAX_K`](@ref) for a dataset that
the server has not opened.
"""
dataset_max_k(app::AppState, id::AbstractString) = get(app.max_k, String(id), DEFAULT_MAX_K)

# A `max_k` of a request or of a descriptor: a positive integer, or `nothing` when it is not one.
_parse_max_k(v) = v isa Integer && !(v isa Bool) && v >= 1 ? Int(v) : nothing

# The `max_k` that a descriptor holds, or `DEFAULT_MAX_K` for one written before the field existed.
_descriptor_max_k(descriptor::AbstractDict) = something(_parse_max_k(get(descriptor, "max_k", nothing)), DEFAULT_MAX_K)

"""
    check_page_size(data) -> Union{Nothing, HTTP.Response}

The `400` response of a search request with `page_size`, which was removed with the result
cursors on 2026-11-23, or `nothing`. A search route calls it before it checks its other fields
([`check_fields`](@ref)), so that `page_size` keeps the message that says what replaced it.
"""
check_page_size(data::AbstractDict) = haskey(data, "page_size") ?
    engine_error_response(SSE.InvalidOption(:page_size,
        "'page_size' was removed on 2026-11-23: a search answers its k results in one response, " *
        "and the max_k of the dataset limits k")) : nothing

"""
    check_search_k(app, ids, data) -> Union{Nothing, HTTP.Response}

Checks the `k` of a search request against the `max_k` of each dataset in `ids` (CHANGELOG.md
§5.16). Returns `nothing` when the request can run, or the `400` response with the kind
`InvalidOption`: for a `k` that is not a positive integer, for a `k` larger than `max_k`, and for
`page_size`, which was removed with the result cursors on 2026-11-23.
"""
function check_search_k(app::AppState, ids, data::AbstractDict)
    bad = check_page_size(data)
    bad === nothing || return bad
    k = get(data, "k", 10)
    k isa Integer && !(k isa Bool) && k >= 1 ||
        return engine_error_response(SSE.InvalidOption(:k, "'k' must be a positive integer; got $(repr(k))"))
    for id in ids
        m = dataset_max_k(app, id)
        k <= m || return engine_error_response(SSE.InvalidOption(:k,
            "k = $k is larger than max_k = $m of the dataset '$id'. max_k is set when the dataset is created " *
            "(\"max_k\" of POST /api/v1/datasets, or build --max-k), and " *
            "POST /api/v1/admin/datasets/$id/reload with {\"max_k\": n} changes it"))
    end
    return nothing
end

"""
    query_slot_count(total_threads, batch_pct, configured) -> Int

How many searches this server runs at once (CHANGELOG.md §2).

`configured` is `[resources] max_concurrent_queries`, and any positive value is used as
given. Zero derives it from the thread split: the threads not reserved for job execution,
which is what the rest of the machine is for. At least one, so a server with a tiny share
still answers.

The bound exists because unbounded concurrency does not buy throughput and does cost memory.
Past the number of threads, more concurrent searches share the same cores and every one of
them gets slower; and each concurrent search holds a context from the engine's pool, which
grows to the highest concurrency ever reached and does not shrink.
"""
function query_slot_count(total_threads::Int, batch_pct::Real, configured::Int)
    configured > 0 && return configured
    reserved = floor(Int, max(total_threads, 1) * clamp(batch_pct, 0, 100) / 100)
    return max(1, max(total_threads, 1) - reserved)
end

"""
    inprocess_batch_cap(total_threads, batch_pct) -> Int

How far an operation that runs inside this process may spread over threads.

Indexing, calibration and the other batch operations of the engine divide their work with
`SimilaritySearch.@BATCHES`, which dispatches one task per batch and takes the batch count
from `getminbatch`: `8 * Threads.nthreads()` by default, capped by the context's
`maxbatches`. In a job that number is already right, because a job is a subprocess started
with `JULIA_NUM_THREADS` set to its share. In this process it is not: an append that triggers
`index!` would spread over every thread of the machine and compete with the searches
`_with_query_slot` is bounding.

Capping the batch count at the reserved share is what the library's own documentation
describes as trading parallelism for memory, and here for latency: with fewer batches than
threads, the remaining threads stay available to answer queries. The cost is that in-process
indexing is slower, which is the trade §2 wanted made explicit.
"""
inprocess_batch_cap(total_threads::Int, batch_pct::Real) =
    max(1, floor(Int, max(total_threads, 1) * clamp(batch_pct, 0, 100) / 100))

"""
    _with_query_slot(f, app::AppState)

Runs `f` holding one of the server's query slots, waiting for one if all are taken.

A request waits rather than being refused: a caller that asked for a search wants the search,
and the wait is bounded by the searches ahead of it rather than by anything unbounded. What
the waiting says is reported, not hidden -- `/metrics` carries how many searches are running
and how many are waiting, which is what tells an operator whether this bound is binding at
all, and `simsearch_query_wait_seconds_total` accumulates the time spent waiting.

This is the semaphore, not §2's request collector. The collector would move every search onto
a pool of worker tasks fed by a channel; this bounds admission and leaves the request on the
task that received it. The two answer the same question about overload, and one of them is
ten lines.
"""
function _with_query_slot(f, app::AppState)
    Threads.atomic_add!(app.queries_waiting, 1)
    t0 = time()
    try
        Base.acquire(app.query_slots)
    finally
        Threads.atomic_sub!(app.queries_waiting, 1)
    end
    Telemetry.record_wait!(app.metrics, time() - t0)
    Threads.atomic_add!(app.queries_running, 1)
    try
        return f()
    finally
        Threads.atomic_sub!(app.queries_running, 1)
        Base.release(app.query_slots)
    end
end

"""
    _route(handler) -> HTTP.Response

Runs the handler of a route. Every `/api/v1` route is registered through this function in
`run_server`.

The server has no authentication (CHANGELOG.md §5.18): it answers every request that reaches its
port. It is meant to listen on `127.0.0.1`, behind an application or a reverse proxy that
decides who can call it. Until version 0.3.0 this function was `_guard`, which checked the
token of the request and its permission.

The handler runs with `Base.invokelatest`. A task of the HTTP server keeps the world of the code
that started the server, and the methods of a plugin (CHANGELOG.md §5.13) loaded later are not
visible in it. `serve` loads its plugins before it starts the server, so this matters for a
process that loads a plugin while the server runs, such as the test suite.
"""
_route(handler) = Base.invokelatest(handler)

# ==========================================
# Control / Health Endpoints
# ==========================================

"""
    handle_healthz(req) -> HTTP.Response

Liveness (CHANGELOG.md §5.8): the process is up and able to answer HTTP at all. Deliberately
checks nothing else — that's what `/readyz` is for.
"""
handle_healthz(req::HTTP.Request) = json_response(200, Dict("status" => "ok"))

"""
    handle_readyz(req, app) -> HTTP.Response

Readiness (CHANGELOG.md §5.8): the working directory is accessible and the job manager
that this process depends on was constructed. Crash
recovery (`Jobs.requeue_stale_running!`) already runs synchronously in `main` before
`run_server` is ever called, so there's no separate "WAL replay pending" state to check
here — by the time this handler is reachable, that pass has already completed.
"""
function handle_readyz(req::HTTP.Request, app::AppState)
    ready = isdir(app.workdir) && app.job_mgr !== nothing
    return json_response(ready ? 200 : 503, Dict("status" => ready ? "ok" : "not_ready"))
end

"""
    handle_metrics(req, app) -> HTTP.Response

Prometheus text-format metrics (CHANGELOG.md §5.8), limited to what's actually measurable
today: dataset/job counts and per-loaded-dataset doc/tombstone counts. `op_log`-derived
counters (`distance_evaluations_total`, `query_latency_seconds`) are still omitted here —
`Telemetry.log_operation` is now wired into `search`/`ftsearch`/`append`/`delete` (see
`_run_search`/`handle_append`/`handle_delete_item`), so the operation log has real data to
aggregate, but scraping/summarizing it into Prometheus counters (across however many
loaded datasets, without re-scanning the whole log on every `/metrics` poll) is its own
separate design question, not attempted in this pass.
"""
function handle_metrics(req::HTTP.Request, app::AppState)
    lines = String[]

    push!(lines, "# HELP simsearch_datasets_loaded Number of datasets currently open in memory.")
    push!(lines, "# TYPE simsearch_datasets_loaded gauge")
    push!(lines, "simsearch_datasets_loaded $(length(app.handles))")

    push!(lines, "# HELP simsearch_threads Number of Julia threads available to this process.")
    push!(lines, "# TYPE simsearch_threads gauge")
    push!(lines, "simsearch_threads $(Threads.nthreads())")

    active = length(Jobs.list_jobs(app.job_mgr, Jobs.Queued)) + length(Jobs.list_jobs(app.job_mgr, Jobs.Running))
    push!(lines, "# HELP simsearch_queries_running Searches executing right now.")
    push!(lines, "# TYPE simsearch_queries_running gauge")
    push!(lines, "simsearch_queries_running $(app.queries_running[])")

    push!(lines, "# HELP simsearch_queries_waiting Searches waiting for a query slot.")
    push!(lines, "# TYPE simsearch_queries_waiting gauge")
    push!(lines, "simsearch_queries_waiting $(app.queries_waiting[])")

    push!(lines, "# HELP simsearch_query_slots How many searches may run at once.")
    push!(lines, "# TYPE simsearch_query_slots gauge")
    push!(lines, "simsearch_query_slots $(app.query_slots.sem_size)")

    push!(lines, "# HELP simsearch_active_jobs Jobs currently queued or running.")
    push!(lines, "# TYPE simsearch_active_jobs gauge")
    push!(lines, "simsearch_active_jobs $active")

    push!(lines, "# HELP simsearch_dataset_doc_count Live document count per loaded dataset.")
    push!(lines, "# TYPE simsearch_dataset_doc_count gauge")
    push!(lines, "# HELP simsearch_dataset_tombstone_ratio Soft-deleted fraction of a loaded dataset's documents.")
    push!(lines, "# TYPE simsearch_dataset_tombstone_ratio gauge")
    for (id, handle) in app.handles
        engine = handle.engine
        doc_count = engine.backend.index === nothing ? 0 : length(engine.backend.index)
        ratio = doc_count == 0 ? 0.0 : length(engine.deleted_ids) / doc_count
        push!(lines, "simsearch_dataset_doc_count{dataset=\"$id\"} $doc_count")
        push!(lines, "simsearch_dataset_tombstone_ratio{dataset=\"$id\"} $ratio")
    end

    # The counters the operation log's own records feed, accumulated in memory as each request
    # is recorded (CHANGELOG.md §5.8). Reading them from the log itself would make a poll every few
    # seconds more expensive than the requests it measures, and the log grows with every one.
    append!(lines, Telemetry.prometheus_lines(app.metrics))

    body = join(lines, "\n") * "\n"
    return HTTP.Response(200, ["Content-Type" => "text/plain; version=0.0.4"], body)
end

# ==========================================
# Dataset Endpoints
# ==========================================

"""
    stored_descriptor(app, id) -> Union{Dict{String,Any}, Nothing}

The descriptor of a dataset: the file `/descriptor.json` of its tree (PLAN.md §5.19, see
`DatasetTree`). It holds `index_kind`, `distance`, `created_at`, `edit_correction` and `max_k`,
written at creation, and the calibration. A loaded dataset is read through the tree of its
handle. A dataset that is not loaded is read with a read-only open of its tree, which
`GET /api/v1/datasets`, `GET /api/v1/datasets/{id}` and `reload_datasets!` need. `nothing` when
`id` is not a dataset, or when its tree has no descriptor.
"""
function stored_descriptor(app::AppState, id::String)
    handle = lock(() -> get(app.handles, id, nothing), app.lock)
    if handle !== nothing
        try
            return read_descriptor(tree_of(handle))
        catch e
            # The handle was closed after it was taken: the dataset is read as one that is not loaded.
            e isa RocksFS.FSError || rethrow()
        end
    end
    return read_descriptor(datasets_root(app), id)
end

"""
The dataset fields of the join groups, removed on 2026-11-10 (CHANGELOG.md §0, item 11).
`handle_create_dataset` refuses a request that sends one of them. `dataset_descriptor` drops
them from a descriptor written before the removal, and `load` ignores them in a dump.
"""
const REMOVED_DATASET_FIELDS = ("join_group", "holds_metadata", "key")

"""
    REMOVED_FIELDS

The request fields that version 0.3.0 removed (CHANGELOG.md §5.18), each with what replaces it. A
request that sends one of them is refused with a `400` of the kind `InvalidOption`, as any field
that a route does not read ([`check_fields`](@ref)). The message of a removed field says what
replaces it, so that a caller of an earlier version sees the change.
"""
const REMOVED_FIELDS = Dict{String,String}(
    "meta" => "an item has no 'meta'. Keep the fields of a document in the storage of the application, and put " *
              "in 'keywords' the values that a filter or a partition needs, as \"field=value\"",
    "refs" => "an item has no 'refs'. Keep the references between documents in the storage of the application",
    "ref" => "an item has no 'ref'. Keep the references between documents in the storage of the application",
    "schema_version" => "an item has no 'schema_version'",
    "meta_schema" => "a dataset has no 'meta_schema', because an item has no 'meta'",
    "partition_by" => "a dataset has no partitions of its own. Create a partition follower with " *
                      "POST /api/v1/datasets/{id}/followers, with the kind partition and the source keyword_field:<field>",
    "partition_graph_min" => "a partition has no graph: it is searched with an exact scan of its members",
    "partition" => "a partition is searched through its follower: POST /api/v1/datasets/{id}/followers/{name}={value}/search " *
                   "or .../ftsearch",
    "minrecall" => "a partition has no graph, so its search has no 'minrecall': it is an exact scan of its members",
    "graph_min" => "a partition has no graph: it is searched with an exact scan of its members",
    "scan" => "a text dataset keeps the index of its texts and not the texts, so the server has no documents to read. " *
              "The report has the counters of the queries",
    "sample" => "a text dataset keeps the index of its texts and not the texts, so the server has no documents to read",
)

"""
    field_error(what, field, allowed; removed=(), noun="field") -> SSE.InvalidOption

The error of `field`, which the request object `what` does not take. `allowed` are the fields
that it takes. A field of `removed`, which are keys of [`REMOVED_FIELDS`](@ref), has the message
that says what replaces it.
"""
function field_error(what::AbstractString, field::AbstractString, allowed; removed=(), noun::AbstractString="field")
    field in removed && return SSE.InvalidOption(Symbol(field), "'$field' was removed in version 0.3.0: $(REMOVED_FIELDS[field])")
    return SSE.InvalidOption(Symbol(field), "$what has no $noun '$field'; " *
        (isempty(allowed) ? "it takes no $noun" : "it takes $(join(allowed, ", "))"))
end

"""
    check_fields(data, what, allowed...; removed=(), noun="field") -> Union{Nothing, HTTP.Response}

The `400` response, of the kind `InvalidOption`, for the first field of the request object
`data` that is not in `allowed`, or `nothing` when every field is. The server ignores no field
of a request: a field that a route does not read answers an error that names it. `what` names
the object in the message, as "a search". The fields are checked in alphabetical order, so the
answer does not depend on the order of the object.
"""
function check_fields(data::AbstractDict, what::AbstractString, allowed::String...; removed=(), noun::AbstractString="field")
    for field in sort!(String[string(k) for k in keys(data)])
        field in allowed || return engine_error_response(field_error(what, field, allowed; removed, noun))
    end
    return nothing
end

"""
    read_object(req, what) -> Union{Dict{String,Any}, HTTP.Response}

The body of the request as a JSON object, or the `400` response for a body that is not one. An
empty body is an empty object.
"""
function read_object(req::HTTP.Request, what::AbstractString)
    body = String(req.body)
    isempty(strip(body)) && return Dict{String,Any}()
    data = try
        JSON.parse(codeunits(body); dicttype=Dict{String,Any})
    catch e
        e isa ArgumentError || rethrow()
        return engine_error_response(SSE.InvalidOption(:body, "the body of $what is not JSON: $(sprint(showerror, e))"))
    end
    data isa AbstractDict ||
        return engine_error_response(SSE.InvalidOption(:body, "the body of $what is a JSON object; got $(repr(data))"))
    return data
end

"""
    read_body(req, what, allowed...; removed=()) -> Union{Dict{String,Any}, HTTP.Response}

The body of the request as a JSON object whose fields are all in `allowed`, or the `400`
response of [`read_object`](@ref) or of [`check_fields`](@ref). A route that reads no body calls
it without `allowed`, so that a body with a field is refused there too.
"""
function read_body(req::HTTP.Request, what::AbstractString, allowed::String...; removed=())
    data = read_object(req, what)
    data isa HTTP.Response && return data
    bad = check_fields(data, what, allowed...; removed)
    return bad === nothing ? data : bad
end

"""
    read_query(req, what, allowed...; removed=()) -> Union{AbstractDict, HTTP.Response}

The query parameters of the request, all of them in `allowed`, or the `400` response of
[`check_fields`](@ref) for another one.
"""
function read_query(req::HTTP.Request, what::AbstractString, allowed::String...; removed=())
    params = HTTP.queryparams(HTTP.URI(req.target))
    bad = check_fields(params, what, allowed...; removed, noun="query parameter")
    return bad === nothing ? params : bad
end

"The fields of the body of `POST /api/v1/datasets`."
const DATASET_FIELDS = ("id", "index_kind", "index_type", "distance", "dimension", "edit_correction", "storage", "max_k")

function handle_create_dataset(req::HTTP.Request, app::AppState)
    # The fields of the join groups are refused below, with their own message.
    data = read_body(req, "a dataset", DATASET_FIELDS..., REMOVED_DATASET_FIELDS...;
                     removed=("meta_schema", "partition_by", "partition_graph_min"))
    data isa HTTP.Response && return data

    id = get(data, "id", Project.generate_id())
    id isa AbstractString && valid_project_id(id) || return json_response(400, Dict("error" => "invalid dataset id"))

    # Removed on 2026-11-10 (CHANGELOG.md §0, item 11). A request that still sends them is refused
    # instead of creating a dataset that silently lacks what the caller asked for.
    removed = filter(f -> haskey(data, f), REMOVED_DATASET_FIELDS)
    isempty(removed) || return json_response(400, Dict("error" => """
        $(join(map(f -> "'$f'", removed), ", ")): join groups were removed. Keep each field in its \
        own dataset, append each record with the same doc_id to every field dataset, and keep \
        the map from field name to dataset id in the client (the Python client's \
        ftsearch_fields searches several field datasets at once)."""))

    index_type = get(data, "index_type", get(data, "index_kind", "searchgraph"))
    distance = get(data, "distance", "L2")
    dimension = get(data, "dimension", nothing)
    edit_correction = get(data, "edit_correction", false)
    edit_correction isa Bool ||
        return json_response(400, Dict("error" => "'edit_correction' must be true or false"))
    # CHANGELOG.md §5.16: the largest `k` that a search of the dataset can ask for.
    max_k = _parse_max_k(get(data, "max_k", DEFAULT_MAX_K))
    max_k === nothing && return json_response(400, Dict("error" => "'max_k' must be a positive integer"))
    spec = try
        dataset_spec(index_type, distance, dimension, get(data, "storage", nothing))
    catch e
        e isa SSE.EngineError || rethrow()
        return engine_error_response(e)
    end

    # A dataset is created once. The engine refuses a directory that holds a project (PLAN.md
    # §5.19), and a loaded dataset is refused here in the same way: its tree is open, and its
    # descriptor is not written again.
    try
        lock(app.lock) do
            haskey(app.handles, id) && SSE.Errors.invalid_option(:id, "the dataset '", id, "' exists, and a dataset is ",
                "created once. Delete it first with DELETE /api/v1/datasets/", id, ", or use another id")
            handle = SSE.create_project(datasets_root(app), id, spec;
                runtime=SSE.Runtime(maxbatches=app.batch_cap, edit_correction=edit_correction))
            write_descriptor!(tree_of(handle), Dict(
                "id" => id, "index_kind" => index_type, "distance" => distance, "created_at" => string(now(UTC)),
                "edit_correction" => edit_correction, "max_k" => max_k))
            app.handles[id] = handle
            app.max_k[id] = max_k
        end
    catch e
        e isa SSE.EngineError || rethrow()
        return engine_error_response(e)
    end

    return json_response(201, Dict("status" => "created", "id" => id))
end

"""
    _reload_one_dataset!(app, id) -> Bool

Reopens exactly one dataset from disk into `app.handles`, unconditionally
(overwriting any existing entry for `id`) -- the shared piece both `reload_datasets!`
(cold-start, every dataset, skip-if-already-loaded) and `handle_reload_dataset`
(one dataset, on purpose, always overwrite) build on. Returns `false` without touching
`app` if `id` has no descriptor (it is not a dataset of the server).
"""
function _reload_one_dataset!(app::AppState, id::String)
    descriptor = read_descriptor(datasets_root(app), id)
    descriptor === nothing && return false

    index_type = get(descriptor, "index_kind", "searchgraph")
    distance = get(descriptor, "distance", "L2")

    # Whatever the descriptor says about index kind and distance, the project itself records
    # what it is and `open_project` restores it -- index, profile, staged backlog, tombstones
    # and all. This used to rebuild an *empty* engine of the right type and, if a JLD2 snapshot
    # happened to be lying next to it, load that instead: a reopened dataset came back without
    # its contents unless someone had remembered to snapshot it.
    #
    # `edit_correction` is the exception: the engine does not persist it, because it is decided
    # at each open, so the descriptor is where a dataset keeps it. A descriptor written before the
    # field existed has no entry, and reads as `false`.
    handle = SSE.open_project(datasets_root(app), id;
                             runtime=SSE.Runtime(maxbatches=app.batch_cap,
                                                 edit_correction=get(descriptor, "edit_correction", false) === true))
    lock(app.lock) do
        app.handles[id] = handle
        app.max_k[id] = _descriptor_max_k(descriptor)
    end
    open_dataset_followers!(app, id, handle)
    return true
end

"""
    reload_datasets!(app::AppState) -> Vector{String}

Scans `<workdir>/datasets/` and reopens every dataset found there into `app.handles` -- the fix for the previously-documented gap where a restarted
`similarity-search-serve` could `list`/`describe` existing datasets (their descriptor
is enough for that) but not `search`/`append`/`ftsearch`/`calibrate` them until
they were recreated, since nothing ever called `IndexEngine.restore_engine` from the HTTP
startup path. Meant to be called once, right after `AppState` is constructed and before
`run_server` starts accepting requests.

Skips any id already present in `app.handles` (a no-op in the normal
"cold start with empty dicts" case, but this guard also makes the function safe to call
against an already-populated `AppState`, e.g. from a test that only unloaded one dataset).
To force-refresh a dataset that's already loaded, see `handle_reload_dataset` instead
(CHANGELOG.md §5.7's "hot-reload a single dataset" note) -- this function deliberately never
overwrites an already-loaded entry on its own.

A dataset created with `POST /api/v1/datasets` and never appended to reopens as an empty
engine of its declared `index_kind` and `distance`, which is the state it was left in.

Returns the list of dataset ids actually (re)loaded, for a startup log line.
"""
function reload_datasets!(app::AppState)
    base = joinpath(app.workdir, "datasets")
    isdir(base) || return String[]

    reloaded = String[]
    for id in sort(readdir(base))
        # A name that is not a dataset id is not a dataset: `<id>.mapped` holds the memory-mapped
        # files of the dataset `<id>` (PLAN.md §5.19).
        valid_project_id(id) || continue
        is_dataset_dir(base, id) || continue
        haskey(app.handles, id) && continue
        _reload_one_dataset!(app, id) && push!(reloaded, id)
    end
    return reloaded
end

"""
    handle_delete_dataset(req, app, id)

Really deletes the dataset: closes its handle with `close_project!`, drops it from the in-memory
caches, and removes its tree and its memory-mapped files (`SSE.delete_project!`).
"""
function handle_delete_dataset(req::HTTP.Request, app::AppState, id::String)
    valid_project_id(id) || return json_response(400, Dict("error" => "invalid dataset id"))
    # A leader with followers is not deleted (CHANGELOG.md §5.12): its followers are deleted first.
    names = haskey(app.handles, id) ? [s.name for s in SSE.followers(app.handles[id])] : _unloaded_follower_names(app, id)
    isempty(names) || return engine_error_response(SSE.HasFollowers(id, names,
        "the dataset '$id' has the followers $(join(repr.(names), ", ")); delete each one first with " *
        "DELETE /api/v1/datasets/$id/followers/{name} or `similarity-search follower-delete`"))

    lock(app.lock) do
        if haskey(app.handles, id)
            # The whole handle, not only its RocksDB: this also closes the vector file and marks
            # the handle, so a request that still holds it gets `ProjectClosed` (409).
            SSE.close_project!(app.handles[id]; compact=false)
            delete!(app.handles, id)
            delete!(app.max_k, id)
        end
    end

    try
        SSE.delete_project!(datasets_root(app), id)
    catch e
        # A dataset that does not exist is deleted already.
        e isa SSE.UnknownProject || rethrow()
    end

    return json_response(200, Dict("status" => "deleted", "id" => id))
end

# The canonical names of the followers of a dataset that is not loaded, read from its project
# with a read-only open. A dataset that does not exist, or that the engine does not open, has
# none here: it can still be deleted.
function _unloaded_follower_names(app::AppState, id::String)
    is_dataset_dir(datasets_root(app), id) || return String[]
    handle = try
        SSE.open_project(datasets_root(app), id; read_only=true)
    catch e
        e isa SSE.EngineError || rethrow()
        return String[]
    end
    try
        return String[s.name for s in SSE.followers(handle)]
    finally
        SSE.close_project!(handle; compact=false)
    end
end

"""
    handle_unload_dataset(req, app, id) -> HTTP.Response

`POST /api/v1/admin/datasets/{id}/unload` (CHANGELOG.md §5.7's "hot-reload a single dataset"
open issue): closes this dataset's handle with `close_project!` and drops it from `app.handles`, so an external process -- concretely, the CLI `rebuild` (§1) -- can safely
open it for exclusive writing without hitting RocksDB's per-process write lock. The
intended flow for refreshing a live server's view of a dataset after an out-of-band CLI
`rebuild`: `unload` -> run `rebuild` -> `reload` (`handle_reload_dataset` below). `404` if
`id` isn't currently loaded (nothing to unload).
"""
function handle_unload_dataset(req::HTTP.Request, app::AppState, id::String)
    bad = read_body(req, "an unload")
    bad isa HTTP.Response && return bad
    haskey(app.handles, id) || return json_response(404, Dict("error" => "dataset_not_loaded"))
    lock(app.lock) do
        SSE.close_project!(app.handles[id]; compact=false)
        delete!(app.handles, id)
    end
    return json_response(200, Dict("status" => "unloaded", "id" => id))
end

"""
    handle_reload_dataset(req, app, id) -> HTTP.Response

`POST /api/v1/admin/datasets/{id}/reload` (CHANGELOG.md §5.7): (re)opens `id` from disk into
`app.handles` via `_reload_one_dataset!`, replacing any existing entry --
the deliberate counterpart to `reload_datasets!`'s cold-start skip-if-already-loaded
guard. Closes the current in-memory handle first if `id` happens to still be loaded (so
this also works as a plain "refresh this dataset's engine from its snapshot" op, not only
after an explicit `unload`). `404` if `id` has no descriptor at all.

The body is optional. `{"edit_correction": true}` or `false` changes that setting of a text
dataset: it is written to the descriptor and the dataset is reopened with it. A value
that is not a boolean, or `true` for a dataset that does not hold text, is a `400`, and the
dataset stays loaded as it was. `{"max_k": n}` changes the largest `k` that a search of the
dataset can ask for (CHANGELOG.md §5.16) in the same way; `n` is a positive integer.
"""
function handle_reload_dataset(req::HTTP.Request, app::AppState, id::String)
    valid_project_id(id) || return json_response(400, Dict("error" => "invalid dataset id"))

    data = read_body(req, "a reload", "max_k", "edit_correction")
    data isa HTTP.Response && return data
    if haskey(data, "max_k")
        max_k = _parse_max_k(data["max_k"])
        max_k === nothing && return json_response(400, Dict("error" => "'max_k' must be a positive integer"))
        stored_descriptor(app, id) === nothing && return json_response(404, Dict("error" => "dataset_not_found"))
        _update_descriptor!(app, id, Dict("max_k" => max_k))
    end
    if haskey(data, "edit_correction")
        edit_correction = data["edit_correction"]
        edit_correction isa Bool ||
            return json_response(400, Dict("error" => "'edit_correction' must be true or false"))
        descriptor = stored_descriptor(app, id)
        descriptor === nothing && return json_response(404, Dict("error" => "dataset_not_found"))
        # Checked here, before the loaded handle is closed: the engine would refuse it too, but
        # only on the reopen, which would leave the dataset unloaded.
        kind = try
            parse_index_kind(get(descriptor, "index_kind", "searchgraph"))
        catch e
            e isa SSE.UnknownBackend || rethrow()
            return engine_error_response(e)
        end
        if edit_correction && kind !== :text
            return json_response(400, Dict("error" => "'edit_correction' only applies to a text dataset; " *
                                                      "'$id' is $(descriptor["index_kind"])"))
        end
        _update_descriptor!(app, id, Dict("edit_correction" => edit_correction))
    end

    if haskey(app.handles, id)
        lock(app.lock) do
            # The whole handle: the reopen below maps the same vector file, and the old mapping
            # would otherwise write its own, older length into the header when it is finalized.
            SSE.close_project!(app.handles[id]; compact=false)
            delete!(app.handles, id)
        end
    end

    _reload_one_dataset!(app, id) || return json_response(404, Dict("error" => "dataset_not_found"))
    return json_response(200, Dict("status" => "reloaded", "id" => id))
end

"""
    dataset_descriptor(app, id) -> Union{Dict, Nothing}

Merges the descriptor (`index_kind`/`distance`/`created_at`/`edit_correction`) with live stats from `app.handles` when the dataset happens to be
currently loaded (`doc_count`, `tombstone_count`/`_ratio`, and `storage` and `encoder`, which
[`storage_dict`](@ref) and [`encoder_dict`](@ref) read from the project) — `reload_datasets!` populates
`app.handles` for every on-disk dataset right at server startup, so in the normal case the
two sources agree; `loaded == false` still shows up for the brief window before that
startup reload runs, or if a dataset was explicitly unloaded some other way. Returns
`nothing` if `id` is not a dataset. A descriptor written before the join
groups were removed loses their three fields here (`REMOVED_DATASET_FIELDS`).
"""
function dataset_descriptor(app::AppState, id::String)
    is_dataset_dir(datasets_root(app), id) || return nothing

    base = something(stored_descriptor(app, id),
        Dict{String, Any}("id" => id, "index_kind" => "unknown", "distance" => "unknown", "created_at" => nothing))

    foreach(f -> delete!(base, f), REMOVED_DATASET_FIELDS)
    get!(base, "beamsearch_baseline", nothing)
    get!(base, "calibration", nothing)
    get!(base, "edit_correction", false)
    base["max_k"] = _descriptor_max_k(base)

    loaded = haskey(app.handles, id)
    base["loaded"] = loaded
    get!(base, "storage", nothing)
    get!(base, "encoder", nothing)
    if loaded
        handle = app.handles[id]
        # The storage and its encoder live in the project (CHANGELOG.md §5.14).
        spec = SSE.project_spec(handle)
        base["storage"] = spec isa SSE.DenseVectors ? storage_dict(spec.storage) : nothing
        base["encoder"] = encoder_dict(handle)
        engine = handle.engine
        doc_count = engine.backend.index === nothing ? 0 : length(engine.backend.index)
        tombstones = length(engine.deleted_ids)
        base["doc_count"] = doc_count
        base["tombstone_count"] = tombstones
        base["tombstone_ratio"] = doc_count == 0 ? 0.0 : tombstones / doc_count

        # The live, in-memory `algo[]` is authoritative over whatever's in the on-disk
        # descriptor (which only gets rewritten on an explicit POST .../calibrate) --
        # report the real current baseline (§5.6), including the DEFAULT_BEAMSEARCH
        # bootstrap value before calibrate has ever run, not a possibly-stale descriptor.
        bs = IndexEngine.current_beamsearch(engine)
        base["beamsearch_baseline"] = bs === nothing ? nothing :
            Dict("bsize" => Int(bs.bsize), "delta" => Float64(bs.Δ), "maxvisits" => Int(bs.maxvisits))
    end
    return base
end

"""
    handle_list_datasets(req, app) -> HTTP.Response

`GET /api/v1/datasets?offset=&limit=` (CHANGELOG.md §5.7/§5.4): lists every dataset
found under `<workdir>/datasets/`, not just the ones currently cached in
`app.handles` — this listing works off the descriptor of each dataset
and doesn't need `reload_datasets!` to have run first (see `dataset_descriptor`'s
note). A directory whose name is not a dataset id, such as `<id>.mapped`, is not a dataset. Paginated with plain `offset`/`limit` (§5.4), which is cheap to recompute per request.
"""
function handle_list_datasets(req::HTTP.Request, app::AppState)
    base = joinpath(app.workdir, "datasets")
    ids = isdir(base) ? sort(filter(n -> valid_project_id(n) && is_dataset_dir(base, n), readdir(base))) : String[]
    total = length(ids)

    params = read_query(req, "the list of datasets", "offset", "limit")
    params isa HTTP.Response && return params
    offset, limit = _parse_offset_limit(params, total)
    page_ids = ids[(min(offset, total) + 1):min(offset + limit, total)]
    datasets = [dataset_descriptor(app, id) for id in page_ids]

    return json_response(200, Dict("status" => "ok", "datasets" => datasets, "total" => total, "offset" => offset, "limit" => limit))
end

"""
    handle_get_dataset(req, app, id) -> HTTP.Response

`GET /api/v1/datasets/{id}` (CHANGELOG.md §5.7): single-dataset detail (see
`dataset_descriptor`).
"""
function handle_get_dataset(req::HTTP.Request, app::AppState, id::String)
    valid_project_id(id) || return json_response(400, Dict("error" => "invalid dataset id"))
    desc = dataset_descriptor(app, id)
    desc === nothing && return json_response(404, Dict("error" => "dataset_not_found"))
    # The status of each follower of a loaded leader (CHANGELOG.md §5.12).
    handle = lock(() -> get(app.handles, id, nothing), app.lock)
    handle === nothing || (desc = merge(desc, Dict{String,Any}("followers" => dataset_follower_statuses(app, handle))))
    return json_response(200, desc)
end

"""
    handle_get_vocab(req, app, id) -> HTTP.Response

`GET /api/v1/datasets/{id}/vocab` (CHANGELOG.md §5.8): what the vocabulary of a text dataset
covers.

Reports the size of the vocabulary, the documents it was fitted from, its most frequent
tokens, and the out-of-vocabulary counters of the queries: how many queries this dataset has
answered, how many tokens they had, and what fraction of those the vocabulary did not have.

A text dataset keeps the index of its texts and not the texts (CHANGELOG.md §5.18), so the report
measures no documents. The query parameters `scan` and `sample`, which read the stored
documents until version 0.3.0, answer `400` with the kind `InvalidOption`. A vocabulary is
fitted once, at the first `append`. To fit another one, the caller creates a dataset and appends
its texts again.

`404` for a dataset that does not exist or is not loaded, `409` for one that holds no text or
whose vocabulary has not been fitted yet.
"""
function handle_get_vocab(req::HTTP.Request, app::AppState, id::String)
    valid_project_id(id) || return json_response(400, Dict("error" => "invalid dataset id"))
    haskey(app.handles, id) || return json_response(404, Dict("error" => "dataset_not_found"))

    params = read_query(req, "the vocabulary report"; removed=("scan", "sample"))
    params isa HTTP.Response && return params

    report = SSE.vocabulary_report(app.handles[id])
    report === nothing && return json_response(409, Dict(
        "error" => "dataset '$id' has no fitted vocabulary: it is not a text dataset, or it has never been indexed",
        "kind" => "NotTrained"))
    return json_response(200, merge(Dict{String,Any}("id" => id), report))
end

"""
    handle_get_op_log(req, app, id) -> HTTP.Response

`GET /api/v1/datasets/{id}/log?offset=&limit=` (CHANGELOG.md §1's admin `log` command --
backs `similarity-search-ctl log`, the one command from that section's enumeration left
unimplemented until now, see chunk 15's note): a paginated, newest-first dump of `id`'s
operation log, the files of `/oplog` of its tree (see `DatasetTree`). `Telemetry.log_operation` is
wired into `search`/`ftsearch`/`append`/`delete` (`_run_search`/`handle_append`/
`handle_delete_item`). Cheap-enough-to-recompute full scan + plain `offset`/`limit`
(`_parse_offset_limit`, same as `handle_list_jobs`/`handle_list_datasets`). `404`
if `id` isn't a currently-loaded dataset, as every other endpoint of a loaded dataset.
"""
function handle_get_op_log(req::HTTP.Request, app::AppState, id::String)
    valid_project_id(id) || return json_response(400, Dict("error" => "invalid dataset id"))
    haskey(app.handles, id) || return json_response(404, Dict("error" => "dataset_not_found"))
    # The newest first: the names of the files are in the order of the time (`DatasetTree.oplog_name`).
    entries = read_oplog(tree_of(app.handles[id]))

    params = read_query(req, "the operation log", "offset", "limit")
    params isa HTTP.Response && return params
    total = length(entries)
    offset, limit = _parse_offset_limit(params, total)
    page = entries[(min(offset, total) + 1):min(offset + limit, total)]

    return json_response(200, Dict("status" => "ok", "entries" => page, "total" => total, "offset" => offset, "limit" => limit))
end

"""
    _resolve_records(project, raw_id) -> Vector{Schema.MetadataRecord}

The records that `raw_id` names, as the engine resolves an id of `fetch_items` and `exists`: the
record with that `_id` when `raw_id` reads as an integer and such a record exists, and otherwise
every record with that `doc_id`, in ascending order of `_id`.
"""
function _resolve_records(project, raw_id)
    id_str = string(raw_id)
    maybe_int = tryparse(Int, id_str)
    if maybe_int !== nothing
        record = Project.get_metadata(project, maybe_int)
        record === nothing || return [record]
    end
    return Project.find_all_by_doc_id(project, id_str)
end

"""
    handle_exists(req, app, index) -> HTTP.Response

`GET /api/v1/datasets/{id}/exists?ids=a,b,c` (CHANGELOG.md §5.1): whether an item has each id, and
whether it is deleted, without the payload that `fetch` reads. An id is an internal `_id` or a
`doc_id`, resolved as in `handle_fetch`. A `doc_id` can belong to several items. The answer then
has the `_id` of the first one, and `deleted` is `true` only when every one of them is deleted,
as in the engine's `exists`.
"""
function handle_exists(req::HTTP.Request, app::AppState, index::String)
    haskey(app.handles, index) || return json_response(404, Dict("error" => "dataset_not_found"))
    dataset = app.handles[index].project
    engine = app.handles[index].engine

    params = read_query(req, "exists", "ids")
    params isa HTTP.Response && return params
    raw_ids = filter(!isempty, split(get(params, "ids", ""), ","))

    results = Any[]
    for raw_id in raw_ids
        id_str = string(raw_id)
        records = _resolve_records(dataset, id_str)
        exists = !isempty(records)
        deleted = exists && all(r -> r._id in engine.deleted_ids, records)
        # `id` is the string that was asked about, which is neither of the other two names: a
        # caller may ask with a `doc_id` or with an internal id, and gets back both of them.
        push!(results, Dict("id" => id_str,
                            "doc_id" => exists ? first(records).doc_id : nothing,
                            "_id" => exists ? first(records)._id : nothing,
                            "exists" => exists, "deleted" => deleted))
    end

    return json_response(200, Dict("status" => "ok", "id" => index, "results" => results))
end

# ==========================================
# Index/Search Endpoints
# ==========================================

"The payload fields of an item of each kind of dataset: what the dataset indexes."
const ITEM_PAYLOAD_FIELDS = Dict{Symbol,Tuple}(:dense => ("vector",), :text => ("text",),
                                               :sparse => ("indices", "values", "dimension"))

"The payload fields that an item of each kind of dataset needs. `dimension` of a sparse item is optional."
const ITEM_NEEDED_FIELDS = Dict{Symbol,Tuple}(:dense => ("vector",), :text => ("text",), :sparse => ("indices", "values"))

"The fields of an item of a dataset of `kind`: `doc_id`, `keywords` and the payload fields of the kind."
item_fields(kind::Symbol) = ("doc_id", "keywords", ITEM_PAYLOAD_FIELDS[kind]...)

"The fields of an item that version 0.3.0 removed, keys of [`REMOVED_FIELDS`](@ref)."
const REMOVED_ITEM_FIELDS = ("meta", "refs", "ref", "schema_version")

# What a dataset of each kind indexes, for a message.
const _KIND_INDEXES = Dict{Symbol,String}(:dense => "dense vectors ('vector')", :text => "texts ('text')",
                                          :sparse => "sparse vectors ('indices', 'values' and 'dimension')")

"""
    _typed_item(kind::Symbol, item::AbstractDict) -> SSE.AbstractItem

One wire item as the engine's own item type, for a dataset that holds `kind` (`:dense`, `:text`
or `:sparse`).

An item is a row of an index (CHANGELOG.md §5.18): `doc_id`, `keywords` and what its dataset
indexes, which is `vector` of a dense dataset, `text` of a text dataset, and `indices`, `values`
and `dimension` of a sparse dataset. The function raises `SSE.InvalidOption` for an item that is
not that:

- A field that is not in [`item_fields`](@ref) of `kind`. The server ignores no field of an
  item: a field that it does not store would be lost without an error. The payload field of
  another kind is one of them: `text` in an item of a dense dataset is refused, and the message
  says what the dataset indexes. The message of `meta`, `refs`, `ref` and `schema_version`,
  which version 0.3.0 removed, says what replaces the field.
- An item without the fields that its kind of dataset indexes.
"""
function _typed_item(kind::Symbol, item::AbstractDict)
    allowed = item_fields(kind)
    for field in sort!(String[string(k) for k in keys(item)])
        field in allowed && continue
        field in REMOVED_ITEM_FIELDS && throw(field_error("an item", field, allowed; removed=REMOVED_ITEM_FIELDS))
        any(fields -> field in fields, values(ITEM_PAYLOAD_FIELDS)) && throw(SSE.InvalidOption(Symbol(field),
            "an item of a $kind dataset has no field '$field': this dataset indexes $(_KIND_INDEXES[kind]) and does " *
            "not read '$field'. An item takes $(join(allowed, ", ")). Send '$field' to a dataset that indexes it"))
        throw(SSE.InvalidOption(Symbol(field), "an item has no field '$field'; an item of a $kind dataset takes " *
            "$(join(allowed, ", ")). Put in 'keywords' the values that a filter or a partition needs, as " *
            "\"$field=value\", and keep the other fields of a document in the storage of the application"))
    end
    needed = ITEM_NEEDED_FIELDS[kind]
    all(f -> haskey(item, f), needed) || throw(SSE.InvalidOption(:item,
        "an item of a $kind dataset needs $(join(("'$f'" for f in needed), " and ")); got the fields " *
        join(sort!(String[string(k) for k in keys(item)]), ", ")))
    doc_id = get(item, "doc_id", nothing)
    doc_id = doc_id === nothing ? nothing : string(doc_id)
    raw_keywords = get(item, "keywords", String[])
    raw_keywords isa AbstractVector && all(k -> k isa AbstractString, raw_keywords) ||
        throw(SSE.InvalidOption(:keywords, "'keywords' of an item is a list of strings; got $(repr(raw_keywords))"))
    keywords = String[String(k) for k in raw_keywords]

    if kind === :text
        item["text"] isa AbstractString ||
            throw(SSE.InvalidOption(:text, "'text' of an item is a string; got $(repr(item["text"]))"))
        return SSE.TextItem(String(item["text"]); doc_id, keywords)
    elseif kind === :dense
        return SSE.DenseItem(convert(Vector{Float32}, item["vector"]); doc_id, keywords)
    end
    # sparse: the caller encoded it, so it sends the encoding rather than a dense vector
    ind = Int32[Int32(i) for i in item["indices"]]
    val = Float32[Float32(v) for v in item["values"]]
    dim = Int(get(item, "dimension", maximum(ind; init=Int32(0))))
    return SSE.SparseItem(SparseArrays.sparsevec(ind, val, dim); doc_id, keywords)
end

"""
    wire_stored_item(item::SSE.StoredItem) -> Dict{String,Any}

An item of the engine's `fetch_items` in the shape of a wire item: `_id`, `doc_id`, `keywords`
and the vector that was indexed, under the name that `append` reads (`vector`, or `indices`,
`values` and `dimension`). An item whose payload the project does not keep has no payload
field: an item of a text dataset, which keeps the index of a text and not the text (CHANGELOG.md
§5.18), and an item of a quantized or sketched dataset without `keep_vectors`.
"""
function wire_stored_item(item::SSE.StoredItem)
    d = Dict{String,Any}("_id" => item._id, "doc_id" => item.doc_id, "keywords" => item.keywords)
    p = item.payload
    if p isa SparseArrays.AbstractSparseVector
        d["indices"] = SparseArrays.nonzeroinds(p)
        d["values"] = SparseArrays.nonzeros(p)
        d["dimension"] = length(p)
    elseif p isa AbstractVector
        d["vector"] = p
    end
    return d
end

"""
    handle_append(req, app, index) -> HTTP.Response

`POST /api/v1/datasets/{id}/append`: appends the items and indexes them before it answers, so
they are stored and searchable when the response arrives. Every item is checked before any is
appended ([`_typed_item`](@ref)), so a request with an item that the server refuses stores none
of its items. When `index!` of a text dataset fails, `SSE.discard_pending!` drops the items that
were appended and not indexed.
"""
function handle_append(req::HTTP.Request, app::AppState, index::String)
    haskey(app.handles, index) || return json_response(404, Dict("error" => "dataset_not_found"))

    handle = app.handles[index]
    engine = handle.engine
    dataset = handle.project

    data = read_body(req, "an append", "items")
    data isa HTTP.Response && return data
    items = get(data, "items", [])
    items isa AbstractVector || return engine_error_response(SSE.InvalidOption(:items, "'items' is a list of items"))

    snapshot = Telemetry.snapshot_costs(engine.backend.ctx)
    t0 = time()

    kind = SSE.payload_kind(engine)
    typed = SSE.AbstractItem[]
    inserted = 0
    try
        for item in items
            item isa AbstractDict || throw(SSE.InvalidOption(:items, "each item is a JSON object; got $(repr(item))"))
            push!(typed, _typed_item(kind, item))
        end
        if !isempty(typed)
            inserted = SSE.append_items!(handle, typed)
            SSE.index!(handle)
        end
    catch e
        # A text project keeps the appended items in memory until `index!` writes them (CHANGELOG.md
        # §5.18). A request that failed stores none of its items, so the ones that an `index!`
        # that failed left in the handle are dropped.
        SSE.discard_pending!(handle)
        e isa SSE.EngineError || rethrow()
        return engine_error_response(e)
    end

    Telemetry.log_request!(dataset, engine.backend.ctx, "append", index, t0, snapshot; metrics=app.metrics,
        distance_name=_engine_distance_name(engine), dimension=_engine_dimension(engine),
        extra=Dict{String, Any}("items_inserted" => inserted))

    return json_response(200, Dict("status" => "appended", "id" => index, "inserted" => inserted))
end

"""
    _format_results(hits, k) -> (results, insufficient_results)

Turns the engine's hits into the wire's shape, and flags `insufficient_results` when fewer
than `k` came back (CHANGELOG.md §5.4's explicit signal, rather than silently returning a short
page).

Soft-deleted hits are dropped here rather than hidden by the engine: `SSE.search` reports
them with `deleted=true` and no `doc_id`, on purpose, and it is this API's choice not to show
them.
"""
function _format_results(hits, k::Int)
    # `doc_id` is the caller's identifier and `_id` the engine's, the same way round as the
    # record they come from. Until 2026-09-14 this function answered `id` for the first and
    # `doc_id` for the second, which made `result.doc_id` and `record.doc_id` different things.
    results = Any[]
    for hit in hits
        hit.deleted && continue
        push!(results, Dict("doc_id" => hit.doc_id, "_id" => hit._id, "distance" => hit.distance))
    end
    return results, length(results) < k
end

"""
    _filter_predicate(filter_spec) -> Union{Function, Nothing}

The filter object of a request as the predicate that `SSE.search` takes, or `nothing` for a
request without a filter.

The filter of the engine is a function `record -> Bool`. The JSON form is read here, with
`Schema.matches_filter`, so the engine has no wire format. `Schema.check_filter` checks the
object once, before the search: a condition on a field other than `_id`, `doc_id` and
`keywords`, an unknown comparison, and a value of another type raise `SSE.InvalidOption`, so
the request is answered `400` before any work.
"""
function _filter_predicate(filter_spec::AbstractDict)
    Schema.check_filter(filter_spec)
    return record -> Schema.matches_filter(record, filter_spec)
end
_filter_predicate(::Nothing) = nothing
_filter_predicate(filter_spec) =
    throw(SSE.InvalidOption(:filter, "'filter' is an object from a field to a condition; got $(repr(filter_spec))"))

"""
    FILTER_CANDIDATES(k) -> Int

How many candidates a filtered search reads before applying the predicate.

`SSE.search` defaults to `2k`, which suits a predicate most items satisfy; this API keeps the
`max(5k, k+20)` budget it has always used, since a filter here is typically narrow
and the caller has no way to pass its own budget yet. A filtered page can still come back
short, and that is what `insufficient_results` reports.
"""
FILTER_CANDIDATES(k::Int) = max(k * 5, k + 20)

"""
    _engine_distance_name(engine::AbstractSearchEngine) -> Union{Nothing, String}

The index's distance function name (e.g. `"SqL2"`), for `op_log`'s `distance_name` field
(CHANGELOG.md §4.3) -- the same `string(nameof(typeof(SimilaritySearch.distance(engine.backend.index))))`
pattern `execute_dump`/`execute_describe` already use. `nothing` for a text index (BM25/
weighted-inverted-file scoring isn't a `SimilaritySearch.distance` metric in this sense) or
an untrained/empty one.
"""
function _engine_distance_name(engine::AbstractSearchEngine)
    SSE.payload_kind(engine) === :text && return nothing
    engine.backend.index === nothing && return nothing
    string(nameof(typeof(SimilaritySearch.distance(engine.backend.index))))
end

"""
    _engine_dimension(engine::AbstractSearchEngine) -> Union{Nothing, Int}

The dense vector dimension of `engine`'s first indexed item, for `op_log`'s `dimension`
field -- `nothing` for a text index (vocabulary size isn't "dimension" in the same sense)
or an empty index (nothing indexed yet to measure).
"""
function _engine_dimension(engine::AbstractSearchEngine)
    SSE.payload_kind(engine) === :dense || return nothing
    engine.backend.index === nothing && return nothing
    length(SimilaritySearch.database(engine.backend.index)) == 0 && return nothing
    length(SimilaritySearch.database(engine.backend.index, 1))
end

"""
    _hydrate_raw(handle, raw) -> Vector{SSE.SearchResult}

The engine's raw live-search tuple as the hit type its public `search` returns, so every
caller here sees one shape. Only the beam-override path needs this (see [`_run_search`](@ref)).
"""
function _hydrate_raw(handle, raw)
    out = SSE.SearchResult[]
    for (id, dist, del) in zip(raw.id, raw.dist, raw.deleted)
        _id = Int32(id)
        if del
            push!(out, SSE.SearchResult(_id, nothing, Float32(dist), true))
        else
            record = SSE.get_metadata(handle.project, _id)
            push!(out, SSE.SearchResult(_id, record === nothing ? nothing : record.doc_id, Float32(dist), false))
        end
    end
    out
end

"""
    _run_search(handle, index, req, query, k; filter, bs_override, text, metrics) -> Vector{SSE.SearchResult}

Shared search call site for `handle_search` (dense, optionally post-filtered) and
`handle_ftsearch` (single-index text): runs the search and logs exactly one `op_log`
"search" record around it (CHANGELOG.md §4.3), so cost accounting lives in one place instead of
at every search-shaped handler. Not used by `handle_hybrid_search`, which spans two
datasets' `op_log` -- attributing one combined operation across several projects needs its
own decision.

Everything goes through the engine's public `search`/`ftsearch` **except a per-request
beam-search override**, which the public surface does not expose (it takes `minrecall`, a
calibrated target, rather than raw beam parameters). That one path still calls
`IndexEngine.search_live`; it is the last search-side internal this module reaches for.
"""
function _run_search(handle, index::String, req::HTTP.Request, query, k::Int;
                     filter=nothing, bs_override=nothing, text::Bool=false, metrics=nothing)
    engine = handle.engine
    dataset = handle.project
    # The cost of this one search, reported by the engine itself. It cannot be recovered by
    # snapshotting a context around the call the way `append`/`delete` do: a search runs on a
    # context borrowed from the engine's pool and returned at the end, so the counters a
    # caller can reach from out here are shared with whatever else is searching concurrently.
    stats = SSE.SearchStats()
    t0 = time()
    hits = if bs_override !== nothing
        raw = IndexEngine.search_live(engine, query, k;
                                      bs_override=bs_override, minrecall=nothing, policy=nothing)
        stats.distance_evaluations = raw.distance_evaluations
        _hydrate_raw(handle, raw)
    elseif text
        SSE.ftsearch(handle, query, k; stats, filter, candidates=FILTER_CANDIDATES(k))
    elseif filter === nothing
        SSE.search(handle, query, k; stats)
    else
        SSE.search(handle, query, k; filter, candidates=FILTER_CANDIDATES(k), stats)
    end
    Telemetry.log_request!(dataset, nothing, "search", index, t0, nothing;
        distance_name=_engine_distance_name(engine),
        dimension=_engine_dimension(engine), distance_evaluations=stats.distance_evaluations, metrics)
    return hits
end

function handle_search(req::HTTP.Request, app::AppState, index::String)
    haskey(app.handles, index) || return json_response(404, Dict("error" => "dataset_not_found"))
    engine = app.handles[index].engine
    dataset = app.handles[index].project

    data = read_object(req, "a search")
    data isa HTTP.Response && return data
    # `check_search_k` refuses `page_size`, with its own message, before the other fields are checked.
    bad_k = check_search_k(app, (index,), data)
    bad_k === nothing || return bad_k
    bad = check_fields(data, "a search", "vector", "k", "filter", "beamsearch_overrides"; removed=("partition",))
    bad === nothing || return bad
    haskey(data, "vector") || return json_response(400, Dict("error" => "search requires a 'vector' field"))
    k = Int(get(data, "k", 10))
    query = convert(Vector{Float32}, data["vector"])

    bs_override = nothing
    extra_headers = []
    overrides = get(data, "beamsearch_overrides", nothing)
    if overrides !== nothing
        overrides isa AbstractDict || return engine_error_response(SSE.InvalidOption(:beamsearch_overrides,
            "'beamsearch_overrides' is an object with bsize, delta and maxvisits; got $(repr(overrides))"))
        bad = check_fields(overrides, "'beamsearch_overrides'", "bsize", "delta", "maxvisits")
        bad === nothing || return bad
        bs, warn_or_err = _resolve_beamsearch_override(engine, overrides)
        bs === nothing && return json_response(400, Dict("error" => warn_or_err))
        bs_override = bs
        if warn_or_err === true
            @warn "search on '$index' requested beamsearch_overrides above its calibrated baseline" index overrides
            extra_headers = ["X-Beamsearch-Warning" => "elevated-parameters-above-calibrated-baseline"]
        end
    end

    hits = try
        filter = _filter_predicate(get(data, "filter", nothing))
        _with_query_slot(app) do
            _run_search(app.handles[index], index, req, query, k; filter, bs_override,
                        metrics=app.metrics)
        end
    catch e
        e isa SSE.EngineError || rethrow()
        return engine_error_response(e)
    end

    results, insufficient = _format_results(hits, k)

    body = Dict{String, Any}("status" => "searched", "id" => index, "results" => results)
    insufficient && (body["insufficient_results"] = true)
    return json_response(200, body; extra_headers=extra_headers)
end

"""
    _update_descriptor!(app, id, updates::Dict)

Reads the descriptor of a dataset, merges `updates` in, and writes it back: the update of a
dataset after its creation (`max_k`, `edit_correction`, the calibration). A loaded dataset is
written through the tree of its handle. A dataset that is not loaded is opened for the write.
"""
function _update_descriptor!(app::AppState, id::String, updates::Dict)
    handle = lock(() -> get(app.handles, id, nothing), app.lock)
    handle === nothing || return update_descriptor!(tree_of(handle), id, updates)
    return with_dataset_tree(fs -> update_descriptor!(fs, id, updates), datasets_root(app), id; readonly=false)
end

# The `baseline` and the `calibration` of a calibration response.
function _calibration_response(cal)
    algo = cal.beamsearch
    baseline = Dict("bsize" => Int(algo.bsize), "delta" => Float64(algo.Δ), "maxvisits" => Int(algo.maxvisits))
    calibration = Dict("minrecall" => Float64(cal.minrecall), "recall" => cal.recall,
                       "recall_lo" => cal.recall_lo, "recall_hi" => cal.recall_hi,
                       "confidence" => cal.confidence, "numqueries" => cal.numqueries,
                       "distance_evaluations" => cal.distance_evaluations, "heldout" => cal.heldout)
    return baseline, calibration
end

"""
    handle_calibrate(req, app, index) -> HTTP.Response

`POST /api/v1/datasets/{id}/calibrate` (CHANGELOG.md §5.6): runs `IndexEngine.calibrate!`'s
real `SearchModels`-driven hyperparameter sweep against `index`'s already-indexed data (or
an explicit `queries` ground-truth set, if given), installs the best-found `BeamSearch` as
the index's new default, and persists it into the dataset's descriptor. Only applies to a
`searchgraph` (approximate dense) index — exact/exhaustive indices have no `BeamSearch` to
tune, and text indices aren't in scope for this pass.

Body (all optional): `{"minrecall": 0.9, "numqueries": 64, "ksearch": 10, "queries": [[...], ...],
"tradeoff": 1.5, "transition": [-1, 1]}`. `tradeoff` and `transition` shape the tuning goal (see
`IndexEngine.calibrate!`); an invalid value is the engine's `InvalidOption`, a `400`.

The response carries the configuration as `baseline` and its measured recall as `calibration`:
the mean over the validation queries, the interval `recall_lo`-`recall_hi` at `confidence`, the
number of queries, the mean distance evaluations per query, and `heldout`, whether those queries
took no part in the tuning. Both are written to the descriptor.
"""
function handle_calibrate(req::HTTP.Request, app::AppState, index::String)
    haskey(app.handles, index) || return json_response(404, Dict("error" => "dataset_not_found"))
    engine = app.handles[index].engine

    engine.backend.index isa SimilaritySearch.SearchGraph || return json_response(400, Dict(
        "error" => "calibrate requires a searchgraph (approximate dense) index"
    ))
    length(engine.backend.index) == 0 && return json_response(400, Dict("error" => "index has no data to calibrate against"))

    data = read_body(req, "a calibration", "minrecall", "numqueries", "ksearch", "queries", "tradeoff", "transition";
                     removed=("partition",))
    data isa HTTP.Response && return data
    minrecall = Float64(get(data, "minrecall", 0.9))
    numqueries = Int(get(data, "numqueries", 64))
    ksearch = Int(get(data, "ksearch", 10))
    queries = get(data, "queries", nothing)
    tradeoff = get(data, "tradeoff", 1.5)
    tradeoff isa Real || return json_response(400, Dict("error" => "'tradeoff' must be a number"))
    transition = get(data, "transition", [-1, 1])
    transition isa AbstractVector && length(transition) == 2 && all(x -> x isa Real, transition) ||
        return json_response(400, Dict("error" => "'transition' must be a pair of numbers [lo, hi]"))
    transition = (Float64(transition[1]), Float64(transition[2]))

    cal = try
        only(SSE.calibrate!(app.handles[index]; levels=minrecall, numqueries, ksearch, queries, tradeoff, transition))
    catch e
        e isa SSE.EngineError || rethrow()
        return engine_error_response(e)
    end
    baseline, calibration = _calibration_response(cal)
    _update_descriptor!(app, index, Dict("beamsearch_baseline" => baseline, "calibration" => calibration))

    return json_response(200, Dict("status" => "calibrated", "id" => index, "baseline" => baseline,
                                   "calibration" => calibration))
end

function handle_ftsearch(req::HTTP.Request, app::AppState, index::String)
    haskey(app.handles, index) || return json_response(404, Dict("error" => "dataset_not_found"))
    engine = app.handles[index].engine
    dataset = app.handles[index].project

    data = read_object(req, "a text search")
    data isa HTTP.Response && return data
    bad_k = check_search_k(app, (index,), data)
    bad_k === nothing || return bad_k
    bad = check_fields(data, "a text search", "text", "k", "filter"; removed=("partition",))
    bad === nothing || return bad
    haskey(data, "text") || return json_response(400, Dict("error" => "ftsearch requires a 'text' field"))
    data["text"] isa AbstractString || return json_response(400, Dict("error" => "'text' must be a string"))
    k = Int(get(data, "k", 10))

    hits = try
        filter = _filter_predicate(get(data, "filter", nothing))
        _with_query_slot(app) do
            _run_search(app.handles[index], index, req, data["text"], k; text=true, filter,
                        metrics=app.metrics)
        end
    catch e
        e isa SSE.EngineError || rethrow()
        return engine_error_response(e)
    end
    results, insufficient = _format_results(hits, k)
    body = Dict{String, Any}("status" => "searched", "id" => index, "results" => results)
    insufficient && (body["insufficient_results"] = true)
    return json_response(200, body)
end

"""
    handle_delete_item(req, app, index)

Soft-deletes a document (CHANGELOG.md §1): marks its `doc_id` in the engine's tombstone set
so future searches exclude it, without removing it from the underlying index.

The engine writes the deletion mark to storage as part of the call, which is what makes it
visible to a CLI `rebuild`. That command is the one that removes deleted items, and it runs
as a separate subprocess that reads only what is on disk.
"""
function handle_delete_item(req::HTTP.Request, app::AppState, index::String)
    haskey(app.handles, index) || return json_response(404, Dict("error" => "dataset_not_found"))
    data = read_body(req, "a delete", "_id")
    data isa HTTP.Response && return data
    haskey(data, "_id") || return json_response(400, Dict(
        "error" => "delete requires an '_id' field: the internal identifier of the item, as reported by search and fetch"))

    _id = Int(data["_id"])
    # `delete_item!` persists the deletion mark itself. This handler used to write a snapshot
    # file afterwards, which was necessary only while the engine did not persist its own state.
    try
        SSE.delete_item!(app.handles[index], _id)
    catch e
        e isa SSE.EngineError || rethrow()
        return engine_error_response(e)
    end

    # No ctx/timing ceremony here (unlike search/append) -- a soft-delete doesn't evaluate
    # any distances, so log_operation directly rather than through log_request!.
    Telemetry.log_operation(app.handles[index].project, "delete", Dict{String, Any}("index_uuid" => index, "_id" => _id);
                            metrics=app.metrics)

    return json_response(200, Dict("status" => "soft_deleted", "id" => index, "_id" => _id))
end

"""
    handle_fetch(req, app, index)

`POST /api/v1/datasets/{id}/fetch` (CHANGELOG.md §5.1): the items with the given `ids`, through
the engine's `fetch_items`. An id is an internal `_id` or a `doc_id`. An id that matches no item
is left out, and a `doc_id` that several items have returns all of them, in ascending order of
`_id`. Each result has `_id`, `doc_id`, `keywords` and the payload of the item, in the shape of
[`wire_stored_item`](@ref).
"""
function handle_fetch(req::HTTP.Request, app::AppState, index::String)
    haskey(app.handles, index) || return json_response(404, Dict("error" => "dataset_not_found"))

    data = read_body(req, "a fetch", "ids")
    data isa HTTP.Response && return data
    ids = get(data, "ids", [])
    ids isa AbstractVector || return json_response(400, Dict("error" => "'ids' must be a list of ids"))

    items = try
        SSE.fetch_items(app.handles[index], ids)
    catch e
        e isa SSE.EngineError || rethrow()
        return engine_error_response(e)
    end
    return json_response(200, Dict("status" => "fetched", "id" => index, "results" => map(wire_stored_item, items)))
end

"""
    rrf_fuse(rank_lists; k=60) -> (ids, scores)

Reciprocal Rank Fusion (CHANGELOG.md §6): combines several already-ranked (best-first) id
lists into one score per id, `sum(1 / (rank + k))` across the lists it appears in.
"""
function rrf_fuse(rank_lists::Vector; k::Int=60)
    scores = Dict{Int32, Float64}()
    for ranks in rank_lists
        for (i, id) in enumerate(ranks)
            scores[id] = get(scores, id, 0.0) + 1.0 / (i + k)
        end
    end
    ids = sort(collect(keys(scores)); by=id -> -scores[id])
    return ids, scores
end

"""
    handle_hybrid_search(req, app)

Fuses a dense (`dense_index`) and lexical (`lexical_index`) search over the same shared
`doc_id` space via RRF (CHANGELOG.md §6), hydrating metadata once at the end from whichever of
the two datasets actually has it for a given id.
"""
function handle_hybrid_search(req::HTTP.Request, app::AppState)
    data = read_object(req, "a hybrid search")
    data isa HTTP.Response && return data
    bad = check_page_size(data)
    bad === nothing || return bad
    bad = check_fields(data, "a hybrid search", "dense_index", "lexical_index", "vector", "text", "k")
    bad === nothing || return bad
    dense_id = get(data, "dense_index", nothing)
    lexical_id = get(data, "lexical_index", nothing)
    (dense_id === nothing || lexical_id === nothing) &&
        return json_response(400, Dict("error" => "hybrid_search requires 'dense_index' and 'lexical_index'"))
    (haskey(app.handles, dense_id) && haskey(app.handles, lexical_id)) ||
        return json_response(404, Dict("error" => "dataset_not_found"))

    bad_k = check_search_k(app, (dense_id, lexical_id), data)
    bad_k === nothing || return bad_k
    k = Int(get(data, "k", 10))

    # One slot for the request, not one per search it runs: a request that took two would
    # deadlock against itself on a server whose bound is one.
    dense_hits, lexical_hits = try
        _with_query_slot(app) do
            (haskey(data, "vector") ? SSE.search(app.handles[dense_id], convert(Vector{Float32}, data["vector"]), k) : SSE.SearchResult[],
             haskey(data, "text") ? SSE.ftsearch(app.handles[lexical_id], data["text"], k) : SSE.SearchResult[])
        end
    catch e
        e isa SSE.EngineError || rethrow()
        return engine_error_response(e)
    end

    fused_ids, scores = rrf_fuse([Int32[h._id for h in dense_hits], Int32[h._id for h in lexical_hits]])
    top_ids = first(fused_ids, min(k, length(fused_ids)))

    results = Any[]
    for id in top_ids
        record = Project.get_metadata(app.handles[dense_id].project, id)
        record === nothing && (record = Project.get_metadata(app.handles[lexical_id].project, id))
        push!(results, Dict("doc_id" => record === nothing ? nothing : record.doc_id,
                            "_id" => id, "score" => scores[id]))
    end

    return json_response(200, Dict("status" => "searched", "results" => results))
end

# ==========================================
# Jobs Endpoints
# ==========================================

"""
    HEAVY_JOB_KINDS

Job kinds this pass actually implements as real CLI subcommands (`src/cli_handlers.jl`'s
`execute_allknn`/`execute_fft`/`execute_neardup`/`execute_hsp`/`execute_dump`/
`execute_load`), as opposed to arbitrary kinds only reachable via an explicit `"command"`
array (see `handle_submit_job`). `dump`/`load` complete CHANGELOG.md §5.5's job-kind enum --
chunk 10 shipped them as CLI-only; this pass adds the `POST /api/v1/jobs/dump|load`
surface on top of the same `execute_dump`/`execute_load` CLI functions, unchanged.
"""
const HEAVY_JOB_KINDS = ("allknn", "fft", "neardup", "hsp", "dump", "load")

"The fields of the body of `POST /api/v1/jobs/{kind}` for each kind of [`HEAVY_JOB_KINDS`](@ref)."
const JOB_FIELDS = Dict{String,Tuple}(
    "allknn" => ("dataset", "k"), "fft" => ("dataset", "k"), "neardup" => ("dataset", "epsilon"),
    "hsp" => ("dataset", "queries", "k"), "dump" => ("dataset",), "load" => ("bundle", "dataset"))

"""
    build_heavy_job_command(kind, data, output_path, workdir) -> Union{Vector{String}, Nothing}

Translates a friendly JSON job-submission body (`{"dataset": ..., "k": ...}`) into the
exact CLI args `Executors.submit` will spawn for one of `HEAVY_JOB_KINDS`. Returns
`nothing` if a required field is missing, which the caller turns into a `400`.
"""
function build_heavy_job_command(kind::String, data::AbstractDict, output_path::String, workdir::String)
    haskey(data, "dataset") || return nothing
    dataset = string(data["dataset"])

    if kind == "allknn"
        k = string(get(data, "k", 10))
        return ["allknn", "--dataset", dataset, "--k", k, "--output", output_path, "--workdir", workdir]
    elseif kind == "fft"
        haskey(data, "k") || return nothing
        return ["fft", "--dataset", dataset, "--k", string(data["k"]), "--output", output_path, "--workdir", workdir]
    elseif kind == "neardup"
        haskey(data, "epsilon") || return nothing
        return ["neardup", "--dataset", dataset, "--epsilon", string(data["epsilon"]), "--output", output_path, "--workdir", workdir]
    elseif kind == "hsp"
        haskey(data, "queries") || return nothing
        k = string(get(data, "k", 10))
        return ["hsp", "--dataset", dataset, "--queries", string(data["queries"]), "--k", k, "--output", output_path, "--workdir", workdir]
    elseif kind == "dump"
        # `dataset` here is the source dataset being exported. `output_path` (computed by
        # the caller, guaranteed not to already exist) doubles as the bundle *directory*
        # `execute_dump` creates -- unlike every other HEAVY_JOB_KINDS result, this one is
        # a directory holding `manifest.toml`, `tree/` and `mapped/` (PLAN.md §5.19), not a
        # single file (see `handle_get_job_result`'s `isdir` branch).
        return ["dump", "--dataset", dataset, "--workdir", workdir, "--output", output_path]
    elseif kind == "load"
        # `dataset` here is the *target* dataset id being created (must not already exist
        # under `workdir` -- `execute_load` itself enforces that). `output_path` is unused;
        # the real result is the new dataset directory itself (see `handle_submit_job`'s
        # kind == "load" branch for its `result_ref`).
        haskey(data, "bundle") || return nothing
        return ["load", "--bundle", string(data["bundle"]), "--dataset", dataset, "--workdir", workdir]
    else
        return nothing
    end
end

"""
    handle_submit_job(req, app, kind)

Enqueues a job (CHANGELOG.md §5.5). Actual dispatch (`queued/` -> `running/` ->
`completed/`/`failed/`) is owned exclusively by the background loop started alongside the
server (`Executors.run_dispatcher!`), never by this handler.

Two ways to submit, in priority order: (1) an explicit `"command"` array in the body is
always honored as-is (the original, low-level escape hatch — `test_e2e.jl`'s `build` job
relies on this); (2) for `kind in HEAVY_JOB_KINDS`, a friendly params body
(`dataset`/`k`/`epsilon`/`queries`) is translated into the real CLI invocation via
`build_heavy_job_command`, with a `result_ref` pointing at the output file the CLI
subprocess will write passed into `Jobs.create_job!`'s `extra` so it's part of the job's
very first write (see that function's docstring for why a separate post-creation update
would race the dispatcher). `Jobs.finish_job!`'s `merge!`-based content update preserves
it through every later state transition, so `GET /api/v1/jobs/{id}/result` can serve it
once `status == completed` with no further plumbing. Anything else is a `400`.
"""
function handle_submit_job(req::HTTP.Request, app::AppState, kind::String)
    data = read_object(req, "a job")
    data isa HTTP.Response && return data

    if haskey(data, "command")
        # An explicit command is the whole request: the other fields belong to the form with a kind.
        bad = check_fields(data, "a job with 'command'", "command")
        bad === nothing || return bad
        data["command"] isa AbstractVector && all(x -> x isa AbstractString, data["command"]) ||
            return engine_error_response(SSE.InvalidOption(:command, "'command' is a list of strings"))
        command = String.(data["command"])
        job_id = Jobs.create_job!(app.job_mgr, kind, command)
        return json_response(202, Dict("status" => "accepted", "job_id" => job_id))
    end

    kind in HEAVY_JOB_KINDS || return json_response(400, Dict(
        "error" => "unsupported job kind '$kind' -- pass an explicit 'command' array, or use one of: $(join(HEAVY_JOB_KINDS, ", "))"
    ))
    bad = check_fields(data, "a job of the kind $kind", JOB_FIELDS[kind]...)
    bad === nothing || return bad

    results_dir = joinpath(app.workdir, "jobs", "results")
    mkpath(results_dir)
    job_id = Project.generate_id()
    output_path = joinpath(results_dir, "$(job_id).$(kind).result")

    command = build_heavy_job_command(kind, data, output_path, app.workdir)
    command === nothing && return json_response(400, Dict("error" => "missing required params for job kind '$kind'"))

    # The result of `load` is the dataset that it creates, not `output_path`, which
    # `build_heavy_job_command` does not put in the command of `load`. `result_ref` is the
    # directory of its tree, and `result_dataset` its id: `GET .../result` answers its descriptor.
    extra = Dict{String,Any}("result_ref" => output_path)
    if kind == "load"
        extra["result_ref"] = joinpath(datasets_root(app), string(data["dataset"]))
        extra["result_dataset"] = string(data["dataset"])
    end

    Jobs.create_job!(app.job_mgr, kind, command; id=job_id, extra)

    return json_response(202, Dict("status" => "accepted", "job_id" => job_id))
end

"""
    JOB_STATE_BY_NAME

Lowercase-name lookup for `Jobs.JobState`, so `handle_list_jobs`'s `?status=` query
param can resolve to the enum without hand-rolling a string-match chain.
"""
const JOB_STATE_BY_NAME = Dict(lowercase(string(s)) => s for s in instances(Jobs.JobState))

"""
    handle_list_jobs(req, app) -> HTTP.Response

`GET /api/v1/jobs?status=&kind=&offset=&limit=` (CHANGELOG.md §5.4/§5.5): lists jobs across
every spool state, optionally filtered to one `status` and/or one `kind`, paginated with
plain `offset`/`limit` (§5.4), which is cheap enough to recompute per request. Doesn't support CHANGELOG.md's `index_uuid` filter: job records in this pass
don't track which dataset/index they targeted as a queryable field, and adding that is
its own separate bookkeeping change, not part of this endpoint.
"""
function handle_list_jobs(req::HTTP.Request, app::AppState)
    params = read_query(req, "the list of jobs", "status", "kind", "offset", "limit")
    params isa HTTP.Response && return params

    states = (Jobs.Queued, Jobs.Running, Jobs.Blocked, Jobs.Completed, Jobs.Failed)
    if haskey(params, "status")
        haskey(JOB_STATE_BY_NAME, lowercase(params["status"])) || return json_response(400, Dict("error" => "unknown status '$(params["status"])'"))
        states = (JOB_STATE_BY_NAME[lowercase(params["status"])],)
    end
    kind_filter = get(params, "kind", nothing)

    entries = Any[]
    for state in states
        for id in Jobs.list_jobs(app.job_mgr, state)
            _, record = Jobs.get_job(app.job_mgr, id)
            record === nothing && continue
            kind_filter !== nothing && get(record, "kind", nothing) != kind_filter && continue
            push!(entries, Dict("id" => id, "kind" => get(record, "kind", nothing), "status" => lowercase(string(state))))
        end
    end

    total = length(entries)
    offset, limit = _parse_offset_limit(params, total)
    page = entries[(min(offset, total) + 1):min(offset + limit, total)]

    return json_response(200, Dict("status" => "ok", "jobs" => page, "total" => total, "offset" => offset, "limit" => limit))
end

function handle_get_job(req::HTTP.Request, app::AppState, job_id::String)
    state, record = Jobs.get_job(app.job_mgr, job_id)
    state === nothing && return json_response(404, Dict("error" => "not_found"))
    return json_response(200, Dict("status" => lowercase(string(state)), "job" => record))
end

"""
    handle_get_job_result(req, app, job_id)

`GET /api/v1/jobs/{job_id}/result` (CHANGELOG.md §5.5): sends back the raw file a completed
heavy job's CLI subprocess wrote, in parts and without reading it into memory, compressed with
gzip when the request accepts it (`file_response`, CHANGELOG.md §5.16) (see `handle_submit_job`'s `result_ref` bookkeeping).
`409` if the job hasn't reached `completed` yet, `404` if there's no `result_ref` at all
(e.g. a job submitted via the raw `"command"` escape hatch, which doesn't set one).

The `result_ref` of a `dump` job is a bundle directory (`manifest.toml`, `tree/` and
`mapped/`, PLAN.md §5.19), not a single file. It is not sent as one HTTP body: the bundle stays
on the file system that the server and the operator share. This answers a small JSON object,
`bundle_dir` and the parsed `manifest.toml`. The result of a `load` job is the dataset that it
created: this answers its descriptor, as JSON.
"""
function handle_get_job_result(req::HTTP.Request, app::AppState, job_id::String)
    state, record = Jobs.get_job(app.job_mgr, job_id)
    state === nothing && return json_response(404, Dict("error" => "not_found"))
    state === Jobs.Completed || return json_response(409, Dict("error" => "job not completed", "status" => lowercase(string(state))))

    result_ref = get(record, "result_ref", nothing)
    (result_ref === nothing || !ispath(result_ref)) && return json_response(404, Dict("error" => "result not found"))

    loaded_id = get(record, "result_dataset", nothing)
    if loaded_id !== nothing
        descriptor = stored_descriptor(app, String(loaded_id))
        descriptor === nothing && return json_response(404, Dict("error" => "result not found"))
        return json_response(200, descriptor)
    end
    if isdir(result_ref)
        manifest_path = joinpath(result_ref, "manifest.toml")
        manifest = isfile(manifest_path) ? TOML.parsefile(manifest_path) : nothing
        return json_response(200, Dict("bundle_dir" => result_ref, "manifest" => manifest))
    end

    # In parts, compressed while it is read when the request accepts gzip (CHANGELOG.md §5.16): the
    # result of a job can be larger than the memory a request should take.
    return file_response(req, result_ref)
end

"""
    handle_block_job(req, app, job_id) -> HTTP.Response

`POST /api/v1/jobs/{job_id}/block` (CHANGELOG.md §5.5, admin-only: `similarity-search-ctl
jobs block`): moves a *queued* job to `blocked/`, where the dispatcher never scans for
work -- distinct from `kill` (stops something already running) and the best-effort
`DELETE`. `404` if the job doesn't exist; `409` if it's not currently `queued` (e.g.
already running, or already blocked) since the request landed too late for a "pause
before it starts" operation to make sense.
"""
function handle_block_job(req::HTTP.Request, app::AppState, job_id::String)
    bad = read_body(req, "a block of a job")
    bad isa HTTP.Response && return bad
    state, _ = Jobs.get_job(app.job_mgr, job_id)
    state === nothing && return json_response(404, Dict("error" => "not_found"))
    state === Jobs.Queued || return json_response(409, Dict("error" => "job is not queued", "status" => lowercase(string(state))))
    Jobs.update_job_state!(app.job_mgr, job_id, Jobs.Queued, Jobs.Blocked)
    return json_response(200, Dict("status" => "blocked", "job_id" => job_id))
end

"""
    handle_resume_job(req, app, job_id) -> HTTP.Response

`POST /api/v1/jobs/{job_id}/resume` (CHANGELOG.md §5.5): the inverse of `handle_block_job` --
moves a `blocked` job back to `queued/`. `409` if it isn't currently `blocked`.
"""
function handle_resume_job(req::HTTP.Request, app::AppState, job_id::String)
    bad = read_body(req, "a resume of a job")
    bad isa HTTP.Response && return bad
    state, _ = Jobs.get_job(app.job_mgr, job_id)
    state === nothing && return json_response(404, Dict("error" => "not_found"))
    state === Jobs.Blocked || return json_response(409, Dict("error" => "job is not blocked", "status" => lowercase(string(state))))
    Jobs.update_job_state!(app.job_mgr, job_id, Jobs.Blocked, Jobs.Queued)
    return json_response(200, Dict("status" => "queued", "job_id" => job_id))
end

"""
    handle_kill_job(req, app, job_id) -> HTTP.Response

`POST /api/v1/jobs/{job_id}/kill` (CHANGELOG.md §5.5, admin-only): forcibly terminates a
*running* job via the `JobExecutor`'s `kill_job!(executor, handle)` (§5.5's `kill(handle)`
abstraction) and marks it `failed` with `error: "killed by operator"`. Unlike `DELETE`
(best-effort, only for a not-yet-started job), this is the explicit, always-available
override for a job already consuming the reserved compute pool. `409` if the job isn't
currently `running` (nothing to kill) -- including the race where the dispatcher's own
poll loop finishes the job (naturally, right as this request lands) before `finish_job!`
below gets to run: that raises inside `Jobs.update_job_content!` (the record is no longer
in `running/`), caught here and reported as the same `409` rather than a `500`.
"""
function handle_kill_job(req::HTTP.Request, app::AppState, job_id::String)
    bad = read_body(req, "a kill of a job")
    bad isa HTTP.Response && return bad
    state, record = Jobs.get_job(app.job_mgr, job_id)
    state === nothing && return json_response(404, Dict("error" => "not_found"))
    state === Jobs.Running || return json_response(409, Dict("error" => "job is not running", "status" => lowercase(string(state))))

    handle = get(record, "executor_handle", "")
    Executors.kill_job!(app.executor, handle)
    try
        Jobs.finish_job!(app.job_mgr, job_id, false; error="killed by operator")
    catch
        return json_response(409, Dict("error" => "job finished before it could be killed"))
    end
    return json_response(200, Dict("status" => "killed", "job_id" => job_id))
end

"""
    handle_delete_job(req, app, job_id) -> HTTP.Response

`DELETE /api/v1/jobs/{job_id}` (CHANGELOG.md §5.5): best-effort cancellation of a job that
hasn't started running yet -- moves it straight to `failed/` with `error: "cancelled by
operator"` via `Jobs.cancel_job!`. Distinct from `kill` (`POST .../kill`), the only way to
stop an already-`running` job: `DELETE` against a running or already-finished job is a
`409`, not a silent no-op and not a fallback to killing it (CHANGELOG.md §1's own note
explicitly separates the two). Guards the same dispatcher race `handle_kill_job` already
does above (the job transitions `queued/` -> `running/` in the same instant this request
lands) with a `try`/`catch`, reported as the same `409` rather than a `500`.
"""
function handle_delete_job(req::HTTP.Request, app::AppState, job_id::String)
    result = try
        Jobs.cancel_job!(app.job_mgr, job_id)
    catch
        :not_cancellable
    end
    result === :not_found && return json_response(404, Dict("error" => "not_found"))
    result === :not_cancellable && return json_response(409, Dict("error" => "job is already running or finished -- use kill to terminate a running job"))
    return json_response(200, Dict("status" => "cancelled", "job_id" => job_id))
end

"""
    handle_jobs_gc(req, app) -> HTTP.Response

`POST /api/v1/admin/jobs/gc` (CHANGELOG.md §5.5/§1's `similarity-search-ctl jobs gc`): purges
every `completed`/`failed` job record older than `retention_seconds` (`Jobs.purge_finished!`, default 24h, overridable in the body --
`{"retention_seconds": 3600}` -- since a fixed default would make this awkward to exercise
in a hardened test without actually waiting a day).
"""
function handle_jobs_gc(req::HTTP.Request, app::AppState)
    data = read_body(req, "a collection of jobs", "retention_seconds")
    data isa HTTP.Response && return data
    retention_seconds = get(data, "retention_seconds", 86400)

    jobs_purged = Jobs.purge_finished!(app.job_mgr; retention_seconds=retention_seconds)
    return json_response(200, Dict("status" => "ok", "jobs_purged" => jobs_purged))
end

# ==========================================
# Router Setup
# ==========================================

"""
    run_server(host::String, port::Int, app::AppState; async=false, gzip=DEFAULT_GZIP,
               gzip_min_bytes=DEFAULT_GZIP_MIN_BYTES)

Registers all HTTP routes and starts the Oxygen.jl server.

# Arguments
- `host::String`: The host to bind the server to (e.g., "127.0.0.1").
- `port::Int`: The port to listen on.
- `app::AppState`: The global application state.
- `async::Bool`: If `true`, returns immediately instead of blocking (used by tests).
- `gzip::Bool`: whether a response is compressed with gzip when the request accepts it
  (`[server] gzip`, CHANGELOG.md §5.16). See [`gzip_middleware`](@ref).
- `gzip_min_bytes::Integer`: the size from which a response body is compressed
  (`[server] gzip_min_bytes`).
"""
function run_server(host::String, port::Int, app::AppState; async::Bool=false, gzip::Bool=DEFAULT_GZIP,
                    gzip_min_bytes::Integer=DEFAULT_GZIP_MIN_BYTES)
    @get "/healthz" req -> handle_healthz(req)
    @get "/readyz" req -> handle_readyz(req, app)
    @get "/metrics" req -> handle_metrics(req, app)

    # Every route below answers whoever reaches the port: the server has no authentication
    # (see `_route`).
    @post "/api/v1/datasets" req -> _route(() -> handle_create_dataset(req, app))
    @get "/api/v1/datasets" req -> _route(() -> handle_list_datasets(req, app))
    @get "/api/v1/datasets/{id}/log" (req, id) -> _route(() -> handle_get_op_log(req, app, id))
    @get "/api/v1/datasets/{id}/vocab" (req, id) -> _route(() -> handle_get_vocab(req, app, id))
    @get "/api/v1/datasets/{id}" (req, id) -> _route(() -> handle_get_dataset(req, app, id))
    @delete "/api/v1/datasets/{id}" (req, id) -> _route(() -> handle_delete_dataset(req, app, id))

    @post "/api/v1/search/hybrid" req -> _route(() -> handle_hybrid_search(req, app))
    @post "/api/v1/datasets/{id}/append" (req, id) -> _route(() -> handle_append(req, app, id))
    @post "/api/v1/datasets/{id}/search" (req, id) -> _route(() -> handle_search(req, app, id))
    @post "/api/v1/datasets/{id}/calibrate" (req, id) -> _route(() -> handle_calibrate(req, app, id))
    @post "/api/v1/datasets/{id}/ftsearch" (req, id) -> _route(() -> handle_ftsearch(req, app, id))
    @post "/api/v1/datasets/{id}/delete" (req, id) -> _route(() -> handle_delete_item(req, app, id))
    @post "/api/v1/datasets/{id}/fetch" (req, id) -> _route(() -> handle_fetch(req, app, id))
    @get "/api/v1/datasets/{id}/exists" (req, id) -> _route(() -> handle_exists(req, app, id))

    # A job has no owner: any caller submits, reads, blocks, resumes, kills and deletes any job.
    @post "/api/v1/jobs/{kind}" (req, kind) -> _route(() -> handle_submit_job(req, app, kind))
    @post "/api/v1/jobs/{job_id}/block" (req, job_id) -> _route(() -> handle_block_job(req, app, job_id))
    @post "/api/v1/jobs/{job_id}/resume" (req, job_id) -> _route(() -> handle_resume_job(req, app, job_id))
    @post "/api/v1/jobs/{job_id}/kill" (req, job_id) -> _route(() -> handle_kill_job(req, app, job_id))
    @delete "/api/v1/jobs/{job_id}" (req, job_id) -> _route(() -> handle_delete_job(req, app, job_id))
    @get "/api/v1/jobs/{job_id}/result" (req, job_id) -> _route(() -> handle_get_job_result(req, app, job_id))
    @get "/api/v1/jobs/{job_id}" (req, job_id) -> _route(() -> handle_get_job(req, app, job_id))
    @get "/api/v1/jobs" req -> _route(() -> handle_list_jobs(req, app))


    @post "/api/v1/admin/jobs/gc" req -> _route(() -> handle_jobs_gc(req, app))
    @post "/api/v1/admin/datasets/{id}/unload" (req, id) -> _route(() -> handle_unload_dataset(req, app, id))
    @post "/api/v1/admin/datasets/{id}/reload" (req, id) -> _route(() -> handle_reload_dataset(req, app, id))

    # Followers (CHANGELOG.md §5.12). `{f}` is a follower name,
    # or `name=value` for one partition.
    @post "/api/v1/datasets/{id}/followers" (req, id) -> _route(() -> handle_create_follower(req, app, id))
    @get "/api/v1/datasets/{id}/followers" (req, id) -> _route(() -> handle_list_followers(req, app, id))
    @get "/api/v1/datasets/{id}/followers/{f}" (req, id, f) -> _route(() -> handle_get_follower(req, app, id, f))
    @delete "/api/v1/datasets/{id}/followers/{f}" (req, id, f) -> _route(() -> handle_delete_follower(req, app, id, f))
    @post "/api/v1/datasets/{id}/followers/{f}/sync" (req, id, f) -> _route(() -> handle_sync_follower(req, app, id, f))
    @post "/api/v1/datasets/{id}/followers/{f}/rebuild" (req, id, f) -> _route(() -> handle_rebuild_follower(req, app, id, f))
    @get "/api/v1/datasets/{id}/followers/{f}/partitions" (req, id, f) -> _route(() -> handle_follower_partitions(req, app, id, f))
    @post "/api/v1/datasets/{id}/followers/{f}/search" (req, id, f) -> _route(() -> handle_follower_search(req, app, id, f))
    @post "/api/v1/datasets/{id}/followers/{f}/ftsearch" (req, id, f) -> _route(() -> handle_follower_ftsearch(req, app, id, f))
    @get "/api/v1/datasets/{id}/followers/{f}/postings" (req, id, f) -> _route(() -> handle_follower_postings(req, app, id, f))
    @get "/api/v1/datasets/{id}/postings" (req, id) -> _route(() -> handle_postings(req, app, id))
    @get "/api/v1/datasets/{id}/group" (req, id) -> _route(() -> handle_get_group(req, app, id))
    # The plugins of this process (CHANGELOG.md §5.13): the configuration of the server, not data.
    @get "/api/v1/plugins" req -> _route(() -> handle_list_plugins(req, app))

    println("Starting SimilaritySearchServer at http://$host:$port")
    serve(host=host, port=port, async=async, middleware=gzip ? [gzip_middleware(gzip_min_bytes)] : [])
end


"""
    parse_index_kind(kind::AbstractString) -> Symbol

What a dataset of the wire's `index_kind` holds: `:dense` (`searchgraph`, `exhaustive_search`,
`parallel_exhaustive_search`), `:text` (`bm25_invfile`, `invfile`) or `:sparse`
(`sparse_invfile`). Raises [`SSE.UnknownBackend`](@ref) for any other name, so a handler reports
it the same way it reports any other invalid request.
"""
function parse_index_kind(kind::AbstractString)
    kind in ("searchgraph", "exhaustive_search", "parallel_exhaustive_search") && return :dense
    kind in ("bm25_invfile", "invfile") && return :text
    kind == "sparse_invfile" && return :sparse
    throw(SSE.UnknownBackend("unknown index kind $(repr(kind)); expected searchgraph, " *
        "exhaustive_search, parallel_exhaustive_search, bm25_invfile, invfile or sparse_invfile"))
end

"The directory every dataset of this server lives under."
datasets_root(app::AppState) = joinpath(app.workdir, "datasets")

"""
    dataset_spec(index_kind, distance, dimension, storage) -> SSE.ProjectSpec

The project specification of a dataset created with the wire's `index_kind`, `distance` (a name
for [`parse_distance`](@ref), or `nothing`), `dimension` (an integer, or `nothing`) and
`storage` (the object that [`parse_storage`](@ref) reads, or `nothing`).

| `index_kind` | spec |
|---|---|
| `searchgraph` | `DenseVectors(distance; index=Graph())` |
| `exhaustive_search` | `DenseVectors(distance; index=Exhaustive())` |
| `parallel_exhaustive_search` | `DenseVectors(distance; index=Exhaustive(parallel=true))` |
| `bm25_invfile` | `TextDocuments(FitFromCorpus(TextConfig()))`; `distance` is not used |
| `invfile` | `TextDocuments(FitFromCorpus(TextConfig()); index=VectorSpace(distance=distance))` |
| `sparse_invfile` | `SparseVectors(dimension, distance)` |

A dense dataset without `distance` uses `SqL2`, and a sparse or a weighted text one `NormCosine`.
A text dataset is fitted from its own corpus: the HTTP API has no way to send a profile yet.
`dimension` is required for `sparse_invfile` and refused for the others, with
[`SSE.InvalidOption`](@ref). `storage` applies only to the three dense kinds; the others refuse
it with [`SSE.InvalidOption`](@ref).
"""
function dataset_spec(kind::AbstractString, distance, dimension, storage)
    payload = parse_index_kind(kind)
    dist = parse_distance(distance)
    storage === nothing || payload === :dense ||
        throw(SSE.InvalidOption(:storage, "'storage' applies to a dense dataset (searchgraph, exhaustive_search or " *
            "parallel_exhaustive_search); $kind does not take one"))
    if payload === :sparse
        dimension isa Integer ||
            throw(SSE.InvalidOption(:dimension, "a sparse dataset needs an integer 'dimension': an inverted file " *
                "is a fixed array of posting lists, so it has to be sized before the first item"))
        return SSE.SparseVectors(dimension, something(dist, SimilaritySearch.Dist.NormCosine()))
    end
    dimension === nothing ||
        throw(SSE.InvalidOption(:dimension, "'dimension' only applies to a sparse dataset (sparse_invfile); " *
            "$kind does not take one"))
    if payload === :text
        model = SSE.FitFromCorpus(TextSearch.TextConfig())
        kind == "bm25_invfile" && return SSE.TextDocuments(model)
        return SSE.TextDocuments(model; index=SSE.VectorSpace(distance=something(dist, SimilaritySearch.Dist.NormCosine())))
    end
    index = kind == "searchgraph" ? SSE.Graph() : SSE.Exhaustive(parallel=kind == "parallel_exhaustive_search")
    return SSE.DenseVectors(something(dist, SimilaritySearch.Dist.SqL2()); index, storage=parse_storage(storage))
end

# --- The storage of a dense dataset (CHANGELOG.md §5.14) ---------------------------------------

# The fields of each kind of storage on the wire, besides `kind`.
const STORAGE_FIELDS = Dict{String,Vector{String}}(
    "float32" => String[],
    "quantized" => ["bits", "range", "minmax", "samplesize", "rotation", "keep_vectors"],
    "sketched" => ["hyperplanes", "bits", "rerank", "keep_vectors", "center", "samplesize", "hsel", "henc",
                   "entquantile", "anchorpolicy"],
)
const ROTATIONS = Dict{String,Any}("none" => SSE.NoRotation(), "qr" => SSE.QRRotation(), "hadamard" => SSE.HadamardRotation())

function _storage_value(d::AbstractDict, name::String, ::Type{T}, what::String) where {T}
    v = d[name]
    v isa T && !(T === Integer && v isa Bool) ||
        throw(SSE.InvalidOption(:storage, "'storage.$name' must be $what; got $(repr(v))"))
    return v
end

"""
    parse_storage(raw) -> SSE.DenseStorage

The storage of a dense dataset from the `storage` object of `POST /api/v1/datasets`:

```json
{"kind": "float32"}
{"kind": "quantized", "bits": 8, "range": "global", "minmax": null, "samplesize": 4096,
 "rotation": "none", "keep_vectors": false}
{"kind": "sketched", "hyperplanes": 256, "bits": 8, "rerank": 0, "keep_vectors": false,
 "center": false, "samplesize": 16384, "hsel": 4096, "henc": 1024, "entquantile": 0.5,
 "anchorpolicy": "random"}
```

`nothing` is `{"kind": "float32"}`. Only `kind` is required. A field that is absent takes the
default of the engine's constructor: `SSE.Quantized`, `SSE.SQ`, `SSE.GlobalRange`,
`SSE.PerVectorRange` or `SSE.Sketched`. `range` is `global` or `per_vector`, and `minmax`, two
numbers, applies to `global`. `rotation` is `none`, `qr` or `hadamard`. `anchorpolicy` is
`random` or `extremal`. Raises [`SSE.InvalidOption`](@ref) for an unknown kind or field, a value
of the wrong type, or a value that the constructor refuses.
"""
function parse_storage(raw)
    raw === nothing && return SSE.Float32Vectors()
    raw isa AbstractDict || throw(SSE.InvalidOption(:storage,
        "'storage' is an object with a 'kind': float32, quantized or sketched; got $(repr(raw))"))
    d = Dict{String,Any}(String(k) => v for (k, v) in raw)
    kind = get(d, "kind", nothing)
    fields = kind isa AbstractString ? get(STORAGE_FIELDS, kind, nothing) : nothing
    fields === nothing && throw(SSE.InvalidOption(:storage,
        "'storage.kind' must be float32, quantized or sketched; got $(repr(kind))"))
    unknown = sort!([k for k in keys(d) if k != "kind" && !(k in fields)])
    isempty(unknown) || throw(SSE.InvalidOption(:storage, "the storage $kind has no field(s) $(join(unknown, ", ")); " *
        (isempty(fields) ? "it takes none" : "it takes $(join(fields, ", "))")))
    kind == "float32" && return SSE.Float32Vectors()
    int(name) = _storage_value(d, name, Integer, "an integer")
    bool(name) = _storage_value(d, name, Bool, "true or false")
    str(name) = _storage_value(d, name, AbstractString, "a string")
    kw = Dict{Symbol,Any}()
    if kind == "quantized"
        range_kw = Dict{Symbol,Any}()
        haskey(d, "samplesize") && (range_kw[:samplesize] = int("samplesize"))
        if haskey(d, "minmax") && d["minmax"] !== nothing
            mm = d["minmax"]
            mm isa AbstractVector && length(mm) == 2 && all(x -> x isa Real && !(x isa Bool), mm) ||
                throw(SSE.InvalidOption(:storage, "'storage.minmax' must be two numbers [lo, hi]; got $(repr(mm))"))
            range_kw[:minmax] = (mm[1], mm[2])
        end
        range = haskey(d, "range") ? str("range") : "global"
        range in ("global", "per_vector") ||
            throw(SSE.InvalidOption(:storage, "'storage.range' must be global or per_vector; got $(repr(range))"))
        range == "per_vector" && haskey(range_kw, :minmax) &&
            throw(SSE.InvalidOption(:storage, "'storage.minmax' applies to the range global, not to per_vector"))
        sq_kw = Dict{Symbol,Any}()
        isempty(range_kw) && !haskey(d, "range") ||
            (sq_kw[:range] = range == "global" ? SSE.GlobalRange(; range_kw...) : SSE.PerVectorRange(; range_kw...))
        sq = haskey(d, "bits") ? SSE.SQ(int("bits"); sq_kw...) : SSE.SQ(; sq_kw...)
        if haskey(d, "rotation")
            r = str("rotation")
            haskey(ROTATIONS, r) || throw(SSE.InvalidOption(:storage,
                "'storage.rotation' must be none, qr or hadamard; got $(repr(r))"))
            kw[:rotation] = ROTATIONS[r]
        end
        haskey(d, "keep_vectors") && (kw[:keep_vectors] = bool("keep_vectors"))
        return SSE.Quantized(sq; kw...)
    end
    for name in ("bits", "rerank", "samplesize", "hsel", "henc")
        haskey(d, name) && (kw[Symbol(name)] = int(name))
    end
    for name in ("keep_vectors", "center")
        haskey(d, name) && (kw[Symbol(name)] = bool(name))
    end
    haskey(d, "entquantile") && (kw[:entquantile] = _storage_value(d, "entquantile", Real, "a number"))
    haskey(d, "anchorpolicy") && (kw[:anchorpolicy] = Symbol(str("anchorpolicy")))
    return haskey(d, "hyperplanes") ? SSE.Sketched(int("hyperplanes"); kw...) : SSE.Sketched(; kw...)
end

"""
    storage_dict(storage::SSE.DenseStorage) -> Dict

The wire form of the storage of a dense dataset, with every field, as
[`parse_storage`](@ref) reads it back.
"""
storage_dict(::SSE.Float32Vectors) = Dict{String,Any}("kind" => "float32")

function storage_dict(q::SSE.Quantized)
    r = q.quantizer.range
    glob = r isa SSE.GlobalRange
    Dict{String,Any}("kind" => "quantized", "bits" => q.quantizer.bits, "range" => glob ? "global" : "per_vector",
        "minmax" => glob && r.minmax !== nothing ? Float32[r.minmax...] : nothing, "samplesize" => r.samplesize,
        "rotation" => only(k for (k, v) in ROTATIONS if v == q.rotation), "keep_vectors" => q.keep_vectors)
end

storage_dict(s::SSE.Sketched) = Dict{String,Any}("kind" => "sketched", "hyperplanes" => s.hyperplanes,
    "bits" => s.bits, "rerank" => s.rerank, "keep_vectors" => s.keep_vectors, "center" => s.center,
    "samplesize" => s.samplesize, "hsel" => s.hsel, "henc" => s.henc, "entquantile" => s.entquantile,
    "anchorpolicy" => String(s.anchorpolicy))

"""
    encoder_dict(handle) -> Union{Dict, Nothing}

The encoder of a quantized or sketched dataset, from `SSE.quantizer_info` or `SSE.sketch_info`:
whether it is `fitted`, the `dimension` of the vectors, the `min` and `max` of its range, the
`bytes_per_vector` of a code, and for sketches the `bytes_on_disk_per_vector` with the kept
vectors. `staged` is the number of appended vectors that are not encoded yet: a sketched
dataset keeps its first 64 vectors staged until it has more. `nothing` for a dataset that
stores `Float32` vectors or is not dense.
"""
function encoder_dict(handle)
    SSE.project_spec(handle) isa SSE.DenseVectors || return nothing
    q = SSE.quantizer_info(handle)
    s = q === nothing ? SSE.sketch_info(handle) : nothing
    info = something(q, s, Some(nothing))
    info === nothing && return nothing
    d = Dict{String,Any}("fitted" => info.fitted, "dimension" => info.dimension, "min" => info.min,
                         "max" => info.max, "bytes_per_vector" => info.bytes_per_vector,
                         "staged" => handle.engine.quant.npending)
    s === nothing || (d["bytes_on_disk_per_vector"] = s.bytes_on_disk_per_vector)
    return d
end

"""
    engine_error_response(e::SSE.EngineError) -> HTTP.Response

The whole error boundary, in one table: an engine error becomes a status code by its
*category*, never by its message.

- [`SSE.NotFound`](@ref) -> 404. Something named does not exist.
- [`SSE.ConflictingState`](@ref) -> 409. The project is real and the request is fine, but the
  project is not in a state that can serve it (a staged backlog, an untrained profile).
  Retrying after the state changes works, which is what makes this a 409 and not a 400.
- [`SSE.InvalidRequest`](@ref) -> 400. Retrying unchanged cannot help.
- [`SSE.StorageFailure`](@ref) -> 500. Not the caller's fault.

The body carries `error` (the message, for a human) and `kind` (the concrete type name, for a
client that wants to branch without parsing prose).
"""
function engine_error_response(e::SSE.EngineError)
    status = e isa SSE.NotFound ? 404 :
             e isa SSE.ConflictingState ? 409 :
             e isa SSE.InvalidRequest ? 400 : 500
    json_response(status, Dict("error" => sprint(showerror, e), "kind" => string(nameof(typeof(e)))))
end

"""
    parse_distance(name::Union{AbstractString,Nothing}) -> Union{SimilaritySearch.PreMetric,Nothing}

The distance that a wire name selects: `l2` and `sql2` give `SqL2`, and `cosine`, `normcosine`,
`angle` and `normangle` give the distance of the same name. The name is not case sensitive.
`nothing` and the empty string give `nothing`, which lets [`dataset_spec`](@ref) choose the
default distance of the dataset kind. Another name raises [`SSE.InvalidOption`](@ref).

`jaccard` was listed here until 2026-11-23, and it named a type that SimilaritySearch does not
have, so a dataset created with it failed with a 500. The Jaccard distance of SimilaritySearch
is between sets, and the keyword followers have it (CHANGELOG.md §5.12).
"""
function parse_distance(dist::Union{AbstractString,Nothing})
    dist === nothing && return nothing
    d = lowercase(dist)
    d == "l2" && return SimilaritySearch.Dist.SqL2() # Use SqL2 everywhere L2 was asked for
    d == "sql2" && return SimilaritySearch.Dist.SqL2()
    d == "cosine" && return SimilaritySearch.Dist.Cosine()
    d == "normcosine" && return SimilaritySearch.Dist.NormCosine()
    d == "angle" && return SimilaritySearch.Dist.Angle()
    d == "normangle" && return SimilaritySearch.Dist.NormAngle()
    d == "" && return nothing # Some places pass empty string
    throw(SSE.InvalidOption(:distance, "unknown distance $(repr(dist)); expected l2, sql2, cosine, normcosine, angle or normangle"))
end
include("plugins.jl")
include("followers_api.jl")
include("compression.jl")

end # module
