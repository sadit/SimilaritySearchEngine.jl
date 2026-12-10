using Test
using HTTP
using JSON

# RESOLVED (was a KNOWN UPSTREAM BUG): TextSearch.jl 1.0.0 now defines its own local
# `pairiterator` in `TextSearch.jl/src/bm25/BM25.jl` instead of importing it from
# `SimilaritySearch.InvertedFiles` (which removed that name in `7cce0cd`) -- the cross-repo
# race documented in CHANGELOG.md §5.3's former "Open issue" note is fixed now that both packages
# landed stable releases (SimilaritySearch v1.1.1, TextSearch v1.0.0). Verified via direct
# CLI reproduction (`build --index-kind bm25_invfile` + `searchbatch`) before flipping these
# back to real `@test`s -- see CHANGELOG.md §5.3's updated note.
#
# `invfile`/`weighted_invfile` (§4 below) was a separate, application-side issue (a raw
# bag-of-words no longer scores under `NormCosine` since TextSearch.jl dropped its
# `Dict`-based `dot`/`norm`, `191103c`), already fixed in `IndexEngine` (vectorize through a
# trained `VectorModel` instead of `bagofwords` for this index kind).
@testset "2. Full Text Search Tests" begin
    with_test_server() do base_url, workdir

        data_path = joinpath(@__DIR__, "..", "..", "..", "test", "data", "frankenstein.jsonl")

        # 1. Create a Lexical Dataset (BM25)
        req_body = JSON.json(Dict("id" => "lexical_ds", "index_type" => "bm25_invfile"))
        resp = HTTP.post("$base_url/datasets", [], req_body)
        @test resp.status == 201

        # 2. Append Data
        lines = readlines(data_path)[1:200]
        docs = [JSON.parse(line) for line in lines]

        append_body = JSON.json(Dict("items" => _items(docs, "text")))
        resp = HTTP.post("$base_url/datasets/lexical_ds/append", [], append_body)
        @test resp.status == 200

        # 3. Full Text Search
        ftsearch_req = JSON.json(Dict(
            "text" => "Frankenstein",
            "k" => 10
        ))
        resp = HTTP.post("$base_url/datasets/lexical_ds/ftsearch", [], ftsearch_req)
        @test resp.status == 200
        results = JSON.parse(resp.body).results
        @test !isempty(results)

        # 4. The other text index kind (plain weighted `InvertedFile`, NormCosine-scored).
        req_body2 = JSON.json(Dict("id" => "lexical_ds_inv", "index_type" => "invfile"))
        resp2 = HTTP.post("$base_url/datasets", [], req_body2)
        @test resp2.status == 201

        resp2 = HTTP.post("$base_url/datasets/lexical_ds_inv/append", [], append_body)
        @test resp2.status == 200

        ftsearch_req2 = JSON.json(Dict(
            "text" => "Frankenstein",
            "k" => 10
        ))
        resp3 = HTTP.post("$base_url/datasets/lexical_ds_inv/ftsearch", [], ftsearch_req2)
        @test resp3.status == 200
        results = JSON.parse(resp3.body).results
        @test !isempty(results)

        # 5. What the vocabulary covers, and what it does not (CHANGELOG.md §5.8). The searches
        # above already went through it, so the counters are not empty.
        vocab = JSON.parse(String(HTTP.get("$base_url/datasets/lexical_ds/vocab").body))
        @test vocab.vocsize > 0
        @test vocab.trainsize > 0
        @test length(vocab.top_tokens) > 0
        @test vocab.queries > 0
        @test vocab.query_tokens > 0
        @test 0.0 <= vocab.query_oov_rate <= 1.0
        # The report measures the queries. A text dataset keeps no text (CHANGELOG.md §5.18), so it
        # measures no documents.
        @test !any(k -> startswith(String(k), "live_") || startswith(String(k), "texts_"), keys(vocab))

        # A query of words this corpus does not have moves the rate up
        before = vocab.query_oov_tokens
        HTTP.post("$base_url/datasets/lexical_ds/ftsearch", [], JSON.json(Dict("text" => "criptomoneda blockchain", "k" => 3)))
        vocab = JSON.parse(String(HTTP.get("$base_url/datasets/lexical_ds/vocab").body))
        @test vocab.query_oov_tokens > before
        # `scan` and `sample` read the stored documents until 0.3.0: they are refused by name.
        for param in ("scan=true", "sample=100")
            resp = HTTP.get("$base_url/datasets/lexical_ds/vocab?$param"; status_exception=false)
            body = JSON.parse(String(resp.body))
            @test resp.status == 400 && body.kind == "InvalidOption" && occursin("was removed in version 0.3.0", body.error)
        end

        # A fetch of a text dataset returns the row of an item and no text.
        fetched = JSON.parse(String(HTTP.post("$base_url/datasets/lexical_ds/fetch", [],
            JSON.json(Dict("ids" => [docs[2].doc_id]))).body); dicttype=Dict{String,Any})["results"]
        @test sort!(collect(keys(only(fetched)))) == ["_id", "doc_id", "keywords"]
        @test only(fetched)["_id"] == 2 && only(fetched)["keywords"] == collect(docs[2].keywords)

        # An append that fails after the engine took its items leaves none of them in memory:
        # the items of a text dataset are stored when they are indexed, and the server answers
        # an append after it indexed them. Here an item is appended to the handle without
        # `index!`, as a request that failed between the two calls would leave it, and
        # `discard_pending!`, which the route calls when it fails, drops it.
        srv = ensure_test_server()
        handle = srv.app.handles["lexical_ds"]
        SimilaritySearchEngine.append_items!(handle, [SimilaritySearchEngine.TextItem("uno dos tres"; doc_id="pending_1")])
        pending(id) = only(JSON.parse(String(HTTP.get("$base_url/datasets/lexical_ds/exists?ids=$id").body)).results).exists
        # A pending item is in memory only, so `exists` does not report it.
        @test !pending("pending_1")
        @test SimilaritySearchEngine.discard_pending!(handle) == 1
        @test !pending("pending_1") && pending(docs[2].doc_id)
        # The route does the same: an append with an item that the engine refuses stores nothing.
        resp = HTTP.post("$base_url/datasets/lexical_ds/append", [], JSON.json(Dict("items" => [
            Dict("doc_id" => "pending_2", "text" => "cuatro cinco"), Dict("doc_id" => "pending_3", "text" => 7)]));
            status_exception=false)
        @test resp.status == 400 && !pending("pending_2")
        @test SimilaritySearchEngine.discard_pending!(handle) == 0
        # The next append stores its own items and none of the discarded ones.
        resp = HTTP.post("$base_url/datasets/lexical_ds/append", [], JSON.json(Dict("items" => [
            Dict("doc_id" => "pending_4", "text" => "seis siete")])))
        @test JSON.parse(String(resp.body)).inserted == 1
        @test pending("pending_4") && !pending("pending_1") && !pending("pending_2")
        detail = JSON.parse(String(HTTP.get("$base_url/datasets/lexical_ds").body))
        @test detail.loaded && detail.doc_count == 201
        @test !isempty(JSON.parse(HTTP.post("$base_url/datasets/lexical_ds/ftsearch", [], ftsearch_req).body).results)

        # A dataset that holds no text has no vocabulary to report on. This file creates its
        # own dense dataset, so that it runs without `api/01`.
        @test HTTP.post("$base_url/datasets", [],
                        JSON.json(Dict("id" => "vocab_dense_ds", "index_type" => "exhaustive_search"))).status == 201
        resp = try
            HTTP.get("$base_url/datasets/vocab_dense_ds/vocab")
        catch e
            e.response
        end
        @test resp.status == 409
        @test JSON.parse(String(resp.body)).kind == "NotTrained"

        # 6. edit_correction: a query token that the vocabulary lacks is corrected to the only
        # vocabulary token at edit distance 1 from it. `Frankenstien` exchanges two letters of
        # `Frankenstein`, which no case or diacritic fold reaches.
        status(f) = try f().status catch e; e.response.status end
        typo = JSON.json(Dict("text" => "Frankenstien", "k" => 10))
        hits(id) = JSON.parse(HTTP.post("$base_url/datasets/$id/ftsearch", [], typo).body).results

        # Off by default, and reported as off.
        @test isempty(hits("lexical_ds"))
        @test JSON.parse(HTTP.get("$base_url/datasets/lexical_ds").body).edit_correction == false

        resp = HTTP.post("$base_url/datasets", [],
                         JSON.json(Dict("id" => "lexical_edits", "index_type" => "bm25_invfile",
                                          "edit_correction" => true)))
        @test resp.status == 201
        @test HTTP.post("$base_url/datasets/lexical_edits/append", [], append_body).status == 200
        @test !isempty(hits("lexical_edits"))
        @test JSON.parse(HTTP.get("$base_url/datasets/lexical_edits").body).edit_correction == true

        # The descriptor keeps it, so a plain reload opens the dataset with it again.
        reload(id, body="") = HTTP.post("$base_url/admin/datasets/$id/reload", [], body)
        @test reload("lexical_edits").status == 200
        @test !isempty(hits("lexical_edits"))

        # A reload with a body changes it.
        @test reload("lexical_edits", JSON.json(Dict("edit_correction" => false))).status == 200
        @test isempty(hits("lexical_edits"))
        @test JSON.parse(HTTP.get("$base_url/datasets/lexical_edits").body).edit_correction == false
        @test reload("lexical_edits", JSON.json(Dict("edit_correction" => true))).status == 200
        @test !isempty(hits("lexical_edits"))

        # Refused for a dataset without text, at creation and at reload. The refused reload
        # leaves the dataset loaded.
        @test status(() -> HTTP.post("$base_url/datasets", [],
                JSON.json(Dict("id" => "dense_edits", "index_type" => "searchgraph",
                                 "edit_correction" => true)))) == 400
        @test HTTP.post("$base_url/datasets", [],
                JSON.json(Dict("id" => "dense_plain", "index_type" => "searchgraph"))).status == 201
        @test status(() -> reload("dense_plain", JSON.json(Dict("edit_correction" => true)))) == 400
        @test JSON.parse(HTTP.get("$base_url/datasets/dense_plain").body).loaded == true
        # Only a boolean is accepted.
        @test status(() -> HTTP.post("$base_url/datasets", [],
                JSON.json(Dict("id" => "lexical_bad", "index_type" => "bm25_invfile",
                                 "edit_correction" => "yes")))) == 400
        @test status(() -> reload("lexical_edits", JSON.json(Dict("edit_correction" => 1)))) == 400
    end
end
