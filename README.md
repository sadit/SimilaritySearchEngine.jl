# SimilaritySearchEngine.jl

[![CI](https://github.com/sadit/SimilaritySearchEngine.jl/actions/workflows/ci.yml/badge.svg)](https://github.com/sadit/SimilaritySearchEngine.jl/actions/workflows/ci.yml)
[![Manual](https://img.shields.io/badge/docs-manual-blue.svg)](https://sadit.github.io/SimilaritySearchEngine.jl/)
[![API Reference](https://img.shields.io/badge/docs-reference-blue.svg)](https://sadit.github.io/SimilaritySearchEngine.jl/api/engine.html)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

`SimilaritySearchEngine.jl` is an embedded similarity search engine for Julia. It provides transactional, persistent storage and nearest-neighbor search for collections of dense vectors, sparse representations, and full-text documents. It integrates [SimilaritySearch.jl](https://github.com/sadit/SimilaritySearch.jl), [TextSearch.jl](https://github.com/sadit/TextSearch.jl), and [RocksDB.jl](https://github.com/sadit/RocksDB.jl) into a unified, in-process engine.

This repository holds **three packages**:

| | what it is | where |
|---|---|---|
| `SimilaritySearchEngine` | the embedded engine: a library, no HTTP, no CLI, no daemon | repository root |
| `SimilaritySearchServer` | REST API, CLIs, job queue, and three installable apps over that engine | [`server/`](server/) |
| `SimilaritySearchClient` | a Julia client of the REST API, with the engine's function names; depends on HTTP.jl and JSON.jl only | [`server/julia/`](server/julia/) |

Two more clients of the REST API are in `server/`: one for Python, in [`server/python/`](server/python/), and one for Node.js, in TypeScript, in [`server/node/`](server/node/).

They are developed together and tested in one CI run, with separate dependency sets: loading the server's tree costs 1.32 s and 28 transitive packages, which a caller embedding the engine never pays. The section "Development Strategy" of [`PLAN.md`](PLAN.md) says why the packages are separate, how they are kept in step, and where the errors are mapped. `PLAN.md` also describes the state of the packages and the planned work, and [`CHANGELOG.md`](CHANGELOG.md) records their history.

---

## Architectural Highlights

- **Project Specifications**: A project is described by one value, built from smaller ones (issue #2):
  - What it holds: `DenseVectors(distance; index, storage)`, `SparseVectors(dimension, distance)`, `TextDocuments(model; index)`.
  - The index: `Graph(; minrecall)` (a `SearchGraph`) or `Exhaustive(; parallel)` for dense vectors, `BM25()` or `VectorSpace(; distance)` for text.
  - The storage of dense vectors: `Float32Vectors()`, `Quantized(SQ(bits; range); rotation, keep_vectors)`, or `Sketched(hyperplanes; bits, rerank, keep_vectors)`.
  - Each type holds only its own options, so a combination that does not exist cannot be written. `project_spec(h)` returns the spec of an open project.
  - Strong typing with dedicated item containers: `DenseItem`, `SparseItem`, and `TextItem`.
- **Dense Vector Search**: Approximate nearest-neighbor search via `SearchGraph` with dynamic beam-search tuning, or exact brute-force search via `ExhaustiveSearch`.
- **Sparse Vector Search**: Direct indexing of user-provided sparse representations with fixed dimensionality via `InvertedFile`, evaluated under cosine distance or discrete set metrics (`Dist.Sets.*`).
- **Full-Text Retrieval**: Lexical search with BM25 (`BM25InvertedFile`) or cosine-weighted TF-IDF (`TextInvertedFile`), configured through linguistic profiles (`TextProfile`).
- **Persisted Text Index**: A text project -- BM25 or weighted TF-IDF -- stores its inverted index itself, posting lists and per-document vectors in their own directories of the project, instead of storing the indexed objects and recomputing the index on every open. Reopening 265,000 Project Gutenberg paragraphs costs 1.4 s against 20.4 s, and indexing them 25.7 s against 147.3 s. Posting lists are read from storage on demand behind a least-frequently-used cache; document vectors stay resident, because scoring reads a vector per candidate.
- **Decoupled Staging and Indexing**: `append_items!` takes the items, and the index construction (graph building or the encoding of texts) is deferred to explicit `index!` calls. The vectors of a dense project are durable when they are appended. The items of a text project are durable when they are indexed, and the project keeps their index, not their text.
- **Linguistic Profiles & Query Policies**: Explicit text modeling via `DefaultProfile`, `BaseProfile`, or `FitFromCorpus`, combined with query-time orthographic correction and semantic expansion via `QueryPolicy`.
- **Logical Deletions**: Non-destructive soft deletes via `delete_item!`, reporting candidate deletion states without requiring costly index rebuilds.
- **Target Recall Calibration**: Optimization of graph traversal hyperparameters via `calibrate!` for target recall values (`minrecall`), with the reached recall measured on held-out queries and reported with a bootstrap interval.
- **Query Cost Accounting**: `search(h, q, k; stats=SearchStats())` reports the distance computations that one call performed -- 922 at `minrecall=0.8` against 1,623 at `minrecall=0.95`, over 20,000 random 32-dimensional vectors (means over 100 queries and three builds, measured on 2026-11-07 with SimilaritySearch 1.6.11). The count comes from inside the search because a query runs on a context borrowed from the engine's pool: counters read from outside afterwards belong to whatever has searched since.
- **Batch Query Execution**: `searchbatch` answers many queries in one parallel pass -- 39,000 queries/s against 3,600/s query-by-query, measured over 50,000 dense vectors on 8 threads -- returning raw `(ids, dists)` matrices, while `search(handle, queries, k)` returns the same results hydrated.
- **Whole-Dataset Metric Operations**: In-process execution of all-pairs nearest neighbors (`allknn`), diverse center sampling (`fft`), closest pair discovery (`closestpairs`), and cross-dataset closest pairs (`bichromatic_kclosestpairs`).
- **Indexed External Identifiers**: `doc_id` lookups resolve through an index of the project, the directory `docid/` (0.12 ms against 59 ms for a scan, at 50,000 items, measured with the storage of 0.2) and are not required to be unique -- `fetch_items` returns every item carrying the requested identifier.
- **Storage Compaction**: `close_project!` of a project that opened its own tree compacts the tree after a session that wrote, which is what keeps the next open fast (0.28 s against 2.97 s, measured on 2026-09-10 with the storage of that date); `compact_project!` runs it mid-session. A project in a tree of the caller leaves the compaction to the caller.
- **A Project Is a Directory of a Tree**: A project is a directory of a tree of `RocksDB.RocksFS`, which is one RocksDB database whose keys are paths (`PLAN.md` §5.19). `create_project(workdir, dataset, spec)` opens a tree of its own. `create_project(fs, dir, spec)` puts the project in a tree that the caller opened, beside other projects and the files of the caller. The vectors of a dense project are in memory-mapped files outside the tree (`dense_vectors.mmapdb`).
- **Followers**: A follower organizes the items of another project, its leader, and does not copy them (issue #5). A partition follower restricts a search to the items of one key. A keyword follower indexes the keywords of each item in an inverted file. A follower is stored inside the directory of its leader, and its policy says when it processes the new items of its leader.
- **Events of a Project**: `index!` and `append_items!` report the items that became searchable as one `ItemsIndexed(sp, ep)` event per call, to the observers that `observe!` added. The followers are observers of their leader. An error of an observer is written to the log, and the call of the project returns.
- **Typed Errors**: Every failure the engine raises on purpose is an `EngineError` in one of four categories -- `InvalidRequest`, `NotFound`, `ConflictingState`, `StorageFailure` -- with a concrete type underneath (`PayloadMismatch`, `PendingBacklog`, `WrongDimension`, ...). A caller acts on the category instead of parsing a message; the server maps categories to HTTP status codes and the CLIs to exit codes.

---

## Installation

The package is not in the General registry yet, so install it from its repository. Every
dependency it needs — including `RocksDB.jl` and its `RocksDB_jll` binaries — *is* registered, so
this resolves and precompiles with no local checkouts and no build step:

```julia
using Pkg
Pkg.add(url="https://github.com/sadit/SimilaritySearchEngine.jl")
```

To work on the package itself, clone it and `Pkg.develop` the clone. Note that no `Manifest.toml`
is committed: `Pkg.instantiate()` resolves the base libraries from the registry. Point them at
your own checkouts with `Pkg.develop(path=...)` when you need to.

```julia
using Pkg
Pkg.develop(path="path/to/SimilaritySearchEngine.jl")
```

---

## Quickstart

```julia
using SimilaritySearchEngine

# 1. Initialize a working directory and create a dense project
workdir = mktempdir()
h = create_project(workdir, "demo_dense", DenseVectors(Dist.SqL2(); index=Graph(minrecall=0.9)))

# 2. Stage dense vector items
batch = [DenseItem(rand(Float32, 32); doc_id="doc-$i") for i in 1:1000]
append_items!(h, batch)

# 3. Construct the search graph over the staged backlog
index!(h)

# 4. Execute a 5-nearest-neighbor query
results = search(h, rand(Float32, 32), 5)
for r in results
    println("Document ID: ", r.doc_id, " | Distance: ", r.distance)
end

# 5. Close project handles
close_project!(h)
```

---

## Incompatible Changes in 0.4.0

Version 0.4.0 stores a project as a directory of a tree of `RocksDB.RocksFS` (`PLAN.md` §5.19).
Before, a project was a RocksDB database with column families, and each follower was another
database. Each item says what to change in a program written for 0.3. Version 0.3.0 was not
released: a program written for 0.2 applies this list and the list of 0.3.0. The server changed
to 0.4.0 on the same date, and [its list](#incompatible-changes-in-the-server-040) is in the
section about the server.

**Projects of 0.3 (2026-12-10).** 0.4.0 does not open a project written by 0.3 or earlier:
`open_project` raises `CorruptedStorage`. Create the project again and append its items.

**Where a project is (2026-12-10).** `create_project(workdir, dataset, spec)` and
`open_project(workdir, dataset)` stay. The directory `<workdir>/<dataset>` is now a tree, with
the project in its directory `/project`, and the memory-mapped files of a dense project are in
`<workdir>/<dataset>.mapped/project/`. To copy or to move a project, take both directories.
The new forms `create_project(fs, dir, spec)` and `open_project(fs, dir)` use a directory of a
tree that the caller opened with `RocksFS.openfs`. The handle has no `workdir` and no `dir`: it
has `dataset` and `mapped`.

**Names in a tree (2026-12-10).** The engine requires RocksDB.jl 1.2, whose RocksFS tells a
file from a directory by its name: the name of a file has an extension, and the name of a
directory has no dot. Each file of a project has an extension (`rows/0000000001.json`,
`postings/0000000123.u32`, `fields/spec.jls`, `layout.txt`), and a `doc_id` is escaped where
it is the name of a directory. The directory `dir` of `create_project(fs, dir, spec)` has no
dot in any of its names, and the files that a program keeps beside a project in the same tree
follow the same rule.

**Mount points (2026-12-10).** The engine makes no mount point in a tree. The owner of a tree
can make one for a directory of a project before the project is created, for example
`RocksFS.mount!(fs, dir * "/postings")`, to give the posting lists a column family of their
own. RocksFS keeps a mount point after `delete_project!` removes its files.

**`open_project` creates nothing (2026-12-10).** Before, `open_project` of a directory without
a project created the default dense project. Now it raises the new error `UnknownProject`, a
`NotFound`. Call `create_project` first.

**`create_project` writes over nothing (2026-12-10).** `create_project` of a directory that
holds a project, or other files, raises `InvalidOption`. Before, it wrote the new spec over the
project. `delete_project!(workdir, dataset)` and `delete_project!(fs, dir)` remove a project,
its followers and its mapped files.

**Compaction (2026-12-10).** `close_project!` and `compact_project!` compact only a tree that
the project opened. `compact_project!` returns `false` for a project in a tree of the caller:
the caller compacts its tree with `RocksFS.compact!`.

**Followers (2026-12-10).** A follower is in the directory `followers/<name>` of its leader,
and not in `<workdir>/<leader>.followers/`. Removed: `follower_dir`, and `attach_follower!`,
because a copy of the tree of a leader has its followers. `rebuild_follower!` builds the
follower again in its own directory, and no temporary directory exists.

**Kinds of follower in a plugin (2026-12-10).** `create_follower_state(spec, leader, store, dir)`
and `open_follower_state(spec, leader, store, dir)` receive the directory of the follower, a
`Tree.Dir`, in place of a `RocksDB.DB`. A kind keeps its files in directories of `dir` other
than `fields`, with the functions of the module `Tree`. `follower_column_families` is removed.

**Internal modules (2026-12-10).** `Project.ProjectManager` has `dir`, `rows` and `docid`, and
no `db` or column family. `Project.open_project` is removed. The stores of `Persistence` take
a `Tree.Dir`. `Persistence.DumpRecord`, `write_dump_records` and `read_dump_records` are
removed, with `dataset.jsonl` of a bundle. `Schema.be_key` and `Schema.decode_be_key` are
removed: a number in a path has 10 decimal digits (`Tree.number_name`, `Tree.number_file`).

## Incompatible Changes in 0.3.0

Version 0.3.0 removes from the engine what an application that has its own documents keeps
(`CHANGELOG.md` §5.18). An item is a row of an index: its `_id`, its `doc_id`, its `keywords` and
what is indexed. Each item says what to change in a program written for 0.2. The server changed
to 0.3.0 on the same date, and [its list](#incompatible-changes-in-the-server-030) is in the
section about the server.

**Projects of 0.2 (2026-12-09).** 0.3.0 does not open a project written by 0.2: create it
again and append its items. The code that read earlier layouts is removed too: a project
without a saved spec, an exact project with its index in one field, a `doc_id` index to fill,
and `dataset.avro` in a bundle.

**`meta` (2026-12-09).** An item has no `meta`. `DenseItem`, `SparseItem` and `TextItem` take
`doc_id` and `keywords`, and `StoredItem` and `MetadataRecord` have `_id`, `doc_id` and
`keywords`. Removed: `MetaSchema`, `MetaField`, `meta_schema`, `declare_meta_schema!`,
`get_meta`, `get_raw_meta`, the keyword `meta_schema` of `create_project`, and `schema_version`
in `create_project`, `open_project` and the record. Keep the fields of a document in the
storage of the application, and read them with the `doc_id` of a result. Put in `keywords` the
values that a filter or a partition needs, as `field=value`.

| 0.2 | 0.3 |
|---|---|
| `DenseItem(v; doc_id, meta=Dict("lang" => "es"))` | `DenseItem(v; doc_id, keywords=["lang=es"])` |
| `filter=(record, meta) -> meta["lang"] == "es"` | `filter=record -> "lang=es" in record.keywords` |
| `PartitionFollower(MetaValue("lang"))` | `PartitionFollower(KeywordField("lang"))` |
| `KeywordFollower(MetaValue("tags"))` | `KeywordFollower(KeywordField("tags"))` |

**`refs` (2026-12-09).** An item has no `refs`, and the key source `Refs()` is removed. A graph
of citations is a graph of documents: keep it with the documents.

**Partitions (2026-12-09).** A partition is a follower. Removed: `PartitionBy`, the keyword
`partitions` of `create_project`, `declare_partition!`, `partition_field`,
`partition_graph_min`, `partitions(handle)`, `migrate_partitions!`, and the keyword `partition`
of `search`, `ftsearch` and `calibrate!`. Create a `PartitionFollower` and search
`open_follower(h, "name=value")`. A partition has no graph: `graph_min` of `PartitionFollower`,
`DEFAULT_PARTITION_GRAPH_MIN` and `calibrate!` of a partition are removed, and a partition of a
dense project is searched with an exact scan of its members. `partitions(follower)` returns
`name` and `items`, without `graph`.

**`OnWrite()` (2026-12-09).** Removed. It was another name of `OnIndex()`, which is the default
policy of a follower.

**Text projects (2026-12-09).** A text project keeps the index of a text, and not the text.

- `append_items!` holds the items in memory, and `index!` makes them durable: it writes the
  block of the index and the records of the items in one batch. A process that stops between
  the two calls loses the items appended since the last `index!`. Call `index!` before
  `close_project!`, which warns when it drops pending items.
- `fetch_items` returns `payload === nothing` for an item of a text project. Keep the texts in
  the storage of the application, and read them with the `doc_id` of a result.
- To fit a vocabulary again, create a project and append the texts again.
- `vocabulary_report(h; scan=true, sample=n)` is `vocabulary_report(h; texts=documents)`: the
  caller gives the documents to measure. The keys `live_tokens`, `live_oov_tokens` and
  `live_oov_rate` are `texts_tokens`, `texts_oov_tokens` and `texts_oov_rate`, and
  `texts_measured` replaces `live_documents_scanned`. `DEFAULT_OOV_SCAN_SAMPLE` is removed.
- `delete_item!` of an item that is appended and not indexed raises `PendingBacklog`.
  `discard_pending!(h)` drops the items that are appended and not indexed.
- The error type `NoIndex` is removed. A text project with a profile and no indexed item is an
  empty project, also after it is opened again.

**Filters and dump records (2026-12-09).** `Schema.matches_filter(record, filter)` takes two
arguments, and it raises `InvalidOption` for a field other than `_id`, `doc_id` and `keywords`,
for a comparison that it does not know, and for a value of another type. Before, an unknown
comparison was skipped. `Persistence.read_dump_records` raises `InvalidOption` for a line of
`dataset.jsonl` with a field other than `_id`, `doc_id`, `keywords` and `deleted`.
`Project.put_metadata!` takes the record alone, and `Project.replace_metadata!` writes a record
over one that exists. `calibrate!` of a view of a follower raises `UnsupportedOperation`.

## Incompatible Changes in 0.2.0

Version 0.2.0 (2026-11-26) is the first change of the version number. The package was 0.1.0
from its first commit, on 2026-08-18, and its API changed under that number. This list covers
the changes since 2026-09-12, the date of the license and of the first compat bounds. Each item
says what to change in a program written for an earlier commit. "Commits by Date" in
[`CHANGELOG.md`](CHANGELOG.md) lists every commit. The server changed to 0.2.0 on the same date,
and [its list](#incompatible-changes-in-the-server-020) is in the section about the server.

**Errors (2026-09-12).** The engine raises an `EngineError`. Its category is `InvalidRequest`,
`NotFound`, `ConflictingState` or `StorageFailure`, and each error has its own type under the
category, such as `PendingBacklog`. Before, the engine raised `ErrorException` with a message.
Catch a type, not a message. Since 2026-11-24, a query or an item of a dense `Float32` project
with another length raises `WrongDimension`. Before, such a query raised the `DimensionMismatch`
of Julia, and an exact project kept such an item in its metadata but not in its vector file.

**Calibration (2026-10-13).** `calibrate!` returns one `CalibrationLevel` per level, with the
recall that the level reaches. Before, it returned the table of `BeamSearch` configurations.

**Project specs (2026-11-21, issue #2).** `create_project` takes a `ProjectSpec` as its third
argument, in place of keywords:

| Before | Now |
|---|---|
| `engine=DenseEngine, backend=SearchGraph, distance=d, minrecall=r` | `DenseVectors(d; index=Graph(minrecall=r))` |
| `backend=ExhaustiveSearch` | `DenseVectors(d; index=Exhaustive())` |
| `backend=ParallelExhaustiveSearch` | `DenseVectors(d; index=Exhaustive(parallel=true))` |
| `quantizer=...` (2026-11-20 only) | `DenseVectors(d; storage=Quantized(SQ(bits)))` |
| `engine=SparseEngine, dimension=n, distance=d` | `SparseVectors(n, d)` |
| `engine=FullTextEngine, backend=BM25InvertedFile, textmodel=m` | `TextDocuments(m; index=BM25())` |
| `engine=FullTextEngine, backend=TextInvertedFile, textmodel=m` | `TextDocuments(m; index=VectorSpace())` |
| `partition_by=f, partition_graph_min=n` | `partitions=PartitionBy(f; graph_min=n)` |
| `maxbatches`, `postings_cache_max`, `postings_cache_base`, `edit_correction` | `runtime=Runtime(...)`, with the same names |

`meta_schema` and `schema_version` are unchanged. The same commit made these changes too:

- `open_project` takes `runtime=Runtime(...)` in place of `maxbatches`, `postings_cache_max`,
  `postings_cache_base` and `edit_correction`.
- `declare_partition!(h, field)` is `declare_partition!(h, PartitionBy(field))`.
- These names are no longer exported: `DenseEngine`, `SparseEngine`, `FullTextEngine`,
  `SearchGraph`, `ExhaustiveSearch`, `ParallelExhaustiveSearch`, `InvertedFile`,
  `BM25InvertedFile` and `TextInvertedFile`. They still exist, for example as
  `SimilaritySearchEngine.SearchGraph`. `BACKENDS`, `default_backend` and `ScalarQuantizer`
  were removed.
- A project saved before this change has no saved spec. `open_project` builds the spec from the
  fields that the project saved. A quantized project created on 2026-11-20 must be created
  again.

**Exact projects (2026-11-22, issue #3).** An exact project of `Float32` vectors keeps its
vectors in its vector file. The first writable open with 0.2.0 moves them to that file and
removes the copy that earlier versions read. A read-only open does not change the project.

**Metadata (2026-11-24).** The `meta` that a filter function receives, and the value of
`get_meta(...; lazy=true)`, are a `JSON.Object{String,Any}` of JSON.jl v1. Before, they were a
`JSON3.Object`, whose keys are `Symbol`s. `meta["year"]`, `meta[:year]` and `meta.year` work as
before. Code that iterates the keys, or compares them with `Symbol`s, has to compare them with
`String`s.

---

## Documentation

Both packages of this repository are documented on
[one site](https://sadit.github.io/SimilaritySearchEngine.jl/): one manual with one navigation
and one search index, and one generated reference. GitHub Pages serves a single site per
repository, and the engine and the service layer are two halves of one thing anyway.

- **[Manual](https://sadit.github.io/SimilaritySearchEngine.jl/)** — prose, for both packages:
  - [Architecture Guide](manual/architecture.qmd): Detailed specifications of engine submodules, concurrency controls, and the on-disk storage layout.
  - [Getting Started Tutorial](manual/tutorials/getting-started.qmd): Step-by-step walkthrough covering dense embeddings, sparse indexing, BM25 text retrieval, filtering, calibration, followers, observers of a project, and whole-dataset operations.
  - [Multilingual Case Study](manual/tutorials/paragraph-search.qmd): Real-world evaluation over Project Gutenberg and Wikipedia paragraph corpora.
  - [Server Manual](manual/server/manual.qmd) and [Server Tutorial](manual/server/tutorial.qmd): the REST API, the job queue, the two command lines, and the error mapping.
  - [Julia Client](manual/server/julia-client.qmd): the engine's functions over the REST API of a remote server.
  - [Node.js Client](manual/server/node-client.qmd): one method per route of the REST API, in TypeScript, for Node.js 22 or later.
- **API Reference**, generated with Documenter.jl from the docstrings of both packages:
  [Engine API](https://sadit.github.io/SimilaritySearchEngine.jl/api/engine.html),
  [Server API](https://sadit.github.io/SimilaritySearchEngine.jl/api/server.html) and
  [Julia client API](https://sadit.github.io/SimilaritySearchEngine.jl/api/client.html).

`publish-docs.sh` builds the reference and publishes it together with the pre-rendered manual.

---

## Testing

Two levels, in both packages: light on every change, full before a release.

```julia
using Pkg
Pkg.test()                          # light   -- engine 1,119 assertions, 7m12s
Pkg.test(test_args=["full"])        # full    -- engine 1,166 assertions, 8m26s
Pkg.test(test_args=["text"])        # only the files named or tagged "text"
```

The times are those of the outer testset, measured on 2026-11-23 with 8 threads (`julia -t 8`). The four suites ran at the same time on one machine of 60 cores.

A run that receives names or tags includes only the test files that match one of them, with their heavy testsets. Each suite lists its files, with their names and tags, in the table `TEST_FILES` of its `runtests.jl`. The server's files are `api/01` to `api/21`, `cli/01` to `cli/08`, `e2e`, `boundary`, `dispatcher` and `config`. The engine's files include `dense`, `text`, `persistence`, `quantized`, `sketches`, `followers` and `events`. `SSE_TEST_SELECT="api/13 jobs"` gives the same selection from the environment. A name that matches no file is an error. `test/selection.jl` implements the selection for both suites.

The Node.js client has its own tests, which need no server: `npm install` and `npm test` in `server/node/`, with Node.js 22 or later. Its tests against a server are `api/21` of the server's full level, which uses the `node` of `SSE_NODE` or of `PATH`.

The split follows the clock, not importance. The engine's full level adds the whole-dataset algorithms, the concurrency stress test, the text testsets that fit a linguistic profile from a corpus, and the resident memory of a quantized project -- everything they cover is covered in the light run too, at a size that runs in about a second each. The server's light level (365 assertions, 37 s, measured on 2026-11-25) covers the boundary with the engine -- wire names to engine types, engine errors to status and exit codes, wire items to engine items -- without starting a server or spawning a subprocess; its full level (1,451 assertions, 9 min, measured on 2026-11-25) adds the HTTP, job, CLI and Julia client end-to-end suites. `SSE_TEST_LEVEL=full` selects the full level from CI.

A skipped testset is named at the end of a light run: a light run that looks identical to a full one is how a suite quietly stops testing something.

---

## License

MIT. See [LICENSE](LICENSE).

---

## The server subpackage

[`server/`](server/) holds `SimilaritySearchServer`: a REST API (Oxygen), two CLIs, an asynchronous job queue with a filesystem spool and telemetry, plus three installable apps (`similarity-search`, `similarity-search-admin`, `similarity-search-serve`). It consumes this engine's public API and nothing below it. The server has no authentication: it listens on `127.0.0.1` by default, and it is meant to be reached through an application or a reverse proxy that decides who can call it.

```julia
using Pkg
Pkg.develop(path=".")            # the engine from this repository
Pkg.activate("server")
Pkg.develop(path=".")            # ... and the server against it
```

Julia 1.12 or later is required by both, and by the server outright: its `[apps]` entries need `Pkg.Apps`, which does not exist before 1.12.

Its documentation is not separate either: the [server manual](https://sadit.github.io/SimilaritySearchEngine.jl/server/manual.html), the [server tutorial](https://sadit.github.io/SimilaritySearchEngine.jl/server/tutorial.html) and the [Server API](https://sadit.github.io/SimilaritySearchEngine.jl/api/server.html) are sections of the same site as the engine's.

### Incompatible Changes in the Server 0.4.0

The server changed from 0.3.0 to 0.4.0 on 2026-12-10, with the engine. It requires the engine
0.4 and RocksDB.jl 1.2. It follows the engine (`PLAN.md` §5.19): a dataset is a tree of
`RocksDB.RocksFS`. Each item says what to change in a client, a script or a working directory
made for 0.3.

**Working directories of 0.3 (2026-12-10).** The dataset `<id>` is a tree at
`<workdir>/datasets/<id>`, with the project in `/project`, the descriptor in `/descriptor.json`
and the operation log in `/oplog/`. Its memory-mapped files are in `<workdir>/datasets/<id>.mapped`.
The file `descriptor.json` and the directory `<id>.followers` do not exist: the followers are
inside the project. The server does not open a dataset of 0.3. `serve` stops at startup with
`CorruptedStorage`, and the message names the directory. A command of `similarity-search` on
such a dataset exits with code 70. Create each dataset again and append its items.

**Bundles (2026-12-10).** A bundle of `dump` has `manifest.toml`, `tree/` and `mapped/`.
`tree/` is the output of `RocksFS.dump`: parts in tar and zstd, and a manifest with the SHA-256
of each part. `mapped/` has the memory-mapped files, and `manifest.toml` has the SHA-256 of each
one. Removed: `manifest.json`, `project/`, `followers/` and `dataset.jsonl`. `load` no longer
applies edited lines: to change the `doc_id` or the `keywords` of an item, delete the item and
append it again. `load` of a bundle of 0.3 exits with code 70. `load` checks every SHA-256
before it writes, and a bundle that fails a check leaves no dataset. The result of a `dump` job
has the `manifest.toml` as a JSON object, with other fields than the `manifest.json` of 0.3.

**A dump of a dataset that changes (2026-12-10).** `dump` holds the tree as it was when the
command opened it. After the copy it reads the dataset again. When the dataset changed, because
a server appended or indexed items, `dump` removes the bundle and exits with code 5. Run it
again when nothing writes to the dataset, or unload the dataset first. In 0.3, `dump` copied the
files of a dataset that a server was writing, without a check.

**`rebuild` and its followers (2026-12-10).** `rebuild` creates each follower of the dataset
again, with its spec and its policy, and the follower processes every item. The option
`--rebuild-followers` is removed. In 0.3, `rebuild` attached the followers to the new project
and left them stale. A follower that `rebuild` cannot open stops the command before anything
changes: a stale follower gives exit code 5, and a follower whose plugin is not loaded gives
exit code 4. `rebuild` loads the plugins of the file of `--config`.

**A dataset is created once (2026-12-10).** `POST /api/v1/datasets` with the id of a dataset
that exists, loaded or not, answers 400 with the kind `InvalidOption`. In 0.3 it answered 201
and wrote the descriptor again. `build` of a dataset that exists exits with code 2. In 0.3 it
wrote over the dataset.

**Operation log (2026-12-10).** The records of `GET /api/v1/datasets/{id}/log` are in the order
of the time also after the server starts again. A record is a file of `/oplog` of the tree. Its
name is the UTC time and a counter of the process. In 0.3 the key was the reading of a clock
that starts again with the machine. The log is part of the tree: `dump` and `load` carry it.

**Errors (2026-12-10).** The engine has the kind `UnknownProject`, of the category `NotFound`:
404 on a route and exit code 4 on a command line. A command of `similarity-search` finds a
dataset by the database of its tree. A directory without a database gives exit code 1, and a
tree without a project gives exit code 4.

**Plugins (2026-12-10).** A kind of follower of a plugin implements
`create_follower_state(spec, leader, store, dir)` and `open_follower_state(spec, leader, store, dir)`.
`dir` is the directory of the follower in the tree of its leader. In 0.3 the fourth argument was
the RocksDB database of the follower. `follower_column_families` is removed.

**Clients (2026-12-10).** The Julia client is 0.3.0 and the Node.js client is 0.3.0: each one
has the error `UnknownProject`. The Python client did not change. No route was added or removed.

### Incompatible Changes in the Server 0.3.0

The server changed from 0.2.0 to 0.3.0 on 2026-12-09, with the engine. It requires the engine
0.3. It follows the engine (`CHANGELOG.md` §5.18): an item is a row of an index, a partition is a
follower, a text dataset keeps the index of its texts and not the texts, and the server has no
tokens. Each item says what to change in a client, a script, a configuration file or a working
directory made for 0.2.

**Tokens and `[auth]` (2026-12-09).** The server has no authentication and no permissions. Every
route answers every request that reaches the port, among them the routes under
`/api/v1/admin/...`, whose paths did not change. The server does not read the `Authorization`
header, and it answers no 401 and no 403. It is meant to be reached through an application or a
reverse proxy that does the authentication: the default host is `127.0.0.1`, and `serve` writes
a warning to its log when it starts with a host that is not a loopback address. Removed:

- the section `[auth]` of `config.toml`: a configuration file that has it stops the server when
  it starts, and the message says to remove it;
- the permissions `read`, `write` and `admin` of a dataset, and the tokens, which were in
  `<workdir>/system_tokens`: the server does not read that directory, and it can be deleted;
- the routes `POST` and `GET /api/v1/admin/tokens`, `DELETE /api/v1/admin/tokens/{token}` and
  `POST /api/v1/admin/tokens/prune`;
- the command `similarity-search add-token`, and the commands `add-token`, `del-token`,
  `prune-tokens` and `log-tokens` of `similarity-search-ctl`;
- the fields `user` and `token_fingerprint` of a record of the operation log
  (`GET /api/v1/datasets/{id}/log` and `similarity-search-ctl log`): a record does not say who
  made the request, and an application that needs it keeps its own log;
- the token of the three clients (see "Clients").

A job has no owner: any caller lists, blocks, resumes, kills and cancels any job, and reads its
result.

**Configuration file (2026-12-09).** The server ignores no section and no key of `config.toml`.
A section or a key that it does not read stops `serve`, its guided menu and
`similarity-search --config` with exit code 1, and the message names it and lists the ones that
exist. The sections are `[paths]` (`workdir`), `[server]` (`host`, `port`, `gzip`,
`gzip_min_bytes`), `[resources]` (`query_threads_pct`, `batch_threads_pct`,
`max_concurrent_queries`), `[followers]` (`check_seconds`) and `[plugins]`. Remove `[auth]`,
`[search]` and the keys `datasets`, `indices` and `spool` of `[paths]` from a file made for 0.2:
the default file of 0.2 had them, and the server read only `[auth]`.

**No field is ignored (2026-12-09).** A field of a request body that the route does not read
answers 400 with the kind `InvalidOption`, and the message names the field and the fields that
the route takes. The same holds for a query parameter on the routes that read query parameters,
for a body that is not a JSON object, and for a body with a field on a route that reads no
body. Before, the server did not read such a field and answered as if it was absent. The
message of a field that this version removed says what replaces it. The command lines follow
the same rule for their input files: a line of `build --input`, of a queries file or of
`dataset.jsonl` with a field that it does not take stops the command with exit code 2 and the
number of the line.

**Working directories and bundles of 0.2 (2026-12-09).** The engine 0.3 does not open a project
of 0.2. `serve` does not start when its working directory has a dataset of 0.2: it stops with
`CorruptedStorage`, and the message names the project. `load` of a bundle of 0.2 exits with
code 70 and leaves no dataset. Create each dataset again and append its items.

**Items (2026-12-09).** An item of `append`, and a line of `build --input`, has `doc_id`,
`keywords` and the payload fields of the kind of its dataset: `vector` in a dense dataset,
`text` in a text dataset, and `indices`, `values` and `dimension` in a sparse dataset. An item
with another field answers 400 with the kind `InvalidOption`, and no item of that request is
stored. `build` exits with code 2 and the number of the line, and it creates no dataset. Before,
every other field was stored in `meta`. A payload field of another kind of dataset is another
field: `text` in an item of a dense dataset, or `vector` in an item of a text dataset, is
refused, and the message says what the dataset indexes. So a file of records that have a `text`
and a `vector` is not the input of a dataset: write one file of items for the text dataset and
one for the dense dataset. An item without what its dataset indexes is refused in the same way.
Before, the server skipped it. `_id` is not a field of an item. Keep the fields of a document in
the storage of the application, and read them with the `doc_id` of a result. Put in `keywords`
the values that a filter or a partition needs, as `field=value`.

| 0.2 | 0.3 |
|---|---|
| `"meta": {"lang": "es"}` in an item | `"keywords": ["lang=es"]` |
| `{"doc_id": "a", "text": "...", "vector": [...]}` appended to a text and to a dense dataset | `{"doc_id": "a", "text": "..."}` to the text dataset, and `{"doc_id": "a", "vector": [...]}` to the dense one |
| `"filter": {"lang": "es"}` | `"filter": {"keywords": "lang=es"}` |
| `"partition_by": "lang"` at creation, `"partition": "es"` in a search | a follower `{"kind": "partition", "source": "keyword_field:lang"}`, and `POST .../followers/{name}=es/search` |
| `"source": "meta:lang"` of a follower | `"source": "keyword_field:lang"` |
| `Authorization: Bearer <token>` and `[auth] enabled = true` | an application or a reverse proxy in front of the server |

**Text datasets (2026-12-09).** A text dataset indexes the `text` of an item and does not store
it. The application keeps the texts, and reads them with the `doc_id` of a result.

- `fetch` of a text dataset returns `_id`, `doc_id` and `keywords`, without `text`.
- `rebuild` of a text dataset is refused with exit code 2. Create the dataset again with
  `build`, from the texts of the application, which also fits a new vocabulary. `rebuild` of a
  dense or a sparse dataset works as before.
- `GET /api/v1/datasets/{id}/vocab` and `describe` report the counters of the queries. They
  measure no documents: `scan` and `sample` answer 400, and the fields `live_*` were removed.

**Fetch (2026-12-09).** A result of `POST /api/v1/datasets/{id}/fetch` has `_id`, `doc_id`,
`keywords` and the vector that was indexed, under the field names of `append`. It no longer has
`refs`, `schema_version` and the fields of `meta`. A `doc_id` that several items have gives one
result per item. Before, it gave the first one. In `exists`, `deleted` is `true` only when every
item with the `doc_id` is deleted.

**Filters (2026-12-09).** A `filter` compares `_id`, `doc_id` and `keywords`. `_id` and `doc_id`
take a value or an object with `eq`, `neq`, `gt`, `gte`, `lt`, `lte`, `in` and `nin`. `keywords`
takes a keyword, a list of keywords, or `{"all": [...], "any": [...]}`. A condition on another
field, a comparison that is not in this list, and a value of another type answer 400. Before, a
filter compared the fields of `meta`.

**Datasets (2026-12-09).** `POST /api/v1/datasets` answers 400 to `meta_schema`, `partition_by`
and `partition_graph_min`, and `GET /api/v1/datasets/{id}` no longer reports them. `build` no
longer has `--partition-by` and `--partition-graph-min`.

**Partitions (2026-12-09).** A dataset has no partitions of its own. Removed:
`GET /api/v1/datasets/{id}/partitions`, `POST /api/v1/datasets/{id}/migrate-partitions`,
`POST .../followers/{name}={value}/calibrate`, `searchbatch --partition`, and the command
`migrate-partitions` of `similarity-search` and `similarity-search-ctl`. `partition` in a
search, a text search or a calibration answers 400, and so does `minrecall` in the search of a
partition. A partition has no graph: the server searches a partition of a dense dataset with an
exact scan of its members. `GET .../followers/{name}/partitions` gives `name` and `items` of
each partition, without `graph`, and the statistics of a partition follower have no `graphs`.

**Followers (2026-12-09).** The sources are `keywords`, `doc_id` and `keyword_field:<field>`,
whose keys are the values `v` of the keywords `<field>=v`. The sources `refs` and `meta:<field>`,
the field `graph_min`, the option `--graph-min` and the policy `on_write` were removed. Use
`on_index` in place of `on_write`.

**Queries files and jobs (2026-12-09).** A line of the queries file of `searchbatch` has the
query of its target and no other field: `{"vector": [...]}`, `{"text": "..."}`, or
`{"keys": [...], "t": 1}` for a keyword follower. A line of the queries file of `hsp` is
`{"vector": [...]}`. A file of items is not a queries file, because its lines have `doc_id` and
`keywords`. A line without its query stops the command. Before, it was skipped. The body of
`POST /api/v1/jobs/{kind}` has the parameters of the kind, or `command` alone.

**Dump bundles (2026-12-09).** A line of `dataset.jsonl` has `_id`, `doc_id`, `keywords` and
`deleted`. It no longer has `schema_version`, `refs` and `meta`, and `load` refuses a line with
another field, with exit code 2 and the number of the line, before it copies anything. `load`
writes the `doc_id` and the `keywords` of each line over the copy of the project. An edited
`doc_id` replaces the earlier one: a fetch by the earlier `doc_id` finds nothing. `load` no
longer mentions `dataset.avro`.

**Errors (2026-12-09).** The engine no longer has `NoIndex`, so no response has that `kind`,
and the clients no longer have that type. The server answers no 401 and no 403.

**Clients (2026-12-09).** No client sends a token: the `token` of `Connection` (Julia), of the
options of `SimilaritySearchClient` (Node.js) and of `SimilaritySearchClient` and
`AsyncSimilaritySearchClient` (Python) was removed. The Julia and the Node.js clients no longer
have `AccessDenied`, `Unauthenticated`, `Forbidden` and `NoIndex`: a 401 or a 403 of a proxy in
front of the server is an `UnexpectedResponse`.

The Julia client is 0.2.0. `DenseItem`, `SparseItem` and `TextItem` take `doc_id` and
`keywords`. `StoredItem` has `_id`, `doc_id`, `keywords` and `payload`, which is the vector of a
dense or a sparse item and `nothing` for a text item. `vocabulary_report` takes no keyword.
Removed: `meta_schema`, `partition_field`, `partition_graph_min`, `partitions` of a dataset,
`migrate_partitions!`, `calibrate!` of a follower view, and the keywords `meta_schema`,
`partition_by`, `partition_graph_min`, `partition`, `graph_min` and `minrecall` of a view.
`partitions` of a follower returns `name` and `items`.

The Node.js client is 0.2.0. Removed: `getPartitions`, `followerCalibrate`, `migratePartitions`,
`createToken`, `listTokens`, `pruneTokens`, `revokeToken`, the options of `getVocab`, and their
types. An item accepts only its declared fields, a `StoredRecord` has no `text`, and `Filter`
has the fields `_id`, `doc_id` and `keywords`.

The Python client is 0.3.0. Removed: `get_partitions`, `migrate_partitions`,
`follower_calibrate`, `create_token`, `list_tokens`, `prune_tokens`, `revoke_token`, the
parameters `meta_schema`, `partition_by`, `partition_graph_min`, `partition`, `graph_min` and
`minrecall`, and `alpha` and `filter` of `hybrid_search`. `ftsearch(index, text, k, filter)` no
longer has `partition` before `filter`, and `ftsearch_fields` takes `filter` and `follower` in
place of `partition`.

### Incompatible Changes in the Server 0.2.0

The server changed from 0.1.0 to 0.2.0 on 2026-11-26, with the engine. It requires the engine
0.2. This list covers the changes since 2026-09-12, the date the server came into this
repository. Each item says what to change in a client, a script or a working directory made for
an earlier commit.

**Routes (2026-09-13).** An operation on one dataset has its route under that dataset.
`/api/v1/simsearch/{id}/X` is now `/api/v1/datasets/{id}/X`, for `append`, `search`,
`ftsearch`, `fetch`, `exists`, `delete` and `calibrate`. `POST /api/v1/simsearch/hybrid_search`
is now `POST /api/v1/search/hybrid`. The old routes have no aliases.

**Identifiers of an item (2026-09-14).** Every response names an item with `doc_id` and `_id`.
`doc_id` is the identifier that the caller gave, and it can be `null`. `_id` is the integer that
the engine assigned. Before, a search result used `id` for the first and `doc_id` for the
second. The response of `fetch` no longer has `id`. `POST /api/v1/datasets/{id}/delete` takes
`_id`. Before, it took that integer under the name `doc_id`.

**Operation log (2026-09-14).** An entry of `GET /api/v1/datasets/{id}/log` has `user` and
`token_fingerprint` in place of `token`. `user` is the name on the token, when the token is
valid. `token_fingerprint` is the first 16 hexadecimal digits of the SHA-256 of the token.
Before, the entry kept the token itself. The server does not rewrite the entries written before
2026-09-14.

**Join groups (2026-11-10).** The server has no join groups. `POST /api/v1/datasets` answers 400
to a request with `fields`, `join_group` or `holds_metadata`, and the error message names what
replaces them. The routes `POST /api/v1/search/group` and `GET /api/v1/datasets/{id}/join_group`
were removed. Until 2026-09-13, the first one was `POST /api/v1/simsearch/ftsearch`. Each text
field is now a dataset of its own. To search several fields with one text, send one `ftsearch`
request to each dataset, as `ftsearch_fields` of the Python client does. A descriptor written
before 2026-11-10 still loads, and the server ignores the three fields.

**Text queries (2026-11-10).** `ftsearch` answers 400 to a `text` that is not a string. The
command `searchbatch` exits with a status other than 0 after an engine error. Before, it exited
with 0.

**Size of a response (2026-11-23).** The server has no result cursors. The route
`/api/v1/cursors/{cursor_id}` was removed, and a request with `page_size` answers 400
`InvalidOption`. Each dataset has a `max_k`, and a request with a larger `k` answers 400
`InvalidOption`. The limit applies to `search`, `ftsearch`, the hybrid search and the searches
of a follower. A dataset created before 2026-11-23 has the default `max_k`, 100.
`POST /api/v1/admin/datasets/{id}/reload` with the body `{"max_k": n}` changes it. The Python
client no longer has `page_size`, `poll_cursor` and `iter_cursor`. The Julia client no longer
has `search_pages`.

**Dump bundles (2026-11-24).** `dump` writes the metadata of the items to `dataset.jsonl`, one
JSON object per item, in place of `dataset.avro`. A program that reads `dataset.avro` from a
bundle has to read `dataset.jsonl`. `load` accepts a bundle with `dataset.avro`. It ignores that
file with a warning, and it restores the metadata from `project/`.

**Datasets of a working directory (2026-11-22).** `serve` opens each dataset with write access.
So the first start of 0.2.0 converts the exact projects of the working directory, as the item
"Exact projects" of [the list of the engine](#incompatible-changes-in-020) says. The conversion
removes the copy of the vectors that a server of an earlier commit reads.
