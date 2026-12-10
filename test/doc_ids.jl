@testset "an item without a doc_id is stored, searched and fetched by _id" begin
    mktempworkdir() do workdir
        # `doc_id` is optional on every item type; the doc_id index used to call
        # `isempty(nothing)` on such an item and fail the whole append.
        h = create_project(workdir, "no_docid_ds", DenseVectors(; index=Exhaustive()))
        @test append_items!(h, [DenseItem(Float32[i, 0, 0, 0]) for i in 1:5]) == 5
        hits = search(h, Float32[3, 0, 0, 0], 1)
        @test hits[1]._id == 3 && hits[1].doc_id === nothing
        @test only(fetch_items(h, [3])).doc_id === nothing
        close_project!(h)
        close_project!(open_project(workdir, "no_docid_ds"))
    end
end

@testset "doc_id resolves through an index, and a shared doc_id returns every item" begin
    mktempworkdir() do workdir
        items = [JSON.parse(l) for l in readlines(FRANKENSTEIN_PATH)[1:30]]
        h = create_project(workdir, "docid_ds", DenseVectors())
        append_items!(h, dense_items(items))
        index!(h)

        # Exact match: "frankenstein_2" is not "frankenstein_20", even though the index
        # keys of the latter start with the former's bytes.
        one = fetch_items(h, ["frankenstein_2"])
        @test length(one) == 1 && one[1].doc_id == "frankenstein_2"

        # Nothing requires doc_id to be unique, so a repeated one brings back every item
        # carrying it, ascending by _id -- the old scan returned whichever it reached first.
        append_items!(h, [DenseItem(Float32.(items[5]["vector"]); doc_id="frankenstein_2")])
        index!(h)
        twice = fetch_items(h, ["frankenstein_2"])
        @test [it._id for it in twice] == Int32[2, 31]

        # A numeric argument still means the internal _id, not a doc_id.
        @test [it._id for it in fetch_items(h, [3])] == Int32[3]

        @test isempty(fetch_items(h, ["nope"]))
        @test exists(h, ["nope"])[1].exists == false

        # exists() summarizes the matches: found if any, deleted only when all of them are.
        @test exists(h, ["frankenstein_2"])[1].exists
        delete_item!(h, 2)
        @test exists(h, ["frankenstein_2"])[1].deleted == false   # _id 31 is still live
        delete_item!(h, 31)
        @test exists(h, ["frankenstein_2"])[1].deleted == true
        close_project!(h)
    end
end

@testset "a record written over another one leaves no entry of the earlier doc_id" begin
    mktempworkdir() do workdir
        P = SimilaritySearchEngine.Project
        h = create_project(workdir, "replace_ds", DenseVectors(; index=Exhaustive()))
        append_items!(h, [DenseItem(Float32[1, 2, 3]; doc_id="old", keywords=["a"]),
                          DenseItem(Float32[3, 2, 1]; doc_id="other")])
        P.replace_metadata!(h.project, Schema.MetadataRecord(Int32(1), "new", ["b"]))
        @test isempty(fetch_items(h, ["old"]))
        got = only(fetch_items(h, ["new"]))
        @test got._id == 1 && got.keywords == ["b"] && got.payload == Float32[1, 2, 3]
        @test only(fetch_items(h, ["other"]))._id == 2
        # The same doc_id again, and a record without doc_id.
        P.replace_metadata!(h.project, Schema.MetadataRecord(Int32(1), "new", ["c"]))
        @test only(fetch_items(h, ["new"])).keywords == ["c"]
        P.replace_metadata!(h.project, Schema.MetadataRecord(Int32(1), nothing, String[]))
        @test isempty(fetch_items(h, ["new"])) && only(fetch_items(h, [1])).doc_id === nothing
        close_project!(h)
    end
end

@testset "keywords are stored and returned, and not indexed (issue #5)" begin
    mktempworkdir() do workdir
        h = create_project(workdir, "kw_ds", DenseVectors(; index=Exhaustive()))
        append_items!(h, [DenseItem(Float32[1, 2, 3]; doc_id="k1", keywords=["a", "b"]),
                          DenseItem(Float32[3, 2, 1]; doc_id="k2", keywords=["b"])])
        @test fetch_items(h, ["k1"])[1].keywords == ["a", "b"]
        has_a(record) = "a" in record.keywords
        @test [r._id for r in search(h, Float32[3, 2, 1], 2; filter=has_a)] == [1]
        close_project!(h)
    end
end
