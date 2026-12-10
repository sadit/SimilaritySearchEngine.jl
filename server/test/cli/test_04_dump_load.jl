using Test
using JSON
using RocksDB
using SimilaritySearchEngine

@testset "CLI Dump/Load Tests" begin
    workdir = mktempdir()
    data_path = joinpath(@__DIR__, "..", "..", "..", "test", "data", "frankenstein.jsonl")

    # Every command runs in this process (`_cli_ok`, `_cli_code`, `_run_cli`).

    # --- Dense (searchgraph) round-trip ------------------------------------------

    @test _cli_ok("build", "--dataset", "dump_dense", "--input", _items_file(data_path, "vector"), "--index-kind", "searchgraph", "--distance", "L2",
                  "--workdir", workdir, "--max-k", 250)

    bundle_dense = joinpath(workdir, "bundle_dense")
    @test _cli_ok("dump", "--dataset", "dump_dense", "--workdir", workdir, "--output", bundle_dense)
    @test isfile(joinpath(bundle_dense, "dataset.jsonl"))
    @test isdir(joinpath(bundle_dense, "project"))
    @test isfile(joinpath(bundle_dense, "manifest.json"))
    manifest = JSON.parse(read(joinpath(bundle_dense, "manifest.json"), String))
    @test manifest.project_id == "dump_dense"
    @test manifest.index_kind == "searchgraph"
    @test manifest.record_count == 724
    # `max_k` (CHANGELOG.md §5.16) goes from `build` to the bundle, and from the bundle to the server.
    @test manifest.max_k == 250

    @test _cli_ok("load", "--bundle", bundle_dense, "--dataset", "dump_dense_restored", "--workdir", workdir)
    @test isdir(joinpath(workdir, "datasets", "dump_dense_restored"))
    @test JSON.parse(read(joinpath(workdir, "datasets", "dump_dense_restored", "descriptor.json"))).max_k == 250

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

    # --- The records of a bundle are JSON lines (CHANGELOG.md §5.16, phase 9c) ------------

    lines = readlines(joinpath(bundle_dense, "dataset.jsonl"))
    @test length(lines) == 724
    first_item = JSON.parse(lines[1])
    @test first_item._id == 1 && first_item.deleted == false
    # A line has the fields of a record and `deleted` (PLAN.md §5.18).
    @test sort!(collect(String.(keys(first_item)))) == ["_id", "deleted", "doc_id", "keywords"]
    first_restored_item(id) = begin
        h = SimilaritySearchEngine.open_project(joinpath(workdir, "datasets"), id; read_only=true)
        it = only(SimilaritySearchEngine.fetch_items(h, [1]))
        SimilaritySearchEngine.close_project!(h)
        it
    end

    # A line edited with new `keywords` is restored by `load`.
    edited_bundle = joinpath(workdir, "bundle_edited")
    cp(bundle_dense, edited_bundle)
    edited = JSON.parse(lines[1]; dicttype=Dict{String,Any})
    edited["keywords"] = ["note=edited"]
    write(joinpath(edited_bundle, "dataset.jsonl"), join(vcat(JSON.json(edited), lines[2:end]), "\n") * "\n")
    code, out = _run_cli(["load", "--bundle", edited_bundle, "--dataset", "dump_edited", "--workdir", workdir])
    @test code == 0 && occursin("724 line(s)", out)
    edited["doc_id"] = "renamed_1"
    write(joinpath(edited_bundle, "dataset.jsonl"), join(vcat(JSON.json(edited), lines[2:end]), "\n") * "\n")
    code, out = _run_cli(["load", "--bundle", edited_bundle, "--dataset", "dump_renamed", "--workdir", workdir])
    @test code == 0
    # An edited `doc_id` replaces the earlier one: a fetch by the new one finds the item, and a
    # fetch by the earlier one finds nothing (`Project.replace_metadata!`).
    let h = SimilaritySearchEngine.open_project(joinpath(workdir, "datasets"), "dump_renamed"; read_only=true)
        @test [it._id for it in SimilaritySearchEngine.fetch_items(h, ["renamed_1"])] == [1]
        @test isempty(SimilaritySearchEngine.fetch_items(h, [first_item.doc_id]))
        @test only(SimilaritySearchEngine.fetch_items(h, [1])).doc_id == "renamed_1"
        SimilaritySearchEngine.close_project!(h)
    end
    restored = first_restored_item("dump_edited")
    @test restored.keywords == ["note=edited"] && restored.doc_id == first_item.doc_id
    @test restored.payload == first_restored_item("dump_dense_restored").payload

    # A bundle without `dataset.jsonl` is loaded from `project/`, which holds the same records.
    no_lines = joinpath(workdir, "bundle_no_lines")
    cp(bundle_dense, no_lines)
    rm(joinpath(no_lines, "dataset.jsonl"))
    code, out = _run_cli(["load", "--bundle", no_lines, "--dataset", "dump_no_lines", "--workdir", workdir])
    @test code == 0 && occursin("0 line(s)", out)
    @test first_restored_item("dump_no_lines").doc_id == first_item.doc_id
    @test first_restored_item("dump_no_lines").keywords == collect(first_item.keywords)

    # A bundle whose project the engine does not open is not loaded, and it leaves no dataset.
    # The engine opens no project of an earlier version (PLAN.md §5.18): such a project has a
    # column family that this version does not write, as `meta` here.
    old_bundle = joinpath(workdir, "bundle_old")
    cp(bundle_dense, old_bundle)
    old_project = joinpath(old_bundle, "project")
    db = RocksDB.opendb(old_project; column_families=vcat(RocksDB.list_column_families(old_project), "meta"),
                        create_missing_column_families=true)
    close(db)
    code, out = _run_cli(["load", "--bundle", old_bundle, "--dataset", "dump_old", "--workdir", workdir])
    @test code == 70 && occursin("an earlier version of the engine wrote it", out)
    @test !ispath(joinpath(workdir, "datasets", "dump_old"))

    # A line with a field that a record does not have stops `load` before anything is copied:
    # `load` would not write that field anywhere.
    extra_bundle = joinpath(workdir, "bundle_extra")
    cp(bundle_dense, extra_bundle)
    extra = JSON.parse(lines[2]; dicttype=Dict{String,Any})
    extra["meta"] = Dict("note" => "edited")
    write(joinpath(extra_bundle, "dataset.jsonl"), join(vcat(lines[1], JSON.json(extra), lines[3:end]), "\n") * "\n")
    code, out = _run_cli(["load", "--bundle", extra_bundle, "--dataset", "dump_extra", "--workdir", workdir])
    @test code == 2 && occursin("line 2", out) && occursin("meta", out)
    @test !ispath(joinpath(workdir, "datasets", "dump_extra"))

    # A line that cannot be read stops `load` before anything is copied.
    bad_bundle = joinpath(workdir, "bundle_bad")
    cp(no_lines, bad_bundle)
    write(joinpath(bad_bundle, "dataset.jsonl"), "not json\n")
    code, out = _run_cli(["load", "--bundle", bad_bundle, "--dataset", "dump_bad", "--workdir", workdir])
    @test code == 2 && occursin("line 1", out) && !ispath(joinpath(workdir, "datasets", "dump_bad"))

    # A dataset without items is dumped and loaded: its `dataset.jsonl` is empty.
    empty_input = joinpath(workdir, "empty.jsonl")
    touch(empty_input)
    @test _cli_ok("build", "--dataset", "dump_empty", "--input", empty_input, "--index-kind", "exhaustive_search",
                  "--workdir", workdir)
    bundle_empty = joinpath(workdir, "bundle_empty")
    @test _cli_ok("dump", "--dataset", "dump_empty", "--workdir", workdir, "--output", bundle_empty)
    @test filesize(joinpath(bundle_empty, "dataset.jsonl")) == 0
    @test JSON.parse(read(joinpath(bundle_empty, "manifest.json"), String)).record_count == 0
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
    @test JSON.parse(read(joinpath(bundle_lex, "manifest.json"), String)).max_k == 100
    @test _cli_ok("load", "--bundle", bundle_lex, "--dataset", "dump_lex_restored", "--workdir", workdir)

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

    incomplete_bundle = joinpath(workdir, "incomplete_bundle")
    mkpath(incomplete_bundle)
    write(joinpath(incomplete_bundle, "manifest.json"), "{}") # missing project/
    @test _cli_code("load", "--bundle", incomplete_bundle, "--dataset", "from_incomplete", "--workdir", workdir) == 1

    rm(workdir, force=true, recursive=true)
end
