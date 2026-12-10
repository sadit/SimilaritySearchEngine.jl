using Test
using HTTP
using JSON
using SimilaritySearchServer
using SimilaritySearchEngine
using SimilaritySearchServer.Server
using SimilaritySearchEngine.Project
using SimilaritySearchServer.Jobs
using SimilaritySearchServer.Executors
using SimilaritySearchEngine.IndexEngine

# Oxygen.jl registers routes into a module-global router, so running one Oxygen server
# per test file (as the old HTTP.jl-based `with_test_server` did) would have each new
# `run_server` call silently re-point every route's closure at a different `AppState`,
# corrupting whichever server started first. Instead, the whole test suite shares exactly
# one Oxygen server instance, started lazily on first use and reused by every test file.
const TEST_SERVER = Ref{Union{Nothing, NamedTuple}}(nothing)

function _wait_ready(base_url_root::String; timeout::Real=15.0)
    t0 = time()
    while time() - t0 < timeout
        try
            resp = HTTP.get("$base_url_root/readyz"; readtimeout=1, retry=false)
            resp.status == 200 && return true
        catch
            # not up yet
        end
        sleep(0.05)
    end
    return false
end

function ensure_test_server()
    if TEST_SERVER[] === nothing
        workdir = mktempdir()
        job_mgr = Jobs.init_job_manager(workdir)
        executor = LocalCLIExecutor()
        app = AppState(
            workdir,
            job_mgr,
            executor,
            Dict{String, SimilaritySearchEngine.EmbeddedEngine}(),
            ReentrantLock()
        )

        # The dispatcher reads `jobs/` of `workdir` every 0.5 s. At the end of the process, Julia
        # deletes `workdir`, and the next read raises an error. That error is not the failure of a
        # test: the full run of 2026-11-24 printed it after all its tests passed.
        errormonitor(@async try
            Executors.run_dispatcher!(job_mgr, executor)
        catch e
            isdir(workdir) && rethrow()
        end)
        # Periodic followers are checked often, so that their test does not wait for long.
        app.followers.check_seconds = 0.5
        start_follower_task!(app)

        # The test plugin is loaded before the server starts, as `serve` loads `[plugins]`
        # (CHANGELOG.md §5.13). `api/19` uses it.
        load_plugins!(Dict{String,Any}("plugins" => Dict{String,Any}("SSETestPlugin" => Dict{String,Any}(
            "path" => joinpath(@__DIR__, "plugins", "sse_test_plugin.jl"),
            "settings" => Dict{String,Any}("label" => "test")))))

        port = 8765
        run_server("127.0.0.1", port, app; async=true)

        root = "http://127.0.0.1:$port"
        @assert _wait_ready(root) "test server failed to become ready on $root"

        TEST_SERVER[] = (base_url="$root/api/v1", root_url=root, workdir=workdir, app=app)
    end
    return TEST_SERVER[]
end

# The descriptor of a dataset of the test server: `/descriptor.json` of the tree of the dataset
# (PLAN.md §5.19), as the server stores it, without the live fields that the routes add.
_stored_descriptor(id::AbstractString) = SimilaritySearchServer.Server.stored_descriptor(ensure_test_server().app, String(id))

# Calls `f(descriptor)` and writes the descriptor of a loaded dataset of the test server again:
# what a test does to get a descriptor as an earlier version wrote it.
function _edit_descriptor!(f::Function, id::AbstractString)
    fs = SimilaritySearchServer.DatasetTree.tree_of(ensure_test_server().app.handles[String(id)])
    descriptor = SimilaritySearchServer.DatasetTree.read_descriptor(fs)
    f(descriptor)
    SimilaritySearchServer.DatasetTree.write_descriptor!(fs, descriptor)
end

function with_test_server(f::Function)
    srv = ensure_test_server()
    f(srv.base_url, srv.workdir)
end

# Runs `main(args)` in this process and returns its exit code and what it printed.
function _capture_main(main::Function, args::Vector{String})
    path = tempname()
    code = open(path, "w") do io
        redirect_stdout(io) do
            main(args)
        end
    end
    out = read(path, String)
    rm(path, force=true)
    return code, out
end

"""
Runs `SimilaritySearchServer.main_ctl(args)` in-process against the shared test server and
captures whatever it printed, instead of spawning a real `similarity-search-ctl` subprocess
-- `main_ctl` is a thin, already-unit-testable wrapper (parse -> dispatch_ctl_command ->
one HTTP call), and every one of its `ctl_*` handlers only ever `println`s its result, so
capturing stdout is both faster and gives the assertions below direct string access.
"""
_run_ctl(args::Vector{String}) = _capture_main(SimilaritySearchServer.main_ctl, args)

"""
Runs `SimilaritySearchServer.main(args)`, the `similarity-search` command line, in this process.
A subprocess starts Julia again for each command, which takes longer than the command for the
small datasets of the tests. Measured on 2026-11-24, a `build` of 724 vectors took 18.9 s in a
subprocess, and most of that time was compilation. Three tests run the real binary: a `build`
in `cli/01`, and a `searchbatch` and an exit code in `cli/02`. `cli/05` runs the real binary for
the errors of ArgParse, because ArgParse calls `exit()` for them.
"""
_run_cli(args::Vector{String}) = _capture_main(SimilaritySearchServer.main, args)

"""
Runs a `similarity-search` command in this process with [`_run_cli`](@ref), and returns its exit
code. Each argument is converted to a `String`. The commands convert an engine error to an exit
code (`cli_exit_code`), so an exception is a fault of the command. This function does not catch
it, and `@test` reports it as an error. The real binary ends with exit code 1 on an exception, so
a test of the real binary cannot tell a fault from a refusal of the command.
"""
_cli_code(args...) = first(_run_cli(String[string(a) for a in args]))

"Runs a `similarity-search` command with [`_cli_code`](@ref), and returns `true` when its exit code is 0."
_cli_ok(args...) = _cli_code(args...) == 0

"""
Writes a queries file for `searchbatch` and `hsp` from the first `n` rows of `data_path`, a JSON
lines file of items, and returns its path. Each line has the field `field` of a row (`"vector"`
or `"text"`) and no other field: a line of a queries file takes the query and nothing else.
"""
function _queries_file(data_path::AbstractString, field::AbstractString; n::Integer=20)
    path = tempname() * ".jsonl"
    open(path, "w") do io
        for line in Iterators.take(eachline(data_path), n)
            println(io, JSON.json(Dict(field => JSON.parse(line; dicttype=Dict{String,Any})[field])))
        end
    end
    return path
end

"The fields of an item of a dataset that indexes `payload`: `\"vector\"` or `\"text\"`."
_item_fields(payload::AbstractString) = ("doc_id", "keywords", payload)

"""
The rows of `test/data/*.jsonl` have a `text` and a `vector`, and an item takes the payload of
its kind of dataset only. `_items(rows, "vector")` are the items of a dense dataset, and
`_items(rows, "text")` those of a text dataset: each one has `doc_id`, `keywords` and `payload`.
"""
_items(rows, payload::AbstractString) =
    [Dict{String,Any}(f => r[f] for f in _item_fields(payload)) for r in rows]

"The first `n` rows of the JSON lines file `data_path` (all of them by default), as dictionaries."
function _rows(data_path::AbstractString; n::Union{Nothing,Integer}=nothing)
    lines = n === nothing ? eachline(data_path) : Iterators.take(eachline(data_path), n)
    return [JSON.parse(line; dicttype=Dict{String,Any}) for line in lines]
end

"""
Writes the input file of `build` for a dataset that indexes `payload` (`"vector"` or `"text"`),
from the first `n` rows of `data_path`, and returns its path.
"""
function _items_file(data_path::AbstractString, payload::AbstractString; n::Union{Nothing,Integer}=nothing)
    path = tempname() * ".jsonl"
    open(path, "w") do io
        foreach(item -> println(io, JSON.json(item)), _items(_rows(data_path; n), payload))
    end
    return path
end
