using Test
using JSON

@testset "CLI Build Tests" begin
    workdir = mktempdir()
    data_path = joinpath(@__DIR__, "..", "..", "..", "test", "data", "frankenstein.jsonl")

    # A row of the data file has a `text` and a `vector`, and an item takes the payload of its
    # kind of dataset only: one input file per kind.
    vectors_path, texts_path = _items_file(data_path, "vector"), _items_file(data_path, "text")
    cli_script = joinpath(@__DIR__, "..", "..", "src", "apps", "similarity-search.jl")
    proj = joinpath(@__DIR__, "..", "..")

    # 1. Build Dense Index, with the real binary: the script, its project and its exit code.
    cmd_dense = `julia --project=$proj $cli_script build --dataset frank_dense --input $vectors_path --index-kind searchgraph --distance L2 --workdir $workdir`
    @test success(cmd_dense)
    @test isdir(joinpath(workdir, "frank_dense"))
    @test isfile(joinpath(workdir, "frank_dense", "CURRENT"))   # the project persists itself

    # 2. Build Lexical Index, in this process (`_run_cli`).
    @test _cli_ok("build", "--dataset", "frank_lex", "--input", texts_path, "--index-kind", "bm25_invfile", "--workdir", workdir)
    @test isdir(joinpath(workdir, "frank_lex"))
    @test isfile(joinpath(workdir, "frank_lex", "CURRENT"))

    # 3. A line is an item: `doc_id`, `keywords` and what is indexed. `build` ignores no field
    # of a line. A field that an item does not have is refused with the number of its line and
    # exit code 2, and no dataset is left. A field that 0.3.0 removed (CHANGELOG.md §5.18) says what
    # replaces it.
    function refused(line)
        input = tempname() * ".jsonl"
        write(input, JSON.json(Dict("doc_id" => "a", "text" => "uno dos")) * "\n" * line * "\n")
        code, out = _run_cli(["build", "--dataset", "gone", "--input", input, "--index-kind", "bm25_invfile", "--workdir", workdir])
        @test code == 2 && occursin("line 2", out) && !ispath(joinpath(workdir, "gone"))
        return out
    end
    for (field, value) in (("meta", Dict("year" => 1818)), ("refs", ["frankenstein_1"]), ("ref", String[]))
        @test occursin("'$field' was removed in version 0.3.0", refused(JSON.json(Dict("doc_id" => "b", "text" => "tres", field => value))))
    end
    @test occursin("an item has no field 'word_count'", refused(JSON.json(Dict("doc_id" => "b", "text" => "tres", "word_count" => 1))))
    @test occursin("an item of a text dataset needs 'text'", refused(JSON.json(Dict("doc_id" => "b"))))
    # The payload of another kind of dataset is refused: the data file itself, whose rows have a
    # `text` and a `vector`, is not the input of a text dataset or of a dense one.
    @test occursin("an item of a text dataset has no field 'vector'", refused(JSON.json(Dict("doc_id" => "b", "text" => "tres", "vector" => [1, 2]))))
    for kind in ("bm25_invfile", "searchgraph")
        code, out = _run_cli(["build", "--dataset", "whole_rows", "--input", data_path, "--index-kind", kind, "--workdir", workdir])
        @test code == 2 && occursin("line 1", out) && occursin("this dataset indexes", out) && !ispath(joinpath(workdir, "whole_rows"))
    end
    @test occursin("is not JSON", refused("{not json"))

    rm(workdir, force=true, recursive=true)
end
