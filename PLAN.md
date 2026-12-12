# Plan

This file describes the three packages of this repository as they are on 2026-12-10, the
decisions that hold, and the work that is planned. It does not record how the packages reached
this state. [`CHANGELOG.md`](CHANGELOG.md) records that: the commits by date, every design with
its phases and measurements, and the earlier versions of this file. The
[manual](https://sadit.github.io/SimilaritySearchEngine.jl/) describes the behavior in detail.
This file links to it and does not repeat it.

## Development Strategy

### One Repository, Three Packages

| package | directory | what it is |
|---|---|---|
| `SimilaritySearchEngine` | the root | the embedded engine: a library, with no HTTP, no command line and no daemon |
| `SimilaritySearchServer` | `server/` | the REST API, the three command lines, the jobs and the telemetry |
| `SimilaritySearchClient` | `server/julia/` | the Julia client of the REST API |

The packages have separate `Project.toml` files and separate dependencies. On 2026-09-12,
loading the dependencies of the server took 1.32 s and 28 transitive packages. On the same
date, `using SimilaritySearchEngine` took 1.45 s and a first search took 2.3 s. A program that
embeds the engine does not load the dependencies of the server.

The packages are in one repository because they change together. Until 2026-09-12 the engine
and the server were in two repositories. The server was then three breaking changes of the
engine behind, for 20 days, and no test detected it. One CI run now tests the three packages.

The rules that follow from this:

- A change to an exported name, a keyword or an error type of the engine is finished when the
  server compiles and the suites of both packages pass, in the same commit.
- The server is developed against the engine of this repository:
  `julia --project=server -e 'using Pkg; Pkg.develop(path=".")'`.
- Each package is released on its own. The server declares a `[compat]` range on the engine,
  as it does for any other dependency.
- The client depends on HTTP.jl and JSON.jl only. It never depends on the engine or on the
  server. It declares its own copy of the error types of the engine, and the light suite of
  the server checks that the two lists are equal.
- No `Manifest.toml` is committed. The three packages require Julia 1.12 or later, because the
  `[apps]` entries of the server need `Pkg.Apps`.

### Errors

The engine raises typed errors: `EngineError` and its subtypes, in `src/errors.jl`. Each type
belongs to one of four categories: `InvalidRequest`, `NotFound`, `ConflictingState` and
`StorageFailure`. The engine does not know HTTP status codes or exit codes. Each consumer maps
the categories to its own codes:

| category | HTTP status | exit code |
|---|---|---|
| `InvalidRequest` | 400 | 2 |
| `NotFound` | 404 | 4 |
| `ConflictingState` | 409 | 5 |
| `StorageFailure` | 500 | 70 |

A Julia program catches the type that it needs. No code classifies an error by the text of
its message: the category is the contract, and the message is for people. A new error type of
the engine needs a type with the same name and the same category in the Julia client
(`server/julia/src/errors.jl`) and in the Node.js client (`server/node/src/errors.ts`).

### The Users of the Engine

The engine is written for a Julia program that has it as a dependency and nothing else. The
server is one consumer of the engine, and it is not the only one. The tutorial "Getting
Started" and the paragraph-search case study are written for a program that uses the engine
directly.

- The exports of `SimilaritySearchEngine` are a public API. Programs outside this repository
  call them.
- A breaking change of an export has a cost for those programs. While the version is 0.x, a
  breaking change is allowed. It goes with a version bump and a note in the README.
- The submodules `IndexEngine`, `Persistence`, `Project` and `Schema` are not the public API.
  The server calls some of their functions. A function that a user of the package needs is
  exported from `SimilaritySearchEngine`. A function that only the server needs is not
  exported.

### Defaults

Defaults are on the public surface of the engine, its exports, and nowhere below it. A
function below that surface takes every argument explicitly, positional and keyword.
`test/policy.jl` checks this rule. It parses `src/` with the parser of Julia, and it fails with
the file and the name of each function below the surface that has a default.

A default on an internal function gives a second answer to the same question, in a second
place. Before 2026-08-25, `create_project` took `distance=nothing` and `create_engine` took
`distance=SqL2()`, and a conditional expression decided which of the two applied. In the same
way, `fit_profile` of the engine set `verbose` to `false` by default, and the method of
TextSearch sets it to `true`.

Since issue #2 (2026-11-21), the defaults of a project are in the constructors of its spec.
`DenseVectors()` has the distance `SqL2()`, the index `Graph(minrecall=0.9)` and the storage
`Float32Vectors()`. Every function below `create_project` receives a complete spec.

There are two exceptions:

- A qualified definition, such as `Base.show` or `TextSearch.fit_profile`, follows the
  signature of the function that it extends.
- A public constructor of a public type is on the public surface, for example
  `TextItem(text; doc_id=nothing)`.

Not checked yet: the rule by the direction of the call. A function whose callers are all in
this repository should have no default, also when it is in a submodule that the server calls.
`test/policy.jl` checks whether a function is exported, not who calls it. A check by caller
needs a decision for each function.

### Documentation

One site documents the three packages. The prose is in `manual/`, as Quarto pages. The
reference is generated by `docs/make.jl` from the docstrings of the packages. `AGENTS.md` has
the rules for writing the prose and for rendering the pages. A change that a user can see is
finished when the page that describes it is updated.

### How This File Is Kept

This file describes one date, and it is cleaned from time to time so that it stays short. A
cleanup does these steps:

1. It moves to `CHANGELOG.md` the text that is no longer a plan: a design that was built, an
   item that was finished, a decision that was replaced. The text moves without changes.
2. It adds the commits since the previous cleanup to "Commits by Date" in `CHANGELOG.md`.
3. It rewrites "State on 2026-12-10" and "Planned Work" for the date of the cleanup, and it
   puts that date in the heading of the first one.
4. For each design that moved, it replaces each reference `PLAN.md §5.N` in the code, the
   tests and the manual with `CHANGELOG.md §5.N`.

Each design has a number of the form §5.N, and it keeps that number when it moves to
`CHANGELOG.md`. The numbers start with 5 because the first designs were subsections of section
5 of the first specification. A new design takes the next number. The last number used is
§5.19, so the next design is §5.20. The code cites a design by its number: `PLAN.md §5.19`
while it is in this file, and `CHANGELOG.md §5.19` after the cleanup that moves it.

A design is written in this file before it is implemented. The user decides the open questions
of a design before its phases start.

Cleanups: 2026-11-24, the first one; 2026-12-10, the second one.

## State on 2026-12-10

**Read §5.19 first.** The design "A Project Is a Directory of a Tree" was built on 2026-12-10,
after this section was written. It changed how a project, a follower and a dataset of the
server are stored, and the versions: the engine and the server are 0.4.0, and the Julia client
and the Node.js client are 0.3.0. The next cleanup rewrites this section. Until then, "As
built" of §5.19 and the two lists "Incompatible Changes in 0.4.0" of the README say what the
packages do. Both require RocksDB.jl 1.2. The suites on 2026-12-10, with 8 threads, Julia
1.13.3 and RocksDB.jl 1.2.0: engine 1,091 of 1,091 in 2 min 55 s; server, full, 1,610 of 1,610
in 4 min 24 s; Julia client 70 of 70; Node.js client 65 of 65 without a server.

The versions are 0.3.0 for the engine, 0.3.0 for the server, 0.2.0 for the Julia client, 0.2.0
for the Node.js client and 0.3.0 for the Python client. The engine and the server changed to
0.3.0 on 2026-12-09, with the design "The Engine Keeps Rows" (`CHANGELOG.md` §5.18). The README
says what a program written for 0.2 has to change, in "Incompatible Changes in 0.3.0" and in
"Incompatible Changes in the Server 0.3.0". On 2026-12-10 the version 0.3.0 is in the branch
`dev-0.3`, and the branch `master` has 0.2.0.

### Engine

A **project** is a directory with a RocksDB database and memory-mapped files for dense
vectors. `create_project(workdir, id, spec)` creates one. The spec says what the project holds:

- `DenseVectors(distance; index, storage)`. The index is `Graph(; minrecall)`, a
  `SearchGraph`, or `Exhaustive(; parallel)`. The storage is `Float32Vectors()`,
  `Quantized(SQ(bits); rotation, keep_vectors)` or
  `Sketched(hyperplanes; bits, rerank, keep_vectors)`.
- `SparseVectors(dimension, distance)`, with an `InvertedFile`.
- `TextDocuments(model; index)`, with the index `BM25()` or `VectorSpace(; distance)` and a
  text profile.

The engine opens the projects that this version writes, and no other. `open_project` refuses a
project that has a column family of an earlier version, with `CorruptedStorage`. Such a project
is created again, and its items are appended again.

An item is a **row** of an index. A row has an `_id`, a `doc_id`, `keywords`, and what is
indexed: a vector, or the tokens of a text. The engine assigns the `_id`, and a client never
sets it. The caller gives the payload and, optionally, `doc_id` and `keywords`:

- `doc_id` has an index in a column family, and it does not have to be unique.
- `keywords` are stored and not indexed. A keyword follower indexes them. A value that a filter
  or a partition needs is a keyword of the form `field=value`.
- The engine keeps no other field of a document, and it keeps no text. An application keeps its
  documents in its own storage, and it reads them with the `doc_id` of a result.

`append_items!` checks every item of a batch before it stores one. What follows depends on the
kind of project:

- **Dense and sparse projects.** `append_items!` stores the items and makes them durable.
  `index!` adds the stored items to the index. An exact dense project and a sparse project index
  each item when it is appended.
- **Text projects.** `append_items!` holds the items in memory. `index!` indexes them as one
  block, and it writes the block and the records of the items in one batch. A process that
  stops between the two calls loses the items appended since the last `index!`. While an item
  is pending, `fetch_items` and `exists` find it, a search does not return it, and
  `delete_item!` raises `PendingBacklog`. `discard_pending!` drops the pending items.
  `close_project!` writes a warning when it drops pending items.

`fetch_items` returns the row and its payload. The payload of an item of a text project is
`nothing`. `delete_item!` marks an item as deleted, and a search skips it. `close_project!`
compacts the database after a session that wrote.

The searches are `search`, `searchbatch` and `ftsearch`, with `filter`, `candidates` and
`stats`. A filter is a function of the record of a row, `record -> Bool`.
`Schema.matches_filter(record, filter)` evaluates a filter that is written as a dictionary, over
`_id`, `doc_id` and `keywords`. It raises `InvalidOption` for another field, for a comparison
that it does not know, and for a value of another type. `calibrate!` tunes the beam search of a
graph for a target recall. `allknn`, `fft`, `dnet`, `neardup`, `closestpairs` and
`bichromatic_kclosestpairs` work over a whole project. `vocabulary_report(h; texts)` measures
the texts that the caller gives against the vocabulary of a text project.

A **follower** is a dataset that organizes the items of another dataset, its **leader**. It
reads the items of the leader and does not copy them. It accepts no direct writes, and it is
stored in its own RocksDB database, under `<leader>.followers/`.

- The kinds are `PartitionFollower(source; disjoint)` and `KeywordFollower(source; distance)`.
  A plugin can add kinds.
- The key sources are `Keywords()`, `KeywordField(name)` and `DocId()`. The keys of
  `KeywordField("lang")` are the values `v` of the keywords `lang=v`. A plugin can add key
  sources.
- A policy says when a follower processes the new items of its leader: `OnIndex()`, the
  default, `Periodic(; seconds, items)` or `Manual()`.
- `posting_list(h, key; limit)` reads a list of a keyword follower, a text project or a sparse
  project.

A **partition** restricts a search to the items that have one value of a key. A partition
exists only as a part of a partition follower. `open_follower(h, "name=value")`, with the name
of the follower and one value of the key, returns the view of one partition, and `search` and
`ftsearch` take it. The leader is a dense or a text
project. A partition has no graph: a partition of a dense leader is searched with an exact scan
of its members, which reads the vectors of the leader. `calibrate!` of a view raises
`UnsupportedOperation`.

**Events.** `append_items!` and `index!` report the items that became searchable as one event,
`ItemsIndexed(sp, ep)`, per call. The observers added with `observe!` receive it. The followers
are observers of their leader. An error of an observer is written to the log, and the call of
the leader returns.

Where to read more: `manual/architecture.qmd` and the tutorial "Getting Started"
(`manual/tutorials/getting-started.qmd`).

### Server

`similarity-search-server serve` answers the REST API and runs the jobs.

- **Datasets.** A dataset is one project of the engine, with one index, and a `descriptor.json`
  that holds `index_kind`, `distance`, `created_at`, `edit_correction` and `max_k`. A dense
  dataset takes a `storage` object.
- **Routes.** 38 routes are under `/api/v1`, plus `/healthz`, `/readyz` and `/metrics`. They
  cover the datasets, the items, the searches (`search`, `ftsearch`, and
  `/api/v1/search/hybrid` with reciprocal rank fusion), the followers, the jobs and the
  plugins. Three of them are under `/api/v1/admin`: the collection of old jobs, and the unload
  and the reload of a dataset.
- **No authentication.** The server has no tokens and no permissions. It answers every request
  that reaches its port. It is meant to be reached through an application or a reverse proxy
  that decides who can call it. The default host is `127.0.0.1`, and `serve` writes a warning
  to its log when its host is not a loopback address.
- **Strict requests.** A field of a request body or a query parameter that the route does not
  read answers 400 with the kind `InvalidOption`, and the message names the field. An item has
  `doc_id`, `keywords` and the payload fields of the kind of its dataset, and no other field.
  The message of a field that 0.3.0 removed says what replaces it.
- **Items of a text dataset.** A text dataset keeps the index of its texts and not the texts.
  A fetch returns no text, and `rebuild` of a text dataset is refused.
- **Partitions.** A partition is searched through the routes `search` and `ftsearch` of its
  follower. The source of a follower over a keyword field is written `keyword_field:<field>`.
- **Size of a response.** A search answers its `k` results in one response. `k` is limited by
  `max_k` of the dataset, 100 by default. `max_k` is set when the dataset is created, and the
  reload route changes it. The server has no cursors. The listings use `offset` and `limit`.
- **Compression.** A response of at least 1,024 bytes is compressed with gzip when the request
  accepts gzip (`[server] gzip` and `gzip_min_bytes`). The result of a job is sent in parts.
- **Jobs.** The kinds are `allknn`, `fft`, `neardup`, `hsp`, `dump` and `load`. A job is a
  subprocess that runs a command of `similarity-search`, and its state is a file in a spool
  directory. `[resources] batch_threads_pct` (20 by default) sets how many jobs run at once
  and how many threads each one has. `max_concurrent_queries` limits the searches that run at
  once. A job has no owner.
- **Telemetry.** Each dataset has an operation log. A record has the time, the operation, the
  elapsed time and the distance computations. It does not say who made the request. `/metrics`
  reports counters in the format of Prometheus.
- **Followers.** `serve` opens the followers of each dataset. A task processes the periodic
  followers every `[followers] check_seconds` seconds, 10 by default.
- **Plugins.** `[plugins]` of `config.toml` loads Julia modules that add kinds of follower and
  key sources.
- **Configuration.** The sections of `config.toml` are `[paths]` (`workdir`), `[server]`
  (`host`, `port`, `gzip`, `gzip_min_bytes`), `[resources]` (`query_threads_pct`,
  `batch_threads_pct`, `max_concurrent_queries`), `[followers]` (`check_seconds`) and
  `[plugins]`. A section or a key that the server does not read stops `serve`.
- **Bundles.** `dump` writes a bundle with `project/`, `followers/`, `dataset.jsonl` and
  `manifest.json`. `dataset.jsonl` has the record of each item, one JSON object per line, with
  `_id`, `doc_id`, `keywords` and `deleted`. `load` restores a bundle under a new id, and it
  refuses a line with another field.

Where to read more: `manual/server/manual.qmd` and the server tutorial
(`manual/server/tutorial.qmd`).

### Command Lines

| command line | installed app | what it does |
|---|---|---|
| `similarity-search` | `similarity-search` | commands that run in the process of the caller, over a working directory |
| `similarity-search-ctl` | `similarity-search-admin` | administration of a running server, over HTTP |
| `similarity-search-server` | `similarity-search-serve` | `serve` |

- `similarity-search` has 17 commands: `build`, `searchbatch`, `allknn`, `fft`, `neardup`,
  `hsp`, `closestpair`, `describe`, `rebuild`, `dump`, `load`, `postings`, `follower-create`,
  `follower-list`, `follower-sync`, `follower-rebuild` and `follower-delete`. A command that
  writes a dataset exits with code 5 when another process, such as a server, holds the dataset.
  A line of an input file with a field that the command does not take stops the command with
  exit code 2 and the number of the line.
- `similarity-search-ctl` has `list`, `stats`, `log`, `jobs` (`queue`, `result`, `block`,
  `resume`, `kill`, `gc`), `dump`, `load`, `plugins`, `followers`, `follower-create`,
  `follower-sync`, `follower-rebuild` and `follower-delete`.
- Each of the three has `interactive`. It asks for each argument with the menus of
  `REPL.TerminalMenus` and runs the same command as the arguments would. It refuses to start
  without a terminal.

### Clients

No client sends a token, because the server has none.

- **Julia.** `SimilaritySearchClient` 0.2.0, in `server/julia/`. Its functions have the names
  and the result types of the engine: `create_project`, `append_items!`, `search`, `ftsearch`,
  `hybrid_search`, the followers, the jobs and `plugins`. It has no administration functions.
  Its page is `manual/server/julia-client.qmd`.
- **Python.** Version 0.3.0, in `server/python/similarity_search/`, with `client`,
  `async_client`, `jobs.run_job` and `fields.ftsearch_fields`. `stress_client.py` sends
  requests to a server. The repository has no tests of the Python client. Its changes are
  checked by hand against a server: on 2026-12-09, `stress_client.py` and the code of the server
  tutorial ran against a server of 0.3.0.
- **Node.js.** `similarity-search-client` 0.2.0, in `server/node/`. It is written in
  TypeScript, and it needs Node.js 22 or later. It has the shape of the Python client, with a
  method for each route, and the error classes of the engine. Its page is
  `manual/server/node-client.qmd`. It is not published on npm.

The Julia client and the Node.js client declare their own copies of the error types of the
engine. The light suite of the server checks that each list equals the list of the engine.

### Tests

| suite | assertions | time | measured |
|---|---:|---:|---|
| engine, light | 988 | 2 min 51 s | 2026-12-09 |
| server, light | 434 | 23 s | 2026-12-09 |
| server, full | 1,533 | 4 min 23 s | 2026-12-09 |
| Julia client, without a server | 69 | | 2026-12-09 |
| Node.js client, without a server | 65 tests | | 2026-12-09 |
| Node.js client against a server, inside `api/21` of the server | 11 tests | | 2026-12-09 |

Every suite passed without a failure. The runs used 8 threads and Julia 1.13.3. The full level
of the engine suite was not measured for 0.3.0. The measurements before 0.3.0 are in
`CHANGELOG.md`, "PLAN.md from 2026-11-24 to 2026-12-10". CI runs for the branch `master` and for
a pull request to it, so it did not run for 0.3.0 while 0.3.0 is in the branch `dev-0.3`.

The test files of `cli/` run the commands of `similarity-search` in the test process since
2026-11-24. A job still runs its command in a new Julia process.

The server has a precompile workload since 2026-11-25 (`server/src/precompile_workload.jl`). The
precompilation of the package runs 13 commands of `similarity-search` on 300 items: the two
`build` commands of a dense and of a text dataset, the two `searchbatch` commands, `describe`,
`allknn`, `fft`, `neardup`, `hsp`, `closestpair`, `rebuild`, `dump` and `load`. The package image
keeps the compiled code, so a job compiles less. Measured on 2026-11-25, with the server 0.2.0,
each command took 3.0 to 5.0 s in a new process with the workload, and 8.2 to 23.8 s without it.
The precompilation of the server took 46 s instead of 6 s. These times were not measured again
for 0.3.0. The preference `precompile_workload = false`, in `server/LocalPreferences.toml`, turns
the workload off. The light job of CI uses it: the light level starts no subprocess. The test
file `precompile` checks the exit codes of the workload, and it is skipped when the workload is
off.

`Pkg.test(test_args=["jobs", "api/17"])` runs only the files with those names or tags
(`TEST_FILES` in each `runtests.jl`). The full suite of the server runs before a release, and
before a commit that changes the job model, the dispatcher or the shared test server.

### Documentation

- `manual/architecture.qmd` and the tutorials of `manual/tutorials/` describe the engine.
- `manual/server/manual.qmd`, `manual/server/tutorial.qmd`, `manual/server/julia-client.qmd`
  and `manual/server/node-client.qmd` describe the server and the clients.
- `docs/make.jl` generates the reference of the three packages.
- The rendered manual is committed under `manual/docs/`. Its nine pages were rendered for 0.3.0
  on 2026-12-09, with Quarto 1.9.38. `publish-docs.sh` publishes it with the reference.

## Planned Work

The design in progress is §5.19, "A Project Is a Directory of a Tree" (2026-12-10). The designs
§5.17, a client for Node.js, and §5.18, "The Engine Keeps Rows", were built, and the cleanup of
2026-12-10 moved them to `CHANGELOG.md`.

### §5.19. A Project Is a Directory of a Tree (design, 2026-12-10)

Status: designed on 2026-12-10. The user answered its three questions on the same date.
The six phases were built on 2026-12-10, and "As built" says what differs from the proposals.

Since 0.3.0 the engine keeps rows and their index (`CHANGELOG.md §5.18`). On disk, a project
is still a RocksDB database of its own, with nine column families, and memory-mapped files
beside it. Each follower is one more database. An application that keeps its documents in a
tree of `RocksDB.RocksFS` (RocksDB.jl 1.1.0) then has its tree, one database for each project
and one for each follower. Each database has its own log, its own caches and its own lock, and
the application cannot write a document and its rows in one place, list them with one tool, or
dump them in one format.

This design stores a project as a directory of a RocksFS tree. The owner of the tree decides
what else the tree holds. The version of the engine and of the server becomes 0.4.0.

#### Decided (the user, 2026-12-08 and 2026-12-09)

1. **A project is a directory of a RocksFS tree.** The owner of the tree opens the tree and
   gives it to the engine. One tree can hold many projects and the files of the application.
2. **A follower is inside the directory of its leader.**
3. **The vectors and the codes of a dense project stay in memory-mapped files**, outside the
   tree.
4. **The engine writes with the batch of RocksFS**, which checks each path. It has no batch
   that skips the checks.
5. **No earlier layout is read**, as in §5.18. A project of 0.3 is created again.

#### Measured before the design (2026-12-09)

Two projects were copied twice: with the keys and the column families of 0.3, and as paths of
one tree. They were a text project of 342,668 documents and the rows of a dense project of
79,389 items. The machine had two Xeon processors and an XFS disk. One thread was used, and
the page cache was warm.

| measure | column families | tree |
|---|---:|---:|
| disk, text project, compacted | 469 MB | 477 MB |
| disk, text project, document vectors in files of 1,024 | | 406 MB |
| disk, rows of the dense project | 5.9 MB | 6.0 MB |
| open the text project and read every document vector | 3.8 s | 5.2 s |
| the same, document vectors in files of 1,024 | | 3.4 s |
| one BM25 query, posting lists read from the base | 277 ms | 0.29 ms more |
| read 100 rows by `_id` | 0.58 ms | 0.71 ms |
| write 1,000 rows, with the entry of each `doc_id` (median of four runs) | 9.3 to 10.0 ms | 22 to 29 ms |
| add 1,000 documents to the BM25 index (median of four runs) | 1.9 to 2.8 s | 2.8 to 3.9 s |

The two write rows were measured after RocksFS changed its checks to one pass per batch. The
BM25 runs differ more between runs than between layouts: the same paths written without
checks took 1.8 to 4.0 s. These numbers are of copies of the data, not of the engine running
on a tree. Phase 4 measures the engine.

#### Proposed

1. **Two forms of each call.**
   - `create_project(fs, dir, spec; runtime)` and `open_project(fs, dir; runtime)` take a tree
     that the caller opened and a directory of it, such as `"/collections/laws/dense"`. The
     project is read-only when the tree is read-only. `close_project!` does not close the
     tree.
   - `create_project(workdir, dataset, spec; runtime)` and
     `open_project(workdir, dataset; read_only, runtime)` stay. They open the tree at
     `<workdir>/<dataset>` and use its directory `/project`. `close_project!` closes that
     tree.
2. **The layout of a project.** Every name below is under the directory of the project.

   | path | contents | in 0.3 |
   |---|---|---|
   | `layout.txt` | the number of this layout, `1` | none |
   | `rows/<_id>.json` | the row, as JSON | `records` |
   | `docid/<doc_id>/<_id>.id` | empty | `idx_docid` |
   | `fields/<name>.jls` | one saved field: the spec, the profile, the deleted ids, the generation, the names of the followers, the state of the index | `engine` |
   | `postings/<token>.u32` | the posting list of a token | `invfile_postings` |
   | `docvecs/<first _id>.dv` | the document vectors of at most 1,024 consecutive items | `invfile_docvecs`, one key per item |
   | `adjacency/<_id>.u32` | the neighbors of an item of a graph | `searchgraph_adj` |
   | `sparse/<block>.jls` | a block of sparse vectors | `sparse_db` |
   | `followers/<name>/…` | a follower, with `fields/`, and `table/<name>.part`, `members/<_id>.u32` and `postings/<partition>/<token>.u32`, or `items/<_id>.keys`, for its kind | a database under `<leader>.followers/` |

   The values keep the bytes of 0.3, except three: `docvecs`, `adjacency`, whose lists are
   `UInt32` values without the `Serialization` library, and the file of a partition in
   `table/`, which also holds the name of the partition.
3. **Names.** A number is written with 10 decimal digits, with zeros on the left, so the
   order of the paths is the order of the numbers. A `doc_id` and the name of a partition are
   escaped: a byte that is not a letter, a digit or `-` becomes `_` and its two hexadecimal
   digits, and an empty string becomes `_`. RocksFS has no limit for the length of a name.
   The name of a file has an extension, which says what its bytes are, and the name of a
   directory has no dot (decision 4 of 2026-12-10, below; the first form of this proposal
   had neither rule, and it kept `.` in an escaped name).
4. **Document vectors in files of at most 1,024 items.** `index!` writes the vectors of the
   items that it indexes in new files, and it never writes a file again. A project is opened
   by reading all of them, and the files are smaller on disk and faster to read than one path
   per item (table above).
5. **The mapped files.** The mapped files of a project of the tree at `<base>` are in the
   directory `<base>.mapped/<dir>/` of the file system, with the names of 0.3. For the second
   form of the calls that is `<workdir>/<dataset>.mapped/project/`. The order in which the
   engine writes the mapped files and the rows does not change.
6. **The mark of the layout.** `create_project` writes `layout`. `open_project` raises
   `CorruptedStorage` for a directory without it or with another number. The second form
   raises `CorruptedStorage`, with the message about an earlier version, for a database that
   RocksFS refuses to open because of its column families.
7. **The operation log leaves the engine.** `cf_op_log` is of the server, and the engine only
   opens it. The server writes its log under `/oplog/` of the tree of the dataset. A name is
   the UTC time and a counter of the process. A key of 0.3 is the text of `time_ns()`. That
   clock counts from an arbitrary moment, on Linux from the start of the machine, so the
   records of two runs of the server can be out of order.
8. **Compaction.** `close_project!` compacts today. With the first form it does not: the
   owner of the tree compacts it. With the second form it compacts the tree, as today.
9. **A follower** keeps its position, its generation and its policy. `drop_follower!` and a
   rebuild remove its directory with one range deletion. `follower_dir` is removed.
10. **The server.** A dataset is a tree at `<workdir>/datasets/<id>`: the project in
    `/project`, the descriptor in `/descriptor.json` and the operation log in `/oplog/`. The
    lock of a dataset is the lock of its tree, so a job is still a process of its own, and a
    command that writes a dataset that a server holds still exits with code 5.
11. **Nothing new is needed in RocksFS.** A later version can add the compaction of one
    directory, for proposal 8.
12. **`open_project` creates nothing, and `create_project` writes over nothing** (added while
    building, 2026-12-10). In 0.3, `open_project` of a directory without a project created the
    default dense project, and `create_project` wrote a new spec over a project that existed.
    Now the first raises the new error `UnknownProject`, a `NotFound`, and the second raises
    `InvalidOption`. `delete_project!` removes a project, its followers and its mapped files,
    in both forms.
13. **The directories of large values are mount points** (added after the measurement of
    phase 4, 2026-12-10): `postings` and `docvecs` of a text project, `sparse` of a sparse
    project, and `postings` of a partition follower of a text project. A mount point is a
    directory with a column family of its own. "As built" has the measurement that asked for
    it. **Withdrawn on the same date**: with the names of decision 4 of 2026-12-10, a write
    makes no seek, and the mount points changed only the time of the compaction. The engine
    makes no mount point, and the owner of a tree can make one.

#### Decided (the user, 2026-12-10)

1. **One tree for each dataset of a working directory**, as proposal 10 says. The alternative
   was one tree for the working directory. With it, one process writes all the datasets, and
   the job `load` and the commands `build` and `rebuild` run inside the server, or with the
   server stopped.
2. **The bundle of `dump` has `tree/` and `mapped/`.** `tree/` is the output of
   `RocksFS.dump`: parts in tar and zstd, and a manifest with the SHA-256 of each part.
   `mapped/` has the mapped files and their SHA-256. `dataset.jsonl` is removed: each row is a
   JSON file inside a part. `load` no longer applies edited lines. To change a row, the caller
   deletes the item and appends it again.
3. **0.3.0 is not released.** This design is built on the branch `dev-0.3`. The branch is
   merged into `master` when 0.4.0 is complete, so an application migrates once.

4. **A name says whether it is a file or a directory** (the user, 2026-12-10, after the
   measurement of phase 4). RocksFS 1.1 kept the rule "a path is a file or a directory, never
   both" with reads of the base at every write, and those reads cost the time that phase 4
   measured. The user proposed a rule of names in their place, for RocksDB.jl 1.2.0: the name
   of a file is a stem, a dot and an extension of 1 to 16 letters or digits, and the name of a
   directory has no dot. A path is then a file or a directory by its text, and a write reads
   nothing. The engine follows it: each file of a project has an extension, and the dot is
   escaped in a `doc_id` and in the name of a partition. This replaces decision 4 of
   2026-12-09 ("the engine writes with the batch of RocksFS, which checks each path"): the
   batch of 1.2.0 checks the text of each path and nothing else.

#### Phases

1. A script measures the engine 0.3.0 on a text project of at least 300,000 documents and on a
   dense project: open, query, append with `index!`, and disk. The script stays in the
   repository.
2. `Project` and `Persistence` on paths, with the two forms of the calls, the mark of the
   layout and the files of document vectors. The suite of the engine passes.
3. The followers inside the leader. The suite of the engine passes.
4. The script of phase 1 measures again. The design goes on when no measure is worse than the
   table above predicts, or when the user accepts the difference.
5. The server and the command lines: the datasets as trees, the descriptor, the operation
   log, the bundles and the jobs. The clients change only if a route changes.
6. The manual (`manual/architecture.qmd` and the pages of the server), the tutorials, and
   "Incompatible Changes in 0.4.0" in the README.

#### As built

**Phase 1 (2026-12-10).** `benchmarks/storage.jl` measures a text project and a dense project
through the public API, so it runs on both versions. `benchmarks/README.md` has the options,
what each row measures, and the tables. The data were 342,668 texts and 79,389 vectors of
dimension 1,024.

**Phases 2 and 3 (2026-12-10).** They were built together: the code of a follower opened a
database of its own, so it could not stay while the project moved.

- `src/tree.jl` is new. It has the type `Tree.Dir`, the names (`number_name`, `escape_name`)
  and the calls that read and write the files. No other module builds a path.
- `src/project.jl` and `src/persistence.jl` were written again over `Tree`. `Project` keeps the
  rows and the entries of `doc_id`. Each store of `Persistence` is a directory.
- The handle has `dataset` and `mapped`, and no `workdir` or `dir`.
- A follower is in `followers/<name>` of its leader. Removed: `follower_dir`,
  `attach_follower!`, the field `leader` of a follower, and `follower_column_families`. A kind
  of follower receives its directory, a `Tree.Dir`, in place of a database.
  `rebuild_follower!` builds the follower again in its own directory: one batch removes what
  the directory holds and writes the fields at position 0. A process that stops in the middle
  leaves a follower that is behind its leader, which the next `sync!` completes.
- Four writes became one batch each: a new project (the mark of the layout, the spec, the
  generation and the first state), a block of a text index with its rows, a range of links of
  a graph with `graph_len`, and `save_fields!`. The rows of one `append_items!` of a dense or a
  sparse project are one batch too. Before, each row was a write of its own.
- Proposal 12: `UnknownProject`, the refusal of `create_project`, and `delete_project!`.
- Removed from the engine: `Schema.be_key`, and the records of `dataset.jsonl`
  (`Persistence.DumpRecord`).
- The engine depends on the `Serialization` library, which RocksDB.jl used for it before.

**Phase 4 (2026-12-10): the mount points.** The first run of the script on 0.4.0 did not
finish in 30 minutes, against 6 minutes for 0.3.0. The first four blocks of 10,000 documents
took 3 s each, as in 0.3.0, and the blocks after them took 36 to 140 s. A profile of the
seventh block had 93 % of its samples in one call: the seek with which RocksFS checks that a
new file is not a directory. A block writes 10,000 rows and 10,000 entries of `doc_id`. Each
one is a new file, and the seek read, in each file of the column family, the block of the next
key. The posting lists and the files of document vectors were in the same column family, and
one of them is a block of megabytes.

Two remedies were measured on the first seven blocks. With `postings` and `docvecs` as mount
points, a block took 2.6 to 3.0 s. With the same writes and no check of RocksFS, a block took
2.3 to 2.6 s. The mount points were built (proposal 13): they need no change in RocksFS, and
the engine keeps the batch that checks (decision 4). A mount point stays after its files are
removed, so `Tree.exists` is true only when a file is under a directory.

The measurement of 2026-12-09 did not show this. It wrote 1,000 documents to a base that was
compacted, and it did not build a project from the start.

**Phase 4, the result (2026-12-10).** Two runs of each version, with 8 threads. Other
processes were running on the machine, and the times of two runs of one version differ by up to
20 %.

| measure | 0.3.0 | 0.4.0 |
|---|---:|---:|
| text: build of 337,668 documents in blocks of 10,000 | 106 to 108 s | 121 to 122 s |
| text: disk after the build | 700 MB | 341 MB |
| text: open read-only | 4.6 to 5.1 s | 2.8 to 3.0 s |
| text: `ftsearch`, per query | 260 to 289 ms | 236 to 239 ms |
| text: `fetch_items` of 100 `_id`s | 1.6 ms | 1.7 to 1.8 ms |
| text: `fetch_items` of 100 `doc_id`s | 4.9 ms | 5.2 ms |
| text: append 1,000 documents and `index!` | 1.5 to 1.6 s | 2.1 s |
| dense: append 1,000 items | 12 ms | 23 ms |
| dense: open read-only | 175 to 192 ms | 145 to 156 ms |
| dense: `fetch_items` of 100 `doc_id`s | 1.8 to 2.5 ms | 1.9 ms |

Two measures are worse, and the table "Measured before the design" predicted both: an append
to a text project, and the rows of an append to a dense project. The build of the text project
takes 13 % more, which that table did not have. The lookup of a `doc_id` took 7.8 ms for 100
in the first run of 0.4.0, with two walks of keys for each one; with one walk it takes 5.2 ms.
These numbers are of RocksFS 1.1, with the mount points. The user saw them on 2026-12-10, said
that a slower write was not a concern, and asked whether the checks of RocksFS were needed:
the next part has what followed.

**Phase 5 (2026-12-10).** The server is 0.4.0, and the Julia client and the Node.js client are
0.3.0, with the error `UnknownProject`. The Python client did not change.

- `server/src/dataset_tree.jl` (module `DatasetTree`) keeps the descriptor in
  `/descriptor.json` and the operation log in `/oplog/` of the tree of a dataset. The name of
  a record is the UTC time and a counter of the process, with 10 digits.
- A bundle has `manifest.toml`, `tree/` and `mapped/`. The manifest is TOML, with the SHA-256,
  the rows and the bytes of each mapped file. `load` checks every SHA-256 before it writes.
- `dump` refuses a dataset that changed while it was copied, with exit code 5. It reads the
  dataset again after the copy and compares the rows and the mapped files.
- `rebuild` creates each follower again. `--rebuild-followers` is removed.
- `POST /api/v1/datasets` and `build` refuse an id that exists.
- The README has "Incompatible Changes in 0.4.0" and "Incompatible Changes in the Server
  0.4.0".

**After phase 4 (2026-12-10): the names of RocksFS 1.2, and no mount points.** The user saw
the result of phase 4 and decided the rule of names (decision 4 of 2026-12-10). RocksDB.jl
1.2.0 has it, with 377 tests, and it was committed and pushed on 2026-12-10 (`372fe9c`). The
engine gives each file an extension and escapes the dot in the names of directories. The
operation log of the server names a record `<UTC time>-<counter>.json`.

The script of phase 1 ran four times on RocksFS 1.2, twice with the mount points and twice
without them. `benchmarks/README.md` has every row.

| measure | 0.3.0 | 0.4.0, mount points | 0.4.0, no mount points |
|---|---:|---:|---:|
| text: build of 337,668 documents | 106 to 108 s | 114 to 121 s | 119 to 120 s |
| text: `close_project!` after the build | 9.5 to 10.1 s | 7.8 to 8.9 s | 13.3 to 15.2 s |
| text: disk after the build | 700 MB | 342 MB | 342 MB |
| text: open read-only | 4.6 to 5.1 s | 2.8 to 2.9 s | 2.8 to 2.9 s |
| text: `ftsearch`, per query | 260 to 289 ms | 219 to 258 ms | 215 to 234 ms |
| text: `fetch_items` of 100 `doc_id`s | 4.9 ms | 5.0 to 6.1 ms | 4.8 to 4.9 ms |
| text: append 1,000 documents and `index!` | 1.5 to 1.6 s | 1.9 to 2.1 s | 1.8 to 2.0 s |
| dense: append 1,000 items | 12 ms | 11 to 12 ms | 11 to 13 ms |

The mount points change one measure, the compaction at `close_project!`. So proposal 13 was
withdrawn: the engine makes no mount point, a tree of the caller gets no column family that
the caller did not make, and a deleted project leaves nothing. The owner of a tree can still
mount a directory of a project before it creates the project, and `Tree.exists` is true only
when a file is under a directory, so such a directory is not taken for a project.

An append to a dense project takes the time of 0.3.0 again. The build of a text project takes
11 % to 13 % more than in 0.3.0, and an append to it 18 % to 32 % more. The checks of RocksFS
were not the cause. The cause is not found: it is Known Work.

**Found while building, and not changed.**

- `open_project` does not compare the rows of a dense project with its mapped vectors.
  `append_items!` writes the rows and then flushes the vectors, as in 0.3. A process that
  stops between the two leaves more rows than vectors. An exact project then opens, and its
  next append uses the `_id`s of those rows again. A graph project raises `BoundsError` at
  open. With more vectors than rows, both open, and the extra items have no `doc_id`.
  Changed by §5.20 on 2026-12-11.
- `dump` does not detect one case: a quantized or sketched dataset without `keep_vectors`,
  when an append wrote its rows before the dump opened the tree and flushed its vectors after
  the dump finished.
- The server counts the rows of a dataset with lookups of the files of `rows/`, with the
  names of the layout. The engine has no function that returns the number of rows of a project
  that is not open.
- Each search of the server writes one record of the operation log, and a write takes the
  writer lock of the tree. This was not measured with searches at the same time.
- The operation log has no limit of size, as in 0.3.
- RocksFS has no function that removes a mount point. A mount point that the owner of a tree
  made for a project stays after the project is deleted, without files.
- The build of a text project and an append to it take more time than in 0.3.0 (the table
  above). A profile of a block on RocksFS 1.2 was not made.

**Phase 6 (2026-12-10).** Seven pages of the manual were rendered with Quarto 1.9.38:
`architecture`, `index`, the tutorials `getting-started` and `paragraph-search`, and the pages
`manual`, `julia-client` and `node-client` of the server. After the names of RocksFS 1.2 and
the removal of the mount points, the first five were written and rendered again, and the
example projects of the paragraph tutorial were built again. The reference of Documenter
builds without a missing docstring or a broken reference, with the modules `Tree` and
`DatasetTree`.

**Pending (2026-12-10).** The commit. The registration of RocksDB.jl 1.2.0: until it is in the
registry, the engine resolves that version from a local path. The user said on 2026-12-10 that
the slower writes of phase 4 were not a concern.

#### Known and not changed by this design

- The values under `fields/` and `sparse/` are written with the `Serialization` library of
  Julia. The manual of Julia does not promise that a later version of Julia reads
  them. A dump holds them as they are.
- A handle of a read-only tree sees the tree as it was when the tree was opened. To see newer
  rows, the caller opens the tree and the project again.
- All the projects of one tree share the writer lock of the tree. Two projects that index at
  the same time take turns to write their batches.

### §5.20. The Rows and the Vectors of a Dense Project (design, 2026-12-11)

Status: proposed on 2026-12-11. The user answered its two questions on the same date ("Decided"
below). Built on the same date ("As built"), committed as `321da0f`.

#### The problem

§5.19, "Found while building, and not changed", lists it. A dense project keeps its rows in the
tree and its vectors in a memory-mapped file outside the tree. `append_items!` writes the rows of
a call in one batch of the tree, and then appends the vectors to the file and flushes it. The two
writes are not one write.

- A process that stops between the two leaves more rows than vectors. `open_project` takes the
  number of items from the file of vectors, so the extra rows are not items of the engine. The
  next `append_items!` gives their `_id`s to new items. It writes the new rows over the old ones,
  but the entries `docid/<doc_id>/<_id>.id` of the old rows stay. A lookup of an old `doc_id` then
  returns the row of another item.
- A graph project in that state raises `BoundsError` when it is opened.
- An exception in the middle of a call does the same without a crash. The `finally` of
  `append_items!` writes the rows of the items that the engine took. The vectors of those items
  are written after the `finally`, so they are not written.
- A process that stops after the vectors and before the rows cannot happen today, because the
  rows are written first. With the order of this design it can, and a follower stops at an item
  without a row: `_leader_item` raises `CorruptedStorage`.

The other kinds of project do not have the problem. A text project writes its rows and its index
in one batch at `index!` (§5.18). A sparse project keeps its objects in the tree. The codes of a
quantized project are written at `index!`, after its rows exist.

An application that writes documents and rows can mark its writes and repeat them after a
crash. It cannot repair the engine's numbering from outside: it does not know which `_id`s the
engine will give again.

#### Proposed

1. **The batch of the rows is the commit point of a call.** `append_items!` of a dense project
   appends the vectors of the call to the file and flushes it first. Then it writes the rows of the
   call in one batch of the tree. The same batch writes the field `rows`: the number of rows of
   the project after the call. An item exists when its row exists.
2. **An exception in the middle of a call stores the items before it whole.** The engine has
   taken those items in memory, and it has no function that drops them. So the call writes their
   vectors and then their rows, in the order of proposal 1, and raises the exception again. Today
   the whole batch is checked before the loop (`_check_item`), so this case is rare.
3. **`open_project` compares the two numbers.** `n` is the number of vectors: the length of the
   file, or, in a quantized project, the encoded vectors plus the staged ones (the count that
   `_open_quantized_engine` already makes). `r` is the field `rows`.
   - `n == r`: the project opens as today.
   - `n > r`: the last `n - r` vectors have no rows. A process stopped between the two writes
     of a call. The engine uses the first `r` vectors, and the next call writes over the space of
     the others ("Decided", 1).
   - `n < r`: rows without vectors. Only a lost or damaged file of vectors leaves this.
     `open_project` raises `CorruptedStorage`, with both numbers.
4. **A follower never reads an item without a row**, because no item has more than its row
   (proposals 1 and 3). The check in `_leader_item` stays.
5. **The layout number goes from 1 to 2** (`Project.LAYOUT`). A project of layout 1 has no
   field `rows`, and the engine does not guess it from the files of `rows/`: no earlier layout
   is read (§5.18, §5.19). 0.4.0 is not released, so the version stays 0.4.0. The projects of
   layout 1 are created again.
6. **Tests.** A test seam stops `append_items!` after the vectors and before the rows, as an
   error raised between the two writes. Then the project is opened for writing and read-only:
   for an exact project of `Float32` vectors, a graph project and a quantized project, with a
   follower. The checks: the number of items, the rows, the `doc_id` lookups, a search, the
   position of the follower, and the `_id` of the next item. A second test writes a row with no
   vector and checks the `CorruptedStorage` of proposal 3. A third raises an exception in the
   middle of a call and checks that the items before it have their rows and their vectors, and
   that the project opens again with them.

#### Decided (the user, 2026-12-11)

The design asked two questions. The user answered both on 2026-12-11.

1. **The vectors without rows are not used, and their space is used again.** The user: «hay que
   reusar ese espacio, es decir, guardar el número de indexados añadidos consolidados y reusar el
   espacio si es necesario (creo que esto evita modificar SimilaritySearch)». The two options
   proposed were to shorten the file (with a new function of SimilaritySearch.jl) or to mark the
   vectors deleted. What is built:
   - The field `rows` is the number of committed items. The engine keeps it in the handle and
     uses it as the number of vectors. It does not use the length in the header of the file.
   - `open_project` loads the first `r` vectors of the file. A vector after `r` is not read.
   - `append_items!` writes the vector of the item `r + j` at the position `r + j` of the file.
     While that position is inside the length of the file, it writes over the old vector with
     `setindex!`, which `MMapMatrixDatabase` already has. After the length of the file, it appends.
     No `_id` is lost, and SimilaritySearch.jl does not change.
   - A read-only open does the same and writes nothing.
   - In a quantized project, `r` counts the encoded vectors and the staged ones. The staged
     vectors start at `raw_offset + 1`, so the engine uses the first `r - raw_offset` vectors of
     the file of staged vectors.
2. **A field `repaired` of the handle** says how many vectors of the file `open_project` did not
   use: 0 when none. The caller reads it. Nothing is written to the log.

#### Not changed by this design

- A dump of a quantized or sketched project without `keep_vectors`, when an append wrote its
  rows before the dump opened the tree and flushed its vectors after the dump finished (§5.19,
  "Found while building"). With proposal 1 the vectors are flushed first, so this case changes
  to vectors without rows in the dump, and proposal 3 handles it when the dump is loaded.

#### As built (2026-12-11)

- `src/project.jl`: `LAYOUT` is 2.
- `src/embedded.jl`:
  - `create_project` writes the field `rows` = 0 of a dense project in the batch of the new
    project.
  - `append_items!` writes the vectors of the call (`_write_vectors!`) in its `finally`, and then
    the batch of the records with the field `rows`. An exception in the loop therefore stores
    the items before it, as proposal 2 says.
  - `_open_project` opens the file of vectors of every dense project in one place. It reads
    `rows`, and it raises `CorruptedStorage` when the field is missing. `_use_committed_vectors!`
    sets the length of the file to the committed vectors, as decision 1 says. After the engine
    is built, a size other than `rows` raises `CorruptedStorage` with both numbers.
  - The handle has the field `repaired`.
  - `_STOP_AFTER_VECTORS` is the seam of the tests: it raises an error after the vectors of a
    call and before its records.
- The length of the file is the field `n` of `SimilaritySearch.MMapMatrixDatabase`. Setting it
  in memory is enough: `length`, `getindex` and the loading of the vectors stop at it, the next
  append writes from `n + 1` inside the space that the file already has, and `flush` writes `n`
  to the header. This is how no function of SimilaritySearch.jl was added.
- `test/rows_and_vectors.jl`. For an exact project of `Float32` vectors, a graph project, a
  quantized project that keeps its vectors and one that does not, each with a partition
  follower:
  - a call stopped after its vectors;
  - then a read-only open and a writable open: `repaired` is 5, 10 items, no record of the
    stopped call, a search;
  - the follower brought up to date;
  - the call again, which takes the `_id`s 11 to 15;
  - an open after it, with nothing to repair;
  - the field `rows` set to 20, which raises `CorruptedStorage`.

  A second test checks that the length of an `MMapMatrixDatabase` is its field `n`, and fails
  if SimilaritySearch.jl keeps it in another way.
- `test/tree.jl`: the mark is 2, and the marks 0 and 1 are refused.
- Not tested: an exception in the middle of a call (proposal 2). `_check_item` checks every
  item before the loop, and no input makes `IndexEngine.add_item!` fail after it.
- `manual/architecture.qmd`: a section "The Rows and the Vectors of a Dense Project", the mark
  2 in the table of the layout, the batch of the records with `:rows`, and the refusal of layout
  1. Rendered again on its own.

### §5.21. Where an Open Project Writes Its Status Lines (design, 2026-12-12)

Status: proposed and decided by the user on 2026-12-12 ("Decided" below). Built on the same date
("As built").

#### The problem

Every context that the engine builds for a project carries an `InformativeLog` of
SimilaritySearch.jl that writes to `stderr` (`IndexEngine._engine_logging`). So every
`append_items!` and `index!` prints status lines such as `LOG add! sp=1 ep=1 n=1 mem=…`. A
program that keeps many projects, and appends a few items to each, fills its log with them, and
it has no way to turn them off: `create_project` and `open_project` do not take the option, and
the internal keyword `log_io` only adds a second destination.

The restore of a sparse project builds its own context (`build_sparseinvertedfile`), with the
same reporter on `stderr`.

#### Proposed

1. **`Runtime` takes `log_io`.** `Runtime(; log_io=stderr)`: the stream of the status lines of
   the project. `nothing` writes none. The default writes them to the `stderr` of the moment
   `Runtime()` is called, as today. Like the other fields of `Runtime`, it is not saved, and each
   open decides it again. `create_project` and `open_project` take it through their keyword
   `runtime`.
2. **Every context of the project uses it.** `IndexEngine._engine_logging(on_change, log_io)`
   gives no reporter for `nothing` and one `InformativeLog(log_io)` for a stream, in place of one on
   `stderr` plus an optional second one. Every `create_engine` and `restore_engine`, the engines
   of the followers, and the restore of a sparse project receive it.
3. **The observers do not change.** `log_io` cannot change what is persisted (`on_change` is a
   separate slot, as today).

#### Decided (the user, 2026-12-12)

The option is a keyword of `create_project` and `open_project`, `stderr` by default as today,
and `nothing` silences it. It goes in `Runtime`, the keyword that both functions already take
for the options that are not saved.

#### As built (2026-12-12)

- `src/embedded.jl`: `Runtime` has the field `log_io`, `stderr` by default. `_create_project`,
  every `restore_engine` of `_open_project` and `_open_quantized_engine` pass `runtime.log_io`.
- `src/index_engine.jl`: `_engine_logging` gives no reporter for `nothing` and one
  `InformativeLog(log_io)` for a stream. `build_sparseinvertedfile` takes the keyword `log_io`,
  without a default, as the policy test asks of internal functions.
- The followers build no engine of their own, and the search contexts write no status line, so
  nothing else changed.
- `test/log_io.jl`: for an exact, a graph, a quantized, a sparse and a text project, a create,
  an append, an index, a close, an open and another append, with `log_io=nothing` (no line on
  `stderr`), with an `IOBuffer` (the lines there, none on `stderr`) and with the default (the
  lines on `stderr`).
- `test/runtests.jl` listed `rows_and_vectors.jl` twice since `321da0f`; once now.
- `manual/architecture.qmd`: `log_io` among the options of `Runtime`. Rendered again on its own.

### Known Work, Not Scheduled

1. **A second evaluation for `Quantized`.** `Sketched` scores `rerank * k` candidates again
   with the kept vectors. `Quantized` has no second evaluation (issue #1).
2. **The whole spec over HTTP.** The server takes `index_type`, `distance`, `dimension` and a
   nested `storage` object. It does not accept the nested form `{"dense": {...}}` of issue #2.
3. **Skipping an item that a follower cannot process.** A follower stops at such an item
   (§5.12, "Decided after phase 5", decision 3). Skipping it changes no `_id`.
4. **Delaying the fitting of an encoder in the server.** The first `append` of a quantized or
   sketched dataset fits the encoder on the vectors of that request (§5.14). The manual says to
   send enough vectors in the first request.
5. **A binary format of results** (§5.16, decision 3). It was postponed on 2026-11-23.
6. **More kinds of event** (§5.15). `ItemsStaged` and `ItemsDeleted` are added when a consumer
   needs them. Other consumers: counters for the telemetry, a notification to another system,
   and observers added by a plugin.
7. **The check of defaults by caller** ("Defaults" above).
8. **The correction of a token by edit distance sometimes finds nothing.** It happens on a text
   project that was just indexed. Measured on 2026-12-09 with the engine alone: with 8 threads,
   2 of 60 trials returned no result for `ftsearch(h, "Frankenstien", 10)` after indexing 200
   paragraphs with `Runtime(edit_correction=true)`. With 1 thread, 0 of 80 trials failed. In a
   failing project `ftexplain` is empty and a second search is also empty, so the structure
   that `_query_pipeline` builds with `TextSearch.derive_edits` lacks the correction. The cause
   was not found. The failure is older than 0.3.0: the test `api/02` of the server failed for it
   2 times in about 15 runs (§5.18, "Known and not changed").
9. **The name of the installed application of `similarity-search-ctl`.** `server/Project.toml`
   names it `similarity-search-admin`. The two other command lines are `similarity-search`,
   installed with the same name, and `similarity-search-server`, installed as
   `similarity-search-serve`. One name per command line needs a decision.

### Possible Later Work

The designs recorded most of these as "not in this version". None of them is planned.

- A partition follower of a sparse project; the intersection of two partitions (§5.9, §5.10).
- A follower of a follower; a follower in another working directory or on another server; the
  propagation of deletes to a follower; a log of changes (§5.11, §5.12).
- A job over a follower, such as `allknn` over one partition (§5.12).
- Processing an `OnIndex` follower outside the request of `append`, if a measurement shows that
  the follower takes most of the time of `append` (§5.12).
- A route of queries for a plugin kind; loading a plugin while `serve` runs; plugins in a job
  (§5.13).
- A route that runs several searches in one request, if a measurement shows that the round
  trips matter next to the time of the searches (§0, item 11).
- `SlurmExecutor`: jobs that run on SLURM with the same commands (§5.5).
- Serving projects of other directories (discussed on 2026-11-26, not from a design). The server
  serves the datasets of one directory, `<workdir>/datasets/`. The case discussed was the four
  projects of ReposMx in its `data/index/engine/`. There are two forms: one server process for
  several directories, or one process per directory. Both forms need:
  - Opening a project in the layout `<dir>/<name>` without `descriptor.json`. The CLI already
    opens this layout (`_open_handle`). `edit_correction` and `max_k` come from the configuration.
  - Read-only directories. Another process, such as the indexing of ReposMx, writes them. The
    engine needs an error type for a write on a read-only handle. Today RocksDB raises its own
    error, and the server answers `500`. The server refuses `DELETE` there, because it removes
    the directory. It also refuses `build`, `load`, `rebuild` and followers.
  - A `reload` after the other process writes the projects.

  One process for several directories also needs:
  - A table from dataset id to directory, project name and read-only flag. It replaces the
    paths `joinpath(app.workdir, "datasets", id)` of `server.jl`, which are 8.
  - A table of directories in `config.toml`. Since 0.3.0, `[paths]` has the key `workdir` only,
    and the reader refuses a key that it does not know.
  - A prefix of dataset ids per directory, because two directories can hold projects with the
    same name.
  - Jobs that receive the directory and the project name of their dataset.

  One process shares the threads, the port and `/metrics`. Separate processes keep apart the
  pauses of the garbage collector, crashes, restarts, the version of the engine and the plugins.
  Each separate process needs its own port. Its threads are set by hand, so that the sum does
  not exceed the cores. To serve ReposMx over HTTP with its ranking,
  `POST /api/v1/datasets/{id}/ftsearch` also needs `policy`, a query as a list of tokens, and
  `candidates`. The `ftsearch` of the engine accepts the three since 2026-11-10 (`cc5e336`). The
  route reads only `text`, `k` and `filter`.

## Open Questions

1. **Does a request collector add anything over the limit of concurrent searches?** §2 of the
   first specification proposed a channel of pending requests and a pool of worker tasks. The
   server has a semaphore. The metrics `simsearch_queries_waiting` and
   `simsearch_query_wait_seconds_total` answer the question (§0, item 9).

The section numbers in this file without a file name (§0, §2, §5.10, ...) are sections of
`CHANGELOG.md`.
