# Measures the storage of the engine: the time to build, to open, to query, to read rows and to
# append, and the size on disk, for a text project and for a dense project. `README.md` of this
# directory says how to run it and what each row means.
#
# The script calls the public API of the engine and nothing else, so the same script measures
# two versions of the engine. It takes its data from the arguments.

using SimilaritySearchEngine
using Dates, JSON, Mmap, Printf, Random, Statistics

const USAGE = """
usage: julia --project=benchmarks -t 8 benchmarks/storage.jl WORKDIR TEXTS.jsonl [options]

  WORKDIR        a directory for the projects of the benchmark. The script creates the
                 datasets `bench_text` and `bench_dense` in it, and it stops if one exists.
  TEXTS.jsonl    one JSON object per line, with `text` and, optionally, `doc_id`.

options:
  --vectors FILE   a matrix of Float32 values, little-endian, one vector after another.
                   Without it, the dense project is not measured.
  --dim D          the dimension of the vectors of FILE. Required with --vectors.
  --language L     the language of the text configuration (default: en).
  --queries N      the number of queries of each kind (default: 200).
  --runs R         the number of times that a project is opened (default: 5).
  --block B        the number of items of a block of the build (default: 10000).
  --holdout H      the number of items kept out of the build, for the appends (default: 5000).
  --out FILE       the JSON file of the results (default: WORKDIR/storage-results.json).
"""

# ---------------------------------------------------------------------------------------------
# Arguments

function parse_arguments(args)
    opts = Dict{String,Any}("vectors" => nothing, "dim" => nothing, "language" => "en", "queries" => 200,
                            "runs" => 5, "block" => 10_000, "holdout" => 5_000, "out" => nothing)
    positional = String[]
    i = 1
    while i <= length(args)
        a = args[i]
        if startswith(a, "--")
            name = a[3:end]
            haskey(opts, name) || error("unknown option $a\n\n$USAGE")
            i < length(args) || error("the option $a needs a value\n\n$USAGE")
            value = args[i + 1]
            opts[name] = name in ("vectors", "language", "out") ? value : parse(Int, value)
            i += 2
        else
            push!(positional, a)
            i += 1
        end
    end
    length(positional) == 2 || error(USAGE)
    opts["workdir"], opts["texts"] = positional
    opts["vectors"] === nothing || opts["dim"] !== nothing || error("--vectors needs --dim\n\n$USAGE")
    opts["out"] === nothing && (opts["out"] = joinpath(opts["workdir"], "storage-results.json"))
    opts["holdout"] >= 5_000 || error("--holdout must be at least 5000: the appends use 5 batches of 1,000 items")
    return opts
end

# ---------------------------------------------------------------------------------------------
# Helpers

seconds(f) = (t0 = time_ns(); f(); (time_ns() - t0) / 1e9)
milliseconds(f) = 1000 * seconds(f)
p90(xs) = quantile(xs, 0.9)

"""
The bytes under `dir`, as `(mapped, allocated, other)`. `mapped` is the size of the memory-mapped
files (`*.mmapdb`), and `allocated` is the space that the file system reserved for them: a
mapped file is created larger than its contents. `other` is the size of the rest.
"""
function disk_bytes(dir::AbstractString)
    mapped = allocated = other = 0
    isdir(dir) || return (mapped, allocated, other)
    for (root, _, files) in walkdir(dir), f in files
        st = stat(joinpath(root, f))
        if endswith(f, ".mmapdb")
            mapped += st.size
            allocated += 512 * st.blocks
        else
            other += st.size
        end
    end
    return (mapped, allocated, other)
end

"""
The bytes of a dataset: its directory, and the directories `<dataset>.mapped` and
`<dataset>.followers` beside it when they exist.
"""
function dataset_disk(workdir, dataset)
    mapped = allocated = other = 0
    for dir in (joinpath(workdir, dataset), joinpath(workdir, dataset * ".mapped"),
                joinpath(workdir, dataset * ".followers"))
        m, a, o = disk_bytes(dir)
        mapped += m
        allocated += a
        other += o
    end
    return Dict("mapped_bytes" => mapped, "mapped_allocated_bytes" => allocated, "other_bytes" => other,
                "total_bytes" => mapped + other)
end

"""
Opens the dataset read-only `runs` times. Returns the milliseconds of each open. One open before
them is not measured: it compiles the code, and it reads the files into the page cache.
"""
function time_opens(workdir, dataset, runs)
    close_project!(open_project(workdir, dataset; read_only=true))
    times = Float64[]
    for _ in 1:runs
        local h
        push!(times, milliseconds(() -> (h = open_project(workdir, dataset; read_only=true))))
        close_project!(h)
    end
    return times
end

"The time of `fetch_items` for each list of identifiers, in milliseconds per list."
function time_fetch(h, lists)
    fetch_items(h, lists[1])                       # the first call compiles
    return [milliseconds(() -> fetch_items(h, ids)) for ids in lists]
end

summary_ms(times) = Dict("median_ms" => median(times), "p90_ms" => p90(times), "n" => length(times))

# ---------------------------------------------------------------------------------------------
# The text project

"Reads the texts and their `doc_id`s. A line without `doc_id` gets its line number."
function read_texts(path)
    texts = String[]
    doc_ids = String[]
    for (i, line) in enumerate(eachline(path))
        isempty(line) && continue
        obj = JSON.parse(line)
        push!(texts, obj["text"])
        push!(doc_ids, string(get(obj, "doc_id", i)))
    end
    return texts, doc_ids
end

"""
A query made of a text: 8 consecutive words, taken from the middle of the text. The words are
the parts of the text between spaces, without the characters that are not letters or digits.
"""
function query_of(text)
    words = [w for w in (filter(c -> isletter(c) || isdigit(c), s) for s in split(text)) if !isempty(w)]
    isempty(words) && return ""
    start = max(1, length(words) ÷ 2 - 3)
    return join(words[start:min(length(words), start + 7)], " ")
end

function measure_text(opts)
    workdir, block = opts["workdir"], opts["block"]
    dataset = "bench_text"
    out = Dict{String,Any}()
    texts, doc_ids = read_texts(opts["texts"])
    n = length(texts) - opts["holdout"]
    n >= block || error("the build needs at least one block: $(length(texts)) texts, holdout $(opts["holdout"]), block $block")
    out["items_built"] = n
    out["text_bytes_built"] = sum(ncodeunits, view(texts, 1:n))
    item(i) = TextItem(texts[i]; doc_id=doc_ids[i])

    # Build. The first `index!` also fits the profile, from the first block.
    spec = TextDocuments(FitFromCorpus(TextConfig(language=Symbol(opts["language"])); min_ndocs=3))
    h = create_project(workdir, dataset, spec)
    first_block = 0.0
    build = seconds() do
        for sp in 1:block:n
            ep = min(n, sp + block - 1)
            t = seconds() do
                append_items!(h, [item(i) for i in sp:ep])
                index!(h)
            end
            sp == 1 && (first_block = t)
        end
    end
    out["build_seconds"] = build
    out["build_first_block_seconds"] = first_block
    out["build_close_seconds"] = seconds(() -> close_project!(h))
    out["disk_after_build"] = dataset_disk(workdir, dataset)

    out["open_ms"] = summary_ms(time_opens(workdir, dataset, opts["runs"]))

    # Queries, on a read-only handle.
    h = open_project(workdir, dataset; read_only=true)
    nq = opts["queries"]
    stride = max(1, n ÷ nq)
    queries = [q for q in (query_of(texts[i]) for i in 1:stride:n) if !isempty(q)]
    queries = queries[1:min(nq, length(queries))]
    literal = QueryPolicy(correction=:off, expansion=false)
    for q in queries[1:min(10, length(queries))]     # compilation and the caches of the first queries
        ftsearch(h, q, 10)
        ftsearch(h, q, 10; policy=literal)
    end
    out["ftsearch_default_policy_ms"] = summary_ms([milliseconds(() -> ftsearch(h, q, 10)) for q in queries])
    out["ftsearch_literal_policy_ms"] = summary_ms([milliseconds(() -> ftsearch(h, q, 10; policy=literal)) for q in queries])
    hits = [length(ftsearch(h, q, 10; policy=literal)) for q in queries]
    out["ftsearch_queries_with_results"] = count(>(0), hits)

    # Rows.
    rng = Xoshiro(20261210)
    out["fetch_100_ids_ms"] = summary_ms(time_fetch(h, [rand(rng, 1:n, 100) for _ in 1:20]))
    out["fetch_100_doc_ids_ms"] = summary_ms(time_fetch(h, [doc_ids[rand(rng, 1:n, 100)] for _ in 1:20]))
    close_project!(h)

    # Appends to the project, and deletions.
    h = open_project(workdir, dataset)
    appends = Float64[]
    for b in 0:4
        sp = n + 1000b + 1
        push!(appends, milliseconds() do
            append_items!(h, [item(i) for i in sp:sp + 999])
            index!(h)
        end)
    end
    out["append_1000_ms"] = summary_ms(appends)
    victims = rand(rng, 1:n, 100) |> unique
    out["delete_items"] = length(victims)
    out["delete_total_ms"] = milliseconds(() -> foreach(id -> delete_item!(h, id), victims))
    out["append_close_seconds"] = seconds(() -> close_project!(h))
    out["disk_after_appends"] = dataset_disk(workdir, dataset)
    return out
end

# ---------------------------------------------------------------------------------------------
# The dense project

function measure_dense(opts)
    workdir, block, dim = opts["workdir"], opts["block"], opts["dim"]
    dataset = "bench_dense"
    out = Dict{String,Any}()
    bytes = filesize(opts["vectors"])
    bytes % (4dim) == 0 || error("$(opts["vectors"]) has $bytes bytes, which is not a multiple of 4 × $dim")
    total = bytes ÷ (4dim)
    X = open(io -> Mmap.mmap(io, Matrix{Float32}, (dim, total)), opts["vectors"])
    n = total - opts["holdout"]
    n >= block || error("the build needs at least one block: $total vectors, holdout $(opts["holdout"]), block $block")
    out["items_built"] = n
    out["dimension"] = dim
    item(i) = DenseItem(X[:, i]; doc_id=string("v", i))

    h = create_project(workdir, dataset, DenseVectors(Dist.Cosine(); index=Exhaustive(), storage=Float32Vectors()))
    out["build_seconds"] = seconds() do
        for sp in 1:block:n
            append_items!(h, [item(i) for i in sp:min(n, sp + block - 1)])
            index!(h)
        end
    end
    out["build_close_seconds"] = seconds(() -> close_project!(h))
    out["disk_after_build"] = dataset_disk(workdir, dataset)

    out["open_ms"] = summary_ms(time_opens(workdir, dataset, opts["runs"]))

    h = open_project(workdir, dataset; read_only=true)
    nq = opts["queries"]
    stride = max(1, n ÷ nq)
    queries = [X[:, i] for i in 1:stride:n][1:min(nq, n)]
    foreach(q -> search(h, q, 10), queries[1:min(10, length(queries))])
    out["search_ms"] = summary_ms([milliseconds(() -> search(h, q, 10)) for q in queries])

    rng = Xoshiro(20261210)
    out["fetch_100_ids_ms"] = summary_ms(time_fetch(h, [rand(rng, 1:n, 100) for _ in 1:20]))
    out["fetch_100_doc_ids_ms"] = summary_ms(time_fetch(h, [[string("v", i) for i in rand(rng, 1:n, 100)] for _ in 1:20]))
    close_project!(h)

    h = open_project(workdir, dataset)
    appends = Float64[]
    for b in 0:4
        sp = n + 1000b + 1
        push!(appends, milliseconds() do
            append_items!(h, [item(i) for i in sp:sp + 999])
            index!(h)
        end)
    end
    out["append_1000_ms"] = summary_ms(appends)
    victims = rand(rng, 1:n, 100) |> unique
    out["delete_items"] = length(victims)
    out["delete_total_ms"] = milliseconds(() -> foreach(id -> delete_item!(h, id), victims))
    out["append_close_seconds"] = seconds(() -> close_project!(h))
    out["disk_after_appends"] = dataset_disk(workdir, dataset)
    return out
end

# ---------------------------------------------------------------------------------------------
# The report

"The versions of the engine and of the packages that it loads."
function package_versions()
    wanted = ("SimilaritySearchEngine", "SimilaritySearch", "TextSearch", "RocksDB")
    versions = Dict{String,Any}(name => nothing for name in wanted)
    for (id, mod) in Base.loaded_modules
        id.name in wanted && (versions[id.name] = string(pkgversion(mod)))
    end
    return versions
end

mb(bytes) = @sprintf("%.1f MB", bytes / 2^20)
ms(d) = d === nothing ? "" : @sprintf("%.2f ms (p90 %.2f)", d["median_ms"], d["p90_ms"])
secs(x) = x === nothing ? "" : @sprintf("%.1f s", x)
cell(f, d, key) = d === nothing || !haskey(d, key) ? "" : f(d[key])

function print_table(io, results)
    t, d = get(results, "text", nothing), get(results, "dense", nothing)
    row(name, f, key) = println(io, "| ", name, " | ", cell(f, t, key), " | ", cell(f, d, key), " |")
    println(io, "| measure | text project | dense project |")
    println(io, "|---|---:|---:|")
    row("items built", string, "items_built")
    row("build: `append_items!` and `index!` in blocks", secs, "build_seconds")
    row("build: the first block, with the fit of the profile", secs, "build_first_block_seconds")
    row("build: `close_project!`", secs, "build_close_seconds")
    row("disk after the build, mapped files", x -> mb(x["mapped_bytes"]), "disk_after_build")
    row("disk after the build, mapped files, allocated", x -> mb(x["mapped_allocated_bytes"]), "disk_after_build")
    row("disk after the build, the rest", x -> mb(x["other_bytes"]), "disk_after_build")
    row("open read-only, median", ms, "open_ms")
    row("`ftsearch`, default policy, per query", ms, "ftsearch_default_policy_ms")
    row("`ftsearch`, no correction and no expansion, per query", ms, "ftsearch_literal_policy_ms")
    row("`search`, per query", ms, "search_ms")
    row("`fetch_items` of 100 `_id`s", ms, "fetch_100_ids_ms")
    row("`fetch_items` of 100 `doc_id`s", ms, "fetch_100_doc_ids_ms")
    row("append 1,000 items and `index!`", ms, "append_1000_ms")
    row("`delete_item!` of about 100 items, total", x -> @sprintf("%.2f ms", x), "delete_total_ms")
    row("`close_project!` after the appends", secs, "append_close_seconds")
    row("disk after the appends, mapped files", x -> mb(x["mapped_bytes"]), "disk_after_appends")
    row("disk after the appends, mapped files, allocated", x -> mb(x["mapped_allocated_bytes"]), "disk_after_appends")
    row("disk after the appends, the rest", x -> mb(x["other_bytes"]), "disk_after_appends")
end

function main(args)
    opts = parse_arguments(args)
    workdir = opts["workdir"]
    mkpath(workdir)
    for dataset in ("bench_text", "bench_dense"), suffix in ("", ".mapped", ".followers")
        ispath(joinpath(workdir, dataset * suffix)) &&
            error("$(joinpath(workdir, dataset * suffix)) exists. Give a working directory without the datasets of the benchmark")
    end
    results = Dict{String,Any}(
        "date" => string(now(UTC)), "julia" => string(VERSION), "threads" => Threads.nthreads(),
        "versions" => package_versions(),
        "arguments" => Dict(k => opts[k] for k in ("language", "queries", "runs", "block", "holdout", "dim")),
        "texts_file_bytes" => filesize(opts["texts"]))
    total = seconds() do
        results["text"] = measure_text(opts)
        GC.gc()
        opts["vectors"] === nothing || (results["dense"] = measure_dense(opts))
    end
    results["total_seconds"] = total
    open(io -> JSON.print(io, results, 2), opts["out"], "w")
    v = results["versions"]
    println("Engine ", v["SimilaritySearchEngine"], ", SimilaritySearch ", v["SimilaritySearch"], ", TextSearch ",
            v["TextSearch"], ", RocksDB ", v["RocksDB"], ", Julia ", VERSION, ", ", Threads.nthreads(), " threads, ",
            Dates.format(now(UTC), "yyyy-mm-dd"), ". Total: ", secs(total), ".\n")
    print_table(stdout, results)
    println("\nResults: ", opts["out"])
end

main(ARGS)
