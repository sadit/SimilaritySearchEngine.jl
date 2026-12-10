using Test
using SimilaritySearchClient
using SimilaritySearchClient: response_error, wire_item, _stored_item, ERROR_KINDS
using SparseArrays
using JSON

# These tests need no server. The tests against a running server are in the server's suite
# (server/test/api/test_17_julia_client.jl), which can start one; this package cannot depend on
# the server, not even for its tests, because its users install it without the server.

body(x) = Vector{UInt8}(JSON.json(x))

@testset "SimilaritySearchClient.jl" begin
    @testset "an error response becomes the type its kind names" begin
        e = response_error(404, body(Dict("error" => "no 'nortee'; closest: norte", "kind" => "UnknownPartition")))
        @test e isa UnknownPartition && e isa NotFound && e isa EngineError
        @test e.status == 404 && e.msg == "no 'nortee'; closest: norte"
        @test response_error(409, body(Dict("error" => "x", "kind" => "NotTrained"))) isa NotTrained
        @test response_error(400, body(Dict("error" => "x", "kind" => "WrongDimension"))) isa WrongDimension
        @test response_error(500, body(Dict("error" => "x", "kind" => "CorruptedStorage"))) isa StorageFailure
        for (kind, T) in ERROR_KINDS
            @test response_error(400, body(Dict("error" => "x", "kind" => kind))) isa T
        end
    end

    @testset "without a known kind, the status selects the category" begin
        @test response_error(400, body(Dict("error" => "bad"))) isa RequestRejected
        @test response_error(400, body(Dict("error" => "bad", "kind" => "InvalidRequest"))) isa RequestRejected
        # The server has no authentication: a 401 or a 403 comes from something in front of it.
        @test response_error(401, body(Dict("error" => "a valid token is required"))) isa UnexpectedResponse
        @test response_error(403, body(Dict("error" => "no"))) isa UnexpectedResponse
        @test !any(n -> n in names(SimilaritySearchClient), (:AccessDenied, :Unauthenticated, :Forbidden, :NoIndex))
        @test response_error(404, body(Dict("error" => "dataset_not_found"))) isa ResourceNotFound
        @test response_error(409, body(Dict("error" => "busy"))) isa StateConflict
        @test response_error(500, body(Dict("error" => "boom"))) isa ServerFailure
        e = response_error(502, Vector{UInt8}("<html>Bad Gateway</html>"))
        @test e isa UnexpectedResponse && e.msg == "<html>Bad Gateway</html>"
        @test !(e isa EngineError) && e isa RemoteError
        @test sprint(showerror, response_error(404, body(Dict("error" => "dataset_not_found")))) ==
              "ResourceNotFound (HTTP 404): dataset_not_found"
    end

    @testset "items are sent in the shape of the append route" begin
        d = wire_item(DenseItem([1, 2, 3]; doc_id=7, keywords=[:a, "year=2020"]))
        @test d["vector"] == Float32[1, 2, 3] && d["doc_id"] == "7" && d["keywords"] == ["a", "year=2020"]
        @test sort!(collect(keys(d))) == ["doc_id", "keywords", "vector"]
        @test fieldnames(DenseItem) == (:vector, :doc_id, :keywords)
        @test fieldnames(TextItem) == (:text, :doc_id, :keywords)
        @test fieldnames(SparseItem) == (:vector, :doc_id, :keywords)
        @test !haskey(wire_item(TextItem("hola")), "doc_id")
        @test wire_item(TextItem("hola"))["text"] == "hola"
        s = wire_item(SparseItem(sparsevec([2, 5], [1.0, 0.5], 9)))
        @test s["indices"] == Int32[2, 5] && s["values"] == Float32[1.0, 0.5] && s["dimension"] == 9
    end

    @testset "a fetched item has the fields of the engine's StoredItem" begin
        parsed(x) = JSON.parse(JSON.json(x))
        @test fieldnames(StoredItem) == (:_id, :doc_id, :keywords, :payload)
        @test fieldtype(StoredItem, :payload) == Union{Vector{Float32},SparseVector{Float32,Int32},Nothing}
        it = _stored_item(parsed(Dict("_id" => 3, "doc_id" => "d3", "keywords" => ["lang=es"], "vector" => [1, 2.5])))
        @test it._id === Int32(3) && it.doc_id == "d3" && it.keywords == ["lang=es"]
        @test it.payload isa Vector{Float32} && it.payload == Float32[1, 2.5]
        # An item of a text dataset arrives without a payload: the dataset keeps no text.
        text = _stored_item(parsed(Dict("_id" => 1, "doc_id" => nothing, "keywords" => ["lang=es"])))
        @test text.payload === nothing && text.doc_id === nothing && text.keywords == ["lang=es"]
        sp = _stored_item(parsed(Dict("_id" => 2, "doc_id" => "s", "keywords" => [], "indices" => [2, 5],
                                      "values" => [1.0, 0.5], "dimension" => 9)))
        @test sp.payload isa SparseVector{Float32,Int32} && sp.payload == sparsevec([2, 5], Float32[1.0, 0.5], 9)
        # A dataset that does not keep the payload sends the record alone.
        none = _stored_item(parsed(Dict("_id" => 4, "doc_id" => "q", "keywords" => ["a"])))
        @test none.payload === nothing && none.doc_id == "q" && none.keywords == ["a"]
    end

    @testset "options are checked before a request is sent" begin
        # Nothing listens on this port: each call must fail before it connects.
        h = RemoteProject(Connection("http://127.0.0.1:1"), "x")
        @test_throws ArgumentError search(h, [1.0, 2.0]; filter=r -> true)
        @test_throws ArgumentError ftsearch(h, "x"; filter=r -> true)
        @test_throws ArgumentError exists(h, ["a,b"])
        @test_throws ArgumentError hybrid_search(h, RemoteProject(Connection("http://127.0.0.1:2"), "y"); text="x")
    end

    @testset "a failed job names the category of its exit code" begin
        exit_category = SimilaritySearchClient.exit_category
        @test exit_category(2) === InvalidRequest && exit_category(4) === NotFound
        @test exit_category(5) === ConflictingState && exit_category(70) === StorageFailure
        @test exit_category(1) === nothing && exit_category(nothing) === nothing
        e = JobFailed("j1", "fft", 2, InvalidRequest, "job process exited with status 2")
        @test e isa RemoteError
        @test sprint(showerror, e) == "JobFailed: fft job j1: job process exited with status 2 (InvalidRequest)"
        @test occursin("still on the server", sprint(showerror, JobTimeout("j2", 5.0)))
        @test FFTResult === CenterSelectionResult
    end

    @testset "a follower is addressed under its leader" begin
        h = RemoteProject(Connection("http://127.0.0.1:1"), "repos")
        f = RemoteFollower(h, "by_repo")
        follower_path = SimilaritySearchClient.follower_path
        @test follower_path(f) == "/api/v1/datasets/repos/followers/by_repo"
        # `name=value` is one path segment, escaped.
        @test follower_path(RemoteFollowerView(f, "unicach méx"), "/search") ==
              "/api/v1/datasets/repos/followers/by_repo%3Dunicach%20m%C3%A9x/search"
        # A canonical name of another leader fails before a request is sent.
        @test_throws ArgumentError open_follower(h, "other/by_repo")
        @test close_follower!(f) === nothing
        @test sprint(show, RemoteFollowerView(f, "x")) == "RemoteFollowerView(\"http://127.0.0.1:1\", \"repos/by_repo=x\")"
    end

    @testset "a connection holds the url, and no credentials" begin
        c = Connection("http://host:8080/")
        @test c.url == "http://host:8080"
        @test c.headers == ["Content-Type" => "application/json"]
        @test_throws MethodError Connection("http://host:8080"; token="abc")
        @test close_project!(RemoteProject(c, "x")) === nothing
        @test index!(RemoteProject(c, "x")) === nothing
    end
end
