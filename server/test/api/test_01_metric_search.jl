using Test
using HTTP
using JSON

@testset "1. Metric Search Tests" begin
    with_test_server() do base_url, workdir

        data_path = joinpath(@__DIR__, "..", "..", "..", "test", "data", "frankenstein.jsonl")

        # 1. Create a Dense Semantic Dataset (Metric Search)
        req_body = JSON.json(Dict("id" => "metric_ds", "index_type" => "searchgraph", "distance" => "L2"))
        resp = HTTP.post("$base_url/datasets", [], req_body)
        @test resp.status == 201

        # 2. Append Data from JSONL
        # Leemos los primeros 200 párrafos generados
        lines = readlines(data_path)[1:200]
        docs = [JSON.parse(line) for line in lines]
        append_body = JSON.json(Dict("items" => _items(docs, "vector")))

        resp = HTTP.post("$base_url/datasets/metric_ds/append", [], append_body)
        @test resp.status == 200
        @test JSON.parse(String(resp.body)).inserted == 200

        # 3. Query (Metric Search)
        # Usamos el vector del primer documento como query. Debe ser el top-1 con distancia ~0.
        query_vec = docs[1].vector
        search_req = JSON.json(Dict(
            "vector" => query_vec,
            "k" => 5
        ))

        resp = HTTP.post("$base_url/datasets/metric_ds/search", [], search_req)
        @test resp.status == 200
        parsed = JSON.parse(String(resp.body))
        @test length(parsed.results) == 5
        @test parsed.results[1].doc_id == docs[1].doc_id
        @test parsed.results[1].distance ≈ 0.0 atol=1e-6

        # 4. Fetch by original id returns the row that was appended: its doc_id, keywords and vector.
        fetch_req = JSON.json(Dict("ids" => [docs[1].doc_id]))
        resp = HTTP.post("$base_url/datasets/metric_ds/fetch", [], fetch_req)
        @test resp.status == 200
        fetched = JSON.parse(String(resp.body)).results
        @test length(fetched) == 1
        @test fetched[1].doc_id == docs[1].doc_id && fetched[1]._id == 1
        @test collect(fetched[1].keywords) == collect(docs[1].keywords)
        @test Float32.(fetched[1].vector) == Float32.(docs[1].vector)

        # 5. Soft delete: the deleted doc must no longer be returned by search.
        del_req = JSON.json(Dict("_id" => 1))
        resp = HTTP.post("$base_url/datasets/metric_ds/delete", [], del_req)
        @test resp.status == 200

        resp = HTTP.post("$base_url/datasets/metric_ds/search", [], search_req)
        @test resp.status == 200
        parsed = JSON.parse(String(resp.body))
        @test !any(r -> r._id == 1, parsed.results)
    end
end
