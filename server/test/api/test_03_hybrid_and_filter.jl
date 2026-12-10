using Test
using HTTP
using JSON

@testset "3. Hybrid Search and Filtering Tests" begin
    with_test_server() do base_url, workdir

        data_path = joinpath(@__DIR__, "..", "..", "..", "test", "data", "frankenstein.jsonl")
        lines = readlines(data_path)[1:200]
        docs = [JSON.parse(line; dicttype=Dict{String,Any}) for line in lines]
        # A value that a filter needs goes in the keywords of the item, as `field=value`
        # (CHANGELOG.md §5.18): here, whether the paragraph is long.
        words(d) = length(split(d["text"]))
        threshold = sort(words.(docs))[100]
        long(d) = words(d) > threshold
        for d in docs
            push!(d["keywords"], long(d) ? "length=long" : "length=short")
        end
        by_doc_id = Dict(d["doc_id"] => d for d in docs)
        # An item takes the payload of its kind of dataset only: one body per dataset.
        dense_body = JSON.json(Dict("items" => _items(docs, "vector")))
        lexical_body = JSON.json(Dict("items" => _items(docs, "text")))
        failed(f) = try f(); nothing catch e; e.response end

        # Create both indexes. `meta_schema` was removed in 0.3.0, and it is refused.
        resp = failed(() -> HTTP.post("$base_url/datasets", [], JSON.json(Dict("id" => "hybrid_gone_ds", "index_type" => "searchgraph",
            "meta_schema" => [Dict("name" => "word_count", "type" => "int64")]))))
        @test resp.status == 400 && JSON.parse(String(resp.body)).kind == "InvalidOption"
        @test HTTP.get("$base_url/datasets/hybrid_gone_ds"; status_exception=false).status == 404
        resp = HTTP.post("$base_url/datasets", [], JSON.json(Dict("id" => "hybrid_dense_ds", "index_type" => "searchgraph", "distance" => "L2",
                                                                   "max_k" => 200)))
        @test resp.status == 201
        resp = HTTP.post("$base_url/datasets", [], JSON.json(Dict("id" => "hybrid_lexical_ds", "index_type" => "bm25_invfile")))
        @test resp.status == 201

        resp = HTTP.post("$base_url/datasets/hybrid_dense_ds/append", [], dense_body)
        @test resp.status == 200
        resp = HTTP.post("$base_url/datasets/hybrid_lexical_ds/append", [], lexical_body)
        @test resp.status == 200

        # 1. Hybrid search, dense-only (omit "text" so the request never touches the
        # broken BM25 search path) -- exercises RRF fusion for real.
        query_vec = docs[1]["vector"]
        hybrid_req = JSON.json(Dict(
            "dense_index" => "hybrid_dense_ds",
            "lexical_index" => "hybrid_lexical_ds",
            "vector" => query_vec,
            "k" => 10
        ))

        resp = HTTP.post("$base_url/search/hybrid", [], hybrid_req)
        @test resp.status == 200
        parsed = JSON.parse(String(resp.body))
        @test haskey(parsed, :results)
        @test length(parsed.results) > 0
        @test parsed.results[1].doc_id == docs[1]["doc_id"]

        # 1b. Hybrid search with both modalities.
        hybrid_req_both = JSON.json(Dict(
            "dense_index" => "hybrid_dense_ds",
            "lexical_index" => "hybrid_lexical_ds",
            "vector" => query_vec,
            "text" => "Frankenstein",
            "k" => 10
        ))
        resp_both = HTTP.post("$base_url/search/hybrid", [], hybrid_req_both)
        @test resp_both.status == 200
        parsed_both = JSON.parse(String(resp_both.body))
        @test haskey(parsed_both, :results)
        @test length(parsed_both.results) > 0

        # 2. A filter on a dense search (§5.4 syntax) compares the fields of a record: `_id`,
        # `doc_id` and `keywords`.
        search(filter) = JSON.parse(String(HTTP.post("$base_url/datasets/hybrid_dense_ds/search", [],
            JSON.json(Dict("vector" => query_vec, "k" => 200, "filter" => filter))).body)).results
        n_long = count(long, docs)
        @test 0 < n_long < length(docs)
        # The index is a graph, so a search can miss an item: the counts are upper bounds.
        got = search(Dict("keywords" => "length=long"))
        @test 0 < length(got) <= n_long && all(r -> long(by_doc_id[r.doc_id]), got)
        got = search(Dict("keywords" => Dict("any" => ["length=short", "no-such-keyword"])))
        @test 0 < length(got) <= length(docs) - n_long && all(r -> !long(by_doc_id[r.doc_id]), got)
        @test isempty(search(Dict("keywords" => ["length=short", "length=long"])))
        got = search(Dict("keywords" => Dict("all" => ["length=long"]), "_id" => Dict("lte" => 50)))
        @test !isempty(got) && all(r -> r._id <= 50 && long(by_doc_id[r.doc_id]), got)
        got = search(Dict("doc_id" => Dict("in" => [docs[3]["doc_id"], docs[9]["doc_id"]])))
        @test !isempty(got) && issubset([r._id for r in got], [3, 9])

        # A record has no other field: a condition on one is a 400 that names it, not an empty result.
        resp = failed(() -> HTTP.post("$base_url/datasets/hybrid_dense_ds/search", [],
            JSON.json(Dict("vector" => query_vec, "filter" => Dict("word_count" => Dict("gte" => 10))))))
        body = JSON.parse(String(resp.body))
        @test resp.status == 400 && body.kind == "InvalidOption" && occursin("\"word_count\"", body.error)

        # 3. `fetch` returns the row of an item: `_id`, `doc_id`, `keywords` and its vector. A
        # text dataset keeps the index of a text and not the text, so its rows have no payload.
        fetched = JSON.parse(String(HTTP.post("$base_url/datasets/hybrid_dense_ds/fetch", [],
            JSON.json(Dict("ids" => [docs[2]["doc_id"], 5, "no-such-id"]))).body); dicttype=Dict{String,Any})["results"]
        @test [f["_id"] for f in fetched] == [2, 5]
        @test sort!(collect(keys(fetched[1]))) == ["_id", "doc_id", "keywords", "vector"]
        @test fetched[1]["keywords"] == docs[2]["keywords"]
        @test Float32.(fetched[1]["vector"]) == Float32.(docs[2]["vector"])
        text = only(JSON.parse(String(HTTP.post("$base_url/datasets/hybrid_lexical_ds/fetch", [],
            JSON.json(Dict("ids" => [docs[2]["doc_id"]]))).body); dicttype=Dict{String,Any})["results"])
        @test sort!(collect(keys(text))) == ["_id", "doc_id", "keywords"] && text["doc_id"] == docs[2]["doc_id"]

        # 4. No field of an item is ignored. An item with a field that an item does not have is
        # refused with a 400 that names the field, and nothing of the request is appended. The
        # fields that 0.3.0 removed say what replaces them.
        append(items) = failed(() -> HTTP.post("$base_url/datasets/hybrid_dense_ds/append", [], JSON.json(Dict("items" => items))))
        ok = Dict("doc_id" => "ok", "vector" => query_vec)
        for (field, value) in (("meta", Dict("year" => 2020)), ("refs", ["frankenstein_1"]), ("ref", String[]), ("schema_version", 1))
            resp = append([ok, Dict{String,Any}("doc_id" => "gone", "vector" => query_vec, field => value)])
            body = JSON.parse(String(resp.body))
            @test resp.status == 400 && body.kind == "InvalidOption" && occursin("'$field' was removed in version 0.3.0", body.error)
        end
        for field in ("word_count", "_id", "year")
            resp = append([ok, Dict{String,Any}("doc_id" => "gone", "vector" => query_vec, field => 7)])
            body = JSON.parse(String(resp.body))
            @test resp.status == 400 && body.kind == "InvalidOption" && occursin("an item has no field '$field'", body.error)
        end
        # The payload field of another kind of dataset is refused by name, with what this dataset
        # indexes: a whole row of the data file, with its `text` and its `vector`, is not an item.
        for item in (docs[7], Dict("doc_id" => "gone", "text" => "a text for a dense dataset"),
                     Dict("doc_id" => "gone", "vector" => query_vec, "dimension" => length(query_vec)))
            resp = append([ok, item])
            body = JSON.parse(String(resp.body))
            field = haskey(item, "text") ? "text" : "dimension"
            @test resp.status == 400 && body.kind == "InvalidOption"
            @test occursin("an item of a dense dataset has no field '$field'", body.error) && occursin("this dataset indexes", body.error)
        end
        resp = failed(() -> HTTP.post("$base_url/datasets/hybrid_lexical_ds/append", [], JSON.json(Dict("items" => [docs[7]]))))
        @test resp.status == 400 && occursin("an item of a text dataset has no field 'vector'", JSON.parse(String(resp.body)).error)
        # An item without what the dataset indexes is refused too: it is not skipped.
        resp = append([ok, Dict("doc_id" => "gone", "keywords" => ["a"])])
        body = JSON.parse(String(resp.body))
        @test resp.status == 400 && body.kind == "InvalidOption" && occursin("an item of a dense dataset needs 'vector'", body.error)
        exists = JSON.parse(String(HTTP.get("$base_url/datasets/hybrid_dense_ds/exists?ids=ok,gone").body)).results
        @test !any(r -> r.exists, exists)
        @test JSON.parse(String(HTTP.get("$base_url/datasets/hybrid_dense_ds").body)).doc_count == 200

        # 5. No field of a request body and no query parameter is ignored either: each one
        # answers a 400 of the kind InvalidOption that names it.
        post(path, body) = failed(() -> HTTP.post("$base_url/$path", [], JSON.json(body)))
        named(resp, field) = resp.status == 400 && (b = JSON.parse(String(copy(resp.body))); b.kind == "InvalidOption" && occursin("'$field'", b.error))
        d, t = "datasets/hybrid_dense_ds", "datasets/hybrid_lexical_ds"
        for (path, body) in (
                ("datasets", Dict("id" => "hybrid_strict_ds", "index_kind" => "searchgraph", "unknown" => 1)),
                ("$d/append", Dict("items" => [], "unknown" => 1)),
                ("$d/search", Dict("vector" => query_vec, "unknown" => 1)),
                ("$d/search", Dict("vector" => query_vec, "beamsearch_overrides" => Dict("unknown" => 1))),
                ("$d/calibrate", Dict("minrecall" => 0.9, "unknown" => 1)),
                ("$d/fetch", Dict("ids" => [1], "unknown" => 1)),
                ("$d/delete", Dict("_id" => 1, "unknown" => 1)),
                ("$t/ftsearch", Dict("text" => "monster", "unknown" => 1)),
                ("search/hybrid", Dict("dense_index" => "hybrid_dense_ds", "lexical_index" => "hybrid_lexical_ds",
                                       "vector" => query_vec, "unknown" => 1)),
                ("search/hybrid", Dict("dense_index" => "hybrid_dense_ds", "lexical_index" => "hybrid_lexical_ds",
                                       "vector" => query_vec, "filter" => Dict("keywords" => "a"))),
                ("jobs/allknn", Dict("dataset" => "hybrid_dense_ds", "k" => 3, "unknown" => 1)),
                ("jobs/dump", Dict("dataset" => "hybrid_dense_ds", "k" => 3)),
                ("jobs/build", Dict("command" => ["build"], "dataset" => "hybrid_dense_ds")),
                ("admin/jobs/gc", Dict("retention_seconds" => 86400, "unknown" => 1)),
                ("admin/datasets/hybrid_dense_ds/reload", Dict("unknown" => 1)),
                ("admin/datasets/hybrid_dense_ds/unload", Dict("unknown" => 1)),
                ("$d/followers", Dict("name" => "kw", "kind" => "keyword", "source" => "keywords", "unknown" => 1)))
            field = haskey(body, "unknown") ? "unknown" : haskey(body, "beamsearch_overrides") ? "unknown" :
                    haskey(body, "filter") ? "filter" : haskey(body, "command") ? "dataset" : "k"
            @test named(post(path, body), field)
        end
        @test HTTP.get("$base_url/datasets/hybrid_strict_ds"; status_exception=false).status == 404
        @test JSON.parse(String(HTTP.get("$base_url/datasets/hybrid_dense_ds").body)).loaded
        @test isempty(JSON.parse(String(HTTP.get("$base_url/datasets/hybrid_dense_ds/followers").body)).followers)
        for target in ("datasets?unknown=1", "$d/exists?ids=1&unknown=1", "$d/log?unknown=1", "$t/vocab?unknown=1",
                       "$t/postings?key=the&unknown=1", "jobs?unknown=1")
            @test named(HTTP.get("$base_url/$target"; status_exception=false), "unknown")
        end
        # `page_size`, removed on 2026-11-23, keeps its own message in every search route.
        for (path, body) in (("$d/search", Dict("vector" => query_vec, "page_size" => 5)),
                             ("$t/ftsearch", Dict("text" => "monster", "page_size" => 5)),
                             ("search/hybrid", Dict("dense_index" => "hybrid_dense_ds", "lexical_index" => "hybrid_lexical_ds",
                                                    "vector" => query_vec, "page_size" => 5)))
            resp = post(path, body)
            @test named(resp, "page_size") && occursin("removed on 2026-11-23", JSON.parse(String(copy(resp.body))).error)
        end
        # A body that is not a JSON object is a 400 too.
        resp = failed(() -> HTTP.post("$base_url/$d/search", [], "[1, 2, 3]"))
        @test resp.status == 400 && JSON.parse(String(resp.body)).kind == "InvalidOption"
    end
end
