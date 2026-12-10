using Test
using JSON
using TOML
import SHA
import RocksDB
using SimilaritySearchEngine

@testset "CLI Dump/Load Tests" begin
    workdir = mktempdir()
    data_path = joinpath(@__DIR__, "..", "..", "..", "test", "data", "frankenstein.jsonl")
    RFS = RocksDB.RocksFS
    sha(file) = bytes2hex(open(SHA.sha256, file))
    # A file of the tree of a dataset, read with a read-only open, or `nothing`.
    tree_file(root, id, path) = SimilaritySearchServer.DatasetTree.with_dataset_tree(fs -> get(fs, path, nothing), root, id; readonly=true)
    nothing_left(id) = !ispath(joinpath(workdir, "datasets", id)) && !ispath(joinpath(workdir, "datasets", id * ".mapped"))

    # Every command runs in this process (`_cli_ok`, `_cli_code`, `_run_cli`).

    # --- Dense (searchgraph) round-trip ------------------------------------------

    @test _cli_ok("build", "--dataset", "dump_dense", "--input", _items_file(data_path, "vector"), "--index-kind", "searchgraph", "--distance", "L2",
                  "--workdir", workdir, "--max-k", 250)
    # `build` writes over nothing: a dataset that exists is refused by the engine, exit code 2.
    code, out = _run_cli(["build", "--dataset", "dump_dense", "--input", _items_file(data_path, "vector"), "--index-kind", "searchgraph",
                          "--workdir", workdir])
    @test code == 2 && occursin("already holds files", out)

    # The layout of a bundle (PLAN.md §5.19): `manifest.toml`, `tree/` and `mapped/`.
    bundle_dense = joinpath(workdir, "bundle_dense")
    @test _cli_ok("dump", "--dataset", "dump_dense", "--workdir", workdir, "--output", bundle_dense)
    @test sort(readdir(bundle_dense)) == ["manifest.toml", "mapped", "tree"]
    @test isfile(joinpath(bundle_dense, "tree", "manifest.toml")) && isfile(joinpath(bundle_dense, "tree", "part-0000.tar.zst"))
    manifest = TOML.parsefile(joinpath(bundle_dense, "manifest.toml"))
    @test manifest["format"] == "similarity-search-bundle" && manifest["version"] == 1
    @test manifest["project_id"] == "dump_dense"
    @test manifest["index_kind"] == "searchgraph"
    @test manifest["record_count"] == 724
    @test isempty(manifest["followers"])
    # `max_k` (CHANGELOG.md §5.16) goes from `build` to the bundle, and from the bundle to the server.
    @test manifest["max_k"] == 250
    # One entry for each mapped file, with its rows, its size and its SHA-256.
    vectors = only(manifest["mapped"])
    vectors_file = joinpath(bundle_dense, "mapped", "project", "dense_vectors.mmapdb")
    @test vectors["path"] == "project/dense_vectors.mmapdb" && vectors["rows"] == 724
    @test isfile(vectors_file) && vectors["bytes"] == filesize(vectors_file) && vectors["sha256"] == sha(vectors_file)

    code, out = _run_cli(["load", "--bundle", bundle_dense, "--dataset", "dump_dense_restored", "--workdir", workdir])
    @test code == 0 && occursin("724 record(s) and 1 mapped file(s)", out)
    @test isdir(joinpath(workdir, "datasets", "dump_dense_restored"))
    @test isfile(joinpath(workdir, "datasets", "dump_dense_restored.mapped", "project", "dense_vectors.mmapdb"))
    # The descriptor is in the tree of the dataset, with the new id.
    restored_descriptor = JSON.parse(tree_file(joinpath(workdir, "datasets"), "dump_dense_restored", "/descriptor.json"))
    @test restored_descriptor.id == "dump_dense_restored" && restored_descriptor.max_k == 250
    @test restored_descriptor.index_kind == "searchgraph" && restored_descriptor.distance == "L2"
    # A row is a JSON file of the tree, with the fields of a record.
    first_row = JSON.parse(tree_file(joinpath(workdir, "datasets"), "dump_dense_restored", "/project/rows/0000000001.json"))
    @test sort!(collect(String.(keys(first_row)))) == ["_id", "doc_id", "keywords"] && first_row._id == 1

    desc_orig = tempname()
    desc_restored = tempname()
    @test _cli_ok("describe", "--dataset", "dump_dense", "--workdir", workdir, "--output", desc_orig)
    @test _cli_ok("describe", "--dataset", "dump_dense_restored", "--workdir", workdir, "--output", desc_restored)
    d1 = JSON.parse(read(desc_orig, String))
    d2 = JSON.parse(read(desc_restored, String))
    @test d1.doc_count == d2.doc_count == 724
    @test d1.max_k == d2.max_k == 250
    @test d1.tombstone_count == d2.tombstone_count == 0
    # Same distance_stats confirms the restored index is byte-for-byte the same graph,
    # not just "a graph over the same data" (rebuilding from rows would generally differ).
    @test d1.distance_stats.nn_dist_min == d2.distance_stats.nn_dist_min
    @test d1.distance_stats.nn_dist_mean == d2.distance_stats.nn_dist_mean
    @test d1.distance_stats.nn_dist_max == d2.distance_stats.nn_dist_max

    first_restored_item(id) = begin
        h = SimilaritySearchEngine.open_project(joinpath(workdir, "datasets"), id; read_only=true)
        it = only(SimilaritySearchEngine.fetch_items(h, [1]))
        SimilaritySearchEngine.close_project!(h)
        it
    end
    @test first_restored_item("dump_dense_restored").doc_id == JSON.parse(readlines(data_path)[1]).doc_id
    @test first_restored_item("dump_dense_restored").payload == Float32.(JSON.parse(readlines(data_path)[1]).vector)

    # --- A bundle that fails a check is not loaded, and it leaves nothing at the target ----

    # A part of `tree/` whose bytes changed: `RocksFS.load` compares its SHA-256 with the manifest.
    bad_part = joinpath(workdir, "bundle_bad_part")
    cp(bundle_dense, bad_part)
    open(io -> write(io, 0x00), joinpath(bad_part, "tree", "part-0000.tar.zst"), "a")
    code, out = _run_cli(["load", "--bundle", bad_part, "--dataset", "dump_bad_part", "--workdir", workdir])
    @test code == 70 && occursin("SHA-256", out) && nothing_left("dump_bad_part")

    # A mapped file whose bytes changed.
    bad_mapped = joinpath(workdir, "bundle_bad_mapped")
    cp(bundle_dense, bad_mapped)
    open(joinpath(bad_mapped, "mapped", "project", "dense_vectors.mmapdb"), "r+") do io
        seek(io, 5000)
        write(io, 0xff)
    end
    code, out = _run_cli(["load", "--bundle", bad_mapped, "--dataset", "dump_bad_mapped", "--workdir", workdir])
    @test code == 70 && occursin("SHA-256 of the mapped file project/dense_vectors.mmapdb", out) && nothing_left("dump_bad_mapped")

    # A mapped file that is missing.
    rm(joinpath(bad_mapped, "mapped", "project", "dense_vectors.mmapdb"))
    code, out = _run_cli(["load", "--bundle", bad_mapped, "--dataset", "dump_bad_mapped", "--workdir", workdir])
    @test code == 70 && occursin("is missing the mapped file", out) && nothing_left("dump_bad_mapped")

    # A manifest with a key that this version does not write: no key of an input file is ignored.
    extra_key = joinpath(workdir, "bundle_extra_key")
    cp(bundle_dense, extra_key)
    open(io -> TOML.print(io, merge(manifest, Dict("meta_schema" => "x"))), joinpath(extra_key, "manifest.toml"), "w")
    code, out = _run_cli(["load", "--bundle", extra_key, "--dataset", "dump_extra_key", "--workdir", workdir])
    @test code == 70 && occursin("meta_schema", out) && nothing_left("dump_extra_key")

    # A bundle of an earlier version has `manifest.json`, `dataset.jsonl` and `project/`. No
    # earlier layout is read.
    old_bundle = joinpath(workdir, "bundle_old")
    mkpath(joinpath(old_bundle, "project"))
    write(joinpath(old_bundle, "manifest.json"), "{}")
    write(joinpath(old_bundle, "dataset.jsonl"), "")
    code, out = _run_cli(["load", "--bundle", old_bundle, "--dataset", "dump_old", "--workdir", workdir])
    @test code == 70 && occursin("written by an earlier version", out) && nothing_left("dump_old")

    # --- The dataset changed while it was dumped --------------------------------------------

    # A project with more rows than vectors is what `dump` sees when an `append` is writing its
    # batch: the rows are written before the vectors. `dump` refuses it, with exit code 5, and
    # leaves no bundle. Here the tree has 30 rows and the file of the vectors has 20.
    for (name, n) in (("torn", 30), ("torn_short", 20))
        @test _cli_ok("build", "--dataset", name, "--input", _items_file(data_path, "vector"; n), "--index-kind", "exhaustive_search",
                      "--workdir", workdir)
    end
    rm(joinpath(workdir, "torn.mapped"); recursive=true)
    cp(joinpath(workdir, "torn_short.mapped"), joinpath(workdir, "torn.mapped"))
    torn_bundle = joinpath(workdir, "bundle_torn")
    code, out = _run_cli(["dump", "--dataset", "torn", "--workdir", workdir, "--output", torn_bundle])
    @test code == 5 && occursin("the tree has 30 row(s) and the file of the vectors has 20", out) && !ispath(torn_bundle)
    # What the check compares: the rows of the tree and the mapped files, read again after the copy.
    let S = SimilaritySearchServer, spec = DenseVectors(Dist.SqL2(); index=Exhaustive())
        rows_path = "/project/rows"
        mapped_root = joinpath(workdir, "torn_short.mapped")
        entry(rows) = [Dict{String,Any}("path" => "project/dense_vectors.mmapdb", "rows" => rows)]
        @test S.DatasetTree.with_dataset_tree(fs -> S.DatasetTree.row_count(fs, rows_path), workdir, "torn_short"; readonly=true) == 20
        @test S._dump_inconsistency(workdir, "torn_short", rows_path, 20, mapped_root, entry(20), spec, 20) === nothing
        @test occursin("it had 19 row(s) and now it has 20", S._dump_inconsistency(workdir, "torn_short", rows_path, 19, mapped_root, entry(20), spec, 20))
        @test occursin("had 18 row(s) and now it has 20", S._dump_inconsistency(workdir, "torn_short", rows_path, 20, mapped_root, entry(18), spec, 20))
        @test occursin("its mapped files were", S._dump_inconsistency(workdir, "torn_short", rows_path, 20, mapped_root, Dict{String,Any}[], spec, 20))
        # A sparse project has no mapped file: its index has one item for each row of the tree.
        sparse = SparseVectors(50)
        @test S._dump_inconsistency(workdir, "torn_short", rows_path, 20, joinpath(workdir, "absent.mapped"), Dict{String,Any}[], sparse, 20) === nothing
        @test occursin("the index has 12 item(s)", S._dump_inconsistency(workdir, "torn_short", rows_path, 20, joinpath(workdir, "absent.mapped"), Dict{String,Any}[], sparse, 12))
    end

    # A dataset without items is dumped and loaded: it has no row and no mapped file.
    empty_input = joinpath(workdir, "empty.jsonl")
    touch(empty_input)
    @test _cli_ok("build", "--dataset", "dump_empty", "--input", empty_input, "--index-kind", "exhaustive_search",
                  "--workdir", workdir)
    bundle_empty = joinpath(workdir, "bundle_empty")
    @test _cli_ok("dump", "--dataset", "dump_empty", "--workdir", workdir, "--output", bundle_empty)
    empty_manifest = TOML.parsefile(joinpath(bundle_empty, "manifest.toml"))
    @test empty_manifest["record_count"] == 0 && isempty(empty_manifest["mapped"])
    @test _cli_ok("load", "--bundle", bundle_empty, "--dataset", "dump_empty_restored", "--workdir", workdir)
    @test isdir(joinpath(workdir, "datasets", "dump_empty_restored"))

    out_search = tempname()
    @test _cli_ok("searchbatch", "--dataset", "dump_dense_restored", "--queries", _queries_file(data_path, "vector"), "--output", out_search, "--k", 5,
                  "--workdir", workdir)
    lines = readlines(out_search)
    @test length(lines) > 0
    @test length(JSON.parse(lines[1]).ids) > 0

    # --- Text (bm25_invfile) round-trip ------------------------------------------

    @test _cli_ok("build", "--dataset", "dump_lex", "--input", _items_file(data_path, "text"), "--index-kind", "bm25_invfile", "--workdir", workdir)

    bundle_lex = joinpath(workdir, "bundle_lex")
    @test _cli_ok("dump", "--dataset", "dump_lex", "--workdir", workdir, "--output", bundle_lex)
    lex_manifest = TOML.parsefile(joinpath(bundle_lex, "manifest.toml"))
    # A text project has no mapped file: its index is in the tree.
    @test lex_manifest["max_k"] == 100 && lex_manifest["record_count"] == 724 && isempty(lex_manifest["mapped"])
    @test _cli_ok("load", "--bundle", bundle_lex, "--dataset", "dump_lex_restored", "--workdir", workdir)
    @test !ispath(joinpath(workdir, "datasets", "dump_lex_restored.mapped"))
    # The engine makes no mount point, so the tree of a dataset has none, dumped or loaded.
    mounts_of(root, id) = SimilaritySearchServer.DatasetTree.with_dataset_tree(RFS.mounts, root, id; readonly=true)
    @test isempty(mounts_of(workdir, "dump_lex")) && isempty(mounts_of(joinpath(workdir, "datasets"), "dump_lex_restored"))

    desc_lex_restored = tempname()
    @test _cli_ok("describe", "--dataset", "dump_lex_restored", "--workdir", workdir, "--output", desc_lex_restored)
    dl = JSON.parse(read(desc_lex_restored, String))
    @test dl.kind == "bm25_invfile"
    @test dl.doc_count == 724
    @test dl.vocab.vocsize > 0
    @test dl.vocab.trainsize == 724
    # The restored index answers a text search with the restored vocabulary.
    lex_queries = joinpath(workdir, "lex_queries.jsonl")
    lex_rows = [JSON.parse(l) for l in readlines(data_path)[[30, 200]]]
    write(lex_queries, join([JSON.json(Dict("text" => r.text)) for r in lex_rows], "\n"))
    lex_out = tempname()
    @test _cli_ok("searchbatch", "--dataset", "dump_lex_restored", "--queries", lex_queries, "--output", lex_out, "--k", 3,
                  "--workdir", workdir)
    @test [id in JSON.parse(l).ids for (id, l) in zip((30, 200), readlines(lex_out))] == [true, true]
    # A text dataset keeps no text: the restored items have their records and no payload.
    lex_item = first_restored_item("dump_lex_restored")
    @test lex_item.payload === nothing && lex_item.doc_id == JSON.parse(readlines(data_path)[1]).doc_id

    # --- Error paths ---------------------------------------------------------------

    # The command refuses each of these before it calls the engine: exit code 1.
    @test _cli_code("dump", "--dataset", "does_not_exist", "--workdir", workdir, "--output", joinpath(workdir, "bundle_missing")) == 1

    empty_bundle_target = joinpath(workdir, "bundle_already_exists")
    mkpath(empty_bundle_target)
    @test _cli_code("dump", "--dataset", "dump_dense", "--workdir", workdir, "--output", empty_bundle_target) == 1 # output already exists

    @test _cli_code("load", "--bundle", bundle_dense, "--dataset", "dump_dense_restored", "--workdir", workdir) == 1 # target already exists

    # A directory without a manifest is not a bundle, and a bundle needs `tree/`.
    @test _cli_code("load", "--bundle", empty_bundle_target, "--dataset", "from_incomplete", "--workdir", workdir) == 1
    no_tree = joinpath(workdir, "bundle_no_tree")
    mkpath(no_tree)
    cp(joinpath(bundle_empty, "manifest.toml"), joinpath(no_tree, "manifest.toml"))
    code, out = _run_cli(["load", "--bundle", no_tree, "--dataset", "from_incomplete", "--workdir", workdir])
    @test code == 1 && occursin("missing tree/", out) && nothing_left("from_incomplete")

    # --- What is in the working directory and is not a dataset of this version ---------------

    # A database of version 0.3 or earlier has column families. No earlier layout is read: the
    # engine raises `CorruptedStorage`, and a command exits with 70.
    close(RocksDB.opendb(joinpath(workdir, "from_03"); column_families=["default", "records", "op_log"], create_if_missing=true,
                         create_missing_column_families=true))
    for command in (["describe", "--dataset", "from_03"], ["dump", "--dataset", "from_03", "--output", joinpath(workdir, "bundle_03")],
                    ["rebuild", "--dataset", "from_03"])
        code, out = _run_cli(vcat(command, ["--workdir", workdir]))
        @test code == 70 && occursin("an earlier version of the engine wrote it", out)
    end
    @test !ispath(joinpath(workdir, "bundle_03"))
    # A tree without a project is not a dataset: `UnknownProject`, a `NotFound`, exit code 4.
    fs = RFS.openfs(joinpath(workdir, "only_files"))
    write(fs, "/notes.txt", "no project here")
    close(fs)
    code, out = _run_cli(["describe", "--dataset", "only_files", "--workdir", workdir])
    @test code == 4 && occursin("holds no project", out)
    # A directory without a database is not found by the command itself: exit code 1.
    mkpath(joinpath(workdir, "just_a_directory"))
    @test _cli_code("describe", "--dataset", "just_a_directory", "--workdir", workdir) == 1

    rm(workdir, force=true, recursive=true)
end
