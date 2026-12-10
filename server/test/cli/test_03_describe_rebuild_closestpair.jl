using Test
using JSON

@testset "CLI Describe/Rebuild/Closestpair Tests" begin
    workdir = mktempdir()
    data_path = joinpath(@__DIR__, "..", "..", "..", "test", "data", "frankenstein.jsonl")

    # Every command runs in this process (`_cli_ok`, `_cli_code`). Each command opens the
    # project from its files and closes it.

    # --- Dense (searchgraph) ---------------------------------------------------

    @test _cli_ok("build", "--dataset", "desc_dense", "--input", _items_file(data_path, "vector"), "--index-kind", "searchgraph", "--distance", "L2", "--workdir", workdir)

    desc_out = tempname()
    @test _cli_ok("describe", "--dataset", "desc_dense", "--workdir", workdir, "--output", desc_out)
    desc = JSON.parse(read(desc_out, String))
    @test desc.id == "desc_dense"
    # `describe` now names the kind in the same vocabulary `--index-kind` takes
    @test desc.kind == "searchgraph"
    @test desc.doc_count == 724
    @test desc.tombstone_count == 0
    @test desc.tombstone_ratio == 0.0
    @test !isempty(desc.distance)
    @test desc.distance_stats.sample_size > 0
    @test desc.distance_stats.nn_dist_min >= 0
    @test desc.distance_stats.nn_dist_max >= desc.distance_stats.nn_dist_min
    @test desc.beamsearch_baseline.bsize > 0

    cp_out = tempname()
    @test _cli_ok("closestpair", "--dataset", "desc_dense", "--workdir", workdir, "--output", cp_out, "--min-k", 8)
    cp = JSON.parse(read(cp_out, String))
    @test cp.i != cp.j
    @test cp.dist >= 0

    @test _cli_ok("rebuild", "--dataset", "desc_dense", "--workdir", workdir)

    desc_out2 = tempname()
    @test _cli_ok("describe", "--dataset", "desc_dense", "--workdir", workdir, "--output", desc_out2)
    desc2 = JSON.parse(read(desc_out2, String))
    @test desc2.doc_count == 724 # nothing was ever tombstoned -- rebuild is content-preserving here
    @test desc2.tombstone_count == 0

    # The rebuilt index is searchable: `searchbatch` opens it from its files.
    out_file = tempname()
    @test _cli_ok("searchbatch", "--dataset", "desc_dense", "--queries", _queries_file(data_path, "vector"), "--output", out_file,
                  "--k", 5, "--workdir", workdir)
    lines = readlines(out_file)
    @test length(lines) > 0
    parsed = JSON.parse(lines[1])
    @test length(parsed.ids) > 0

    # --- Text (bm25_invfile) ----------------------------------------------------

    @test _cli_ok("build", "--dataset", "desc_lex", "--input", _items_file(data_path, "text"), "--index-kind", "bm25_invfile", "--workdir", workdir)

    desc_lex_out = tempname()
    @test _cli_ok("describe", "--dataset", "desc_lex", "--workdir", workdir, "--output", desc_lex_out)
    desc_lex = JSON.parse(read(desc_lex_out, String))
    @test desc_lex.kind == "bm25_invfile"
    @test desc_lex.doc_count == 724
    @test desc_lex.vocab.vocsize > 0
    @test desc_lex.vocab.trainsize == 724
    @test length(desc_lex.vocab.top_tokens) > 0
    # The report has the counters of the queries. A text dataset keeps no text (CHANGELOG.md §5.18),
    # so `describe` measures no documents.
    @test desc_lex.vocab.queries == 0 && desc_lex.vocab.query_oov_rate == 0.0
    @test !any(k -> startswith(String(k), "live_") || startswith(String(k), "texts_"), keys(desc_lex.vocab))

    # `rebuild` has no texts to index again: it is refused as an unsupported operation (an
    # invalid request of the engine, `SSE.UnsupportedOperation`), exit code 2, the message says to build the dataset again, and the dataset stays as it was.
    code, out = _run_cli(["rebuild", "--dataset", "desc_lex", "--workdir", workdir])
    @test code == 2 && occursin("rebuild does not apply to the text dataset 'desc_lex'", out) && occursin("`build`", out)
    @test !ispath(joinpath(workdir, "desc_lex.old"))

    desc_lex_out2 = tempname()
    @test _cli_ok("describe", "--dataset", "desc_lex", "--workdir", workdir, "--output", desc_lex_out2)
    desc_lex2 = JSON.parse(read(desc_lex_out2, String))
    @test desc_lex2.doc_count == 724

    # `closestpair` needs a dense index. On a text index, the engine raises an invalid request:
    # exit code 2.
    cp_lex_out = tempname()
    @test _cli_code("closestpair", "--dataset", "desc_lex", "--workdir", workdir, "--output", cp_lex_out) == 2

    # --- Error paths --------------------------------------------------------------

    # A dataset that does not exist is refused by the command before it calls the engine: exit code 1.
    @test _cli_code("describe", "--dataset", "does_not_exist", "--workdir", workdir, "--output", tempname()) == 1
    @test _cli_code("rebuild", "--dataset", "does_not_exist", "--workdir", workdir) == 1

    rm(workdir, force=true, recursive=true)
end
