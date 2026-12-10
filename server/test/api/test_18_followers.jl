using Test
using HTTP
using JSON

# Followers over HTTP (CHANGELOG.md §5.12, issue #5, phases 5a and 5b). The engine's own tests check
# what a follower computes; this file checks that the server creates, opens, processes, searches
# and reports followers, that it maps their errors, and that similarity-search-ctl calls it.
@testset "18. Followers" begin
    with_test_server() do base_url, workdir
        data_path = joinpath(@__DIR__, "..", "..", "..", "test", "data", "frankenstein.jsonl")
        # The values of the field `repo` of an item go in its keywords, as `repo=<value>`
        # (CHANGELOG.md §5.18). An item of the second half also has the keyword `half=2`, for a filter.
        repo_of(i) = i % 5 == 0 ? ["norte", "sur"] : i % 2 == 0 ? ["norte"] : ["sur"]
        docs = map(enumerate(readlines(data_path)[1:120])) do (i, line)
            d = JSON.parse(line; dicttype=Dict{String,Any})
            Dict{String,Any}("doc_id" => d["doc_id"], "text" => d["text"],
                             "keywords" => vcat(d["keywords"], ["repo=$r" for r in repo_of(i)], i > 60 ? ["half=2"] : String[]))
        end
        in_part(i, p) = p in repo_of(i)
        post(path, body) = JSON.parse(String(HTTP.post("$base_url/$path", [], JSON.json(body)).body))
        get_(path) = JSON.parse(String(HTTP.get("$base_url/$path").body))
        failed(f) = try f(); nothing catch e; e.response end

        @test HTTP.post("$base_url/datasets", [], JSON.json(Dict("id" => "fl_txt", "index_type" => "bm25_invfile", "max_k" => 120))).status == 201
        @test HTTP.post("$base_url/datasets/fl_txt/append", [], JSON.json(Dict("items" => docs[1:80]))).status == 200

        # A non-disjoint partition follower and a keyword follower.
        created = post("datasets/fl_txt/followers",
                       Dict("name" => "repo", "kind" => "partition", "source" => "keyword_field:repo", "disjoint" => false))
        @test created.status == "created" && created.name == "fl_txt/repo" && created.position == 80
        @test created.synchronized && created.stats.partitions == 2
        @test created.source == "KeywordField(\"repo\")" && !haskey(created.stats, :graphs)
        kw = post("datasets/fl_txt/followers", Dict("name" => "kw", "kind" => "keyword", "source" => "keywords"))
        @test kw.kind == "KeywordFollower" && kw.position == 80
        manual = post("datasets/fl_txt/followers",
                      Dict("name" => "m", "kind" => "keyword", "source" => "keyword_field:repo", "policy" => "manual"))
        periodic = post("datasets/fl_txt/followers",
                        Dict("name" => "p", "kind" => "keyword", "source" => "keyword_field:repo",
                             "policy" => Dict("periodic" => Dict("seconds" => 1))))
        @test failed(() -> HTTP.post("$base_url/datasets/fl_txt/followers", [],
                                     JSON.json(Dict("name" => "x", "kind" => "tree", "source" => "keywords")))).status == 400
        resp = failed(() -> HTTP.post("$base_url/datasets/fl_txt/followers", [],
                                      JSON.json(Dict("name" => "repo", "kind" => "partition", "source" => "keyword_field:repo"))))
        @test resp.status == 400 && JSON.parse(String(resp.body)).kind == "InvalidOption"
        # What 0.3.0 removed from a follower request (CHANGELOG.md §5.18) is refused: `graph_min`, the
        # policy `on_write`, and the sources `refs` and `meta:<field>`.
        for (removed, word) in ((Dict("graph_min" => 100), "graph_min"), (Dict("policy" => "on_write"), "on_write"),
                                (Dict("source" => "refs"), "refs"), (Dict("source" => "meta:repo"), "meta:repo"))
            body = merge(Dict{String,Any}("name" => "gone", "kind" => "partition", "source" => "keywords"), removed)
            resp = failed(() -> HTTP.post("$base_url/datasets/fl_txt/followers", [], JSON.json(body)))
            @test resp.status == 400 && occursin(word, JSON.parse(String(resp.body)).error)
        end
        @test !any(f -> f.name == "fl_txt/gone", get_("datasets/fl_txt/followers").followers)

        # `append` processes an on_index follower in the same request; a manual one lags.
        @test HTTP.post("$base_url/datasets/fl_txt/append", [], JSON.json(Dict("items" => docs[81:120]))).status == 200
        @test get_("datasets/fl_txt/followers/repo").position == 120
        @test get_("datasets/fl_txt/followers/m").lag == 40
        synced = post("datasets/fl_txt/followers/m/sync", Dict())
        @test synced.processed == 40 && synced.synchronized
        # The periodic task processes the periodic follower within a few of its checks.
        deadline = time() + 15
        while get_("datasets/fl_txt/followers/p").lag > 0 && time() < deadline
            sleep(0.25)
        end
        @test get_("datasets/fl_txt/followers/p").lag == 0

        # A partition search equals the global search restricted to the partition.
        doc_index = Dict(d["doc_id"] => i for (i, d) in enumerate(docs))
        query = docs[12]["text"]
        glob = post("datasets/fl_txt/ftsearch", Dict("text" => query, "k" => 120)).results
        for p in ("norte", "sur")
            want = [r.doc_id for r in glob if in_part(doc_index[r.doc_id], p)]
            got = post("datasets/fl_txt/followers/repo=$p/ftsearch", Dict("text" => query, "k" => 5)).results
            @test [r.doc_id for r in got] == want[1:min(5, end)]
        end
        parts = get_("datasets/fl_txt/followers/repo/partitions").partitions
        @test Dict(p.name => p.items for p in parts) == Dict(p => count(i -> in_part(i, p), 1:120) for p in ("norte", "sur"))
        # A partition has its name and its number of items, and no `graph` (CHANGELOG.md §5.18).
        @test all(p -> sort!(collect(String.(keys(p)))) == ["items", "name"], parts)
        # An unknown value is a 404 that names the closest ones, not an empty result.
        resp = failed(() -> HTTP.post("$base_url/datasets/fl_txt/followers/repo=nortee/ftsearch", [],
                                      JSON.json(Dict("text" => query))))
        body = JSON.parse(String(resp.body))
        @test resp.status == 404 && body.kind == "UnknownPartition" && occursin("\"norte\"", body.error)

        # A filter, alone and inside a partition, keeps the order of the global results. The
        # server reads a bounded number of candidates, so the page can be shorter than `k`, and
        # what it returns is a prefix of the filtered global results.
        for p in (nothing, "sur")
            route = p === nothing ? "datasets/fl_txt/ftsearch" : "datasets/fl_txt/followers/repo=$p/ftsearch"
            got = [r.doc_id for r in post(route, Dict("text" => query, "k" => 4, "filter" => Dict("keywords" => "half=2"))).results]
            want = [r.doc_id for r in glob if doc_index[r.doc_id] > 60 && (p === nothing || in_part(doc_index[r.doc_id], p))]
            @test !isempty(got)
            @test got == want[1:length(got)]
        end
        # The text of a search is a string, in a dataset and in a partition.
        for route in ("datasets/fl_txt/ftsearch", "datasets/fl_txt/followers/repo=sur/ftsearch")
            @test failed(() -> HTTP.post("$base_url/$route", [], JSON.json(Dict("text" => ["the", "monster"])))).status == 400
        end
        # A dataset has no partitions of its own (CHANGELOG.md §5.18): `partition` in a search is
        # refused with a message that names the route of a follower, and the listing of the
        # partitions of a dataset does not exist.
        resp = failed(() -> HTTP.post("$base_url/datasets/fl_txt/ftsearch", [], JSON.json(Dict("text" => query, "partition" => "sur"))))
        body = JSON.parse(String(resp.body))
        @test resp.status == 400 && body.kind == "InvalidOption" && occursin("followers/{name}={value}", body.error)
        @test failed(() -> HTTP.get("$base_url/datasets/fl_txt/partitions")).status in (404, 405)

        # Keyword search and posting lists.
        name = first(k for d in docs for k in d["keywords"] if !occursin('=', k) && count(x -> k in x["keywords"], docs) >= 3)
        want = [i for (i, d) in enumerate(docs) if name in d["keywords"]]
        @test get_("datasets/fl_txt/followers/kw/postings?key=$(HTTP.URIs.escapeuri(name))").ids == want
        @test get_("datasets/fl_txt/followers/kw/postings?key=$(HTTP.URIs.escapeuri(name))&limit=2").ids == want[1:2]
        hits = post("datasets/fl_txt/followers/kw/search", Dict("keys" => [name], "k" => 50)).results
        @test sort([r._id for r in hits]) == want
        @test failed(() -> HTTP.post("$base_url/datasets/fl_txt/followers/kw/search", [], JSON.json(Dict("k" => 3)))).status == 400
        token_ids = get_("datasets/fl_txt/postings?key=the&limit=3").ids
        @test length(token_ids) <= 3 && issorted(token_ids)

        # No field of a request of a follower is ignored: a field that the route does not read
        # answers a 400 of the kind InvalidOption that names it. A partition takes a vector or a
        # text, a keyword follower takes keys, and `sync` and `rebuild` take no body.
        for (route, body, field) in (
                ("datasets/fl_txt/followers/repo=sur/ftsearch", Dict("text" => query, "unknown" => 1), "unknown"),
                ("datasets/fl_txt/followers/kw/search", Dict("keys" => [name], "vector" => [1.0]), "vector"),
                ("datasets/fl_txt/followers/m/sync", Dict("unknown" => 1), "unknown"),
                ("datasets/fl_txt/followers/kw/rebuild", Dict("force" => true), "force"),
                ("datasets/fl_txt/followers", Dict("name" => "px", "kind" => "keyword", "source" => "keywords",
                                                   "policy" => Dict("periodic" => Dict("seconds" => 5, "minutes" => 1))), "minutes"))
            resp = failed(() -> HTTP.post("$base_url/$route", [], JSON.json(body)))
            @test resp.status == 400 && occursin(field, JSON.parse(String(resp.body)).error)
        end
        resp = failed(() -> HTTP.get("$base_url/datasets/fl_txt/followers/kw/postings?key=$(HTTP.URIs.escapeuri(name))&unknown=1"))
        @test resp.status == 400 && JSON.parse(String(resp.body)).kind == "InvalidOption"

        # Status views: the dataset, one follower, the group; errors by kind.
        desc = get_("datasets/fl_txt")
        @test sort([f.name for f in desc.followers]) == ["fl_txt/kw", "fl_txt/m", "fl_txt/p", "fl_txt/repo"]
        group = get_("datasets/fl_txt/group")
        @test length(group.followers) == 4 && group.leader.id == "fl_txt"
        resp = failed(() -> HTTP.get("$base_url/datasets/fl_txt/followers/kv"))
        @test resp.status == 404 && JSON.parse(String(resp.body)).kind == "UnknownFollower"

        # A leader with followers is not deleted.
        resp = failed(() -> HTTP.delete("$base_url/datasets/fl_txt"))
        @test resp.status == 409
        body = JSON.parse(String(resp.body))
        @test body.kind == "HasFollowers" && occursin("followers/{name}", body.error)

        # The followers are opened again after unload and reload.
        @test HTTP.post("$base_url/admin/datasets/fl_txt/unload", [], "").status == 200
        @test HTTP.post("$base_url/admin/datasets/fl_txt/reload", [], "").status == 200
        st = get_("datasets/fl_txt/followers/repo")
        @test st.open && st.position == 120
        @test [r.doc_id for r in post("datasets/fl_txt/followers/repo=sur/ftsearch", Dict("text" => query, "k" => 3)).results] ==
              [r.doc_id for r in glob if in_part(doc_index[r.doc_id], "sur")][1:3]

        # Rebuild and delete a follower; then the leader can be deleted.
        @test post("datasets/fl_txt/followers/kw/rebuild", Dict()).position == 120
        for f in ("repo", "kw", "m", "p")
            @test HTTP.delete("$base_url/datasets/fl_txt/followers/$f").status == 200
        end
        @test isempty(get_("datasets/fl_txt/followers").followers)
        @test HTTP.delete("$base_url/datasets/fl_txt").status == 200

        # A dense dataset: a partition follower over a keyword field, and a search in one partition.
        vecs = [Float32[sin(i * j) for j in 1:8] for i in 1:60]
        group_of(i) = isodd(i) ? "odd" : "even"
        items = [Dict{String,Any}("doc_id" => "v$i", "vector" => vecs[i], "keywords" => ["group=$(group_of(i))"]) for i in 1:60]
        # `partition_by` and `partition_graph_min` of a dataset were removed (CHANGELOG.md §5.18).
        for removed in (Dict("partition_by" => "group"), Dict("partition_graph_min" => 10))
            resp = failed(() -> HTTP.post("$base_url/datasets", [], JSON.json(merge(
                Dict{String,Any}("id" => "fl_gone", "index_type" => "searchgraph"), removed))))
            body = JSON.parse(String(resp.body))
            @test resp.status == 400 && body.kind == "InvalidOption" && occursin("removed in version 0.3.0", body.error)
        end
        @test failed(() -> HTTP.get("$base_url/datasets/fl_gone")).status == 404
        @test HTTP.post("$base_url/datasets", [], JSON.json(Dict("id" => "fl_dense", "index_type" => "searchgraph"))).status == 201
        @test HTTP.post("$base_url/datasets/fl_dense/append", [], JSON.json(Dict("items" => items))).status == 200
        detail = get_("datasets/fl_dense")
        @test !haskey(detail, :partition_by) && !haskey(detail, :partition_graph_min) && !haskey(detail, :meta_schema)
        made = post("datasets/fl_dense/followers", Dict("name" => "group", "kind" => "partition", "source" => "keyword_field:group"))
        @test made.status == "created" && made.stats.partitions == 2
        # A partition is searched with an exact scan of its members: the nearest members, in
        # order of distance.
        dist(i) = sum(abs2, vecs[i] .- vecs[3])
        odd = [i for i in 1:60 if isodd(i)]
        got = post("datasets/fl_dense/followers/group=odd/search", Dict("vector" => vecs[3], "k" => 5)).results
        @test [r.doc_id for r in got] == ["v$i" for i in odd[sortperm(dist.(odd))][1:5]]
        @test got[1].doc_id == "v3"
        # With a filter, the scan keeps the members that satisfy it. The partition has 30 members,
        # and a search with `k` = 30 reads all of them as candidates.
        got = post("datasets/fl_dense/followers/group=odd/search",
                   Dict("vector" => vecs[3], "k" => 30, "filter" => Dict("doc_id" => Dict("in" => ["v5", "v7", "v8"])))).results
        @test sort([r.doc_id for r in got]) == ["v5", "v7"]
        # `partition` of a search, `partition` of calibrate, `minrecall` of a partition search,
        # and the routes that calibrated a partition and migrated the partitions of a dataset
        # were removed.
        for (route, body) in (("datasets/fl_dense/search", Dict("vector" => vecs[3], "partition" => "odd")),
                              ("datasets/fl_dense/calibrate", Dict("partition" => "odd")),
                              ("datasets/fl_dense/followers/group=odd/search", Dict("vector" => vecs[3], "minrecall" => 0.9)))
            resp = failed(() -> HTTP.post("$base_url/$route", [], JSON.json(body)))
            @test resp.status == 400 && JSON.parse(String(resp.body)).kind == "InvalidOption"
        end
        @test failed(() -> HTTP.post("$base_url/datasets/fl_dense/followers/group=odd/calibrate", [], "{}")).status in (404, 405)
        @test failed(() -> HTTP.post("$base_url/datasets/fl_dense/migrate-partitions", [],
                                     JSON.json(Dict("name" => "g2", "disjoint" => true)))).status in (404, 405)
        resp = failed(() -> HTTP.post("$base_url/datasets/fl_dense/followers/group=odds/search", [], JSON.json(Dict("vector" => vecs[3]))))
        @test resp.status == 404 && JSON.parse(String(resp.body)).kind == "UnknownPartition"
        @test failed(() -> HTTP.get("$base_url/datasets/fl_dense/postings?key=1")).status == 400
        @test HTTP.delete("$base_url/datasets/fl_dense/followers/group").status == 200
        @test HTTP.delete("$base_url/datasets/fl_dense").status == 200
        # A sparse dataset cannot have a partition follower.
        @test HTTP.post("$base_url/datasets", [], JSON.json(Dict("id" => "fl_sparse", "index_type" => "sparse_invfile", "dimension" => 8))).status == 201
        resp = failed(() -> HTTP.post("$base_url/datasets/fl_sparse/followers", [],
                                      JSON.json(Dict("name" => "g", "kind" => "partition", "source" => "keywords"))))
        @test resp.status == 400 && JSON.parse(String(resp.body)).kind == "InvalidOption"
        @test HTTP.delete("$base_url/datasets/fl_sparse").status == 200

        # The follower commands of similarity-search-ctl (phase 5b) call the routes above.
        port = string(HTTP.URI(base_url).port)
        ctl(args...) = _run_ctl(String["--port", port, (string(a) for a in args)...])
        @test HTTP.post("$base_url/datasets", [], JSON.json(Dict("id" => "fl_ctl", "index_type" => "bm25_invfile"))).status == 201
        @test HTTP.post("$base_url/datasets/fl_ctl/append", [], JSON.json(Dict("items" => docs[1:60]))).status == 200
        code, out = ctl("follower-create", "--dataset", "fl_ctl", "--name", "kw", "--kind", "keyword", "--source", "keywords",
                        "--policy", "manual")
        @test code == 0 && JSON.parse(out).position == 60
        code, out = ctl("follower-create", "--dataset", "fl_ctl", "--name", "x", "--kind", "partition", "--source", "keywords",
                        "--distance", "dice")
        @test code == 2 && occursin("--distance applies to a keyword follower", out)
        code, out = ctl("follower-create", "--dataset", "fl_ctl", "--name", "kw", "--kind", "keyword", "--source", "keywords")
        @test code == 1 && occursin("400", out)
        @test HTTP.post("$base_url/datasets/fl_ctl/append", [], JSON.json(Dict("items" => docs[61:80]))).status == 200
        code, out = ctl("followers", "--dataset", "fl_ctl")
        @test code == 0 && only(JSON.parse(out).followers).lag == 20
        code, out = ctl("follower-sync", "--dataset", "fl_ctl", "--name", "kw")
        @test code == 0 && JSON.parse(out).processed == 20
        code, out = ctl("follower-rebuild", "--dataset", "fl_ctl", "--name", "kw")
        @test code == 0 && JSON.parse(out).position == 80
        @test first(ctl("follower-delete", "--dataset", "fl_ctl", "--name", "kw")) == 0
        code, out = ctl("follower-delete", "--dataset", "fl_ctl", "--name", "kw")
        @test code == 1 && occursin("404", out)
        @test HTTP.delete("$base_url/datasets/fl_ctl").status == 200
        # A partition follower over a keyword field, created with similarity-search-ctl.
        @test HTTP.post("$base_url/datasets", [], JSON.json(Dict("id" => "fl_ctl_dense", "index_type" => "exhaustive_search"))).status == 201
        @test HTTP.post("$base_url/datasets/fl_ctl_dense/append", [], JSON.json(Dict("items" => items))).status == 200
        code, out = ctl("follower-create", "--dataset", "fl_ctl_dense", "--name", "group", "--kind", "partition",
                        "--source", "keyword_field:group", "--non-disjoint")
        made = JSON.parse(out)
        @test code == 0 && made.status == "created" && made.source == "KeywordField(\"group\")" && made.stats.partitions == 2
        got = post("datasets/fl_ctl_dense/followers/group=even/search", Dict("vector" => vecs[4], "k" => 3)).results
        @test got[1].doc_id == "v4" && all(r -> iseven(parse(Int, r.doc_id[2:end])), got)
        @test first(ctl("follower-delete", "--dataset", "fl_ctl_dense", "--name", "group")) == 0
        @test HTTP.delete("$base_url/datasets/fl_ctl_dense").status == 200

        # A follower that cannot process an item stops at it, and its status has the error. The
        # leader keeps the item, and the append answers 200 for it (CHANGELOG.md §5.15): an error of a
        # follower does not fail the call of the leader.
        @test HTTP.post("$base_url/datasets", [], JSON.json(Dict("id" => "fl_bad", "index_type" => "bm25_invfile"))).status == 201
        @test HTTP.post("$base_url/datasets/fl_bad/append", [], JSON.json(Dict("items" => [
            merge(d, Dict{String,Any}("keywords" => ["repo=sur"])) for d in docs[1:10]]))).status == 200
        # A disjoint partition takes one value per item, and item 11 has two.
        @test HTTP.post("$base_url/datasets/fl_bad/followers", [],
                        JSON.json(Dict("name" => "repo", "kind" => "partition", "source" => "keyword_field:repo"))).status == 201
        bad = merge(docs[11], Dict{String,Any}("keywords" => ["repo=norte", "repo=sur"]))
        resp = HTTP.post("$base_url/datasets/fl_bad/append", [], JSON.json(Dict("items" => [bad])))
        @test resp.status == 200 && JSON.parse(String(resp.body)).inserted == 1
        st = get_("datasets/fl_bad/followers/repo")
        @test st.position == 10 && st.lag == 1 && occursin("item 11", st.error)
        @test get_("datasets/fl_bad").doc_count == 11
        @test HTTP.delete("$base_url/datasets/fl_bad/followers/repo").status == 200
        @test HTTP.delete("$base_url/datasets/fl_bad").status == 200
    end
end
