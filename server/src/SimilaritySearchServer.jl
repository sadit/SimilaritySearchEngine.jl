module SimilaritySearchServer

using ArgParse
using TOML
using HTTP
using JSON
import SimilaritySearch
import TextSearch
import RocksDB
import RocksDB.RocksFS
using SimilaritySearchEngine
# The engine's public surface, qualified: `search`/`index!`/`append_items!` are exported by
# SimilaritySearch too, so a bare import would make each of them ambiguous here, and the
# qualification keeps the boundary legible at every call site.
import SimilaritySearchEngine as SSE

# Schema/Persistence/Dataset/IndexEngine used to be defined locally here (include'd from
# schema.jl/persistence.jl/dataset.jl/index_engine.jl) -- extracted verbatim into the new
# SimilaritySearchEngine.jl package (CHANGELOG.md §8.5, chunk 22), since none of the four ever
# depended on anything else in this package (Jobs/Telemetry/Executors/Server
# are HTTP/CLI-specific glue that stayed behind). The bare `using SimilaritySearchEngine.X`
# form below reproduces the exact same bare-name availability the old `include`d-then-
# nested-`module` definitions gave -- both the plain module-name binding every nested
# `Server`/`Jobs`/`Telemetry` module's own `using ..Project`-style relative
# import needs, and the unqualified `ProjectManager`/`AbstractSearchEngine` availability
# this file's own `run_serve` uses. Placed *before* every `include` below (not just before
# the ones that need it) since a nested module's own top-level `using ..Project` resolves
# at `include`-time, not at first-use time -- confirmed by a clean `using
# SimilaritySearchServer` compile check right after this swap.
using SimilaritySearchEngine.Schema
using SimilaritySearchEngine.Persistence
using SimilaritySearchEngine.Project
using SimilaritySearchEngine.IndexEngine

include("config.jl")
# What the server keeps in the tree of a dataset (PLAN.md §5.19): before the files that use it.
include("dataset_tree.jl")
include("cli.jl")
include("cli_handlers.jl")
include("interactive.jl")
include("ctl.jl")
include("ctl_handlers.jl")
include("telemetry.jl")
include("jobs.jl")
include("executors.jl")
include("server.jl")

using .Telemetry
using .Server
using .Jobs
using .Executors

"""
    resolve_batch_threads_pct(resources_cfg::AbstractDict) -> Float64

The share of threads reserved for job execution, from the `[resources]` section of the
configuration file (CHANGELOG.md §2). `batch_threads_pct` states it directly;
`query_threads_pct` states its complement, and is used when the first is absent. When both
are present and they do not add up to 100, `batch_threads_pct` is the one that applies, and
the discrepancy is reported rather than resolved silently.

Out-of-range or non-numeric values fall back to 20, which is the default of the generated
configuration file.
"""
function resolve_batch_threads_pct(resources_cfg::AbstractDict)
    as_pct(v) = v isa Real && 0 <= v <= 100 ? Float64(v) : nothing
    batch = as_pct(get(resources_cfg, "batch_threads_pct", nothing))
    query = as_pct(get(resources_cfg, "query_threads_pct", nothing))

    if batch !== nothing && query !== nothing && batch + query != 100
        println(stderr, "Warning: [resources] query_threads_pct ($query) and batch_threads_pct ($batch) do not add up to 100; using batch_threads_pct.")
    end
    batch !== nothing && return batch
    query !== nothing && return 100 - query
    return 20.0
end

"""
    is_loopback_host(host) -> Bool

Whether `host` is an address of the loopback interface: `localhost`, `::1`, or an IPv4 address
of `127.0.0.0/8`. `serve` writes a warning when it listens on another address, because the
server has no authentication.
"""
is_loopback_host(host::AbstractString) =
    lowercase(host) == "localhost" || host in ("::1", "[::1]") || occursin(r"^127\.\d{1,3}\.\d{1,3}\.\d{1,3}$", host)

"""
    warn_open_host(host, port) -> Bool

Writes one warning to the log when `host` is not a loopback address, and returns whether it
wrote it. The server has no authentication (CHANGELOG.md §5.18): an application or a reverse proxy
in front of it decides who can call it, and on another address every route is open.
"""
function warn_open_host(host::AbstractString, port::Integer)
    is_loopback_host(host) && return false
    @warn "The server has no authentication, and it listens on $host, which is not a loopback address: every " *
        "route is open to whoever can reach $host:$port. Listen on 127.0.0.1 and put an application or a " *
        "reverse proxy that authenticates its callers in front of the server."
    return true
end

"""
    run_serve(host::String, port::Int, workdir::String) -> Cint

The actual "start serving" body -- extracted out of `main`'s `serve` branch so both the
plain non-interactive CLI path and `run_interactive_serve`'s confirm-then-run step
(`interactive.jl`, CHANGELOG.md §1) call the exact same function, the same "one command-name ->
handler mapping regardless of how the arguments were collected" principle
`dispatch_command`/`dispatch_ctl_command` already apply to their own binaries.
"""
function run_serve(host::String, port::Int, workdir::String;
                   batch_threads_pct::Real=20,
                   max_concurrent_queries::Int=0,
                   follower_check_seconds::Real=Server.DEFAULT_FOLLOWER_CHECK_SECONDS,
                   gzip::Bool=Server.DEFAULT_GZIP, gzip_min_bytes::Int=Server.DEFAULT_GZIP_MIN_BYTES)::Cint
    job_mgr = Jobs.init_job_manager(workdir)
    executor = Executors.LocalCLIExecutor()

    warn_open_host(host, port)

    app = Server.AppState(
        workdir,
        job_mgr,
        executor,
        Dict{String, SimilaritySearchEngine.EmbeddedEngine}(),
        ReentrantLock(),
        Server.query_slot_count(Threads.nthreads(), batch_threads_pct, max_concurrent_queries),
        Server.inprocess_batch_cap(Threads.nthreads(), batch_threads_pct)
    )

    # Reopen every dataset already on disk (from a previous run of this same server)
    # before accepting any requests -- otherwise a restarted server could list/describe
    # existing datasets but not search/append/ftsearch/calibrate them until recreated.
    app.followers.check_seconds = Float64(follower_check_seconds)
    reloaded = Server.reload_datasets!(app)
    isempty(reloaded) || println("Reloaded $(length(reloaded)) existing dataset(s) from $workdir: ", reloaded)
    # The followers with a periodic policy are processed by a task of this process, not by a job:
    # a job cannot write to a dataset that this process holds open (CHANGELOG.md §5.12).
    Server.start_follower_task!(app)

    # Crash recovery: anything left in running/ from a previous serve process
    # (killed mid-dispatch) gets requeued before the dispatcher starts (CHANGELOG.md §5.5).
    requeued = Jobs.requeue_stale_running!(job_mgr)
    isempty(requeued) || println("Requeued $(length(requeued)) job(s) orphaned by a previous run: ", requeued)

    # What job execution may use, from the share reserved for it (CHANGELOG.md §2). A job runs as
    # its own process, so the share is spent as a number of processes and a number of threads
    # each; `Base.julia_cmd()` does not carry this process's `--threads`, so without this every
    # job would run on one thread whatever the machine has.
    slots = Server.query_slot_count(Threads.nthreads(), batch_threads_pct, max_concurrent_queries)
    println("Queries: at most $slots at once; a request that finds every slot taken waits for one.")
    println("In-process batch work (indexing, calibration): at most $(Server.inprocess_batch_cap(Threads.nthreads(), batch_threads_pct)) batches at a time, ",
            "so that it does not spread over the threads answering queries.")
    max_concurrent, threads_per_job = Executors.job_thread_budget(Threads.nthreads(), batch_threads_pct)
    println("Job execution: at most $max_concurrent concurrent job(s), $threads_per_job thread(s) each ",
            "($(batch_threads_pct)% of this server's $(Threads.nthreads()) thread(s)). Queries use the rest.")
    errormonitor(@async Executors.run_dispatcher!(job_mgr, executor; max_concurrent, threads_per_job))

    println(gzip ? "Responses of $gzip_min_bytes bytes or more are compressed with gzip when the request accepts it." :
                   "Responses are not compressed ([server] gzip = false).")
    Server.run_server(host, port, app; gzip, gzip_min_bytes)
    return 0
end

"""
    resolve_gzip(server_cfg::AbstractDict) -> (gzip::Bool, gzip_min_bytes::Int)

The compression of the responses, from the `[server]` section of the configuration file
(CHANGELOG.md §5.16). `gzip` is true unless the file sets it to `false`. A `gzip_min_bytes` that is
not a non-negative integer is replaced by the default.
"""
function resolve_gzip(server_cfg::AbstractDict)
    gzip = get(server_cfg, "gzip", Server.DEFAULT_GZIP) !== false
    m = get(server_cfg, "gzip_min_bytes", Server.DEFAULT_GZIP_MIN_BYTES)
    gzip_min_bytes = m isa Integer && !(m isa Bool) && m >= 0 ? Int(m) : Server.DEFAULT_GZIP_MIN_BYTES
    return gzip, gzip_min_bytes
end

"""
    main(args::Vector{String}) -> Cint

Entry point for `similarity-search` (CHANGELOG.md §1's data-operations CLI): the eleven
`build`-through-`load` subcommands plus its own `interactive` guided form. Only ever
reached for this one binary -- `similarity-search-ctl.jl`/`similarity-search-server.jl`
call `main_ctl`/`main_serve` directly instead of this function (each wrapper statically
knows which binary it is, so there's no env-var sniffing needed to pick an entry point,
unlike the `SIMSEARCH_CLI_BIN`-based dispatch a previous chunk used here). `serve` used to
still be reachable through this same parser/function too, sharing it with the data-ops
binary; it now has a genuinely separate `ArgParseSettings` (`build_serve_settings`,
`cli.jl`) and its own `main_serve` below, matching CHANGELOG.md's "thin, single-purpose serve
binary" framing in full, not just for its own fields (chunk 21).
"""
function main(args::Vector{String})::Cint
    parsed_args = parse_commandline(args)

    # `invokelatest` is a dynamic call: Julia compiles the interactive mode only when it runs.
    if parsed_args["%COMMAND%"] == "interactive"
        return Base.invokelatest(run_interactive; config_path=parsed_args["config"])
    elseif parsed_args["%COMMAND%"] !== nothing
        cmd = parsed_args["%COMMAND%"]
        return run_cli_command(parsed_args["config"], cmd, parsed_args[cmd])
    else
        println("No command specified.")
    end

    return 0
end

"""
    main_ctl(args::Vector{String}) -> Cint

Entry point for `similarity-search-ctl` (CHANGELOG.md §1's admin/control CLI): parses against
`build_ctl_settings` (a completely separate `ArgParseSettings` from the data-operations
one -- see `ctl.jl`'s header note) and dispatches through `dispatch_ctl_command`, except
for `interactive` (chunk 16), which routes to `run_interactive_ctl` instead. No
`--config`/workdir loading at all -- every `-ctl` command is a plain HTTP call to
`--host`/`--port`, nothing else.
"""
function main_ctl(args::Vector{String})::Cint
    parsed = parse_ctl_commandline(args)
    base_url = "http://$(parsed["host"]):$(parsed["port"])/api/v1"
    # `invokelatest` is a dynamic call: Julia compiles the interactive mode only when it runs.
    parsed["%COMMAND%"] == "interactive" && return Base.invokelatest(run_interactive_ctl, base_url)
    return dispatch_ctl_command(parsed, base_url)
end

"""
    main_serve(args::Vector{String}) -> Cint

Entry point for `similarity-search-server` (CHANGELOG.md §1): parses against its own
`build_serve_settings` (chunk 21 -- genuinely separate from the data-operations
`build_settings`, not shared) and handles exactly its two commands, `serve` and
`interactive` -- nothing else is reachable through this binary at all.

`serve`'s `--host`/`--port`/`--workdir` (all optional, `cli.jl`) layer over `--config`'s
TOML file over a hardcoded literal, in that priority order -- fixes a real, previously
unnoticed bug found in chunk 18: the original code read `get(config, "workdir", "data")`, a
top-level key `generate_default_config` never actually writes (it's nested under
`[paths]`), so a `--config` file's documented `workdir` setting was silently never applied;
`serve` always fell back to the hardcoded `"data"` regardless of what the TOML said.
"""
function main_serve(args::Vector{String})::Cint
    parsed_args = parse_serve_commandline(args)
    config_path = parsed_args["config"]

    # `invokelatest` is a dynamic call: Julia compiles the interactive mode only when it runs.
    if parsed_args["%COMMAND%"] == "interactive"
        return Base.invokelatest(run_interactive_serve, config_path)
    end

    config = try
        load_config(config_path)
    catch e
        e isa Union{ConfigError,TOML.ParserError} || rethrow()
        println("Error: ", sprint(showerror, e))
        println("Correct ", config_path, ", and start the server again.")
        return Cint(1)
    end
    println("Starting SimilaritySearchServer with config from ", config_path)

    server_cfg = get(config, "server", Dict{String, Any}())
    paths_cfg = get(config, "paths", Dict{String, Any}())
    serve_args = parsed_args["serve"]

    resources_cfg = get(config, "resources", Dict{String, Any}())

    host = something(get(serve_args, "host", nothing), get(server_cfg, "host", "127.0.0.1"))
    port = something(get(serve_args, "port", nothing), get(server_cfg, "port", 8080))
    workdir = something(get(serve_args, "workdir", nothing), get(paths_cfg, "workdir", "data"))
    batch_threads_pct = resolve_batch_threads_pct(resources_cfg)
    configured_slots = get(resources_cfg, "max_concurrent_queries", 0)
    max_concurrent_queries = configured_slots isa Integer ? Int(configured_slots) : 0
    followers_cfg = get(config, "followers", Dict{String, Any}())
    check = get(followers_cfg, "check_seconds", Server.DEFAULT_FOLLOWER_CHECK_SECONDS)
    follower_check_seconds = check isa Real && check > 0 ? Float64(check) : Server.DEFAULT_FOLLOWER_CHECK_SECONDS
    gzip, gzip_min_bytes = resolve_gzip(server_cfg)

    # The plugins are loaded before any dataset is opened, because a follower of a plugin is
    # opened with its leader. A plugin that the configuration declares and that cannot be
    # loaded stops the start (CHANGELOG.md §5.13).
    try
        loaded = Server.load_plugins!(config; base_dir=dirname(abspath(config_path)))
        isempty(loaded) || println("Loaded plugin(s): ", join(loaded, ", "))
    catch e
        e isa Server.PluginLoadError || rethrow()
        println("Error: ", sprint(showerror, e))
        println("Correct or remove [plugins.", e.plugin, "] in ", config_path, ", and start the server again.")
        return Cint(1)
    end

    # The code of a plugin was defined after this function was compiled; `invokelatest` runs the
    # server in the world that has it.
    return Base.invokelatest(run_serve, host, port, workdir; batch_threads_pct, max_concurrent_queries,
                             follower_check_seconds, gzip, gzip_min_bytes)
end

include("precompile_workload.jl")

end # module
