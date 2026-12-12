# The rows and the vectors of a dense project (PLAN.md §5.20). The batch of the rows of a call of
# `append_items!` is its commit point: the vectors are written before it, and `open_project` uses
# the vectors of the committed items only. A call that stopped after its vectors leaves the project
# as it was before the call, and the next call writes over the space of those vectors.

import SimilaritySearch
const RV_RFS = RocksDB.RocksFS
const RV_SSE = SimilaritySearchEngine

rv_vector(i) = Float32[sin(i), cos(i), sin(2i), cos(3i), sin(5i), cos(7i)]
rv_items(r) = [DenseItem(rv_vector(i); doc_id="d$i", keywords=["k=$(i % 3)"]) for i in r]
rv_size(h) = RV_SSE._current_size(h.engine)
rv_top(h, i) = only(search(h, rv_vector(i), 1)).doc_id
rv_live(h, k) = sum(p.items for p in partitions(open_follower(h, k)))

const RV_SPECS = [
    ("exact", DenseVectors(Dist.SqL2(); index=Exhaustive())),
    ("graph", DenseVectors(Dist.SqL2(); index=Graph())),
    ("quantized, vectors kept", DenseVectors(Dist.SqL2(); index=Exhaustive(), storage=Quantized(SQ(8); keep_vectors=true))),
    ("quantized", DenseVectors(Dist.SqL2(); index=Exhaustive(), storage=Quantized(SQ(8)))),
]

@testset "a call that stops after its vectors: $name" for (name, spec) in RV_SPECS
    mktempworkdir() do workdir
        base = joinpath(workdir, "tree")
        fs = RV_RFS.openfs(base)
        h = create_project(fs, "/p", spec)
        create_follower(h, "k", PartitionFollower(KeywordField("k")))
        append_items!(h, rv_items(1:10))
        index!(h)
        @test RV_SSE.Persistence.load_field(h.store, :rows, nothing) == 10
        # The process stops after the vectors of the next call and before the batch of its rows.
        RV_SSE._STOP_AFTER_VECTORS[] = true
        try
            @test_throws ErrorException append_items!(h, rv_items(11:15))
        finally
            RV_SSE._STOP_AFTER_VECTORS[] = false
        end
        close_project!(h; compact=false)
        close(fs)

        # Read-only: the committed items, and nothing is written.
        ro = RV_RFS.openfs(base; readonly=true)
        r = open_project(ro, "/p")
        @test r.repaired == 5 && rv_size(r) == 10
        @test isempty(fetch_items(r, ["d11"])) && rv_top(r, 7) == "d7"
        close_project!(r)
        close(ro)

        # For writing: the same items, then the call again takes the `_id`s 11 to 15.
        fs = RV_RFS.openfs(base)
        h = open_project(fs, "/p")
        @test h.repaired == 5 && rv_size(h) == 10
        @test isempty(fetch_items(h, ["d11"]))
        f = open_follower(h, "k")
        sync!(f)
        @test rv_live(h, "k") == 10
        append_items!(h, rv_items(11:15))
        index!(h)
        @test rv_size(h) == 15
        @test only(fetch_items(h, ["d13"]))._id == 13
        @test rv_top(h, 13) == "d13" && rv_top(h, 4) == "d4"
        sync!(f)
        @test rv_live(h, "k") == 15
        close_project!(h; compact=false)

        # Opened again: nothing to repair, and the vectors written over the old space are the new ones.
        h = open_project(fs, "/p")
        @test h.repaired == 0 && rv_size(h) == 15
        @test all(i -> rv_top(h, i) == "d$i", 1:15)
        raw = h.dense_vectors[]
        raw === nothing || @test length(raw) == 15 - RV_SSE.Persistence.load_field(h.store, :raw_offset, 0)
        close_project!(h; compact=false)

        # Fewer vectors than rows: the project is refused, with both numbers.
        RV_SSE.Persistence.save_field!(RV_SSE.Persistence.open_engine_store(RV_SSE._caller_dir(fs, "/p")), :rows, 20)
        err = try
            open_project(fs, "/p")
            nothing
        catch e
            e
        end
        @test err isa CorruptedStorage && occursin("20 rows", sprint(showerror, err))
        close(fs)
    end
end

@testset "the length of the file of vectors is the field `n` of MMapMatrixDatabase" begin
    # `_use_committed_vectors!` sets that field (PLAN.md §5.20). This test fails if
    # SimilaritySearch.jl keeps the length in another way.
    mktempdir() do dir
        db = SimilaritySearch.MMapMatrixDatabase(joinpath(dir, "v.mmapdb"), 3, Float32)
        SimilaritySearch.append_items!(db, [Float32[i, i, i] for i in 1:5])
        SimilaritySearch.flush(db)
        @test RV_SSE._use_committed_vectors!(db, 3) == 2 && length(db) == 3
        SimilaritySearch.append_items!(db, [Float32[9, 9, 9]])
        @test length(db) == 4 && db[4] == Float32[9, 9, 9] && db[3] == Float32[3, 3, 3]
        close(db)
        db = SimilaritySearch.MMapMatrixDatabase(joinpath(dir, "v.mmapdb"); read_only=true)
        @test length(db) == 4 && db[4] == Float32[9, 9, 9]
        close(db)
    end
end
