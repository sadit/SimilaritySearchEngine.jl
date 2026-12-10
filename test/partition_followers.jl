# Partition followers (CHANGELOG.md §5.11, issue #5, phase 3). A partition search through a follower
# must equal the global search of the leader restricted to the partition.

const PF = SimilaritySearchEngine.Persistence

# Uneven sizes, an item in two partitions, and items without a partition.
pf_repo(i) = i % 7 == 0 ? ["a", "c"] : i % 3 == 0 ? "b" : i % 40 == 1 ? "tiny" : i % 11 == 0 ? nothing : "a"
pf_in(i, p) = (v = pf_repo(i); v isa AbstractString ? v == p : v !== nothing && p in v)
pf_keys(i) = (v = pf_repo(i); v === nothing ? String[] : "repo=" .* (v isa AbstractString ? [v] : v))
pf_text_items(rows, range) = [TextItem(rows[i]["text"]; doc_id=rows[i]["doc_id"], keywords=pf_keys(i)) for i in range]

function pf_text_mismatches(h, f, rows, nitems)
    bad = 0
    for q in (3, 17, 40, 77, 101), p in ("a", "b", "c", "tiny")
        want = [r for r in ftsearch(h, rows[q]["text"], nitems) if pf_in(r._id, p)]
        got = ftsearch(open_follower(h, "$(f)=$(p)"), rows[q]["text"], 10)
        n = min(10, length(want))
        ([r._id for r in got] == [r._id for r in want[1:n]] &&
         [r.distance for r in got] ≈ [r.distance for r in want[1:n]]) || (bad += 1)
    end
    bad
end

pf_dense_corpus(rng) = begin
    labels = vcat(fill("a", 40), fill("b", 300), fill("c", 1200))
    labels = labels[sortperm(rand(rng, length(labels)))]
    X = [randn(rng, Float32, 16) for _ in labels]
    part(i) = i == 1 ? ["a", "b"] : [labels[i]]
    items = [DenseItem(X[i]; doc_id="d$i", keywords="p=" .* part(i)) for i in eachindex(X)]
    members(p) = [i for i in eachindex(X) if p in part(i)]
    (; X, items, members)
end
pf_exact_ids(X, members, q, k) = members[sortperm([sum(abs2, X[i] .- q) for i in members])[1:min(k, end)]]

# Every posting list of the partitions of a follower, by its path under `postings/`.
function pf_lists(f)
    lists = Dict{String,Vector{UInt8}}()
    SimilaritySearchEngine.Tree.each_file((name, bytes) -> (lists[String(name)] = bytes), f.state.parts.postings)
    lists
end

@testset "partition follower of a text leader equals the restricted global search" begin
    for textindex in (BM25(), VectorSpace())
        mktempworkdir() do workdir
            rows = [JSON.parse(l) for l in readlines(FRANKENSTEIN_PATH)[1:160]]
            h = create_project(workdir, "txt", TextDocuments(FitFromCorpus(); index=textindex))
            append_items!(h, pf_text_items(rows, 1:100))
            index!(h)
            f = create_follower(h, "repo", PartitionFollower(KeywordField("repo"); disjoint=false))
            @test f.position == 100
            # The second block reaches the follower through `index!` of the leader (OnIndex).
            append_items!(h, pf_text_items(rows, 101:160))
            @test f.position == 100
            index!(h)
            @test f.position == 160
            @test pf_text_mismatches(h, "repo", rows, 160) == 0
            @test Dict(p.name => p.items for p in partitions(f)) ==
                  Dict(p => count(i -> pf_in(i, p), 1:160) for p in ("a", "b", "c", "tiny"))
            st = follower_status(f).stats
            @test st.partitions == 4 && st.largest == count(i -> pf_in(i, "a"), 1:160)

            # Processing the same items again leaves the lists and the counts as they were.
            before, counts = pf_lists(f), PF.partition_counts(f.state.parts)
            f.position = 90
            @test sync!(f; block=7) == 70
            @test pf_lists(f) == before && PF.partition_counts(f.state.parts) == counts

            # A filter and a list of tokens work as on the leader.
            third(record) = record._id % 3 == 0
            v = open_follower(h, "repo=a")
            @test all(r -> r._id % 3 == 0 && pf_in(r._id, "a"), ftsearch(v, rows[5]["text"], 5; filter=third, candidates=200))
            @test_throws UnknownPartition open_follower(h, "repo=nada")
            @test_throws InvalidOption search(v, Float32[1, 2], 3)
            close_project!(h)

            h2 = open_project(workdir, "txt")
            @test pf_text_mismatches(h2, "repo", rows, 160) == 0
            close_project!(h2)
            h3 = open_project(workdir, "txt"; read_only=true)
            @test pf_text_mismatches(h3, "repo", rows, 160) == 0
            close_project!(h3)
        end
    end
end

@testset "partition follower: disjoint, refused leaders and options" begin
    mktempworkdir() do workdir
        rows = [JSON.parse(l) for l in readlines(FRANKENSTEIN_PATH)[1:40]]
        h = create_project(workdir, "txt", TextDocuments(FitFromCorpus()))
        append_items!(h, pf_text_items(rows, 1:40))
        index!(h)
        err = try create_follower(h, "repo", PartitionFollower(KeywordField("repo"))); nothing catch e; e end
        @test err isa PayloadMismatch && occursin("disjoint=false", err.msg)
        @test isempty(followers(h))
        # One value per item: a disjoint follower over the doc_id.
        d = create_follower(h, "byid", PartitionFollower(DocId()))
        @test length(partitions(d)) == 40
        @test [r._id for r in ftsearch(open_follower(h, "byid=$(rows[9]["doc_id"])"), rows[9]["text"], 3)] == [9]
        close_project!(h)

        s = create_project(workdir, "sp", SparseVectors(16))
        append_items!(s, [SparseItem(sparsevec(Int32[1], Float32[1], 16); keywords=["repo=a"])])
        @test_throws InvalidOption create_follower(s, "repo", PartitionFollower(KeywordField("repo")))
        close_project!(s)
    end
end

@testset "partition follower of a dense leader: exact scans" begin
    mktempworkdir() do workdir
        c = pf_dense_corpus(Xoshiro(41))
        Q = [randn(Xoshiro(42), Float32, 16) for _ in 1:20]
        inpart(p) = record -> "p=$p" in record.keywords

        # Exact leader: every partition is scanned, and equals the filtered global search.
        h = create_project(workdir, "ex", DenseVectors(; index=Exhaustive()))
        append_items!(h, c.items)
        f = create_follower(h, "p", PartitionFollower(KeywordField("p"); disjoint=false))
        same(h) = all(Iterators.product(Q, ("a", "b", "c"))) do (q, p)
            got = search(open_follower(h, "p=$p"), q, 10)
            want = search(h, q, 10; filter=inpart(p), candidates=10^6)
            [r._id for r in got] == [r._id for r in want] && [r.distance for r in got] == [r.distance for r in want]
        end
        @test same(h)
        @test Set(p.name for p in partitions(f)) == Set(["a", "b", "c"])
        @test 1 in [r._id for r in search(open_follower(h, "p=a"), c.X[1], 3)]
        @test 1 in [r._id for r in search(open_follower(h, "p=b"), c.X[1], 3)]
        @test_throws InvalidOption ftsearch(open_follower(h, "p=a"), "text", 3)
        @test_throws UnsupportedOperation calibrate!(open_follower(h, "p=a"))
        close_project!(h)
        h = open_project(workdir, "ex")
        @test same(h)
        close_project!(h)

        # Graph leader: its partitions are scanned too, so they are exact.
        ids(v, q) = [r._id for r in search(v, q, 10)]
        g = create_project(workdir, "gr", DenseVectors())
        append_items!(g, c.items)
        fg = create_follower(g, "p", PartitionFollower(KeywordField("p"); disjoint=false))
        @test fg.position == 0                  # nothing is indexed yet
        index!(g)
        @test fg.position == length(c.items)
        exact(g) = all(ids(open_follower(g, "p=$p"), q) == pf_exact_ids(c.X, c.members(p), q, 10) for q in Q, p in ("a", "b", "c"))
        @test exact(g)

        # The same items processed again leave the members as they were.
        members_before = Dict(n => copy(m) for (n, m) in fg.state.dense.parts)
        fg.position = length(c.items) - 30
        @test sync!(fg; block=11) == 30
        @test fg.state.dense.parts == members_before
        close_project!(g)

        g = open_project(workdir, "gr")
        fg = open_follower(g, "p")
        @test fg.state.dense.parts == members_before
        @test exact(g)
        close_project!(g)
    end
end

