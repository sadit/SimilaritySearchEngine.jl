# CLI operations
using JSON
using TOML
using HTTP
using Dates
import SHA
using SparseArrays: SparseArrays

# The value of `build --storage`: a JSON object, as the `storage` field of `POST /api/v1/datasets`.
function _storage_arg(arg)
    arg === nothing && return nothing
    try
        return JSON.parse(codeunits(arg); dicttype=Dict{String,Any})
    catch e
        e isa Union{ArgumentError,MethodError} || rethrow()
        throw(SSE.InvalidOption(:storage, "--storage is a JSON object, such as '{\"kind\": \"quantized\", \"bits\": 4}'; " *
                                          "got $(repr(arg))"))
    end
end

"""
    cli_exit_code(e::SSE.EngineError) -> Cint

The CLI half of the error boundary (the HTTP half is `Server.engine_error_response`): an
engine error becomes an exit code by its *category*, so a shell script can branch on why a
command failed without reading its output.

    2  an invalid request -- wrong arguments, wrong kind of project. Retrying will not help.
    4  something named does not exist.
    5  a conflicting state -- a staged backlog, an untrained profile. The same command works
       once the project is in a different state.
    70 a storage failure (sysexits' EX_SOFTWARE): stored data this version cannot read.

`1` stays what it always was here: this command's own refusal, decided before the engine was
ever called (no such dataset directory, unreadable input file).
"""
cli_exit_code(e::SSE.EngineError) =
    Cint(e isa SSE.NotFound ? 4 :
         e isa SSE.ConflictingState ? 5 :
         e isa SSE.InvalidRequest ? 2 : 70)

"The `--config` file of the running command, named by the message of a plugin that is not loaded (CHANGELOG.md §5.13)."
const CLI_CONFIG = Ref{String}("config.toml")

"""
    @cli_engine_call expr

Runs an engine call, and on an [`SSE.EngineError`](@ref) prints it and evaluates to the exit
code [`cli_exit_code`](@ref) gives it. Use it as

    value = @cli_engine_call SSE.allknn(handle; k=k)
    value isa Cint && return value

which keeps the mapping in one place instead of a `try`/`catch` at every command.
"""
macro cli_engine_call(expr)
    quote
        try
            $(esc(expr))
        catch e
            e isa SSE.EngineError || rethrow()
            println("Error: ", sprint(showerror, e))
            e isa SSE.PluginNotLoaded && println("similarity-search loads the plugins of the [plugins] section of ",
                "the file of --config: ", CLI_CONFIG[], isfile(CLI_CONFIG[]) ? "" : ", which does not exist")
            cli_exit_code(e)
        end
    end
end

function execute_build(cmd_args::Dict)
    project_id = cmd_args["dataset"]
    input_file = cmd_args["input"]
    index_kind = cmd_args["index-kind"]
    distance = cmd_args["distance"]
    workdir = cmd_args["workdir"]
    max_k = something(get(cmd_args, "max-k", nothing), Server.DEFAULT_MAX_K)
    max_k >= 1 || SSE.Errors.invalid_option(:max_k, "--max-k must be a positive integer; got $max_k")

    println("Building index '$index_kind' for dataset '$project_id'")

    spec = @cli_engine_call Server.dataset_spec(index_kind, distance, nothing, _storage_arg(get(cmd_args, "storage", nothing)))
    spec isa Cint && return spec
    # The items are read before the project is created, so that a line that the engine refuses
    # leaves no dataset behind.
    kind = Server.parse_index_kind(index_kind)
    items = @cli_engine_call _read_items(kind, input_file)
    items isa Cint && return items
    # `create_project` writes over nothing: a dataset that exists is refused, with exit code 2.
    handle = @cli_engine_call SSE.create_project(workdir, project_id, spec)
    handle isa Cint && return handle

    inserted = isempty(items) ? 0 : SSE.append_items!(handle, items)
    inserted > 0 && SSE.index!(handle)
    # The project persists itself, which is also why `search`, `describe` and every job below
    # reopen it instead of reading a separate file. The descriptor, in the tree of the dataset
    # (PLAN.md §5.19), holds what the project does not: `max_k` (CHANGELOG.md §5.16), which `dump`
    # and `load` carry to a server.
    DatasetTree.write_descriptor!(DatasetTree.tree_of(handle), Dict(
        "id" => project_id, "index_kind" => index_kind, "distance" => distance,
        "created_at" => string(now(UTC)), "edit_correction" => false, "max_k" => max_k))
    SSE.close_project!(handle)

    println("Successfully built index with $inserted items. Saved to $(joinpath(workdir, project_id))")
    return 0
end

"""
    _json_line(line, n, file) -> Dict{String,Any}

Line `n` of the JSON lines file `file` as an object. A line that is not a JSON object raises
`SSE.InvalidOption`, with the number of the line.
"""
function _json_line(line::AbstractString, n::Integer, file::AbstractString)
    obj = try
        JSON.parse(codeunits(line); dicttype=Dict{String,Any})
    catch e
        e isa ArgumentError || rethrow()
        throw(SSE.InvalidOption(:input, "line $n of $file is not JSON: $(sprint(showerror, e))"))
    end
    obj isa AbstractDict || throw(SSE.InvalidOption(:input, "line $n of $file is not a JSON object"))
    return obj
end

"""
    _check_line_fields(obj, n, file, what, needed, optional=()) -> obj

Checks the fields of line `n` of `file`: it has every field of `needed`, and no field besides
`needed` and `optional`. The command lines ignore no field of an input line, as the server
ignores none of a request. Raises `SSE.InvalidOption` with the number of the line.
"""
function _check_line_fields(obj::AbstractDict, n::Integer, file::AbstractString, what::AbstractString, needed, optional=())
    for field in sort!(String[string(k) for k in keys(obj)])
        field in needed || field in optional || throw(SSE.InvalidOption(Symbol(field),
            "line $n of $file: " * Server.field_error(what, field, (needed..., optional...)).msg))
    end
    for field in needed
        haskey(obj, field) || throw(SSE.InvalidOption(Symbol(field), "line $n of $file: $what needs '$field'"))
    end
    return obj
end

"""
    _read_items(kind, input_file) -> Vector{SSE.AbstractItem}

The items of the JSON lines of `input_file`, for a project that holds `kind` (`:dense`, `:text`
or `:sparse`). A line is an item of `append`: `Server._typed_item` reads it and refuses a field
that an item of `kind` does not have, and a line without what `kind` indexes. A line that it refuses
raises `SSE.InvalidOption`, with the number of the line. A blank line is skipped.
"""
function _read_items(kind::Symbol, input_file::AbstractString)
    items = SSE.AbstractItem[]
    for (n, line) in enumerate(eachline(input_file))
        isempty(strip(line)) && continue
        it = try
            Server._typed_item(kind, _json_line(line, n, input_file))
        catch e
            e isa SSE.InvalidOption && e.option !== :input || rethrow()
            throw(SSE.InvalidOption(e.option, "line $n of $input_file: $(e.msg)"))
        end
        push!(items, it)
    end
    return items
end

"""
    _open_handle(project_id, workdir; read_only=false, edit_correction=false) -> Union{Nothing, SSE.EmbeddedEngine}

Reopens a dataset by id, whichever of this codebase's two layouts it lives under --
`<workdir>/datasets/<id>` for one created over HTTP, `<workdir>/<id>` for one built by the
CLI. Prints an error and returns `nothing` when neither holds a database. The engine raises
its own error for a database that is not a dataset of this version, and for a tree without a
project (`UnknownProject`): a command wraps this call in `@cli_engine_call`, which gives each
one its exit code.

This replaced a snapshot file per dataset, written by `build` and by every HTTP append, and
read by each command that operated on a whole dataset. The engine persists its own index, so
that file was a second and older copy of state that already had a place to live, and a job
that ran before a snapshot had been written failed with "snapshot not found". The functions
that wrote and read it were removed on 2026-09-13, together with the `JLD2` dependency.
"""
function _open_handle(project_id::String, workdir::String; read_only::Bool=false, edit_correction::Bool=false)
    root = _dataset_root(project_id, workdir)
    if root === nothing
        println("Error: dataset '$project_id' not found under $workdir")
        return nothing
    end
    return SSE.open_project(root, project_id; read_only, runtime=SSE.Runtime(; edit_correction))
end

"""
    _dataset_root(project_id, workdir) -> Union{Nothing, String}

The directory that holds the tree of the dataset `project_id`: `<workdir>/datasets` for a
dataset of the server, `<workdir>` for one that `build` wrote, or `nothing` when neither holds
it. The tree is at `<root>/<id>` and its memory-mapped files at `<root>/<id>.mapped` (PLAN.md
§5.19).
"""
function _dataset_root(project_id::String, workdir::String)
    for root in (joinpath(workdir, "datasets"), workdir)
        DatasetTree.is_dataset_dir(root, project_id) && return root
    end
    return nothing
end

"""
    wire_kind(engine) -> String

The `index_kind` name this CLI and the HTTP API use for a project, read back from the open
project itself rather than from a descriptor file. The inverse of
`Server.parse_index_kind`.
"""
function wire_kind(engine)
    kind = SSE.payload_kind(engine)
    tag = SSE.IndexEngine.backend_tag(engine.backend)
    kind === :text && return tag === :bm25 ? "bm25_invfile" : "invfile"
    kind === :sparse && return "sparse_invfile"
    tag === :graph && return "searchgraph"
    tag === :parallel_exhaustive && return "parallel_exhaustive_search"
    return "exhaustive_search"
end

function execute_allknn(cmd_args::Dict)
    project_id = cmd_args["dataset"]
    k = cmd_args["k"]
    out_file = cmd_args["output"]
    workdir = cmd_args["workdir"]

    println("Running allknn on dataset '$project_id' (k=$k)")
    # Read-only: a heavy job runs as a subprocess and the server may still hold this
    # project open for writing, and RocksDB's write lock is exclusive per process.
    handle = @cli_engine_call _open_handle(project_id, workdir; read_only=true)
    handle === nothing && return 1
    handle isa Cint && return handle
    rows = @cli_engine_call SSE.allknn(handle; k=k)
    rows isa Cint && return rows

    open(out_file, "w") do io
        for row in rows
            println(io, JSON.json(Dict("id" => Int(row._id),
                                         "neighbors" => Int.(row.neighbors),
                                         "dists" => Float64.(row.dists))))
        end
    end
    SSE.close_project!(handle)

    println("allknn completed for $(length(rows)) items. Saved to $out_file")
    return 0
end

function execute_fft(cmd_args::Dict)
    project_id = cmd_args["dataset"]
    k = cmd_args["k"]
    out_file = cmd_args["output"]
    workdir = cmd_args["workdir"]

    println("Running fft on dataset '$project_id' (k=$k)")
    # Read-only: a heavy job runs as a subprocess and the server may still hold this
    # project open for writing, and RocksDB's write lock is exclusive per process.
    handle = @cli_engine_call _open_handle(project_id, workdir; read_only=true)
    handle === nothing && return 1
    handle isa Cint && return handle
    R = @cli_engine_call SSE.fft(handle, k)
    R isa Cint && return R

    out_obj = Dict(
        "centers" => Int.(R.centers),
        "assign" => Int.(R.assign),
        "dists" => Float64.(R.assigndist),
        "covering" => Float64(R.covering),
        "separation" => Float64(R.separation),
        "costdists" => Int(R.costdists),
        "costblocks" => Int(R.costblocks),
    )
    SSE.close_project!(handle)
    open(out_file, "w") do io
        println(io, JSON.json(out_obj))
    end

    println("fft completed with $(length(R.centers)) centers. Saved to $out_file")
    return 0
end

function execute_neardup(cmd_args::Dict)
    project_id = cmd_args["dataset"]
    epsilon = cmd_args["epsilon"]
    out_file = cmd_args["output"]
    workdir = cmd_args["workdir"]

    println("Running neardup on dataset '$project_id' (epsilon=$epsilon)")
    # Read-only: a heavy job runs as a subprocess and the server may still hold this
    # project open for writing, and RocksDB's write lock is exclusive per process.
    handle = @cli_engine_call _open_handle(project_id, workdir; read_only=true)
    handle === nothing && return 1
    handle isa Cint && return handle
    R = @cli_engine_call SSE.neardup(handle, epsilon)
    R isa Cint && return R

    out_obj = Dict(
        "centers" => Int.(R.centers),
        "assign" => Int.(R.assign),
        "dists" => Float64.(R.assigndist),
        "duplicate_count" => length(R.assign) - length(R.centers),
        "covering" => Float64(R.covering),
        "epsilon" => Float64(R.epsilon),
        "costdists" => Int(R.costdists),
        "costblocks" => Int(R.costblocks),
    )
    SSE.close_project!(handle)
    open(out_file, "w") do io
        println(io, JSON.json(out_obj))
    end

    println("neardup completed: $(out_obj["duplicate_count"]) duplicate(s) found among $(length(R.assign)) item(s). Saved to $out_file")
    return 0
end

function execute_hsp(cmd_args::Dict)
    project_id = cmd_args["dataset"]
    queries_file = cmd_args["queries"]
    k = cmd_args["k"]
    out_file = cmd_args["output"]
    workdir = cmd_args["workdir"]

    println("Running hsp on dataset '$project_id' (k=$k)")
    # Read-only: a heavy job runs as a subprocess and the server may still hold this
    # project open for writing, and RocksDB's write lock is exclusive per process.
    handle = @cli_engine_call _open_handle(project_id, workdir; read_only=true)
    handle === nothing && return 1
    handle isa Cint && return handle

    # A line of the queries file is `{"vector": [...]}`, and nothing else.
    query_vecs = @cli_engine_call begin
        vecs = Vector{Float32}[]
        for (n, line) in enumerate(eachline(queries_file))
            isempty(strip(line)) && continue
            item = _check_line_fields(_json_line(line, n, queries_file), n, queries_file, "a query of hsp", ("vector",))
            push!(vecs, convert(Vector{Float32}, item["vector"]))
        end
        vecs
    end
    query_vecs isa Cint && (SSE.close_project!(handle; compact=false); return query_vecs)
    if isempty(query_vecs)
        println("Error: no queries found in $queries_file")
        return 1
    end

    # The parallel half goes through the engine's own batch entry point, which takes the
    # project's lock and refuses to run against a staged backlog. The pruning step below still
    # reads the index directly: `hsp_queries` has no public wrapper yet, and this process holds
    # the project exclusively anyway (a CLI run, not a served request).
    knns = @cli_engine_call SSE.searchbatch(handle, query_vecs, k)
    knns isa Cint && return knns
    knns_ids, knns_dists = knns

    index = handle.engine.backend.index
    Q = SimilaritySearch.VectorDatabase(query_vecs)
    dist = SimilaritySearch.distance(index)
    X = SimilaritySearch.database(index)
    hsp_ids, hsp_dists, _ = SimilaritySearch.hsp_queries(dist, X, Q, knns_ids, knns_dists)

    n = size(hsp_ids, 2)
    open(out_file, "w") do io
        for i in 1:n
            neighbor_ids = Int[]
            neighbor_dists = Float64[]
            for j in 1:k
                hsp_ids[j, i] == 0 && break
                push!(neighbor_ids, Int(hsp_ids[j, i]))
                push!(neighbor_dists, Float64(hsp_dists[j, i]))
            end
            println(io, JSON.json(Dict("query" => i, "neighbors" => neighbor_ids, "dists" => neighbor_dists)))
        end
    end

    SSE.close_project!(handle)
    println("hsp completed for $n queries. Saved to $out_file")
    return 0
end

function execute_searchbatch(cmd_args::Dict)
    project_id = cmd_args["dataset"]
    queries_file = cmd_args["queries"]
    k = cmd_args["k"]
    out_file = cmd_args["output"]
    workdir = cmd_args["workdir"]
    
    println("Running searchbatch on dataset '$project_id'")

    # Read-only: a heavy job runs as a subprocess and the server may still hold this
    # project open for writing, and RocksDB's write lock is exclusive per process.
    # `edit_correction` is refused by the engine for a dataset without text, which is an
    # engine error and exits with its code.
    handle = @cli_engine_call _open_handle(project_id, workdir; read_only=true,
                                           edit_correction=get(cmd_args, "edit-correction", false))
    handle isa Cint && return handle
    handle === nothing && return 1
    kind = SSE.payload_kind(handle.engine)
    # `--follower name=value` searches one partition of a partition follower, and `--follower
    # name` a keyword follower with the keys of each query (CHANGELOG.md §5.12).
    fname = get(cmd_args, "follower", nothing)
    target = handle
    if fname !== nothing
        target = @cli_engine_call SSE.open_follower(handle, fname)
        if target isa SSE.Follower && SSE.follower_status(target).kind != "KeywordFollower"
            println("Error: '$fname' is a $(SSE.follower_status(target).kind); search one of its partitions with ",
                    "--follower $fname=<value>")
            target = Cint(2)
        end
        target isa Cint && (SSE.close_project!(handle; compact=false); return target)
    end

    # The exit code of the first query the engine refused, or 0. A `return` inside the `do`
    # block below would leave only the block, not this function: the command then exited 0
    # after an engine error, which is how an unknown partition went unreported.
    # A line of the queries file has the query of the target, and nothing else: `keys` and
    # optionally `t` for a keyword follower, `text` for a text dataset, `vector` for the others.
    status = open(out_file, "w") do out_io
        for (n, line) in enumerate(eachline(queries_file))
            isempty(strip(line)) && continue
            hits = @cli_engine_call begin
                item = _json_line(line, n, queries_file)
                if target isa SSE.Follower
                    _check_line_fields(item, n, queries_file, "a query of a keyword follower", ("keys",), ("t",))
                    SSE.search(target, String.(item["keys"]), k; t=Int(get(item, "t", 1)))
                elseif kind === :text
                    _check_line_fields(item, n, queries_file, "a query of a text dataset", ("text",))
                    SSE.ftsearch(target, item["text"], k)
                else
                    _check_line_fields(item, n, queries_file, "a query of a $kind dataset", ("vector",))
                    SSE.search(target, convert(Vector{Float32}, item["vector"]), k)
                end
            end
            hits isa Cint && return hits

            out_obj = Dict("ids" => Int32[h._id for h in hits], "dists" => Float32[h.distance for h in hits])
            println(out_io, JSON.json(out_obj))
        end
        return Cint(0)
    end
    SSE.close_project!(handle)
    status == 0 || return status

    println("Searchbatch completed. Output saved to $out_file")
    return 0
end

function execute_closestpair(cmd_args::Dict)
    project_id = cmd_args["dataset"]
    min_k = cmd_args["min-k"]
    out_file = cmd_args["output"]
    workdir = cmd_args["workdir"]

    println("Running closestpair on dataset '$project_id' (min_k=$min_k)")
    # Read-only: a heavy job runs as a subprocess and the server may still hold this
    # project open for writing, and RocksDB's write lock is exclusive per process.
    handle = @cli_engine_call _open_handle(project_id, workdir; read_only=true)
    handle === nothing && return 1
    handle isa Cint && return handle
    pairs = @cli_engine_call SSE.closestpairs(handle; k=1, min_k=min_k)
    pairs isa Cint && return pairs
    isempty(pairs) && (println("closestpair: the project has no pair to report"); SSE.close_project!(handle); return 1)
    i, j, dist = first(pairs)
    SSE.close_project!(handle)

    out_obj = Dict("i" => Int(i), "j" => Int(j), "dist" => Float64(dist))
    open(out_file, "w") do io
        println(io, JSON.json(out_obj))
    end

    println("closestpair completed: items $(Int(i)) and $(Int(j)) at distance $(Float64(dist)). Saved to $out_file")
    return 0
end

"""
    _dense_distance_stats(handle) -> Union{Nothing, Dict}

Real, sampled nearest-neighbor distance statistics (min/mean/max over up to the first 100
items' own nearest live neighbor) -- the "distance statistics ... to help people know
about their data" CHANGELOG.md §1's `describe` note asks for. `nothing` if the index has fewer
than 2 items (no pair to measure) or isn't dense.

A quantized or sketched index holds codes, so the queries are the `Float32` vectors that the
dataset keeps (`keep_vectors`), and `nothing` when it does not keep them. A sketched dataset
without a second evaluation (`rerank` 0) answers with distances between sketches, which are not
the distance of the dataset, so it has no statistics either (CHANGELOG.md §5.14).
"""
function _dense_distance_stats(handle)
    engine = handle.engine
    engine.backend.index === nothing && return nothing
    n = length(engine.backend.index)
    n < 2 && return nothing

    sample_n = min(n, 100)
    ids = collect(1:sample_n)
    # Through the engine's batch entry point, which locks the project and refuses a staged
    # backlog, rather than calling the library against the bare index.
    queries = if IndexEngine.isquantized(engine)
        IndexEngine.issketched(engine) && engine.quant.spec.rerank == 0 && return nothing
        kept = [it.payload for it in SSE.fetch_items(handle, ids)]
        any(v -> v === nothing, kept) && return nothing
        kept
    else
        [Vector{Float32}(SimilaritySearch.database(engine.backend.index, i)) for i in ids]
    end
    raw_ids, raw_dists = SSE.searchbatch(handle, queries, 2)

    nn_dists = Float64[]
    for (col, i) in enumerate(ids)
        for row in 1:size(raw_ids, 1)
            cand = raw_ids[row, col]
            cand == 0 && continue
            if cand != i
                push!(nn_dists, Float64(raw_dists[row, col]))
                break
            end
        end
    end
    isempty(nn_dists) && return nothing

    return Dict(
        "sample_size" => length(nn_dists),
        "nn_dist_min" => minimum(nn_dists),
        "nn_dist_mean" => sum(nn_dists) / length(nn_dists),
        "nn_dist_max" => maximum(nn_dists),
    )
end

function execute_describe(cmd_args::Dict)
    project_id = cmd_args["dataset"]
    workdir = cmd_args["workdir"]
    out_file = get(cmd_args, "output", nothing)

    handle = @cli_engine_call _open_handle(project_id, workdir; read_only=true)
    handle === nothing && return 1
    handle isa Cint && return handle
    ds = handle.project
    engine = handle.engine

    is_text = SSE.payload_kind(engine) === :text
    doc_count = engine.backend.index === nothing ? 0 : length(engine.backend.index)
    tombstones = length(engine.deleted_ids)

    desc = Dict{String, Any}(
        "id" => project_id,
        "kind" => wire_kind(engine),
        "doc_count" => doc_count,
        "tombstone_count" => tombstones,
        "tombstone_ratio" => doc_count == 0 ? 0.0 : tombstones / doc_count,
    )
    # The largest k of a search when a server serves the dataset (CHANGELOG.md §5.16), from the
    # descriptor of the dataset; a dataset without one has the default.
    descriptor = DatasetTree.read_descriptor(DatasetTree.tree_of(handle))
    desc["max_k"] = descriptor === nothing ? Server.DEFAULT_MAX_K : Server._descriptor_max_k(descriptor)

    if is_text
        # The vocabulary and the out-of-vocabulary counters of the queries. The project keeps
        # no text (CHANGELOG.md §5.18), so the report measures no documents.
        desc["vocab"] = SSE.vocabulary_report(handle)
    else
        # The distance of the dataset: a quantized or sketched index searches with the distance
        # of its codes (CHANGELOG.md §5.14).
        spec = SSE.project_spec(handle)
        desc["distance"] = string(nameof(typeof(spec.distance)))
        if spec isa SSE.DenseVectors
            desc["storage"] = Server.storage_dict(spec.storage)
            desc["encoder"] = Server.encoder_dict(handle)
        end
        desc["distance_stats"] = _dense_distance_stats(handle)
        bs = IndexEngine.current_beamsearch(engine)
        desc["beamsearch_baseline"] = bs === nothing ? nothing :
            Dict("bsize" => Int(bs.bsize), "delta" => Float64(bs.Δ), "maxvisits" => Int(bs.maxvisits))
    end
    # The followers are read from their saved fields: none is open, so `stats` is null.
    desc["followers"] = [Server.follower_status_dict(s) for s in SSE.followers(handle)]

    SSE.close_project!(handle; compact=false)

    out_json = JSON.json(desc)
    if out_file === nothing
        println(out_json)
    else
        open(out_file, "w") do io
            println(io, out_json)
        end
        println("Description saved to $out_file")
    end
    return 0
end

# The name of a follower without its leader: "repos/by_repo" -> "by_repo".
_follower_short_name(canonical::AbstractString) = String(last(split(canonical, '/'; limit=2)))

"""
    _report_followers(project_id, statuses)

Prints one line per follower after `rebuild` or `load`: whether it is ready, and the command
that makes it ready when it is not.
"""
function _report_followers(project_id::String, statuses::Vector{SSE.FollowerStatus})
    for st in statuses
        name = _follower_short_name(st.name)
        args = "--dataset $project_id --name $name"
        state = st.missing ? "its directory does not exist; remove the name with similarity-search follower-delete $args" :
                st.stale ? "stale; build it again with similarity-search follower-rebuild $args" :
                st.synchronized ? "synchronized" :
                "$(st.lag) item(s) behind its leader; process them with similarity-search follower-sync $args"
        println("  follower $(st.name): $state")
    end
end

"""
    _live_items(handle) -> (total::Int, live::Vector{SSE.AbstractItem}, without_payload::Int)

Reads the items of the dense or sparse project of `handle` once, in the order of `_id`, with
`fetch_items`. `total` is the number of rows. `live` holds one item per row that is not
deleted, with its `doc_id`, its `keywords` and its vector, as `append_items!` takes it.
`without_payload` counts the rows that are not deleted and have no vector to index again, which
are left out of `live`. The index of a quantized or sketched project holds codes, so its vectors
are the ones it keeps (`keep_vectors`).
"""
function _live_items(handle)
    engine = handle.engine
    total = DatasetTree.row_count(DatasetTree.tree_of(handle), handle.project.rows.path)
    without_payload = 0
    live = SSE.AbstractItem[]
    for block in Iterators.partition(1:total, 10_000)
        for item in SSE.fetch_items(handle, collect(block))
            item._id in engine.deleted_ids && continue
            if item.payload === nothing
                without_payload += 1
                continue
            end
            push!(live, _item(item.payload, item))
        end
    end
    return total, live, without_payload
end

_item(payload::SparseArrays.AbstractSparseVector, record) = SSE.SparseItem(payload; doc_id=record.doc_id, keywords=record.keywords)
_item(payload::AbstractVector, record) = SSE.DenseItem(payload; doc_id=record.doc_id, keywords=record.keywords)

"""
    execute_rebuild(cmd_args::Dict) -> Int

`rebuild` (CHANGELOG.md §1): creates the dense or sparse dataset again from the items that are
not deleted. It reads their vectors from the project, creates a new project with the same spec,
and appends and indexes them. The deleted items are not in the new project, and the items get
new `_id`s, from 1, in the order of the old ones. The old tree is kept as `<id>.old`, with its
memory-mapped files as `<id>.old.mapped`, until the new project is complete.

The followers of a dataset are inside its project (PLAN.md §5.19), so the new project has none.
`rebuild` creates each follower again, with the spec and the policy that it had, and the new
follower processes every item. A follower that cannot be opened, because it is stale or because
its plugin is not loaded, stops the command before anything changes, with the exit code of the
error. A follower whose directory is missing is not kept. The descriptor of the dataset is
written to the new tree.

A text dataset is refused with `SSE.UnsupportedOperation`, exit code 2: a text project keeps
the index of a text and not the text (CHANGELOG.md §5.18), so `rebuild` has no texts to index again.
The caller creates the dataset again with `build`, from its own texts, which also fits a new
vocabulary. A quantized or sketched dataset without `keep_vectors` is refused in the same way,
because it does not keep the vectors.
"""
function execute_rebuild(cmd_args::Dict)
    project_id = cmd_args["dataset"]
    workdir = cmd_args["workdir"]

    root = _dataset_root(project_id, workdir)
    if root === nothing
        println("Error: dataset '$project_id' not found under $workdir")
        return 1
    end
    # Read-only: a heavy job runs as a subprocess and the server may still hold this
    # project open for writing, and the write lock of a tree is exclusive per process.
    handle = @cli_engine_call SSE.open_project(root, project_id; read_only=true)
    handle isa Cint && return handle
    engine = handle.engine

    # The fresh project has the spec of the old one.
    spec = SSE.project_spec(handle)
    refused = _rebuild_refusal(project_id, spec)
    if refused !== nothing
        SSE.close_project!(handle; compact=false)
        println("Error: ", sprint(showerror, refused))
        return cli_exit_code(refused)
    end

    # The spec and the policy of each follower, read before anything changes.
    kept = Tuple{String,Any,Any}[]
    for st in SSE.followers(handle)
        name = _follower_short_name(st.name)
        if st.missing
            println("The follower '$(st.name)' has no directory and is not kept.")
            continue
        end
        f = @cli_engine_call SSE.open_follower(handle, name)
        if f isa Cint
            SSE.close_project!(handle; compact=false)
            println("Nothing was rebuilt: `rebuild` creates each follower again from its spec, and it cannot read the ",
                    "spec of '$(st.name)'. Build that follower again with similarity-search follower-rebuild ",
                    "--dataset $project_id --name $name, or delete it with follower-delete, and run `rebuild` again.")
            return f
        end
        push!(kept, (name, f.spec, f.policy))
    end

    descriptor = DatasetTree.read_descriptor(DatasetTree.tree_of(handle))
    total, items, without_payload = _live_items(handle)

    println("Rebuilding dataset '$project_id': $total total record(s), $(length(engine.deleted_ids)) tombstoned, $(length(items)) will be reindexed" *
        (without_payload > 0 ? " ($without_payload live record(s) without a payload, also dropped)" : ""))
    SSE.close_project!(handle; compact=false)

    # A rebuild is a fresh project written from the live items, not an edit of the old one:
    # the deleted rows disappear, and the ids are numbered again from 1. The old tree and its
    # mapped files are moved aside rather than deleted until the new project is complete, so an
    # interrupted rebuild leaves the previous dataset intact under `<id>.old`.
    path = joinpath(root, project_id)
    stale = path * ".old"
    for old in (stale, stale * ".mapped")
        ispath(old) && rm(old; recursive=true)
    end
    mv(path, stale)
    ispath(path * ".mapped") && mv(path * ".mapped", stale * ".mapped")

    fresh = SSE.create_project(root, project_id, spec)
    reindexed = isempty(items) ? 0 : SSE.append_items!(fresh, items)
    reindexed > 0 && SSE.index!(fresh)
    code = Cint(0)
    for (name, fspec, policy) in kept
        r = @cli_engine_call SSE.create_follower(fresh, name, fspec; policy)
        r isa Cint && (code = r)
    end
    statuses = SSE.followers(fresh)
    # The descriptor holds what the project does not save (index kind, distance, `max_k`). The
    # new tree gets it, so that a server reloads the rebuilt dataset.
    descriptor === nothing || DatasetTree.write_descriptor!(DatasetTree.tree_of(fresh), descriptor)
    SSE.close_project!(fresh)
    rm(stale; recursive=true)
    rm(stale * ".mapped"; recursive=true, force=true)

    println("Rebuild completed for '$project_id': $reindexed item(s) reindexed into $path")
    _report_followers(project_id, statuses)
    return code
end

"""
    _rebuild_refusal(project_id, spec) -> Union{Nothing, SSE.UnsupportedOperation}

The error of a `rebuild` of a dataset whose project does not keep what was indexed, or `nothing`
when the dataset can be rebuilt: a text dataset, which keeps the index of a text and not the
text (CHANGELOG.md §5.18), and a quantized or sketched dataset without `keep_vectors` (CHANGELOG.md
§5.14).
"""
function _rebuild_refusal(project_id::AbstractString, spec)
    spec isa SSE.TextDocuments && return SSE.UnsupportedOperation(:rebuild,
        "rebuild does not apply to the text dataset '$project_id': a text dataset keeps the index of its texts and " *
        "not the texts, so there are no texts to index again. Create the dataset again with `build`, from the texts " *
        "that the application keeps; `build` also fits a new vocabulary")
    if spec isa SSE.DenseVectors && spec.storage isa Union{SSE.Quantized,SSE.Sketched} && !spec.storage.keep_vectors
        return SSE.UnsupportedOperation(:rebuild,
            "dataset '$project_id' stores its vectors as $(spec.storage isa SSE.Quantized ? "quantized codes" : "sketches") " *
            "and does not keep the Float32 vectors (keep_vectors=false), so rebuild has no vectors to encode again. " *
            "Build the dataset again from its source.")
    end
    return nothing
end

"""
    _dense_index_kind_name(index) -> String

Best-effort `index_kind` string for a dense index instance, matching the strings
`IndexEngine.create_engine`/the HTTP API's `index_type` accept.
"""
_dense_index_kind_name(::SimilaritySearch.SearchGraph) = "searchgraph"
_dense_index_kind_name(::SimilaritySearch.ExhaustiveSearch) = "exhaustive_search"
_dense_index_kind_name(::SimilaritySearch.ParallelExhaustiveSearch) = "parallel_exhaustive_search"

"The value of `format` in the `manifest.toml` of a bundle."
const BUNDLE_FORMAT = "similarity-search-bundle"

"The value of `version` in the `manifest.toml` of a bundle. It changes when the layout of a bundle changes."
const BUNDLE_VERSION = 1

"The keys of the `manifest.toml` of a bundle. `load` refuses a manifest with another key."
const BUNDLE_MANIFEST_KEYS = ("format", "version", "project_id", "index_kind", "distance", "edit_correction", "max_k",
                              "record_count", "followers", "dumped_at", "mapped")

"The keys of an entry of `mapped` in the manifest of a bundle."
const BUNDLE_MAPPED_KEYS = ("path", "rows", "bytes", "sha256")

_mapped_shape(::SimilaritySearch.MMapMatrixDatabase{Dim,T}) where {Dim,T} = (Dim, T)

"""
    _copy_mapped(src, dst) -> Int

Writes the rows of the memory-mapped file `src` to a new file `dst`, and returns their number.
`src` is opened read-only, so it can be a file that a server has open. The copy holds the rows
that `src` had when it was opened, and no row that was appended later. Its capacity is the
smallest one that holds them.
"""
function _copy_mapped(src::AbstractString, dst::AbstractString)
    db = SimilaritySearch.MMapMatrixDatabase(src; read_only=true)
    try
        n = length(db)
        dim, T = _mapped_shape(db)
        mkpath(dirname(dst))
        out = SimilaritySearch.MMapMatrixDatabase(dst, dim, T; capacity_bits=max(8, ceil(Int, log2(max(n, 1)))))
        try
            for block in Iterators.partition(1:n, 65_536)
                SimilaritySearch.append_items!(out, (db[i] for i in block))
            end
            flush(out)
        finally
            close(out)
        end
        return n
    finally
        close(db)
    end
end

# The number of rows of the memory-mapped file `path`, as its header says now.
function _mapped_rows(path::AbstractString)
    db = SimilaritySearch.MMapMatrixDatabase(path; read_only=true)
    try
        return length(db)
    finally
        close(db)
    end
end

# The memory-mapped files of a dataset, as paths under its `<id>.mapped` directory, sorted.
function _mapped_files(mapped_root::AbstractString)
    files = String[]
    isdir(mapped_root) || return files
    for (dir, _, names) in walkdir(mapped_root), name in names
        push!(files, relpath(joinpath(dir, name), mapped_root))
    end
    return sort!(files)
end

"""
    execute_dump(cmd_args::Dict) -> Int

`dump` (CHANGELOG.md §4.4/§1, PLAN.md §5.19): writes a dataset as a bundle directory.

- `tree/` is the output of `RocksFS.dump` of the tree of the dataset: parts in tar and zstd,
  and a manifest with the SHA-256 of each part. It holds the project, its followers, the
  descriptor and the operation log. Each row is a JSON file inside a part.
- `mapped/` holds the memory-mapped files of the project, at their paths under `<id>.mapped`.
- `manifest.toml` has `format`, `version`, what `load` needs to write a descriptor
  (`index_kind`, `distance`, `edit_correction`, `max_k`), `record_count`, `followers`,
  `dumped_at`, and one `[[mapped]]` entry for each mapped file, with its `path`, its `rows`, its
  `bytes` and its `sha256`.

The dataset is opened read-only, so the command runs while a server holds the dataset. The
bundle holds the tree as it was when the command opened it. A server can append to the dataset
in the meantime, and the mapped files are outside the tree, so the command checks after the
copy that the dataset did not change: the number of rows, and the files of `<id>.mapped` and
their numbers of rows. For a project that keeps a `Float32` vector for each item, it also checks
that the file of the vectors has one row for each row of the tree, and for a sparse project that
the index has one item for each row. When a check fails, the bundle is removed and the command
exits with code 5: the caller runs it again.
"""
function execute_dump(cmd_args::Dict)
    project_id = cmd_args["dataset"]
    workdir = cmd_args["workdir"]
    output_dir = cmd_args["output"]

    if ispath(output_dir)
        println("Error: output '$output_dir' already exists")
        return 1
    end

    root = _dataset_root(project_id, workdir)
    if root === nothing
        println("Error: dataset '$project_id' not found under $workdir")
        return 1
    end
    handle = @cli_engine_call SSE.open_project(root, project_id; read_only=true)
    handle isa Cint && return handle
    engine = handle.engine
    fs = DatasetTree.tree_of(handle)
    rows_path = handle.project.rows.path
    mapped_root = joinpath(root, project_id * ".mapped")

    try
        record_count = DatasetTree.row_count(fs, rows_path)
        descriptor = DatasetTree.read_descriptor(fs)
        follower_names = [_follower_short_name(st.name) for st in SSE.followers(handle) if !st.missing]
        spec = SSE.project_spec(handle)

        is_text = SSE.payload_kind(engine) === :text
        if descriptor !== nothing
            index_kind = get(descriptor, "index_kind", "unknown")
            distance = get(descriptor, "distance", nothing)
        elseif is_text
            index_kind = wire_kind(engine)
            distance = nothing
        else
            index_kind = wire_kind(engine)
            distance = string(nameof(typeof(SimilaritySearch.distance(engine.backend.index))))
        end

        mkpath(output_dir)
        # The tree, as this handle sees it: the moment at which the handle was opened.
        RocksFS.dump(fs, joinpath(output_dir, "tree"))

        mapped = Dict{String,Any}[]
        for rel in _mapped_files(mapped_root)
            dst = joinpath(output_dir, "mapped", rel)
            rows = _copy_mapped(joinpath(mapped_root, rel), dst)
            push!(mapped, Dict{String,Any}("path" => replace(rel, '\\' => '/'), "rows" => rows,
                                           "bytes" => filesize(dst), "sha256" => bytes2hex(open(SHA.sha256, dst))))
        end

        indexed = engine.backend.index === nothing ? 0 : length(engine.backend.index)
        problem = _dump_inconsistency(root, project_id, rows_path, record_count, mapped_root, mapped, spec, indexed)
        if problem !== nothing
            rm(output_dir; recursive=true, force=true)
            println("Error: the dataset '$project_id' changed while it was dumped: $problem. Nothing was saved. ",
                    "Run `dump` again, when nothing writes to the dataset.")
            return Cint(5)
        end

        manifest = Dict{String,Any}(
            "format" => BUNDLE_FORMAT,
            "version" => BUNDLE_VERSION,
            "project_id" => project_id,
            "index_kind" => index_kind,
            "edit_correction" => descriptor === nothing ? false : get(descriptor, "edit_correction", false) === true,
            "max_k" => descriptor === nothing ? Server.DEFAULT_MAX_K : Server._descriptor_max_k(descriptor),
            "record_count" => record_count,
            "followers" => follower_names,
            "dumped_at" => string(now(UTC)),
            "mapped" => mapped,
        )
        # TOML has no null: a dataset without a distance, such as a BM25 one, has no `distance`.
        distance === nothing || (manifest["distance"] = string(distance))
        open(io -> TOML.print(io, manifest; sorted=true), joinpath(output_dir, "manifest.toml"), "w")

        println("Dump completed: $record_count record(s), $(length(follower_names)) follower(s) and $(length(mapped)) mapped file(s) ",
                "from '$project_id'. Saved to $output_dir")
        return 0
    finally
        SSE.close_project!(handle; compact=false)
    end
end

"""
    _dump_inconsistency(root, project_id, rows_path, record_count, mapped_root, mapped, spec, indexed) -> Union{Nothing, String}

What changed in a dataset while `dump` copied it, or `nothing`. The tree is opened again,
read-only, and its number of rows is compared with `record_count`. The files of `mapped_root`
and the number of rows of each one are compared with `mapped`, the entries of the manifest.

An `append` writes the rows of its batch before what it indexes, so a dump that opens the tree
in the middle sees more rows than items. Two specs are checked for it. A spec that keeps a
`Float32` vector for each item has `record_count` rows in the file of the vectors. A sparse
spec has `record_count` items in its index: `indexed` is the number of items of the index that
the dump opened.
"""
function _dump_inconsistency(root, project_id, rows_path, record_count, mapped_root, mapped, spec, indexed)
    now_count = DatasetTree.with_dataset_tree(fs -> DatasetTree.row_count(fs, rows_path), root, project_id; readonly=true)
    now_count == record_count || return "it had $record_count row(s) and now it has $now_count"
    files = [replace(rel, '\\' => '/') for rel in _mapped_files(mapped_root)]
    files == [m["path"] for m in mapped] ||
        return "its mapped files were $(join([m["path"] for m in mapped], ", ")) and now they are $(join(files, ", "))"
    for m in mapped
        rows = _mapped_rows(joinpath(mapped_root, m["path"]))
        rows == m["rows"] || return "the mapped file $(m["path"]) had $(m["rows"]) row(s) and now it has $rows"
    end
    if spec isa SSE.DenseVectors && (spec.storage isa SSE.Float32Vectors || spec.storage.keep_vectors)
        vectors = findfirst(m -> basename(m["path"]) == Persistence.DENSE_VECTORS_FILENAME, mapped)
        have = vectors === nothing ? 0 : mapped[vectors]["rows"]
        have == record_count || return "the tree has $record_count row(s) and the file of the vectors has $have: an append was in progress"
    end
    if spec isa SSE.SparseVectors
        indexed == record_count || return "the tree has $record_count row(s) and the index has $indexed item(s): an append was in progress"
    end
    return nothing
end

"""
    _read_bundle_manifest(bundle_dir) -> Union{Dict{String,Any}, Cint}

The `manifest.toml` of a bundle, checked, or the exit code of the refusal, which is printed. A
bundle without a manifest exits with 1. A bundle of an earlier version, which has
`manifest.json` and `project/`, a manifest of another format or version, and a manifest with a
key that this version does not write exit with 70: no earlier layout is read (PLAN.md §5.19).
"""
function _read_bundle_manifest(bundle_dir::AbstractString)
    path = joinpath(bundle_dir, "manifest.toml")
    if !isfile(path)
        if isfile(joinpath(bundle_dir, "manifest.json"))
            println("Error: bundle '$bundle_dir' was written by an earlier version: it has manifest.json, and this version ",
                    "reads manifest.toml, tree/ and mapped/. No earlier layout is read. Dump the dataset again with this version.")
            return Cint(70)
        end
        println("Error: bundle '$bundle_dir' is missing manifest.toml")
        return Cint(1)
    end
    manifest = try
        TOML.parsefile(path)
    catch e
        e isa TOML.ParserError || rethrow()
        println("Error: $path is not TOML: ", sprint(showerror, e))
        return Cint(70)
    end
    if get(manifest, "format", nothing) != BUNDLE_FORMAT || get(manifest, "version", nothing) != BUNDLE_VERSION
        println("Error: $path has the format $(repr(get(manifest, "format", nothing))) and the version ",
                "$(repr(get(manifest, "version", nothing))); this version reads $(repr(BUNDLE_FORMAT)), version $BUNDLE_VERSION")
        return Cint(70)
    end
    for key in sort!(collect(keys(manifest)))
        key in BUNDLE_MANIFEST_KEYS && continue
        println("Error: $path has the key $(repr(key)); a manifest has $(join(BUNDLE_MANIFEST_KEYS, ", "))")
        return Cint(70)
    end
    for entry in get(manifest, "mapped", Any[])
        ok = entry isa AbstractDict && all(k -> k in BUNDLE_MAPPED_KEYS, keys(entry)) && all(k -> haskey(entry, k), BUNDLE_MAPPED_KEYS) &&
             entry["path"] isa AbstractString && !isabspath(entry["path"]) && !(".." in splitpath(entry["path"]))
        ok && continue
        println("Error: $path has an entry of `mapped` that is not {$(join(BUNDLE_MAPPED_KEYS, ", "))} with a relative path")
        return Cint(70)
    end
    return manifest
end

"""
    execute_load(cmd_args::Dict) -> Int

`load` (CHANGELOG.md §4.4/§1, PLAN.md §5.19): the inverse of `execute_dump`. It always writes the
dataset of a server, `<workdir>/datasets/{id}`, so a server picks it up when it starts or with
`reload`. It refuses a target that exists: `--dataset` is a new id.

It checks the SHA-256 of each file of `mapped/` against the manifest, and `RocksFS.load` checks
the SHA-256 of each part of `tree/`, before anything is written. Then it makes the tree of the
dataset from `tree/`, writes the new id and the date in its descriptor, and copies the mapped
files to `<id>.mapped`. The followers come with the tree, inside the project, with the
generation of the project, so they are ready. At the end it opens the dataset with the engine.
A bundle that fails a check, and a dataset that the engine does not open, leave nothing at the
target, and the command exits with code 70, or with the code of the engine error.
"""
function execute_load(cmd_args::Dict)
    bundle_dir = cmd_args["bundle"]
    target_id = cmd_args["dataset"]
    workdir = cmd_args["workdir"]

    manifest = _read_bundle_manifest(bundle_dir)
    manifest isa Cint && return manifest
    tree_src = joinpath(bundle_dir, "tree")
    isdir(tree_src) || (println("Error: bundle '$bundle_dir' is missing tree/"); return 1)

    root = joinpath(workdir, "datasets")
    target_path = joinpath(root, target_id)
    target_mapped = target_path * ".mapped"
    for existing in (target_path, target_mapped)
        ispath(existing) || continue
        println("Error: target dataset '$target_id' already exists at $existing")
        return 1
    end

    mapped = get(manifest, "mapped", Any[])
    for entry in mapped
        file = joinpath(bundle_dir, "mapped", entry["path"])
        if !isfile(file)
            println("Error: bundle '$bundle_dir' is missing the mapped file $(entry["path"])")
            return Cint(70)
        end
        if bytes2hex(open(SHA.sha256, file)) != entry["sha256"]
            println("Error: the SHA-256 of the mapped file $(entry["path"]) of bundle '$bundle_dir' does not match the manifest")
            return Cint(70)
        end
    end

    remove_target() = (rm(target_path; recursive=true, force=true); rm(target_mapped; recursive=true, force=true))
    mkpath(root)
    fs = try
        RocksFS.load(tree_src, target_path)
    catch e
        e isa RocksFS.FSError || rethrow()
        remove_target()
        println("Error: the tree of bundle '$bundle_dir' was not loaded: ", sprint(showerror, e))
        return Cint(70)
    end
    try
        # The descriptor came with the tree. It gets the new id and the date of the load, and
        # what the manifest says for a dataset that had no descriptor.
        descriptor = something(DatasetTree.read_descriptor(fs), Dict{String,Any}())
        descriptor["id"] = target_id
        descriptor["created_at"] = string(now(UTC))
        get!(descriptor, "index_kind", get(manifest, "index_kind", "unknown"))
        get!(descriptor, "distance", get(manifest, "distance", nothing))
        get!(descriptor, "edit_correction", get(manifest, "edit_correction", false))
        descriptor["max_k"] = Server._descriptor_max_k(haskey(descriptor, "max_k") ? descriptor : manifest)
        DatasetTree.write_descriptor!(fs, descriptor)
    finally
        close(fs)
    end
    try
        for entry in mapped
            _copy_mapped(joinpath(bundle_dir, "mapped", entry["path"]), joinpath(target_mapped, entry["path"]))
        end
    catch
        # A copy that fails leaves nothing at the target, so that the id stays free.
        remove_target()
        rethrow()
    end

    # Opened through the engine: a project that the engine does not open is not left behind.
    handle = @cli_engine_call SSE.open_project(root, target_id)
    if handle isa Cint
        remove_target()
        println("Nothing was loaded: what was written to $target_path was removed")
        return handle
    end
    statuses = SSE.followers(handle)
    SSE.close_project!(handle)

    println("Load completed: '$target_id' restored from bundle '$bundle_dir', with $(get(manifest, "record_count", 0)) ",
            "record(s) and $(length(mapped)) mapped file(s). Saved to $target_path")
    _report_followers(target_id, statuses)
    return 0
end

# --- Followers (CHANGELOG.md §5.12, issue #5, phase 5b) ----------------------------------------

"""
    follower_request(cmd_args) -> Union{Dict{String,Any}, String}

The body of `POST /api/v1/datasets/{id}/followers` that the arguments of `follower-create`
describe (CHANGELOG.md §5.12), or the message of an invalid combination. `similarity-search` reads it
with `Server.parse_follower_request`, and `similarity-search-ctl` sends it to the server.
"""
function follower_request(cmd_args::AbstractDict)
    d = Dict{String,Any}("name" => cmd_args["name"], "kind" => cmd_args["kind"], "source" => cmd_args["source"])
    kind = cmd_args["kind"]
    # The options of a key source or of a kind of a plugin go in an object with its name
    # (CHANGELOG.md §5.13).
    for (flag, field) in (("source-options", "source"), ("kind-options", "kind"))
        text = get(cmd_args, flag, nothing)
        text === nothing && continue
        Server.is_plugin_name(d[field]) || return "--$flag applies to a $(field == "kind" ? "kind" : "key source") of a plugin, " *
            "--$field Plugin.name; got --$field $(d[field])"
        options = try
            JSON.parse(codeunits(text); dicttype=Dict{String,Any})
        catch
            return "--$flag must be a JSON object, such as '{\"field\": \"year\"}'; got $(repr(text))"
        end
        haskey(options, "name") && return "--$flag cannot hold 'name': the name is --$field"
        d[field] = merge(Dict{String,Any}("name" => d[field]), options)
    end
    if get(cmd_args, "non-disjoint", false)
        kind == "partition" || return "--non-disjoint applies to a partition follower"
        d["disjoint"] = false
    end
    distance = get(cmd_args, "distance", nothing)
    if distance !== nothing
        kind == "keyword" || return "--distance applies to a keyword follower"
        d["distance"] = distance
    end
    policy = get(cmd_args, "policy", "on_index")
    seconds, items = get(cmd_args, "periodic-seconds", nothing), get(cmd_args, "periodic-items", nothing)
    if policy == "periodic"
        seconds === nothing && items === nothing &&
            return "--policy periodic needs --periodic-seconds, --periodic-items, or both"
        p = Dict{String,Any}()
        seconds === nothing || (p["seconds"] = seconds)
        items === nothing || (p["items"] = items)
        d["policy"] = Dict{String,Any}("periodic" => p)
    else
        seconds === nothing && items === nothing ||
            return "--periodic-seconds and --periodic-items apply to --policy periodic"
        d["policy"] = policy
    end
    return d
end

"""
    _open_writable(project_id, workdir) -> Union{SSE.EmbeddedEngine, Cint}

Opens a dataset for writing, for a command that changes it or its followers. Returns the exit
code of the failure: `1` when the dataset does not exist, and `5` when another process holds
it open, such as a server that has it loaded. A tree has one writer: `RocksFS.openfs` raises the
lock error of RocksDB, which is recognised by its message.
"""
function _open_writable(project_id::String, workdir::String)
    handle = try
        _open_handle(project_id, workdir)
    catch e
        e isa SSE.EngineError && rethrow()
        occursin("lock", lowercase(sprint(showerror, e))) || rethrow()
        println("Error: the dataset '$project_id' is open in another process, such as a running server. ",
                "With a server, run the same command with similarity-search-ctl. Otherwise, stop the other process first.")
        return Cint(5)
    end
    return handle === nothing ? Cint(1) : handle
end

"""
    _with_dataset(f, cmd_args; read_only) -> Cint

Opens the dataset `cmd_args["dataset"]`, calls `f(handle)`, and closes it. An engine error
inside `f` prints its message and exits with its code (`cli_exit_code`). `f` returns `nothing`,
or the exit code of a failure that it printed itself.
"""
function _with_dataset(f::Function, cmd_args::AbstractDict; read_only::Bool)
    project_id, workdir = cmd_args["dataset"], cmd_args["workdir"]
    handle = @cli_engine_call(read_only ? _open_handle(project_id, workdir; read_only=true) :
                              _open_writable(project_id, workdir))
    handle === nothing && return Cint(1)
    handle isa Cint && return handle
    try
        r = @cli_engine_call f(handle)
        r isa Cint && return r
        return Cint(0)
    finally
        SSE.close_project!(handle; compact=false)
    end
end

_print_follower_status(s::SSE.FollowerStatus) = println(JSON.json(Server.follower_status_dict(s)))

# A command on one follower takes its name, not `name=value`.
function _plain_follower_name(cmd_args::AbstractDict)
    name = cmd_args["name"]
    occursin('=', name) || return name
    println("Error: --name is the name of the follower, without '=value'; got $(repr(name))")
    return Cint(2)
end

"""
    execute_follower_create(cmd_args) -> Cint

`follower-create` (CHANGELOG.md §5.12): creates a follower of the dataset, processes every indexed
item, and prints its status. A follower with `--policy periodic` is processed by a running
server; this command line processes it with `follower-sync`.
"""
function execute_follower_create(cmd_args::AbstractDict)
    req = follower_request(cmd_args)
    req isa String && (println("Error: ", req); return Cint(2))
    parsed = @cli_engine_call Server.parse_follower_request(req)
    parsed isa Cint && return parsed
    parsed isa String && (println("Error: ", parsed); return Cint(2))
    _with_dataset(cmd_args; read_only=false) do handle
        f = SSE.create_follower(handle, parsed.name, parsed.spec; policy=parsed.policy)
        st = SSE.follower_status(f)
        println("Created the follower '$(st.name)': $(st.position) item(s) processed.")
        _print_follower_status(st)
        nothing
    end
end

"""
    execute_follower_list(cmd_args) -> Cint

`follower-list` (CHANGELOG.md §5.12): prints the status of every follower of the dataset, as one JSON
object. It opens the dataset read-only, so it runs while a server holds the dataset.
"""
function execute_follower_list(cmd_args::AbstractDict)
    _with_dataset(cmd_args; read_only=true) do handle
        println(JSON.json(Dict("id" => cmd_args["dataset"],
                                 "followers" => [Server.follower_status_dict(s) for s in SSE.followers(handle)])))
        nothing
    end
end

"""
    execute_follower_sync(cmd_args) -> Cint

`follower-sync` (CHANGELOG.md §5.12): processes the indexed items of the leader that the follower has
not processed yet, and prints its status.
"""
function execute_follower_sync(cmd_args::AbstractDict)
    name = _plain_follower_name(cmd_args)
    name isa Cint && return name
    _with_dataset(cmd_args; read_only=false) do handle
        f = SSE.open_follower(handle, name)
        n = SSE.sync!(f)
        st = SSE.follower_status(f)
        println("Synchronized the follower '$(st.name)': $n item(s) processed; its position is $(st.position).")
        _print_follower_status(st)
        nothing
    end
end

"""
    execute_follower_rebuild(cmd_args) -> Cint

`follower-rebuild` (CHANGELOG.md §5.12): builds the follower again from every indexed item of its
leader, with the spec and the policy it was created with. A follower is stale after its leader is
rebuilt, and this command is what makes it usable again.
"""
function execute_follower_rebuild(cmd_args::AbstractDict)
    name = _plain_follower_name(cmd_args)
    name isa Cint && return name
    _with_dataset(cmd_args; read_only=false) do handle
        st = SSE.follower_status(SSE.rebuild_follower!(handle, name))
        println("Rebuilt the follower '$(st.name)': $(st.position) item(s) processed.")
        _print_follower_status(st)
        nothing
    end
end

"""
    execute_follower_delete(cmd_args) -> Cint

`follower-delete` (CHANGELOG.md §5.12): deletes the directory of the follower and its name in the list
of the leader.
"""
function execute_follower_delete(cmd_args::AbstractDict)
    name = _plain_follower_name(cmd_args)
    name isa Cint && return name
    _with_dataset(cmd_args; read_only=false) do handle
        SSE.delete_follower!(handle, name)
        println("Deleted the follower '$(cmd_args["dataset"])/$name'.")
        nothing
    end
end

"""
    execute_postings(cmd_args) -> Cint

`postings` (CHANGELOG.md §5.11): prints the ids of the items that hold one key, in ascending order,
as one JSON object. The key is a token of a text dataset, a dimension of a sparse dataset, or,
with `--follower`, a key of a keyword follower. `--limit N` returns the first `N` ids. It opens
the dataset read-only, so it runs while a server holds the dataset.
"""
function execute_postings(cmd_args::AbstractDict)
    out_file = get(cmd_args, "output", nothing)
    _with_dataset(cmd_args; read_only=true) do handle
        key, limit = cmd_args["key"], get(cmd_args, "limit", nothing)
        fname = get(cmd_args, "follower", nothing)
        ids = if fname === nothing
            k = SSE.payload_kind(handle.engine) === :sparse ? tryparse(Int, key) : key
            k === nothing && (println("Error: the key of a sparse dataset is a dimension, an integer; got $(repr(key))");
                              return Cint(2))
            SSE.posting_list(handle, k; limit)
        else
            SSE.posting_list(SSE.open_follower(handle, fname), key; limit)
        end
        body = Dict{String,Any}("id" => cmd_args["dataset"], "key" => key, "ids" => ids)
        fname === nothing || (body["follower"] = fname)
        if out_file === nothing
            println(JSON.json(body))
        else
            open(io -> println(io, JSON.json(body)), out_file, "w")
            println("$(length(ids)) id(s) saved to $out_file")
        end
        nothing
    end
end

# --- Plugins (CHANGELOG.md §5.13, issue #5, phase 6b) ------------------------------------------

"""
    needs_plugins(cmd_name, cmd_args) -> Bool

Whether the command opens a follower, whose spec or key source can belong to a plugin:
`follower-create`, `follower-sync`, `follower-rebuild`, `rebuild`, which creates the followers
of the dataset again, and `searchbatch` and `postings` with `--follower`. Loading a plugin compiles its code, so the other
commands do not load them.
"""
function needs_plugins(cmd_name::AbstractString, cmd_args::AbstractDict)
    cmd_name in ("follower-create", "follower-sync", "follower-rebuild", "rebuild") && return true
    cmd_name in ("searchbatch", "postings") && return get(cmd_args, "follower", nothing) !== nothing
    return false
end

"""
    load_cli_plugins(config_path) -> Bool

Loads the plugins of the `[plugins]` section of `config_path` for a command of
`similarity-search`. Returns `false`, after it prints the error, when a plugin cannot be loaded,
the file is not valid TOML, or the file has a section or a key that the server does not read
(`check_config`).
"""
function load_cli_plugins(config_path::AbstractString)
    try
        Server.load_plugins!(check_config(TOML.parsefile(config_path), config_path); base_dir=dirname(abspath(config_path)))
    catch e
        e isa Union{Server.PluginLoadError,TOML.ParserError,ConfigError} || rethrow()
        println("Error: ", sprint(showerror, e))
        println("Correct ", config_path, ", or run the command with another --config.")
        return false
    end
    return true
end

"""
    run_cli_command(config_path, cmd_name, cmd_args) -> Int

Runs one command of `similarity-search`. A command that opens a follower ([`needs_plugins`](@ref))
first loads the plugins of the `[plugins]` section of `config_path`, as `serve` does. A file that
does not exist is not an error: a follower that needs a plugin then raises `PluginNotLoaded`,
and the message names the file. A plugin that cannot be loaded exits with code 1.

The command runs with `Base.invokelatest`, because the code of a plugin is defined after this
function was compiled. [`load_cli_plugins`](@ref) also runs with `Base.invokelatest`, which is a
dynamic call: Julia compiles the TOML parser and the plugin loader only for a command that
loads plugins. Measured on 2026-11-24, the two take 2.0 s to compile.
"""
function run_cli_command(config_path::AbstractString, cmd_name::String, cmd_args::AbstractDict)
    CLI_CONFIG[] = String(config_path)
    if needs_plugins(cmd_name, cmd_args) && isfile(config_path)
        Base.invokelatest(load_cli_plugins, config_path) || return 1
    end
    return Base.invokelatest(dispatch_command, cmd_name, cmd_args)
end

"""
    CLI_COMMANDS::Dict{String,Function}

The function that runs each data-operation subcommand of `similarity-search`, by command name.
[`dispatch_command`](@ref) finds the function in this table.

The value type is `Function`, an abstract type, so the call to the function is a dynamic call.
Julia then compiles only the function of the command that runs. With a chain of `if` branches,
Julia compiles the functions of all the commands the first time the dispatcher runs. Measured on
2026-11-24, with 19 commands, a `build searchgraph` in a new process took 30.3 s with the chain
of branches, and 12.1 s of it was the compilation of `dispatch_command`.
"""
const CLI_COMMANDS = Dict{String,Function}(
    "build" => execute_build,
    "searchbatch" => execute_searchbatch,
    "allknn" => execute_allknn,
    "fft" => execute_fft,
    "neardup" => execute_neardup,
    "hsp" => execute_hsp,
    "closestpair" => execute_closestpair,
    "describe" => execute_describe,
    "rebuild" => execute_rebuild,
    "dump" => execute_dump,
    "load" => execute_load,
    "follower-create" => execute_follower_create,
    "follower-list" => execute_follower_list,
    "follower-sync" => execute_follower_sync,
    "follower-rebuild" => execute_follower_rebuild,
    "follower-delete" => execute_follower_delete,
    "postings" => execute_postings,
)

"""
    dispatch_command(cmd_name::String, cmd_args::AbstractDict) -> Int

Runs one of the data-operation subcommands (`build` through `load`) given its
already-assembled `cmd_args` (the same `Dict{String,Any}` shape `parse_commandline`
produces for that subcommand). Shared by `main`'s direct non-interactive dispatch and
`run_interactive`'s confirm-then-run step (`interactive.jl`), so there is exactly one
command-name → `execute_*` mapping regardless of how the arguments were collected.
The mapping is [`CLI_COMMANDS`](@ref).
"""
function dispatch_command(cmd_name::String, cmd_args::AbstractDict)
    handler = get(CLI_COMMANDS, cmd_name, nothing)
    handler === nothing && error("dispatch_command: unknown command '$cmd_name'")
    return handler(cmd_args)
end
