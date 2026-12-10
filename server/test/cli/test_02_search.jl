using Test
using JSON

@testset "CLI Search Tests" begin
    workdir = mktempdir()
    data_path = joinpath(@__DIR__, "..", "..", "..", "test", "data", "frankenstein.jsonl")

    cli_script = joinpath(@__DIR__, "..", "..", "src", "apps", "similarity-search.jl")
    proj = joinpath(@__DIR__, "..", "..")

    @test _cli_ok("build", "--dataset", "test_ds", "--input", _items_file(data_path, "vector"), "--index-kind", "searchgraph", "--distance", "L2", "--workdir", workdir)

    # `searchbatch` with the real binary: it reads the project that another process wrote. A
    # line of the queries file has the query and no other field.
    queries = _queries_file(data_path, "vector")
    out_file = tempname()
    cmd_search = `julia --project=$proj $cli_script searchbatch --dataset test_ds --queries $queries --output $out_file --k 5 --workdir $workdir`
    @test success(cmd_search)
    @test isfile(out_file)

    lines = readlines(out_file)
    @test length(lines) > 0
    parsed = JSON.parse(lines[1])
    @test haskey(parsed, :ids)
    @test haskey(parsed, :dists)
    @test length(parsed.ids) > 0

    rm(out_file, force=true)

    # --edit-correction, on a text dataset: `Frankenstien` exchanges two letters of
    # `Frankenstein`, which the vocabulary holds and no case or diacritic fold reaches.
    @test _cli_ok("build", "--dataset", "lex_ds", "--input", _items_file(data_path, "text"), "--index-kind", "bm25_invfile", "--workdir", workdir)
    typo_queries = tempname()
    write(typo_queries, JSON.json(Dict("text" => "Frankenstien")) * "\n")
    searched(flags...) = begin
        out = tempname()
        ok = _cli_ok("searchbatch", "--dataset", "lex_ds", "--queries", typo_queries, "--output", out, "--k", 5,
                     "--workdir", workdir, flags...)
        ok ? JSON.parse(only(readlines(out))).ids : nothing
    end
    @test isempty(searched())
    @test !isempty(searched("--edit-correction"))

    # A dataset without text refuses it with the exit code of an invalid request. The real
    # binary checks that the script ends the process with the code that `main` returns.
    proc = run(ignorestatus(`julia --project=$proj $cli_script searchbatch --dataset test_ds --queries $queries --output $(tempname()) --k 5 --workdir $workdir --edit-correction`))
    @test proc.exitcode == 2

    # A line of the queries file with another field, or without the query of the dataset, stops
    # the command with exit code 2 and the number of the line. The lines of the items file have
    # `doc_id` and `keywords`, so that file is not a queries file.
    no_query = tempname()
    write(no_query, "{}\n")
    for (file, message) in ((data_path, "has no field 'doc_id'"), (typo_queries, "has no field 'text'"), (no_query, "needs 'vector'"))
        code, out = _run_cli(["searchbatch", "--dataset", "test_ds", "--queries", file, "--output", tempname(), "--k", "5",
                              "--workdir", workdir])
        @test code == 2 && occursin("line 1", out) && occursin(message, out)
    end

    rm(typo_queries, force=true)
    rm(workdir, force=true, recursive=true)
end
