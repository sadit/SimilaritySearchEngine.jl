@testset "a filtered search spends the candidate budget it was given, and says so by returning fewer" begin
    mktempworkdir() do workdir
        # Exact backend and vectors ranked by construction: item i sits at distance i-1 from
        # the query, so "the item the predicate wants" has a known rank.
        h = create_project(workdir, "budget_ds", DenseVectors(; index=Exhaustive()))
        append_items!(h, [DenseItem(Float32[i - 1, 0, 0, 0]; doc_id="v$i") for i in 1:64])
        q = Float32[0, 0, 0, 0]

        wants_the_farthest = record -> record.doc_id == "v64"
        # Default budget is 2k = 2 candidates: the item ranked 64th is not among them.
        @test isempty(search(h, q, 1; filter=wants_the_farthest))
        # Paying for the whole collection finds it. This is the documented trade-off.
        @test [r.doc_id for r in search(h, q, 1; filter=wants_the_farthest, candidates=64)] == ["v64"]

        # A predicate most items satisfy is served by the default budget.
        @test length(search(h, q, 5; filter=record -> true)) == 5
        close_project!(h)
    end
end

@testset "the filter of a JSON request reads the record" begin
    record = Schema.MetadataRecord(Int32(7), "d7", ["lang=es", "law"])
    mf(f) = Schema.matches_filter(record, f)
    @test mf(Dict("doc_id" => "d7")) && !mf(Dict("doc_id" => "d8"))
    @test mf(Dict("_id" => Dict("gte" => 5, "lt" => 8))) && !mf(Dict("_id" => Dict("gt" => 7)))
    @test mf(Dict("doc_id" => Dict("in" => ["d1", "d7"]))) && !mf(Dict("doc_id" => Dict("nin" => ["d7"])))
    @test mf(Dict("doc_id" => Dict("neq" => "d1"))) && !mf(Dict("doc_id" => Dict("eq" => "d1")))
    # keywords: one, all of a list, `all` and `any`
    @test mf(Dict("keywords" => "law")) && !mf(Dict("keywords" => "lang=en"))
    @test mf(Dict("keywords" => ["law", "lang=es"])) && !mf(Dict("keywords" => ["law", "x"]))
    @test mf(Dict("keywords" => Dict("any" => ["x", "law"]))) && !mf(Dict("keywords" => Dict("any" => ["x"])))
    @test mf(Dict("keywords" => Dict("all" => ["law"], "any" => ["lang=es"])))
    @test !mf(Dict("keywords" => Dict("all" => ["law", "x"])))
    # every condition must hold, and a record has no other field
    @test mf(Dict("doc_id" => "d7", "keywords" => "law")) && !mf(Dict("doc_id" => "d7", "keywords" => "x"))
    # What is not a filter raises: a field that an item does not have, an unknown comparison, a
    # value of another type. An unknown comparison was skipped before, and accepted every record.
    for bad in (Dict("year" => 2001), Dict("_id" => Dict("ge" => 5)), Dict("_id" => "7"), Dict("_id" => true),
                Dict("doc_id" => Dict("gte" => 5)), Dict("doc_id" => Dict("in" => "d7")), Dict("keywords" => 5),
                Dict("keywords" => Dict("all" => "law")), Dict("keywords" => Dict("some" => ["law"])),
                Dict("keywords" => ["law", 3]))
        @test_throws InvalidOption mf(bad)
    end
    @test !Schema.matches_filter(Schema.MetadataRecord(Int32(1), nothing, String[]), Dict("doc_id" => "d1"))
end

@testset "a filter over the keywords of the items" begin
    mktempworkdir() do workdir
        h = create_project(workdir, "kw_filter", DenseVectors(; index=Exhaustive()))
        append_items!(h, [DenseItem(Float32[i, 0, 0, 0]; doc_id="v$i", keywords=["lang=" * (isodd(i) ? "es" : "en")])
                          for i in 1:20])
        res = search(h, Float32[0, 0, 0, 0], 3; filter=record -> "lang=en" in record.keywords, candidates=20)
        @test [r._id for r in res] == [2, 4, 6]
        @test only(fetch_items(h, ["v3"])).keywords == ["lang=es"]
        close_project!(h)
    end
end
