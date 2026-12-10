using Test
using HTTP
using JSON
import RocksDB

# A dataset of the server is a tree (PLAN.md §5.19): the project in `/project`, the descriptor in
# `/descriptor.json`, the operation log in `/oplog/`, and the mapped files in `<id>.mapped`.
@testset "22. A dataset is a tree: descriptor, operation log, mapped files, delete" begin
    with_test_server() do base_url, workdir
        app = ensure_test_server().app
        DT = SimilaritySearchServer.DatasetTree
        root = joinpath(workdir, "datasets")
        post(path, body) = HTTP.post("$base_url/$path", [], JSON.json(body); status_exception=false)
        get_(path) = HTTP.get("$base_url/$path"; status_exception=false)
        parsed(r) = JSON.parse(String(copy(r.body)))
        data_path = joinpath(@__DIR__, "..", "..", "..", "test", "data", "frankenstein.jsonl")
        docs = [JSON.parse(line) for line in readlines(data_path)[1:20]]
        new_dataset = Dict("id" => "tree_ds", "index_type" => "exhaustive_search", "distance" => "L2", "max_k" => 30)

        @test post("datasets", new_dataset).status == 201
        @test post("datasets/tree_ds/append", Dict("items" => _items(docs, "vector"))).status == 200

        # What is on the file system: the database of the tree, and the mapped files beside it.
        @test isfile(joinpath(root, "tree_ds", "CURRENT"))
        @test !isfile(joinpath(root, "tree_ds", "descriptor.json"))
        @test isfile(joinpath(root, "tree_ds.mapped", "project", "dense_vectors.mmapdb"))
        # What is in the tree.
        fs = DT.tree_of(app.handles["tree_ds"])
        @test readdir(fs, "/") == ["descriptor.json", "oplog", "project"]
        @test JSON.parse(get(fs, "/descriptor.json", nothing)).max_k == 30
        @test _stored_descriptor("tree_ds")["index_kind"] == "exhaustive_search"

        # A dataset is created once: a second request with its id is refused, and it changes nothing.
        r = post("datasets", merge(new_dataset, Dict("index_type" => "searchgraph", "max_k" => 7)))
        @test r.status == 400 && parsed(r).kind == "InvalidOption" && occursin("created once", parsed(r).error)
        @test _stored_descriptor("tree_ds")["max_k"] == 30

        # The directory of the mapped files is not a dataset: the list has the datasets only.
        listed = parsed(get_("datasets"))
        @test "tree_ds" in [d.id for d in listed.datasets]
        @test listed.total == count(n -> isfile(joinpath(root, n, "CURRENT")), readdir(root))
        @test !any(d -> occursin('.', d.id), listed.datasets)
        @test get_("datasets/tree_ds.mapped").status == 400

        # The operation log: one file for each record. The names are in the order of the time.
        q = docs[3].vector
        for _ in 1:3
            @test post("datasets/tree_ds/search", Dict("vector" => q, "k" => 5)).status == 200
        end
        @test post("datasets/tree_ds/delete", Dict("_id" => 20)).status == 200
        names = readdir(fs, "/oplog")
        @test length(names) == 5 && issorted(names) && allunique(names)
        @test all(n -> occursin(r"^\d{8}T\d{9}-\d{10}\.json$", n), names)
        log = parsed(get_("datasets/tree_ds/log"))
        @test log.total == 5 && [e.operation for e in log.entries] == ["delete", "search", "search", "search", "append"]
        # A name has the UTC time before the counter of the process, so the record of an earlier
        # run of the server is before a new one, whatever its counter was.
        first_name, second_name = DT.oplog_name(), DT.oplog_name()
        @test first_name < second_name
        @test "20200101T000000.000-9999999999" < first_name

        # A dataset that is not loaded is read with a read-only open of its tree.
        @test post("admin/datasets/tree_ds/unload", Dict()).status == 200
        detail = parsed(get_("datasets/tree_ds"))
        @test detail.loaded == false && detail.index_kind == "exhaustive_search" && detail.max_k == 30
        @test get_("datasets/tree_ds/log").status == 404
        # The engine refuses to create a project over one that exists, also when it is not loaded.
        r = post("datasets", new_dataset)
        @test r.status == 400 && parsed(r).kind == "InvalidOption"
        # `reload` with `max_k` writes the descriptor of a dataset that is not loaded, and loads it.
        @test post("admin/datasets/tree_ds/reload", Dict("max_k" => 40)).status == 200
        detail = parsed(get_("datasets/tree_ds"))
        @test detail.loaded == true && detail.max_k == 40 && detail.doc_count == 20 && detail.tombstone_count == 1
        # The log is in the tree, so it is there after the reload, in the same order.
        log = parsed(get_("datasets/tree_ds/log"))
        @test log.total == 5 && last(log.entries).operation == "append"

        # A project that does not exist is a `NotFound` of the engine: 404, and exit code 4.
        missing_project = SimilaritySearchEngine.UnknownProject("/project", "the directory holds no project")
        @test SimilaritySearchServer.Server.engine_error_response(missing_project).status == 404
        @test SimilaritySearchServer.cli_exit_code(missing_project) == 4
        @test_throws SimilaritySearchEngine.UnknownProject SimilaritySearchEngine.open_project(root, "tree_absent")
        @test !ispath(joinpath(root, "tree_absent"))

        # A dataset of version 0.3 or earlier is a database with column families. No earlier layout is
        # read: `serve` stops when it reloads the datasets, with an error that names the directory.
        old_workdir = mktempdir()
        old_dataset = joinpath(old_workdir, "datasets", "old_ds")
        mkpath(old_dataset)
        close(RocksDB.opendb(old_dataset; column_families=["default", "records", "op_log"], create_if_missing=true,
                             create_missing_column_families=true))
        old_app = AppState(old_workdir, Jobs.init_job_manager(old_workdir), LocalCLIExecutor(),
                           Dict{String, SimilaritySearchEngine.EmbeddedEngine}(), ReentrantLock())
        old_error = try
            reload_datasets!(old_app)
        catch e
            e
        end
        @test old_error isa SimilaritySearchEngine.CorruptedStorage
        @test occursin("an earlier version wrote it", old_error.msg) && occursin(old_dataset, old_error.msg)

        # Deleting a dataset removes its tree and its mapped files.
        @test HTTP.delete("$base_url/datasets/tree_ds").status == 200
        @test !ispath(joinpath(root, "tree_ds")) && !ispath(joinpath(root, "tree_ds.mapped"))
        @test get_("datasets/tree_ds").status == 404
        @test HTTP.delete("$base_url/datasets/tree_ds").status == 200          # nothing is left to delete

        # A dataset that is not loaded is deleted too, and its followers are checked first.
        @test post("datasets", merge(new_dataset, Dict("id" => "tree_ds2"))).status == 201
        @test post("datasets/tree_ds2/append", Dict("items" => _items(docs, "vector"))).status == 200
        @test post("datasets/tree_ds2/followers", Dict("name" => "kw", "kind" => "keyword", "source" => "keywords")).status == 201
        @test post("admin/datasets/tree_ds2/unload", Dict()).status == 200
        r = HTTP.delete("$base_url/datasets/tree_ds2"; status_exception=false)
        @test r.status == 409 && parsed(r).kind == "HasFollowers" && occursin("tree_ds2/kw", parsed(r).error)
        @test post("admin/datasets/tree_ds2/reload", Dict()).status == 200
        @test HTTP.delete("$base_url/datasets/tree_ds2/followers/kw").status == 200
        @test post("admin/datasets/tree_ds2/unload", Dict()).status == 200
        @test HTTP.delete("$base_url/datasets/tree_ds2").status == 200
        @test !ispath(joinpath(root, "tree_ds2")) && !ispath(joinpath(root, "tree_ds2.mapped"))
    end
end
