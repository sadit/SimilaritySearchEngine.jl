using Test
using HTTP
using JSON
import SimilaritySearchClient as C

# The Julia client (server/julia/) against the suite's server. The routes themselves are tested
# by the files before this one; this file checks that the client sends what they accept and
# reads back what they answer, in the engine's types.
@testset "17. Julia client" begin
    srv = ensure_test_server()
    conn = C.Connection(srv.root_url)
    data_path = joinpath(@__DIR__, "..", "..", "..", "test", "data", "frankenstein.jsonl")
    rows = [JSON.parse(l; dicttype=Dict{String,Any}) for l in readlines(data_path)[1:240]]
    repo_of(i) = i % 4 == 0 ? "cuatro" : "otro"
    vec(i) = Float32.(rows[i]["vector"])

    @testset "a dense dataset" begin
        h = C.create_project(conn, "jc_dense"; index_type="exhaustive_search")
        @test h isa C.RemoteProject && h.id == "jc_dense"
        # The value of the field `repo` of an item goes in its keywords, as `repo=<value>`.
        items = [C.DenseItem(vec(i); doc_id=rows[i]["doc_id"], keywords=["k$(i % 3)", "repo=$(repo_of(i))"])
                 for i in eachindex(rows)]
        @test C.append_items!(h, items) == length(rows)
        @test C.index!(h) === nothing

        @test "jc_dense" in C.list_projects(conn)
        info = C.project_info(h)
        @test info["doc_count"] == length(rows) && info["loaded"] == true
        @test !any(k -> haskey(info, k), ("meta_schema", "partition_by", "partition_graph_min"))

        # An exact index returns the true nearest neighbors, with the engine's result type.
        dist(i, q) = sum(abs2, vec(i) .- q)
        q = vec(9)
        res = C.search(h, q, 5)
        @test res isa Vector{C.SearchResult} && length(res) == 5
        @test [r.doc_id for r in res] == [rows[i]["doc_id"] for i in sortperm(dist.(eachindex(rows), Ref(q)))[1:5]]
        @test res[1]._id == 9 && abs(res[1].distance) < 1e-4 && !res[1].deleted
        @test issorted([r.distance for r in res])

        # A batch is one request per query, with the results in the order of the queries.
        batch = C.search(h, [vec(3), vec(17), vec(40)], 3; ntasks=2)
        @test [b[1]._id for b in batch] == [3, 17, 40]
        @test batch[2] == C.search(h, vec(17), 3)

        # A filter object compares the fields of a record: `_id`, `doc_id` and `keywords`.
        got = C.search(h, q, 5; filter=Dict("_id" => Dict("gte" => 200)))
        @test !isempty(got) && all(r -> r._id >= 200, got)
        got = C.search(h, q, 5; filter=Dict("keywords" => "repo=cuatro"))
        @test !isempty(got) && all(r -> r._id % 4 == 0, got)
        got = C.search(h, q, 5; filter=Dict("keywords" => Dict("all" => ["repo=otro", "k0"]), "_id" => Dict("lt" => 100)))
        @test !isempty(got) && all(r -> r._id % 4 != 0 && r._id % 3 == 0 && r._id < 100, got)
        e = try C.search(h, q, 5; filter=Dict("n" => Dict("gte" => 200))); nothing catch err; err end
        @test e isa C.InvalidOption && occursin("\"n\"", e.msg)

        # A partition is a follower: its view searches the items of one value, with an exact scan.
        f = C.create_follower(h, "repo"; kind="partition", source="keyword_field:repo")
        @test C.partitions(f) == [(name="cuatro", items=60), (name="otro", items=180)]
        cuatro = [i for i in eachindex(rows) if i % 4 == 0]
        got = C.search(C.open_follower(h, "repo=cuatro"), q, 5)
        @test [r._id for r in got] == cuatro[sortperm(dist.(cuatro, Ref(q)))][1:5]
        got = C.search(C.open_follower(h, "repo=cuatro"), q, 5; filter=Dict("keywords" => "k0"))
        @test !isempty(got) && all(r -> r._id % 12 == 0, got)

        # Errors arrive with the engine's type names and categories.
        e = try C.search(C.open_follower(h, "repo=cuatr"), q, 5); nothing catch err; err end
        @test e isa C.UnknownPartition && e isa C.NotFound && e.status == 404
        @test occursin("cuatro", e.msg)
        @test C.delete_follower!(h, "repo") === nothing
        @test_throws C.ResourceNotFound C.open_project(conn, "jc_missing")
        @test_throws C.ResourceNotFound C.search(C.RemoteProject(conn, "jc_missing"), q)
        @test_throws C.InvalidRequest C.search(h, q, 5; beamsearch_overrides=(bsize=8,))

        # fetch_items and exists accept an `_id` or a `doc_id`, as in the engine.
        fetched = C.fetch_items(h, [5, rows[6]["doc_id"], "no-such-id"])
        @test [f._id for f in fetched] == [5, 6]
        @test fetched isa Vector{C.StoredItem}
        @test fetched[1].doc_id == rows[5]["doc_id"] && fetched[1].keywords == ["k2", "repo=otro"]
        @test fetched[1].payload isa Vector{Float32} && fetched[1].payload == vec(5)
        ex = C.exists(h, [5, "no-such-id"])
        @test ex == [C.ExistsResult("5", true, false), C.ExistsResult("no-such-id", false, false)]

        @test C.delete_item!(h, 9) === nothing
        @test C.exists(h, [9])[1].deleted
        @test all(r -> r._id != 9, C.search(h, q, 5))
        @test C.close_project!(h) === nothing
    end

    @testset "a graph and its calibration" begin
        h = C.create_project(conn, "jc_graph"; index_type="searchgraph", distance="L2")
        C.append_items!(h, [C.DenseItem(vec(i); doc_id=rows[i]["doc_id"]) for i in eachindex(rows)])
        cal = C.calibrate!(h; levels=0.9, numqueries=16)
        @test length(cal) == 1 && cal[1] isa C.CalibrationLevel
        @test cal[1].minrecall ≈ 0.9 && 0 <= cal[1].recall <= 1 && cal[1].numqueries > 0
        @test C.project_info(h)["beamsearch_baseline"]["bsize"] == cal[1].beamsearch.bsize
        @test C.search(h, vec(12), 3; beamsearch_overrides=(bsize=cal[1].beamsearch.bsize,))[1]._id == 12
    end

    @testset "a text dataset and a hybrid search" begin
        t = C.create_project(conn, "jc_text"; index_type="bm25_invfile")
        @test C.append_items!(t, [C.TextItem(rows[i]["text"]; doc_id=rows[i]["doc_id"]) for i in eachindex(rows)]) ==
              length(rows)
        res = C.ftsearch(t, rows[30]["text"], 5)
        @test length(res) == 5 && res[1].doc_id == rows[30]["doc_id"]
        # A text dataset keeps no text: the payload of its items is `nothing`, as in the engine.
        stored = only(C.fetch_items(t, [rows[30]["doc_id"]]))
        @test stored._id == 30 && stored.doc_id == rows[30]["doc_id"] && stored.payload === nothing
        report = C.vocabulary_report(t)
        @test report["id"] == "jc_text" && report["queries"] >= 1 && !any(startswith("live_"), keys(report))

        d = C.open_project(conn, "jc_graph")
        fused = C.hybrid_search(d, t; vector=vec(30), text=rows[30]["text"], k=4)
        @test length(fused) == 4 && fused[1]._id == 30 && fused[1].doc_id == rows[30]["doc_id"]
        @test issorted([r.score for r in fused]; rev=true)
    end

    @testset "followers, with the engine's names" begin
        text_item(i) = C.TextItem(rows[i]["text"]; doc_id=rows[i]["doc_id"],
                                  keywords=vcat(rows[i]["keywords"], "repo=$(repo_of(i))"))
        t = C.create_project(conn, "jc_fl"; index_type="bm25_invfile", max_k=120)
        C.append_items!(t, [text_item(i) for i in 1:120])
        f = C.create_follower(t, "repo"; kind="partition", source="keyword_field:repo")
        kw = C.create_follower(t, "kw"; kind=:keyword, source="keywords", policy=:manual)
        @test f isa C.RemoteFollower && kw isa C.RemoteFollower
        st = C.follower_status(f)
        @test st isa C.FollowerStatus && st.name == "jc_fl/repo" && st.synchronized && st.error === nothing
        @test st.kind == "PartitionFollower" && st.source == "KeywordField(\"repo\")" && st.stats.partitions == 2
        @test sort([s.name for s in C.followers(t)]) == ["jc_fl/kw", "jc_fl/repo"]
        @test Dict(p.name => p.items for p in C.partitions(f)) == Dict("cuatro" => 30, "otro" => 90)

        # A view searches one partition: the global search restricted to it.
        v = C.open_follower(t, "jc_fl/repo=cuatro")
        @test v isa C.RemoteFollowerView && C.follower_status(v).name == "jc_fl/repo"
        q = rows[8]["text"]
        want = [r._id for r in C.ftsearch(t, q, 120) if r._id % 4 == 0]
        @test [r._id for r in C.ftsearch(v, q, 5)] == want[1:min(5, end)]
        @test_throws C.UnknownPartition C.ftsearch(C.open_follower(t, "repo=cinco"), q, 3)
        @test_throws C.UnknownFollower C.open_follower(t, "rep")
        @test_throws ArgumentError C.open_follower(t, "otro/repo")

        # A keyword follower: a search by keys and its posting lists.
        key = "Elizabeth"
        with_key = [i for i in 1:120 if key in rows[i]["keywords"]]
        @test C.posting_list(kw, key) == with_key
        @test C.posting_list(kw, key; limit=2) == with_key[1:2]
        @test sort([r._id for r in C.search(kw, [key], 50)]) == with_key
        @test_throws C.UnsupportedOperation C.search(f, [key], 5)
        tokens = C.posting_list(t, "the"; limit=3)
        @test tokens isa Vector{Int32} && length(tokens) <= 3 && issorted(tokens)

        # `append_items!` processes the on_index follower; the manual one lags until `sync!`.
        C.append_items!(t, [text_item(i) for i in 121:140])
        @test C.follower_status(f).position == 140
        @test C.follower_status(kw).lag == 20
        @test C.sync!(kw) == 20 && C.follower_status(kw).synchronized
        @test C.rebuild_follower!(t, "kw") isa C.RemoteFollower
        @test C.follower_status(kw).position == 140

        # A dataset with followers is not deleted.
        @test_throws C.HasFollowers C.delete_project!(t)
        @test C.delete_follower!(t, "kw") === nothing
        @test C.delete_follower!(t, "repo") === nothing
        @test isempty(C.followers(t))
        @test C.delete_project!(t) === nothing

        # A partition of a dense dataset with a graph is searched through its view, with an
        # exact scan of its members.
        d = C.create_project(conn, "jc_fl_dense"; index_type="searchgraph")
        C.append_items!(d, [C.DenseItem(vec(i); doc_id=rows[i]["doc_id"], keywords=["repo=$(repo_of(i))"])
                            for i in eachindex(rows)])
        g = C.create_follower(d, "repo"; kind="partition", source="keyword_field:repo", disjoint=true)
        @test C.partitions(g) == [(name="cuatro", items=60), (name="otro", items=180)]
        res = C.search(C.open_follower(d, "repo=otro"), vec(13), 5)
        others = [i for i in eachindex(rows) if i % 4 != 0]
        @test [r._id for r in res] == others[sortperm([sum(abs2, vec(i) .- vec(13)) for i in others])][1:5]
        @test C.delete_follower!(d, "repo") === nothing
        @test C.delete_project!(d) === nothing
    end

    @testset "a key source and a kind of a plugin of the server" begin
        listed = only(filter(p -> p["name"] == "SSETestPlugin", C.plugins(conn)))
        @test listed["key_sources"] == ["SSETestPlugin.decade"]
        t = C.create_project(conn, "jc_plugin"; index_type="bm25_invfile")
        C.append_items!(t, [C.TextItem(rows[i]["text"]; doc_id=rows[i]["doc_id"],
                                       keywords=vcat(rows[i]["keywords"], "year=$(1960 + i)")) for i in 1:40])
        f = C.create_follower(t, "decade"; kind="partition", source=Dict("name" => "SSETestPlugin.decade", "field" => "year"))
        st = C.follower_status(f)
        @test st.plugin == "SSETestPlugin" && st.stats.partitions == 5 && st.error === nothing
        @test Dict(p.name => p.items for p in C.partitions(f)) == Dict("1960s" => 9, "1970s" => 10, "1980s" => 10, "1990s" => 10, "2000s" => 1)
        res = C.ftsearch(C.open_follower(t, "decade=1970s"), rows[15]["text"], 5)
        @test !isempty(res) && all(r -> 1970 <= 1960 + r._id <= 1979, res)
        k = C.create_follower(t, "counts"; kind=Dict("name" => "SSETestPlugin.key_counts", "min_count" => 2), source=:keywords)
        @test C.follower_status(k).kind == "KeyCounts"
        @test_throws C.PluginNotLoaded C.create_follower(t, "x"; kind="partition", source="Nope.decade")
        C.delete_follower!(t, "decade")
        C.delete_follower!(t, "counts")
        C.delete_project!(t)
    end

    @testset "a search answers its k results in one response, up to max_k" begin
        h = C.open_project(conn, "jc_dense")
        q = vec(21)
        # Item 9 is deleted above, and the server drops deleted results.
        @test length(C.search(h, q, 50)) == 49
        @test C.project_info(h)["max_k"] == 100
        err = try
            C.search(h, q, 101)
        catch e
            e
        end
        @test err isa C.InvalidOption && occursin("max_k = 100", sprint(showerror, err))
    end

    @testset "jobs, with the engine's result types" begin
        h = C.open_project(conn, "jc_dense")
        n = length(rows)
        # Each job is a Julia process on the server; running them in tasks overlaps them.
        catching(f) = @async try f() catch e e end
        t_knn = @async C.allknn(h; k=3, poll_interval=0.5)
        t_fft = @async C.fft(h, 5; poll_interval=0.5)
        t_dup = @async C.neardup(h, 0.5; poll_interval=0.5)
        t_text = catching(() -> C.fft(C.RemoteProject(conn, "jc_text"), 3; poll_interval=0.5))
        t_missing = catching(() -> C.allknn(C.RemoteProject(conn, "jc_missing"); poll_interval=0.5))

        knn = fetch(t_knn)
        @test knn isa Vector{C.KnnRow} && length(knn) == n
        @test all(r -> length(r.neighbors) == 3 && issorted(r.dists), knn)
        r = fetch(t_fft)
        @test r isa C.CenterSelectionResult && length(r.centers) == 5 && length(r.assign) == n
        @test all(a -> 1 <= a <= 5, r.assign) && r.covering ≈ maximum(r.assigndist) && r.costdists > 0
        d = fetch(t_dup)
        @test d isa C.NearDupResult && length(d.assign) == n && d.epsilon ≈ 0.5
        @test length(d.centers) <= n

        # A failed job carries the category of the engine error, read from the exit code.
        e = fetch(t_text)
        @test e isa C.JobFailed && e.kind == "fft" && e.exit_code == 2 && e.category === C.InvalidRequest
        e = fetch(t_missing)
        @test e isa C.JobFailed && e.exit_code == 1 && e.category === nothing

        # The server ignores no field of a request: a parameter that the kind of job does not
        # take is an invalid option, and no job is submitted.
        e = try C.submit_job(conn, "allknn"; dataset="jc_dense", k=2, epsilon=0.5); nothing catch err; err end
        @test e isa C.InvalidOption && occursin("'epsilon'", e.msg)

        # The generic functions, on a job of its own.
        id = C.submit_job(conn, "allknn"; dataset="jc_dense", k=2)
        @test C.wait_job(conn, id; poll_interval=0.5)["kind"] == "allknn"
        @test C.job_info(conn, id).status === :completed
        @test any(j -> j.id == id && j.status === :completed, C.list_jobs(conn; kind="allknn"))
        @test length(split(strip(C.job_result(conn, id)), '\n')) == n
        @test_throws C.StateConflict C.cancel_job!(conn, id)
        @test_throws C.StateConflict C.kill_job!(conn, id)
        @test_throws C.StateConflict C.resume_job!(conn, id)
        @test_throws C.ResourceNotFound C.job_info(conn, "no-such-job")

        # dump writes a bundle on the server; load creates a dataset from it and loads it.
        bundle = C.dump_project(C.open_project(conn, "jc_graph"); poll_interval=0.5)
        @test isdir(bundle.bundle_dir) && !isempty(bundle.manifest)
        restored = C.load_project(conn, bundle.bundle_dir, "jc_graph_copy"; poll_interval=0.5)
        @test C.project_info(restored)["doc_count"] == n
        @test C.search(restored, vec(12), 1)[1].doc_id == rows[12]["doc_id"]
        C.delete_project!(restored)
    end

    @testset "the server answers without credentials" begin
        # The server has no tokens (CHANGELOG.md §5.18), and the client sends none.
        @test !any(p -> lowercase(first(p)) == "authorization", conn.headers)
        @test "jc_text" in C.list_projects(conn)

        C.delete_project!(C.RemoteProject(conn, "jc_text"))
        @test !("jc_text" in C.list_projects(conn))
    end
end
