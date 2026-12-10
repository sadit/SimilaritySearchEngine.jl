# The seam between this package and the engine, tested without starting anything: no HTTP
# server, no subprocess, no dataset on disk. These are the functions that translate between
# the wire's vocabulary and the engine's, and they are what an engine-side change breaks
# first -- which is why they run on every change while the end-to-end suites do not.

using SimilaritySearchEngine
import SimilaritySearchEngine as SSE
using SimilaritySearchServer.Server: parse_index_kind, parse_distance, dataset_spec,
                                     engine_error_response, _typed_item, AppState, _route,
                                     json_response, check_fields, read_body, read_query, wire_stored_item,
                                     _filter_predicate, query_slot_count, _with_query_slot,
                                     inprocess_batch_cap
using SimilaritySearchServer: cli_exit_code, wire_kind
import SimilaritySearchServer.Executors as Executors
import SimilaritySearchServer.Telemetry as Telemetry
import SimilaritySearchServer.Server as Server
using SimilaritySearchServer: resolve_batch_threads_pct
using HTTP
using JSON

@testset "the wire's index kinds map onto project specs" begin
    @test parse_index_kind("searchgraph") === :dense
    @test parse_index_kind("parallel_exhaustive_search") === :dense
    @test parse_index_kind("invfile") === :text
    @test parse_index_kind("sparse_invfile") === :sparse
    # An unknown name is an invalid request, not an opaque failure: the handler turns this
    # very type into a 400.
    @test_throws SSE.UnknownBackend parse_index_kind("nope")
    @test_throws SSE.UnknownBackend dataset_spec("nope", nothing, nothing, nothing)

    @test dataset_spec("searchgraph", nothing, nothing, nothing) == DenseVectors(Dist.SqL2(); index=Graph())
    @test dataset_spec("exhaustive_search", "cosine", nothing, nothing) == DenseVectors(Dist.Cosine(); index=Exhaustive())
    @test dataset_spec("parallel_exhaustive_search", "L2", nothing, nothing) ==
          DenseVectors(Dist.SqL2(); index=Exhaustive(parallel=true))
    @test dataset_spec("sparse_invfile", nothing, 64, nothing) == SparseVectors(64, Dist.NormCosine())
    # A text dataset is fitted from its own corpus: the HTTP API cannot send a profile.
    bm25 = dataset_spec("bm25_invfile", "L2", nothing, nothing)
    @test bm25 isa TextDocuments{BM25} && bm25.model isa FitFromCorpus
    weighted = dataset_spec("invfile", "normcosine", nothing, nothing)
    @test weighted.index == VectorSpace(distance=Dist.NormCosine())

    # `dimension` belongs to a sparse dataset, and a sparse dataset needs it.
    @test_throws SSE.InvalidOption dataset_spec("sparse_invfile", nothing, nothing, nothing)
    @test_throws SSE.InvalidOption dataset_spec("searchgraph", nothing, 16, nothing)
end

@testset "the storage of a dense dataset on the wire (CHANGELOG.md §5.14)" begin
    S = SimilaritySearchServer.Server
    spec(storage; kind="exhaustive_search", distance="normcosine") = dataset_spec(kind, distance, nothing, storage)
    @test spec(nothing).storage == Float32Vectors()
    @test spec(Dict("kind" => "float32")).storage == Float32Vectors()
    # A field that is absent takes the default of the engine's constructor.
    @test spec(Dict("kind" => "quantized")).storage == Quantized()
    @test spec(Dict("kind" => "quantized", "bits" => 4, "rotation" => "qr", "keep_vectors" => true)).storage ==
          Quantized(SQ(4); rotation=QRRotation(), keep_vectors=true)
    @test spec(Dict("kind" => "quantized", "range" => "per_vector", "samplesize" => 100)).storage ==
          Quantized(SQ(8; range=PerVectorRange(samplesize=100)))
    @test spec(Dict("kind" => "quantized", "minmax" => [-1, 1])).storage == Quantized(SQ(8; range=GlobalRange(minmax=(-1, 1))))
    @test spec(Dict("kind" => "sketched")).storage == Sketched()
    sk = Dict("kind" => "sketched", "hyperplanes" => 128, "bits" => 1, "rerank" => 4, "keep_vectors" => true,
              "center" => true, "samplesize" => 1000, "hsel" => 4096, "henc" => 512, "entquantile" => 0.75,
              "anchorpolicy" => "extremal")
    @test spec(sk).storage == Sketched(128; bits=1, rerank=4, keep_vectors=true, center=true, samplesize=1000,
                                       hsel=4096, henc=512, entquantile=0.75, anchorpolicy=:extremal)
    # The wire form reads back to the same storage, with every field.
    for st in (Float32Vectors(), Quantized(SQ(2; range=GlobalRange(minmax=(-2, 2))); rotation=HadamardRotation()),
               Quantized(SQ(4; range=PerVectorRange())), spec(sk).storage)
        d = S.storage_dict(st)
        @test S.parse_storage(JSON.parse(JSON.json(d); dicttype=Dict{String,Any})) == st
    end
    @test S.storage_dict(Sketched())["hsel"] == 16 * 256
    # Refused with InvalidOption, which the handler answers with a 400.
    for bad in (Dict("bits" => 8), Dict("kind" => "pq"), "quantized", Dict("kind" => "quantized", "rotation" => "pca"),
                Dict("kind" => "quantized", "bits" => "8"), Dict("kind" => "quantized", "bits" => 3),
                Dict("kind" => "quantized", "keep_vectors" => 1), Dict("kind" => "quantized", "hyperplanes" => 64),
                Dict("kind" => "quantized", "range" => "per_vector", "minmax" => [0, 1]),
                Dict("kind" => "quantized", "minmax" => [1]), Dict("kind" => "float32", "bits" => 8),
                Dict("kind" => "sketched", "hyperplanes" => 100), Dict("kind" => "sketched", "rerank" => 2),
                Dict("kind" => "sketched", "anchorpolicy" => "central"), Dict("kind" => "sketched", "bits" => true))
        @test_throws SSE.InvalidOption spec(bad)
    end
    # Only a dense dataset has a storage, and each storage checks its distance.
    @test_throws SSE.InvalidOption spec(Dict("kind" => "quantized"); kind="bm25_invfile")
    @test_throws SSE.InvalidOption spec(Dict("kind" => "float32"); kind="invfile")
    @test_throws SSE.InvalidOption spec(Dict("kind" => "quantized"); distance="angle")
    # An unknown distance is an invalid request, not an error of the server.
    @test_throws SSE.InvalidOption dataset_spec("exhaustive_search", "jaccard", nothing, nothing)
    @test_throws SSE.InvalidOption dataset_spec("exhaustive_search", "NormalizedCosine", nothing, nothing)
end

@testset "engine errors become status codes by category, not by message" begin
    cases = [
        (SSE.ProfileNotInstalled("es", "no profile"), 404),
        (SSE.PendingBacklog(:allknn, 10, 4, "staged backlog"), 409),
        (SSE.NothingStaged("nothing staged"), 409),
        (SSE.PayloadMismatch("wrong item"), 400),
        (SSE.InvalidOption(:dimension, "needs a dimension"), 400),
        (SSE.WrongDimension(8, 4, "wrong dimension"), 400),
        (SSE.CorruptedStorage("unreadable"), 500),
    ]
    for (err, status) in cases
        resp = engine_error_response(err)
        @test resp.status == status
        body = JSON.parse(String(resp.body); dicttype=Dict{String,Any})
        # The concrete type travels too, for a client that wants to branch without parsing prose
        @test body["kind"] == string(nameof(typeof(err)))
        @test !isempty(body["error"])
    end
end

@testset "engine errors become exit codes by the same categories" begin
    @test cli_exit_code(SSE.ProfileNotInstalled("es", "x")) == 4
    @test cli_exit_code(SSE.PendingBacklog(:fft, 3, 1, "x")) == 5
    @test cli_exit_code(SSE.NotTrained("x")) == 5
    @test cli_exit_code(SSE.PayloadMismatch("x")) == 2
    @test cli_exit_code(SSE.UnsupportedOperation(:calibrate!, "x")) == 2
    @test cli_exit_code(SSE.CorruptedStorage("x")) == 70
end

@testset "rebuild is refused for a dataset that does not keep what it indexed" begin
    refusal = SimilaritySearchServer._rebuild_refusal
    text = refusal("t", SSE.TextDocuments(SSE.FitFromCorpus(SSE.TextConfig())))
    @test text isa SSE.UnsupportedOperation && text.operation === :rebuild && cli_exit_code(text) == 2
    @test occursin("`build`", text.msg) && engine_error_response(text).status == 400
    codes = refusal("q", SSE.DenseVectors(SSE.Dist.SqL2(); storage=SSE.Quantized(SSE.SQ(8))))
    @test codes isa SSE.UnsupportedOperation && occursin("keep_vectors=false", codes.msg)
    @test refusal("k", SSE.DenseVectors(SSE.Dist.SqL2(); storage=SSE.Quantized(SSE.SQ(8); keep_vectors=true))) === nothing
    @test refusal("d", SSE.DenseVectors()) === nothing
    @test refusal("s", SSE.SparseVectors(8, SSE.Dist.NormCosine())) === nothing
end

@testset "a wire item becomes the engine's own item type" begin
    # An item is its `doc_id`, its `keywords` and what is indexed.
    dense = _typed_item(:dense, Dict{String, Any}("vector" => [1.0, 2.0], "doc_id" => "d1", "keywords" => ["a", "year=2020"]))
    @test dense isa DenseItem
    @test dense.doc_id == "d1"
    @test dense.keywords == ["a", "year=2020"]
    @test fieldnames(DenseItem) == (:vector, :doc_id, :keywords)

    text = _typed_item(:text, Dict{String, Any}("text" => "hola", "keywords" => ["lang=es"]))
    @test text isa TextItem
    @test text.keywords == ["lang=es"]
    @test text.doc_id === nothing

    sparse = _typed_item(:sparse, Dict{String, Any}("indices" => [1, 5], "values" => [0.5, 0.25], "dimension" => 8))
    @test sparse isa SparseItem && length(sparse.vector) == 8

    thrown(f) = try f(); nothing catch e; e end
    # An item takes the payload fields of its kind of dataset only. The payload field of another
    # kind is refused by name, and the message says what the dataset indexes.
    both = Dict{String, Any}("doc_id" => "d2", "keywords" => String[], "text" => "hola", "vector" => [1.0, 2.0])
    for (kind, field) in ((:dense, "text"), (:text, "vector"), (:sparse, "text"))
        e = thrown(() -> _typed_item(kind, both))
        @test e isa SSE.InvalidOption && e.option === Symbol(field)
        @test occursin("an item of a $kind dataset has no field '$field'", e.msg) && occursin("this dataset indexes", e.msg)
    end
    e = thrown(() -> _typed_item(:dense, Dict{String, Any}("vector" => [1.0], "dimension" => 1)))
    @test e isa SSE.InvalidOption && e.option === :dimension
    @test Server.item_fields(:dense) == ("doc_id", "keywords", "vector")
    @test Server.item_fields(:text) == ("doc_id", "keywords", "text")
    @test Server.item_fields(:sparse) == ("doc_id", "keywords", "indices", "values", "dimension")
    # No field of an item is ignored: a field that an item does not have is refused by name.
    for field in ("year", "_id", "word_count", "payload")
        e = thrown(() -> _typed_item(:text, Dict{String, Any}("text" => "hola", field => 1)))
        @test e isa SSE.InvalidOption && e.option === Symbol(field) && occursin("an item has no field '$field'", e.msg)
        @test occursin("\"$field=value\"", e.msg)
    end
    # The fields that 0.3.0 removed say what replaces them (CHANGELOG.md §5.18).
    for (field, value) in (("meta", Dict("lang" => "es")), ("refs", ["d2"]), ("ref", String[]), ("schema_version", 1))
        e = thrown(() -> _typed_item(:text, Dict{String, Any}("text" => "hola", field => value)))
        @test e isa SSE.InvalidOption && e.option === Symbol(field) && occursin("'$field' was removed in version 0.3.0", e.msg)
    end
    # An item without what its dataset indexes is refused, not skipped.
    for (kind, item) in ((:dense, Dict("keywords" => ["a"])), (:text, Dict("doc_id" => "d1")),
                         (:sparse, Dict("indices" => [1])), (:dense, Dict("doc_id" => "d1")))
        e = thrown(() -> _typed_item(kind, Dict{String, Any}(item)))
        @test e isa SSE.InvalidOption && e.option === :item && occursin("an item of a $kind dataset needs", e.msg)
    end
    @test_throws SSE.InvalidOption _typed_item(:text, Dict{String, Any}("text" => "hola", "keywords" => "lang=es"))
    @test_throws SSE.InvalidOption _typed_item(:text, Dict{String, Any}("text" => "hola", "keywords" => ["a", 1]))
    @test_throws SSE.InvalidOption _typed_item(:text, Dict{String, Any}("text" => ["hola"]))
end

@testset "a stored item crosses the wire in the shape of an appended item" begin
    d = wire_stored_item(SSE.StoredItem(Int32(3), "d3", ["lang=es"], Float32[1, 2]))
    @test d == Dict{String,Any}("_id" => 3, "doc_id" => "d3", "keywords" => ["lang=es"], "vector" => Float32[1, 2])
    # Without `_id`, which the engine assigns, a fetched item is an item of `append`.
    @test _typed_item(:dense, delete!(copy(d), "_id")).vector == Float32[1, 2]
    @test_throws SSE.InvalidOption _typed_item(:dense, d)
    sp = wire_stored_item(SSE.StoredItem(Int32(2), "s", String[], SSE.SparseArrays.sparsevec(Int32[2, 5], Float32[1, 0.5], 9)))
    @test sp["indices"] == [2, 5] && sp["values"] == Float32[1, 0.5] && sp["dimension"] == 9
    @test _typed_item(:sparse, delete!(copy(sp), "_id")).vector == SSE.SparseArrays.sparsevec(Int32[2, 5], Float32[1, 0.5], 9)
    # A project that does not keep the payload returns the record alone: a text project, which
    # keeps the index of a text and not the text, and a quantized one without `keep_vectors`.
    none = wire_stored_item(SSE.StoredItem(Int32(4), nothing, ["lang=es"], nothing))
    @test none == Dict{String,Any}("_id" => 4, "doc_id" => nothing, "keywords" => ["lang=es"])
end

@testset "no field of a request is ignored" begin
    answer(resp) = (resp.status, JSON.parse(String(copy(resp.body))))
    @test check_fields(Dict{String,Any}("k" => 3, "vector" => [1]), "a search", "vector", "k") === nothing
    status, body = answer(check_fields(Dict{String,Any}("k" => 3, "kk" => 4), "a search", "vector", "k"))
    @test status == 400 && body.kind == "InvalidOption" && body.error == "a search has no field 'kk'; it takes vector, k"
    # A field that 0.3.0 removed says what replaces it.
    for field in ("meta_schema", "partition_by", "partition_graph_min", "partition")
        status, body = answer(check_fields(Dict{String,Any}(field => "x"), "a dataset", "id";
                                           removed=("meta_schema", "partition_by", "partition_graph_min", "partition")))
        @test status == 400 && body.kind == "InvalidOption"
        @test occursin("'$field' was removed in version 0.3.0", body.error)
    end
    # The first unknown field in alphabetical order is the one named.
    status, body = answer(check_fields(Dict{String,Any}("z" => 1, "b" => 2), "a fetch", "ids"))
    @test occursin("no field 'b'", body.error)

    post(body) = HTTP.Request("POST", "/api/v1/x", [], body)
    @test read_body(post(""), "a reload", "max_k") == Dict{String,Any}()
    @test read_body(post("{\"max_k\": 5}"), "a reload", "max_k") == Dict{String,Any}("max_k" => 5)
    status, body = answer(read_body(post("{\"max\": 5}"), "a reload", "max_k"))
    @test status == 400 && occursin("a reload has no field 'max'", body.error)
    # A route that reads no body refuses a body with a field.
    status, body = answer(read_body(post("{\"force\": true}"), "an unload"))
    @test status == 400 && body.error == "an unload has no field 'force'; it takes no field"
    @test read_body(post("{}"), "an unload") == Dict{String,Any}()
    # A body that is not a JSON object.
    for bad in ("[1, 2]", "{not json", "7")
        status, body = answer(read_body(post(bad), "a search", "k"))
        @test status == 400 && body.kind == "InvalidOption"
    end
    get_(target) = HTTP.Request("GET", target, [], "")
    @test read_query(get_("/api/v1/datasets?offset=2&limit=5"), "the list of datasets", "offset", "limit") ==
          Dict("offset" => "2", "limit" => "5")
    status, body = answer(read_query(get_("/api/v1/datasets?ofset=2"), "the list of datasets", "offset", "limit"))
    @test status == 400 && occursin("has no query parameter 'ofset'", body.error)
    status, body = answer(read_query(get_("/api/v1/datasets/d/vocab?scan=true"), "the vocabulary report"; removed=("scan", "sample")))
    @test status == 400 && occursin("'scan' was removed in version 0.3.0", body.error)
end


# ---------------------------------------------------------------------------------------
# The server has no authentication (CHANGELOG.md §5.18): no tokens, no permissions, and every route
# answers whoever reaches the port.
# ---------------------------------------------------------------------------------------

@testset "a request body is parsed as JSON, never opened as a path" begin
    # JSON3, which the server used before, asked `isfile` of a `String` shorter than 255 bytes
    # and parsed the file when one existed. `JSON.parse` never reads a file, and this test keeps
    # that property verified. A body that names a JSON file in the working directory would then
    # be answered with that file's contents: here, a dataset created from a file.
    workdir = mktempdir()
    app = AppState(workdir, nothing, nothing, Dict{String, SSE.EmbeddedEngine}(), ReentrantLock())
    cd(mktempdir()) do
        write("req.json", JSON.json(Dict("dataset" => "corpus_es", "id" => "from_file",
                                           "index_type" => "searchgraph")))
        req = HTTP.Request("POST", "/api/v1/datasets", [], "req.json")
        # A body that is not JSON is an invalid request, and no dataset is created.
        resp = Server.handle_create_dataset(req, app)
        @test resp.status == 400 && JSON.parse(String(copy(resp.body))).kind == "InvalidOption"
        @test !isdir(joinpath(workdir, "datasets", "from_file"))
    end
end

@testset "every /api/v1 route runs through _route, and none asks for a token" begin
    # `_route` runs the handler in the newest world, so that a route sees the methods of a plugin
    # loaded after the server started. A route registered without it would not.
    src = read(joinpath(@__DIR__, "..", "src", "server.jl"), String)
    routes = [m.match for m in eachmatch(r"@(get|post|delete|put) \"[^\"]+\"[^\n]*", src)]
    api = filter(r -> occursin("\"/api/v1", r), routes)
    open_routes = filter(r -> !occursin("\"/api/v1", r), routes)

    @test length(api) == 38
    @test all(r -> occursin("_route(", r), api)
    @test _route(() -> :ran) === :ran
    @test sort([match(r"\"([^\"]+)\"", r).captures[1] for r in open_routes]) ==
          ["/healthz", "/metrics", "/readyz"]
    # The server has no tokens: no route of them, no module, and no state of them.
    @test !any(r -> occursin("tokens", r), api)
    @test !isdefined(SimilaritySearchServer, :Tokens)
    @test !(:token_mgr in fieldnames(AppState)) && !(:auth_enabled in fieldnames(AppState))
    @test !isfile(joinpath(@__DIR__, "..", "src", "tokens.jl"))
end

@testset "serve warns when it listens outside the loopback interface" begin
    loopback = SimilaritySearchServer.is_loopback_host
    @test all(loopback, ("127.0.0.1", "127.8.9.10", "localhost", "LOCALHOST", "::1", "[::1]"))
    @test !any(loopback, ("0.0.0.0", "192.168.1.20", "10.0.0.5", "::", "example.org", "1127.0.0.1", ""))
    # The warning itself: one record, which says that every route is open on that address.
    warn = SimilaritySearchServer.warn_open_host
    @test @test_logs((:warn, r"no authentication.*0\.0\.0\.0.*every route is open to whoever can reach 0\.0\.0\.0:8080"),
                     warn("0.0.0.0", 8080))
    @test @test_logs(warn("127.0.0.1", 8080)) == false
end


# ---------------------------------------------------------------------------------------
# The thread budget of job execution (CHANGELOG.md §2). Arithmetic and a command, no processes.
# ---------------------------------------------------------------------------------------

@testset "the reserved share becomes processes and threads" begin
    # The product never exceeds the share, and a few jobs with several threads each is
    # preferred over many jobs with one: the work inside a job is parallel already.
    @test Executors.job_thread_budget(64, 20) == (4, 3)    # 12 threads of the 12.8 reserved
    @test Executors.job_thread_budget(32, 50) == (4, 4)
    @test Executors.job_thread_budget(16, 25) == (4, 1)
    @test Executors.job_thread_budget(8, 20) == (1, 1)

    # Degenerate shares still execute jobs, one at a time on one thread
    @test Executors.job_thread_budget(1, 20) == (1, 1)
    @test Executors.job_thread_budget(64, 0) == (1, 1)
    @test Executors.job_thread_budget(0, 20) == (1, 1)

    # The whole machine, for a server that is only a job runner
    @test Executors.job_thread_budget(64, 100) == (4, 16)

    for (n, pct) in ((64, 20), (32, 50), (12, 33), (7, 20), (1, 100))
        c, t = Executors.job_thread_budget(n, pct)
        @test c * t <= max(1, floor(Int, n * pct / 100)) || (c, t) == (1, 1)
    end
end

@testset "a job carries its thread budget in the environment" begin
    # `Base.julia_cmd()` does not propagate `--threads`, so a job would otherwise run on one
    # thread whatever the server was given.
    cmd = Executors._job_command(["describe", "--dataset", "x"], 3)
    @test any(e -> e == "JULIA_NUM_THREADS=3", cmd.env)
    @test occursin("similarity-search.jl", join(cmd.exec, " "))
    @test Executors._job_command(String[], 0).env |> env -> any(e -> e == "JULIA_NUM_THREADS=1", env)
end

@testset "the reserved share is read from the configuration" begin
    @test resolve_batch_threads_pct(Dict("batch_threads_pct" => 20)) == 20
    @test resolve_batch_threads_pct(Dict("query_threads_pct" => 80)) == 20
    @test resolve_batch_threads_pct(Dict("query_threads_pct" => 90)) == 10
    # Stated twice and inconsistently: the batch share applies
    @test resolve_batch_threads_pct(Dict("query_threads_pct" => 50, "batch_threads_pct" => 20)) == 20
    # Absent, out of range, or not a number: the default of the generated file
    @test resolve_batch_threads_pct(Dict{String, Any}()) == 20
    @test resolve_batch_threads_pct(Dict("batch_threads_pct" => 150)) == 20
    @test resolve_batch_threads_pct(Dict("batch_threads_pct" => "half")) == 20
end


# ---------------------------------------------------------------------------------------
# The counters of /metrics (CHANGELOG.md §5.8), without a server: they are an aggregate of the
# same values that go into the operation log.
# ---------------------------------------------------------------------------------------

@testset "request counters accumulate what the operation log records" begin
    reg = Telemetry.MetricsRegistry()
    Telemetry.record_metric!(reg, "ds", "search", 0.004; distance_evaluations=120)
    Telemetry.record_metric!(reg, "ds", "search", 0.9; distance_evaluations=300)
    Telemetry.record_metric!(reg, "ds", "append", 0.2; items_inserted=5)
    Telemetry.record_metric!(reg, "other", "search", 0.002)

    @test reg.requests[("ds", "search")] == 2
    @test reg.requests[("ds", "append")] == 1
    @test reg.evaluations["ds"] == 420
    @test reg.items_inserted["ds"] == 5
    @test reg.duration_sum[("ds", "search")] ≈ 0.904
    # A dataset that only served searches reports no inserted items rather than zero
    @test !haskey(reg.items_inserted, "other")
    # A search with no distance computations (an empty index) adds no counter entry
    @test !haskey(reg.evaluations, "other")

    # Histogram buckets are cumulative: each one counts every request at most that slow
    buckets = reg.duration_buckets[("ds", "search")]
    @test buckets == [0, 1, 1, 1, 1, 1, 2, 2]
    @test issorted(buckets)

    # No registry, no record: the command lines log operations without reporting metrics
    @test Telemetry.record_metric!(nothing, "ds", "search", 1.0) === nothing
end

@testset "the counters render as a Prometheus exposition" begin
    reg = Telemetry.MetricsRegistry()
    Telemetry.record_metric!(reg, "ds", "search", 0.004; distance_evaluations=120)
    text = join(Telemetry.prometheus_lines(reg), "\n")

    @test occursin("# TYPE simsearch_requests_total counter", text)
    @test occursin("simsearch_requests_total{dataset=\"ds\",operation=\"search\"} 1", text)
    @test occursin("simsearch_distance_evaluations_total{dataset=\"ds\"} 120", text)
    @test occursin("# TYPE simsearch_request_duration_seconds histogram", text)
    @test occursin("simsearch_request_duration_seconds_count{dataset=\"ds\",operation=\"search\"} 1", text)
    @test occursin("le=\"+Inf\"", text)
    # A restart is visible to a collector, which is what a counter that starts at zero needs
    @test occursin("simsearch_process_start_time_seconds", text)

    # Every sample line carries a metric name and a value, and no line is left half-formatted
    for line in Telemetry.prometheus_lines(reg)
        startswith(line, "#") && continue
        @test occursin(r"^simsearch_[a-z_]+(\{[^}]*\})? -?[0-9.e+]+$", line)
    end

    # A dataset id with a quote in it cannot break the exposition
    reg2 = Telemetry.MetricsRegistry()
    Telemetry.record_metric!(reg2, "we\"ird", "search", 0.1)
    @test occursin("dataset=\"we\\\"ird\"", join(Telemetry.prometheus_lines(reg2), "\n"))

    # Nothing recorded: the declarations stand and there are no samples
    empty_text = join(Telemetry.prometheus_lines(Telemetry.MetricsRegistry()), "\n")
    @test occursin("# TYPE simsearch_requests_total counter", empty_text)
    @test !occursin("simsearch_requests_total{", empty_text)
end


# ---------------------------------------------------------------------------------------
# The filter of a request (CHANGELOG.md §5.4, CHANGELOG.md §5.18): a JSON object over the fields of a
# record, as the function `record -> Bool` that the engine takes.
# ---------------------------------------------------------------------------------------

@testset "a filter of a request compares the fields of a record" begin
    record = SSE.Schema.MetadataRecord(Int32(7), "d7", ["lang=es", "year=2020"])
    @test _filter_predicate(nothing) === nothing
    @test _filter_predicate(Dict("doc_id" => "d7"))(record)
    @test !_filter_predicate(Dict("doc_id" => Dict("neq" => "d7")))(record)
    @test _filter_predicate(Dict("_id" => Dict("gte" => 5, "lt" => 8)))(record)
    @test _filter_predicate(Dict("keywords" => "lang=es"))(record)
    @test _filter_predicate(Dict("keywords" => ["lang=es", "year=2020"]))(record)
    @test !_filter_predicate(Dict("keywords" => ["lang=es", "year=2021"]))(record)
    @test _filter_predicate(Dict("keywords" => Dict("any" => ["lang=en", "lang=es"])))(record)
    @test !_filter_predicate(Dict("keywords" => Dict("all" => ["lang=en", "lang=es"])))(record)
    @test _filter_predicate(Dict("keywords" => Dict("all" => ["lang=es"]), "doc_id" => Dict("in" => ["d7", "d8"])))(record)

    # A record has no other field, so a condition on one is an invalid request, not an empty result.
    e = try _filter_predicate(Dict("year" => Dict("gte" => 2020))) catch e; e end
    @test e isa SSE.InvalidOption && e.option === :filter && occursin("\"year\"", e.msg)
    @test_throws SSE.InvalidOption _filter_predicate("lang=es")
    # A comparison that the engine does not read, and a value that it cannot compare, are
    # invalid requests too: the first one would match every item, and the second one would
    # raise a `MethodError` inside the search.
    for bad in (Dict("_id" => Dict("ge" => 5)), Dict("_id" => "7"), Dict("_id" => Dict("gte" => "7")),
                Dict("_id" => true), Dict("doc_id" => 7), Dict("doc_id" => Dict("in" => "d7")),
                Dict("doc_id" => Dict("in" => ["d7", 8])), Dict("keywords" => 7), Dict("keywords" => ["a", 1]),
                Dict("keywords" => Dict("all" => "a")), Dict("keywords" => Dict("none" => ["a"])))
        @test_throws SSE.InvalidOption _filter_predicate(bad)
    end
    @test _filter_predicate(Dict("doc_id" => Dict("gte" => "d5", "nin" => ["d9"])))(record)
    @test !_filter_predicate(Dict{String,Any}("keywords" => Dict{String,Any}("all" => Any[], "any" => Any[])))(record)
    @test engine_error_response(e).status == 400
end


# ---------------------------------------------------------------------------------------
# The bound on concurrent searches (CHANGELOG.md §2). No server: the bound is a semaphore and a
# derivation, and both can be exercised directly.
# ---------------------------------------------------------------------------------------

@testset "how many searches run at once" begin
    # Derived from the split: the threads that job execution did not reserve
    @test query_slot_count(64, 20, 0) == 52
    @test query_slot_count(8, 25, 0) == 6
    @test query_slot_count(1, 20, 0) == 1
    # A share that would leave nothing still answers, one search at a time
    @test query_slot_count(2, 100, 0) == 1
    @test query_slot_count(0, 20, 0) == 1
    # A configured value is used as given, whatever the split says
    @test query_slot_count(64, 20, 4) == 4
    @test query_slot_count(2, 20, 100) == 100
end

@testset "in-process batch work is capped at the reserved share" begin
    # `@BATCHES` dispatches one task per batch, so a cap below the thread count leaves the
    # remaining threads for queries. In a job this is not needed: that subprocess starts with
    # JULIA_NUM_THREADS already set to its share.
    @test inprocess_batch_cap(64, 20) == 12
    @test inprocess_batch_cap(8, 25) == 2
    @test inprocess_batch_cap(64, 100) == 64
    # A share that rounds to nothing still indexes, one batch at a time
    @test inprocess_batch_cap(2, 20) == 1
    @test inprocess_batch_cap(64, 0) == 1
    @test inprocess_batch_cap(0, 20) == 1
end

@testset "a search waits for a slot instead of joining an unbounded crowd" begin
    workdir = mktempdir()
    app = AppState(workdir, nothing, nothing, Dict{String, SSE.EmbeddedEngine}(), ReentrantLock(), 3)

    running = Threads.Atomic{Int}(0)
    peak = Threads.Atomic{Int}(0)
    done = Threads.Atomic{Int}(0)
    @sync for _ in 1:24
        Threads.@spawn _with_query_slot(app) do
            n = Threads.atomic_add!(running, 1) + 1
            Threads.atomic_max!(peak, n)
            sleep(0.01)                      # long enough for the others to pile up
            Threads.atomic_sub!(running, 1)
            Threads.atomic_add!(done, 1)
        end
    end

    @test done[] == 24                        # every request ran: waiting, not refused
    @test peak[] <= 3                         # ... and never more than the bound at once
    @test app.queries_running[] == 0          # the gauges return to zero
    @test app.queries_waiting[] == 0
    # Every request asked for a slot, and the ones that waited are visible as time
    @test app.metrics.waits[] == 24
    @test app.metrics.wait_seconds[] > 0

    # A slot is released even when the body fails, or one failure would shrink the server
    @test_throws ErrorException _with_query_slot(() -> error("boom"), app)
    @test app.queries_running[] == 0
    @test _with_query_slot(() -> :ok, app) === :ok

    rm(workdir; recursive=true, force=true)
end

# The Julia client (julia/) raises a type of the same name for every `kind` the server sends.
# It cannot import the engine's types, so it declares its own, and this test is what keeps the
# two lists equal: a new engine error fails here until the client has it, in the same category.
import SimilaritySearchClient as Client

@testset "the Julia client has every engine error, in the same category" begin
    exported = (getfield(SSE.Errors, n) for n in names(SSE.Errors))
    engine_types = [T for T in exported if T isa DataType && T <: SSE.EngineError && !isabstracttype(T)]
    @test length(engine_types) >= 13
    for T in engine_types
        name = string(nameof(T))
        @test haskey(Client.ERROR_KINDS, name)
        haskey(Client.ERROR_KINDS, name) || continue
        engine_category = nameof(supertype(T))
        @test nameof(supertype(Client.ERROR_KINDS[name])) == engine_category
    end
    # And no other: an error that the engine removed, or one of the server's own, is not a `kind`.
    @test Set(keys(Client.ERROR_KINDS)) == Set(string(nameof(T)) for T in engine_types)
    @test !any(n -> isdefined(Client, n), (:NoIndex, :AccessDenied, :Unauthenticated, :Forbidden))
end


# The Node.js client (node/, CHANGELOG.md §5.17) declares the same classes in TypeScript. This test reads
# its source, so it needs no Node.js: each engine error is a class that extends its category, and
# it is in ERROR_KINDS, the map that selects the class of a response by its `kind`.
@testset "the Node.js client has every engine error, in the same category" begin
    source = read(joinpath(@__DIR__, "..", "node", "src", "errors.ts"), String)
    parents = Dict(m[1] => m[2] for m in eachmatch(r"export class (\w+) extends (\w+)", source))
    kinds_block = match(r"ERROR_KINDS[^{]*\{([^}]*)\}", source)
    @test kinds_block !== nothing
    kinds = kinds_block === nothing ? String[] : [m[1] for m in eachmatch(r"(\w+)", kinds_block[1])]
    exported = (getfield(SSE.Errors, n) for n in names(SSE.Errors))
    engine_types = [T for T in exported if T isa DataType && T <: SSE.EngineError && !isabstracttype(T)]
    @test length(engine_types) >= 13
    for T in engine_types
        name = string(nameof(T))
        @test get(parents, name, nothing) == string(nameof(supertype(T)))
        @test name in kinds
    end
    for category in ("InvalidRequest", "NotFound", "ConflictingState", "StorageFailure")
        @test get(parents, category, nothing) == "EngineError"
    end
    @test Set(kinds) == Set(keys(Client.ERROR_KINDS))
end

# The client's `FollowerStatus` has the fields of the engine's, in the same order.
@testset "the Julia client's follower status has the engine's fields" begin
    @test fieldnames(Client.FollowerStatus) == fieldnames(SSE.FollowerStatus)
end

# ---------------------------------------------------------------------------------------
# Followers on the wire (CHANGELOG.md §5.12): strings to the engine's spec, source and policy.
# ---------------------------------------------------------------------------------------

@testset "the wire's follower requests map onto the engine's specs" begin
    parse(d) = Server.parse_follower_request(Dict{String,Any}(d))
    p = parse(Dict("name" => "by_repo", "kind" => "partition", "source" => "keyword_field:repo", "disjoint" => false))
    @test p.name == "by_repo"
    @test p.spec == SSE.PartitionFollower(SSE.KeywordField("repo"); disjoint=false)
    @test p.policy == SSE.OnIndex()
    @test parse(Dict("name" => "g", "kind" => "partition", "source" => "doc_id")).spec == SSE.PartitionFollower(SSE.DocId())
    @test parse(Dict("name" => "f", "kind" => "keyword", "source" => "keyword_field:tags")).spec ==
          SSE.KeywordFollower(SSE.KeywordField("tags"))
    k = parse(Dict("name" => "kw", "kind" => "keyword", "source" => "keywords", "distance" => "dice", "policy" => "manual"))
    @test k.spec == SSE.KeywordFollower(SSE.Keywords(); distance=SSE.Dist.Sets.Dice())
    @test k.policy == SSE.Manual()
    @test parse(Dict("name" => "w", "kind" => "keyword", "source" => "keywords", "policy" => "on_index")).policy == SSE.OnIndex()
    @test parse(Dict("name" => "p", "kind" => "keyword", "source" => "keywords",
                     "policy" => Dict("periodic" => Dict("seconds" => 60)))).policy == SSE.Periodic(seconds=60)

    # Every mistake is a message, which the route answers with a 400.
    for bad in (Dict("kind" => "partition", "source" => "keywords"),
                Dict("name" => "x", "kind" => "tree", "source" => "keywords"),
                Dict("name" => "x", "kind" => "partition", "source" => "title"),
                Dict("name" => "x", "kind" => "partition", "source" => "keyword_field:"),
                Dict("name" => "x", "kind" => "partition", "source" => "keyword_field:a=b"),
                Dict("name" => "x", "kind" => "partition", "source" => "keywords", "distance" => "dice"),
                Dict("name" => "x", "kind" => "keyword", "source" => "keywords", "disjoint" => false),
                # Removed in 0.3.0 (CHANGELOG.md §5.18): the sources `refs` and `meta:<field>`, the
                # policy `on_write`, and `graph_min`.
                Dict("name" => "x", "kind" => "keyword", "source" => "refs"),
                Dict("name" => "x", "kind" => "partition", "source" => "meta:repo"),
                Dict("name" => "x", "kind" => "keyword", "source" => "keywords", "policy" => "on_write"),
                Dict("name" => "x", "kind" => "partition", "source" => "keywords", "graph_min" => 3),
                Dict("name" => "x", "kind" => "keyword", "source" => "keywords", "distance" => "l2"),
                Dict("name" => "x", "kind" => "partition", "source" => "keywords", "disjoint" => "no"),
                Dict("name" => "x", "kind" => "partition", "source" => "keywords", "policy" => "hourly"),
                Dict("name" => "x", "kind" => "partition", "source" => "keywords", "policy" => Dict("periodic" => Dict())),
                Dict("name" => "x", "kind" => "partition", "source" => "keywords", "color" => "red"))
        @test parse(bad) isa String
    end
end

# ---------------------------------------------------------------------------------------
# Plugins (CHANGELOG.md §5.13): loading `[plugins]`, and the wire names of a plugin.
# ---------------------------------------------------------------------------------------

@testset "a plugin of [plugins] is loaded once, set up and registered" begin
    file = joinpath(@__DIR__, "plugins", "sse_test_plugin.jl")
    # The settings of `ensure_test_server`, so that the order of the files does not matter.
    config = Dict{String,Any}("plugins" => Dict{String,Any}("SSETestPlugin" =>
        Dict{String,Any}("path" => file, "settings" => Dict{String,Any}("label" => "test"))))
    @test Server.load_plugins!(config) == ["SSETestPlugin"]
    mod = Server.PLUGINS["SSETestPlugin"].mod
    @test mod === Base.invokelatest(getfield, Main, :SSETestPlugin)
    @test haskey(SSE._PLUGINS, "SSETestPlugin")
    @test Base.invokelatest(getfield, mod, :SETTINGS)["label"] == "test"
    # A second load returns the plugin that the process has, without including the file again.
    @test Server.load_plugins!(config) == ["SSETestPlugin"]
    @test Server.PLUGINS["SSETestPlugin"].mod === mod === Base.invokelatest(getfield, Main, :SSETestPlugin)
    d = Server.plugin_dict(Server.PLUGINS["SSETestPlugin"])
    @test d["key_sources"] == ["SSETestPlugin.decade"] && d["follower_kinds"] == ["SSETestPlugin.key_counts"]
    @test d["path"] == normpath(file)
    @test Server.load_plugins!(Dict{String,Any}()) == String[]
end

@testset "a plugin that cannot be loaded names itself and the reason" begin
    dir = mktempdir()
    load(name, table) = try Server.load_plugin!(name, table; base_dir=dir); nothing catch e; e end
    e = load("SSEMissingFile", Dict("path" => "nope.jl"))
    @test e isa Server.PluginLoadError && e.plugin == "SSEMissingFile" && occursin("nope.jl does not exist", e.msg)
    @test occursin("one of the two", load("SSEBoth", Dict("path" => "a.jl", "package" => "SSEBoth")).msg)
    @test occursin("pathh", load("SSEFields", Dict("path" => "a.jl", "pathh" => 1)).msg)
    @test occursin("[plugins.Other]", load("SSEPkg", Dict("package" => "Other")).msg)
    @test occursin("Julia identifier", load("not-a-module", Dict("path" => "a.jl")).msg)
    write(joinpath(dir, "other.jl"), "module SSEOtherName end\n")
    @test occursin("does not define `module SSEExpected`", load("SSEExpected", Dict("path" => "other.jl")).msg)
    write(joinpath(dir, "bad_setup.jl"), "module SSEBadSetup\nsetup(s) = error(\"no settings\")\nend\n")
    e = load("SSEBadSetup", Dict("path" => "bad_setup.jl"))
    @test e isa Server.PluginLoadError && occursin("no settings", e.msg)
    @test !haskey(Server.PLUGINS, "SSEBadSetup") && !haskey(SSE._PLUGINS, "SSEBadSetup")
    write(joinpath(dir, "bad_table.jl"), "module SSEBadTable\nconst KEY_SOURCES = [1, 2]\nend\n")
    @test occursin("must be a Dict", load("SSEBadTable", Dict("path" => "bad_table.jl")).msg)

    # `serve` does not start, and the message names the plugin and the file of the configuration.
    cfg = joinpath(dir, "config.toml")
    write(cfg, "[paths]\nworkdir = \"$(escape_string(joinpath(dir, "w")))\"\n[plugins.SSENotThere]\npath = \"missing.jl\"\n")
    out = tempname()
    code = open(out, "w") do io
        redirect_stdout(() -> SimilaritySearchServer.main_serve(["-c", cfg, "serve", "--port", "0"]), io)
    end
    printed = read(out, String)
    @test code == 1 && occursin("SSENotThere", printed) && occursin("missing.jl does not exist", printed)
end

@testset "a plugin's wire names map onto its types" begin
    parse(d) = Server.parse_follower_request(Dict{String,Any}(d))
    p = parse(Dict("name" => "d", "kind" => "partition", "disjoint" => false,
                   "source" => Dict("name" => "SSETestPlugin.decade", "field" => "year")))
    @test p.spec isa SSE.PartitionFollower && !p.spec.disjoint
    @test repr(SSE.key_source(p.spec)) == "Decade(\"year\")"
    k = parse(Dict("name" => "c", "kind" => Dict("name" => "SSETestPlugin.key_counts", "min_count" => 3),
                   "source" => "keywords", "policy" => "manual"))
    @test nameof(typeof(k.spec)) == :KeyCounts && k.spec.min_count == 3 && k.policy == SSE.Manual()
    @test SSE.key_source(k.spec) isa SSE.Keywords
    @test nameof(typeof(parse(Dict("name" => "c", "kind" => "SSETestPlugin.key_counts", "source" => "doc_id")).spec)) == :KeyCounts
    # A plugin that is not loaded is not found; a name that the plugin lacks, or an option that its
    # constructor refuses, is a bad request.
    @test_throws SSE.PluginNotLoaded parse(Dict("name" => "d", "kind" => "keyword", "source" => "Nope.decade"))
    @test_throws SSE.PluginNotLoaded parse(Dict("name" => "d", "kind" => "Nope.counts", "source" => "keywords"))
    msg = parse(Dict("name" => "d", "kind" => "keyword", "source" => "SSETestPlugin.century"))
    @test msg isa String && occursin("it has SSETestPlugin.decade", msg)
    msg = parse(Dict("name" => "d", "kind" => "keyword", "source" => "SSETestPlugin.decade"))
    @test msg isa String && occursin("options of SSETestPlugin.decade were refused", msg)
    msg = parse(Dict("name" => "c", "kind" => "SSETestPlugin.key_counts", "source" => "keywords", "disjoint" => true))
    @test msg isa String && occursin("object 'kind'", msg)
    msg = parse(Dict("name" => "c", "kind" => Dict("name" => "partition"), "source" => "keywords"))
    @test msg isa String && occursin("names a kind of a plugin", msg)
    msg = parse(Dict("name" => "d", "kind" => "keyword", "source" => Dict("name" => "keywords", "x" => 1)))
    @test msg isa String && occursin("only a key source of a plugin", msg)
    @test parse(Dict("name" => "d", "kind" => "keyword", "source" => Dict("name" => "keywords"))).spec isa SSE.KeywordFollower
    # A keyword field with a dot is the engine's.
    @test SSE.key_source(parse(Dict("name" => "d", "kind" => "keyword", "source" => "keyword_field:a.b")).spec) == SSE.KeywordField("a.b")
end
