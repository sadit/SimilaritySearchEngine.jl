# Plan

This file describes the three packages of this repository as they are on 2026-11-24, the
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
| `SimilaritySearchServer` | `server/` | the REST API, the three command lines, the jobs, the tokens and the telemetry |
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
(`server/julia/src/errors.jl`).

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
3. It rewrites "State on 2026-11-24" and "Planned Work" for the date of the cleanup.
4. For each design that moved, it replaces each reference `PLAN.md §5.N` in the code, the
   tests and the manual with `CHANGELOG.md §5.N`.

Each design has a number of the form §5.N, and it keeps that number when it moves to
`CHANGELOG.md`. The numbers start with 5 because the first designs were subsections of section
5 of the first specification. A new design takes the next number. The last number used is
§5.18, so the next design is §5.19. The code cites a design by its number: `PLAN.md §5.17`
while it is in this file, and `CHANGELOG.md §5.17` after the cleanup that moves it.

A design is written in this file before it is implemented. The user decides the open questions
of a design before its phases start.

Cleanups: 2026-11-24, the first one.

## State on 2026-11-24

**Read §5.18 first.** The design "The Engine Keeps Rows" was built on 2026-12-09, after this
section was written, and it removed part of what the section describes: `meta`, `refs`, the
partitions inside a project, the graphs of the partitions, `OnWrite()`, the text that a text
project stored, and the tokens of the server. The next cleanup rewrites this section. Until
then, "As built" of §5.18 and the two lists "Incompatible Changes in 0.3.0" of the README say
what the packages do.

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

An item has an `_id`, which the engine assigns. A client never sets an `_id`. The caller gives
the payload and, optionally, `doc_id`, `keywords`, `refs` and `meta`:

- `doc_id` has an index in a column family, and it does not have to be unique.
- `keywords` are metadata. The engine stores them and does not index them. A keyword follower
  indexes them.
- `meta` is a JSON object. A `MetaSchema` declares the type of some of its fields. A declared
  field is checked when an item is appended, and a filter compares it in its type. No field of
  `meta` is indexed, except a partition field.

`append_items!` stores items and makes them durable. `index!` adds the stored items to the
index. An exact dense project and a sparse project index each item when it is appended.
`delete_item!` marks an item as deleted, and a search skips it. `close_project!` compacts the
database after a session that wrote.

The searches are `search`, `searchbatch` and `ftsearch`, with `filter`, `candidates` and
`stats`. `calibrate!` tunes the beam search of a graph for a target recall. `allknn`, `fft`,
`dnet`, `neardup`, `closestpairs` and `bichromatic_kclosestpairs` work over a whole project.

A **partition** restricts a search to the items that have one value of a key. A partition is
either inside a project (`PartitionBy`, `declare_partition!`), or a partition follower.
`migrate_partitions!` moves the first form to the second. A dense partition with at least
`graph_min` members has its own graph. A smaller dense partition is searched with an exact
scan. `DEFAULT_PARTITION_GRAPH_MIN` is 4096.

A **follower** is a dataset that organizes the items of another dataset, its **leader**. It
reads the items of the leader and does not copy them. It accepts no direct writes, and it is
stored in its own RocksDB database, under `<leader>.followers/`.

- The kinds are `PartitionFollower(source; disjoint, graph_min)` and
  `KeywordFollower(source; distance)`. A plugin can add kinds.
- The key sources are `Keywords()`, `Refs()`, `DocId()` and `MetaValue(name)`. A plugin can add
  key sources.
- A policy says when a follower processes the new items of its leader: `OnIndex()`, the
  default, `Periodic(; seconds, items)` or `Manual()`. `OnWrite()` is another name of
  `OnIndex()`.
- `posting_list(h, key; limit)` reads a list of a keyword follower, a text project or a sparse
  project.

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
  dataset takes a `storage` object, and any dataset takes a `meta_schema`.
- **Routes.** 45 routes are under `/api/v1`, plus `/healthz`, `/readyz` and `/metrics`. They
  cover the datasets, the items, the searches (`search`, `ftsearch`, and
  `/api/v1/search/hybrid` with reciprocal rank fusion), the followers, the jobs, the tokens and
  the plugins.
- **Size of a response.** A search answers its `k` results in one response. `k` is limited by
  `max_k` of the dataset, 100 by default. `max_k` is set when the dataset is created, and the
  reload route changes it. The server has no cursors. The listings use `offset` and `limit`.
- **Compression.** A response of at least 1,024 bytes is compressed with gzip when the request
  accepts gzip (`[server] gzip` and `gzip_min_bytes`). The result of a job is sent in parts.
- **Jobs.** The kinds are `allknn`, `fft`, `neardup`, `hsp`, `dump` and `load`. A job is a
  subprocess that runs a command of `similarity-search`, and its state is a file in a spool
  directory. `[resources] batch_threads_pct` (20 by default) sets how many jobs run at once
  and how many threads each one has. `max_concurrent_queries` limits the searches that run at
  once.
- **Tokens.** `[auth] enabled` is false by default. A permission is `operation:dataset`, with
  the operation `read`, `write` or `admin`. `similarity-search add-token` creates the first
  token.
- **Telemetry.** Each dataset has an operation log. A record has the user, the fingerprint of
  the token, the elapsed time and the distance computations. `/metrics` reports counters in the
  format of Prometheus.
- **Followers.** `serve` opens the followers of each dataset. A task processes the periodic
  followers every `[followers] check_seconds` seconds, 10 by default.
- **Plugins.** `[plugins]` of `config.toml` loads Julia modules that add kinds of follower and
  key sources.
- **Bundles.** `dump` writes a bundle with `project/`, `followers/`, `dataset.jsonl` and a
  manifest. `dataset.jsonl` has the metadata of each item, one JSON object per line. `load`
  restores a bundle under a new id.

Where to read more: `manual/server/manual.qmd` and the server tutorial
(`manual/server/tutorial.qmd`).

### Command Lines

| command line | installed app | what it does |
|---|---|---|
| `similarity-search` | `similarity-search` | commands that run in the process of the caller, over a working directory |
| `similarity-search-ctl` | `similarity-search-admin` | administration of a running server, over HTTP |
| `similarity-search-server` | `similarity-search-serve` | `serve` |

- `similarity-search` has `build`, `searchbatch`, `allknn`, `fft`, `neardup`, `hsp`,
  `closestpair`, `describe`, `rebuild`, `dump`, `load`, `add-token`, `postings`,
  `migrate-partitions` and the commands of followers. A command that writes a dataset exits
  with code 5 when another process, such as a server, holds the dataset.
- `similarity-search-ctl` has `list`, `stats`, `log`, `jobs` (`queue`, `result`, `block`,
  `resume`, `kill`, `gc`), the commands of tokens, `dump`, `load`, `plugins`,
  `migrate-partitions` and the commands of followers.
- Each of the three has `interactive`. It asks for each argument with the menus of
  `REPL.TerminalMenus` and runs the same command as the arguments would. It refuses to start
  without a terminal.

### Clients

- **Julia.** `SimilaritySearchClient`, in `server/julia/`. Its functions have the names and
  the result types of the engine: `create_project`, `append_items!`, `search`, `ftsearch`,
  `hybrid_search`, the followers, the jobs and `plugins`. It has no administration functions.
  Its page is `manual/server/julia-client.qmd`.
- **Python.** `server/python/similarity_search/`, with `client`, `async_client`,
  `jobs.run_job` and `fields.ftsearch_fields`. `stress_client.py` sends requests to a server.
  The repository has no tests of the Python client. Its changes are checked by hand against a
  server: the last check was on 2026-11-23, with httpx 0.28.1.
- **Node.js.** `similarity-search-client`, in `server/node/`, since 2026-11-24 (§5.17). It is
  written in TypeScript, and it needs Node.js 22 or later. It has the shape of the Python client,
  with a method for each route, and the error classes of the engine. Its page is
  `manual/server/node-client.qmd`. It is not published on npm.

### Tests

| suite | assertions | time | measured |
|---|---:|---:|---|
| engine, light | 1,119 | 7 min 12 s | 2026-11-23, before phase 9c |
| engine, light | 1,130 | | 2026-11-23, after phase 9c |
| engine, full | 1,166 | 8 min 26 s | 2026-11-23, before phase 9c |
| server, light | 321 | 29 s | 2026-11-23 |
| server, full | 1,385 | 38 min 11 s | 2026-11-23 |
| server, full | 1,450 | 12 min 41 s | 2026-11-24, with the commands of `cli/` in the test process |
| Julia client, without a server | 63 | | 2026-11-23 |
| server, light | 351 | | 2026-11-24, after §5.17 |
| server, light | 364 | 36 s | 2026-11-25 |
| server, light | 365 | 37 s | 2026-11-25, with the precompile workload of the server |
| server, full | 1,451 | 8 min 54 s | 2026-11-25, with the precompile workload of the server |
| Node.js client, without a server | 72 tests | | 2026-11-24, Node.js 22.23.5 and 24.22.3 |
| server, `api/21` (Node.js client against a server) | 7, over 12 tests of Node.js | 3 min 40 s | 2026-11-24 |

The times were measured with 8 threads. The test files of `cli/` run the commands of
`similarity-search` in the test process since 2026-11-24. Before, each command started a new
Julia process, and `cli/01` to `cli/06` took 21 min 54 s of the 38 min. On 2026-11-24 they took
2 min 0 s. Three tests still run the real binary, in `cli/01` and `cli/02`. `cli/05` runs it for
the errors of ArgParse, which call `exit()`.

The server has a precompile workload since 2026-11-25 (`server/src/precompile_workload.jl`). The
precompilation of the package runs 13 commands of `similarity-search` on 300 items: the 9 kinds of
job, `searchbatch` of a dense and of a text dataset, and `describe`. The package image keeps the
compiled code, so a job, which runs its command in a new Julia process, compiles less. Measured on
2026-11-25, each command took 3.0 to 5.0 s in a new process with the workload, and 8.2 to 23.8 s
without it. The text `build` took 19.8 s, against 41.9 s. The full suite took 8 min 54 s, against
12 min 41 s, and `api/04` took 44 s, against 2 min 2 s. The precompilation of the server takes 46 s
instead of 6 s, and 66 s in a test run, which uses `--check-bounds=yes`. The package image has
29.5 MB instead of 2.5 MB. `using SimilaritySearchServer` takes 3.0 s instead of 2.6 s.

The workload does not compile the graph of the query expansion of a text dataset. TextSearch.jl
builds that graph for a vocabulary of more than 4096 tokens, and a workload of that size adds about
10 s to the precompilation. The preference `precompile_workload = false`, in
`server/LocalPreferences.toml`, turns the workload off. The light job of CI uses it: the light
level starts no subprocess. The test file `precompile` checks the exit codes of the workload, and
it is skipped when the workload is off.

`Pkg.test(test_args=["jobs", "api/17"])` runs only the files with those names or tags
(`TEST_FILES` in each `runtests.jl`). The full suite of the server runs before a release, and
before a commit that changes the job model, the dispatcher or the shared test server.

### Documentation

- `manual/architecture.qmd` and the tutorials of `manual/tutorials/` describe the engine.
- `manual/server/manual.qmd`, `manual/server/tutorial.qmd` and
  `manual/server/julia-client.qmd` describe the server and the clients.
- `docs/make.jl` generates the reference of the three packages.
- The rendered manual is committed under `manual/docs/`. `publish-docs.sh` publishes it with the
  reference.

## Planned Work

The design in progress is §5.18, "The Engine Keeps Rows" (2026-12-09). §5.17, a client for
Node.js, was built on 2026-11-24, and the next cleanup moves it to `CHANGELOG.md`.

### §5.17. A Client for Node.js (design, 2026-11-24)

Status: designed on 2026-11-24, and phases 10a and 10b built on the same date. It was item 10
of "Known Work". The user decided the shape of the API, the language, the installation of Node.js
and the four questions of the design on 2026-11-24.

#### What exists

- **The Python client** (`server/python/`) is one class, `SimilaritySearchClient`, with one
  method per route. Each method returns the parsed JSON of the response. An error response
  raises `httpx.HTTPStatusError`, so a caller reads the `kind` of the body itself. It has no
  method for `GET /api/v1/datasets/{id}/vocab`, and `create_dataset` does not take `dimension`
  or `edit_correction`. The repository has no tests of it.
- **The Julia client** (`server/julia/`) has the names and the result types of the engine. It
  raises an error class for each `kind` of the engine (`NotFound`, `WrongDimension`, ...). The
  light suite of the server checks that it has every error of the engine, and `api/17` tests it
  against a server.
- **§8.4 of `CHANGELOG.md`** (2026-08) proposed an ES module over `fetch`, plain objects, a
  `runJob` helper, cursors and a later Avro mode. The cursors and the Avro file were removed on
  2026-11-23 (§5.16).
- **Node.js on the development machine.** Until 2026-11-24 the `node` in `PATH` was v12.4.0,
  the package `nodejs` of miniconda, which has no `fetch`. On 2026-11-24 Node.js 24.22.3 was
  installed in `~/bin/node-v24.22.3-linux-x64`, the package of miniconda was removed, and
  `~/.local/bin` has links to `node`, `npm`, `npx` and `corepack` of Node.js 24.

#### Decided (2026-11-24)

1. **The shape of the Python client.** A class, `SimilaritySearchClient`, with one method per
   route. The methods have the names of the Python client in camelCase: `createDataset`,
   `search`, `ftsearch`, `submitJob`. Every method is `async`, because `fetch` is.
2. **TypeScript.** The sources are in `src/*.ts`. `tsc` compiles them to ES modules and `.d.ts`
   files in `dist/`. The package has no dependency at run time. Its development dependencies
   are `typescript` 7.0.2 and `@types/node` 24.19.2, published on 2026-07-08 and 2026-10-09.
3. **Node.js 22 or later.** `fetch` exists in Node.js 18 and later. Node.js 18 and 20 ended
   their support on 2025-04-30 and 2026-04-30.
4. **Errors with the names of the engine**, as in the Julia client.
5. **The names of the fields are those of the wire**, in snake_case, in the options of a method
   and in the responses: `createDataset({ id, index_kind, max_k })`, `result.doc_id`. A response
   cannot be translated to camelCase, because the metadata of an item has the names of the user.
   The TypeScript clients of OpenAI and Anthropic keep the names of their wire too.
6. **The name is `similarity-search-client`**, free on npm on 2026-11-24. It is not published in
   this version. A user installs it with `npm install <path to server/node>`.
7. **No `package-lock.json` in the repository**, as no `Manifest.toml` is committed.
   `package.json` fixes the exact versions of the two development dependencies, and CI runs
   `npm install`.
8. **A test against a server** in the full suite of the server, `api/21` below.

#### Design

The package is in `server/node/`, next to the two other clients.

**Requests.** `new SimilaritySearchClient(url, { token, timeout, fetch })`. `url` is the root of
the server, `http://127.0.0.1:8080` by default. `token` is sent as `Authorization: Bearer
<token>`. `timeout` is in milliseconds, 60,000 by default, and `0` waits without a limit. `fetch`
replaces the global `fetch`, and the tests use it to answer without a server. A path segment,
such as a dataset id or a follower name, is escaped with `encodeURIComponent`. The `fetch` of
Node.js asks for gzip and decompresses the response, so the client does nothing for §5.16.

**Responses.** A method returns the parsed JSON of the response. `src/types.ts` declares an
interface for each response that the server manual documents. `metrics()` returns the text of
Prometheus. `getJobResult(jobId)` returns the text of the file of the job, because the format
depends on the kind of job, as in the Python client.

**Vectors.** A method that takes a vector accepts `number[]`, `Float32Array` or any
`ArrayLike<number>`, and sends it as a JSON array.

**Methods.** One for each route. The new ones, which the Python client does not have, are marked.

| group | methods |
| :--- | :--- |
| control | `healthz`, `readyz`, `metrics` |
| datasets | `createDataset` (with `dimension` and `edit_correction`, new), `listDatasets`, `getDataset`, `deleteDataset`, `getLog`, `getVocab` (new), `getPartitions` |
| items and searches | `append`, `search`, `ftsearch`, `hybridSearch`, `fetch`, `exists`, `deleteItem`, `calibrate`, `postingList` |
| followers | `createFollower`, `listFollowers`, `getFollower`, `deleteFollower`, `syncFollower`, `rebuildFollower`, `followerPartitions`, `followerSearch`, `followerFtsearch`, `followerCalibrate`, `migratePartitions`, `getGroup`, `listPlugins` |
| jobs | `submitJob`, `getJob`, `getJobResult`, `listJobs`, `blockJob`, `resumeJob`, `killJob`, `cancelJob` |
| administration | `createToken`, `listTokens`, `pruneTokens`, `revokeToken`, `jobsGc`, `unloadDataset`, `reloadDataset` |

`createDataset` sends `index_kind`, the name that the server manual documents. The server also
accepts `index_type`, which the Python client sends.

**Helpers.** `waitJob(jobId, { pollInterval, timeout })` asks for the state of a job until it
ends, and returns its record. `runJob(kind, params)` submits a job and waits for it.
`ftsearchFields(fields, text, { k, partition })` sends one `ftsearch` per field dataset at the
same time, as `ftsearch_fields_async` of the Python client.

**Errors.** Every error of a response is a subclass of `RemoteError`, which extends `Error`:

- `EngineError` and its four categories, `InvalidRequest`, `NotFound`, `ConflictingState` and
  `StorageFailure`. Each `kind` of the engine has a class of the same name and category. A
  response without a known `kind` raises `RequestRejected`, `ResourceNotFound`,
  `StateConflict` or `ServerFailure`, as in the Julia client.
- `AccessDenied`, with `Unauthenticated` (401) and `Forbidden` (403).
- `UnexpectedResponse` for any other status, such as a 502 of a proxy.
- `JobFailed`, with `exitCode` and the category that the exit code names, and `JobTimeout`.

Each error has `status`, `kind` and `message`. `instanceof NotFound` is true for every error of
that category. An error of the connection, such as a refused connection or a timeout, is the
error of `fetch`, as in the Julia client.

**Tests.**

- `npm test` compiles the package and runs `node --test` on `dist/test/`. These tests need no
  server: a `fetch` given to the constructor checks the method, the path and the body of each
  route, and answers. They cover each route, the selection of the errors, the timeout and
  `waitJob`.
- The light suite of the server checks that `server/node/src/errors.ts` has a class for every
  error of the engine, as it does for the Julia client. It reads the file and does not need
  Node.js.
- A file of the full suite of the server, `api/21`, runs a test file of the client against the
  shared test server. It uses the `node` of `SSE_NODE`, or the one in `PATH`. When that
  `node` is older than 22, the file skips its tests and says why.
- CI gets a job that installs Node.js 22 and 24 with `actions/setup-node` and runs `npm test`.

**Not in this version.** A command line that sends requests, as `stress_client.py`; the names
and the types of the engine, as the Julia client; a build for browsers.

#### Phases

- **10a.** The package: the client with every route, the errors, the helpers, the tests
  without a server, the check of the light suite, and the CI job.
- **10b.** `api/21` against the test server, the manual page `manual/server/node-client.qmd`,
  the README, and "Clients" in this file.

#### As built

**10a (2026-11-24).** `server/node/` has `src/client.ts`, `src/errors.ts`, `src/types.ts` and
`src/index.ts`. The client has 47 methods for the 48 routes: `postingList` serves the posting
list of a dataset and that of a follower. These details differ from the design or add to it:

- `waitJob`, `runJob` and `ftsearchFields` are methods of the client.
- `request(method, path, { body, query, text })` is public. It sends a request to a route that
  has no method.
- `hybridSearch` sends `vector`, `text` and `k`. The Python client also sends `alpha` and
  `filter`, and the server ignores both.
- `waitJob` and `runJob` take `pollInterval` and `timeout` in milliseconds. These are options
  of the client, so their names are in camelCase. The errors have `jobId`, `jobKind` and
  `exitCode` for the same reason.
- A `Float32Array` in `vector`, `indices` or `values` of an item is converted to an array.
  `JSON.stringify` writes a typed array as an object with numbered keys.

Tests: 72 without a server, with Node.js 24.22.3 (`npm test`). The light suite of the server
checks the errors of the Node.js client: `boundary` has 351 tests, 43 of them new. CI has a job
`node-client` with Node.js 22 and 24.

The first run of that job, on commit `717d15b`, failed with Node.js 22. The test of the timeout
gave the client a `fetch` without I/O, and the timer of `AbortSignal.timeout` does not keep the
process alive, so Node.js 22 ended the event loop before the timeout. The `fetch` of the test now
holds a timer until the signal aborts. A real request has a socket, which keeps the process alive.

**10b (2026-11-24).** The tests against a server are `test/server.test.ts`, 11 tests, and
`test/auth.test.ts`, 1 test. `server/test/api/test_21_node_client.jl` builds the client with
`npm install` or `npm run build`, runs the two files with `node --test --test-reporter=tap`, and
reads the counts of TAP. For `auth.test.ts` it creates two tokens and enables the authentication
of the shared server, as `api/17` does. CI installs Node.js 24 in the job of the full suite.

The tests found three facts:

- `load` writes the dataset to the working directory of the server and does not open it.
  `reloadDataset` opens it, as `load_project` of the Julia client does.
- The server keeps the levels of a calibration as `Float32`: `minrecall` 0.9 arrives as
  0.8999999761581421.
- The engine did not raise `WrongDimension` for a query of a dense project of `Float32`
  vectors. It is item 10 of "Known Work", done the same day. The test checks `WrongDimension`
  and the status `400` for a query and for an item of another dimension.

The documentation: `manual/server/node-client.qmd`, a link in the bar of the site, the server
manual, the README and `AGENTS.md`. The seven pages that do not run code were rendered again with
Quarto 1.9.38, because the bar of the site is in each page. `julia-client.html` had been rendered
with Quarto 1.10.18 by `7109c7a`. It is now rendered with 1.9.38, as the other pages, and the two
style files of 1.10.18 that no page uses were removed. `paragraph-search.qmd` runs Julia with the
data of its tutorial, so its page was not rendered again: the link of the bar was added to its
HTML, with the text that Quarto generated in the other pages.

### §5.18. The Engine Keeps Rows (design, 2026-12-09)

The engine grew as a store of documents and as an index of them. It keeps a JSON object per
item (`meta`), the text of every item of a text project, an index of references between items,
partitions in two forms, and the code that reads five earlier layouts of a project. The
applications that use it keep their own documents, in their own storage, and they need the
engine for the index. This design removes from the engine what an application keeps, and what
only reads an earlier layout. The version becomes 0.3.0.

After it, an item of a project is a **row**: the `_id` that the engine assigns, the `doc_id`
of the caller, the `keywords`, and what is indexed (a vector, or the tokens of a text). The
engine keeps the rows, the index over them, the deleted marks, the followers, the events, the
generation, the concurrency and the operations over a whole project.

#### Decided (the user, 2026-12-08)

1. **No earlier layout is read.** A project written by an earlier version is created again.
   Removed: the spec built from the fields saved before `:spec`, the backfill of `idx_docid`,
   the exact index saved in `:index`, the column family `idx_keywords`, and `dataset.avro` in a
   bundle.
2. **A partition is a follower.** `PartitionBy`, `declare_partition!`, `partition_field`,
   `partition_graph_min`, the keyword `partition` of `search`, `ftsearch` and `calibrate!`, and
   `migrate_partitions!` are removed. This answers open question 1.
3. **A partition has no graph.** A partition of a dense leader is searched with an exact scan
   of its members, which reads the vectors of the leader. `graph_min`,
   `DEFAULT_PARTITION_GRAPH_MIN` and `calibrate!` of a partition are removed. A collection
   that needs a graph has it over all its rows, and a partition is then a filter over its
   results, or a project of its own.
4. **`refs` and `idx_refs` are removed**, with the key source `Refs()`. No user of the engine
   reads them. A graph of citations is a graph of documents, and the application that has the
   documents keeps it. This answers open question 3.
5. **`meta` is removed**: the field of an item, the column family, `MetaSchema`, `MetaField`,
   `meta_schema`, `declare_meta_schema!`, `get_meta`, `get_raw_meta`, the key source
   `MetaValue` and `schema_version`. A filter is a function of the row. The values that a
   partition or a filter needs go in `keywords`, as `field=value`.
6. **The engine keeps no text.** A text project keeps its index: the posting lists and the
   document vectors. `staged_text` is removed.
7. **One name per event.** `OnWrite()` is removed: it was another name of `OnIndex()`.
8. **The server answers behind an application**, on 127.0.0.1. Its tokens and `[auth]` are
   removed: the application decides who can call it. The jobs, the operation log and the
   bundles stay.

#### Proposed

1. **`KeywordField(name)`**, a key source: the keys of a row are its keywords that start with
   `name=`, without that prefix. `PartitionFollower(KeywordField("lang"))` makes one partition
   per value. `Keywords()` and `DocId()` stay.
2. **The filter of the REST API** compares `_id` and `doc_id` as before. For `keywords` it takes
   `{"keywords": {"all": [...]}}` and `{"keywords": {"any": [...]}}`.
3. **`ItemsIndexed` keeps its name.** The design of the applications proposed one name,
   `:add!`, for the event of an index of SimilaritySearch.jl and for the event of a project.
   They are two events. The first one reports a range that entered the structure of an index,
   before it is saved, and the engine uses it to save the links of a graph. The second one
   reports the rows that became searchable, after they are saved, and it has a type, so that
   an observer defines a method for it. Each one has one name already.
4. **`fetch_items` of a text project returns `payload === nothing`.**

#### Who gives the text of a text project, and when (decided, the user, 2026-12-09: A)

Before, `append_items!` wrote each text to `staged_text`, and `index!` read the texts from
there. Every text was also in memory while the project was open (`FullTextEngine.staged`). Two
ways to remove them were considered:

- **A. The caller gives the text once, and a row exists when it is indexed** (chosen).
  `append_items!` holds the batch in memory, and `index!` indexes it and writes the rows and
  the block of the index together. A process that stops between the two calls loses the batch,
  and the project never holds a row without its index entry. To fit a vocabulary again, the
  caller creates a project and appends its texts. `vocabulary_report` measures the texts that
  it receives as an argument. The engine has no function of the caller to call.
- **B. The caller gives a function that returns the text of a row**, in `Runtime` (not chosen).
  `append_items!` writes the rows, and `index!` asks the function for the texts that are not in
  memory: after a restart, or to fit again. A project opened without the function cannot index
  a backlog. The command line and the server have no such function, so their text datasets
  need a second mechanism.

#### Phases

1. Partitions as followers only, without graphs, and no earlier layouts (decisions 1 to 3).
2. `refs` and `OnWrite` (decisions 4 and 7).
3. `meta` and `schema_version`, with `KeywordField` and the filter (decision 5).
4. The text (decision 6), after the open question.
5. The tokens of the server (decision 8).

The engine is changed first, phase by phase, with its suite passing after each one. The
server, the three clients and their manual pages follow the engine once for phases 1 to 3,
and again after phases 4 and 5. The design is finished when the manual, the tutorials and the
README describe it and the suites of the three packages pass.

#### As built

**Phases 1 to 3 in the engine (2026-12-09).** The suite of the engine has 954 assertions and
takes 2 min 51 s with 8 threads. Before the design it had 1,152: the test files of the
partitions inside a project (`text_partitions.jl`, `dense_partitions.jl`) and the testsets of
the earlier layouts, of `migrate_partitions!` and of the meta schema were removed, and
`filters_and_schema.jl` became `filters.jl`. `src/` has 9,047 lines, against 10,787.

- `src/dense_partitions.jl` holds the partitions of a dense leader for a partition follower
  only: the members of each partition and an exact scan (79 lines, against 318).
- `Project.open_project` refuses a project that has a column family that this version does
  not write, with `CorruptedStorage` and a message that says that an earlier version wrote it.
  Without the check, a writable open raised the error of RocksDB about column families that
  were not opened, and a read-only open, which opens the column families that it knows,
  opened the project.
- A partition follower of a `SearchGraph` leader is exact: its partitions are scanned.
- `matches_filter(record, filter)` reads `_id`, `doc_id` and `keywords`. Another field name
  fails the filter.
- The version of the engine is 0.3.0 in `Project.toml`. The README has "Incompatible Changes
  in 0.3.0".

**Phase 4 in the engine (2026-12-09), option A.** The suite had 962 assertions after it, and
it has 972 after the three corrections below.

- `FullTextEngine.pending` holds the texts appended since the last `index!`, and the handle
  holds their records (`EmbeddedEngine.pending_records`). `index!` indexes the pending texts as
  one block, and `Persistence.LazyPostings` calls a function of the handle with the
  `WriteBatch` of the block, which adds the records. The block and the records are written in
  one batch. Then both lists are emptied.
- A profile fitted at the first `index!` is saved before the first block is written
  (`IndexEngine.fit_text_profile!`). Before, it was saved after the block, and a process that
  stopped between the two left an index without its profile.
- While an item is pending, `fetch_items` and `exists` find it in the handle, a search does
  not return it, and `delete_item!` raises `PendingBacklog`: a deleted mark is saved, and the
  item is not. `close_project!` with pending items writes a warning with their number.
- `fetch_items` of a text project returns `payload === nothing`.
- `vocabulary_report(h; texts)` measures the texts that it receives. The keywords `scan` and
  `sample`, the keys `live_*` of the report and `DEFAULT_OOV_SCAN_SAMPLE` are removed. The
  report has `texts_measured`, `texts_tokens`, `texts_oov_tokens` and `texts_oov_rate`.
- Removed: `staged_text`, `StagedTextStore`, and the testset of a project with a profile and
  no index, which `index!` built again from the staged texts.

Consequences for the server and the command line, to do with phase 4 there: `rebuild` of a
text dataset cannot read the texts from the project, so it takes them from a file of the
caller, or it is refused for a text dataset; `describe` cannot measure the stored documents;
a fetch of a text dataset returns no text.

**The server and the clients, phases 1 to 3 (2026-12-09).** The full suite of the server
passed with 1,461 assertions in 4 min 35 s, after a run with one failure that did not repeat:
`api/02`, the first `ftsearch` of a dataset with `edit_correction` returned no result. The
cause is not known. The Julia client passed 70 assertions and the Node.js client 70 tests. The
REST API has 42 routes under `/api/v1`, against 45. A removed field of a request answers 400
with `InvalidOption` and names what replaces it. The source of a follower over a keyword field
is `keyword_field:<field>`.

**Three corrections in the engine, found while the server was adapted (2026-12-09).**

- `Schema.check_filter` validates a filter, and `matches_filter` calls it. Before, an unknown
  comparison (`{"_id": {"ge": 5}}`) was skipped, so the filter accepted every record, and a
  value of another type raised `MethodError`. Both raise `InvalidOption` now, and so does a
  field that a record does not have.
- A keyword with an empty value, `lang=`, gives no key for `KeywordField("lang")`. Before, it
  gave the key `""`, which a follower refuses, and the follower stopped at that item.
- `ftsearch` of a follower view does not take `minrecall`.

Known and not changed: `Project.put_metadata!` leaves the entry of the first `doc_id` in
`idx_docid` when a record is written again with another `doc_id`. `load` does that for a line
of `dataset.jsonl` that a person edited.

**Unknown fields fail (decided, the user, 2026-12-09).** Nothing ignores a field that it does
not know. An item is `doc_id`, `keywords` and what is indexed, and the server answers 400 to an
item or to a request with another field. The policy can change later; while the applications
move to 0.3, a field that is lost without an error hides an incomplete change. For this, the
rows of `test/data/*.jsonl` have exactly `doc_id`, `keywords`, `text` and `vector`:
`frankenstein.jsonl` lost `ref`, `word_count` and `verb_count`, and the other nine files, which
had `id` and `meta`, have `doc_id` and `keywords`. The vectors and the texts are the same, and
`generate_datasets.jl` writes that shape. The suite of the engine passes with them (972).

**The manual of the engine (2026-12-09).** `architecture.qmd`, `index.qmd` and the two
tutorials describe 0.3.0. The 47 Julia blocks of "Getting Started" ran in order on
`test/data/frankenstein.jsonl`, and the 18 cells of the paragraph-search page ran on projects
built again with `tutorials/prepare.jl`. New measurements, with 8 threads: 265,424 paragraphs
indexed as one block in 9.9 s, and 50,000 paragraphs in 2.2 to 2.6 s as one block, 4.1 to 4.2 s
as ten, and 10.0 to 10.1 s as fifty. The pages are not rendered yet.

**More corrections in the engine, found while the manual and the server were adapted
(2026-12-09).** The suite has 988 assertions.

- A text project created with a `BaseProfile` and closed before it indexed an item raised
  `NoIndex` on a search after it was opened again, with a message about an earlier layout. Now a
  project with a profile and no document has an empty index when it is opened, as when it is
  created. The error type `NoIndex` is removed.
- `discard_pending!(h)` drops the pending items of a text project. The server needed it after an
  `index!` that failed, and it was reading a field of the handle.
- `append_items!` checks every item of a batch before it takes one. Before, an item of another
  kind in the middle of a batch left the items before it in the project.
- `StoredItem.payload` has no `String` in its type.
- `Persistence.read_dump_records` refuses a line with a field that it does not know.
- `Project.replace_metadata!` writes a record over one that exists, and removes the entry of
  the `doc_id` that the record had. `load` uses it for a line that a person edited.
- `calibrate!` of a view of a follower raises `UnsupportedOperation`. It raised `MethodError`.
- About twenty docstrings and comments described what was removed, and they were corrected.

**The server and the clients, phase 4 and the unknown fields (2026-12-09).** The full suite of
the server passed with 1,570 assertions in 4 min 30 s, and `api/02` alone passed six times of
six. `rebuild` of a text dataset is refused: the caller builds it again from its texts. The
bodies of the requests, the query parameters and the lines of the input files of the command
lines are strict. The user also decided that an item with the payload field of another kind of
dataset is refused, for example `text` sent to a dense dataset: one file with `text` and
`vector` is not the input of two datasets.

**The server and the clients, the payload of another kind and phase 5 (2026-12-09).** The
full suite of the server passed with 1,533 assertions in 4 min 26 s, and the light one with 434
in 23 s. The Julia client passed 69 assertions and the Node.js client 65 tests without a server
and 11 against one. The Python client has no tests: `stress_client.py` and the code of the
tutorial ran against a server.

- An item takes the payload fields of the kind of its dataset and no other.
- The server has no tokens, no permissions and no `[auth]`. `tokens.jl` is removed, with its
  four routes, the commands of both command lines, the token of the three clients and the
  fields `user` and `token_fingerprint` of the operation log. The REST API has 38 routes under
  `/api/v1`. `serve` writes a warning when its host is not a loopback address.
- The reader of `config.toml` refuses a section or a key that it does not read. The default
  file of 0.2 had `[search]` and three keys of `[paths]` that no code read.
- The clients no longer have `Unauthenticated`, `Forbidden`, `AccessDenied` and `NoIndex`. The
  light suite requires that the error lists of the clients equal the list of the engine.

**The manual (2026-12-09).** The nine pages were rendered with Quarto 1.9.38. The page of the
paragraph search runs Julia: its projects were built again with `tutorials/prepare.jl projects
--force`, and `tutorials/Manifest.toml` was resolved again, because it named the engine 0.1.0.

**Known and not changed.**

- The correction of a token by edit distance sometimes finds nothing on a text project that
  was just indexed. With 8 threads, 2 of 60 trials of the engine alone returned no result for
  `ftsearch(h, "Frankenstien", 10)` after indexing 200 paragraphs with
  `Runtime(edit_correction=true)`. With 1 thread, 0 of 80. In a failing project `ftexplain` is
  empty and a second search is also empty, so the structure that `_query_pipeline` builds with
  `TextSearch.derive_edits` lacks the correction. The cause was not found. It is older than this
  design: the test `api/02` of the server failed for it 2 times in about 15 runs.
- The installed application of `similarity-search-ctl` is named `similarity-search-admin` in
  `server/Project.toml`.

Pending: the commit; the cleanup of this file, which moves §5.17 and §5.18 to `CHANGELOG.md`
and rewrites "State".

Not in this design: keeping a project in a directory of a tree of keys in place of its own
RocksDB database, which is the next design; a `searchbatch` as fast as one query per thread;
and one query over several threads.

### Known Work, Not Scheduled

1. ~~**Tokens stored as a hash.**~~ Void since 2026-12-09: §5.18 removed the tokens. The token database stores each token as a RocksDB key, and
   `GET /api/v1/admin/tokens` returns the tokens in full. With a hash, a token is shown once,
   when it is created, and it is revoked by its fingerprint. The operation log stores a
   fingerprint since 2026-09-14 (`CHANGELOG.md` §0, item 8).
2. ~~**The default `graph_min` of a dense partition.**~~ Void since 2026-12-09: a partition has
   no graph (§5.18). `DEFAULT_PARTITION_GRAPH_MIN` was not
   measured on real embeddings. This was phase 3 of §5.10.
3. **A second evaluation for `Quantized`.** `Sketched` scores `rerank * k` candidates again
   with the kept vectors. `Quantized` has no second evaluation (issue #1).
4. **The whole spec over HTTP.** The server takes `index_type`, `distance`, `dimension` and a
   nested `storage` object. It does not accept the nested form `{"dense": {...}}` of issue #2.
5. **Skipping an item that a follower cannot process.** A follower stops at such an item
   (§5.12, "Decided after phase 5", decision 3). Skipping it changes no `_id`.
6. **Delaying the fitting of an encoder in the server.** The first `append` of a quantized or
   sketched dataset fits the encoder on the vectors of that request (§5.14). The manual says to
   send enough vectors in the first request.
7. **A binary format of results** (§5.16, decision 3). It was postponed on 2026-11-23.
8. **More kinds of event** (§5.15). `ItemsStaged` and `ItemsDeleted` are added when a consumer
   needs them. Other consumers: counters for the telemetry, a notification to another system,
   and observers added by a plugin.
9. **The check of defaults by caller** ("Defaults" above).
10. ~~**`WrongDimension` for a query of a dense dataset of `Float32` vectors.**~~ Done on
    2026-11-24. Found the same day by the test of the Node.js client against a server. A project
    of `Float32` vectors does not declare a dimension. Its first vector sets it, and the engine
    did not check it:
    - A query of another length raised `DimensionMismatch` of Julia, which is not an
      `EngineError`. The server answered `500` without a `kind`, in place of `400` with
      `WrongDimension`.
    - An exact project indexed an item of another length in memory and stored its metadata.
      Then the file of vectors refused the vector, and the project held an item that the file
      did not hold.

    Now `IndexEngine.dense_dimension` reads the dimension from the first vector of the index, or
    from the encoder of a quantized or sketched project. `append_items!` reads it first from the
    file of vectors, which holds the vectors staged before `index!`. A query or an item of
    another length raises `WrongDimension`. `append_items!` checks the whole batch before it
    writes anything. An index without vectors has no dimension, and a query of any length finds
    nothing in it.

### Possible Later Work

The designs recorded most of these as "not in this version". None of them is planned.

- Partitions of sparse projects; more than one partition field; the intersection of two
  partitions (§5.9, §5.10).
- Loading the graph of a partition at its first query (§5.10).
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
  - A table of directories in `config.toml`. `generate_default_config` writes the keys
    `datasets`, `indices` and `spool` of `[paths]`, and no code reads them.
  - A prefix of dataset ids per directory, because two directories can hold projects with the
    same name.
  - Jobs that receive the directory and the project name of their dataset.

  One process shares the threads, the port, the token store and `/metrics`. Separate processes
  keep apart the pauses of the garbage collector, crashes, restarts, the version of the engine
  and the plugins. Each separate process needs its own port and token store. Its threads are
  set by hand, so that the sum does not exceed the cores. To serve ReposMx over HTTP with its
  ranking, `POST /api/v1/datasets/{id}/ftsearch` also needs `policy`, a query as a list of
  tokens, and `candidates`. The `ftsearch` of the engine accepts the three since 2026-11-10
  (`cc5e336`). The route reads only `text`, `k`, `filter` and `partition`.

## Open Questions

1. ~~**When are `PartitionBy` and `declare_partition!` removed?**~~ Answered on 2026-12-09:
   §5.18 removed them, with `migrate_partitions!`.
2. **Does a request collector add anything over the limit of concurrent searches?** §2 of the
   first specification proposed a channel of pending requests and a pool of worker tasks. The
   server has a semaphore. The metrics `simsearch_queries_waiting` and
   `simsearch_query_wait_seconds_total` answer the question (§0, item 9).
3. ~~**Is an index of `refs` worth its cost?**~~ Answered on 2026-12-09: §5.18 removed `refs`
   and `idx_refs`.
4. ~~**What happens with `[search] long_query_policy`?**~~ Answered on 2026-12-09: the key was
   removed. The reader of `config.toml` refuses a section that no code reads (§5.18). The key was in `config.toml`, and no code
   reads it. §3 of the first specification proposed to answer `429` to a search whose cost
   exceeds a threshold, with a pointer to a job. The options are to build it or to remove the
   key.

The section numbers in this file without a file name (§0, §2, §5.10, ...) are sections of
`CHANGELOG.md`.
