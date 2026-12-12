# Where an open project writes its status lines (PLAN.md §5.21). `Runtime(; log_io)` is the stream
# of the lines that SimilaritySearch.jl's reporter writes while a project appends and indexes;
# `nothing` writes none.

const LOG_SPECS = [
    ("exact", () -> DenseVectors(Dist.SqL2(); index=Exhaustive())),
    ("graph", () -> DenseVectors(Dist.SqL2(); index=Graph())),
    ("quantized", () -> DenseVectors(Dist.SqL2(); index=Exhaustive(), storage=Quantized(SQ(8)))),
    ("sparse", () -> SparseVectors(SPARSE_DIM, Dist.NormCosine())),
    ("text", () -> TextDocuments(FitFromCorpus())),
]

log_vector(i) = Float32[sin(i), cos(i), sin(2i), cos(3i), sin(5i), cos(7i)]
log_items(kind, docs, r) = kind == "sparse" ? sparse_items(docs[r]) :
                           kind == "text" ? text_items(docs[r]) :
                           [DenseItem(log_vector(i); doc_id="d$i") for i in r]

# Runs `f` with `stderr` sent to a file, and returns what was written there.
function log_captured(f)
    path, io = mktemp()
    try
        redirect_stderr(f, io)
        flush(io)
        return read(path, String)
    finally
        close(io)
        rm(path; force=true)
    end
end

# Creates, fills and indexes a project, closes it, opens it again and appends more, all with `runtime`.
function log_round(workdir, name, kind, spec, runtime)
    docs = [JSON.parse(l) for l in readlines(FRANKENSTEIN_PATH)[1:40]]
    h = create_project(workdir, name, spec; runtime)
    append_items!(h, log_items(kind, docs, 1:20))
    index!(h)
    close_project!(h)
    h = open_project(workdir, name; runtime)
    append_items!(h, log_items(kind, docs, 21:40))
    index!(h)
    close_project!(h)
end

@testset "log_io: $name" for (name, spec) in LOG_SPECS
    mktempworkdir() do workdir
        # `nothing`: no line, on stderr or anywhere.
        out = log_captured(() -> log_round(workdir, "quiet", name, spec(), Runtime(; log_io=nothing)))
        @test !occursin("LOG ", out)

        # A stream: the lines go there, and not to stderr.
        buf = IOBuffer()
        out = log_captured(() -> log_round(workdir, "buffer", name, spec(), Runtime(; log_io=buf)))
        @test occursin("LOG add!", String(take!(buf)))
        @test !occursin("LOG ", out)

        # The default: the stderr of the moment `Runtime()` is called, as before §5.21.
        out = log_captured(() -> log_round(workdir, "default", name, spec(), Runtime()))
        @test occursin("LOG add!", out)
    end
end
