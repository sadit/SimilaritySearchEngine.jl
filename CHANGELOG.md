# Changelog

This file records how the three packages of this repository changed, and why.
[`PLAN.md`](PLAN.md) describes the state of the packages at one date and the planned work. When
a cleanup of `PLAN.md` removes text, the text moves to this file without changes. Nothing is
removed from this file.

## How This File Is Organized

- "Commits by Date" lists every commit of the repository. A cleanup of `PLAN.md` adds the
  commits since the previous cleanup.
- "PLAN.md until 2026-11-24" is the text of `server/PLAN.md` before the first cleanup. It holds
  the first specification of the server (§1 to §9, written from 2026-08), the status of its
  implementation and the list of work items (§0), and the designs §5.9 to §5.16, written from
  2026-11-09 to 2026-11-23. Each design has its phases and its "As built" part.
- "DEVELOPMENT_STRATEGY.md until 2026-11-24" is the text of that file before the first cleanup.
- "server/test/TEST_PLAN.md until 2026-11-24" is the text of that file before the first cleanup.
- "PLAN.md from 2026-11-24 to 2026-12-10" is the text that the second cleanup removed from
  `PLAN.md`: the state of the packages on 2026-11-24, the designs §5.17 (2026-11-24) and §5.18
  (2026-12-09), and the items of the lists of work and of open questions that were done, void
  or answered.
- A later cleanup adds a part with the text that it removes from `PLAN.md`.

The text of each part is kept as it was written. Many passages describe a design that a later
section replaced: §0 and the "As built" part of each design say what was built. Some paths in
the text no longer exist. `server/PLAN.md` became this file and `PLAN.md`.
`DEVELOPMENT_STRATEGY.md` became a section of `PLAN.md`. `server/test/TEST_PLAN.md` became a
part of this file. `docs/manual.md` became the manual in `manual/`.

## How to Cite a Section

- The code, the tests and the manual cite a section as `CHANGELOG.md §5.16`. The heading of
  that section starts with `§5.16.`.
- An item of the list of work of §0 is cited as `CHANGELOG.md §0, item 11`.
- A section number never changes, and it is never used again. A design that a cleanup moves to
  this file keeps the number that it had in `PLAN.md`.

## Commits by Date

The newest date is first. Within a date, the newest commit is first. The subjects are as they
were written: a reference `PLAN.md §N` in a subject is the section §N of this file.

### 2026-12-10

- The second cleanup of `PLAN.md`, without a commit yet when it was written: "State on
  2026-11-24", §5.17 and §5.18 moved to "PLAN.md from 2026-11-24 to 2026-12-10" of this file.
  The references `PLAN.md §5.17` and `PLAN.md §5.18` of the code, the tests and the manual
  became `CHANGELOG.md §5.17` and `CHANGELOG.md §5.18`.
- `840acce` The engine keeps rows: engine, server and clients 0.3.0 (design §5.18)

### 2026-12-09

- `beee3dd` Use RocksDB.list_column_families (RocksDB 1.1) instead of an own copy

### 2026-11-27

- `1c0f4db` Start the CI caches empty, so that all their package images are compiled for a generic CPU

### 2026-11-26

- `4bb2a26` Change the engine and the server to 0.2.0, and list their incompatible changes
- `3df3180` Record serving the projects of other directories as possible later work

### 2026-11-25

- `1d0e3d1` Compile the package images of CI for a generic CPU, and stop precompiling images the tests do not load
- `eef7b1d` Compile the commands of the CLI in the package image of the server (precompile workload)
- `5076ba2` Check the exact exit code of each failing CLI command in the tests

### 2026-11-24

- `2728083` Dispatch the commands of the CLIs through tables, and run the cli/ tests in the test process
- `6bdb6df` Compare the answers of a reopened sketched graph as multisets of distances
- `37d8c32` Raise WrongDimension for a query or an item of a dense Float32 project of another dimension
- `0b5f277` Test the Node.js client against the server, and document it (PLAN.md §5.17, phase 10b)
- `717d15b` Add a client for Node.js, in TypeScript (PLAN.md §5.17, design and phase 10a)
- `7109c7a` Replace JSON3.jl with JSON.jl v1 in the engine, the server and the Julia client (#6)
- `b00182b` Split the plan into PLAN.md and CHANGELOG.md at the root of the repository
- The first cleanup of `PLAN.md`, without a commit yet when it was written: `PLAN.md` and
  `CHANGELOG.md` at the root of the repository, in place of `server/PLAN.md`.
  `DEVELOPMENT_STRATEGY.md` became the section "Development Strategy" of `PLAN.md`. The
  references `PLAN.md §N` of the code, the tests and the manual became `CHANGELOG.md §N`.
  `server/test/TEST_PLAN.md` became a part of this file. `server/docs/README.md` was
  removed: `README.md` has the same links to the manual of the server.
- `2aa0be7` Mark item 2 of PLAN.md done, and fix the docstring of descriptor_path
- `8ad5079` Write the metadata of a dump bundle as JSON lines in place of Avro (PLAN.md §5.16, phase 9c)

### 2026-11-23

- `342bc1b` Answer each search in one response, limited by max_k, and compress responses (PLAN.md §5.16, phases 9a and 9b)
- `3b16ef6` Design responses without cursors and JSON lines in place of Avro (PLAN.md §5.16)
- `c77ce65` Update the README: test counts, test files, followers and events
- `ba79a63` Add the events of a project, with the followers as observers (PLAN.md §5.15, phases 8a and 8c)
- `da98bf9` Design the events of a project in PLAN.md §5.15 (the event dispatcher of issue #5)
- `0160086` Document the storage of dense vectors and sketched projects (PLAN.md §5.14, phase 7c)
- `58b54f4` Expose the storage of dense datasets in the server and the clients (PLAN.md §5.14, phase 7b)
- `2030ada` Add sketched dense projects to the engine (PLAN.md §5.14, phase 7a)
- `2917cec` Update the test counts of the server manual after phase 6
- `e450722` Add plugins to the command lines, the clients and the manual (issue #5, phase 6b)
- `5e088e5` Queue binary sketches after phase 6 of issue #5 in PLAN.md
- `718105c` Load plugins in serve, and log a follower that stops (issue #5, phase 6a)
- `f7dc285` Design plugins in the server in PLAN.md §5.13 (issue #5, phase 6)
- `78808b5` Document followers in the server manual and tutorial (issue #5, phase 5d)
- `905d8c4` Add followers to the Julia and Python clients (issue #5, phase 5c)
- `d0dce18` Add follower commands to both command lines (issue #5, phase 5b)
- `fb665c5` Expose followers in the server (issue #5, phase 5a)

### 2026-11-22

- `4d2944d` Design followers in the server in PLAN.md §5.12 (issue #5, phase 5)
- `7f145a2` Add the keyword follower and posting_list (issue #5, phase 4)
- `1630d15` Add the partition follower (issue #5, phase 3)
- `42f835e` Add the framework of follower datasets (issue #5, phase 2)
- `395d42f` Design leader and follower datasets in PLAN.md §5.11 (issue #5)
- `ead817e` Stop indexing keywords: they are metadata (issue #5, phase 1)
- `ad55809` Store the vectors of an exact Float32 project in its vector file (issue #3)
- `5d569bd` Raise ProjectClosed on a closed project handle (issue #4)

### 2026-11-21

- `cab1389` Make the getting-started tutorial run as written; describe specs in the manuals
- `9f0b1ce` Describe a project with a composed spec instead of keywords (issue #2)

### 2026-11-20

- `1dc5e62` Store dense vectors as scalar-quantized codes (issue #1, engine)
- `2116d27` Move the GitHub Actions to their Node 24 versions
- `02be6ff` Install Julia before running CompatHelper, for all three packages
- `1a0801b` Add jobs and cursors to the Julia client; select test files by name or tag

### 2026-11-19

- `dfe681d` Add SimilaritySearchClient, a Julia client of the HTTP API
- `2cd5635` Expose dense partitions in the server, the CLI and the Python client

### 2026-11-18

- `6f0c706` Add partitions to dense projects
- `30e260c` Keep a graph's beam search and hints across a reopen; plan dense partitions

### 2026-11-10

- `cc5e336` Accept a filter, a candidate budget and a token list in ftsearch
- `ea86f59` Remove join groups and add ftsearch_fields to the Python client
- `fd68e8a` Measure partition search over the ReposMx corpus
- `837583b` Add partitioned text indexes

### 2026-11-09

- `138087c` Plan partitioned text indexes and the removal of join-group keys
- `e2ab437` Require SimilaritySearch 1.6.11

### 2026-10-24

- `a2f881b` Refit the tutorial profiles and render paragraph-search again
- `76a2cd7` Require SimilaritySearch 1.6.8

### 2026-10-13

- `4dde132` Refuse a negative or NaN neardup radius with InvalidOption
- `1ab069a` Report the recall that calibrate! reaches, with a bootstrap interval
- `77c9e5f` Require SimilaritySearch 1.6.5
- `dabdc76` Store an item that has no doc_id

### 2026-09-28

- `c9b0d7d` Require TextSearch 1.3

### 2026-09-24

- `7312b74` Hand JSON3.read bytes, never a String it may open as a file
- `2b195f7` Give searchbatch an --edit-correction flag
- `eb5a39c` Let a text dataset turn on edit correction through the server
- `b7577bb` Move to SimilaritySearch 1.5.1 and TextSearch 1.2.1, and offer edit correction

### 2026-09-16

- `8bae7f9` Tell Documenter where the repository is, not just how to link into it

### 2026-09-15

- `1f4e88b` Name the package a type comes from, in the server's own words
- `67cc642` Drop JSON.jl: the server uses JSON3 and always did
- `7c2dd4b` Give every server dependency a version bound
- `5b064ee` Say :dynamic, now that saying it is allowed
- `7443c66` Let the reference show constants and macros, not only types and functions
- `075502f` Stop asking Julia for a schedule it refuses to give twice
- `9eb0153` Size a context for the work it does
- `f4b5252` Bound how many searches run at once

### 2026-09-14

- `684decb` Resolve the docs environment before building the reference
- `562ade2` Record who made a request, not what they presented
- `871bb4b` Name an item the same way everywhere on the wire
- `2449d81` Bound the vocabulary scan, and document what every endpoint answers
- `fa4f64f` Measure what a text project's vocabulary does not cover

### 2026-09-13

- `ee91116` Let a project declare what its metadata holds
- `3078deb` Report the operation log's own numbers on /metrics
- `db784bc` Give job execution the thread budget config.toml already promised
- `13afb92` Enforce authentication, and move the routes under the dataset they act on
- `0b8d670` Finish removing JLD2, and record the implementation status in PLAN.md
- `0b1379e` Rebuild the tutorial corpora projects and render paragraph-search
- `2a6ad28` Record the documentation's prose conventions in AGENTS.md
- `10a0805` Rewrite the manual's prose for readers who do not read English natively

### 2026-09-12

- `e4af433` One site for the two packages: manual at the root, reference at /api/
- `15b22c8` Turn the manual's @ref links into links that resolve
- `55cf230` Document SearchStats across the manual, the tutorial and the READMEs
- `cae8a9f` Fix the eight red tests in the server's full suite
- `0e11060` Update the documentation for the monorepo, the typed errors, and the port
- `f8cfa78` Test on Julia 1.12 only, and promise only that
- `a6a50e2` Bring the server in as a subpackage, and port it onto the public API
- `cb68bda` Type the engine's errors, and split its suite into light and full
- `3d92b3c` Persist the text index instead of recomputing it on every open
- `32c5b21` Compact on close, index doc_id, batch queries, and precompile the first call
- `a0f00a9` Add the license, CI workflows and the compat the code actually needs

### 2026-09-09

- `77eff34` Rebuild InvertedFile/BM25InvertedFile/TextInvertedFile via batch append_items!
- `712038f` Parallelize build_searchgraph's id-loading loop on restore
- `c55366b` Resolve to SimilaritySearch 1.4.1, fix a real concurrency bug in the 6 bulk ops

### 2026-08-26

- `ff42298` Expose dnet and neardup selection operations and update TextSearch profile integrations

### 2026-08-25

- `60653d6` Rewrite manual and tutorials for formal clarity and accessible explanations
- `7cb9d34` Say `engine` and `backend` in the docs that still said `index_type`
- `3a9c83b` Rebuild the tutorial on English and Spanish, and re-render the manual
- `9639464` Update the documentation for the engine/backend split
- `ce3a403` Open the restructured engines through create_project
- `268a09a` Restructure the engines by what they index, not by which index holds it
- `614d3aa` Stop assembling queries here; the library's pipeline does it
- `2d2b960` Add SparseItem, so sparse data has a door that is not text
- `21d4b17` Record that package users are an audience, not just the server
- `5e7e02d` Take every default off the internals, and enforce it with a test

### 2026-08-24

- `6e50d2c` Fix every unresolved doc reference, including the two the log adoption created
- `dbfdca6` Flush the dense store explicitly, now that its durability is opt-in
- `9292c81` Restate FFTResult over the library's CenterSelection
- `1f5f039` Drop FileLog, CallbackLog and _engine_logger in favor of the two slots

### 2026-08-23

- `64ef804` Link the reference and the manual to each other
- `20ff92e` Add publish-docs.sh, and say where the documentation lives
- `84790dc` Commit the rendered manual, because no CI can render it
- `77b2207` Delegate profile fitting to the library, and default to a refitted language profile
- `99bb45f` Route queries through TextSearch's query pipeline instead of assembling one
- `5736774` Add the paragraph-search tutorial: four real corpora, three languages
- `31b2793` Take typed values in and hand typed values back
- `40a9fa1` Move the engine onto TextSearch 1.1's text model, and make the choice explicit

### 2026-08-19

- `bf9162e` Sync manual/index.qmd with the staging/indexing and whole-dataset-ops redesign
- `1e7ef58` Decouple SearchGraph staging from indexing; redesign Schema/Project; sync docs

### 2026-08-18

- `80eab85` Fix broken mermaid sequence diagram in architecture.qmd
- `be9b8c6` Refactor engine architecture, incremental persistence, and add docs
- `3d763b4` Initial commit: SimilaritySearchEngine.jl (PLAN.md §8.5)

## PLAN.md until 2026-11-24

The text of `server/PLAN.md` at commit `2aa0be7`. Only the levels of the headings changed, and a
§ before each section number.

**Technical Specification: SimilaritySearchServer API**

!!! warning "Read this as a specification with a date on it (2026-09-12)"
    This document is the design record of the HTTP API, the job model, tokens, cursors and
    pagination, and it is still the reference for *what* the server does and why. Parts of it
    describe *how* in terms that no longer hold, because the engine underneath moved:

    - **There is no JLD2 snapshot per dataset.** The engine persists its own index, so a
      dataset is the project directory; `dump` bundles that directory and `load` restores it.
      Every passage about `save_snapshot`/`load_snapshot`, snapshot layouts, or "snapshot not
      found" is historical.
    - **The server holds one `EmbeddedEngine` per dataset**, not a `ProjectManager` plus an
      `AbstractSearchEngine` it wires together; it calls the engine's public API and does not
      reach into `IndexEngine`/`Project`.
    - **`index_kind` names an engine/backend pair** (`sparse_invfile` is new), and failures
      are typed: categories map to status codes and exit codes (see `docs/manual.md` §5).
    - **Both packages live in one repository** (this one), the engine at the root and the
      server under `server/`. Passages about a "sibling package" at another path, and about
      porting work across repositories after the fact, describe an arrangement that ended on
      2026-09-12: the two are now developed together and tested in the same CI run. See
      `../DEVELOPMENT_STRATEGY.md`.

    `docs/manual.md` is the current description of the implementation; where the two
    disagree, that one is right.
    Treat this as the standing default for "what's next" until told otherwise.

### §0. Implementation status (read on 2026-09-13)

What follows was obtained by reading the code on that date, not by reading this document.
Section 9 below is the roadmap this specification proposed; this section reports which parts
of it exist.

| Phase | State | Notes |
| :--- | :--- | :--- |
| 1. Foundation | complete | Three applications under `src/apps/`, one `ArgParseSettings` per command line, `parse_distance` in the place of the proposed `DistanceRegistry`. One index per dataset holds by construction: a project of the engine has one index. |
| 1.5. Interactive mode | complete, with one deviation | `interactive.jl` introspects the same settings object. `Term.jl` is not a dependency, so the forms are plain `REPL.TerminalMenus`. It is reached through the `interactive` subcommand, not by an `isatty` test, so it also cannot engage inside a job subprocess. |
| 2. Concurrency | complete, minus the request collector | The engine provides the reader-writer lock and the context pool, and a job runs as a subprocess, which is what keeps queries answerable while it runs. The reserved share is applied since 2026-09-13: `batch_threads_pct` bounds job execution as a number of concurrent processes and a number of threads each (`Executors.job_thread_budget`), and `serve` reports the result at startup. The query side is not bounded by a collector: requests are answered on the server's own thread pool, as Julia schedules them, and §2's `Channel` of pending requests was not built. |
| 3. Persistence and telemetry | complete | RocksDB, and an `op_log` with elapsed time and a real distance-computation count per request. The declared metadata schema arrived on 2026-09-13, in a different shape from the one proposed below: see the entry for §4.5 in the pending list. |
| 3.5. Job model and cursors | complete, with a deliberate change of persistence | Job registry with `queued`, `running`, `blocked`, `completed` and `failed`, `kill`, `gc`, `LocalCLIExecutor`, and result cursors. JLD2 snapshots were removed, because the engine persists its own index; Avro remains for `dump` and `load`. |
| 4. Web layer | complete | 34 routes, `/healthz`, `/readyz`, `/metrics`, join groups, and authentication (below). `/metrics` reports the counters of §5.8 since 2026-09-13. The routes were reorganized on 2026-09-13: the operations of a dataset are under `/api/v1/datasets/{id}/`, the two queries that read more than one dataset are under `/api/v1/search/`, and the prefix `/api/v1/simsearch/` that §5.1 to §5.3 below describe no longer exists. |
| 5. Full text and hybrid | complete | `ftsearch`, fan-out over a join group, `hybrid_search` with reciprocal rank fusion, and `QueryPolicy` for correction and expansion. The stemmer registry of §5.3 was **discarded on 2026-09-13**: what it was for is done by the query pipeline of `TextSearch.jl` — the text profile carries the lemma clusters, and `QueryPolicy` performs the orthographic correction and the expansion at query time — so neither `Snowball` nor `Languages` is a dependency and no stemmer is configured. Out-of-vocabulary tracking arrived on 2026-09-14: see the entry for it in the list below. |
| 6. Scripting packages | two of three | The Python client exists (`client`, `async_client`, `jobs.run_job`, `cursors`, `stress_client.py`). The Julia client (§8.3) exists since 2026-11-19 in `julia/`, as `SimilaritySearchClient`, with jobs and cursors and without the administration routes. §8.5, access without HTTP, is provided by the engine itself. The Node package (§8.4) was never started. |
| §3. Long-lived search policy | not implemented | `long_query_policy = "deny"` is in `config.toml` and no code reads it. No request is answered with 429, and no search is converted into a job. |

#### Pending work, in the order it is being addressed

1. ~~**Authentication (§4.1).**~~ Done on 2026-09-13. `[auth] enabled` in `config.toml`,
   false by default. With it enabled, every `/api/v1` endpoint requires a token and
   `/healthz`, `/readyz` and `/metrics` do not. A permission is `operation:dataset`, where
   the operation is `read`, `write` or `admin` and each one includes the ones before it, and
   the dataset is an id or `*`. Expiry is verified when a token is created and on every
   request. The first token is created against the working directory with
   `similarity-search add-token`, because a server with authentication enabled and no token
   refuses to start. **Still open:** the operation log records the token string presented by
   each caller, which is why reading the log is an administrative operation; storing a hash
   of it instead would make the log safe to read with `read`.
2. ~~**Remnants of the port.**~~ Done on 2026-09-13: the `JLD2` dependency, `src/snapshots.jl`,
   and the passages that described a snapshot file as current behavior were removed. The same
   day, item 5 added `parse_meta_schema` and `serialize_meta_schema` to `server.jl` (commit
   ee91116). Their docstrings describe the schema that was built, not the one §4.5 proposes.
   On 2026-11-24 the docstring of `descriptor_path` stopped saying that `descriptor.json` holds
   `meta_schema` and that a reopen restores secondary indexes: the declaration is read from the
   project, and `meta` has no index.
3. ~~**The 80/20 split**~~ Done on 2026-09-13. The keys were read by nothing, and job
   subprocesses ran on one thread each, because `Base.julia_cmd()` does not carry the
   `--threads` of the process that spawns them. `batch_threads_pct` now yields a pair,
   how many jobs at once and how many threads each, and each subprocess is started with
   that budget in `JULIA_NUM_THREADS`.
4. ~~**§5.8**, counters derived from the `op_log`~~ Done on 2026-09-13. `/metrics` reports
   requests per dataset and operation, distance computations, items inserted, and a
   histogram of request durations, alongside the gauges it already had. The values are
   accumulated in memory as each request is recorded, by the same call that writes the log
   record, rather than read back from the log: a collector polls every few seconds, and the
   log grows with every request. They therefore cover the running process and reset when it
   restarts, which is what a Prometheus counter does;
   `simsearch_process_start_time_seconds` reports when that was.
5. ~~**§4.5**, the declared metadata schema~~ Done on 2026-09-13, in a smaller shape than
   the one this document proposes, decided in that order:
   - **`meta` is declared, not indexed.** There is no `meta_idx_<field>` column family and no
     pre-filter over one. Filtering stays a post-filter, and the only indexes are the ones
     the engine already maintains: `keywords`, `refs`, `doc_id`.
   - **The declaration is a project-level object, not columns on the record.**
     `Schema.MetaSchema` is a list of `(name, type)` with `type` in `:string`, `:int64`,
     `:float64`, `:bool`, `:timestamp`; it is stored in the project and both packages read
     the same one. `MetadataRecord` keeps its fixed shape: giving it typed columns would make
     its Julia type vary per dataset, which propagates to every signature that mentions it,
     to the Avro of `dump`, and to a server that holds several datasets at once. The record's
     `schema_version`, written and never interpreted until now, says which declaration was in
     force when the record was written.
   - **Additive.** An undeclared field is stored as it arrives, a record need not carry every
     declared field, and `null` is an absent field. Declaring says what a field must hold
     when it is present.
   - **No validation of what is already written.** `declare_meta_schema!` reads no record;
     the declaration governs what is appended from then on. A `rebuild` is what rewrites the
     rest.
   - What declaring buys, with no index: the value is the type it claims, so a filter
     compares in that type. A field declared `:timestamp` compares as an instant rather than
     as the text that stores it.
   - `:geopoint` of the section below was dropped with the index that justified it.
6. ~~**Out-of-vocabulary tracking** (§5)~~ Done on 2026-09-14, as two readings that answer
   different questions:
   - **Over the queries**, continuously and at no measurable cost: `ftsearch` tokenizes the
     query against the vocabulary's own `TextConfig` and counts the tokens it does not
     contain. The counters live in the project, are written when it closes and every 256
     queries, and survive a reopen. A process that is killed loses the queries since the last
     write; this is a drift signal, not accounting.
   - **Over the documents**, on request: `vocabulary_report(handle; scan=true)` re-tokenizes
     every live document. That is a pass over the whole project, which is why it is not the
     default, and it is what `describe` reports.

   The distinction decides whether a `rebuild` helps. The query rate says the words being
   asked for are missing, and a rebuild fixes that only if those words are in the documents;
   the document rate says the words the project already stores are missing from the
   vocabulary, which is exactly what refitting corrects. `GET /api/v1/datasets/{id}/vocab`
   reports both (§5.8's vocabulary endpoint), and `describe`'s own copy of the computation
   was removed in favour of the engine's.
7. ~~**The inverted `id`/`doc_id` of the wire**~~ Corrected on 2026-09-14. A search result
   reported the caller's identifier as `id` and the engine's as `doc_id`, which is the
   opposite of the record it came from and of what `/fetch` answered; `POST .../delete` took
   the internal identifier under the name `doc_id`. An item is now `doc_id` (the caller's,
   possibly null) and `_id` (the engine's, always present) everywhere, `delete` takes `_id`,
   `exists` reports both alongside the `id` that was asked about, and `/fetch` no longer
   repeats one of them as `id`. No aliases: nothing is released, and two names for one field
   is how the confusion started.
8. ~~**The token in the operation log**~~ Done on 2026-09-14. Every record stored the
   `Authorization` header verbatim, so the log of a dataset held live credentials, `dump`
   copied them into every bundle, and reading the log meant being able to impersonate the
   callers in it. A record now carries `user`, the name on the token when it was valid, and
   `token_fingerprint`, the first eight bytes of its SHA-256. The endpoint keeps requiring
   `admin`: the log no longer carries a credential, but it does say who did what, which is
   an audit surface rather than a reading of the dataset.

   **Still open, and of the same family:** the token database stores each token as its own
   RocksDB key, and `GET /api/v1/admin/tokens` returns them in full. Storing a hash instead
   would mean the token is shown once, when it is created -- which is what
   `similarity-search add-token` already does -- and that revoking one takes the fingerprint
   rather than the token, since the listing would no longer contain it.
9. **The request collector of §2** — its purpose is served, its structure is not built.
   On 2026-09-15 the query side gained a bound: `max_concurrent_queries` searches run at
   once, derived by default from the thread split, and a request that finds every slot taken
   waits for one. That is a semaphore around the four search handlers, ten lines, not the
   collector this document describes: a channel of pending requests and a pool of worker
   tasks that every search passes through.

   What is still open is whether the collector adds anything over the bound. It would allow
   ordering or dropping the queue, which a semaphore cannot, and it would move every search
   onto a worker task, which costs a channel round trip on a server that is not busy. The
   measurements that would answer this are now reported: `simsearch_queries_waiting`,
   `simsearch_query_wait_seconds_total`, and the histogram of request durations. A server
   whose waiting count stays at zero does not need either.
10. ~~**Partitioned text indexes (§5.9)**~~ Implemented on 2026-11-09, in the engine and the
    server, for both text backends. A text
    project declares one `meta` field as its partition, and the engine keeps one set of
    posting lists per value of that field, next to the global lists. A search names a
    partition and evaluates only its documents. The scores are the global scores, because
    the vocabulary, the scoring statistics and the document vectors are shared. This changes
    the decision of item 5 that no `meta` field is indexed, for one field and equality only.

    What differs from §5.9, or was decided while implementing it:
    - `partitions(handle)` counts the items appended to each partition, including deleted
      items and items not indexed yet. The engine keeps no count of live items per partition.
    - A field declared `:string` in the `MetaSchema` holds one value per item, because the
      declared type refuses a list. A list of partitions needs an undeclared field.
    - `dump` and `load` needed no change: the bundle copies the project directory, which holds
      the partition field and the three column families. `rebuild` passes `partition_by` to
      the new project.
    - A read-only open now opens only the column families that exist on disk
      (`Project.existing_column_families`). Without that, every project written before this
      change would fail to open read-only, because it lacks the three new column families.
    - `similarity-search searchbatch` exited with code 0 after an engine error in a query: the
      `return` that should end the command was inside a `do` block. It now exits with the
      error's code. This was found by the test of an unknown partition.
    - Not done: a `partition` for `POST /api/v1/search/group`. Item 11 removes that route.
    - Measured on 2026-11-10 over the 446,857 documents of ReposMx in 91 partitions, with the
      114 document queries of its reference set (`manual/architecture.qmd`, "Partitioned Text
      Indexes"): 0.42 ms on average in a partition, 12.0 ms for the global search, and 373 ms
      for the global search followed by a filter. `declare_partition!` took 12.0 s. The
      results of the 1,140 partition searches equal those of the filtered global search.
11. **Removing `key`, `join_group` and `holds_metadata`** — decided on 2026-11-09, done on
    2026-11-10. Until then these three fields were used by one route, `POST /api/v1/search/group`. That
    route sent a text query to the members of a join group: one member chosen by `key`, or
    every text member with `key: "*"`. It returns the results grouped by `key`, and it reads
    each result's `doc_id` from the member marked `holds_metadata`. `hybrid` does not use them:
    it receives the ids of its two datasets.

    The reason is §5.9. A partition restricts a search to a group of records, and that is the
    case that comes up most often. `key` restricts a search to a field. Two ways to keep
    per-field search were compared:

    - **Each field in its own dataset, without `key` (chosen).** Each field keeps its own
      profile: its vocabulary, its document frequencies, its average length for BM25, its
      `TextConfig` and its backend. A field can be refitted, added or removed without touching
      the others.
    - **Each field as a partition of one project (rejected).** Each record would be appended
      once per field, with the field name as partition value. The fields would then share one
      profile. The document frequency of a token would be computed over titles and abstracts
      together. BM25 would compare a 10-word title with the average length of all the items,
      and score it as a very short document. Each field could not have its own `TextConfig` or
      backend, and a `rebuild` would refit every field. A record would have one `_id` per
      field, and a search without partition would return the same record more than once.

    Compared with today, the chosen option costs no storage and no memory: `key` already
    used one dataset per field. The searches run are the same, since the group route ran one
    search per member. What is lost, and what replaces it:

    - **One request for N fields.** The client sends N `ftsearch` requests. The Python client
      gets a helper, `ftsearch_fields(fields, text, k)`, where `fields` maps a field name to a
      dataset id. It sends the N requests concurrently through `async_client` and returns the
      results grouped by field name, the shape of the current route's response. This is the
      only replacement that needs code.
    - **Hydration from `holds_metadata`.** Each field dataset is appended with the record's
      `doc_id`, so its results carry it. The rest of the metadata comes from a `fetch` to the
      dataset that holds it, with the `doc_id`s of all the fields. The manual describes this;
      no code is needed.
    - **The list of datasets of a collection** (`GET /api/v1/datasets/{id}/join_group`). The
      caller keeps the map from field to dataset id. The server does not keep it, because a
      tag on each dataset that groups them is `join_group` again.
    - **Not planned:** a route that runs several searches in one request. It would save N-1
      HTTP round trips. It is worth adding only if a measurement shows that those round trips
      matter next to the time of the searches.

    To remove: `handle_ftsearch_group` and `handle_get_join_group` with their routes,
    `join_group_members`, `_hydrate_join_id`, the three fields at creation and in
    `descriptor.json`, `dump` and `load` (`server/src/server.jl`, `server/src/cli_handlers.jl`),
    `server/test/api/test_06_join_group_text_search.jl` and the parts of
    `test_05_dataset_admin_and_health.jl` about them, `ftsearch_group`, `get_join_group` and the
    three arguments of `create_dataset` in the Python client, and their text in
    `manual/server/manual.qmd`. A dump written before the removal must still load: `load` will ignore
    the three fields.

    What was done on 2026-11-10, beyond that list:
    - `POST /api/v1/datasets` refuses a request with any of the three fields with `400`, and
      the message says what replaces them. Ignoring them would create a dataset without what
      the caller asked for.
    - `dataset_descriptor` removes the three fields from a `descriptor.json` written before the
      removal, so `GET /api/v1/datasets/{id}` does not report them.
    - The Python helper is in `similarity_search/fields.py`, in two forms:
      `ftsearch_fields(client, fields, text, k, partition)` sends the requests one after the
      other, and `ftsearch_fields_async` sends them at the same time.
    - `test_06_join_group_text_search.jl` was replaced by `test_06_field_datasets.jl`, which
      tests one dataset per field, the `400` for each removed field, the two removed routes,
      and an old descriptor.
12. **A filter, a candidate budget and token queries in `ftsearch`** — done on 2026-11-10, for
    the migration of ReposMx (its `docs/plan-motor.md`, phase 1).
    - `ftsearch(h, q, k; filter, candidates)` has the semantics of `search`: it examines the best
      `candidates` results in order of score and returns the first `k` that satisfy the
      predicate. It works with `partition` too.
    - `SearchStats.candidates` is the number of results the index returned before the filter.
      When it equals the budget, a larger budget can return more results. ReposMx grows the
      budget 4 times until the page is full or this number is smaller than the budget.
    - A query can be a list of vocabulary tokens. They are searched without tokenizing them
      again, because tokenizing a token again can change it (`A2` becomes `A0` under a
      tokenizer that replaces digits). ReposMx searches the 16 tokens of highest idf of a long
      text this way. Joining them into a string changed the bag of tokens of 2 texts out of 1,721.
    - The decision of the ReposMx plan between widening the window and one pass bounded by
      `candidates` is settled by the second, with the widening done by the caller. The server
      route accepts `filter` with the budget of a filtered `search`. It does not accept a list
      of tokens: `text` must be a string.
13. **The beam search of a graph after a reopen** — found and fixed on 2026-11-18. While
    `index!` builds a `SearchGraph`, the context tunes the graph's `BeamSearch`
    (`index.algo[]`) and picks its hints, the starting points of a search (`index.hints`).
    Neither was saved. `open_project` rebuilt the graph with `BeamSearch()`, the default of
    SimilaritySearch, and no hints, so a search without `minrecall` started from random
    points.
    - Measured on 2026-11-18 over 20,000 random vectors of 64 dimensions: after `index!` the
      beam was `BeamSearch(bsize=11, Δ=1.21, maxvisits=9452)`, and a query took 2,534 distance
      evaluations. After a reopen it was `BeamSearch(bsize=4, Δ=1.0, maxvisits=1000000)`, and
      the same query took 350. The recall falls with the number of evaluations.
    - A search with `minrecall` is not affected: it uses `opt_beamsearch`, which is saved.
    - The fix saves both as the engine fields `:beamsearch` and `:hints` after `index!` and
      after `calibrate!`, and `restore_engine` sets them on the rebuilt graph. On 4,000 random
      vectors of 16 dimensions, 20 queries then returned the same results before and after a
      reopen, and 19 of them took the same distance evaluations. The other took 394 instead of
      384: the reverse links are rebuilt in one pass on open, so the order of a vertex's
      neighbors can differ from the graph that `index!` built in batches. A project saved before the fix has neither
      field until its next `index!` with new items or its next `calibrate!`.
    - The near-duplicate members of a graph (`index.members`, SimilaritySearch 1.6) are not
      saved either. The engine does not set `neardup`, so its graphs have no members.
    - The partition graphs of §5.10 need the same two fields, one value per partition. This
      was phase 0 of §5.10.
14. **Partitioned dense indexes (§5.10)** — designed on 2026-11-18; phases 1 (the engine)
    and 2 (the server, the CLI and the Python client) implemented on 2026-11-18. A dense project declares a partition field as a text project
    does. A small partition is searched with an exact scan of its members. A partition with at
    least `partition_graph_min` members has its own `SearchGraph` over the same vectors.

    What differs from §5.10, or was decided while implementing phase 1:
    - `partitions(handle)` returns `graph` for every project. It is `false` for a text
      partition, so the entries have one type.
    - The context of a partition graph has no status reporter. A project with many partitions
      would print one line per range of each graph.
    - A partition whose graph holds fewer members than its view, after a process stopped
      between the global graph and the partition graphs, is searched over the members its
      graph holds until the next `index!`. A partition that has no graph yet is scanned.
    - The exact scan builds an `ExhaustiveSearch` over the view for each query. It is a struct
      with two fields, and building it reads nothing.
    - A partition graph is not equal, query by query, before and after a reopen, and neither
      is the global graph (item 13). The tests compare the results of 80% of the queries.
    - Phase 2: `search`, `calibrate`, `POST /api/v1/datasets` and the partitions route carry
      `partition`, `partition_graph_min` and `graph`. `similarity-search build` takes
      `--partition-graph-min`, `searchbatch --partition` accepts a dense dataset, and
      `rebuild` keeps both settings. The engine gained `partition_graph_min(handle)` for that.
    - There is no calibration job, only the route; §5.10 named both.
    - The `search` route takes no `minrecall`, for a partition or for the whole dataset, so
      `NotTrained` is not reachable over HTTP. A calibrated partition is used through the
      engine's `search(...; partition, minrecall)`.
    - `partition` together with `beamsearch_overrides` answers `400`: the overrides are
      checked against the baseline of the global graph.
    - `calibrate` with `partition` does not write the descriptor. `beamsearch_baseline`
      describes the global graph.
    - Not done yet: phase 3, the measurement on real embeddings that sets
      `DEFAULT_PARTITION_GRAPH_MIN`.
15. **Leader and follower datasets (§5.11, issue #5)** — designed on 2026-11-22. Phase 1 done
    on the same date: keywords are metadata, and the engine no longer writes `idx_keywords`.
    Phase 2, the framework of followers in the engine, done on 2026-11-22 (`src/followers.jl`,
    `test/followers.jl`). The partitions of §5.9 and §5.10 become followers in phase 3.

    What differs from §5.11, or was decided while implementing phase 2:
    - The key source of a field of `meta` is `MetaValue(name)`. `MetaField` already names a
      declared field of a `MetaSchema` (§4.5).
    - The functions of a kind are `create_follower_state`, `open_follower_state`,
      `process_items!`, `close_follower_state!`, `check_follower_spec` and
      `check_follower_value`. They are not exported; a kind extends them qualified.
    - `create_follower` deletes the follower and raises when processing the items of the leader
      raises, for example a key that is not a string. It does not leave a follower behind.
    - When `sync!` of a follower raises inside `index!` or `append_items!` of the leader, the
      error raised afterwards is the error of the kind, with its own type, so that its category
      still maps to a status code. A warning names the follower and says to call `sync!`.
    - `follower_dir(workdir, leader, name)` is exported, for a caller that moves a leader with
      its followers.
    - `reload_datasets!` of the server skips a directory whose name is not a dataset id, such as
      `<leader>.followers`.
    - `rebuild_follower!` builds the follower in `<dir>.rebuild` and moves it in place when it is
      complete. `delete_follower!` also removes that directory.

    Phase 3, the partition follower, done on 2026-11-22 (`src/partition_followers.jl`,
    `test/partition_followers.jl`). What it implements, and what differs from §5.11:
    - `PartitionFollower(source; disjoint=true, graph_min=nothing)`, for a text or a dense
      leader. A sparse leader and a `graph_min` on a text leader raise `InvalidOption`.
    - A restricted follower accepts `search` (dense), `ftsearch` (text) and `calibrate!`
      (dense, `SearchGraph`). `searchbatch`, `allknn` and the other operations over the whole
      collection do not take a partition, as for the partitions inside a project (§5.10).
      `partitions(f)` lists the partitions.
    - The functions of §5.10 in `src/dense_partitions.jl` take the set of partitions as an
      argument. The partitions inside a project pass `engine.partitions`; a follower passes its
      own set. A follower adds members and builds its graphs under the write lock of the leader,
      whose vectors the graphs read.
    - `migrate_partitions!(leader, name; disjoint)` is the explicit migration of the engine.
      Its command belongs to phase 5. The calibrated levels of the partition graphs are not
      moved. A search with `partition` on a migrated project raises `InvalidOption`, and the
      message names the followers of the project.
    - `PartitionBy` and `declare_partition!` still create partitions inside a project. When they
      are removed is the open question of issue #5.
    - The tutorial uses a partition follower. `vocabulary_report(hb)` in the tutorial used a
      handle closed two blocks before, which raises `ProjectClosed` since issue #4; it now
      reopens the project.

    Phase 4, the keyword follower and `posting_list`, done on 2026-11-22
    (`src/keyword_followers.jl`, `test/keyword_followers.jl`). What it implements, and what
    differs from §5.11:
    - `KeywordFollower(source=Keywords(); distance=Dist.Sets.Jaccard())` is a `DictInvertedFile`
      of SimilaritySearch, keyed by the key itself. It has no vocabulary of its own: §5.11 and
      issue #5 planned one, from key to key number.
    - It keeps its inverted file in memory, and saves the keys of each item in the column family
      `keyword_items`, from which `open_follower` rebuilds it. The posting lists are not saved.
    - `search(f, keys, k; t, filter, candidates, stats)` ranks the items of the leader. A keyword
      follower has no restriction to one value: `open_follower(h, "kw=value")` raises
      `UnsupportedOperation`.
    - `posting_list(h, key; limit)` works on a keyword follower, a text project and a sparse
      project. Every list of the engine holds ids without weights, so it returns `Int32` ids.
      A dense project raises `UnsupportedOperation`.

    Phase 5, followers in the server, the command lines and the clients: designed in §5.12 on
    2026-11-22. `Periodic` runs as a task of `serve`, not as a job, because a job cannot write
    to a dataset that `serve` holds open.

    Phase 5a, followers in `serve`, done on 2026-11-22 (`server/src/followers_api.jl`,
    `server/test/api/test_18_followers.jl`). What it implements, and what differs from §5.12:
    - The engine gained `attach_follower!`, `close_follower!(leader, name)` and
      `open_followers(leader)`, so that the server does not read the fields of a leader handle.
    - The fourteen routes of §5.12, all through `_guard` (45 routes under `/api/v1`).
    - `serve` opens the followers of each dataset it loads or reloads. A follower that cannot be
      opened keeps its error in `app.followers`, and its status reports it as `error`.
    - `start_follower_task!` processes the periodic followers every `[followers] check_seconds`
      seconds (10 by default, in `config.toml`).
    - `kind`, `source` and `policy` of a status are the text of the engine: `PartitionFollower`,
      `MetaValue("repo")`, `OnIndex()`. The request uses the wire names of §5.12.
    - The calibration route of a partition takes `minrecall`, `numqueries` and `ksearch`.
    - Deleting a dataset also removes its directory of followers, which is empty by then.

    Phase 5b, the command lines, done on 2026-11-23 (`server/src/cli_handlers.jl`,
    `server/src/ctl_handlers.jl`, `server/test/cli/test_07_followers.jl`, and the `-ctl` part of
    `server/test/api/test_18_followers.jl`). What it implements, and what differs from §5.12:
    - `similarity-search` has `follower-create`, `follower-list`, `follower-sync`,
      `follower-rebuild`, `follower-delete`, `migrate-partitions` and `postings`.
      `similarity-search-ctl` has `followers`, `follower-create`, `follower-sync`,
      `follower-rebuild`, `follower-delete` and `migrate-partitions`. The two `follower-create`
      commands share their arguments (`add_follower_create_args!`) and build the same request
      (`follower_request`). `--policy periodic` takes `--periodic-seconds` and
      `--periodic-items`.
    - A command that writes a dataset opens it for writing. When another process holds it, such
      as a running server, it exits with code 5 and says to use `similarity-search-ctl`.
      `follower-list`, `postings`, `describe` and `searchbatch` open the dataset read-only.
    - `searchbatch --follower name=value` searches one partition. `searchbatch --follower name`
      of a keyword follower also exists, which §5.12 did not list: each query line gives `keys`
      and, optionally, `t`.
    - `rebuild` attaches the followers to the new project and prints the state of each one, with
      the command that makes it ready. `--rebuild-followers` rebuilds them in the same command.
    - `dump` copies the followers to `followers/` of the bundle before it copies the project, so
      that a follower never holds items that the copy of the project does not have. The manifest
      lists them. `load` copies them to `<id>.followers/` and attaches each one.
    - An argument with a fixed list of values can have a list for one command only
      (`CLI_CHOICES["follower-create:distance"]`, `field_choices`), because `--distance` of
      `follower-create` takes distances between sets. The interactive mode offers `(omit)` for an
      optional argument without a default.

    Phase 5c, the clients, done on 2026-11-23 (`server/julia/src/followers.jl`, the follower
    functions of `server/python/similarity_search/`, and the testset "followers, with the
    engine's names" of `server/test/api/test_17_julia_client.jl`). What it implements, and what
    differs from §5.12:
    - The Julia client has the names of §5.12. `open_follower` asks the server for the status of
      the follower, so an unknown name raises `UnknownFollower`. It does not check the value of a
      view: the first search with an unknown value raises `UnknownPartition`.
    - Its `FollowerStatus` has the fields of the engine's and `error`. A light test of the server
      checks that the fields stay equal. `close_follower!` does nothing.
    - `sync!` returns the number of items processed, as in the engine. `rebuild_follower!` and
      `migrate_partitions!` return a `RemoteFollower`.
    - The Python client has the functions of §5.12, in the synchronous and the asynchronous
      client. `follower_search` takes `vector` or `keys`, not both. `migrate_partitions` refuses
      a `disjoint` that is not a `bool` before it sends the request. The repository has no
      Python tests; the functions were checked on 2026-11-23 against a server started for the
      purpose, with httpx 0.28.1.
    - The calibration route of a partition of a follower now sends `confidence` and `heldout`,
      as the calibration route of a dataset does, because the `CalibrationLevel` of the Julia
      client needs them.
    - `manual/server/julia-client.qmd` has a section on followers.

    Phase 5d, the documentation, done on 2026-11-23. The server manual has a section
    "Followers" (what a follower is, the request, the policies, the routes, real responses, the
    errors, `partition_by` and `migrate-partitions`, the command lines, `rebuild`, `dump` and
    `load`), and `[followers] check_seconds` in its configuration section. The server tutorial
    has a step that creates a partition follower and a keyword follower over HTTP. §5.12 has
    "As built". Phase 5 is complete.

    Phase 6, plugins in the server: designed in §5.13 on 2026-11-23.

    Phase 6a, plugins in `serve`, done on 2026-11-23 (`server/src/plugins.jl`,
    `server/test/plugins/sse_test_plugin.jl`, `server/test/api/test_19_plugins.jl`, and three
    light testsets in `server/test/test_boundary.jl`). What it implements, and what differs from
    §5.13:
    - `load_plugins!(config; base_dir)` loads `[plugins]`, and `main_serve` calls it before it
      opens any dataset. A `PluginLoadError` stops the start, and the message names the plugin
      and the configuration file. `setup` runs before `register_plugin!`, so a plugin whose
      `setup` raises is not registered.
    - The wire names `Plugin.name`, as a string or as an object with options, for `source` and
      for `kind`. `GET /api/v1/plugins` (46 routes under `/api/v1`). The generated
      `config.toml` has a commented example of `[plugins]`.
    - Not in §5.13: `_guard` runs every handler with `Base.invokelatest`, and so does the task of
      the periodic followers. A task of the HTTP server keeps the world of the code that started
      the server, and the methods of a plugin loaded after that are not visible in it: the test
      plugin raised "method too new" when `api/19` ran alone. `main_serve` loads the plugins and
      then calls `run_serve` with `invokelatest`, so `serve` itself did not need it.
    - Not done yet: 6b (the command lines, the clients, the manual).

    Phase 6b, the command lines, the clients and the documentation, done on 2026-11-23.
    `similarity-search --config` loads `[plugins]` for the commands that open a follower
    (`run_cli_command`, `needs_plugins`). `follower-create` takes `--source-options` and
    `--kind-options` as JSON, in both command lines. `similarity-search-ctl plugins`. The Julia
    client has `plugins(conn)` and accepts a `Dict` for `kind` and `source`; the Python client has
    `list_plugins()`. The server manual has a section "Plugins", the tutorial a step that writes
    a plugin, and §5.13 "As built". Phase 6 is complete, and with it the phases of issue #5
    designed in §5.11. The decisions after phase 5 (§5.12) are in the queue of item 16.

16. **Binary sketches (`bitsketch`, Hamming distance)** — recorded as necessary on 2026-11-23,
    in the queue after phase 6 of issue #5. Issue #1 lists them under "Later, not required for
    a first version"; they are now required. A binary sketch is a projection of each dense
    vector to a vector of bits (`SimilaritySearch.Projections.bitsketch`), searched with the
    Hamming distance. The engine has scalar quantization since 2026-11-20 (commit 1dc5e62,
    `Quantized(SQ(...))` in `DenseVectors`); it has no sketches, and the server exposes neither
    quantization nor sketches. The scope (the engine, the server, reranking with the original
    vectors) is designed before it is implemented: §5.14, proposed on 2026-11-23.

    Phase 7a, the engine, implemented on 2026-11-23 (`src/sketches.jl`, `Sketched` in
    `src/specs.jl`, `test/sketches.jl`). What it implements, and what differs from §5.14:
    - A sketched project keeps the state of a quantized one (`QuantState`, the file
      `dense_codes.mmapdb`, the fitting at the first `index!`, `keep_vectors`), with a
      `SketchEncoder` in place of an `SQEncoder`. `isquantized(engine)` is true for both, and
      `issketched(engine)` for a sketched one. `fit_quantizer!` fits either encoder.
    - The encoder saves only the anchors that its hyperplanes use, not the fitting sample that
      `AnchoredDistantHyperplanes` keeps. A fitting that keeps fewer hyperplanes than asked
      raises `InvalidOption`, which names `hsel` and `entquantile`.
    - The second evaluation applies to `search`, `search` with a partition, `searchbatch` and
      the `search` of a view of a partition follower. It reads the kept vectors as
      `fetch_items` does, outside the lock of the engine, as an `append_items!` writes them.
    - Before the encoder exists, `search` of a sketched project raises `NotTrained`; a quantized
      project answers with no results.
    - `AnchoredDistantHyperplanes` and `QuantSketch` draw their samples from the default random
      generator of Julia, so the `rng` of `fit_quantizer!` selects only the rows of the sample,
      and two fittings of the same data can select other anchors.
    - Distances between sketches tie often at 1 and 2 bits. A graph reopened from disk can
      order tied results differently, because it visits the neighbors of a vertex in another
      order; the distances are the same. The test compares distances for a graph.
    - The measurements of item 7 of §5.14, taken on 2026-11-23 on SISAP 2025 `ccnews` (dev):
      603,664 vectors of dimension 384, `NormCosine`, the first 1,000 `otest` queries, the gold
      top 10 of the file, 32 threads of geoint0. Recall@10 without the second evaluation:

      | bytes per vector | `AnchoredDistantHyperplanes` | Gaussian projection | random rotation | PCA |
      |---|---|---|---|---|
      | 64 (2 bits × 256) | 0.388 | 0.500 | 0.580 | 0.579 |
      | 128 (4 bits × 256) | 0.430 | 0.571 | 0.714 | 0.805 |
      | 256 (8 bits × 256) | 0.432 | 0.583 | 0.734 | 0.929 |
      | 384 (8 bits × 384) | 0.456 | 0.652 | 0.988 | 0.951 |

      The hyperplanes used the provisional options in this table (`hsel=16m`, `henc=4096`,
      `entquantile=0.9`). The rotations are `QuantSketch` over `RandomProjections`: a random
      orthogonal matrix (QR of a matrix of normal values), and PCA fitted on the sample. At the
      same memory, the hyperplanes gave the lowest recall at every width. Through the engine,
      `Quantized(SQ(8))` (384 bytes) gave 0.988 and `Quantized(SQ(4))` (192 bytes) 0.909. The
      user decided on 2026-11-23 that hyperplane sketches are not the quantization for the
      vectors of language models; `Sketched` gets defaults that are good and scale, without more
      tuning.
    - Options of the fitting, at 8 bits × 256 and 1 bit × 1,024: `henc` (1,024 to 8,192) and
      `samplesize` (4,096 to 65,536) changed recall@10 by less than 0.015. `entquantile=0.5`
      raised it by 0.061 and 0.075 at the same cost. `hsel=64m` raised it by 0.055 and 0.062,
      with a fitting 2.4 and 5 times as long. The defaults are now `hsel=16hyperplanes`, `henc=1024` and
      `entquantile=0.5`; over 3 seeds, recall@10 was 0.483 to 0.493 at 8 bits × 256, and the
      fitting took 0.1 s at 256 hyperplanes, 0.8 s at 1,024, 2.6 to 3.9 s at 2,048 and 8.2 to
      11.9 s at 4,096. The fitting does not depend on the size of the collection.
      `Sketched` checks that `hsel * (1 - entquantile) >= hyperplanes` when it is created.
      SimilaritySearch issue #153 (2026-11-23) proposes the same defaults for
      `AnchoredDistantHyperplanes`: its defaults (`hsel=1024m`, `henc=8192`, `entquantile=0.9`)
      gave 0.03 to 0.04 more recall@10 with a fitting 100 to 140 times as long (10 s at 256
      hyperplanes, 41 s at 1,024).
    - The engine with the defaults: `index!` of the 603,664 vectors took 5 s, recall@10 was
      0.490, and `rerank=4` (with `keep_vectors=true`) gave 0.734. Before that, `index!` took 55
      to 66 s for a sketched project and 5 to 7 s for a quantized one: `_fit_quantizer!` built
      its sample with `reduce(hcat, generator)`, which copies the matrix at each column. The
      sample is now filled column by column, and a quantized `index!` takes 2 to 3 s.

    Phase 7b, the server and the clients, implemented on 2026-11-23 (`parse_storage`,
    `storage_dict` and `encoder_dict` in `server/src/server.jl`; `server/test/api/test_20_storage.jl`,
    `server/test/cli/test_08_storage.jl`, and a testset in `test_boundary.jl`). What it
    implements, and what differs from §5.14:
    - `POST /api/v1/datasets` takes `storage`, an object with a `kind` (`float32`, `quantized`
      or `sketched`) and the fields of that kind; only `kind` is required. A field that is absent
      takes the default of the engine's constructor, so the defaults stay in the engine. An
      unknown kind or field, a value of the wrong type, a value that the constructor refuses, a
      `storage` on a text or sparse dataset, and a distance that the storage does not take answer
      `400` with `InvalidOption`.
    - `GET /api/v1/datasets/{id}` reports `storage`, with every field, and `encoder` (`fitted`,
      `dimension`, `min`, `max`, `bytes_per_vector`, `staged`, and `bytes_on_disk_per_vector`
      for sketches), read from the project. They are `null` for a dataset that is not loaded,
      as `meta_schema` is; `descriptor.json` does not hold a copy. `staged` counts the vectors
      not encoded yet: a sketched dataset keeps its first 64 staged and answers `409 NotTrained`.
    - `append` indexes, so the first `append` fits the encoder on its own vectors: on at most
      `samplesize` of them, and a quantized dataset fits its range on a first request of a few
      vectors. The manual says to send a first request with enough vectors. A way to delay the
      fitting is not designed.
    - `build --storage JSON` takes the same object. `describe` reports the distance of the
      dataset (it reported the distance between codes), `storage` and `encoder`; its distance
      statistics search with the kept vectors, and are `null` without them or for a sketched
      dataset with `rerank` 0, whose results have distances between sketches.
    - `rebuild` encodes the kept vectors again with a new encoder and the same storage. A
      quantized or sketched dataset without `keep_vectors` is refused with exit code 2 before
      anything is moved. Before this, `rebuild` read the vectors with `stored_payload`, which
      returns `nothing` for codes, so every item of a quantized dataset was dropped (found by
      reading the code; no test had a quantized dataset to rebuild).
    - `dump` and `load` copy the project, so the storage and the fitted encoder are kept; the
      test compares the results before and after.
    - The Julia client has `create_project(...; storage)`, with a `Dict` or a `NamedTuple` in
      the wire form, and `project_info` reports `storage` and `encoder`. The Python clients have
      `create_dataset(..., storage=None)`; they were checked against a server with a script
      outside the suite, as in phase 5c.
    - Found and corrected: `parse_distance` accepted `jaccard` for a type that does not exist
      (`Dist.Jaccard`), so such a dataset failed with `500`; the name is removed, and an unknown
      distance answers `400 InvalidOption` instead of `500`. The choices of `build --distance`
      listed `NormalizedCosine`, which `parse_distance` did not accept; they are now `L2`,
      `SqL2`, `Cosine`, `NormCosine`, `Angle` and `NormAngle`.
    - `fetch` does not return the vector of an item, for any storage, as before.

    Phase 7c, the documentation, written on 2026-11-23: "Storage of Dense Vectors" in the
    server manual (the fields, the measurements on `ccnews`, which storage to use, rotation and
    centering, the fitting at the first `append`, the distances of the results, the errors),
    step 9 of the server tutorial, the `storage` keyword in the page of the Julia client, and
    "Sketched Dense Indexes" in the architecture page of the engine, with the comparison of the
    models and the measurements of the defaults. The requests of the manual and the tutorial
    were sent to a server, and their responses are copied from it.

    The order of the queue, set on 2026-11-23: phase 6b of issue #5; then binary sketches; then
    the decisions after phase 5 of issue #5 (§5.12, "Decided after phase 5": the event
    dispatcher in place of the policies). Scalar quantization in the server (issue #1), pending
    when the queue was set, was done in phase 7b with the sketches.

17. **Events of a project** — the event dispatcher of decision 1 of "Decided after phase 5"
    (§5.12), next in the queue after the sketches. Designed on 2026-11-23 in §5.15: one event
    per call of the engine that changes the leader, with the range of the `_id`s it affects,
    and the followers as observers of those events. The user decided the six questions on
    2026-11-23 (§5.15, "Decided"): `ItemsIndexed` only, errors of observers do not fail the
    leader, `OnWrite` stays as a name of `OnIndex`, `Periodic(items)` is processed in
    `on_event`, and the API is public.

    Phase 8a, the engine, implemented on 2026-11-23 (`src/events.jl`, `test/events.jl`). What it
    implements, and what differs from §5.15:
    - `ProjectEvent`, `ItemsIndexed(sp, ep)`, `ProjectObserver`, `on_event`, `observe!`,
      `unobserve!` and `observers` are exported. A handle holds its observers, the number of
      indexed items already reported (`reported`, set to `indexed_length` when the handle is
      created or opened), and a lock. `append_items!` and `index!` end with
      `_report_indexed!`, which reports the items from `reported + 1` to `indexed_length`. An
      `_id` is therefore reported once by a handle, also when an earlier call failed before it
      reported: the next call reports its items too.
    - The events of a handle are reported one at a time, under its lock, in the order in which
      the observers were added. An error of an observer is written to the log with `@error`,
      and the call of the leader returns. `close_project!` removes every observer.
    - `Follower <: ProjectObserver`. `create_follower`, `open_follower` and
      `rebuild_follower!` add it to the observers of the leader, and `close_follower!` removes
      it. `on_event` applies its policy: `OnIndex` and `OnWrite` call `sync!`;
      `Periodic(items=n)` calls it when the lag reaches `n`; `Manual` and `Periodic(seconds)`
      do nothing. An error of `sync!` stays in the log and in `follower_status(f).error`.
      `_sync_followers!` was removed.
    - Changed behavior: an `OnIndex` follower of an exact or sparse leader processes the new
      items in `append_items!`, where they become searchable; before, it waited for `index!`.
      An `OnWrite` follower of a staging leader now processes at `index!`, as `OnIndex`.
      `append_items!` and `index!` no longer raise the error of a follower, and an `append` of
      the server answers `200` for the items it stored (the test `api/18` changed with it).
    - Opening a follower still processes nothing. A follower that lags, because it was closed
      or the process stopped, processes what it missed at the next event of its leader, or at
      `sync!`. §5.15 said that it processes it when it opens.
    - Phase 8c, the documentation, done on 2026-11-23 (§5.15, "As built"): the architecture
      page, the server manual, both tutorials and the page of the Julia client.
    - Phase 8b needed no code. The user decided on 2026-11-23 to keep the check of `items` in
      the task of the server, which processes a follower opened with a lag of `items` or more
      (§5.15, decision 5).

18. **Responses without cursors** — designed on 2026-11-23 in §5.16, with the decisions of the
    user. A search answers its `k` results in one response, and the server has no cursors. A
    dataset has `max_k`, the largest `k` that a request can ask for, set when it is created,
    100 by default. A middleware of the server compresses large responses with gzip. A binary
    format of results is postponed. The user reviewed Avro on 2026-11-23: phase 9c replaces
    the Avro file of `dump` with JSON lines written with JSON3, and Avro leaves both packages.

    Phases 9a (the server and the clients) and 9b (the documentation) done on 2026-11-23, and
    phase 9c (JSON lines in place of Avro) on the same date (§5.16, "As built").

The stemmer registry of §5.3 and §9's phase 5 is not on this list: it was discarded. Stemming
was the way this specification proposed to make a query match a word it does not equal. That
is now the work of the query pipeline of `TextSearch.jl`, which the engine exposes through the
text profile and `QueryPolicy`: the profile carries lemma clusters and the expansion network,
and the policy applies orthographic correction and expansion to each query. Passages below
that describe `StemmerRegistry`, a `stemmer` field of `TextConfig`, or `Snowball` as a
dependency describe a design that was not built and will not be.

### §1. System Overview & Application Architecture

`SimilaritySearchServer` is a high-performance, vector and full-text search engine built on top of `SimilaritySearch.jl` (v1.2.0) and `TextSearch.jl` (v1.1.0). The system is designed to provide both standard vector database integration and advanced topological graph operations through a robust CLI and HTTP REST API. Both interfaces are almost equivalent and can do almost the same operations, but going coherent with their medium design; one important difference is that cli don't need tokens to access indexes and datasets.

Use local packages to provide faster access and development connection

* `SimilaritySearch.jl` can be accessed locally at /home/sadit/Research/SimilaritySearch.jl
* `TextSearch.jl` can be accessed locally from /home/sadit/Research/TextSearch.jl
* `SimilaritySearchEngine.jl` can be accessed locally from /home/sadit/Research/SimilaritySearchEngine.jl
* `RocksDB.jl` can be accessed locally from /home/sadit/Research/RocksDB.jl

!!! warning "Path/name correction"
    The previous draft referenced `TextSearchjl` (missing dot) and, in later sections, `RocketDB.jl`. Verified against each package's `Project.toml`: the packages are literally named `SimilaritySearch` (v1.2.0), `TextSearch` (v1.1.0), and `RocksDB` (v1.0.0). All references below use these exact names. `RocksDB.jl` wraps the real Facebook/Meta RocksDB C library — built from upstream `facebook/rocksdb` (v11.1.2) via BinaryBuilder — through a `RocksDB_jll` dependency.

!!! note "Nuance: `RocksDB_jll` isn't unregistered in the abstract — it's a newer local dev build deliberately shadowing an outdated registered one"
    `JuliaBinaryWrappers/RocksDB_jll.jl` v8.9.1 (missing `bzip2`/`liburing` support) is already published in the General registry under the exact UUID `RocksDB.jl` depends on (`ed16a602-456b-4bce-8851-d9cfcf778d34`). `Manifest.toml` currently resolves it to a local `path = ".../dev/RocksDB_jll"` dev build (v11.1.2) instead, specifically because that registered version is incomplete — with an eventual Yggdrasil PR planned to bring the registered `RocksDB_jll` itself up to date. State this precisely in deployment docs rather than "`RocksDB_jll` doesn't exist in General": it does, it's just outdated, which is why this app pins to the local path dependency for now — meaning a from-source or vendored build step is currently required to reproduce the dev environment on a fresh machine, not merely `Pkg.add`.

* **Runtime Environment:** The application is packaged as a native Julia 1.12 App, utilizing the `[apps]` directive in `Project.toml` for standard installation and deployment without requiring static cross-compilation.

!!! warning "Julia version compatibility"
    `SimilaritySearch.jl`'s `Project.toml` pins `[compat] julia = "^1.10"`. Targeting the Julia 1.12 `[apps]` mechanism is fine (1.12 satisfies `^1.10`), but pin the *app's own* `Project.toml` to `julia = "1.12"` explicitly rather than leaving it open, since the `[apps]` directive is still a relatively new mechanism and behavior can vary across minor releases.


* **Three Command Line Interfaces (CLI):** The entry point (`@main`) utilizes `ArgParse.jl` strictly to handle startup arguments. Supported CLI commands include:
* Metric operations (similarity-search):
  * `build`: Creates an index with raw files that can be used to start in a warmup index for the web api, it can use dumped meta-data and vectors or h5 files for vectors; it accepts distances, a projection or a bitsketches or dimensional reduction or scalar quantization; it accepts reranking (in which case it saves both original and reduced-sketched-quantized data). It must support for arguments that allow to do everything, and the application ensure a nice interface to deal with all of these pipelines.

    !!! warning "Quantization/projection/sketching are not index constructor kwargs"
        In `SimilaritySearch.jl`, dimensionality reduction (`Projections` module: `RandomProjections`, `HadamardProjection`, and also `SphericalEmbedding` — a third transform for MIPS-to-metric-style embedding, with separate `transform`/`transform!` for the data side and `transform_query`/`transform_query!` for the asymmetric query side), binary sketches (`bitsketch`), and scalar quantization (`ScalarQuant` module) are **standalone transforms applied to the raw database** (`transform`/`transform!`), not keyword arguments accepted by `SearchGraph(...)` or `ExhaustiveSearch(...)`. The scalar-quantization type names need correcting too: it's `SQu2Vec`/`SQu4Vec`/`SQu8Vec` (plus matching `SQu2Database`/`SQu4Database`/`SQu8Database`), not bare `SQu2`/`SQu4`/`SQu8`; and `SQgu4`/`SQgu8` are **not struct/type names at all** — the `gu4`/`gu8` variants are `quantize(X; ...)` functions returning plain `UInt8` arrays, evaluated at search time via `Dist.NormCosine()`/`Dist.SqL2()`, not a bespoke quantized-vector type. The real `build` pipeline is therefore:
        1. Load raw vectors (h5 or dumped format).
        2. Optionally apply one transform (`transform!`) to produce a reduced/sketched/quantized `AbstractDatabase`.
        3. Build the index (`SearchGraph`/`ExhaustiveSearch`, or the data-parallel `ParallelExhaustiveSearch` — see the note below) over the *transformed* database.
        4. If `--rerank` is requested, additionally persist the *original* (untransformed) database, since `rerank!(dist, original_db, queries, knns)` needs the exact vectors and an exact distance function — the library does not manage two parallel representations for you.
        The `build` CLI flags should reflect this as an explicit pipeline (`--transform gaussian-projection:128`, `--rerank-with-original`), not as flat index-constructor options.

    !!! note "A third exact-search index type exists: `ParallelExhaustiveSearch`"
        Alongside `SearchGraph` (approximate, graph-based) and `ExhaustiveSearch` (exact, single-threaded scan), `SimilaritySearch.jl` also exports `ParallelExhaustiveSearch` — a data-parallel exact brute-force scan. For small-enough datasets, or as a ground-truth generator for §5.6 calibration, `build`'s `--index-kind` should offer this as a third option, not just `searchgraph`/`exhaustive_search`. This also means every place in this spec that enumerates dense `index_kind` values needs a third entry — see the correction to §1's one-index-per-dataset note below.

    !!! note "Rerank is straightforward given the one-index-per-dataset + join-dataset pattern above"
        Given the strict one-index-per-dataset rule, `--rerank-with-original` produces **two separate datasets that share the same `doc_id` sequence**: the primary dataset (transformed/reduced/quantized vectors, backing the actual `SearchGraph`/`ExhaustiveSearch` index that is searched) and a companion original-vectors dataset (no index — or a trivial flat/exhaustive one — just random-access-by-id storage of the exact vectors). `build --rerank-with-original` must therefore also record **two distance functions** in the index's metadata: the one the primary index was built/searched with (possibly a distance appropriate to the transformed space, e.g. Hamming for a bitsketch), and the exact distance used for the final `rerank!(exact_dist, original_db, queries, knns)` pass. At query time: search the primary (transformed) index for candidates, batch-fetch those candidate ids from the companion original-vectors dataset, then call `rerank!` with the exact distance. This is exactly the join-dataset use case above, just with "companion original-vectors dataset" playing the role of the metadata-holding dataset.

  * `searchbatch`: Executes heavy offline batch queries from file inputs, natively returning an `(ids, dists)` tuple; it uses a built index, note that this implies that understand all the set of possible variants in the index. `--edit-correction` (a flag, off by default) opens a text dataset with edit correction, the same setting `POST /api/v1/datasets` stores as `edit_correction`; the flag decides it for that run, independently of `descriptor.json`, and a dataset without text exits with code 2.
  * `allknn`: Executes heavy offline `allknn` operation. it uses a built index, note that this implies that understand all the set of possible variants in the index.
  * `neardup`: Executes heavy offline `neardup` operation. it uses a built index, note that this implies that understand all the set of possible variants in the index.
  * `fft`: Executes heavy offline `fft` operation. 
  * `hsp`: Executes heavy offline `hsp` operation. it uses a built index, note that this implies that understand all the set of possible variants in the index. It is solved with `hsp_queries`, it also requieres a set of queries, and the index to produce the input for `hsp_queries`.

    !!! warning "`fft`/`neardup`/`hsp` do not all require a pre-built index"
        Verified signatures in `SimilaritySearch.jl`:
        - `fft` and `dnet` (now under `SimilaritySearch.KCenters`) operate directly on the raw database, no index needed at all. E.g. `SimilaritySearch.KCenters.fft` is a diversity-sampling/clustering-seed routine, not a graph query.
        - `neardup` has two forms: `neardup(idx::AbstractSearchIndex, ctx, X, ϵ; ...)` (index-based) **and** `neardup(dist::PreMetric, X::AbstractDatabase, ϵ; recall=1.0, ...)` (index-free, builds a throwaway index internally at the requested recall). Either is valid depending on whether the user already has a persisted index to reuse.
        - `hsp` is **not an exported function name** — the real entry point is `hsp_queries(dist, X::AbstractDatabase, Q::AbstractDatabase, knns::AbstractMatrix)`, and it requires knn candidate lists (`knns`) computed beforehand (e.g. via `allknn` or a batch `search`), plus an explicit query set `Q`. The CLI command can still be named `hsp` for consistency, but its implementation must first obtain/compute `knns`, then call `hsp_queries`. Document this data dependency explicitly in the command's help text.
        - `allknn(g::AbstractSearchIndex, ctx, k; ...)` and `closestpair(idx::AbstractSearchIndex, ctx; min_k=8)` genuinely require a pre-built index — the original claim holds for these two only.

  * `describe`: Describe a dataset and its indexes; also extracts distance statistics and other useful metric statistic from a dataset to help people know about their data.
  * `rebuild`: Rebuild indexes for the given dataset, useful for many deletions. Use specific functions when available and full reindexing when no other way is possible.

    !!! note "Resolved: `rebuild` for full-text indexes is required and must be supported, not only for deletions"
        Confirmed: `TextSearch.jl`'s `Vocabulary` is built once from a training corpus; a token unseen at training time resolves to sentinel id `0` on lookup, and — verified in `bagofwords!` — is then **dropped outright** before it ever reaches a bag-of-words or posting list, not stored under id `0`. Documents appended later via `push_item!`/`append_items!` only ever read the existing `voc`, never mutate it — there's no automatic re-training. `rebuild` for a text index (`invfile | bm25_invfile`) must therefore support two modes: (a) a full re-tokenization/re-vocabulary pass (rebuilds `Vocabulary` from the current live document set and re-indexes from scratch — the only way to recover from vocabulary drift), and (b) a lighter "just compact posting lists" pass. Mode (b) is **BM25-only**: `filter_lists!` exists only on `BM25InvertedFile` — `InvertedFile` (which recently merged the old `WeightedInvertedFile` and `BinaryInvertedFile` into a single type in `SimilaritySearch.jl`) has no equivalent posting-list-compaction function, so `rebuild` on it only ever has mode (a) available; document this asymmetry in the CLI help rather than implying mode (b) applies uniformly across both text index kinds. Track an OOV-rate metric per text index (exposed via `describe`/`GET .../vocab`, see §5.4) as the trigger signal for when a full `rebuild` (mode a) is actually needed versus mode (b) being sufficient — `Vocabulary` already carries the raw counters this needs (`occs`, `ndocs`, `trainsize`, `avgdoclen(voc)`), see §5.4's update for the concrete APIs.

    !!! danger "Correction: `filter_lists!` does not exist anywhere in the current library source — mode (b) above isn't implementable yet"
        Grepped both `TextSearch.jl` and `SimilaritySearch.jl` (the local dev packages this app pins to) for `filter_lists!` or any other posting-list-compaction function on `BM25InvertedFile`/`InvertedFile`: nothing exists. The claim above ("mode (b) is BM25-only via `filter_lists!`") was accurate against an earlier library snapshot but is stale now — *neither* text index kind has any lighter compaction mode today, not just `InvertedFile` lacking BM25's. The CLI `rebuild` command (implemented — `execute_rebuild` in `cli_handlers.jl`) therefore only implements mode (a), uniformly for text *and* dense index kinds: a full reindex from the dataset's current live (non-tombstoned) documents. Since every dense/text index here is a dense array with no notion of a gap, purging tombstones means renumbering survivors to fresh sequential doc_ids (`1..n'`) and rewriting their metadata rows accordingly, not merely filtering in place — dense needed the same full-reindex treatment text always required, once it turned out neither kind has a lighter path. This also required persisting `deleted_ids` into the JLD2 snapshot for the first time (previously tombstones lived purely in a running server's in-memory `engine.deleted_ids`, invisible to a `rebuild` CLI subprocess); `handle_delete_item` now resaves the snapshot for this reason. For a `SearchGraph`, the fresh index is additionally passed through the real `SimilaritySearch.rebuild(g, ctx)` (a genuine library function — full topology recomputation seeing the whole survivor set at once, distinct from and not a replacement for the reindex itself) as a bonus optimization pass. If a future library version ships a real compaction primitive, mode (b) can be added as a lighter alternative then — don't add a CLI flag for it before it exists.

* Server (`similarity-search-serve`):
  * `serve`: Binds to a host/port and starts the web server in the current (or given) dir as working directory (place to store metadata, RocksDB databases); always foreground yet possible attached to a tmux. This is the only command this binary exposes — it is deliberately a thin, single-purpose entry point so it can be the unit that gets supervised (systemd/tmux/container `CMD`), restarted, and resource-capped independently of the administrative tooling below.

    !!! note "`serve` has two responsibilities, not one: it is both the HTTP/API server and the heavy-Job dispatcher"
        `similarity-search-serve` is the process that binds the HTTP/API surface (§5) **and**, in the same process, runs the §2 Internal Application Scheduler and the §5.5 `JobExecutor` that dequeues `queued/` jobs from the spool and dispatches their `LocalCLIExecutor` subprocesses against the reserved 20% compute pool. There is no separate job-dispatcher binary or background daemon — dispatching heavy jobs is an explicit second responsibility of this one command, on par with answering requests, not an incidental side effect of the HTTP layer being up. Consequently `serve` going down (crash, restart, `systemd`/container supervision cycling it) also stops job dispatch: any job left in `running/` when that happens is picked back up (or requeued) on the next `serve` startup by replaying the spool exactly as §5.5 already describes for crash recovery — the same process boundary that owns request-serving is the one that must own that recovery step, since it's the only thing with the `queued/`↔`running/` `rename` ownership (§5.5).
* Admin and operative (`similarity-search-ctl`):

    !!! note "`admin` is a control-plane client, not a second process touching the same RocksDB files"
        RocksDB's exclusive process-level lock is real for **writers**: a second OS process cannot safely open the same column families for writing while `similarity-search-serve` already holds them, and `RocksDB.jl` doesn't work around that. Correction to a previous claim here: `RocksDB.jl` *does* ship a first-class, ergonomic `opendb(path; read_only=true, column_families=...)` mode explicitly documented for "inspecting a database another process still has open for writing" — so a local `admin` process reading `list`/`log`/`stats` directly off the RocksDB files, concurrently with a running `serve`, is technically supported by the library, not just unsafe-but-tempting. The resolved design still has `similarity-search-ctl` talk to a *running* `similarity-search-serve` instance over HTTP for every command below — but the reason is **consistency and correctness, not a hard technical wall**: one code path regardless of whether `admin` is local or remote; a `dump` that needs a consistent point-in-time view across CFs (RocksDB's own hand-written `Snapshot`/`RocksDBSnapshotView` API, §4.2, is the right tool for that, and only the process already holding the DB open conveniently has one); and `kill` needing to reach a process handle the *server* itself tracks rather than `admin` guessing at a pid from a stale file. By default it targets `http://127.0.0.1:<port>` (or a unix socket) of a server in the same workdir and authenticates with a local admin credential auto-provisioned into the workdir on first `serve` (a file only the workdir owner can read) — so, consistent with the "CLI doesn't need tokens" principle noted in this document's introduction, a local operator never has to manage a token by hand. Pointing `admin` at a *remote* server (`--host`/`--port`) requires passing an explicit admin-scoped token instead, since there is no workdir to read the local credential from. If `similarity-search-serve` is not running, `list`/`log`/`stats`/`dump` fail with a clear "server not reachable" error rather than silently reading stale files — a deliberate choice to keep one behavior, even though a read-only local fallback is technically possible now that `opendb(read_only=true)` is confirmed to exist; adding that fallback later is a pure availability optimization, not a correctness fix. `jobs queue|result|block|resume|kill|gc` are the one exception where a *local* `admin` could in principle bypass HTTP and manipulate the `jobs`/`cursors` spool directories (§5.5) directly, since those are plain files safe for multiple processes to touch — but `admin` still goes through the HTTP surface by default even for these, so there's one code path regardless of whether `admin` is local or remote, and so `kill` reliably reaches a process the *server* knows about (rather than `admin` guessing at a pid from a stale file).

  * `list`: Lists available datasets/indexes known to the running server.
  * `log`: Extract logs from the given index (proxied from the server's view of its own `*_log` column families).
  * `stats`: Extract and compute statistics usage and costs from the given index.
  * `dump`: Exports graph topology and metadata for backup/migration purposes. Implemented as submitting a `dump` Job (§5.5) and downloading its result once done.
  * `load`: Imports indexes and datasets from dumps (prev output). Implemented as a `load` Job.

    !!! warning "`dump`/`load` need a persistence format that doesn't exist yet in either library"
        Neither `SimilaritySearch.jl` nor `TextSearch.jl` ships save/load for their index structs (`SearchGraph`, `InvertedFile`, `BM25InvertedFile`) — confirmed by source inspection (no `serialize`/`save`/`load` anywhere in either package). `dump`/`load` (and crash recovery) require building this serialization layer from scratch. See the new **§4.4 Persistence Layer (JLD2 for index snapshots, Avro for datasets & wire format)** below for the chosen design.

  * `add-token`: Add a token for the index with the specific permisions (appends, searches, allknns, etc.) must record the creation time, and the expiration time. Useful for remote applications accessing the index.
  * `del-token`: Delete a token
  * `prune-tokens`: Delete tokens already expired.
  * `log-tokens`: List the log of tokens (added and deleted, backed in the same dataset of tokens with different column families)
  * `jobs queue`: Lists jobs currently queued/running (HTTP-proxied `GET /api/v1/jobs`, see §5.5).
  * `jobs result <job_id>`: Fetches a finished job's result payload.
  * `jobs block <job_id>` / `jobs resume <job_id>`: Pauses a *queued* job so the scheduler skips it (e.g. to let other jobs drain first), and releases it back into the queue. Adds a `blocked` status to the Job state machine (§5.5), distinct from `cancelled`.
  * `jobs kill <job_id>`: Forcibly terminates a *running* job (sends the terminate signal to its `executor_handle` via the `JobExecutor`'s new `kill(handle)` method — see §5.5 update). Distinct from the existing best-effort `DELETE /api/v1/jobs/{job_id}`, which only applies to not-yet-started jobs; `kill` is the explicit, always-available operator override for a job already consuming the reserved compute pool.
  * `jobs gc`: Garbage-collects finished/expired jobs and their result artifacts past retention, **and** expired result cursors (§5.4) — see new §5.5 warning on cursor storage/GC below. Same command surfaces both because they share the same lease/expiry protocol.

!!! note "Resolved: `similarity-search-ctl` implemented as a real binary — a genuine bug found and fixed along the way, plus an honest scope cut"
    `src/ctl.jl`/`src/ctl_handlers.jl` give `similarity-search-ctl` its own `ArgParseSettings` (a control-plane HTTP client has nothing in common with `similarity-search`'s local data-operation commands) covering `list`, `stats`, `jobs queue|result|block|resume|kill|gc`, and `add-token`/`del-token` — every one of these already had a real HTTP endpoint behind it (chunks 9-10). `main` now branches on the `SIMSEARCH_CLI_BIN` env var each `src/apps/*.jl` wrapper sets, routing to a separate `main_ctl` for exactly this binary; `similarity-search`/`similarity-search-server` are unaffected.

    **Chunk 15: `dump`/`load`/`prune-tokens`/`log-tokens` added, `log` still deliberately not** — completes every command in this section's own enumeration except `log`. `dump`/`load` submit the chunk-14 `POST /api/v1/jobs/dump|load` and block-poll to a terminal state before printing the result, since these two are meant to feel synchronous to the operator running them (unlike the heavy compute job kinds, for which `-ctl` still has no *submit* command at all — only `queue`/`result`/`block`/`resume`/`kill`/`gc` against a job already queued some other way). `prune-tokens`/`log-tokens` are new thin wrappers over two new endpoints, `POST /api/v1/admin/tokens/prune` and `GET /api/v1/admin/tokens` (`Tokens.jl` gained `list_tokens`/`prune_expired!` to back them — a plain `RocksDB.DBIterator(manager.db)` scan, no column families involved, since `TokenManager`'s db is unlike `DatasetManager`'s). `log` (proxying the `*_log` RocksDB column families) is the one command left out on purpose: `Telemetry.log_operation` (`src/telemetry.jl`) exists but is never actually called from any request handler, so `cf_op_log` is always empty today — an HTTP endpoint proxying it would be a hollow feature, not a real one, until telemetry logging is wired into the relevant handlers first (a separate, larger prerequisite, not scope creep avoided).

    **Real bug found while wiring this up, not a hypothetical one**: `src/apps/similarity-search-ctl.jl` and `similarity-search-server.jl` had *never actually worked* — both defined their entry point as `function (@main)(args)...end` (a malformed use of Julia 1.12's `@main` app-entrypoint macro; the real macro requires a plain `function main(args)...end` plus a bare `@main` statement to mark it, not `(@main)` as a callable name) and called `SimilaritySearchServer.(@main)(args)` to delegate, which doesn't resolve to anything either. Both binaries silently exited 0 having done nothing at all — confirmed by running the compiled binary directly (`julia src/apps/similarity-search-ctl.jl --port ... list` produced zero output, no error). Nothing in this codebase's test suite had ever invoked either binary directly (only `similarity-search.jl`, via `julia script.jl args`, which uses the older, simpler, always-correct `if abspath(PROGRAM_FILE) == @__FILE__; exit(main(ARGS)); end` pattern) — that's why this went unnoticed across nine prior chunks. Fixed by switching both wrappers to that same proven pattern.

    **Scoped down, on purpose**: `log` (no HTTP endpoint proxies the `*_log` RocksDB column families at all yet), `dump`/`load` (chunk 10 shipped these as `similarity-search` CLI-only commands, not as Jobs/HTTP endpoints `-ctl` could call — see §4.4's own resolved note), and `prune-tokens`/`log-tokens` (no HTTP endpoints exist for either) are not implemented — each needs its own prerequisite server-side work first, not just a `-ctl` subcommand.
* We need a simple stress-client to test most of the features automatically (cli that access/stresses the WEB API)

#### Interactive Mode (Term.jl-guided CLI, new)

Both `similarity-search` and `similarity-search-serve` must offer an **interactive mode** alongside their normal flag-driven invocation: a guided session where every command the binary supports is reachable from a menu, and every argument/option of the chosen command is presented as a prompt **pre-filled with a sensible default** rather than a blank field the operator has to fill from memory.

* **Entry point:** every binary keeps its traditional flag-driven CLI as the default for every existing command — nothing about today's non-interactive invocation changes. Interactive mode is entered exclusively through one new, explicit `interactive` subcommand (e.g. `similarity-search interactive`, `similarity-search-serve interactive`), never implicitly (not by omitting a command, not by a bare `-i` flag) — this keeps "no arguments" a normal ArgParse usage/error case rather than an ambiguous mode switch, and keeps interactive mode strictly additive: it must never change what the non-interactive parser accepts, since §5.5's `LocalCLIExecutor` depends on that surface staying script-stable.
* **Command menu:** for `similarity-search`, the first screen lists its full command set (`build | searchbatch | allknn | neardup | fft | hsp | describe | rebuild`, §1) as a selectable menu. For `similarity-search-serve`, whose design (§1, intro) deliberately restricts it to the single `serve` command so it stays a thin, supervisable unit, the menu degenerates to that one guided form directly — interactive mode there is about not hand-writing flags, not about choosing among commands. Since `serve` is both the HTTP server and the heavy-Job dispatcher (§1's note above), that one form spans both roles' options: HTTP/API bind settings (`--workdir`, `--host`, `--port`), *and* the dispatcher-side settings that used to only be reachable by flag — `--query-threads-pct` (the §2 80/20 core split), the §3 Long-Lived Search Policy mode (`deny | warn_only`), and the Job-side knobs from §5.5 (e.g. which `JobExecutor` backend, and its concurrency cap within the reserved pool). It is one guided form, not two, because it's one process with two responsibilities.
* **Per-argument prompting:** once a command is picked, walk its arguments one at a time. Enumerated-choice options render as a selection menu, not free text — `--distance` (from the `DistanceRegistry`, §3), `--index-kind` (`searchgraph | weighted_invfile | binary_invfile | bm25_invfile`), `--transform` (§1's projection/sketch/quantization pipeline), `--stemmer` (from the `StemmerRegistry`, §5.3). Boolean flags render as a Yes/No prompt. Every prompt shows and accepts its default on a bare Enter.
* **Pre-filled options must be dynamically discovered, not just the parser's static defaults.** "Pre-filled" should mean more than falling back to whatever default `ArgParse.jl` declares — where a valid value is knowable from the current workdir, offer it as the selectable/default choice instead of asking the operator to type or remember an id: existing dataset/index UUIDs discovered by scanning the workdir (the same listing `describe`/`list` already produce), a `key`'s already-declared join-group members (§5.3) when prompting for which text field to index/query, a dataset's already-declared `MetaSchema` fields (§4.5) when building a `filter`. This is the concrete meaning of "menus and pre-filled options" for this spec — static ArgParse defaults alone would not satisfy it.
* **Single source of truth: derive the interactive menu tree from the same `ArgParseSettings` used for non-interactive parsing.** Each command's arguments, types, defaults, choice-lists, and help strings are already declared once, in the `add_arg_table!` calls backing the ordinary CLI (§1). The interactive layer must introspect that same settings object rather than maintaining a second, hand-written description of "which args exist for which command" — two independent copies of that mapping will drift the moment one is edited and the other isn't.
* **Confirm-before-run:** after all arguments are collected, render the fully assembled command (as the exact equivalent non-interactive invocation, e.g. `similarity-search build --dataset ... --distance L2 --transform sq_u8`) in a panel for the operator to confirm before it actually runs — this doubles as a way to learn the flag-driven form for later scripting, and as the one point where the operator can back up and re-edit a single field instead of restarting the whole flow.

!!! warning "Term.jl (v1.2.0, verified locally) ships almost no interactive input capability — don't assume it provides menus/prompts out of the box"
    Checked against the locally available package (`~/.julia/packages/Term/TgMii`, `Project.toml` version `1.2.0`): the only file containing prompt/menu-shaped code, `src/prompt.jl` (`AbstractPrompt`, `YNPrompt`, `ask`), is **not `include`d anywhere in `src/Term.jl`** — it is not part of the loadable package at all, and none of those names appear in `Term.jl`'s `export` list. What Term.jl actually, verifiably provides is rendering: `Panel`/`TextBox` (framed sections for each prompt step and the final confirm screen above), `Term.Tables.Table` (the assembled-command summary), `Term.Trees.Tree`/`Term.Dendograms.Dendogram` (the command menu / help hierarchy), `Term.Progress.ProgressBar` (progress for a long-running command launched from interactive mode), `tprint`/`Compositor` (styled multi-panel layout). None of this handles a keypress loop, arrow-key highlighting, or an editable pre-filled text field. **Resolved approach:** pair Term.jl (visual rendering) with the Julia stdlib `REPL.TerminalMenus` (`RadioMenu`, `MultiSelectMenu`, `request`) for the actual selection/input loop — it already implements exactly this interaction pattern and ships with every Julia install, so it needs no extra dependency — rather than building a keystroke-handling loop from scratch or wrongly assuming Term.jl supplies one.

!!! warning "Even with `interactive` as an explicit subcommand, still gate it on a real TTY — defense in depth against deadlocking a Job-spawned subprocess"
    Requiring the explicit `interactive` subcommand (rather than "no arguments") already makes it very unlikely that §5.5's `LocalCLIExecutor` — which spawns "the exact same CLI command a human would run offline" as an unattended subprocess and blocks on its exit code — would ever generate `cli_args` containing `interactive` in the first place. But it costs little to also have the `interactive` subcommand's own entry point check `isatty(stdin)` and refuse to start (fail fast with a normal error, not a hang) when it isn't attached to a real terminal — a cheap backstop in case a job's generated arguments are ever malformed, a wrapper script mistypes a command, or a future refactor of the Job-submission path introduces the bug the check exists to catch. Without it, that failure mode is a silent hang on `readline()`/`REPL.TerminalMenus.request` with no human on the other end, which — since Job execution is capped by the §2 reserved-pool size — can eventually starve the whole Job pool rather than surfacing as an obvious error.

  !!! note "Extending the same pattern to `similarity-search-ctl`"
      The request driving this section named `similarity-search` and `similarity-search-serve` specifically, but `similarity-search-ctl` (§1) has just as large a command surface (`list | log | stats | dump | load | add-token | del-token | prune-tokens | log-tokens | jobs queue|result|block|resume|kill|gc`) and the same "remembering exact flags is the friction, not choosing among a huge command set" profile. Nothing above is specific to the other two binaries — the same menu-tree-from-`ArgParseSettings` approach, the same Term.jl+`REPL.TerminalMenus` pairing, and the same TTY gate apply unchanged. Recommend building it for all three CLI entry points together rather than leaving `admin` as the one inconsistent binary.

!!! note "Resolved: `interactive` implemented for the data-operation subcommands — three corrections to this section's assumptions along the way"
    `run_interactive` (`src/interactive.jl`) covers `build` through `load` (all eleven data-operation subcommands): command menu → per-argument prompts (enumerated choices as a `RadioMenu`, dynamic dataset-id pre-fill from the workdir, free text otherwise) → confirm-before-run panel showing the exact non-interactive-equivalent invocation → dispatch through the same `dispatch_command` the plain CLI path uses (extracted from `main` specifically so there is exactly one command-name → `execute_*` mapping, not two).

    1. **`isatty` does not exist in this Julia version's `Base`** (empirically confirmed: `names(Base; all=true)` has no `isatty` binding at all in Julia 1.12.6 — other real packages in the depot, e.g. `PyCall`, define their *own* `isatty(io) = isa(io, Base.TTY)` rather than extending a Base one). The TTY gate this section calls for is `stdin isa Base.TTY`, not `isatty(stdin)`.
    2. **`Term` was never actually added to this project's dependencies** — this section's own warning already found v1.2.0 has no prompt/menu capability, but on top of that, `Term` doesn't appear in `Project.toml` at all today, and adding it now means a `Pkg.resolve` against a dependency graph that currently includes multiple *local dev* packages under active, uncommitted third-party edits this same session (the memory checkpoint's "External dependency volatility" notes — a demonstrated, not hypothetical, risk). Shipped with `REPL.TerminalMenus` (added as a plain stdlib dependency — zero resolution risk, confirmed by `Pkg.resolve()` only touching the `REPL` entry) for both menus *and* the confirm screen (plain formatted text, not a bordered `Panel`). Every functional requirement above is met; only the visual polish is deferred, and swapping `Term` in later is purely additive to this design, not a rework of it.
    3. **`ArgParseField` has no "choices" field** — only an opaque `range_tester` validation closure — so "single source of truth" for `--index-kind`/`--distance`'s enumerated values needed one small addition: `CLI_CHOICES` (`cli.jl`), a `dest_name -> Vector{String}` registry used to build each field's `range_tester` (so the *non-interactive* CLI now also rejects an invalid value immediately — a correctness bonus, not just an interactive-mode enabler) and consulted by `run_interactive` to render a menu instead of free text. This is the one piece of per-argument metadata that couldn't come from introspecting `ArgParseSettings` alone.

    **Chunk 16: `similarity-search-ctl` gets its own real interactive form too.** Now that `-ctl` has a full command surface (chunks 12/15: `list`/`stats`/`dump`/`load`/`add-token`/`del-token`/`prune-tokens`/`log-tokens`/`jobs queue|result|block|resume|kill|gc`), it gained its own `interactive` subcommand and a separate `run_interactive_ctl` entry point (`src/interactive.jl`) — a genuinely different function from `run_interactive`, not a shared code path, since the two binaries' settings objects, dispatch functions, and even what a `--dataset` field means (a local workdir path to scan vs. something living on a *remote* server this process has no filesystem access to) all differ. Two structural differences from the data-operations version: (1) `--dataset` fields are always free text — `_prompt_field` gained an `allow_dataset_discovery` kwarg, defaulting `true` (unchanged behavior for `similarity-search`), set `false` for `-ctl` so it never tries to `readdir` a workdir it doesn't have; (2) `jobs` is a nested subcommand (`jobs queue|result|...`), so choosing it shows a second `RadioMenu` for its own children before field-prompting starts. Both entry points dispatch through their respective binary's existing `dispatch_command`/`dispatch_ctl_command`, so there remains exactly one command-name → handler mapping per binary regardless of how the arguments were collected. `serve`'s interactive form is still not implemented — it has zero per-command `ArgParseField`s to introspect today (host/port/workdir/etc. come from `--config`'s TOML file, not CLI flags), so there is nothing for a guided form to prompt for without first adding those as real flags, a separate prerequisite not attempted here.

    **Chunk 18: `serve` gets its own real interactive form too, completing this section.** `cli.jl`'s `s["serve"]` gained real `--host`/`--port`/`--workdir` `ArgParseField`s (all optional, `default = nothing`) -- the blocking prerequisite chunk 16 flagged. `main`'s `serve` branch now layers them: CLI flag > `--config`'s TOML file > a hardcoded literal, via `something(get(serve_args, "host", nothing), get(server_cfg, "host", "127.0.0.1"))` and the same shape for `port`/`workdir`. **A real, previously unnoticed bug was fixed along the way**: the old code read `get(config, "workdir", "data")` -- a top-level `workdir` key `generate_default_config` never actually writes (it's nested under `[paths]`) -- so a `--config` file's documented `workdir` setting was silently never applied; `serve` always fell back to the hardcoded `"data"` regardless of what the TOML said. Verified by hand (not as an automated test, to avoid a slow real-port-binding integration test): a real `serve` subprocess with explicit `--host`/`--port`/`--workdir` flags boots against exactly those values; a separate one with no flags but a `--config` file declaring `[paths].workdir = "custom_from_config_workdir"` creates *that* directory, not `"data"` -- confirming the fix.

    The actual "start serving" body was extracted from `main`'s `serve` branch into a new top-level `run_serve(host, port, workdir)`, so both the non-interactive CLI path and the new `run_interactive_serve` (`interactive.jl`) call the exact same function -- same "one command-name → handler mapping regardless of how arguments were collected" principle `dispatch_command`/`dispatch_ctl_command` already apply to their own binaries. `run_interactive_serve` has **no command menu** (unlike `run_interactive`/`run_interactive_ctl`) -- `serve` is a single-purpose binary with exactly one thing to configure, matching this section's own "the menu degenerates to that one guided form directly" wording -- and its three prompts are pre-filled from whatever `--config`'s file (or the hardcoded literal, absent that) already resolves to, via a new small `_prompt_with_default(label, current)` helper, rather than a static `ArgParseField` default the way every other interactive prompt in this codebase works (a prompt showing "optional" instead of the actual current value would be a worse guided form than the plain CLI it replaces). `main` now branches `interactive` on `SIMSEARCH_CLI_BIN == "similarity-search-server"` to route here instead of the data-ops `run_interactive`, mirroring the same check `main_ctl` already uses for its own binary.

    **Chunk 21: `serve` gets its own `ArgParseSettings` entirely, finishing this section's own "thin, single-purpose serve binary" framing (§1's intro).** Chunk 18 above gave `serve` real fields but left it sharing `build_settings()`/`main` with the data-ops binary -- `similarity-search-server build --dataset ... --input ...` was still technically a working (if undocumented) escape hatch, and plain `similarity-search serve` still worked too. Both directions are now real `ArgParse` "unknown command" errors, confirmed via actual subprocesses, not just unit-level checks: `build_serve_settings()` (`cli.jl`) is a separate `ArgParseSettings` with exactly `serve`/`interactive`, and a new `main_serve` (`SimilaritySearchServer.jl`) is `similarity-search-server`'s own entry point. The `SIMSEARCH_CLI_BIN` env-var sniffing chunk 12 introduced to pick an entry point from inside a shared `main` is gone entirely -- each `src/apps/*.jl` wrapper already statically knows which binary it is, so each now calls its own real entry point directly (`similarity-search-ctl.jl` -> `main_ctl`, `similarity-search-server.jl` -> `main_serve`, `similarity-search.jl` -> `main`, unchanged) rather than all three calling one `main` that then had to guess. `run_serve`/`run_interactive_serve` needed no changes at all -- they already took plain arguments, never anything tied to the shared settings object.

    **Testing note:** the actual `RadioMenu`/`request` keypress loop cannot be driven from a non-interactive test harness (no real TTY available), and both `run_interactive`/`run_interactive_ctl`'s own gates deliberately refuse to even try under one — this is by design, not a coverage gap to close later. Everything *up to* that loop (`_command_menu_names`, `_command_fields`, `_discover_dataset_ids`, `_convert_value`, `_format_invocation`/`_format_ctl_invocation`, the `CLI_CHOICES`/`range_tester` validation, the TTY gate itself, and — for `-ctl` — `dispatch_ctl_command` fed the exact reconstructed `{"%COMMAND%" => ..., ...}` shape the interactive path would build) is unit-tested directly; the loop's manual verification is necessarily the limit of what can be automated here.

#### Data architecture

- It works on a working directory, all datasets, indexes, logs, etc are under this working directory, by default the directory where it was launched
- It works on foreground mode, sending log outputs to console, yet also saving them in RocksDB.jl datasets
- The way it is expected to work is to be run in a docker container or a full machine with a limit in computer resources (threads, memory) and launch julia under these resources
- The core data is to maintain a dataset depot, where each dataset is a directory/RocksDB database where a number of indexes can live.
- **Resolved design: strictly one index per dataset.** Although `SearchGraph`, `ExhaustiveSearch`, `ParallelExhaustiveSearch`, `InvertedFile`, and `BM25InvertedFile` all implement the same `push_item!`/`append_items!` interface and *could* be fed from one shared dataset in parallel, this application does not need that flexibility and the extra bookkeeping it requires (a separate `AbstractContext`, log/WAL stream, and rebuild policy per index type sharing one id space) isn't worth carrying. Each dataset directory/RocksDB database backs exactly one index (`searchgraph | exhaustive_search | parallel_exhaustive_search | invfile | bm25_invfile`) — the two exhaustive kinds cover `SimilaritySearch.jl`'s exact brute-force index types, useful for small datasets or as a calibration ground-truth generator (§5.6), alongside the approximate `SearchGraph`. This simplifies §3's context pooling, §4.2's column-family layout, and §4.4's snapshot format to a strict 1:1 dataset↔index mapping.

  !!! note "Use case: multi-representation search (e.g. hybrid) via a join dataset, not multiple indices per dataset"
      The scenario that used to motivate "multiple indices over one dataset" — e.g. dense semantic search *and* BM25 lexical search over the *same* logical documents — is instead handled with **multiple single-index datasets sharing a common `doc_id` space, plus one designated dataset holding the full metadata for random-access-by-id batch retrieval.** Concretely: create one dataset per representation (a `searchgraph` dataset over dense embeddings, a `bm25_invfile` dataset over the raw text), each storing only the minimum it needs to build/search its own index (vectors, or tokenized text) plus the shared `doc_id`. Exactly one of these datasets — or a dedicated metadata-only dataset with no index at all — carries the *complete* metadata record per `doc_id` and answers `GET /api/v1/simsearch/{index}/fetch?ids=...`-style batch exact-id lookups; the others carry only the minimal join key (`doc_id`) needed to look up that metadata by id after a search. Fusion (§6) and rerank (see the updated `build` warning below) both reduce to: search the smaller per-representation index(es), then batch-`fetch` the join dataset by the resulting ids to hydrate metadata/original vectors before merging/reranking. This pattern should be documented explicitly as the recommended way to model hybrid or multi-representation search, since it is the direct consequence of the strict one-index-per-dataset rule above.

      **Superseded on 2026-11-09 (§0, item 11):** the next paragraph describes `key` and join groups, which were removed on 2026-11-10. A field stays a dataset of its own, and the caller keeps the map from field to dataset.

      This same pattern generalizes beyond "one dense + one lexical" to **N per-field text indices**: a join group can hold any number of lexical-index members, each tagged with a `key` (e.g. `"title"`, `"body"`, `"tags"`) identifying which text field it indexes, alongside zero or one dense member and the metadata-holding member. See §5.3 for how `ftindex`/`ftsearch` address a specific `key` (or fan out to all of them).

- Deletes must be supported but through weak/soft deletes, where each deletion is marked through a bit array; note that this may reduce the number of elements that are retrieved.

  !!! warning "Soft deletes are not a library feature — must be built entirely at the application layer"
      Grepped `SimilaritySearch.jl` for tombstones/soft-delete/bit-array exclusion: nothing exists. There is no `mark_deleted!`/`remove!`, and indexes only support append-style growth. A bit-array tombstone filter must be designed and applied by this application at the result-post-processing layer (filter candidate ids after `search`/`allknn`/etc., before returning results), and its interaction with recall must be documented: a beam-searched `SearchGraph` may return fewer than `k` *live* results if many top candidates are tombstoned, since the graph traversal itself has no notion of exclusion — it filters after the fact, not during beam expansion. For workloads with a high delete ratio, this can silently degrade recall; the plan should require the `describe`/`stats` commands to report the current tombstone ratio per index so operators can decide when a `rebuild` is warranted.

- Since each dataset now backs exactly one index, operations that used to need disambiguation ("which index on this dataset?") no longer do; the only remaining disambiguation is at the *fetch/join* layer above — the operator must specify which dataset in a join group is the metadata-holding one when it isn't the obvious default.

### §2. Concurrency & Resource Management

The system is built to maximize hardware utilization while preventing resource exhaustion during heavy analytical queries.

* **Threading Model:** The application defaults to Julia's `:dynamic` thread scheduler (`Threads.@spawn :dynamic` or `Threads.@threads :dynamic`) to allow the runtime to migrate tasks efficiently across available OS threads.
* **Internal Application Scheduler:**
* **Request Collector:** Incoming HTTP requests do not spawn direct search threads. Instead, they are parsed and pushed into an internal asynchronous queuing system (e.g., `Channel`).
* **Workload Segregation:**
* *Heavy Workloads* (`searchbatch`, `allknn`, `fft`, `closestpair`, `neardup`, `hsp`): These operations consume the entire thread pool compute capacity. When active, the scheduler temporarily pauses or queues standard query ingestion.
* *Standard Queries* (`search`): Individual queries run in parallel, competing for standard worker availability. If workers are saturated, requests are held in the collector until resources free up.
* **Resolution:** Worker tasks execute the operations and route the results back to the specific waiting HTTP handler via callback channels.

!!! warning "Fully pausing standard queries during heavy workloads may be an availability problem in production"
    If `serve` is meant to run as a long-lived production endpoint (not just a batch tool), letting any `allknn`/`neardup`/`fft`/`closestpair`/`hsp` job fully starve live `search` traffic means a single administrative job can take the whole service down from the caller's perspective for its entire duration (which, for `allknn` over a large dataset, can be minutes to hours).

**Resolved design:** `serve` starts with a fixed core/thread split, configurable but defaulting to **80% for standard query traffic / 20% reserved for Job execution** (`--query-threads-pct 80`). The 80% pool is the in-process `:dynamic` scheduler described above, serving `search`/`ftsearch`/`upsert` etc. directly. The 20% pool is *not* used to run heavy library calls in-process — it bounds how many concurrent Job executions (§5.5) may run at once, each one dispatched as its own CLI subprocess capped to that thread budget (`JULIA_NUM_THREADS=<reserved_threads>`). This turns "pause everything" into a hard, sized ceiling instead of an all-or-nothing stall, and — because Job execution is just "run the CLI command" — the exact same split and executor abstraction is what allows migrating heavy Job execution off-box to Slurm (`sbatch`/`srun`) later without changing the Job registry, the HTTP surface, or the CLI commands themselves. See §5.5 for the executor design.

### §3. Core Engine & Distance Resolution

* **Distance Registry Module:** Distance function resolution must be isolated in a dedicated internal module (e.g., `DistanceRegistry`).
* String-to-distance resolution must be executed safely via `getproperty(DistanceRegistry, Symbol(distance_name))`.
* This registry explicitly imports and exposes valid distance functions from both `SimilaritySearch.jl` and `Distances.jl`.

!!! warning "Almost no distance function is actually exported from `SimilaritySearch.jl` — the registry must be hand-built from qualified names, not from reflection against the module's own exports"
    Grepped every `src/dist/*.jl` file: every distance-function `export` line is commented out (`L1`/`L2`/`SqL2`/`Lp`/`LInfty` in `vecs.jl`, `Cosine`/`Angle`/`NormCosine`/`NormAngle` in `cos.jl`, `Hausdorff`/`Chamfer` in `cloud.jl`, `Jaccard`/`Dice`/... in `sets.jl`, `Hamming`/`LCS`/... in `seqs.jl`). The **only** distance actually exported at the top level is `RussellRao` (`src/dist/bits.jl`) — everything else must be qualified through the package's internal `Dist` submodule (`Dist.L2()`, `Dist.Cosine()`, `Dist.SqL2()`, ...). `getproperty(DistanceRegistry, Symbol(distance_name))` as proposed above still works fine, but only because `DistanceRegistry` is expected to explicitly re-export/alias each supported name itself — it is **not** a shortcut for reaching into `SimilaritySearch`'s own namespace directly, since there's almost nothing exported there to reach into. Build `DistanceRegistry` as an explicit `Dict{String,Any}`/set of `const` bindings mapping each supported string name to a constructed `Dist.XXX()` instance, covering exactly the distances this server intends to expose — not as a reflective lookup against `SimilaritySearch`'s or `Distances.jl`'s export lists, since at least one of those lists is nearly empty.

* **Context Management:** Global or pooled context objects (`SearchGraphContext`, `InvertedFileContext`) must be maintained in memory to eliminate allocation overhead during request serving; we need up to nthreads() thread workers at the time; then it is important to have several one thread context (up to nthreads()); and just a couple of context using the full assigned pool (one per kind of index). Note that this is by user or index level to be safe accounted (We always can do fill! to zeros operation and capture the costs after finish; this may also work for delta real time costs).

  !!! note "`InvertedFileContext` belongs to `SimilaritySearch.jl`"
      `SearchGraphContext` and `InvertedFileContext` are both defined in `SimilaritySearch.jl`. Previously, `InvertedFileContext` was in `TextSearch.jl`, but it was moved when `InvertedFile` was merged into `SimilaritySearch.jl`. `BM25InvertedFile` in `TextSearch.jl` still uses this context. Both are legitimate `AbstractContext` subtypes and the pooling strategy described here is sound for both.

!!! warning "`InvertedFile` thread-safety — verify before relying on concurrent multithreaded appends"
    Given this spec's plan to pool `InvertedFileContext`s up to `nthreads()` (above) and serve concurrent `append`s against the same index, write a targeted concurrent-append stress test against `InvertedFile` before depending on it, or serialize appends to it behind an application-level lock as a safety net regardless of what the library claims to guarantee internally. "Verify, don't assume" should apply generally before this spec locks in a per-index-type concurrency model.

* **Safety Safeguards:** The Core execution barrier must validate `BeamSearch` hyperparameters. If a payload requests excessively high parameters (e.g., extremely large `bsize`), the system must log a `WARN` event and return an HTTP warning header indicating potential performance degradation. We can also put a global barrier on these parameters and maxvisits parameter, to ensure be safe operation. For isntance, index operator (user) must not be able to increase `maxvisits` beyond 2 or 3 times the computed one, and follow that \Delta < 1.7, and bsize <= 20.

  !!! warning "Hardcoded global safety thresholds lack a defined baseline ('the computed one')"
      `BeamSearch`'s real fields/defaults (from `SimilaritySearch.jl` source) are `bsize::Int32=4`, `Δ::Float32=1.0`, `maxvisits::Int64=10^6`. The plan says operators can't exceed "2 or 3 times the computed one" for `maxvisits`, but never defines what computes that baseline, and `bsize <= 20` / `Δ < 1.7` are asserted with no justification. These should not be global constants — they should be derived **per index**, from the Hyperparameter Calibration step (see new §5.6), which already needs to run a `SearchModels`-driven parameter sweep against ground truth to pick good defaults for that specific dataset/distance/dimensionality combination. Store the calibrated `(bsize, Δ, maxvisits)` baseline alongside the index's metadata, and define the safety multiplier (e.g. 3×) relative to *that* stored baseline, not a hand-picked global constant.

* **Long-Lived Search Policy:** Independently of the per-request `bsize`/`maxvisits` multiplier barrier above, the server must support a configurable policy for *denying* searches whose estimated cost (in distance evaluations, derived from the same calibrated baseline) exceeds an operator-set threshold, rather than only warning about them. Default behavior: **deny with HTTP `429`** before execution, with a response body pointing the client at `POST /api/v1/jobs/search` (see §5.5) to resubmit the same query as an async Job instead of a blocking call. This applies to any endpoint that triggers a synchronous index traversal (`/simsearch/{index}/search`, `/simsearch/ftsearch`, hybrid search) — the policy lives here, at the Core execution barrier, so it isn't duplicated per endpoint. The policy mode itself (`deny | warn_only`) should be a workdir-level config, not hardcoded, since a trusted internal deployment may prefer `warn_only`.

### §4. Telemetry, and Persistence

The system tracks resource usage comprehensively for billing and performance monitoring, utilizing `RocksDB.jl` for persistence.

#### §4.1. Identity Model

The system is limited to resources given as running input; we can use julia and linux tools for this. Access control to operations and indexes are driven by tokens, and handled by CLI and WEB interface for admin.

* **Index Entity:** Contains `index_uuid`.
* **Identity is handled via tokens:**, a token comprises user and index access; a token is a validated dataset of keys and ACL (operations and index permisions); it must be managed via a dedicated RocksDB table; global for the running server (workdir).

#### §4.2. Database Design (`RocksDB.jl`)

Data is isolated using distinct Column Families in RocksDB, one per index/dataset; one directory in the working dir (pattern workingdir/data/{uuid-of-the-project-as-rocksdb-dbname})

* each project (dataset) holds exactly one index (§1) plus its own metadata
* `meta`: Stores the standard mapping of `(doc_id -> metadata_dict)`, shaped per the declared/typed + `extra`-blob split in §4.5.
* `meta_idx_<field>`: One optional CF per declared-and-`indexed` metadata field (§4.5), mapping value → sorted `doc_id` list, backing pre-filtering for that specific field.
* `op_log`: Stores the usage telemetry and distance accounting.
* `searchgraph_log`: Stores the incremental Write-Ahead Log (WAL) of the graph's topology. It stores as key 0 the header of the struct, not the dataset.
* `ftindex_log`: is similar but for vectors to be appended into the inverted index (`InvertedFile`). It stores as key 0 the header of the struct, not the dataset.
* `bm25index_log`: is similar but for vectors to be appended into the inverted index (BM25). It stores as key 0 the header of the struct, not the dataset.

  !!! note "The Job registry and result cursors are deliberately *not* RocksDB column families — see §5.5"
      An earlier draft of this plan put `jobs`/`result_cursors` in RocksDB CFs. Moved out to a plain spool directory instead (§5.5), specifically because RocksDB only ever has one process holding the write lock on a given DB — fine for `meta`/`*_log`, which only `similarity-search-serve` ever touches, but awkward for job state, which the `LocalCLIExecutor`'s spawned *child* CLI process also needs to update as it progresses, without going through the parent for every tick.

!!! note "RocksDB.jl provides backup, compaction, and TTL APIs natively"
    `RocksDB.jl` now ships with ergonomic Tier 2 APIs for `BackupEngine`, TTL databases, and manual compaction. You don't need to write raw `ccall` bindings or use the Tier 1 escape hatch for these features.

!!! note "What IS ergonomic and tested — worth designing around rather than reinventing"
    `RocksDB.jl`'s hand-written Tier 2/3 layers already cover several things this spec's data paths need, beyond plain `put!`/`get`/`delete!`:
    - **Range-scan iterator** (`DBIterator`, per-CF and snapshot-aware, `for (k,v) in DBIterator(db)`) — exactly what `meta_idx_<field>`'s value→sorted-`doc_id` scans (§4.5) and `op_log` telemetry range scans need, with no Tier-1 drop-down required.
    - **`WriteBatch`/`batch(f, db) do wb ... end`** — atomic multi-key, multi-CF writes; relevant for keeping a `meta` write and its `meta_idx_<field>` secondary-index update consistent, and for batching `op_log` telemetry writes.
    - **Hand-written, tested `Snapshot`/`RocksDBSnapshotView` (do-block or Tier-3 form)** — a genuine point-in-time-read capability, distinct from (and not to be confused with) the raw-ccall on-disk checkpoint/backup features above. This is the right tool for §4.4's `dump` to get a consistent cross-CF read without racing concurrent writers, and for the read-only-adjacent scenario discussed in §1's `admin` note.
    - **`property(db, name; cf=...)`** — cheap per-CF introspection (e.g. `"rocksdb.estimate-num-keys"`, `"rocksdb.stats"`) usable by `describe`/`stats` without a full scan.
    - **Known gap to plan around: `ColumnFamily` handles are never explicitly destroyed** (no caller of `rocksdb_column_family_handle_destroy`) — a native-handle leak on every CF open/close cycle. This spec's design creates CFs dynamically and somewhat often (`meta_idx_<field>` per newly-declared-and-indexed metadata field, per-dataset CFs on every `POST /api/v1/datasets`, deleted on every `DELETE /api/v1/datasets/{uuid}`) — a long-running `serve` process that sees a lot of dataset/schema churn should be assumed to leak native memory until this is fixed upstream or worked around; track it as an operational risk, not just a code-quality nit.

#### §4.3. Callback-Driven Logging & Accounting

* **Event Handling:** Telemetry and graph persistence are strictly implemented via the native `LOG` callback handler provided by `SimilaritySearch.jl` v1.0.0.
* **Usage Accounting (`op_log`):**
* Cost metrics are extracted directly from the `SimilaritySearch` context cost counters — concretely `distance_evaluations`/`block_evaluations`/`distance_stats`/`block_stats` (`src/SimilaritySearch.jl`), which already support a snapshot-diff form (read before/after an operation and subtract) — and measuring delta times, log dimensionality of data, and operation made.
* Logged telemetry must capture: `token`, `index_uuid`, `distance_name`, `dimension`, `distance_evaluations` (as `Int64`), and the **delta computing time** (elapsed execution time).

!!! note "Resolved (chunk 17): wired into request handlers, real content, log endpoint + ctl command complete the loop"
    A real, previously-latent bug was found and fixed: `log_operation` called `RocksDB.put(db, cf, key, value)`, but the real function is `put!(db, key, value; cf=...)` (bang, keyword `cf`) -- never caught before since nothing called `log_operation` at all until now. `Telemetry.snapshot_costs`/`log_request!` (diff `SimilaritySearch.distance_evaluations` + elapsed time) are now called from `_run_search` (shared by `handle_search`/`handle_ftsearch`), `handle_append`, and `handle_delete_item`. `token` reads an `Authorization` header if present but is NOT validated anywhere (§4.1 auth enforcement is still unimplemented). `handle_hybrid_search`/`handle_ftsearch_group` are deliberately not wired (each spans more than one dataset's `op_log`). New `GET /api/v1/datasets/{id}/log` + `similarity-search-ctl log` complete PLAN.md §1's admin command enumeration.

* **Graph Persistence (`graph_log`):**
* The `LOG` handler captures incremental topological updates, storing strictly the direct links (neighbor arrays) as the graph grows, allowing for crash recovery without full recalculations.

!!! warning "The `LOG` callback is coarser than a per-edge topology diff stream"
    Verified against `SimilaritySearch.jl` source (`src/log.jl`, `src/searchgraph/log.jl`): `LOG(log, event, index, ctx, sp, ep)` fires on graph-growth operations with a *range* `sp:ep` of affected ids — it's a throttled progress/telemetry hook (used by the built-in `InformativeLog` to print memory/size summaries, and by a `SearchGraph`-specialized override to additionally report neighborhood-size quantiles), not a structured per-edge "edge (i,j) added" event stream. The `:add!` event symbol is confirmed to fire this way; whether `:push_item!`/`:append_items!` fire their own distinct `LOG` events (versus `:add!` being the one event name used internally for both) wasn't confirmed at the call site and should be spot-checked against `src/searchgraph/insertions.jl` during implementation rather than assumed from this spec. Either way, treat `LOG` as the trigger point at which *this application* reads the current state of `index.adj[sp:ep]` and writes those neighbor arrays to `searchgraph_log` itself — the library doesn't hand you a topology diff, you compute it by reading the affected range at each callback invocation.

#### §4.4. Persistence Layer (JLD2 for index snapshots, Avro for datasets & wire format)

!!! warning "Replaced on 2026-11-23 by §5.16, phase 9c"
    `dump` writes the metadata of the items as JSON lines, `dataset.jsonl`, and Avro is not a
    dependency of either package. The JLD2 snapshots below were removed on 2026-09-13.

!!! warning "Neither SimilaritySearch.jl nor TextSearch.jl ships index serialization — this entire layer is net-new application code"
    This is the single biggest scope item this spec was previously silent about. `dump`/`load`, crash recovery, and warm-starting the web server from a working directory all depend on being able to fully reconstruct `SearchGraph`, `InvertedFile`, and `BM25InvertedFile` instances from disk — and there is no `save`/`load` for any of them in either package (verified by source inspection). Design this explicitly rather than assuming it falls out of "storing the log in RocksDB."

!!! note "TextSearch.jl's own docs independently corroborate the JLD2-for-snapshots choice below"
    Neither package ships a bespoke `save!`/`load!` API, but `TextSearch.jl`'s tutorial (`docs/src/tutorial.md`, "Saving and loading indexes with JLD2") explicitly documents that `Vocabulary`, `VectorModel`, `BM25InvertedFile`, and `InvertedFile` are "plain Julia structs" that `JLD2.jl` — an external, non-dependency package — round-trips with zero glue code. This is useful external validation that the JLD2-for-index-snapshots design below is the officially-sanctioned persistence story for these structs, not just this spec's own invention — it also means `SearchGraph`, being likewise a plain struct with `Vector{Vector{Int32}}` adjacency, should JLD2-round-trip directly with little or no custom `SearchGraphSnapshot` wrapping logic beyond what's already planned for the calibrated-baseline/header fields.

**Resolved design — split by purpose, not one format for everything:**

* **`JLD2.jl` for index struct snapshots.** `SearchGraphSnapshot`/`InvertedFileSnapshot` (adjacency lists, posting lists, headers, calibrated `BeamSearch` baseline, `Vocabulary`, etc.) are pure in-memory Julia structures that only this application ever reads back — there is no cross-language consumer for a graph's raw adjacency representation. JLD2 (HDF5-based, `FileIO.jl`-integrated) serializes arbitrary Julia structs directly, with no hand-written schema per struct and no schema-evolution ceremony for internal-only fields, which is exactly what index snapshots need and what hand-modeling `SearchGraph`'s adjacency lists as Avro records does not buy us. `save`/`load` of `SearchGraphSnapshot`/`InvertedFileSnapshot` is now a thin wrapper over `JLD2.save`/`JLD2.load`.
* **Avro (`Avro.jl`) stays for two things where cross-language interop and streaming actually matter:**
  1. **Dataset content** — the raw vectors/text and their `MetadataRecord`s, i.e. exactly what `dump` needs to hand back to a non-Julia consumer (a bulk export/import format any Avro-capable tool can read), and what a fresh `load` re-ingests to rebuild a dataset before it gets re-indexed or its snapshot reattached.
  2. **Binary wire format for the HTTP API** — request/response bodies for the bulk endpoints (`upsert`, `query_batch`, `fetch`) are Avro-encoded rather than JSON when the client opts into the binary content type, avoiding per-request JSON (de)serialization cost for large batches while remaining readable by any Avro client, not just Julia ones.
  * `TokenRecord` (§4.1) and `JobRecord` (§5.5) are small control-plane records with no cross-language transfer requirement of their own; keep them as plain RocksDB CF values (e.g. `JSON3.jl`) rather than pulling Avro in for them.
  * `BSON.jl` remains the fallback for any Julia-specific value that doesn't map cleanly onto an Avro schema (e.g. `Ref`-wrapped fields, `SIMD`-backed vector types) when encoding dataset content.

!!! warning "Avro.jl is a young dependency — mitigate with round-trip tests"
    Confirmed in the local Julia General registry: `Avro.jl` has shipped only two versions (`1.0.0`, `1.1.0`) as of this writing. It leans on `StructTypes.jl` for the struct↔schema mapping, which is a mature, widely-used pattern (same one `JSON3.jl` uses), so the risk is moderate rather than high — but budget for writing exhaustive round-trip (serialize→deserialize→structural-equality) tests per Avro schema before relying on it for dataset dump/load, and pin an exact `Avro.jl` version rather than a loose `^1` compat bound until it's been exercised in this project. `JLD2.jl` is comparatively low-risk (mature, widely used for exactly this kind of "serialize my Julia structs" job) but still needs round-trip tests per snapshot struct, plus attention to `JLD2`'s own file-format-version compatibility guarantees across Julia/package upgrades, since a snapshot written by an older `JLD2` minor version must still load after an upgrade.

* **Versioned Avro schemas** for dataset content, each carrying an explicit `schema_version: int` field for forward evolution:
  * `DatasetRecord` — the raw vectors or raw text payload per `doc_id`, plus which representation (`dense_vector | sparse_vector | text`) it is.
  * `MetadataRecord` — the `(doc_id -> metadata_dict)` mapping mirrored from the `meta` column family (see new §4.5 for the recommended internal shape of this record).
* **Versioned JLD2 snapshot structs**, each carrying its own `schema_version::Int` field so `load` can detect and migrate an older snapshot:
  * `SearchGraphSnapshot` — header fields (distance name, dimension, `BeamSearch` calibrated baseline) + adjacency lists (`Vector{Vector{Int32}}`) + a reference (not a copy) to the dataset backing it.
  * `InvertedFileSnapshot` — one variant per `InvertedFile` / `BM25InvertedFile`, each with its own posting-list layout (`adj`, `sizes`, and for BM25 additionally `voc`/`doclens`).
* **Snapshot + short WAL strategy:** a full JLD2 snapshot of the index struct is written periodically (or on clean shutdown); the existing RocksDB `*_log` column families continue to act as the short-lived WAL of changes *since the last snapshot*, replayed on startup. `dump` = JLD2 snapshot-now (index) + Avro export-now (dataset + metadata) bundled together; `load` = restore the JLD2 snapshot + Avro-import the dataset/metadata + replay any trailing WAL entries newer than the snapshot's watermark. The Avro export-now step should read `meta`/`*_log` through a `RocksDB.jl` `Snapshot` (§4.2's note on what's ergonomic/tested) rather than a live read, so a `dump` running concurrently with in-flight appends exports one consistent point in time instead of a torn mix of before/after states.

!!! note "Resolved: `dump`/`load` implemented — real `Avro.jl` API differs from what this section assumed, and the shipped design is deliberately a simpler slice of the one above"
    **API correction, confirmed empirically (wrote and round-tripped a real Avro file, not just read the docs):** `Avro.writetable`/`Avro.readtable` are a plain `Tables.jl` reader/writer -- given a `Vector` of a concrete Julia struct, `writetable` derives the Avro schema directly from the struct's field types via `StructTypes.jl`; there is no `schema=` keyword argument, and `Avro.parseschema` is for interpreting raw bytes against an externally-known schema when *reading*, not for dictating what `writetable` produces. (An earlier, never-exercised version of `Persistence.jl` called `Avro.writetable(path, records; schema=parsed_schema)`, which doesn't match any keyword the real function accepts — exactly the kind of unverified-API risk this section's warning above anticipated.)

    **Shipped design, and where it's a smaller slice of the fuller design above:**
    - **One flat `Persistence.DumpRecord`** (`doc_id`, `declared_json`, `extra_json`, `tombstoned`) replaces the separate `DatasetRecord`/`MetadataRecord` split above. `extra_json` already holds the complete original raw item (including its `"vector"`/`"text"` key, since `execute_build`/`handle_append` always store the full posted item) — a dedicated `dense_vector | sparse_vector | text` representation field would be pure redundancy against data `declared_json`/`extra_json` already carry losslessly.
    - **The index itself is restored via a straight file copy of the JLD2 snapshot**, not "Avro-import the dataset/metadata + rebuild the index" — this restores the exact original graph topology/posting lists byte-for-byte (confirmed: a restored `SearchGraph`'s sampled nearest-neighbor distance stats are bit-for-bit identical to the original's), rather than a plausible-but-different reconstruction `add_item!`-ing rows back in original order would produce for an incrementally-built structure like `SearchGraph`.
    - **No WAL-replay/watermark step**: `*_log` column families and a periodic/on-shutdown snapshot cadence aren't implemented anywhere in this codebase yet (a separate, larger gap — see §4.2's own note), so `dump` exports whatever the *current* JLD2 snapshot already reflects (which handle_append/handle_delete_item already keep current on every mutation, see the PLAN.md §5.7 chunk-7/8 notes) rather than a snapshot-plus-trailing-WAL. Revisit once/if the WAL layer exists.
    - **Bundle is a plain directory** (`dataset.avro` + `index.snapshot.jld2` + `manifest.json`), not a single archive file — avoids adding a packing dependency (e.g. `Tar.jl`) for a first version; each of the three files is independently a standard, documented format regardless of how they're packaged, so a non-Julia consumer loses nothing by them not being bundled into one file.
    - **`manifest.json`** carries `index_kind`/`distance`/`meta_schema`/`edit_correction`/`record_count`/`dumped_at` — read from the source's `descriptor.json` when one exists (HTTP-created datasets), or best-effort derived from the live engine object when it doesn't (CLI-built datasets, which never write a `descriptor.json` at all — the same two-layout gap the CLI's `describe`/`rebuild` already work around). `load` always targets the HTTP layout (`<workdir>/datasets/{id}/`) and always writes a fresh `descriptor.json` from the manifest, so a loaded dataset is immediately visible to `Server.reload_datasets!`/`GET /api/v1/datasets` with no extra step, regardless of which layout the original dump came from.
    - **Resolved: wired as a Job/HTTP surface** — `POST /api/v1/jobs/dump` (`{"dataset": "<source-id>"}`) and `POST /api/v1/jobs/load` (`{"bundle": "<bundle-dir>", "dataset": "<new-target-id>"}`) join `HEAVY_JOB_KINDS` alongside `allknn`/`fft`/`neardup`/`hsp`, dispatching to the exact same `execute_dump`/`execute_load` CLI functions above via `Executors.submit` — no new CLI code, just the friendly-params-body translation `build_heavy_job_command` already does for the other four kinds. `dump`'s result is a bundle *directory*, not a single file like every other `HEAVY_JOB_KINDS` result — `GET /api/v1/jobs/{id}/result` special-cases a directory `result_ref` and returns `{"bundle_dir": ..., "manifest": {...}}` (the parsed `manifest.json`) instead of streaming raw bytes; `load`'s `result_ref` points at the new dataset's `descriptor.json`, which *is* a plain file and streams normally. Composes with the existing `POST /api/v1/admin/datasets/{id}/reload` (§5.7) to bring a job-loaded dataset live with no `serve` restart — the same flow `test/api/test_12_dump_load_via_admin.jl` already exercises for the CLI-subprocess version of `load`.

#### §4.5. Metadata Schema Design (suggestion — answers the open "free-form via Avro" question)

Today's design (§4.2, §4.4) states metadata is free-format, encoded via Avro, stored independently of the vector representation in the `meta` column family. That independence from the vector representation is correct and should stay — the open question is what "free-format... via Avro" should actually mean at the record level, since Avro itself is not schemaless: encoding *anything* with it requires *some* schema, and a single fully-generic recursive union schema (Avro's usual answer to "arbitrary JSON") throws away exactly the property that makes typed filtering (§5.4: equality/range/set-membership) cheap.

**Suggestion: split each `MetadataRecord` into a small set of declared, typed fields plus one opaque catch-all, rather than one fully-generic blob.**

* At dataset-creation time (`POST /api/v1/datasets`), let the operator optionally declare a **`MetaSchema`**: a short list of `(field_name, type ∈ {string, int64, float64, bool, timestamp, geopoint}, indexed::Bool)` entries. This is a schema *per dataset*, stored once (not per record), and is itself just another versioned Avro schema (`schema_version: int`) so it can gain fields later. `geopoint` is `{lat::Float64, lon::Float64}` as one declared field (e.g. `location: geopoint`) rather than two independent floats the operator has to keep paired by convention — it exists specifically to back the geo predicates in §5.4's filter language.
* `MetadataRecord` becomes `{ doc_id, schema_version, <declared fields as real typed Avro fields>, extra: bytes }`, where `extra` is an opaque Avro/JSON-encoded map holding whatever the operator didn't declare up front. This keeps the "free-format" promise (anything can still go in `extra`) while giving the common, actually-queried fields (tenant id, language, source, a timestamp, a category) real types.
* **Declared + `indexed: true` fields get a secondary-index column family** (`meta_idx_<field>`, value → sorted `doc_id` list/roaring-bitmap). This is what makes the pre-filter path — flagged in §5.4 as "revisit only if post-filter proves too lossy" — cheap to add later *without* a redesign: pre-filtering only needs to consult declared+indexed fields, and the fallback for everything else (undeclared fields, or declared-but-not-indexed ones) remains today's post-filter-and-decode approach.
* **Filter evaluation** first checks the filter's field names against the dataset's `MetaSchema`: a declared field is range/set-checked directly against its typed value (and can hit the secondary index if `indexed`); an undeclared field name falls back to decoding `extra` and checking there. Both paths coexist — declaring fields is a pure opt-in optimization, not a requirement.
* **Schema evolution:** declaring a new field bumps the dataset's `schema_version`; existing records simply don't have it (`null`/absent) until they're rewritten — a natural fit for the "full re-tokenization/rewrite" mode of `rebuild` (§1) to also promote a field out of `extra` into a proper typed column for datasets where a field was originally undeclared and later turns out to be worth indexing.

!!! warning "`geopoint` fields get correct geo filtering, not indexed geo filtering — `meta_idx_<field>` doesn't help here even when `indexed: true`"
    `meta_idx_<field>` is a value→`doc_id` list, which is the right shape for equality/range/set-membership on a scalar but not for "nearest within radius" or bounding-box containment — those need a genuinely spatial structure (a geohash-bucketed column family, an R-tree, or an S2/H3 cell index), none of which this design provides yet. Marking a `geopoint` field `indexed: true` today is a no-op for geo predicates specifically: every `within_radius`/`within_bbox` call (§5.4) still runs as a brute-force per-candidate post-filter, correct but with the same cost profile as an undeclared field. Treat real spatial indexing as explicit future scope, not something this section's `indexed` flag already buys — don't let the flag's name imply otherwise.

This is additive to the current design (nothing declared → today's fully-free-form behavior via `extra` alone, with correspondingly no pre-filter capability) and gives operators a deliberate, visible knob to trade a little upfront schema rigidity for query performance on the fields that actually matter for their workload.

#### §4.6. Filesystem Layout & Naming Conventions (new)

!!! note "Resolved: every standalone artifact file is named `{owning-uuid(s)}.{function-suffix}.{format-extension}`, and lives under a path that includes its owning dataset/index uuid"
    Two related debugging requirements: (1) a file's **extension must denote its serialization format** (`.avro`, `.jld2`, `.json`), and its **suffix must denote its function** (`.snapshot`, `.dump`, `.job`, `.cursor`) — so `ls`/`find` output alone tells you what a file is without opening it; (2) a file's **path must include the dataset/index uuid(s) it belongs to** — so ownership is visible from the path alone, without cross-referencing RocksDB or a job's JSON content. This applies to every file *this application* creates directly — it explicitly does **not** apply to RocksDB's own internal SST/WAL files under `data/{dataset_uuid}/`, whose layout is owned and named by `RocksDB.jl`/upstream RocksDB itself, not by this application.

    ```
    <workdir>/
      data/{dataset_uuid}/                                                # RocksDB database directory (internal layout is RocksDB's own)
      snapshots/{dataset_uuid}/{index_uuid}.{index_kind}.snapshot.jld2    # §4.4 JLD2 index-struct snapshot
      snapshots/{dataset_uuid}/{index_uuid}.{index_kind}.snapshot.meta.json  # small sidecar: schema_version, watermark, calibrated baseline — human-readable without loading the JLD2 blob
      dumps/{dataset_uuid}/{watermark}.dataset.dump.avro                  # §4.4 Avro dataset+metadata export (`dump`/`load`)
      jobs/{queued,blocked,running,done,failed}/{index_uuid}/{job_id}.{kind}.job.json    # §5.5 spool record
      cursors/{open,exhausted,expired}/{index_uuid}/{cursor_id}.cursor.json              # §5.4 spool record
    ```

    This refines (without contradicting) the layouts already given in §4.4 and §5.5: it adds the `{index_uuid}`/`{dataset_uuid}` path segment those sections' examples omitted, and makes the filename-suffix convention explicit and uniform across all four artifact kinds. Text/lexical datasets that declare a `key` (§5.3) get it woven into the same convention — e.g. a `bm25_invfile` snapshot for the `"title"` key is `snapshots/{dataset_uuid}/{index_uuid}.bm25_invfile.title.snapshot.jld2` — since `key` is exactly the kind of disambiguating detail this convention exists to surface directly in the path.

!!! warning "`key` (and any other user-supplied string) must be validated before it ever touches a filesystem path — this is a path-traversal risk, not just a naming nicety"
    Once `key` is woven into snapshot filenames as shown above, an unvalidated `key` value like `"../../../etc"` or containing a `/` becomes a path-traversal vector the moment the server constructs `snapshots/{dataset_uuid}/{index_uuid}.{index_kind}.{key}.snapshot.jld2` and writes to it. `POST /api/v1/datasets`'s `key` field (§5.7) must be checked against a strict whitelist (e.g. `^[A-Za-z0-9_-]{1,64}$`, plus the separate business rule rejecting the literal reserved value `"*"`) at creation time, **and** the path-construction code itself should re-validate rather than trust that "it was already checked once at creation" — the same discipline the plan already expects for filter field names (§4.5, §5.4) and for any other value interpolated into a filesystem path.

### §5. API Routing Specifications

The API layer relies on `Oxygen.jl` for HTTP routing and OpenAPI spec generation, async dispatch but threaded computation.

#### §5.1. Core Data API (`/api/v1/simsearch/`)

!!! note "Resolved: dropped the separate Pinecone-shaped compatibility surface — one native API, addressed the way the rest of this spec already addresses everything else"
    An earlier draft carried a second, parallel `/api/v1/std/` surface modeled after Pinecone's request/response shapes, on the theory that it would be easier for experienced vector-DB users to adopt. Two problems with that, on inspection: (1) it never actually specified how a request picked *which* index/dataset to operate on — Pinecone answers that at the transport layer (each index gets its own dedicated host; the client binds to that host once), which doesn't fit this server's single-process, working-directory-based model, so copying Pinecone's request/response *shapes* without its connection model left the gap unfilled; (2) Pinecone's `upsert` name promises update-by-id semantics that `SimilaritySearch.jl`/`TextSearch.jl` don't actually have — both libraries are append-only (`push_item!`/`append_items!`, no in-place mutation), so calling the operation "upsert" was advertising a guarantee this system can't make. Rather than carry a second API surface whose main value proposition (superficial Pinecone familiarity) didn't survive contact with either the architecture or the underlying libraries, these operations are folded into the one native API below, addressed via the `{index}` path segment already used everywhere else in §5 (calibrate, describe, ftindex, ftsearch), and named for what they actually do.

* `POST /api/v1/simsearch/{index}/append`: Appends vectors with metadata. Named `append`, not `upsert` — this always adds a new entry, whether or not `doc_id` already exists; "updating" a document means soft-deleting the old entry (§1) and appending a new one, since neither underlying library supports in-place mutation of an indexed vector. Matches the `push_item!`/`append_items!` semantics of `SimilaritySearch.jl`/`TextSearch.jl` directly, including the same `append` permission scope already used in the `Token` model (§7).
* `POST /api/v1/simsearch/{index}/search`: Performs K-NN search, accepting `BeamSearch` overrides (bounded by the per-index calibrated safety multiplier, §3) and an optional metadata `filter` (§5.4) with `offset`/`limit` pagination. Subject to the §3 Long-Lived Search Policy, which may `429` and point the caller at `POST /api/v1/jobs/search` instead.
* `POST /api/v1/simsearch/{index}/search_batch`: Performs multiple K-NN queries against the same index in a single request, returning one result list per input query — avoids per-query HTTP overhead for bulk client-side workloads.
* `POST /api/v1/simsearch/{index}/delete`: Triggers a soft-delete (tombstoning via a `BitVector` exclusion filter — see §1 warning on soft deletes for the recall caveat).
* `GET /api/v1/simsearch/{index}/fetch?ids=...`: Retrieves stored vectors + metadata by id, without performing a similarity search. Useful for clients that already have an id and just need the payload back — including the join-dataset metadata-hydration pattern (§1, §6) and the multi-key `ftsearch` hydration step (§5.3).
* `GET /api/v1/simsearch/{index}/exists?ids=...`: Lightweight existence/tombstone-status check by id, without paying for a full `fetch`.

#### §5.2. Index Administration & Calibration (`/api/v1/simsearch/`)

Exposes the advanced/administrative capabilities of the underlying index — as opposed to §5.1's day-to-day data operations.

* `POST /api/v1/simsearch/{index}/calibrate`: Triggers hyperparameter calibration (see §5.6) against a supplied or sampled ground-truth set, persisting the resulting `BeamSearch` baseline.
* `GET /api/v1/simsearch/{index}/describe`: HTTP mirror of the CLI `describe` command — distance stats, size, tombstone ratio, calibrated `BeamSearch` baseline.

!!! warning "Heavy/offline operations moved to the async Job model"
    The previous draft exposed `allknn`, `closestpair`, `neardup`, `fft`, `hsp` as synchronous `POST` endpoints directly under `/api/v1/simsearch/`, while §1 (CLI) calls these same operations "heavy offline" and §2 (Concurrency) says they consume the *entire* thread pool. A synchronous HTTP POST that can legitimately run for hours, on an endpoint that also starves all other traffic while running, is a availability and HTTP-timeout hazard. These operations are now exposed exclusively through the Job model (§5.5): `POST /api/v1/jobs/{kind}` where `kind ∈ {search, allknn, neardup, fft, closestpair, hsp}`, immediately returning `202 Accepted` + `job_id`, with progress/result retrieved via the `/api/v1/jobs/*` endpoints below. `searchbatch` remains CLI-only by design (it reads/writes local files on the same machine and isn't meant for network transfer of bulk inputs/outputs). `search` is included in the Job kind enum specifically as the resubmission target for the §3 Long-Lived Search Policy `429` response.

#### §5.3. Full-Text Search API (TextSearch.jl)

* `POST /api/v1/simsearch/ftindex`: Accepts raw text payloads. Handles full preprocessing, vectorization, and indexing.
* **Requirement:** Accepts an optional `TextConfig` object to define custom preprocessing (tokenization, stemming, n-grams).
* **Requirement:** If `TextConfig` is omitted, the system must apply reasonably good defaults standard in IR literature (e.g., standard lowercasing, punctuation stripping).

  !!! warning "`TextConfig` was restructured since the last verification pass — it's nested now, and two 'built-in' knobs no longer exist"
      Re-verified against current `TextSearch.jl` source (a `Reorganize TextConfig into normalization/tokenization/transformation stages` commit landed since the previous pass). Current shape (`src/tokenizer/textconfig.jl`):
      ```julia
      Base.@kwdef struct TextConfig
          normalization::NormalizationConfig = NormalizationConfig()
          tokenization::TokenizationConfig = TokenizationConfig()
          transformation::AbstractTokenTransformation = IdentityTokenTransformation()
      end
      ```
      * `del_diac`, `del_dup`, `del_punc`, `group_num`, `group_url`, `group_usr`, `group_emo`, `lc` are real, but now live on the nested `NormalizationConfig`, not directly on `TextConfig`.
      * `qlist` (char q-grams) and `slist` (skip-grams) **no longer exist anywhere in the package** — dropped in the same reorganization. `collocations` likewise doesn't exist as a field. `TokenizationConfig` today has only `nlist::Vector{Int8}` (word n-grams/unigrams), `mark_token_type::Bool`, and a `generators::Vector{AbstractTokenGenerator}` extension point whose own docstring says none of char-q-grams/skip-grams/collocations "are built-in anymore." If this server's API-facing `TextConfig` passthrough (§7) still needs char q-grams or collocations, that's now a **custom `AbstractTokenGenerator`** this application would have to write — not a flag `TextSearch.jl` already implements — and should be scoped as such, not assumed free.
      * The transformation hook field is named `transformation`, not `tt` — the API-facing example in §7 is updated to match.
      Every place in this spec that lists `TextConfig`'s fields flat (this note and §7's `TextConfig` JSON example) now reflects the nested shape, with `qlist`/`slist`/`collocations` dropped from the API-facing passthrough unless this application commits to implementing a custom token generator for them.

  !!! note "Resolved, and simpler than previously scoped: a Snowball stemmer already ships in `TextSearch.jl` — no new dependency to build"
      Correction to the previous pass's conclusion: `TextSearch.jl` already defines `SnowballTokenTransformation{S} <: AbstractTokenTransformation` (`src/tokenizer/tokentrans.jl`), with a `stemmer` field and a `SnowballTokenTransformation(lang::Languages.Language)` convenience constructor — wired up as a package extension (`[weakdeps] Snowball, Languages`; `[extensions] TextSearchSnowballExt`), so it only activates once the *consumer* (this application) also depends on `Snowball` and `Languages` in its own `Project.toml`. There is no `libstemmer_c`/`Snowball_jll` binding to build from scratch — this application's job is just to depend on `Snowball`/`Languages` so the extension loads, then wire it into a registry:
      * **`StemmerRegistry` for extensibility** — mirroring the `DistanceRegistry` pattern in §3, a small internal registry mapping a string key (`"snowball_es"`, `"snowball_en"`, `"identity"`, …) to a constructed `AbstractTokenTransformation` instance (`SnowballTokenTransformation(Languages.Spanish())`, `IdentityTokenTransformation()`, or an `IgnoreStopwords(stopwords)` for stopword-only configs — confirmed unchanged and still supported). `TextConfig`'s API-facing passthrough (§7) gains a `stemmer` field, e.g. `{"kind": "snowball", "language": "spanish"}` or `null`, which the server resolves via `StemmerRegistry` into the concrete `transformation` value before constructing the real `TextConfig`. Adding a future stemmer (a different algorithm, a lemmatizer, a no-op passthrough with custom stopwords) is then a new registry entry, not an API or `TextConfig`-struct change — the same "resolve by string key against a registry, don't hardcode the type" shape already used for distances.
      * `TextConfig.transformation` is a single value, not a list — if stopword-removal and stemming are ever wanted *simultaneously*, verify whether `AbstractTokenTransformation` supports composing/chaining multiple transformations before assuming `StemmerRegistry` can just return both; if it can't, `StemmerRegistry` needs its own small composite `AbstractTokenTransformation` wrapper that applies both in sequence.
      * Document `stemmer: null`/omitted as keeping today's default (`IdentityTokenTransformation`, i.e. no stemming) so this is additive, not a breaking change to the existing default-preprocessing behavior.

* `POST /api/v1/simsearch/ftsearch`: Accepts raw text queries.
* **Requirement:** Backed natively by `TextSearch.jl` implementations of a Weighted Inverted Index or BM25 scoring.

  !!! warning "BM25 is a separate index type, not a scoring mode layered on the weighted inverted file"
      Verified: `InvertedFile` and `BM25InvertedFile` are **distinct** concrete structs (all `<: AbstractInvertedFile`), each with its own posting-list adjacency and its own search implementation. This is actually already consistent with the plan's own `ftindex_log` vs. `bm25index_log` split in §4.2 — just make the API-level requirement text say so explicitly, and make `ftindex`'s request payload require the caller to pick one text index kind (`invfile | bm25`) up front, since building both per dataset by default would double text-indexing cost for no default benefit.

  !!! note "Resolved: the `bm25_invfile` `pairiterator` upstream break is fixed as of TextSearch.jl v1.0.0 / SimilaritySearch.jl v1.1.1"
      A cross-repo race between `TextSearch.jl` (`df13d06`) and `SimilaritySearch.jl` (`7cce0cd`) had briefly left `TextSearch.BM25` importing `pairiterator` from `SimilaritySearch.InvertedFiles` after that same commit deleted it, breaking both the write path (`bm25_internal_push_object!`) and read path (`bm25_query_vector`) for every `BM25InvertedFile`. Both packages have since landed stable releases (SimilaritySearch v1.1.1, TextSearch v1.0.0); `TextSearch.jl/src/bm25/BM25.jl` now defines its own local `pairiterator` instead of importing it. Verified via direct CLI reproduction (`build --index-kind bm25_invfile` followed by `searchbatch`) — append and search both work end-to-end. `test/api/test_02_full_text_search.jl`/`test_03_hybrid_and_meta.jl`'s `@test_broken` BM25 assertions have been promoted back to real `@test`s.

  !!! note "Resolved: the separate, independently-existing `invfile`/`weighted_invfile` bug (raw BOW scored under NormCosine) is fixed"
      Unlike BM25 above, `WeightedInvertedFile` (`= InvertedFile(vocsize, Dist.NormCosine())`) was broken by *this application*, not by a library incompatibility: `TextSearch.jl`'s `191103c` (2026-08-04) dropped the `Dict`-based `dot`/`norm`/`evaluate` overloads a raw bag-of-words needs, so pushing/searching a `BOW` directly into a `NormCosine`-distance `InvertedFile` threw. Fixed in `IndexEngine` by building a `TextSearch.VectorModel(IdfWeighting(), TfWeighting(), voc)` once the vocabulary is trained (`ensure_trained!`) and calling `vectorize(model, text)` — which returns a real `SparseVector{Float32,Int32}` — instead of `bagofwords` for this index kind specifically (`BM25Kind` is unaffected and still uses `bagofwords`/`BOW`, which is what `BM25InvertedFile` actually wants). Verified via direct CLI reproduction: `build --index-kind invfile` → `searchbatch` now returns each document as its own top hit (near-zero self-distance) instead of throwing, and `rebuild`/`dump`/`load` round-trip correctly.

  !!! warning "Superseded on 2026-11-09 by §0, item 11: `key`, `join_group` and `holds_metadata` were removed on 2026-11-10. The note below describes the removed route."

  !!! note "Resolved: multi-field documents are modeled as N `key`-tagged join-group members, per the §1 update"
      A document is rarely one blob of text — it typically has several distinct text fields (`title`, `body`, `tags`, ...) that are worth scoring separately rather than concatenated into one bag of words. Given the strict one-index-per-dataset rule, this is modeled as: **each field gets its own dataset+index, tagged with a `key` string, all members of the same `join_group`** (§1, §7) as whatever dense/metadata datasets exist for that logical document collection.
      * **Indexing:** `POST /api/v1/datasets` accepts an optional `key` alongside `index_kind` when creating a text-index dataset (§5.7). `ftindex` still targets exactly one `{index}` per call — same as every other endpoint in this spec — so indexing a multi-field document means one `ftindex` call per populated key/field, each carrying the same shared `doc_id`. A document missing a given field simply isn't appended to that key's index; per-key posting lists are allowed to have different coverage over the shared `doc_id` space, same as any inverted index with absent terms.
      * **Querying:** `ftsearch`'s payload requires a `key`: either one specific key string (routes to the one join-group member tagged with that key) or the reserved wildcard **`"*"`**, meaning "fan out this query to every key-tagged member of the query's join group in parallel." Responses for `key: "*"` are **grouped by key, not fused** — `{ "title": [ {doc_id, score}, ... ], "body": [...] }` — fusing per-field lexical scores into one ranked list is a different, harder scoring problem than the RRF semantic/lexical fusion in §6 and isn't required here; if the caller wants a single ranked list across fields, that's a client-side or future concern, not this endpoint's job. Metadata hydration happens once at the end, via the join group's `holds_metadata` member, over the union of `doc_id`s across all per-key result sets — the same "fetch once after gathering candidates" execution flow already used by §6's hybrid search.
      * **Validation:** `"*"` is a query-time-only wildcard and must be rejected with `400` if supplied as an actual `key` at dataset-creation time. See §4.6 for why `key` also needs strict character validation independent of this rule (it ends up embedded in filesystem paths).

  !!! note "Confirmed: `TextSearch.jl`'s own attempt at multi-field support is dead code — the join-group-of-single-field-indices design above isn't reinventing something the library already provides"
      `src/multi.jl` (`joinmodel`, `update!`, `glue`) is not `include`d by `src/TextSearch.jl` at all, and references types (`IdFreq`, `WeightedVocabulary`, a zero-arg `Vocabulary()`) that don't exist in the current API — it's leftover/abandoned code, not a usable feature. `bagofwords!` does accept a list of texts for "a multi-field document," but flattens them into one undifferentiated bag of words, with no per-field weighting or separate posting lists. Neither is a substitute for the per-`key` join-group pattern above; this spec's design is the only real multi-field story for this library, not a redundant one.

#### §5.4. Metadata Filtering & Pagination (new)

!!! note "Resolved: `filter` is a restricted-Julia boolean expression string, not a JSON operator DSL"
    An earlier draft used a JSON filter DSL (`{"field": {"gte": ..., "in": [...]}}`). Replaced with a **string** containing a boolean expression, evaluated against the record as if it were a `Dict` — familiar to anyone who reads Julia, and more expressive than a fixed set of JSON operator keys:

    ```
    filter: "lang in (\"es\", \"en\") && score >= 0.5 && !flagged"
    ```

    A bare identifier (`lang`, `score`, `flagged`) resolves as a field lookup against the record — sugar for the fully explicit `record["lang"]`, which `Meta.parse` also accepts unchanged (`a[b]` parses to its own `:ref` node, distinct from a function call, so both forms are trivial to support with the same evaluator). See §4.5 for how declared/typed vs. free-form (`extra`) metadata fields affect evaluation cost either way.

    !!! warning "This must never become `eval(Meta.parse(filter))` — that is arbitrary remote code execution"
        Parsing the filter string with `Meta.parse` is safe and desirable (it's just building an `Expr` tree; no code runs yet) — the danger is entirely in *evaluation*. The server must never call real `eval`/`Base.eval`/`invokelatest` on anything derived from `filter`. Instead, implement a small hand-written recursive interpreter that walks the parsed `Expr` tree and only descends into an explicit whitelist of node shapes: `Expr(:&&, ...)`, `Expr(:||, ...)`, `Expr(:call, :!, x)`, comparison calls (`==`, `!=`, `<`, `<=`, `>`, `>=`), `in`/`∈`, `Expr(:ref, :record, key)` (field lookup), literals (`String`, `Int`, `Float64`, `Bool`), and calls to functions resolved via the `FilterFunctions` registry below. Anything else — `:macrocall`, `:block`, `:(=)` (assignment), `:$` (interpolation), a bare `Symbol` that isn't recognized as a field name, or a `:call` whose function isn't in the registry — is a **validation error (`400`)**, not something the evaluator attempts to run. Additionally cap the filter string's length (e.g. 2 KB) and the parsed tree's recursion depth (e.g. 32) before evaluating at all, so a pathologically nested expression is rejected as a malformed request rather than exercised as a resource-exhaustion vector.

    **`FilterFunctions` registry — function admissibility is structural, not a hand-maintained string list.** A function is callable from a filter expression if and only if it is `export`ed from one specific internal module, e.g. `SimilaritySearchServer.FilterFunctions` — mirroring the `DistanceRegistry` (§3) and `StemmerRegistry` (§5.3) pattern of "resolve safely via `getproperty(Registry, Symbol(name))` against a registry, don't hardcode a type/string list into the evaluator's core logic." Concretely: on a whitelisted `Expr(:call, f, args...)`, the evaluator checks `Base.isexported(FilterFunctions, f)` (or an explicit `names(FilterFunctions, all=false)` membership check) before resolving and calling it — an unexported or undefined name is a `400`, exactly like an unrecognized field. Adding a new filter-callable function is then "export it from this one module," not "touch the evaluator." This is a stronger gate than a flat `Set{String}` whitelist (it forces a deliberate, reviewable act — exporting from a module whose entire purpose is "safe for user-supplied filter expressions" — rather than one line added to a list that can drift from what's actually safe), but it is **not** a safety guarantee by itself: every function admitted into `FilterFunctions` still needs to be manually verified pure, deterministic, and bounded-cost (no I/O, no unbounded loops, no allocation scaling with anything other than its arguments) as part of code review — the module boundary centralizes *where* that review has to happen, it doesn't replace it. This matters concretely for string-matching functions in particular (`occursin`-style helpers): a naively-implemented regex predicate is a ReDoS vector even though it's "just string matching," so `FilterFunctions` members that touch strings need the same scrutiny as anything else on this list.

    **Initial `FilterFunctions` membership**, seeded with what's needed now:
    * `startswith(s, prefix)`, `occursin(needle, s)` — basic string predicates (already proposed; kept here as the non-geo baseline).
    * `geo_distance(lat1, lon1, lat2, lon2) -> meters` — haversine great-circle distance; pure, cheap, no external dependency.
    * `within_radius(lat, lon, center_lat, center_lon, radius_m) -> Bool` — built on `geo_distance`; the primary geolocated-filter predicate. Takes plain `lat`/`lon` numbers when those are two separate declared fields, or dispatches on a single `geopoint`-typed field (§4.5) directly — `within_radius(location, 19.4326, -99.1332, 5000)` — via a second `FilterFunctions` method rather than requiring new grammar (e.g. dot-field access) just to unpack it.
    * `within_bbox(lat, lon, min_lat, min_lon, max_lat, max_lon) -> Bool` — bounding-box containment; cheaper than `within_radius` (no trig), useful when a rectangular region is a good-enough approximation.
    * See §4.5's new warning: none of these three geo functions get a secondary index today — they're correct, evaluated-per-candidate post-filter predicates, not indexed spatial queries. A real geo index (geohash/R-tree/S2-H3) is future scope.

* **Pre-filter vs. post-filter tradeoff must be documented per endpoint:** post-filtering (search first, discard non-matching candidates afterward) is simple but can silently under-return `k` results when the filter is selective; pre-filtering (restrict the candidate set before/during graph traversal) preserves recall but is not natively supported by `SearchGraph`'s beam search and would require either an id-restricted variant of the search loop or an initial candidate-set narrowing pass. Start with post-filter + an explicit `"insufficient_results"` response flag when filtering drops below the requested `k`; revisit pre-filtering only if that proves too lossy in practice.
* `offset`/`limit` (or an opaque `cursor`) apply to `/simsearch/{index}/search`'s result list and to all listing endpoints (`list`, `GET /api/v1/jobs`, `GET /api/v1/datasets`).

  !!! warning "Replaced on 2026-11-23 by §5.16: the server has no result cursors"
      A search answers its `k` results in one response, and `max_k` of the dataset limits
      `k`. The listings keep `offset` and `limit`. The note below describes the design that
      was built before that date.

  !!! note "Explicit: an opaque result `cursor` needs its own persistent state, with the same resolution/poll/gc protocol as Jobs"
      A `cursor` isn't a stateless encoding of `offset`/`limit` once the underlying result set is expensive to recompute (e.g. paging through a large `search`/`allknn`/`neardup` result, or through a filtered listing that had to over-fetch to satisfy `k` after post-filtering, §5.4 above) — the server needs somewhere to actually hold the materialized result page(s) between requests. This is stored with the identical state machine and spool-directory mechanism as the Job registry (`<workdir>/cursors/{open,exhausted,expired}/{index_uuid}/<cursor_id>.cursor.json`, per §4.6's naming convention — see §5.5 for why it's a spool directory rather than a RocksDB table, and for the accompanying scaling warnings, which apply here just as much): `cursor_id` created on first response, directory-as-state (`open|exhausted|expired`), `last_polled_at` updated on each `GET .../result?cursor=...` poll, a `result_ref` pointing at the materialized page data, and a TTL (`expires_at`) after which the cursor is eligible for garbage collection via `similarity-search-ctl jobs gc`.

* `GET /api/v1/simsearch/{index}/vocab`: (TextSearch-only) vocabulary size, top-N tokens by document frequency, and current OOV rate — the operational signal for when a text `rebuild` is actually needed (see §1 warning on vocabulary drift). Backed directly by existing `Vocabulary` bookkeeping rather than anything bespoke: per-token `occs`/`ndocs` counters, `trainsize`/`numtokens` (and the derived `avgdoclen(voc)`), and a `table(voc, DataFrame)` dump of `token/ndocs/occs` for the top-N listing. `filter_tokens`/`filter_tokens!` (hapax/doc-frequency pruning) and `update_voc!`/`merge_voc` are existing vocabulary-maintenance utilities worth reusing for the `rebuild` mode-(a) full re-vocabulary pass (§1) rather than reimplementing vocabulary pruning from scratch.

#### §5.5. Async Job Model & Pluggable Execution Backends (new)

Heavy/offline operations (`search` when denied by the §3 policy, `allknn`, `neardup`, `fft`, `closestpair`, `hsp`, and administratively, `rebuild`/`dump`/`load`) are modeled as Jobs rather than blocking HTTP calls, resolving the contradiction flagged above.

* `POST /api/v1/jobs/{kind}`: Enqueues a job (`kind ∈ {search, allknn, neardup, fft, closestpair, hsp, rebuild, dump, load}`), returns `202 Accepted` with a `job_id`.
* `GET /api/v1/jobs/{job_id}`: Returns current `status` and `progress`.
* `GET /api/v1/jobs/{job_id}/result`: Streams/downloads the result payload once `status == done`.
* `DELETE /api/v1/jobs/{job_id}`: Cancels a job that hasn't started running yet (best-effort cancellation for a running job, since `SimilaritySearch.jl` operations aren't natively interruptible mid-traversal — cancelling a running Job means terminating its executing process/allocation).

!!! note "Resolved (chunk 20): implemented, and this bullet's own parenthetical corrected"
    On review, this bullet's own text was internally inconsistent with §1's `jobs kill` note directly above (which says `DELETE` "only applies to not-yet-started jobs," `kill` being the one that handles a running job). Implemented per that clearer, more decisive reading: `DELETE` cancels a `queued`/`blocked` job (moves it straight to `failed/` with `error: "cancelled by operator"`, the same shape `kill` already uses for `error: "killed by operator"`) and returns `409` for an already-`running` or already-finished job -- pointing the caller at `kill` instead, rather than silently no-op'ing or falling back to actually killing it. New `Jobs.cancel_job!(manager, id)` (`src/jobs.jl`) backs `handle_delete_job`, guarding the same "dispatcher promotes it to `running/` in the same instant this request lands" race `handle_kill_job` already guards, with the same `try`/`catch`-to-409 pattern. Not added to `similarity-search-ctl`'s `jobs` subcommand -- PLAN.md §1's own enumeration (`jobs queue|result|block|resume|kill|gc`) never listed a cancel/delete verb there, so `-ctl` deliberately doesn't grow one either. The Python scripting package (§8.2, chunk 19) gained a matching `cancel_job(job_id)` on both its sync and async clients for consistency.
* `POST /api/v1/jobs/{job_id}/block` / `POST /api/v1/jobs/{job_id}/resume`: Admin-only (§1's `similarity-search-ctl jobs block|resume`). Moves a `queued` job to `blocked` (scheduler skips it entirely — it is *not* a candidate for the next free slot) and back to `queued`. Rejected with `409` if the job is no longer `queued` (e.g. already `running`) by the time the request lands.
* `POST /api/v1/jobs/{job_id}/kill`: Admin-only (§1's `similarity-search-ctl jobs kill`). Forcibly terminates a `running` job via the `JobExecutor`'s `kill(handle)` method (see the updated abstraction below) and marks it `failed` with `error: "killed by operator"`. Unlike `DELETE`, this is the explicit, always-available override for a job that is already executing and consuming the reserved compute pool — not just a best-effort request.
* `GET /api/v1/jobs?index_uuid=...&status=...&kind=...`: Lists/filters jobs, paginated per §5.4. `status` also accepts `blocked` (see updated enum below).

**Resolved design: the Job (and result-cursor) registry is a spool directory, not a RocksDB column family.**

!!! note "Why: RocksDB's single-writer-process constraint is a poor fit for a queue a child process must update"
    RocksDB's column families can only be opened for writing by one OS process at a time. `meta`/`*_log` are fine as RocksDB CFs because only `similarity-search-serve` itself ever writes them. Jobs are different: `LocalCLIExecutor` (below) spawns a genuinely separate CLI process to do the actual heavy work, and that child is the natural place to report its own progress as it runs — funneling every progress tick back through the parent so *it* can be the one to write RocksDB is an indirection that buys nothing. A **spool directory with atomic `rename`-based state transitions** (the classic maildir/mail-queue pattern) sidesteps the constraint entirely: POSIX guarantees `rename` within one filesystem is atomic, so multiple processes can safely move/update files without any database-level locking, coordination service, or single-writer rule.

* **Layout:** `<workdir>/jobs/{queued,blocked,running,done,failed}/{index_uuid}/{job_id}.{kind}.job.json` (§4.6's naming convention applied here), one file per job, whose *directory* is its `status`, whose path segment identifies which index/dataset it targets, whose filename suffix identifies its `kind`, and whose *content* is the JSON record shown below (minus the redundant `status`/`index_uuid`/`kind` fields already implied by the path — kept in the record too for callers that only have the file content, e.g. after `GET /api/v1/jobs/{job_id}` hands it back over HTTP without the local path). `result_cursors` (§5.4) uses the identical layout under `<workdir>/cursors/{open,exhausted,expired}/{index_uuid}/{cursor_id}.cursor.json`.
* **Ownership split, so no two processes ever write the same thing at the same time:** the parent (`similarity-search-serve`) owns every directory-to-directory transition (`queued/` → `running/`, `running/` → `done|failed/`, `queued/` ↔ `blocked/`) via `rename`. While a job is in `running/`, its *content* (the `progress` field specifically) is owned by whatever is actually executing it — the `LocalCLIExecutor` child process, or a Slurm-submitted task (see below) — which updates it via write-to-temp-file-then-`rename`-over-itself (never an in-place partial write, so a reader never observes a torn record). The parent never touches a running job's content, only its directory placement on start/exit.
* **Record shape** (file content — the same shape as before, just no longer a RocksDB value):

```json
{
  "job_id": "uuid",
  "index_uuid": "uuid",
  "kind": "search | allknn | neardup | fft | closestpair | hsp | rebuild | dump | load",
  "params": { "...": "kind-specific parameters" },
  "submitted_at": "RFC3339 timestamp",
  "started_at": "RFC3339 timestamp | null",
  "finished_at": "RFC3339 timestamp | null",
  "progress": { "done": 0, "total": 0 },
  "executor_handle": "opaque handle from the JobExecutor backend (pid, or Slurm job id) | null",
  "result_ref": "opaque pointer to result storage | null",
  "error": "string | null"
}
```

!!! warning "Scaling limits of the spool design — know them, and let `gc` be the thing that keeps them from biting"
    This trades RocksDB's indexed/range-scan lookups for `readdir` + per-file parsing, which changes where the safe operating envelope is:
    - **`GET /api/v1/jobs?index_uuid=...&status=...&kind=...` is a directory scan + filename/content filter**, not an indexed lookup. Fine at the cardinality this system actually has — `queued/`+`running/`+`blocked/` is hard-bounded by the §2 reserved-pool sizing (tens of concurrent jobs, not thousands) — but it does **not** scale as a general-purpose job-history query engine. Don't repurpose it for "list every job ever run, filtered, across months" — that's what `dump`'s Avro export is for if long-term job history ever needs to be queryable.
    - **`done/`/`failed/` grow unboundedly without pruning**, since nothing removes a finished job's file automatically. This makes `similarity-search-ctl jobs gc` (§1) load-bearing, not just a nice-to-have: routine GC is what keeps the `done/failed` directories — and therefore every future listing scan — small. Recommend running it on a schedule (e.g. a cron-triggered `jobs gc` call) rather than only on-demand.
    - **Progress-file rewrite frequency should be throttled** (e.g. at most once per second, not once per distance-evaluation batch) — each update is a small write-then-rename, cheap on local disk but with real per-call metadata-operation latency on network filesystems, which matters once `SlurmExecutor` puts that spool directory on NFS/Lustre (see below).
    - **A single flat directory with very many entries** can make `readdir` slower on some filesystems; the five-way `{queued,blocked,running,done,failed}` split already keeps the hot ones (`queued`/`running`) small, so this is really just another way `gc` on `done`/`failed` matters — it's the one directory pair with no natural cap otherwise.

**Execution backend — `JobExecutor` abstraction.** The Job registry (queueing, status, HTTP surface above) is deliberately decoupled from *how* a job's compute actually runs, via a small 4-method interface: `submit(cli_args) -> handle`, `poll(handle) -> status`, `result_path(handle) -> path`, and `kill(handle) -> nothing` (added to formally back the `POST /api/v1/jobs/{job_id}/kill` admin endpoint above — previously "cancelling a running job" was only described informally under `DELETE`; `kill` makes it an explicit, always-implemented backend method rather than an ad hoc process-signal call bolted onto the registry). `poll(handle)` now just means "read the spool file's current `progress`/liveness" — there is no separate RocksDB write to keep in sync with it. Because a Job's real work is always "run one of the CLI commands from §1 with these arguments," any backend just needs to know how to launch, monitor, and forcibly stop that CLI invocation — the Job logic itself never changes. `block`/`resume` don't need an executor method at all: a `blocked` job is one sitting in `blocked/`, which the scheduler simply never scans for work, so it's handled entirely in the registry, before any executor is involved.

!!! note "Job GC and result-cursor GC share one lifecycle — and one admin command"
    `jobs` and `result_cursors` (§5.4) are structurally the same kind of spool record: created, polled, resolved/connected, and eventually garbage-collected past a retention window. `similarity-search-ctl jobs gc` (§1) sweeps both in one pass — `done`/`failed`/`cancelled` job files and `expired` cursor files past their retention TTL — rather than requiring two separate GC entry points. `similarity-search-ctl jobs queue` similarly surfaces both queued/running/blocked jobs and currently-open result cursors, since both represent server-side state an operator may need visibility into before deciding to restart or scale the server.

* **`LocalCLIExecutor` (default, v1):** For each dequeued job, `serve` renames the job file `queued/` → `running/` and spawns the exact same CLI command a human would run offline (e.g. `similarity-search allknn --dataset <uuid> --workdir .`) as a subprocess, pointed at that same file path so it can update its own `progress` field in place, with its thread budget capped to the reserved Job pool from §2 (`JULIA_NUM_THREADS=<reserved_threads>` passed to the child). The number of concurrently running subprocesses is bounded so their combined thread usage never exceeds the reserved 20%. On exit, the parent reads the child's exit code, writes the final `result_ref`/`error`, and renames the file to `done/` or `failed/`. This is cheap to do per-job specifically *because* of the `[apps]`-based packaging chosen in §1 — a precompiled Julia app image starts far faster than a plain `julia -e` invocation, which is what makes "one subprocess per job" viable instead of prohibitively slow.
* **`SlurmExecutor` (documented future backend, not built in v1) — the spool design is a direct fit, not just a tolerable one:** Submits the *same* CLI command wrapped in a small generated `sbatch` script (or via a blocking `srun` allocation), tracks the returned Slurm job id as `executor_handle`, polls `squeue`/`sacct -j <id> --format=State` on the existing poll cadence, and once Slurm reports `COMPLETED`, reads the result from the working directory exactly as `LocalCLIExecutor` does. This works with **no snapshot-transfer step** as long as the Slurm cluster's compute nodes share the same filesystem as the submitting node for the working directory (the normal case for on-prem HPC clusters with NFS/Lustre home/scratch) — the CLI subprocess launched by Slurm simply opens the same working-directory path, including the spool file it should update. Because job state now lives in plain files rather than a RocksDB CF, the Slurm-side compute node needs *zero* RocksDB client access to report progress — it only needs the POSIX filesystem access it already has for reading the dataset/index; a RocksDB-backed job registry would have forced either routing every Slurm-node progress update back through the submitting server, or opening RocksDB from a node that isn't the lock-holding process, which isn't supported. Migrating from `LocalCLIExecutor` to `SlurmExecutor` is a backend swap behind the same 4-method interface: the Job registry, the `/api/v1/jobs/*` HTTP surface, and the CLI commands themselves are all unaffected.

!!! warning "Fully remote workers without a shared filesystem are a different, harder problem — deliberately out of scope for now"
    If a deployment ever needs Job execution on machines that do **not** share a filesystem with the origin server (e.g. untrusted or fully external compute, no Slurm/NFS available), `SlurmExecutor`'s free ride on shared storage disappears, and a real distributed worker protocol would be needed instead: workers authenticating with a dedicated `worker` token scope (§4.1), pulling the index's JLD2 snapshot plus its dataset's Avro export (§4.4) via a resumable `GET /api/v1/datasets/{uuid}/snapshot` range-request endpoint, an atomic claim/lease mechanism with heartbeats over the `jobs` registry to recover from a dead worker, and a `snapshot_watermark` field on the `JobRecord` so results computed against a snapshot can be correctly interpreted against subsequent inserts. None of this is needed for the local-pool-now/Slurm-later path above — note it here only so it isn't forgotten if the deployment target changes later.

#### §5.6. Hyperparameter Calibration (new)

* `POST /api/v1/simsearch/{index}/calibrate`: Runs a `BeamSearch` hyperparameter sweep (using `SearchModels`, already a direct dependency of `SimilaritySearch.jl`) against either a supplied ground-truth query/knn set or an internally sampled one, and persists the resulting calibrated `(bsize, Δ, maxvisits)` baseline as part of the index's metadata/header.
* This baseline is what the §3 safety-multiplier barrier is anchored to (replacing the previously-arbitrary global `bsize <= 20` / `Δ < 1.7` constants), and it's also surfaced via `GET /api/v1/simsearch/{index}/describe`.
* The response, and the descriptor beside `beamsearch_baseline`, also carry `calibration`: the recall the calibrated configuration reaches on a second sample of queries that took no part in the tuning, with a bootstrap interval (`SimilaritySearch.bootstrapscore`), the number of queries, the mean distance evaluations per query, and `heldout`. With an explicit `queries` set the same queries tune and measure, and `heldout` is `false`. The body may also set the tuning goal's `tradeoff` and `transition` (`MinRecall`, SimilaritySearch 1.6); an invalid value is a `400`.

!!! note "Relationship to `SearchGraph`'s own built-in auto-tuning — don't let the two mechanisms silently fight each other"
    `SimilaritySearch.jl` already ships an online auto-tuning mechanism independent of this endpoint: `SearchGraphContext`'s default `hyperparameters_callback` (`src/searchgraph/context.jl`) runs `optimize_index!` against an `OptimizeParameters`/`MinRecall` target *during construction/growth* of a `SearchGraph`, using the same `SearchModels`-based machinery (`BeamSearchSpace`, `combine`/`mutate` in `src/opt.jl`/`src/searchgraph/optbs.jl`) this endpoint drives explicitly. Left at its default, a freshly-built `SearchGraph` may therefore already have a reasonably-tuned `BeamSearch` baseline before `calibrate` is ever called. Decide explicitly which mechanism owns the baseline that's actually persisted and used for the §3 safety multiplier: either (a) disable/override the default `hyperparameters_callback` at construction time and treat `calibrate` (an explicit sweep against a caller-supplied or sampled ground-truth set, not just a `MinRecall` target) as the sole source of truth, or (b) let construction-time auto-tuning provide a reasonable starting baseline and have `calibrate` be an explicit, better-grounded *refinement* step layered on top. Pick one and document it — silently having both write to the same stored baseline independently is the failure mode to avoid.

!!! danger "Open issue (flagged for review, not yet re-resolved): the disable-at-construction choice below needs its own follow-up spec, not just a resolved bullet"
    The implementation (chunk 6) picked option (a) above and stopped there: `IndexEngine.get_context_for_index(::SearchGraph)` passes `hyperparameters_callback=nothing`, so `optimize_index!` never runs during construction/growth anymore, and `calibrate!`/`POST .../calibrate` is the *only* thing that ever writes a `BeamSearch` baseline. On review, "disabled" is too coarse an answer by itself — it settles which mechanism owns the stored baseline, but not what either mechanism should actually be doing. Two separable questions still need an explicit spec before this is done:
    1. **Construction-time optimization**: is *never* running any construction-time quality signal correct for every dataset size, or does a large bulk `build`/`append` deserve some construction-time behavior (even something distinct from the disabled `OptimizeParameters`/`MinRecall` callback — e.g. running `SimilaritySearch.rebuild`'s topology pass, §1's `rebuild`, once automatically after a large bulk load) before the first explicit `calibrate!` ever runs? Right now a freshly built `SearchGraph` sits at `DEFAULT_BEAMSEARCH` (the bare library default) until an operator remembers to calibrate — decide whether that interim state is acceptable or whether `build`/`append` should be doing something about it on their own.
    2. **Search-time optimization**: `calibrate!` today only sweeps `BeamSearch` (`bsize`/`Δ`/`maxvisits`) via `MinRecall`. Confirm that this is the intended full scope of "optimization for search," as distinct from construction-time optimization above — e.g. should it also ever touch `SearchGraph`'s neighborhood/hint construction parameters, and should a `rebuild` (§1) be something `calibrate!` triggers as part of its own sweep, rather than only ever being invoked as the separate, manually-run `rebuild` CLI command?
    Until both are answered explicitly and the resulting behavior documented, treat "construction-time auto-tuning is disabled" as a placeholder that only closes half the original note above, not a settled design.

#### §5.7. Dataset & Index Management (new)

* `POST /api/v1/datasets`: Creates a new dataset (working-dir-relative RocksDB database + `meta` column family) with exactly one index kind (§1), returning its `index_uuid`. Accepts an optional `join_group` (existing or new) and `holds_metadata` flag for the multi-representation/hybrid use case (§1, §6), plus an optional `meta_schema` (§4.5) declaring typed/indexed metadata fields. For a text/lexical `index_kind` (`weighted_invfile | binary_invfile | bm25_invfile`), also accepts an optional `key` (§5.3) identifying which text field this dataset indexes within its join group — rejected with `400` if `key == "*"` (reserved for the `ftsearch` fan-out wildcard, §5.3) or if it fails the path-safety character whitelist (§4.6). A text dataset also accepts an optional boolean `edit_correction` (default `false`): its queries then correct a token absent from the vocabulary to the only vocabulary token at Damerau-Levenshtein distance 1 from it. The engine does not persist this value, so the server stores it in `descriptor.json` and passes it to `open_project` on every open; it is refused with `400` for a dataset without text.
* `GET /api/v1/datasets`: Lists datasets in the current workdir (HTTP mirror of the CLI `list` command), paginated.
* `GET /api/v1/datasets/{uuid}`: Dataset details — index kind, size, tombstone ratio, telemetry summary, `join_group` (if any).
* `DELETE /api/v1/datasets/{uuid}`: Deletes a dataset and its index (destructive — should require an explicit confirmation flag in the request body, mirroring the caution already implied by soft-deletes for individual documents; deleting the `holds_metadata` member of a `join_group` should warn/require extra confirmation since other members' `fetch` calls depend on it).
* Removed on 2026-11-10 (§0, item 11): `join_group` and `holds_metadata` at creation, and the route below.
* `GET /api/v1/datasets/{uuid}/join_group`: Returns the full `JoinGroup` (§7) this dataset belongs to, i.e. its sibling datasets and which one `holds_metadata`. Empty/`null` if the dataset isn't part of a join group.

!!! note "Resolved: `serve` now reopens every existing dataset on startup"
    `similarity-search-serve` previously never re-opened datasets from a prior run — a restart could still `list`/`describe` them (their `descriptor.json` sidecar is enough for that) but couldn't `search`/`append`/`ftsearch`/`calibrate` any of them until they were recreated. Fixed: `Server.reload_datasets!(app)` scans `<workdir>/datasets/`, reopens each dataset's RocksDB handle with its originally-declared `meta_schema` (now also persisted into `descriptor.json`, alongside `index_kind`/`distance`), and restores its search engine from the JLD2 snapshot if one exists (or a freshly-created empty engine if the dataset was created but never appended to). Runs once, right after `AppState` construction and before `run_server` starts accepting requests.

!!! note "Resolved: single-dataset hot unload/reload"
    `POST /api/v1/admin/datasets/{id}/unload` closes just that one dataset's RocksDB handle and drops it from `app.datasets`/`app.engines`, releasing the exclusive write lock so an external process — concretely, the CLI `rebuild` (§1) — can safely open it for writing while `serve` stays up and keeps handling every other dataset. `POST /api/v1/admin/datasets/{id}/reload` reopens it afterward (via the same per-dataset logic `reload_datasets!` uses, but deliberately overwriting rather than skipping an existing entry), picking up whatever `rebuild` (or any other out-of-band CLI operation) changed on disk. The intended operator flow is `unload` → run `rebuild` → `reload`, with no `serve` restart and no downtime for any dataset other than the one being refreshed. `reload` accepts an optional body `{"edit_correction": true | false}`: the value is written to `descriptor.json` before the dataset is reopened with it. A non-boolean value, or `true` for a dataset without text, is a `400` that is answered before the loaded handle is closed.

#### §5.8. Health & Metrics (new)

* `GET /healthz`: Liveness — process is up and serving.
* `GET /readyz`: Readiness — working directory RocksDB handles open, no crash-recovery WAL replay pending.
* `GET /metrics`: Prometheus-format counters/gauges derived from `op_log` (`distance_evaluations_total`, `query_latency_seconds` histogram, `active_jobs`, `thread_pool_utilization`, per-index tombstone ratio).

#### §5.9. Partitioned Text Indexes (design, 2026-11-09)

Status: implemented on 2026-11-09. Item 10 of §0 lists what differs from this design.

##### The use case

Many applications search inside a group of documents that is known before the query. Examples
are one customer of a shared service, one institution, one language, one collection, or one
access group. The same application also needs the search over all the documents. In this
section a *partition* is such a group, and the *partition field* is the `meta` field that
names it.

The sizes of the partitions can differ by a large factor. In ReposMx, 446,857
documents are spread over 91 repositories. The largest has 139,605 documents and the smallest
has 8, a factor of 17,450.

##### What the engine offers today

There are two ways to restrict a search to a partition. Neither one works for a small
partition.

- **A filter after the search.** `search(...; filter=f, candidates=n)` asks the index for `n`
  candidates and keeps the ones that pass `f` (§5.4). The cost depends on the size of the whole
  index, not on the size of the partition. For a partition that holds a fraction `1/m` of the
  documents, about `m * k` candidates are needed to fill a page of `k`. If `candidates` is
  smaller, the search returns fewer than `k` results.
- **One project per partition.** Each project stores its own copy of the metadata. A record in
  several partitions is stored once in each. Each project fits its own vocabulary and its own
  document frequencies, so the score of a document depends on the project it is in. A search
  over all the documents then has to merge lists whose scores cannot be compared.

ReposMx used the first way until 2026-11-09. It searched again with a window 4 times larger
until the page was full. The mean time of a query with a repository filter was 1,801 ms, and
2,515 ms for the repository with 8 documents.

##### Why the scores do not change

A text project fits its profile once (`train_profile` in `index!`). The profile fixes the
vocabulary, the document frequency of each token, and the scoring parameters: `trainsize` and
the average document length for BM25, or the weighting model for `TextInvertedFile`. Documents
indexed later do not change any of them.

The score of a candidate is computed from those fixed values and from the candidate's document
vector. The posting lists only decide which documents are candidates. An index with the same
profile and the same document vectors, but with the posting lists of one partition, therefore
gives each of its documents the same score that the global index gives. A search in the
partition returns the same ids, in the same order and with the same scores, as the global
search filtered by partition with an unlimited candidate budget.

ReposMx built this on 2026-11-09 for its two BM25 indexes, outside the engine (`LazyBM25.jl`,
commit `c71b52d` of ReposMx). Over 390 queries with a repository filter, the results were
identical to those of the filtered global index. The mean time went from 1,801 ms to 7.7 ms for
documents and from 1,998 ms to 4.0 ms for authors. The database grew from 4.1 GB to 4.2 GB.

##### Declaration

- `create_project(...; partition_by="repo")` declares the partition field of a new text
  project. A project has at most one partition field.
- `declare_partition!(handle, "repo")` declares it on an existing project. It reads the `meta`
  of every record once, and it splits the existing global posting lists. It does not
  re-tokenize any text. In ReposMx the same step took 33.5 s for 37.2 million posting entries
  (35.7 million for documents and 1.45 million for authors).
- The value of the field in a record is a string or a list of strings. A list puts the record
  in several partitions; in ReposMx an author belongs to every repository where they have
  documents. A record without the field belongs to no partition. It is found only by the
  global search.
- The field does not have to be declared in the `MetaSchema` (§4.5). If it is declared, its
  type must be `:string`.
- An item is not modified after it is appended, so its partitions do not change. Deleting the
  item and appending it again is how a record changes partition.

##### Storage

Three new column families, opened with the others in `Project.open_project`:

- `partition_table`: the partition names and their numbers. A number is a `UInt32`, assigned
  in the order in which the names first appear, and never reused. The table is small and is
  kept in memory while the project is open.
- `partition_members`: key `_id`, value the partition numbers of that record. It is written
  when the item is appended, in the same `WriteBatch` as its metadata. `index!` reads it, so
  indexing does not decode `meta`.
- `partition_postings`: key `[partition number][token id]`, both big-endian (`Schema.be_key`),
  value the ascending document ids, with the same encoding as `invfile_postings`. With this
  key the lists of one partition are contiguous, and a range delete removes one partition.

The global lists in `invfile_postings` do not change. Each document id appears once in the
global list of each of its tokens, and once more for each partition of the record.

##### Writing

- `append!` resolves the partition names of each item to numbers, adds new names to
  `partition_table`, and writes `partition_members`.
- `_index_text_block!` already builds the posting lists of a block and passes them to
  `persist_block!`. It also receives the partition numbers of each document of the block, and
  splits each list by partition. `write_invfile_block!` writes the global lists and the
  partition lists in the same `WriteBatch`. A crash during a block therefore leaves both at the
  end of the previous block.
- `IndexEngine` does not name RocksDB, and that does not change. `embedded.jl` reads the
  partition numbers of the block from `partition_members` and passes them through `index!`.
- Document ids grow with every block, so appending a block's ids to a partition list keeps it
  ascending, as for the global lists.
- `rebuild` rebuilds the partition lists together with the global index. `dump` stores
  `partition_by` with the project configuration. `load` recomputes the partition lists from
  `meta`.

##### Reading

- `ftsearch(handle, text, k; partition="unicach")` searches one partition. Without
  `partition` it searches the global index, as today.
- For each query, the engine builds the index of the partition from the global one: the same
  `voc`, scorer, `doclens` or `sizes`, document vectors, `len` and query pipeline, and a
  `PartitionPostings <: AbstractAdjList{UInt32}` in place of `adj`. Building it reads nothing
  from disk.
- `PartitionPostings` reads `[partition][token]` on demand. It uses one cache, keyed by the pair
  `(partition, token)`, with the eviction rule of `LazyPostings`: evict only between queries,
  never inside one.
- A partition name that is not in `partition_table` raises `UnknownPartition <: NotFound`
  (HTTP 404). An empty result would make a misspelled name look like a partition without
  matches. The error message lists the names closest to the one requested.
- A name is in `partition_table` from the moment the first item with that value is appended,
  before `index!` runs. A search in such a partition returns an empty result, which is
  correct: the partition exists and has no indexed documents.
- `partition` on a project that declares no partition field raises `InvalidOption` (HTTP 400).
- `partitions(handle)` lists the names and the number of documents in each.
- Soft-deleted documents are handled as in the global search (`search_live`).
- In the server, `filter` (§5.4) is applied after the partition, to the results of the
  partition.

##### Server

- `ftsearch` accepts a `partition` field in the request body (`FtSearchRequest`, §7).
- `GET /api/v1/datasets/{id}/partitions` returns what `partitions(handle)` returns.
- Creating a dataset accepts `partition_by`. The CLI search command accepts `--partition`.
- Not built, because the route was removed on 2026-11-10 (§0, item 11):
  `POST /api/v1/search/group` accepts `partition`. That route sends one text query to the
  members of a join group: datasets that hold different text fields of the same records, each
  with a `key` such as `title` or `body`. With `key: "*"` it searches every member and returns
  the results grouped by key. With `partition`, every member searched must declare a
  partition field and must have the requested name in its table. Otherwise the request fails
  with the error of the first member that does not satisfy this, and the error names that
  member. No member is searched without the partition, because the response would mix
  results from the partition with results from the whole member.

##### Not in the first version

- **Sparse projects.** Their index is rebuilt in memory from `InvertedFileObjectStore` on
  every open. Their partition lists would be built in memory at the same time, from
  `partition_members`. The scoring argument above applies to them unchanged.
- **Dense projects.** A `SearchGraph` has no posting lists. Two options exist: an exact scan
  over the members of a small partition, and a graph per partition. §5.10 combines both
  (designed on 2026-11-18).
- More than one partition field, or a search over the intersection of two partitions.

##### Tests

- A partition search returns the same ids, order and scores as the global search filtered by
  partition, on a synthetic corpus with partitions of very different sizes. ReposMx has this
  test (`test/runtests.jl`, "LazyBM25 per-repository indices").
- A record with several partitions is in each partition's lists, and each list stays sorted.
- The partition lists survive closing and reopening the project.
- `declare_partition!` on an existing project gives the same lists as declaring the field at
  creation.
- Both text backends: `BM25InvertedFile` and `TextInvertedFile`.

##### ReposMx

ReposMx moves to the engine following `docs/plan-motor.md` of ReposMx. With this feature, its
`repo_postings` column family, `RepoPostingsAdjList` and `split-index` are replaced by
`partition_by="repo"` on its documents project and on its authors project.

#### §5.10. Partitioned Dense Indexes (design, 2026-11-18)

Status: designed on 2026-11-18. Phase 1 (the engine) implemented on 2026-11-18; item 14 of §0
lists what differs from this design. The decisions in this section were made with
the author on that date.

##### The use case

The use case is the one of §5.9: a search inside a group of records known before the query,
and a search over all of them, in one project. This section covers dense projects, with both
backends: `SearchGraph` and the exact ones (`ExhaustiveSearch`, `ParallelExhaustiveSearch`).

##### What the engine offers today

A dense project restricts a search with `search(...; filter, candidates)`: it searches the
global graph and keeps the candidates that satisfy the predicate. The cost depends on the size
of the project, not on the size of the group. For a small group, the page is not filled.

Measured on 2026-11-18 with 16 threads: 200,000 synthetic vectors of 128 dimensions in 200
clusters, 200 queries, k=10. Each partition is a random subset. The "exact" and "graph"
columns are the mean time of one query, run one after another.

| members | exact scan | own graph | recall of the own graph | global graph and filter, 10,000 candidates |
|---|---|---|---|---|
| 200 | 0.010 ms | 0.015 ms | 0.95 | recall 0.18 |
| 2,000 | 0.12 ms | 0.016 ms | 0.89 | recall 0.84 |
| 20,000 | 3.7 ms | 0.039 ms | 0.96 | recall 0.99 |
| 60,000 | 10.5 ms | 0.096 ms | 0.96 | recall 0.99 |

The own graph was tuned with `optimize_index!(MinRecall(0.9))`. The global graph was not
tuned, so the last column also includes its own recall. Building the own graph took 0.15 s
for 200 members and 0.91 s for 60,000. The script is not in the repository. A measurement
on real embeddings is part of phase 3.

##### Design

A partition shares the vectors with the global index. Only the structure that selects the
candidates belongs to the partition. This is the principle of §5.9, where a partition shares
the vocabulary and the document vectors and has its own posting lists.

- The members of a partition are a `SubDatabase` of the project's vectors: `parent` is the
  database of the global index, and `map` holds the `_id`s of the members in ascending order.
  No vector is copied.
- The distance from a member to a query is the same in the partition and in the global index.
- **A partition with fewer than `partition_graph_min` members** is searched with an
  `ExhaustiveSearch` over its `SubDatabase`. Its recall is 1, and it has nothing to calibrate.
- **A partition with at least `partition_graph_min` members** has its own `SearchGraph` over
  its `SubDatabase`, with its own adjacency, hints and `BeamSearch`.
- On a project with an exact backend, every partition is searched with an exact scan, and
  `partition_graph_min` does not apply.
- A result of a partition search has a local id. `map[local id]` is the `_id`, and the
  deleted set and the metadata are read with the `_id`.

On 2026-11-18 a `SearchGraph` over a `SubDatabase` was checked to grow: ids are appended to
`map`, and `SimilaritySearch.index!` indexes the new ones.

##### Declaration

- `create_project(...; partition_by)` and `declare_partition!` accept a dense project. The
  rules of §5.9 apply unchanged: one field, a string or a list of strings, the field optional
  in a record, `:string` if declared in the `MetaSchema`, and `UnknownPartition` for a name
  not in the table.
- `create_project(...; partition_graph_min=4096)` sets the threshold. The value is saved
  with the project and cannot be changed. The default is a public default (`test/policy.jl`),
  to be set again with the measurement of phase 3. It is an error on a text or sparse project.
- `declare_partition!` on a dense project reads the `meta` of every item, writes
  `partition_members`, and builds the graph of each partition that reaches the threshold. This
  inserts each member again, so it costs about as much as indexing the members once.

##### Storage

- `partition_table` and `partition_members` (§5.9) are used unchanged.
- A new column family, `partition_graph`: key `[partition number][local id]`, both big-endian
  (`Schema.be_key`), value the direct neighbors of that local id, encoded as in the adjacency
  column family of the global graph. The reverse links are not saved, as for the global graph.
- New engine fields: `partition_graph_min`; `partition_graph_len`, a map from partition
  number to the number of members its graph has indexed; and `partition_beamsearch`, a map
  from partition number to the graph's `BeamSearch` and hints (see §0, item 13).
- `partition_opt_beamsearch`: a map from partition number to the calibrated levels of that
  partition, written only by `calibrate!` with a partition.
- The `map` of each partition is not stored. `open_project` builds it by reading
  `partition_members` in `_id` order, so the local ids are the same at every open.

##### Writing

- `append_items!` writes `partition_members`, as for a text project.
- On a `SearchGraph` project, a partition holds only indexed items, as the global graph. After
  the global graph indexes a block, `index!` appends the block's ids to the `map` of each of
  their partitions.
- Then, for each partition with a graph, `index!` indexes the new members. Each range is saved
  as for the global graph: the direct neighbors of each local id, then `partition_graph_len`.
- A partition that reaches `partition_graph_min` gets a graph built from all its members, in
  the same `index!` call.
- A crash leaves a partition graph with fewer indexed members than its `map`. The next
  `index!` indexes the rest, as for the global graph.
- On an exact project, the `map` of a partition grows in `append_items!`, because those
  backends index on append.
- An item is inserted in the global graph and once more in each of its partitions that has a
  graph. For a project with one partition per item, building takes about twice as long.

##### Reading

- `search(handle, vector, k; partition, filter, candidates, minrecall, stats)` searches one
  partition. `filter` and `candidates` apply to the results of the partition, as in
  `ftsearch`.
- A search in a partition without a graph scans its members. `minrecall` is accepted and has
  no effect, because the recall is 1.
- A search in a partition with a graph uses that graph's `BeamSearch`, the value tuned while
  it was built.
- `minrecall` on a partition with a graph uses its calibrated levels. If the partition was
  never calibrated, the search raises `NotTrained` (HTTP 409), and the message names
  `calibrate!(handle; partition)`. Unlike the global graph, a partition is not calibrated by a
  search. A calibration takes seconds, and it is worth it only for a large partition that
  receives many queries. The author of the project decides which ones.
- `calibrate!(handle; partition)` calibrates one partition with a graph. On a partition
  without a graph it raises `InvalidOption`, because an exact scan has nothing to calibrate.
- `partitions(handle)` adds `graph::Bool` to each entry of a dense project.
- `searchbatch`, `allknn`, `closestpairs` and the other operations over the whole collection
  do not take a partition in this version.

##### Opening

- `open_project` rebuilds every partition graph after the global graph: it reads the direct
  neighbors from `partition_graph`, reconnects the reverse links, and sets the saved
  `BeamSearch` and hints. The graphs are available from the first query.
- The global graph of 200,000 items reopened in about 2.4 s (measured 2026-09-09). With one
  partition per item, the partition graphs hold about as many members, so a reopen takes about
  twice as long. Loading each partition graph at its first query is a later option, if the
  measurement shows that the open time matters.
- Memory: the adjacency of each partition graph, 4 bytes per neighbor of each member, and 4
  bytes per member for the `map`. No vector is duplicated. In the measurement above, the
  median number of direct neighbors was 10; the reverse links add more in memory.

##### Server and clients

- The `search` route accepts `partition`.
- Creating a dense dataset accepts `partition_by` and `partition_graph_min`.
- The calibration route and job accept `partition`.
- `similarity-search search --partition` accepts a dense dataset.
- The Python client: `search(..., partition)` and `calibrate(..., partition)`.

##### Phases

0. §0, item 13: save and restore `index.algo[]` and `index.hints` of the global graph, with a
   test that compares the beam, the hints and the searches before and after a reopen. Done on
   2026-11-18.
1. The engine: declaration, storage, writing, reading, opening and `calibrate!` with a
   partition, for both dense backends.
2. The server, the CLI and the Python client.
3. The documentation (`manual/architecture.qmd`, the server manual, this section) and the
   measurement on real embeddings that sets `partition_graph_min`. There is no such
   collection yet.

##### Tests

- On an exact project, a partition search returns the same ids, order and distances as the
  global search filtered by partition with an unlimited budget.
- On a `SearchGraph` project, the graph of a partition reaches the target recall against the
  exact scan of the partition.
- A partition below the threshold returns the exact result.
- A partition that reaches the threshold in an `index!` gets a graph, and its results stay
  valid.
- A record with several partitions is in each of them.
- The partition graphs, their `BeamSearch`, their hints and their calibrated levels survive a
  reopen.
- `declare_partition!` on an existing project gives the same partitions as declaring the field
  at creation.
- `minrecall` on an uncalibrated partition with a graph raises `NotTrained`; `calibrate!` on a
  partition without a graph raises `InvalidOption`.
- A deleted item is reported as in the global search.
- An index interrupted between the global graph and a partition graph is completed by the next
  `index!`.

##### Not in this version

- Sparse projects. They follow §5.9: posting lists per partition.
- Loading a partition graph at its first query.
- A filter evaluated inside the beam search of the global graph. SimilaritySearch has no such
  search, and its recall falls for small partitions, which is the case that matters here.
- More than one partition field, and the intersection of two partitions.

#### §5.11. Leader and Follower Datasets (design, 2026-11-22)

Status: designed on 2026-11-22 with the author, in issue #5. Phase 1 of the issue was done on
the same date (commit `ead817e`): the engine no longer writes keywords to `idx_keywords`, and
keywords are metadata. This section designs phase 2, the framework of followers. It also fixes
what phases 3 to 6 rely on: what a follower saves, the functions that create, open and update
a follower, and the information that `describe` reports.

##### The use case

An application organizes the items of one dataset in more than one way. The partitions of
§5.9 and §5.10 are one way: one group per repository. A group per keyword, per value of a
field of `meta`, or per ref of an item are other ways.

Today an organization is either part of the project or a filter at query time. A partition is
part of the project: there is one partition field per project, it is declared at creation or
with `declare_partition!`, and its structures are in the column families of the project. A
filter costs a search over the whole index, and it does not fill the page for a small group
(§5.9, §5.10).

A **follower** is a dataset that holds one organization of the items of another dataset, its
**leader**. A leader can have several followers. A follower is created, rebuilt and deleted
without a change to the items of its leader.

##### Decisions

These are the decisions of issue #5, as they apply to this design.

1. A follower reads the items of its leader: the payload, `doc_id`, `keywords`, `refs` and
   `meta`. It does not copy them. It stores its own structure, expressed with `_id`s of the
   leader.
2. A follower accepts no direct write. `append_items!` and `delete_item!` on a follower raise
   an error whose message names the leader.
3. A follower can lag behind its leader. A policy of the follower says when it processes new
   items. A query to a follower answers with what the follower holds. `describe` reports
   whether each follower is synchronized.
4. A follower restricted to one value accepts the search operations of its leader. Exceptions
   are found during the implementation and listed in §0.
5. Partitions become followers (phase 3), disjoint or non-disjoint. In a disjoint partition an
   item has one value or none. In a non-disjoint partition an item has several values: an
   author of ReposMx belongs to every institution where they have documents.
6. A follower offers no operation in the opposite direction of the data. For example, the
   partitions of an authors project by institution are not used to search institutions.
7. The keyword follower (phase 4) is an inverted file of SimilaritySearch, of any type that
   SimilaritySearch supports.
8. Key sources are types. The engine includes the common ones, an application adds more with
   Julia code, and the server adds more with plugins (phase 6).
9. A migration is an explicit function and an explicit command, never a step of
   `open_project` or `open_follower`. An error that a migration solves names the function
   and the command.

##### Names and directories

- A follower has a name with the pattern of a dataset id, `[A-Za-z0-9_-]{1,128}`.
- The **canonical name** of a follower is `leader/follower`. The canonical name of a follower
  restricted to one value is `leader/follower=value`. The value is the text after the first
  `=`, and it must not be empty. The engine, the server and the clients use the same names.
- The directory of a follower is `<workdir>/<leader>.followers/<follower>/`. It is not inside
  the directory of the leader, because that directory is the RocksDB database of the leader.
  A dataset id cannot contain `.`, so this directory is never taken for a dataset. The scan of
  datasets of the server (`reload_datasets!`) must skip it.
- A follower is in the same working directory as its leader.

##### Key sources

```julia
abstract type KeySource end
keys_of(source::KeySource, item::Schema.StoredItem)  # -> nothing, a String or a Vector{String}
needs_payload(source::KeySource) = false
```

- `item` is the item of the leader as `fetch_items` returns it. Its `payload` is `nothing`
  unless `needs_payload(source)` is `true`, because a copy of each vector costs time and
  memory.
- The engine includes `Keywords()`, `Refs()`, `MetaValue(name)` and `DocId()`.
- A new key source is a subtype of `KeySource` with a method of `keys_of`. A type defined
  outside the engine must belong to a registered plugin (below).
- `sync!` calls `keys_of` through a function specialized on the type of the key source. The
  type is resolved once per call to `sync!`, not once per item.

##### Kinds of follower

A kind of follower is a subtype of `FollowerSpec`. The spec holds the key source and the
options of the kind, for example `PartitionFollower(MetaValue("repo"); disjoint=true)` in
phase 3. A kind implements these functions:

| function | what it does |
|---|---|
| `follower_column_families(spec)` | the names of the column families that the kind uses |
| `check_follower_spec(spec, leader)` | raises when the leader cannot have this follower |
| `create_follower_state(spec, leader, store, db)` | the empty state of a new follower |
| `open_follower_state(spec, leader, store, db)` | the state of an existing follower, read from its storage |
| `process_items!(state, leader, ids, keys)` | adds the items `ids` of the leader, with their keys, to the structure, and saves it |
| `follower_stats(state)` | the statistics of the kind for `describe` |
| `check_follower_value(state, value)` | raises when `value` does not name a group of the follower |
| `close_follower_state!(state)` | releases what the state holds |

`process_items!` must give the same result when it runs twice on the same items. `sync!` relies
on that after an interruption (below).

Phase 2 defines no kind for the user. Its tests define a kind in the test files, which also
checks that a kind can be defined outside the engine.

##### Storage

The follower has its own RocksDB database, with the column family `engine` of every project
and the column families of its kind. It has no `records` and no `meta`, because it has no
items of its own.

Engine fields of the follower:

- `:follows`: the name of the leader, the generation of the leader (below), the spec, and the
  policy.
- `:follows_plugin`: the name of the plugin that defines the spec or its key source, or
  `nothing`. It is a plain `String`, read before `:follows`. The engine saves values with
  `Serialization`, and a value of a type from a module that is not loaded cannot be read back.
  `open_follower` checks this field first, and raises `PluginNotLoaded` with the name of the
  plugin.
- `:position`: the last `_id` of the leader that the follower processed.

New engine fields of the leader:

- `:generation`: a random identifier of the current numbering of the items. `create_project`
  writes it. A `rebuild` of the server writes a new one, because a rebuild can change the
  `_id`s. A project created before this field existed gets it from `create_follower`, which
  holds a writable handle of the leader.
- `:followers`: the names of the followers of the leader. `create_follower` and
  `delete_follower!` write it. It is read by `followers(leader)` and by the deletion of a
  dataset in the server.

##### Creating, opening, rebuilding and deleting

```julia
f = create_follower(leader, "by_repo", PartitionFollower(MetaValue("repo")); policy=OnIndex())
f = open_follower(leader, "by_repo")
u = open_follower(leader, "by_repo=unicach")
sync!(f)
rebuild_follower!(leader, "by_repo")
delete_follower!(leader, "by_repo")
close_follower!(f)
```

- `create_follower` needs a writable handle of the leader. It creates the directory, saves the
  fields of the follower, adds the name to `:followers` of the leader, and processes every
  indexed item of the leader before it returns. It raises `InvalidOption` when the name exists,
  and when the spec or the key source has a type from a module that is not a registered plugin.
- `open_follower` takes the leader handle, and a name or a canonical name without the leader
  part. It raises `UnknownFollower` (`NotFound`) for a name that is not in `:followers`, with
  the closest names, as `UnknownPartition` does. It raises `StaleFollower` (`ConflictingState`)
  when the saved generation differs from the generation of the leader, and the message names
  `rebuild_follower!` and its command. It processes nothing: a follower that lags behind stays
  behind until its policy or `sync!` processes the new items.
- A follower opened from a read-only leader handle is read-only. `sync!` on it raises.
- `open_follower` registers the follower in the leader handle. `close_project!` on the leader
  closes its registered followers first. A closed follower raises `ProjectClosed` (issue #4).
- `rebuild_follower!` empties the structures of the follower, saves the generation of the
  leader and position 0, and processes every indexed item of the leader.
- `delete_follower!` removes the directory and the name from `:followers`. The follower must
  not be open.
- The engine has no function that deletes a project. The server refuses to delete a leader
  that has followers, with `HasFollowers` (`ConflictingState`, HTTP 409). The message lists
  the followers and names `delete_follower!` and its command.

##### Processing

`sync!(f)` processes the items of the leader from `position + 1` to `indexed_length(leader)`,
and returns the number of items processed.

- `indexed_length` is a new function of `IndexEngine`: the number of items that a search of the
  leader can return. It is the length of the graph, of the exact index, of the text index, or
  the number of codes of a quantized project. A staged item that `index!` has not indexed is not
  processed.
- `sync!` works in blocks of `FOLLOWER_SYNC_BLOCK` items. For each block it reads the records
  and the `meta` of the items from the leader, computes their keys, calls `process_items!`, and then
  saves `:position`. An interruption leaves the position at the end of the last complete
  block. The next `sync!` processes the next block again, and `process_items!` gives the same result.
- `sync!` reads the leader under its read lock, and writes the follower under the write lock of
  the follower. A search of the leader is not blocked.
- Deletes are not processed. A result of a follower is an `_id` of the leader, and the leader
  marks a deleted item in each result, as it does today. The position is therefore one number.

Policies are types, as specs are:

| policy | when the follower processes new items |
|---|---|
| `OnIndex()` (default) | after `index!` of the leader, which is when the new items of the leader become searchable |
| `OnWrite()` | after each `append_items!` of the leader. On a leader that stages its items (a graph, a text project, a quantized project), there are no new indexed items at that point. |
| `Periodic(; seconds, items)` | in the server, as a task of `serve` (§5.12), every `seconds` or every `items` new items. The engine treats it as `Manual()`. |
| `Manual()` | only when `sync!` is called |

In the engine, `index!` and `append_items!` of the leader call `sync!` on each registered
follower whose policy applies, after the leader has saved its own work. When `sync!` of a
follower fails, the leader keeps its work, the other followers are still processed, and the
call raises the first error afterwards. The message names the follower and says to call
`sync!` on it.

##### Reading

- A follower restricted to one value accepts the search operations of the leader for the kind
  of its payload, with the arguments of the leader (`filter`, `candidates`, `minrecall`,
  `stats`, and the others). The results are `_id`s of the leader. Their records and their
  `meta` are read from the leader, and the leader marks the deleted ones.
- A follower that is not restricted accepts the operations of its kind. In phase 4 this is
  `posting_list` for a keyword follower.
- A follower that lags behind answers with the items it holds.

##### Information for `describe`

- `follower_status(f)` returns: the canonical name, the leader, the kind and its key source,
  the plugin, the policy, the position, `indexed_length` of the leader, the lag (the
  difference), whether it is synchronized, whether it is stale, and the statistics of its kind.
- `followers(leader)` returns the status of each follower named in `:followers`. A follower
  that is not open is read from its fields, with a read-only open of its database, without
  building its state. A follower whose directory is missing is reported as missing.
- The server has three views: a leader with the status of its followers, one follower, and the
  group (the leader and all its followers in one report).

##### Errors

New error types, each with a type of the same name in the Julia client
(`server/julia/src/errors.jl`):

| type | category | when |
|---|---|---|
| `UnknownFollower` | `NotFound` | `open_follower` with a name that the leader does not list |
| `PluginNotLoaded` | `NotFound` | the follower names a plugin that is not loaded |
| `StaleFollower` | `ConflictingState` | the leader was rebuilt after the follower processed its items |
| `HasFollowers` | `ConflictingState` | the server is asked to delete a leader that has followers |

A write to a follower raises `UnsupportedOperation`, with a message that names the leader.

##### Plugins in the engine

`register_plugin!(mod::Module)` registers a module whose types can be saved in a follower. The
name of the plugin is `nameof(mod)`. A type of a spec or a key source must belong to the engine
or to a registered plugin. Otherwise `create_follower` raises `InvalidOption`, because a type of
a module that is not loaded at the next open cannot be read back. Phase 6 loads plugins in the
server, from the `[plugins]` section of the TOML file.

##### Server and clients

Phase 5 designs the routes and the jobs in detail. What this section fixes:

- A follower is addressed by its canonical name. The routes of a follower are under
  `/api/v1/datasets/{leader}/followers/{name}`, and the value of a restricted follower is a
  path segment, encoded in the URL.
- The server opens each follower after its leader, at load and at reload.
- `delete` of a leader with followers answers `409` (`HasFollowers`).
- `rebuild` of a leader writes a new generation, and its followers become stale until
  `rebuild_follower!`. The response of `rebuild` lists them.

##### Phases

2. The framework of this section in the engine: key sources, `FollowerSpec`, storage,
   `create_follower`, `open_follower`, `sync!`, the policies, `rebuild_follower!`,
   `delete_follower!`, `register_plugin!`, the status functions and the errors, with a kind
   defined in the tests.
3. The partition follower, disjoint and non-disjoint, for text and dense leaders. The
   migration of the partitions inside a project is an explicit function and command, and the
   caller chooses the kind.
4. The keyword follower and `posting_list` for every inverted index.
5. The server, the CLI, the Python and Julia clients, and the manual.
6. Plugins in the server.

Each phase updates `manual/architecture.qmd`, the tutorial, and this section.

##### Tests of phase 2

- `create_follower` on a leader with indexed items processes all of them: the position equals
  `indexed_length` of the leader.
- A staged item is processed after `index!` of the leader with `OnIndex()`, and not before.
- `OnWrite()` processes after `append_items!` of an exact leader. `Manual()` processes only at
  `sync!`.
- A `process_items!` that fails in the second block leaves the position at the end of the first
  block. The next `sync!` gives the same structure as a `sync!` without the failure.
- `append_items!` and `delete_item!` on a follower raise `UnsupportedOperation`.
- After a new generation of the leader, `open_follower` raises `StaleFollower`, and
  `rebuild_follower!` makes it usable.
- A kind whose type is not in a registered plugin is refused by `create_follower`. A follower
  whose plugin is not loaded raises `PluginNotLoaded` at `open_follower`.
- `close_project!` of the leader closes its followers.
- `followers(leader)` reports an open follower, a closed one, and a missing directory.
- `delete_follower!` removes the directory and the name.
- A follower opened from a read-only leader handle refuses `sync!`.

##### Not in this version

- A follower of a follower.
- A follower in another working directory than its leader.
- The propagation of deletes to a follower.
- A log of changes. With the position of a follower and the deletes marked by the leader,
  nothing needs one. An operation that changes the metadata of an item in place would need it.

#### §5.12. Followers in the Server (design, 2026-11-22)

Status: designed on 2026-11-22 for issue #5, phase 5. Phases 1 to 4 of the issue are done in
the engine (§0, item 15): the framework of followers, the partition follower, the keyword
follower and `posting_list`. This section designs how the server, the two command lines and
the two clients expose them. Phase 6, plugins in the server, has its own section later.
Implemented on 2026-11-22 and 2026-11-23 in phases 5a to 5d. "As built", at the end of this
section, lists what differs from the design.

##### What the server does today

These facts of the current server decide the design:

- `serve` holds one writable `EmbeddedEngine` per dataset, in `app.handles`. Every write to an
  open dataset runs in that process: `append` (which calls `index!` in the same request),
  `delete`, and `calibrate`.
- A job runs as a subprocess (`LocalCLIExecutor`). It opens its dataset read-only, because the
  write lock of RocksDB belongs to `serve`. `allknn`, `fft`, `neardup`, `hsp` and `dump` read a
  dataset; `load` creates a new one.
- `rebuild` is a command of `similarity-search`, run while the dataset is unloaded
  (`POST /api/v1/admin/datasets/{id}/unload`, then `reload`). It moves the project to
  `<dir>.old`, creates a new project with the same spec, appends the live items and indexes
  them. The new project has a new generation (§5.11) and no list of followers.
- `dump` copies the directory of the project into a bundle, and `load` copies it back under a
  new id. The directory of the followers, `<leader>.followers/`, is next to the project and is
  not copied.
- `GET /api/v1/datasets/{id}` returns the `descriptor.json` of the dataset.
- The partitions inside a project have the route `GET /api/v1/datasets/{id}/partitions` and the
  argument `partition` of `search`, `ftsearch` and `calibrate`. They stay until `PartitionBy` is
  removed (issue #5, open question).
- The Julia client creates a dataset with wire names (`index_type`, `distance`), not with the
  spec types of the engine. The nested spec over HTTP is the open part of issue #2.

##### Decisions

1. **A follower is processed in `serve`.** A job cannot do it: it cannot open the leader for
   writing while `serve` holds it, and a follower reads the index of its leader in memory.
2. **`OnIndex` and `OnWrite` run inside the request that writes the leader.** `append` calls
   `index!`, and `index!` processes the registered followers, as it does for the partitions
   inside a project today. The response of `append` comes after the followers are processed.
   A follower that fails does not undo the write: the response is the error of the follower,
   and the follower lags until its next processing.
3. **`Periodic` runs as a task of `serve`, not as a job.** A task wakes up every
   `[followers] check_seconds` seconds, and processes each follower whose period has passed or
   whose lag has reached its number of items. This replaces "as a job" in §5.11.
4. **Lifecycle operations are explicit.** Creating, rebuilding, deleting and migrating a
   follower are requests or commands of their own. No load, reload or rebuild of a leader
   processes or rebuilds a follower unless the request asks for it.
5. **A follower is addressed under its leader.** The routes are under
   `/api/v1/datasets/{leader}/followers/{follower}`, where `{follower}` is the follower name, or
   `name=value` for a partition. The permissions are those of the leader.
6. **The wire names a spec with strings,** as `POST /api/v1/datasets` does: a kind, a source
   and options. Phase 6 adds the names that plugins register.

##### Wire format of a follower

`POST /api/v1/datasets/{leader}/followers` takes:

```json
{"name": "by_repo", "kind": "partition", "source": "meta:repo",
 "disjoint": false, "graph_min": 4096, "policy": "on_index"}
```

| field | values |
|---|---|
| `name` | a follower name, `[A-Za-z0-9_-]{1,128}` |
| `kind` | `partition` or `keyword` |
| `source` | `keywords`, `refs`, `doc_id`, or `meta:<field>` |
| `disjoint` | `partition` only; `true` by default |
| `graph_min` | `partition` on a dense leader only |
| `distance` | `keyword` only: `jaccard` (default), `dice`, `intersection` or `cosine_set` |
| `policy` | `on_index` (default), `on_write`, `manual`, or `{"periodic": {"seconds": 60, "items": 1000}}` |

A value that the server does not know answers `400`. `FollowerStatus` is sent with the same
names: `kind`, `source` and `policy` as text, and the other fields as numbers and booleans.

##### Routes

| route | permission | what it does |
|---|---|---|
| `POST /datasets/{id}/followers` | admin | creates a follower; `201` with its status |
| `GET /datasets/{id}/followers` | read | the status of every follower |
| `GET /datasets/{id}/followers/{f}` | read | the status of one follower |
| `DELETE /datasets/{id}/followers/{f}` | admin | closes and deletes a follower |
| `POST /datasets/{id}/followers/{f}/sync` | write | processes the new items now |
| `POST /datasets/{id}/followers/{f}/rebuild` | admin | `rebuild_follower!` |
| `GET /datasets/{id}/followers/{f}/partitions` | read | the partitions of a partition follower |
| `POST /datasets/{id}/followers/{f}=value/search` | read | `search` in a partition of a dense leader |
| `POST /datasets/{id}/followers/{f}=value/ftsearch` | read | `ftsearch` in a partition of a text leader |
| `POST /datasets/{id}/followers/{f}=value/calibrate` | write | `calibrate!` of a partition graph |
| `POST /datasets/{id}/followers/{f}/search` | read | a keyword follower: `{"keys": [...], "k": 10, "t": 1}` |
| `GET /datasets/{id}/followers/{f}/postings?key=&limit=` | read | `posting_list` of a keyword follower |
| `GET /datasets/{id}/postings?key=&limit=` | read | `posting_list` of a text or sparse dataset |
| `POST /datasets/{id}/migrate-partitions` | admin | `migrate_partitions!`: `{"name": ..., "disjoint": ...}` |
| `GET /datasets/{id}/group` | read | the leader and the status of all its followers |

All routes are under `/api/v1`. The search routes take the fields of the routes of the leader
(`filter`, `page_size`, ...) and answer in the same shape. A value with a character that is
not allowed in a path segment is URL-encoded. The engine errors keep their mapping:
`UnknownFollower` and `PluginNotLoaded` answer `404`, and `StaleFollower` and `HasFollowers`
answer `409`.

##### Lifecycle in `serve`

- **Load and reload.** After a leader is opened, `serve` opens each follower that the leader
  lists. A follower that cannot be opened (stale, a plugin not loaded, a missing directory) is
  not opened, and its status reports why. The leader stays available.
- **Unload and delete.** Closing a leader closes its followers (§5.11). `DELETE
  /datasets/{id}` of a leader that lists followers answers `409` with `HasFollowers`, and the
  message names `DELETE /datasets/{id}/followers/{f}` and the command.
- **Concurrency.** `serve` creates, deletes, rebuilds and opens followers under `app.lock`, as
  it does for datasets, because a leader handle keeps its open followers in a dictionary.
  Processing and searching use the locks of the engine.
- **Describe.** `GET /datasets/{id}` adds `followers`: the status of each follower of a leader,
  and for a follower that failed, its last error. `GET /datasets/{id}/followers/{f}` is the view
  of one follower, and `GET /datasets/{id}/group` the view of the group.

##### Rebuild, dump and load

A new engine function is needed:

- `attach_follower!(leader, name) -> Nothing` lists in `leader` a follower directory that
  already exists in `follower_dir(workdir, leader, name)`, and writes the name of the leader in
  it. It processes nothing. A follower built from another generation stays stale until
  `rebuild_follower!`.

How the commands use it:

- `similarity-search rebuild` reads the followers of the old project, creates the new project,
  and attaches each follower to it. The followers are stale, because the new project has a new
  generation. `--rebuild-followers` also rebuilds each of them, in the same command. The output
  lists the followers and their state.
- `dump` copies the directory of the followers into the bundle, under `followers/`. `load`
  copies them to `<new id>.followers/` and attaches each one. The project and its followers
  come from the same copy, so their generations agree and the followers are not stale.

##### Command lines

`similarity-search`, which works on a working directory without a server:

- `follower-create --dataset ID --name N --kind partition|keyword --source S [--non-disjoint]
  [--graph-min N] [--distance D] [--policy P]`
- `follower-list --dataset ID`, `follower-sync`, `follower-rebuild`, `follower-delete`, each with
  `--dataset ID --name N`
- `migrate-partitions --dataset ID --name N --disjoint true|false`; `--disjoint` has no default
- `postings --dataset ID [--follower N] --key K [--limit N]`
- `searchbatch --follower N=VALUE`, in addition to `--partition`
- `describe` lists the followers of a dataset

`similarity-search-ctl`, which calls a running server: `followers --dataset ID` (the group
view), `follower-create`, `follower-delete`, `follower-sync`, `follower-rebuild` and
`migrate-partitions`, with the arguments above.

##### Clients

- **Python.** `create_follower(index, name, kind, source, ...)`, `list_followers`,
  `get_follower`, `delete_follower`, `sync_follower`, `rebuild_follower`, `follower_partitions`,
  `follower_search` (a vector in a partition, or keys in a keyword follower), `follower_ftsearch`,
  `follower_calibrate`, `posting_list(index, key, follower=None, limit=None)`,
  `migrate_partitions` and `get_group`.
- **Julia.** The names of the engine, on remote handles, with wire arguments as in its
  `create_project`: `create_follower(h, name; kind, source, disjoint, graph_min, distance,
  policy)`, `open_follower(h, "name=value")` returning a `RemoteFollower` or a
  `RemoteFollowerView`, `search`, `ftsearch`, `calibrate!`, `posting_list`, `partitions`,
  `followers`, `follower_status`, `sync!`, `rebuild_follower!`, `delete_follower!` and
  `migrate_partitions!`. It declares no engine type. The spec types (`PartitionFollower`,
  `KeywordFollower`) are not mirrored until the nested spec of issue #2 exists for datasets too.

##### Phases

5a. The engine function `attach_follower!`; in `serve`, opening followers at load and reload,
    the routes, the `[followers] check_seconds` task for `Periodic`, and `HasFollowers` on
    delete.
5b. `similarity-search` and `similarity-search-ctl`: the commands above, `rebuild` and
    `dump`/`load` with followers.
5c. The Python and Julia clients.
5d. The server manual and tutorial, and this section with what differs.

##### Tests

- Creating a partition follower and a keyword follower over HTTP, and the status of each.
- A partition search over HTTP equals the global search restricted to the partition, for a
  text and a dense dataset.
- `append` processes an `on_index` follower in the same request. A `manual` follower lags until
  `sync`. A `periodic` follower is processed by the task.
- `posting_list` of a keyword follower and of a text dataset, with and without `limit`.
- `DELETE` of a leader with followers answers `409` with `HasFollowers`.
- A follower survives `unload` and `reload`, and a restart of the server.
- `rebuild` leaves the followers stale, and `--rebuild-followers` rebuilds them. `dump` and
  `load` keep the followers usable.
- `migrate-partitions` over HTTP and from the command line.
- The Julia client against a running server: the same operations, with the error types of the
  engine.

##### Not in this version

- A job over a follower, such as `allknn` over one partition.
- A follower of a dataset in another server or another working directory.
- Processing a follower outside the request that wrote the leader, for `OnIndex` and
  `OnWrite`. It would shorten the response of `append`, and it is worth adding if a
  measurement shows that the processing of a follower dominates the time of `append`.

##### As built (2026-11-23)

What differs from the design above, from phases 5a to 5d. §0, item 15, has the details of each
phase.

- **Engine.** Three functions were added so that the server does not read the fields of a
  leader handle: `attach_follower!`, `close_follower!(leader, name)` and `open_followers(leader)`.
- **Status.** `kind`, `source` and `policy` are the text of the engine (`PartitionFollower`,
  `MetaValue("repo")`, `OnIndex()`), not the wire names of the request. `error` is the last
  failure of `sync!` (a field of the engine's status since 2026-11-23), or of the server when it
  could not open the follower.
- **Calibration of a partition.** It takes `minrecall`, `numqueries` and `ksearch`, and answers
  with the `baseline` and the `calibration` of the calibration of a dataset.
- **Delete.** Deleting a dataset also removes its directory of followers, which is empty by
  then.
- **Command lines.** `--policy periodic` takes `--periodic-seconds` and `--periodic-items`. A
  command that writes a dataset held by another process exits with code 5 and names
  `similarity-search-ctl`. `searchbatch --follower name` also searches a keyword follower with
  the `keys` of each query line. `dump` copies the followers before the project.
- **Julia client.** `open_follower(h, "name=value")` does not check the value; the first
  search with an unknown value raises `UnknownPartition`.
- **`on_write` in the server.** `append` calls `append_items!` and then `index!`, and an
  `OnWrite` follower processes indexed items only. On an exact dense dataset, which indexes
  when it stores, the follower processes the items of an `append` in the same request. On a
  `searchgraph` or text dataset, which stages its items until `index!`, it processes them at
  the next `append`. The engine documents and tests this behavior; the server manual states it.
- **Tests.** A restart of the server is not tested on its own. `serve` opens the datasets at
  start with `_reload_one_dataset!`, the function of `POST .../reload`, and
  `server/test/api/test_18_followers.jl` tests that followers are open after `unload` and
  `reload`.

##### Decided after phase 5 (2026-11-23)

1. **An event dispatcher instead of the policies, to design later.** The policies may become
   an event dispatcher like the two logs of SimilaritySearch: the information log (reporters)
   and the event log (observers). A hook registered for an event receives it when the event
   happens. Followers would be one consumer, and other consumers could be added. The open
   question is what an event is (an `append`, an `index!`, a block of items), so that the
   dispatch consumes few resources. Until then, `on_write` keeps its behavior.
2. **A follower that cannot process an item stays stopped, and its errors go to the logs.** It
   does not skip the item. Done on 2026-11-23: each failure of `sync!` is written to the log
   with `@error`, with the name and the position of the follower, and `FollowerStatus` has the
   field `error`, the message of the last failure, until a `sync!` succeeds. The earlier
   warning of `_sync_followers!` said to call `sync!` again, which does not help when an item
   cannot be processed; it was removed. The server reports the field in the status, and the
   Julia client's `FollowerStatus` has the fields of the engine's.
3. **Recorded for later: skipping the item that fails.** It is acceptable if `_id` is
   controlled by the engine and the server: a client knows `_id` and uses it in some
   operations, but never sets it and never depends on its order. That was the intent of the
   design. Skipping an item in a follower changes no `_id`. Verified on 2026-11-23:
   - A client does not set `_id`: `append` ignores an `_id` field of an item as a reserved
     name, and the engine assigns it.
   - A client knows `_id` and uses it: search results, `fetch` and `exists` return it,
     `delete` takes it, and posting lists and the results of `allknn`, `fft` and `neardup`
     are `_id`s. `rebuild` assigns new `_id`s.
   - One exception depends on how `_id` is assigned: the hybrid search combines two datasets
     by `_id`, so the client must append the same items in the same order to both.

#### §5.13. Plugins in the Server (design, 2026-11-23)

Status: designed on 2026-11-23 for issue #5, phase 6. Phase 5 is done (§5.12): the server, the
two command lines and the two clients expose the followers of the engine, with the kinds and
the key sources that the engine includes. This section designs how the server and the command
line `similarity-search` load plugins: Julia modules that add key sources and kinds of
follower. Implemented on 2026-11-23 in phases 6a and 6b. "As built", at the end of this
section, lists what differs from the design.

##### What exists

- `register_plugin!(mod)` registers a module in the engine (§5.11). The name of the plugin is
  `nameof(mod)`. `create_follower` refuses a spec or a key source whose type belongs to a
  module that is not registered, and `open_follower` raises `PluginNotLoaded` for a follower
  whose plugin is not registered. The engine saves the spec with `Serialization`, so a plugin
  must be loaded under the same module path each time it is used.
- The wire names a key source with a string (`keywords`, `refs`, `doc_id`, `meta:<field>`) and
  a kind with `partition` or `keyword` (§5.12). `Server.parse_follower_request` maps them to
  engine values.
- `serve` reads `config.toml`. `similarity-search` has a `--config` argument that no data
  command reads. A job is a subprocess of `similarity-search`, and no job opens a follower.

##### Decisions

These follow the decisions of issue #5: a plugin is a Julia module, not necessarily a package;
a plugin that needs a program outside Julia calls it with `run` from its own code; the
configuration is mixed, settings in TOML and code in `.jl` modules.

1. **A plugin is declared in `config.toml`.** The server loads the plugins of `[plugins]` when
   it starts, before it opens any dataset. There is no route to load a plugin; a new plugin
   needs a restart of `serve`.
2. **A plugin that fails to load stops `serve`.** The message names the plugin, its file and
   the error. A plugin that the configuration declares is expected, and a server that starts
   without it would leave its followers closed with `PluginNotLoaded`.
3. **A plugin does not depend on the server.** It declares its wire names with two constants
   and an optional function, read by convention. The same module works in an application that
   uses the engine alone.
4. **The wire name of a plugin type is `Plugin.name`.** The options of a request go in an object
   with the field `name`.
5. **`similarity-search` loads the plugins of `--config` only for the commands that open a
   follower,** because loading a plugin compiles its code at each start.

##### Configuration

```toml
[plugins.Decades]
path = "plugins/decades.jl"     # a file that defines `module Decades`

[plugins.Decades.settings]      # optional; passed to Decades.setup
labels = "short"

[plugins.ReposMxKeys]
package = "ReposMxKeys"         # a package of the active environment, loaded with `using`
```

- The key of the table is the name of the module, and the name of the plugin.
- `path` is a file, relative to the directory of the configuration file. The server includes it
  into `Main`, and the file must define a module with the name of the table. `package` is a
  package of the active environment. A table has one of the two.
- `settings` is passed to the function `setup` of the module, if it has one, as a
  `Dict{String,Any}`.
- A module that is already loaded and registered in the process is not loaded again.

##### A plugin module

```julia
module Decades

using SimilaritySearchEngine
const SSE = SimilaritySearchEngine

"The decade of a year in `meta`: 1987 is \"1980s\"."
struct Decade <: SSE.KeySource
    field::String
end

function SSE.keys_of(s::Decade, item)
    year = get(item.meta, s.field, nothing)
    year isa Integer ? string(10 * fld(year, 10), "s") : nothing
end

# Optional: the settings of [plugins.Decades.settings].
setup(settings::Dict{String,Any}) = nothing

# Optional: the wire names. Each constructor takes the options of the request.
const KEY_SOURCES = Dict{String,Function}("decade" => opts -> Decade(opts["field"]))
const FOLLOWER_KINDS = Dict{String,Function}()   # name => (source, opts) -> FollowerSpec

end
```

The server calls `setup`, then `SSE.register_plugin!`, then reads `KEY_SOURCES` and
`FOLLOWER_KINDS`. A constructor that raises an `EngineError` answers `400` with its kind; an
`ArgumentError` or a `KeyError` answers `400` with its message.

##### Wire format

A key source or a kind of a plugin is a string, or an object with `name` and its options:

```json
{"name": "by_decade", "kind": "partition",
 "source": {"name": "Decades.decade", "field": "year"}}

{"name": "coauthors", "kind": {"name": "Graphs.coauthors", "min_weight": 2},
 "source": "refs"}
```

- `Plugin.name` selects an entry of `KEY_SOURCES` or `FOLLOWER_KINDS` of the plugin `Plugin`.
  A source that starts with `meta:` is the engine's, whatever its field name holds. Any other
  name of the engine has no dot, so the two never collide.
- A name with a dot whose plugin is not loaded answers `404` with the kind `PluginNotLoaded`.
  A plugin that does not have that name answers `400`, and the message lists the names it has.
- A key source of a plugin works with the kinds of the engine. `disjoint`, `graph_min`,
  `distance` and `policy` keep their meaning.
- A kind of a plugin takes the key source of the request. The other fields of the request,
  except `policy`, are not accepted with it: its options go in the object of `kind`.
- The status reports the plugin in `plugin`, as it does now.

##### Routes

- `GET /api/v1/plugins` (permission `read` over `*`): the loaded plugins, each one with its
  source (`path` or `package`), its key sources and its kinds by wire name. It is a list of the
  configuration of the process, not of data.
- The routes of §5.12 do not change. A follower of a plugin kind supports creation, deletion,
  `sync`, `rebuild` and its status. The search routes and `postings` call the functions of the
  engine, which accept the kinds of the engine; a plugin kind answers them with
  `UnsupportedOperation`.

##### Command lines

- `similarity-search --config FILE` loads the plugins of `FILE` before `follower-create`,
  `follower-sync`, `follower-rebuild`, `rebuild --rebuild-followers`, `searchbatch --follower`
  and `postings --follower`. A missing file with any of these commands is not an error when no
  follower needs a plugin; when one does, the error is `PluginNotLoaded`, and the message names
  `--config` and `[plugins]`.
- `follower-create --source` takes a wire name. `--source-options JSON` and `--kind-options
  JSON` give the options of a plugin type as a JSON object.
- `similarity-search-ctl follower-create` takes the same arguments and sends them.
- `similarity-search-ctl plugins` calls `GET /api/v1/plugins`.

##### Clients

- Julia: `create_follower(h, name; kind, source, ...)` accepts a `Dict` for `kind` and
  `source`, and sends it as it is. `plugins(conn)` returns the list of `GET /api/v1/plugins`.
- Python: `create_follower` accepts a dict for `kind` and `source`. `list_plugins()`.

##### Phases

6a. The server: loading `[plugins]` at the start of `serve`, the wire names, `GET
    /api/v1/plugins`, and a test plugin in `server/test/plugins/`.
6b. The command lines, the two clients, the manual and this section with what differs.

##### Tests

- `serve` with a test plugin that defines a key source and a kind: a partition follower over
  the key source of the plugin, searched in one partition; a follower of the kind of the
  plugin, created, processed and reported.
- The plugin is not loaded twice in one process.
- A plugin that fails to load stops the start with a message that names it.
- A request with `Plugin.name` of a plugin that is not loaded answers `404` with
  `PluginNotLoaded`; a name that the plugin does not have answers `400`.
- A follower of a plugin opened by a process that has not loaded the plugin reports
  `PluginNotLoaded` in its status, and the leader stays available.
- `similarity-search --config` with a plugin: `follower-create`, `follower-sync` and
  `searchbatch --follower`.

##### Not in this version

- A route of queries for a plugin kind. The search routes call the functions of the engine,
  which do not dispatch on a kind outside the engine. It needs a function of the engine that a
  plugin kind implements, and it is worth adding when a plugin kind needs a query.
- Loading or unloading a plugin while `serve` runs.
- Plugins in a job. No job opens a follower.

##### As built (2026-11-23)

What differs from the design above, from phases 6a and 6b. §0, item 15, has the details of each
phase.

- **World age.** The code of a plugin is defined after the functions of the server were
  compiled. `main_serve` calls `run_serve` with `Base.invokelatest`, `similarity-search` runs its
  command with `invokelatest` (`run_cli_command`), and `_guard` runs every handler with
  `invokelatest`, as does the task of the periodic followers. The last two make a plugin that is
  loaded after the server started visible to it, which the tests need.
- **`setup` before `register_plugin!`.** A plugin whose `setup` raises is not registered.
- **`similarity-search`.** A plugin that cannot be loaded exits with code 1. The message of
  `PluginNotLoaded` names the file of `--config`. `--kind` accepts `partition`, `keyword`, or a
  name with a dot; the interactive mode asks for it as text, because a fixed list cannot hold the
  names of the plugins.
- **Status text.** `source` and `kind` are `repr` of the value. A type of a plugin without a
  method of `show` prints with its module, `Main.Decades.Decade("year")`.
- **Clients.** The Julia client has `plugins(conn) -> Vector{Dict{String,Any}}`, and
  `create_follower` sends a `Dict` given as `kind` or `source` as it is. The Python client has
  `list_plugins()`; it was checked on 2026-11-23 against a server started with the test plugin.

#### §5.14. Sketched Dense Projects (design, 2026-11-23)

Status: designed and implemented on 2026-11-23, item 16 of §0; see "As built" at the end of
this section. Issue #1 listed binary sketches under "Later,
not required for a first version"; on 2026-11-23 they became required. This section designs
them in the engine and in the server. It also covers the part of issue #1 that the server does
not have yet, scalar quantization on the wire, because both are a storage of a dense project.

##### What exists

- **In the engine.** A dense project has a storage: `Float32Vectors()` or
  `Quantized(SQ(bits); rotation, keep_vectors)` (issue #1, commit 1dc5e62, 2026-11-20). A
  quantized project stages the `Float32` vectors at `append_items!`; the first `index!` fits
  the encoder on a sample, and every `index!` encodes the staged vectors and inserts the codes
  into the index of the project (`Graph` or `Exhaustive`), built over the codes. The codes are
  a memory-mapped file. `prepare_query` encodes the query. `keep_vectors=false` removes the
  `Float32` vectors once they are encoded.
- **In SimilaritySearch.**
  - `AnchoredDistantHyperplanes(dist, X, m)` selects `m` hyperplanes, each a pair of anchor
    objects of `X`, by the entropy and the diversity of the sides they give to a sample. An
    object is on one side of a hyperplane `(a, b)` when it is closer to `a` than to `b` under
    `dist`, so the model works with any distance. A reference object orients every pair, so
    that plain Hamming distance compares the hyperplanes. `m` is a multiple of 64.
  - `QuantSketch(model, bits, X)` encodes the signed margin of an object against each
    hyperplane, `d(obj, b) - d(obj, a)`, divided by the width `d(a, b)`, at `bits` = 1, 2, 4
    or 8 bits per hyperplane. At 1 bit it is the sign, packed in `UInt64` words and compared
    with the Hamming distance. At 2, 4 and 8 bits the codes share one global range, fitted on
    a sample, and are compared with the squared Euclidean distance of `SQgu2`, `SQgu4` and
    `SQgu8`, evaluated on the codes. A sketch takes `m * bits / 8` bytes.
  - `SketchedSearch` is the pipeline with a second evaluation of `factor * k` candidates with
    the original distance and vectors. It is fitted once and does not grow.
- **In the server.** `POST /api/v1/datasets` has no field for the storage, so a dataset of the
  server stores `Float32` vectors. The nested specification of a dataset over HTTP is the open
  part of issue #2.

##### Decisions (2026-11-23)

1. **One model: `AnchoredDistantHyperplanes`.** Projections with signs (SimHash),
   `DistantHyperplanes`, `RandomHyperplanes` and RaBitQ are not part of this work.
2. **Multibit sketches are part of it,** 1, 2, 4 and 8 bits per hyperplane. At 8 bits a sketch
   is precise enough that a second evaluation with the original vectors adds little.
3. **The second evaluation (rerank) is optional, and off by default.** The purpose is the
   reduction of memory: the common use keeps only the sketches.
4. **Rotation and centering are off by default, and documented.** The embeddings of language
   models seldom need them. The manual says what each one changes, so that the user decides
   with that information. `Quantized` already has `rotation=NoRotation()` by default.
5. **`QuantSketch` is part of this work** (decision 2), and RaBitQ is not.

##### Proposal

1. **A storage `Sketched` of `DenseVectors`, next to `Quantized`.**

   ```julia
   DenseVectors(Dist.L2(); index=Exhaustive(),
                storage=Sketched(256; bits=8, rerank=0, keep_vectors=false))
   ```

   - `hyperplanes`: the number of hyperplanes `m`, a multiple of 64.
   - `bits`: 1, 2, 4 or 8 bits per hyperplane. A sketch takes `m * bits / 8` bytes: 1024 at 1
     bit, 512 at 2, 256 at 4 and 128 at 8 all take 128 bytes, against 4,096 bytes for a
     `Float32` vector of dimension 1024.
   - `rerank`: `0`, or the number of candidates, as a multiple of `k`, that a second
     evaluation scores with the distance of the project and the `Float32` vectors. A value
     above 0 needs `keep_vectors=true`.
   - `keep_vectors`: keep the `Float32` vectors on disk, as in `Quantized`. With `false`, they
     are removed once they are encoded.
   - `center`: subtract the mean of the fitting sample from every vector and every query,
     `false` by default. The hyperplanes depend only on distances, so centering changes
     nothing under the L2 family, which does not change when every vector moves by the same
     amount; under the cosine family it changes the angles. A rotation changes neither, so
     `Sketched` has no rotation.
   - The options of the fitting, with their own defaults (see item 3).
2. **The distance of the results.** Without a second evaluation, a result has the distance
   between sketches: the number of different bits at 1 bit, the squared Euclidean distance
   between codes at 2, 4 and 8 bits. It orders the results, and it is not the distance of the
   project. With `rerank > 0`, a result has the distance of the project.
3. **Fitting and growth, as in `Quantized`.** `append_items!` stages; the first `index!` fits
   the hyperplanes and, above 1 bit, the range, on a sample of the staged vectors; every later
   `index!` encodes with the same encoder. The project saves the `2m` anchor vectors, the
   pairs, the widths and the range, not the sample. `rebuild` fits the encoder again. Fitting
   evaluates `hsel` candidate pairs on `henc` sample objects, `2 * hsel * henc` distances; the
   defaults of SimilaritySearch (`hsel = 1024 m`, `henc = 8192`) give 4.3 × 10⁹ distances for
   `m = 256`, too many for an `index!`. The engine takes smaller defaults, fixed by the
   measurements of item 7. `henc` must be a multiple of 64 and smaller than the sample, so the
   encoder needs more than 64 staged items: before that, `index!` keeps the items staged, and a
   search raises `NotTrained`.
4. **Encoding a vector or a query costs `2m` distances** to the anchors, then the
   quantization. The index over the sketches is the index of the spec: `Exhaustive()` scans
   them; `Graph()` builds a graph under the distance between sketches.
5. **`sketch_info(h)`,** as `quantizer_info(h)`: `m`, `bits`, `rerank`, whether it is fitted,
   the options of the fitting, and the bytes per vector in memory and on disk. Partitions and
   partition followers of a sketched project work as with a quantized one.
6. **The server exposes the storage of a dense dataset,** quantized and sketched, with wire
   names validated as `index_type`:

   ```json
   {"id": "papers", "index_type": "exhaustive_search", "distance": "L2",
    "storage": {"kind": "sketched", "hyperplanes": 256, "bits": 8}}

   {"id": "papers_q", "index_type": "searchgraph",
    "storage": {"kind": "quantized", "bits": 8, "range": "global", "rotation": "qr"}}
   ```

   `GET /api/v1/datasets/{id}` reports the storage and the information of the encoder. A
   search sends a `Float32` vector, as before. The command line has `build --storage JSON`,
   and the clients a `storage` argument of `create_project`.
7. **Measurements before the defaults are fixed.** For `bits` = 1, 2, 4 and 8 at the same
   memory, and for the options of the fitting: the overlap with the exact top 10, the time to
   fit, the time per query and the memory in use, on the collections of issue #1. Taken on
   2026-11-23 on SISAP 2025 `ccnews`; the results are in item 16 of §0.

##### Phases

7a. The engine: `Sketched`, fitting, persistence, search with and without the second
    evaluation, `sketch_info`, tests, and the measurements of item 7.
7b. The server: `storage` for quantized and sketched datasets, the descriptor, `build
    --storage`, and the clients.
7c. The manual, the tutorial, and this section with what differs.

##### Tests

- A sketched project round-trips: create, append, index, close, reopen, search, with the same
  results before and after reopening, at each value of `bits`.
- Its results equal those of an `ExhaustiveSearch` over `quantsketch` codes built with the
  saved encoder, for `Exhaustive()` and `rerank=0`.
- With `rerank > 0`, the results have the distance of the project.
- A test reports the overlap with the exact top 10 on the same data, next to the exact answer.
- A sketched project grows: items appended after the first `index!` are encoded with the saved
  encoder and found.
- The server creates a quantized and a sketched dataset, and `dump`, `load` and `rebuild` keep
  their storage.

##### As built (2026-11-23)

Phases 7a (commit 2030ada), 7b (commit 58b54f4) and 7c are done. Item 16 of §0 lists what
each phase implements and the measurements. What differs from this design:

- The measurements of item 7 were taken on SISAP 2025 `ccnews` (603,664 vectors of dimension
  384), not on the collections of issue #1. At the same memory, `AnchoredDistantHyperplanes`
  gave the lowest recall of the models measured, below rotations and PCA, and below the scalar
  quantizer of `Quantized`. The user decided that hyperplane sketches are not the storage for the
  vectors of language models; `Sketched` stays, with defaults that are good and scale
  (`hsel=16hyperplanes`, `henc=1024`, `entquantile=0.5`), and the manual recommends `Quantized`.
- `Sketched` checks `hsel * (1 - entquantile) >= hyperplanes` when it is created.
- `rebuild` of a quantized or sketched dataset needs the kept vectors (`keep_vectors=true`);
  without them it exits with code 2.
- The first `append` of the server fits the encoder, because an `append` indexes. The manual
  says to send at least `samplesize` vectors in the first request; a way to delay the fitting is
  not designed.
- Item 5's `sketch_info(h)` reports the storage, whether the encoder is fitted, the dimension,
  the range, and the bytes per vector in memory and on disk. The options of the fitting are in
  the storage that it reports.

#### §5.15. Events of a Project (design, 2026-11-23)

Status: proposed and decided on 2026-11-23, item 17 of §0. The decisions are in "Decided
(2026-11-23)", and what phases 8a and 8c built is in "As built". Decision 1 of "Decided
after phase 5" (§5.12) asks for an event dispatcher in place of the policies of the followers,
like the two logs of SimilaritySearch, and leaves open what an event is, so that the dispatch
consumes few resources. This section proposes an answer and lists the decisions it needs.

##### What exists

- **In SimilaritySearch.** A context has two lists of logs. `ctx.reporters` receive `INFORM`:
  messages for a person, throttled, whose text is built only when a reporter prints it.
  `ctx.observers` receive `OBSERVE(ctx, event, index, sp, ep)`: structural events, with a
  contract. There is one event, `:add!`: the ids `sp:ep` were added to the index. The function
  that adds them emits it once per call, never once per item. Ids are assigned in increasing
  order and never removed, so the stream of `:add!` events tells a consumer which ids exist.
  Observers run in the calling task, and their errors propagate, because the observers of an
  index persist it. The engine uses one, a `CallbackLog` that saves the adjacency lists of a
  graph as they are added.
- **In the engine.** A follower has a `SyncPolicy`. `append_items!` ends with
  `_sync_followers!(h, OnWrite)`, and `index!` with `_sync_followers!(h, OnIndex)`: each calls
  `sync!` on the open followers with that policy, in the calling task. `sync!` processes the
  items from the position of the follower to `indexed_length` of the leader, in blocks, and
  saves the position after each block. `Manual` is processed only by `sync!`. The engine treats
  `Periodic` as `Manual`. The server processes it with a task that checks, every
  `check_seconds`, whether the period has passed or the lag has reached `items`.
- **Errors.** A follower that fails stays at its position, writes the error to the log, and
  holds it in `error` (decision 2 of §5.12). `_sync_followers!` tries every follower and raises
  the first error afterwards, so `append_items!` or `index!` raises it after the leader saved
  its items. In the server, `append` answers that error, `400 PayloadMismatch` for example, for
  items that were stored. A client that sends the request again stores them twice.
- **`OnWrite` and `OnIndex` do the same work.** A follower processes indexed items only. At
  `append_items!`, a leader that stages its items (a graph, a text dataset, a quantized
  dataset) has no new indexed items, and an exact or sparse leader indexes them in
  `append_items!`. In the server, `append` calls `index!` right after `append_items!`, so the
  two policies process the same items in the same request.

##### What an event is

Proposal: an event is a change of the leader that a consumer can need to act on. The engine
reports it once per call that makes the change, after the change is saved. It carries the `_id`s
it affects, as a range when they are consecutive, and nothing else: no items, no payloads, no
metadata. A consumer that needs an item reads it by its `_id`, as `sync!` does. Three kinds,
named by what happened and not by the function that was called:

| event | emitted by | carries |
| :--- | :--- | :--- |
| `ItemsIndexed(sp, ep)` | `index!`, and `append_items!` of a leader that indexes on insertion (exact dense, sparse) | the `_id`s that became searchable |
| `ItemsStaged(sp, ep)` | `append_items!` of a leader that stages its items | the `_id`s that are saved and not searchable yet |
| `ItemsDeleted(ids)` | `delete_item!` | the `_id`s marked as deleted |

Each `_id` is reported at most once in each kind, as in the rule of `OBSERVE`: the function that
makes the change emits it, and a function that calls it does not emit it again. `rebuild` emits
nothing: it creates a new project with a new generation, and a follower of the old one is stale
(§5.12).

The dispatch consumes few resources for these reasons:
- One event per call, whatever the number of items: an `append` of 10,000 items is one event.
- An event holds two integers, or the vector of `_id`s that `delete_item!` already received.
- With no observer, the cost is one check of an empty list per call.
- The work is done by the consumer, and the consumer decides when to do it (see below).

Events are not a durable queue. A consumer with state, such as a follower, saves its own
position. When it opens, it processes what the leader indexed after that position. An event
lost when the process stops is therefore not a lost item: the event says that there is something
new, and the position says what.

##### Observers of a project

```julia
abstract type ProjectObserver end
on_event(o::ProjectObserver, leader::EmbeddedEngine, e::ProjectEvent) = nothing   # ignores the event
observe!(h::EmbeddedEngine, o::ProjectObserver) -> o
unobserve!(h::EmbeddedEngine, o::ProjectObserver) -> h
observers(h::EmbeddedEngine) -> Vector{ProjectObserver}
```

- An observer adds methods of `on_event` for the kinds it needs. The type of the event selects
  the method.
- `on_event` runs in the task that called the engine, after the leader saved its change and
  released its write lock, in the order in which the observers were added.
- An error of an observer does not fail the call of the leader, whose change is saved. The
  engine writes the error to the log with `@error`, with the observer and the event, and keeps
  it for the status of the observer. This replaces the rethrow of `_sync_followers!`, and an
  `append` of the server answers `200` for the items it stored.
- An observer with slow work does not do it in `on_event`. It records what is pending, and
  another task does the work. The task of the server waits on a `Channel`, for example.
- The information log does not change: Julia's `Logging` (`@info`, `@error`) for the engine and
  the server, and the reporters of SimilaritySearch for the progress of an index. This design
  adds only the second channel, the events.

##### Followers as observers

An open follower is an observer of its leader. `create_follower` and `open_follower` add it,
and `close_follower!` removes it. Its policy says what it does with an `ItemsIndexed`:

| policy | on `ItemsIndexed(sp, ep)` |
| :--- | :--- |
| `OnIndex()`, the default | `sync!` in `on_event` |
| `Periodic(items=n)` | when its lag reaches `n`, it signals the task that processes it |
| `Periodic(seconds=s)` | nothing: the task of the server processes it every `s` seconds, as now |
| `Manual()` | nothing |
| `OnWrite()` | the same as `OnIndex()` (decision 4) |

The task of the server no longer reads the lag of every periodic follower every
`check_seconds` to find the ones that reached `items`: the event says which one did.

##### Other consumers

Each is a separate decision, and none needs a change in the engine once the events exist:
- counters of the items staged, indexed and deleted in each dataset, for the telemetry, without
  reading the operation log;
- the invalidation of the cursors of a dataset (§5.4) when it changes;
- a notification from the server to another system;
- a kind of observer added by a plugin (§5.13), as a plugin adds kinds of follower.

##### Decisions

1. **Granularity.** One event per call of the engine, with its range of `_id`s (proposed). The
   alternatives are one event per block of `FOLLOWER_SYNC_BLOCK` items, or one per item.
2. **Kinds of the first version.** `ItemsIndexed` only, which is what followers need, or the
   three.
3. **Errors.** An error of an observer does not fail the call of the leader (proposed). Today it
   does, and the server answers an error for items it stored.
4. **`OnWrite`.** Removed, or kept as a second name of `OnIndex`. The wire name `on_write`
   follows the same decision.
5. **`Periodic(items=n)` without the server.** The engine has no task of its own. The follower
   can process in `on_event` when its lag reaches `n`, or the engine can treat it as `Manual`,
   as now.
6. **Public API.** `observe!` public in the first version, so that a user of the engine adds
   observers, or internal to the followers until a second consumer exists.

##### Decided (2026-11-23)

The user accepted the recommendations:

1. One event per call of the engine, with its range of `_id`s.
2. The first version has `ItemsIndexed` only. `ItemsStaged` and `ItemsDeleted` are added when a
   consumer needs them.
3. An error of an observer does not fail the call of the leader. It goes to the log and to the
   status of the observer.
4. `OnWrite` stays as a second name of `OnIndex`, so that the followers already created keep
   working. The wire name `on_write` stays too.
5. `Periodic(items=n)` is processed in `on_event` when the lag of the follower reaches `n`, in
   the engine and in the server. The task of the server processes only `Periodic(seconds=s)`.
   Changed on 2026-11-23, after phase 8a: the task of the server keeps its check of `items`
   too. It processes a follower that was opened with a lag of `n` or more, before the next
   event of its leader.
6. `observe!`, `unobserve!`, `observers`, `on_event`, `ProjectObserver`, `ProjectEvent` and
   `ItemsIndexed` are public from the first version, with no more than that.

##### Phases

8a. The engine: the events, `observe!`, the followers as observers, the rule for errors, and
    the tests.
8b. The server: the periodic task woken by the events, `append` with the rule for errors, and
    the tests. The routes and the clients do not change.
8c. The manual, the architecture page, and "As built".

##### Tests

- An `append_items!` of `n` items emits one event with the range of their `_id`s. An `index!`
  emits one `ItemsIndexed` for the items it indexed. An exact leader emits `ItemsIndexed` in
  `append_items!`.
- Across appends, `index!` calls and a reopen, each `_id` is reported once in each kind.
- A leader without observers emits no event.
- A follower with `OnIndex` processes the items of each `ItemsIndexed`. An observer that fails
  leaves the change of the leader saved, the call of the leader returns, and the error is in the
  log and in the status.
- A follower that was closed while its leader indexed items processes them when it opens.
- `Periodic(items=n)` is processed when the lag reaches `n`, and not before.

##### As built (2026-11-23)

Phase 8a built the engine as this section says, with one difference. Opening a follower
processes nothing. A follower that lags, because it was closed or because the process stopped,
processes what it missed at the next event of its leader, or at `sync!`. `test/events.jl` tests
this in place of the test of a follower that processes the missed items when it opens. Item 17
of §0 lists what 8a changed.

Phase 8c documented it:
- `manual/architecture.qmd`: the policies and the rule for errors in "Processing", and a new
  section, "Events of a Project", with the contract of an event and of an observer.
- `manual/server/manual.qmd`: `on_write` as a name of `on_index`, `periodic` with `items`
  inside an `append`, and an `append` that answers `200` when a follower fails.
- `manual/tutorials/getting-started.qmd`: a new section, "Observing the Changes of a Project",
  with an observer of a text project, and the policies of a follower.
- `manual/server/tutorial.qmd` (step 10) and `manual/server/julia-client.qmd` (the observers
  are not in the client).

Phase 8b needed no code. An `append` answers `200` when a follower fails, because the engine
no longer raises the error. The task of `serve` processes a periodic follower when `seconds`
have passed, or when its lag reaches `items`. With the events, an `append` already processes it
when the lag reaches `items`. The user decided on 2026-11-23 to keep the check of `items` in the
task: it processes a follower that was opened with a lag of `items` or more, before the next
event of its leader.

#### §5.16. Responses without Cursors (design, 2026-11-23)

Status: designed on 2026-11-23, item 18 of §0, with the decisions of the user. Phases 9a, 9b
and 9c were built on the same date ("As built"). It replaces the result cursors of §5.4. The
listings of §5.4 keep their `offset` and `limit`.

##### What exists

- **Cursors.** A dense or sparse `search`, and the `search` of a follower, accept `page_size`.
  With it, the server computes the `k` results, writes all of them to
  `<workdir>/cursors/open/<id>.cursor.json`, and answers the first page and a `cursor_id`.
  `GET /api/v1/cursors/{id}?limit=` answers the next page. A cursor expires 300 seconds after
  it is created. A page asked for after that, or after the last page, answers `409`.
  `POST /api/v1/admin/jobs/gc` removes the expired cursors, and `similarity-search-ctl jobs`
  lists the open ones. The Julia client has `search_pages` and `SearchPages`. The Python
  client has `page_size`, `poll_cursor` and `iter_cursor`. `ftsearch` and the hybrid search
  have no `page_size`.
- **What a cursor gives.** The server computes every result before it answers the first page,
  so a cursor saves no computation. It divides one response into several. It costs a file on
  disk per search, a time limit, a garbage collection, one more type in each client, and a
  `409` for a client that reads a page late or twice.
- **Listings.** `GET /api/v1/datasets`, `GET /api/v1/jobs` and `GET .../log` use `offset` and
  `limit`, with no state in the server. A posting list takes `limit` only (§5.12).
- **No limit on `k`.** A request can ask for any `k`, and the server builds the whole response
  in memory.
- **No compression.** The server answers every body as it is. Both clients already send
  `Accept-Encoding: gzip`, and both decompress a gzip response: `HTTP.request` of HTTP.jl does
  it by default, and so does `requests` of Python.
- **Results of a job.** `GET /api/v1/jobs/{id}/result` reads the whole file of the result into
  memory (`read(result_ref)`) and answers it in one body.

Sizes of one response, estimated on 2026-11-23 with synthetic results in the format of the
server (`_id`, a `doc_id` such as `ccnews_123456`, `distance`, `deleted`):

| k | JSON | JSON with gzip | binary, `Int32` ids and `Float32` distances |
| ---: | ---: | ---: | ---: |
| 1,000 | 92 KiB | 17 KiB | 8 KiB |
| 10,000 | 915 KiB | 163 KiB | 78 KiB |
| 100,000 | 9.0 MiB | 1.5 MiB | 781 KiB |

##### Decided (2026-11-23)

1. **No cursors.** A search answers its `k` results in one response, as `posting_list` does.
   There are no users of the server outside this repository and its clients. The cursors are
   therefore removed with no period of compatibility. In the server: the module `Cursors`, the
   route `GET /api/v1/cursors/{id}`, `page_size`, and the cursors of the garbage collection and
   of `similarity-search-ctl jobs`. In the Julia client: `search_pages` and `SearchPages`. In
   the Python client: `page_size`, `poll_cursor` and `iter_cursor`. A request with
   `page_size` answers `400` with the kind `InvalidOption`. The message says that a search
   answers its `k` results in one response, and that `max_k` of the dataset limits `k`.
2. **Compression in a middleware.** A middleware of the server compresses a response with gzip
   when the request accepts gzip and the body has at least `[server] gzip_min_bytes` bytes.
   The handlers do not change. It sets `Content-Encoding: gzip` and `Vary: Accept-Encoding`.
3. **No binary format for now.** A binary format of results, such as the `Int32` ids and
   `Float32` distances of the table above, is postponed. The user reviewed Avro first, on
   2026-11-23, and decided to replace it with JSON lines (see "JSON lines in place of Avro").
4. **`max_k` of each dataset, 100 by default.** It is set when a dataset is created, and it is
   documented as a setting, so that a user who needs more finds how to change it. A request
   with a larger `k` answers `400` with the kind `InvalidOption`. The message names `max_k`,
   its value, and how to change it.

##### `max_k`

- `POST /api/v1/datasets` takes `max_k`, a positive integer, 100 when it is absent. The
  server saves it in `descriptor.json`. A dataset created before this change has no
  `max_k`, and the server takes 100 for it.
- `POST /api/v1/admin/datasets/{id}/reload` takes `{"max_k": n}`, as it takes
  `edit_correction`, and saves it in `descriptor.json`. This is the way to change it.
- `build --max-k n` of `similarity-search` sets it when the command line creates a dataset.
  `GET /api/v1/datasets/{id}` and `describe` report it. `rebuild`, `dump` and `load` keep it.
- It limits `k` of the requests that answer results in their body: `search`, `ftsearch`, the
  search and `ftsearch` of a follower, which take `max_k` of the leader, and the hybrid
  search, whose `k` must not exceed `max_k` of either dataset.
- It does not limit the jobs, whose results go to a file, or the commands of
  `similarity-search`, which run in the process of the caller. It does not limit
  `posting_list` or `fetch`. The engine has no `max_k`: a caller of the engine receives the
  results in its own process.
- The Julia client's `create_project` and the Python client's `create_dataset` take
  `max_k`. The Julia client raises `InvalidOption` for a `k` larger than `max_k`, because the
  server answers that kind.

##### The middleware of compression

- `[server] gzip = true` and `[server] gzip_min_bytes = 1024`, the defaults. With
  `gzip = false`, the server answers every body as it is. A body smaller than
  `gzip_min_bytes` is answered as it is, because gzip adds about 20 bytes and the time of the
  compression.
- It compresses with `CodecZlib`, at its default level. `CodecZlib` is already in the
  manifest of the server, because HTTP.jl and Avro depend on it. It becomes a direct dependency.
- It is a function given to `serve(; middleware)` of Oxygen, which version 1.10 accepts. It
  runs after `_guard`, so it compresses the error responses too.
- `GET /api/v1/jobs/{id}/result` answers the file of the result in parts, compressed while it
  is read, and does not read it into memory. If Oxygen 1.10 does not allow a handler to write
  the body in parts, the route reads the file and the middleware compresses it, and this
  section records the limit.

##### JSON lines in place of Avro

Decided on 2026-11-23, after a review of what Avro gives the project.

- **What exists.** `dump` writes a bundle with `dataset.avro`, `project/`, `followers/` and
  `manifest.json`. `dataset.avro` holds one row per item: `_id`, `schema_version`, `doc_id`,
  `keywords`, `refs`, `meta_json` (the `meta` of the item as a JSON string) and `tombstoned`.
  It holds no vectors and no texts. `load` copies `project/`, which already holds the same
  metadata, and then writes the rows of `dataset.avro` over it, so that a bundle whose
  `dataset.avro` was edited restores the edited metadata. `Persistence.DumpRecord`,
  `write_dump_records` and `read_dump_records` of the engine write and read the file with
  `Avro.writetable` and `Avro.readtable`.
- **What Avro gives here.** A file of metadata that a program without Julia can read, with an
  Avro library. Its typed schema and its compression are not used. Avro.jl infers the schema
  from the rows and accepts no schema of the caller. The record is therefore named
  `Record_4857802484944948575`, and the type of `doc_id` depends on the data of each dump.
  `meta` is a JSON string inside the file, and the file is written without compression.
- **What Avro costs.** A reader in Python needs `fastavro`, and it parses `meta` as JSON
  again. The file cannot be edited with a text editor or `jq`. A dataset without items cannot
  be dumped, because Avro.jl cannot infer a schema from zero rows. The engine depends on Avro
  and on nine packages that only Avro uses: CodecBzip2, CodecXz, CodecZstd, SentinelArrays,
  Tables, TableTraits, DataValueInterfaces, IteratorInterfaceExtensions and XZ_jll. Without
  them the tree of the engine has 97 packages instead of 107. `using Avro` takes 0.27 s.
- **Measured on 2026-11-23** on geoint0, with one thread, on synthetic rows in the format of
  `dump` (`doc_id`, 3 keywords, 1 ref, and a `meta` of 4 fields). The JSON lines were written
  with JSON3, with `meta` as an object; the writer parsed each `meta` to write it as one.

  | rows | format | size | size with gzip | write | read |
  | ---: | :--- | ---: | ---: | ---: | ---: |
  | 100,000 | Avro | 26.7 MiB | 4.2 MiB | 1.1 s | 3.1 s |
  | 100,000 | JSON lines | 26.3 MiB | 4.2 MiB | 2.1 s | 0.7 s |
  | 1,000,000 | Avro | 266.4 MiB | 42.0 MiB | 12.3 s | 33.3 s |
  | 1,000,000 | JSON lines | 264.9 MiB | 42.4 MiB | 17.9 s | 6.1 s |

  The read of the JSON lines returns a JSON3 object per line, and the conversion to the
  records of the engine is not included. The write of `dump` does not need to parse `meta`,
  because RocksDB holds it as JSON text already.

The design:

- `dump` writes `dataset.jsonl` in place of `dataset.avro`, without compression: the bundle
  also holds `project/`, which is larger. One line per item, in the order of `_id`:

  ```json
  {"_id":1,"schema_version":1,"doc_id":"d1","keywords":["gato"],"refs":[],"meta":{"year":2001},"deleted":false}
  ```

  `meta` is the object stored for the item, copied from RocksDB as it is, or `null` when the
  item has none. `deleted` replaces `tombstoned`, with the name of the field of a search
  result. A dataset without items writes an empty `dataset.jsonl`, and `dump` no longer refuses it.
- `load` restores from `project/`. When the bundle has `dataset.jsonl`, it writes its lines
  over the metadata of the copy, as it did with `dataset.avro`. A bundle without
  `dataset.jsonl` is loaded from `project/` alone. A bundle written before this change, with
  `dataset.avro`, is loaded from `project/`, and the server writes a warning that it ignores
  `dataset.avro`.
- The functions of the engine keep their role with JSON lines. `DumpRecord` has the field
  `meta`, as JSON text, in place of `meta_json`, and `deleted` in place of `tombstoned`.
  `write_dump_records` and `read_dump_records` use JSON3, which both packages already depend
  on.
- Avro leaves `[deps]` and `[compat]` of the engine and of the server.
- Tests: a dump writes `dataset.jsonl` with one line per item. A line edited with a new `meta`
  is restored by `load`. A dataset without items is dumped and loaded. A bundle without
  `dataset.jsonl`, and a bundle with only `dataset.avro`, are loaded from `project/`.
- Documentation: the architecture page, the manual of the server for `dump` and `load`, and
  §4.4 marked as replaced for the Avro file.

##### Phases

9a. The server and the clients: the removal of the cursors, `max_k`, the middleware, the
    results of a job, and the tests. `api/07` tests the absence of cursors, `max_k` and the
    compression. The clients change in the same commit, because `api/17` tests the Julia client
    against the server.
9b. The manual of the server (the routes, the configuration, the Python client), its
    tutorial, the page of the Julia client, and "As built". §5.4 is marked as replaced in this
    design.
9c. JSON lines in place of Avro: the engine, `dump` and `load`, the tests, the architecture
    page and the manual of the server.

##### Tests

- A `search` with `page_size` answers `400 InvalidOption`. The route of the cursors answers
  `404`.
- A `search` with `k = max_k` answers `k` results. A `search` with `k = max_k + 1` answers
  `400 InvalidOption`, and the message names `max_k`. The same holds for `ftsearch`, for the
  searches of a follower and for the hybrid search.
- A dataset created without `max_k` has 100. `reload` with `{"max_k": 1000}` changes it, and
  the value survives a restart of the server. A dataset whose `descriptor.json` has no
  `max_k` has 100.
- A request with `Accept-Encoding: gzip` and a body of at least `gzip_min_bytes` bytes receives
  `Content-Encoding: gzip`, and the decompressed body equals the body without compression. A
  request without `Accept-Encoding` receives the body as it is. A small body is not
  compressed.
- The result of a `searchbatch` job is answered compressed, and it equals the file.

##### As built (2026-11-23)

Phases 9a and 9b were built as this section says, with these details:

- `check_search_k` checks every search route: it refuses `page_size`, a `k` that is not a
  positive integer, and a `k` larger than `max_k`, with `400 InvalidOption`. `AppState` keeps
  `max_k` of each dataset in memory, read from `descriptor.json` when the dataset is created
  or opened, so a search reads no file. `AppState` no longer takes a cursor manager, and
  `init_job_manager` no longer creates `<workdir>/cursors/`. Without the route of the cursors,
  the server has 45 routes under `/api/v1`.
- `build` of `similarity-search` now writes `descriptor.json` in the directory of the project,
  with `max_k`, so that `dump` carries it to the manifest and `load` to the new dataset.
  Before, a dataset of the command line had no descriptor.
- The middleware is `gzip_middleware` in `server/src/compression.jl`. Oxygen 1.11 composes it
  after its serializer, so it receives an `HTTP.Response`. It compresses a body held in memory:
  a `Vector{UInt8}`, or the `HTTP.BytesBody` that a `String` becomes in HTTP.jl 2.6.
- The result of a job is sent with `HTTP.CallbackBody`, which HTTP.jl 2.6 writes in parts of
  16 KiB, through a `GzipCompressorStream` when the request accepts gzip. Oxygen and HTTP.jl
  allowed it, so the fallback of reading the file into memory was not needed.
- The Python client's `reload_dataset` takes `max_k`. The server prints at startup whether it
  compresses, and from how many bytes.
- Tests: `api/07` is `test_07_responses.jl`, with the tags `responses`, `max_k` and `gzip`. It
  tests the result of an `allknn` job, not of a `searchbatch` job, and that `max_k` is saved in
  `descriptor.json`, not a restart of the server. The datasets of `api/03`, `api/16`, `api/17`
  and `api/18` that search with `k` larger than 100 are created with `max_k`. `cli/04` tests
  `build --max-k` through `describe`, `dump` and `load`.
- The full suite of the server passed on 2026-11-23: 1,385 assertions in 38 minutes.
- Measured on 2026-11-23 with the Python client: the 200 results of a search over 200
  paragraphs of *Frankenstein* took 11,984 bytes, and 2,161 bytes with gzip.
- Documentation (9b): "Size of a Response" in the server manual, its sections on datasets,
  search, followers, jobs, configuration and tests, step 4 of the server tutorial, section 6
  of the page of the Julia client, the index of the manual, the README, and the reference,
  which no longer has the module `Cursors`.

Phase 9c was built as "JSON lines in place of Avro" says, with these details:

- `write_dump_records` writes each line by hand around the `meta` that RocksDB holds, so it
  does not parse `meta`. `read_dump_records` skips a blank line, takes 1 for a missing
  `schema_version`, and raises `InvalidOption` with the number of the line for a line that is
  not a JSON object with `_id`, or whose `meta` is not an object or `null`.
- `load` reads every line before it copies the project, so a line that cannot be read stops it
  with exit code 2 and leaves no dataset. Its message reports how many lines it wrote over the
  metadata.
- Avro and the nine packages that only it used left both packages. `using Avro` took 0.27 s.
- Tests: a testset of `test/persistence.jl` (the lines, an edited line, an empty file, three
  lines that cannot be read), and `cli/04`: 724 lines for 724 items, an edited `meta` restored
  by `load`, a bundle without `dataset.jsonl`, a bundle with only `dataset.avro`, a line that
  cannot be read, and a dataset without items.
- Documentation: the bundle in the section on jobs of the server manual, and the architecture
  page.

### §6. Hybrid Search Readiness (Suggestions & Specifications)

The architecture must inherently support Hybrid Search (the fusion of dense semantic search and sparse lexical search).

!!! warning "Fusion logic is entirely out of scope for both libraries — this section's suggestions are the actual design, not optional decoration"
    Grepped both `SimilaritySearch.jl` and `TextSearch.jl` for fusion/hybrid/RRF: zero matches in either. There is no library-provided way to combine a `SearchGraph` distance score with a `BM25InvertedFile`/`InvertedFile` score — this application must implement the entire fusion layer itself. The shared-`doc_id` requirement below is what makes that possible at all; without it, hybrid search isn't feasible with these two libraries as-is.

* **Shared Metadata Architecture (Required), now expressed via the §1 join-dataset pattern:** given the strict one-index-per-dataset rule (§1), the `SearchGraph` (semantic) and the lexical index (`BM25InvertedFile`/`InvertedFile`) live in **two separate datasets** sharing one `doc_id` space, plus one designated dataset (either one of the two, or a third metadata-only dataset) holding the full `meta` record for random-access-by-id batch retrieval. The in-memory indices themselves still only hold identifiers, not metadata, to prevent memory bloat — that constraint is unchanged, it's just now enforced across dataset boundaries rather than within one shared dataset.
* **Proposed Endpoints (Suggestion):** Introduce `POST /api/v1/simsearch/hybrid_search` to accept dual payloads (raw text + dense vector) plus **two dataset/index references** (`dense_index_uuid`, `lexical_index_uuid`) instead of one — a direct consequence of hybrid search now spanning two single-index datasets rather than one dual-index dataset.
* **Fusion Strategy (Suggestion):**
* Implement **Reciprocal Rank Fusion (RRF)** as the default ranking merger to harmonize the vastly different scoring scales of semantic distance metrics and BM25 scores.
* Expose an `alpha` scalar parameter in the API payload to allow users to perform a convex combination of normalized scores if they require explicit weighting between semantic and lexical relevance.
* **Execution flow:** query the dense index and the lexical index independently (each returns `doc_id`s + its own score), fuse the two ranked lists by `doc_id` (RRF or the `alpha`-weighted combination), then batch-`fetch` the metadata-holding dataset once for the union of surviving `doc_id`s to hydrate the response — metadata hydration happens once, after fusion narrows the candidate set, not once per source index.

### §7. Data Model Reference

Representative JSON payloads for the entities introduced above.

#### Dataset

Strictly one index per dataset (§1) — `index_kind` is singular, not a list:

```json
{ "index_uuid": "uuid", "created_at": "RFC3339", "index_kind": "searchgraph", "doc_count": 128000, "tombstone_ratio": 0.012, "join_group": "uuid | null", "meta_schema_version": 1 }
```

#### JoinGroup (new — backs the §1 join-dataset use case and §6 hybrid search)

Superseded on 2026-11-09: see §0, item 11. This type was removed on 2026-11-10.

Datasets that share a `doc_id` space (e.g. one `searchgraph` dataset over dense embeddings + one `bm25_invfile` dataset over the same documents' text, plus an optional metadata-only dataset) are tagged with a common `join_group` id. Exactly one member is flagged `holds_metadata: true` and answers batch `fetch`; the rest carry only `doc_id` plus whatever their own index needs. A text/lexical member may additionally carry a `key` (§5.3) — `null` for non-text members (dense, metadata-only) and for a text member indexing a single undifferentiated field; a join group may hold any number of distinct-`key` text members, one per indexed field:

```json
{ "join_group": "uuid", "members": [ { "index_uuid": "uuid-a", "index_kind": "searchgraph", "holds_metadata": false, "key": null }, { "index_uuid": "uuid-b", "index_kind": "bm25_invfile", "holds_metadata": false, "key": "title" }, { "index_uuid": "uuid-d", "index_kind": "bm25_invfile", "holds_metadata": false, "key": "body" }, { "index_uuid": "uuid-c", "index_kind": "metadata_only", "holds_metadata": true, "key": null } ] }
```

#### IndexDescriptor

```json
{ "index_uuid": "uuid", "kind": "searchgraph", "distance": "L2", "dimension": 768, "beamsearch_baseline": { "bsize": 8, "delta": 1.05, "maxvisits": 250000 }, "transform": { "kind": "sq_u8", "rerank_with_original": true } }
```

#### Token

```json
{ "token": "opaque-secret", "index_uuid": "uuid", "permissions": ["search", "append", "allknn"], "created_at": "RFC3339", "expires_at": "RFC3339 | null" }
```

#### AppendRequest

`POST /api/v1/simsearch/{index}/append` (§5.1) — always adds a new entry; "updating" `doc_id` is soft-delete + re-append, not an in-place field of this request:

```json
{ "items": [ { "doc_id": "optional-external-id", "vector": [0.1, 0.2, "..."], "metadata": { "lang": "es", "source": "..." } } ] }
```

#### SearchRequest

`POST /api/v1/simsearch/{index}/search` (§5.1):

```json
{ "vector": [0.1, 0.2, "..."], "k": 10, "filter": "lang in (\"es\", \"en\") && within_radius(lat, lon, 19.4326, -99.1332, 5000)", "offset": 0, "limit": 10, "beamsearch_overrides": { "bsize": 12 } }
```

#### HybridSearchRequest

Two index references, per the §6 update — hybrid search spans two single-index datasets, not one dual-index dataset. `filter` is the §5.4 restricted-Julia expression string; omit or use `"true"` for no filtering:

```json
{ "dense_index_uuid": "uuid-a", "lexical_index_uuid": "uuid-b", "text": "raw query text", "vector": [0.1, 0.2, "..."], "alpha": 0.5, "k": 10, "filter": "true" }
```

#### FtIndexRequest

Targets one specific key's dataset (§5.3) — one call per populated field of a multi-field document, same shared `doc_id` across calls:

```json
{ "doc_id": "doc-123", "text": "raw text for this field only" }
```

#### FtSearchRequest / FtSearchResponse

`key` selects one join-group member, or `"*"` to fan out to all of them (§5.3). Single-key response is a flat ranked list; `"*"` response is grouped by key, not fused. `filter` is the §5.4 restricted-Julia expression string:

```json
{ "join_group": "uuid", "key": "*", "text": "raw query text", "k": 10, "filter": "true" }
```

```json
{ "title": [ { "doc_id": "doc-123", "score": 8.41 } ], "body": [ { "doc_id": "doc-123", "score": 3.02 }, { "doc_id": "doc-456", "score": 2.87 } ] }
```

##### TextConfig (passthrough)

Mirrors `TextConfig`'s current nested shape (§5.3's warning) — `normalization`/`tokenization` sub-objects, plus a `stemmer` field the server resolves into the `transformation` value:

```json
{
  "normalization": { "lc": true, "del_punc": false, "del_diac": true, "del_dup": false, "group_num": false, "group_url": true, "group_usr": true, "group_emo": true },
  "tokenization": { "nlist": [1] },
  "stopwords": ["..."],
  "stemmer": { "kind": "snowball", "language": "spanish" }
}
```

No `qlist`/`slist`/`collocations` fields — those preprocessing knobs no longer exist in `TextSearch.jl` (§5.3's warning); a custom `AbstractTokenGenerator` would be needed to bring back char q-grams/skip-grams/collocations, and isn't part of this pass. `stopwords`+`stemmer` both resolve, via the `StemmerRegistry` (§5.3), into the single concrete `AbstractTokenTransformation` that becomes `TextConfig.transformation` — omit or pass `stemmer: null` to keep today's default (`IdentityTokenTransformation`, no stemming). If both stopword-removal and stemming are requested together, see §5.3's caveat on whether `AbstractTokenTransformation` composition needs its own wrapper, since `transformation` only ever holds one value.

### §8. Scripting Packages (new — Python, Julia & Node.js/JS scripting against the remote API, plus §8.5's embedded no-HTTP alternative)

!!! note "These are scripting libraries, not client SDKs — the distinction matters for how much ceremony belongs here"
    The goal is narrower than a general-purpose SDK product: give someone a set of plain, importable functions over `similarity-search-serve`'s HTTP API (§5) so they can write a script — batch-load a dataset, poll a long `allknn` Job, run a hybrid query, drive the §1 stress-client — without hand-rolling token auth, Avro encode/decode, or a Job-polling loop each time. No class hierarchy of request/response models, no client/server version-lockstep policy, no contract-testing pipeline — just functions a script calls. Both packages wrap the same server 1:1: no reimplementing server behavior client-side (RRF fusion for hybrid search, §6, stays server-side; the script just calls the endpoint).

!!! note "§8.1-8.4 vs §8.5: two different problems, not two implementations of the same one"
    §8.1-8.4 are for a script that talks to a `similarity-search-serve` process it does *not* share a machine/workdir with — the network round-trip and the HTTP/JSON boundary are the point, not overhead to eliminate. §8.5 is the opposite case: a script running *on the same machine, against the same `--workdir`* a `similarity-search-serve`/`similarity-search` CLI already uses — for that script, going through HTTP at all is pure overhead (serialize a vector to JSON, open a socket, deserialize the response) for calling code that already lives in this same repository, in the same process space, one `include`/`using` away. Added on user request (2026-08-18) as a fourth scripting surface, not a replacement for §8.1-8.4.

!!! warning "Nothing in this section is verified against a live implementation — these are proposed shapes, not confirmed names/dependencies"
    Unlike most of this document's warnings (grounded in reading `SimilaritySearch.jl`/`TextSearch.jl`/`RocksDB.jl` source), this section has no existing code to check against — both packages are net-new. Treat names, dependency choices, and the function list below as a starting proposal to react to, not a locked decision.

#### §8.1. Shared shape, independent of language

* **Connection:** a small config value (`host`, `port`, `token`, §4.1) threaded through every call — either passed explicitly per call or held in one lightweight session object a script creates once at the top and reuses; either way, it's plain state, not a class hierarchy. No local workdir access, unlike the CLI (§1) — a script only ever talks HTTP.
* **Wire format:** JSON by default; an opt-in binary mode using the Avro encoding already defined for bulk endpoints (§4.4) for `append`/`search_batch`/`fetch`, for scripts moving enough data that JSON overhead actually matters. Check the response's `schema_version` (§4.4, §4.5) before decoding binary rather than assuming it matches what the package was built against — server and script are upgraded independently.
* **Job helper — the one piece of real ergonomic value here:** a `run_job(kind, params)` function that submits, polls `GET /api/v1/jobs/{job_id}` at a configurable interval, and returns the fetched result once `status` is `done` (raising on `failed`/`cancelled`). This is what makes §5.5's async Job model usable from a script instead of everyone hand-writing the same poll loop.
* **Long-Lived Search Policy (§3):** a synchronous `search` call can come back `429` pointing at `POST /api/v1/jobs/search`. Expose an explicit opt-in argument (`fallback_to_job=True`/`fallback_to_job=true`) rather than silently retrying as a Job — that turns a call from "fast or an error" into "possibly blocks for minutes," which a script should ask for, not get by default.
* **Cursors (§5.4):** a plain iterator (Python generator; Julia iterator) over pages, hiding `cursor` bookkeeping.

#### §8.2. Python package (Suggestion) — `similarity-search-scripts` (PyPI)

* **HTTP layer:** `httpx` — one dependency covers both a simple blocking call (for a straight-line script) and `asyncio` (for a script that wants to fire off several Jobs concurrently).
* **Payloads:** plain `dict`s matching the JSON shapes in §7 (`AppendRequest`, `SearchRequest`, `HybridSearchRequest`, `FtIndexRequest`, `FtSearchRequest`, `TextConfig`, ...) — no `pydantic` model layer unless later experience shows scripts keep getting payload shapes wrong; start with the simplest thing that lets someone write a working script today.
* **Vectors:** accept/return `numpy.ndarray` when `numpy` is installed, with a plain-`list[float]` fallback otherwise — this is the actual ergonomic win over building raw JSON/Avro payloads by hand, without forcing a numpy dependency on a script that doesn't need it.
* **Avro binary mode:** `fastavro`, only exercised when a script opts into binary mode (§8.1).
* **Ready-made scripts, not just a library:** ship the §1 stress-client (a script that exercises most of the API automatically) as a console-script entry point of this same package, so it doubles as a worked example of using the library functions.

!!! note "Resolved (chunk 19): rewritten to match the real, currently-implemented API -- and two aspirational sub-bullets above corrected"
    The pre-existing `python/similarity_search/` package predated almost all of this server's real API (`create_dataset` never sent `index_type`; `search` posted `{"query": ...}` instead of `{"vector": ...}`; no `ftsearch`/`hybrid_search`/`fetch`/`calibrate`/cursors/admin coverage at all; `submit_job` only supported the raw `"command"` escape hatch, not the friendly per-kind params body `dump`/`load`/`allknn`/etc. actually expect). Rewritten from a direct read of `src/server.jl`'s route table (30+ endpoints) rather than from this section's own aspirational text, since two of that text's own assumptions turned out not to hold, verified directly:

    - **Avro binary mode is not implementable against anything real**: no live `simsearch`/`append`/`search` endpoint accepts or returns Avro today -- Avro is only ever used for `dump`/`load` bundle files and JLD2 index snapshots (§4.4), never over HTTP for these endpoints. `fastavro` was dropped from this pass entirely; there is nothing server-side for a client-side binary mode to wrap.
    - **`fallback_to_job` (§8.1) has nothing to react to**: `query_threads_pct`/`batch_threads_pct`/`long_query_policy` (§2/§3) are written into the default config TOML template but never read anywhere in the running app -- `search` never returns `429`. Not implemented client-side for the same reason as above.

    **What was actually built**: `httpx`-based sync (`SimilaritySearchClient`) and async (`AsyncSimilaritySearchClient`) clients sharing one set of pure request-shape-building functions (`_payloads.py`, so the two clients can't drift apart on wire shapes), a `run_job`/`run_job_async` helper (submit via the friendly params body or an explicit `command=` escape hatch, poll to `completed`/`failed`), and `iter_cursor` (a plain generator over a cursor's *remaining* pages -- page 1 is already embedded in whatever response created the cursor, e.g. `search(..., page_size=...)`, since `Cursors.create_cursor!` itself already advances past it via one internal `poll_cursor!` call). Vectors accept a `numpy.ndarray` or plain `list[float]` (numpy imported lazily, never a hard dependency). A real `pyproject.toml` now exists (there was no packaging metadata at all before this chunk) with a `similarity-search-stress` console-script entry point for the rewritten `stress_client.py`. `token` is accepted and sent as an `Authorization: Bearer` header but not validated anywhere server-side yet (§4.1 auth enforcement remains unimplemented, same caveat as the server-side `op_log` `token` field, chunk 17).

    Verified against a real `similarity-search-serve` subprocess: the rewritten `stress_client.py` exercises dataset create/append/search/ftsearch/hybrid_search/fetch/delete/exists/calibrate, a real `allknn` job via `run_job`, cursor pagination via `iter_cursor`, and admin token/unload-reload/jobs-gc, end to end with real assertions (not just "didn't throw") against real 128-dim LSI vectors from `test/data/frankenstein.jsonl` -- passed cleanly. The async client + `run_job_async` were separately verified running two `fft` jobs concurrently via `asyncio.gather`. No permanent automated Python test suite was added (none existed before this chunk either) -- flagged as a future follow-up, not attempted now.

#### §8.3. Julia package (Suggestion) — `SimilaritySearchScripts.jl` (unregistered/local at first, like `RocksDB.jl` today, §1 — candidate for the General registry once the API stabilizes)

* **HTTP layer:** `HTTP.jl`.
* **Payloads:** plain `Dict`/`NamedTuple` values matching §7's shapes, encoded with `JSON3.jl` — again, no struct-per-endpoint modeling layer unless it earns its keep.
* **Vectors:** plain `Vector{Float32}`/`Matrix{Float32}` in/out — Julia arrays are already the natural fit, no equivalent of the numpy decision needed.
* **Avro binary mode:** `Avro.jl`, for scripts that opt in, matching the server's `schema_version` handling (§4.4).
* **Job helper:** the same `run_job(kind, params)` function as the Python package, plus optionally a `Threads.@spawn`-friendly non-blocking variant so a script can fire off several Jobs and `wait` on them — a scripting nicety, not something the server needs to know about.
* **Dependency hygiene:** this package only ever speaks HTTP to a remote server — it must **not** depend on `SimilaritySearch.jl`, `TextSearch.jl`, or `RocksDB.jl`. Someone running scripts from a laptop with no local `RocksDB_jll` build should never need to compile any of the server's local packages just to call the API.

!!! note "Implemented on 2026-11-19, with a different shape: the engine's functions, not one function per route"
    The package is `SimilaritySearchClient`, in `julia/` of this directory, and its manual page is `manual/server/julia-client.qmd`. The user chose its shape on 2026-11-19: the functions have the names, the arguments and the result types of the engine's functions (`create_project`, `open_project`, `append_items!`, `index!`, `search`, `ftsearch`, `fetch_items`, `exists`, `delete_item!`, `calibrate!`, `partitions`, `meta_schema`, `partition_field`, `partition_graph_min`, `vocabulary_report`), and the handle is a `RemoteProject` opened with a `Connection`. A script written for the engine runs against a server when it opens its project differently. `hybrid_search`, `list_projects`, `project_info` and `delete_project!` have no counterpart in the engine.

    - **Dependencies:** HTTP.jl and JSON3 (and the standard library `SparseArrays`), as this section asks. The package declares its own `DenseItem`, `TextItem`, `SparseItem`, `SearchResult`, `StoredItem`, `ExistsResult` and `CalibrationLevel`, with the engine's fields. `CalibrationLevel.beamsearch` is a named tuple, and it has no `recall_std`, which the server does not send.
    - **Errors:** the package declares the engine's error types with the same names and categories, and raises the one the `kind` of an error response names. A response without a `kind` raises a generic type of its category (`RequestRejected`, `ResourceNotFound`, `StateConflict`); 401 and 403 raise `Unauthenticated` and `Forbidden` (`AccessDenied`). The light level of this package's suite checks that the client has every concrete engine error, in the same category (`test/test_boundary.jl`).
    - **Differences with the engine**, from what the routes accept and answer: `append_items!` also indexes, so `index!` does nothing; `filter` is the server's filter object, not a function; `search` and `ftsearch` do not accept `minrecall`, `candidates` or `stats`; a batch `search` is one request per query; `fetch_items` returns `payload = nothing`; `calibrate!` calibrates one level per call; `close_project!` does nothing.
    - **Jobs and cursors (added the same day):** `allknn`, `fft` and `neardup` submit a job, wait for it and return the engine's `KnnRow`, `CenterSelectionResult` and `NearDupResult`; `dump_project` and `load_project` wrap `dump` and `load`; `submit_job`, `wait_job`, `job_info`, `job_result`, `list_jobs` and the four control routes cover any job, which is §8.1's job helper. `search_pages` iterates the pages of a cursor. Two server changes made the engine's types possible: the `fft` and `neardup` result files carry every field of those types, and the record of a failed job carries `exit_code`, from which the client's `JobFailed` reads the engine error category (the CLI's exit codes, §5 of the server manual). The tests of these found an engine error: `close_project!` on a read-only handle of an exact index wrote the index, which RocksDB refuses, so every job over an `exhaustive_search` dataset failed when it closed its project. Fixed in the engine on 2026-11-19. The full run of 2026-11-20 found a server error: an exception while the dispatcher started one job ended the dispatcher's task without a message, and every later job stayed in `queued/`. The exception was a `MethodError`: TOML reads the empty command of a job as `Any[]`, and `String.(Any[])` is still a `Vector{Any}`, which `submit` does not accept. The job resumed by `api/test_13` was left in `running/` without a handle, and the five jobs of `api/test_17` waited for two hours. Since then the dispatcher records such a job as failed, logs the error, and continues (`Executors.run_dispatcher!`), and both places that start it report an error of the task (`errormonitor`).
    - **Not covered yet:** the administration routes, and §8.1's Avro mode, which has no route to use (§8.2's note).
    - **Tests:** the package's own tests need no server. `test/api/test_17_julia_client.jl` of this package's full suite runs the client against the suite's server.

#### §8.4. Node.js/JS package (Suggestion) — `similarity-search-scripts` (npm), added on user request, not yet built

* **HTTP layer:** the built-in `fetch` (Node ≥18, and every browser) — no HTTP client dependency needed at all, consistent with §8.1's "plain functions, not an SDK" framing. `async`/`await` throughout, matching the Python package's `asyncio` option and the Julia one's `Threads.@spawn` variant for firing off several Jobs concurrently.
* **Payloads:** plain objects matching §7's JSON shapes (`AppendRequest`, `SearchRequest`, `HybridSearchRequest`, `FtIndexRequest`, `FtSearchRequest`, `TextConfig`, ...) — no class-per-endpoint modeling layer, same reasoning as the other two packages.
* **Vectors:** plain `number[]`/`Float32Array` in/out — `Float32Array` accepted anywhere a vector is expected (matches the wire format's `Float32` numerically and avoids a silent double-precision round-trip), with a bare `number[]` fallback so a script that doesn't care about the distinction can just pass an array literal.
* **Avro binary mode:** deferred until a real Avro-for-JS library is picked and verified against this project's actual Avro schemas (§4.4) — same "don't trust a library's API without checking it" lesson `Persistence.jl`'s own `Avro.jl` correction (this codebase's implementation notes) already learned the hard way. JSON-only is a complete, working v1; binary mode is additive, not a prerequisite.
* **Module format:** ship as an ES module (`type: "module"` in `package.json`) with named exports, not a default-exported class — a script does `import { search, runJob } from "similarity-search-scripts"`, consistent with "plain functions" over an SDK object.
* **Job helper / cursors / Long-Lived Search Policy opt-in:** identical shape to §8.1's shared contract — `runJob(kind, params)` (submit + poll `GET /api/v1/jobs/{job_id}` + return on `done`, throw on `failed`/`cancelled`), an async iterator (`for await (const page of cursor(...))`) over cursor pages, and an explicit `fallbackToJob: true` opt-in on `search` rather than a silent retry-as-Job.
* **Ready-made scripts:** same idea as the Python package's stress-client script — ship it as an npm `bin` entry so `npx similarity-search-scripts stress-test` works without a separate install step.

#### §8.5. Embedded/in-process package (new, on user request — no HTTP, direct access to the shared core engine)

!!! note "The premise: `similarity-search` (CLI) and `similarity-search-serve` (HTTP) are already two thin shells over one shared engine"
    Verified directly against this codebase's own module structure, not assumed: `cli_handlers.jl`'s `execute_build`/`execute_search`/`execute_rebuild`/etc. and `server.jl`'s `handle_append`/`handle_search`/etc. both call the exact same underlying modules — `Dataset` (open/close a dataset, get/put metadata), `Schema` (typed metadata records, filter matching), `IndexEngine` (`SearchEngineWrapper`, `create_engine`/`add_item!`/`search_live`/`calibrate!`/`mark_deleted!`), and `Persistence` (JLD2 snapshots, Avro dump/load records) — each already a real Julia module with a real `export` list (`src/dataset.jl`, `src/schema.jl`, `src/index_engine.jl`, `src/persistence.jl`). Neither the CLI dispatcher nor the HTTP router adds any actual *capability* on top of these four modules — they only add, respectively, `ArgParse` command parsing and `Oxygen`/JSON request handling around calls those modules already expose. A script that already lives on the same machine, with direct filesystem access to the same `--workdir`, doesn't need either shell: it needs exactly what these four modules already provide, `using`-ed directly.

* **Shape:** a plain function-per-operation API mirroring §8.1's "plain functions, not a class-per-endpoint SDK" philosophy, but skipping the network boundary entirely — `open_dataset(workdir, id) -> handle`, `append!(handle, items)`, `search(handle, vector; k=10, filter=nothing)`, `ftsearch(handle, text; k=10)`, `delete_item!(handle, doc_id)`, `fetch(handle, ids)`, `calibrate!(handle; kwargs...)`, `close_dataset!(handle)` — each a thin, documented wrapper composing `Dataset.open_dataset`/`IndexEngine.create_engine or restore_engine`/`IndexEngine.search_live`/etc. exactly the way `cli_handlers.jl`'s `execute_*` functions already do, just returning values instead of printing/exiting. `handle` bundles the `DatasetManager` + `SearchEngineWrapper` pair a script needs for every subsequent call — today's code always threads these two separately (see `_load_dataset_and_engine` in `cli_handlers.jl`), which is fine for a CLI command that runs once and exits, but a poor ergonomic fit for a script making many calls against the same open dataset.
* **Heavy operations run synchronously, no Job/spool machinery:** `allknn`/`fft`/`neardup`/`hsp`/`rebuild`/`dump`/`load` are exposed as plain blocking function calls (`allknn(handle; k=10) -> result`, etc.) — the same real `SimilaritySearch.jl` functions `execute_allknn`/etc. already call directly, just without going through `Jobs.create_job!`'s spool/dispatcher indirection. §5.5's async Job model exists specifically to let an HTTP request return immediately while heavy work continues server-side; an embedded script blocking its own call stack for the duration of its own heavy operation is the normal, expected way to call a function, not a regression. A script that *does* want to enqueue work for a separately-running `serve` process to pick up later can still `using Jobs` directly (already a real, exported module) rather than needing a bespoke wrapper here.
* **No tokens, no auth surface:** `Tokens`' whole reason to exist is authenticating a caller *arriving over the network* (§4.1) — irrelevant here, since the trust boundary for an embedded script is the OS's own file permissions on `--workdir`, the same boundary the CLI already relies on today. Not included in this package's surface at all, not merely unenforced.
* **The real, already-observed constraint this section must document rather than paper over**: RocksDB's exclusive per-process write lock (already hit and documented elsewhere in this codebase's own implementation notes, e.g. `describe`'s `read_only=true` open mode existing specifically to work around it) applies here exactly as it does between the CLI and a running server today — an embedded script opening a dataset for writing while `similarity-search-serve` (or another embedded script, or a CLI subprocess) already has it open for writing will fail with RocksDB's own lock error, not a friendly one this package invents. `open_dataset(workdir, id; read_only=true)` (mirroring `Dataset.open_dataset`'s existing kwarg) is the documented way to inspect a dataset a live server still has open, same as `describe` already does.
* **Packaging — a real open question, not a locked decision**: these four modules currently live *inside* `SimilaritySearchServer.jl` itself, which also pulls in `HTTP.jl`/`Oxygen.jl`/`ArgParse.jl` — none of which an embedding script needs at all. Two honest options: (a) expose them as a documented, stable public re-export of the existing `SimilaritySearchServer` package (`using SimilaritySearchServer: Dataset, IndexEngine, ...`) — zero new package, but a script pulls in the HTTP/CLI dependencies transitively regardless of never using them; or (b) extract `Dataset`/`Schema`/`IndexEngine`/`Persistence` into their own smaller package (e.g. `SimilaritySearchEngine.jl`, unregistered/local at first like `RocksDB.jl`/`SimilaritySearchScripts.jl` already are, §1/§8.3) that `SimilaritySearchServer.jl` itself then depends on, so the CLI/HTTP/embedded surfaces all share one real engine package instead of the engine being an implementation detail of one of its own consumers. (b) is the properly-factored answer and avoids forcing `HTTP.jl`/`Oxygen.jl` onto a script that only wants the engine, but is a real refactor (moving files between packages, updating every `using ..Dataset`-style relative import) — not attempted as part of writing this plan section, left as the recommended target shape for whoever implements §8.5.

!!! note "Resolved (2026-08-18, chunk 22): option (b) built — `SimilaritySearchEngine.jl`"
    `Dataset`/`Schema`/`IndexEngine`/`Persistence` were extracted verbatim into a new sibling local-dev package, `/home/sadit/Research/SimilaritySearchEngine.jl` (unregistered, `Pkg.develop`-ed by `SimilaritySearchServer` exactly like `RocksDB.jl`/`SimilaritySearch.jl`/`TextSearch.jl` already are). `SimilaritySearchServer.jl` now depends on it instead of defining these modules itself — every existing qualified call site (`Dataset.foo`, `Schema.foo`, etc.) kept working unchanged, confirmed by a clean 542/542 full-suite re-run before and after.

    On top of it, `SimilaritySearchEngine.jl`'s own top module (`src/embedded.jl`) adds the actual friendly, no-HTTP-required API this section specs: `create_dataset(workdir, id; index_type, distance, schema)`, `open_dataset(workdir, id; read_only=false)`, `close_dataset!(handle)`, `append_items!(handle, items)`, `search(handle, vector; k=10, filter=nothing)`, `ftsearch(handle, text; k=10)`, `delete_item!(handle, doc_id)`, `fetch_items(handle, ids)`, `exists(handle, ids)`, `calibrate!(handle; kwargs...)`, and one representative heavy op, `allknn(handle; k=10)`, run synchronously with no Job/spool machinery, exactly as this section calls for. Every mutating call resaves the JLD2 snapshot, mirroring `handle_append`/`handle_delete_item`'s own persistence; `open_dataset(...; read_only=true)` and RocksDB's own (undisguised) lock error on a concurrent writer both work exactly as documented above. All bundled behind an `EmbeddedHandle` struct (workdir/id/dir/`ds`/`engine`), matching the "bundle the pair" shape this section already called for.

    **Deliberately not built this pass** (documented follow-up, not an oversight): `fft`/`neardup`/`hsp`/`rebuild!`/`dump_dataset`/`load_dataset` have no embedded-API wrapper yet — a script needing them today has to `using SimilaritySearchEngine.IndexEngine`/`.Persistence` and call the lower-level pieces directly, the same way `cli_handlers.jl` does.

    **One naming-collision fix worth knowing about**: `SimilaritySearchEngine`'s top module deliberately does *not* bring `Dataset`'s raw `open_dataset`/`close_dataset` in bare (`using .Dataset: DatasetManager, put_metadata!, get_metadata, find_by_original_id, generate_id` — `open_dataset`/`close_dataset` excluded on purpose). `Dataset.open_dataset(path::String, id::String, schema=MetaSchema(); read_only=false)` and the new friendly `open_dataset(workdir::String, id::String; read_only=false)` have the exact same 2-required-`String`-arg signature; if both were bare in the same module, `embedded.jl`'s unqualified `function open_dataset(...)` would silently extend/overwrite `Dataset.open_dataset` itself (Julia methods belong to the generic function they extend, not the module doing the extending) — corrupting the one every other qualified call site (`Dataset.open_dataset(...)` in `cli_handlers.jl`/`server.jl`) depends on. `embedded.jl` calls `Dataset.open_dataset`/`Dataset.close_dataset` qualified instead. Test coverage: `SimilaritySearchEngine.jl/test/runtests.jl` (26 tests) — dense create/append/search/calibrate/allknn/delete+exists/fetch/filtered-search, a bm25 text dataset for `ftsearch`, a close+reopen persistence round-trip (including a tombstone surviving reopen), and `read_only=true` vs. a real RocksDB lock collision on a second writer.

### §9. Implementation Roadmap

1. **Phase 1: Foundation:** Setup Julia 1.12 App structure, `ArgParse.jl` CLI split across the three binaries (`similarity-search`, `similarity-search-serve`, `similarity-search-ctl`, §1), and internal `DistanceRegistry`. Enforce the strict one-index-per-dataset rule (§1) at the dataset-creation layer from the start, since retrofitting it later would mean migrating any multi-index dataset created under a looser rule. Structure each binary's `ArgParseSettings` so the interactive-mode layer (§1's new subsection) can introspect it directly — one declared set of args/defaults/choices per command, not a second hand-written copy for the menu tree.
2. **Phase 1.5: Interactive Mode:** Once the three binaries' non-interactive parsers exist, add the Term.jl + stdlib `REPL.TerminalMenus` guided layer (§1) on top — command menu, per-argument prompts with dynamically-discovered pre-filled defaults, confirm-before-run panel, and the `isatty(stdin)` gate that keeps it from ever engaging inside a `LocalCLIExecutor`-spawned Job subprocess (§5.5). Pure CLI-layer work, so it can land before the server/persistence phases below without depending on them.
3. **Phase 2: Concurrency & Engine:** Implement the Request Collector, `:dynamic` task queue, and Core execution barriers with `BeamSearch` safeguards anchored to per-index calibrated baselines (§5.6).
4. **Phase 3: Persistence & Telemetry:** Connect RocksDB. Implement the `LOG` callback handlers to populate `op_log` (with delta times/context counters) and the `*_log` WAL column families. Stand up the `meta` column family per the declared/typed + `extra`-blob split (§4.5), including the optional `meta_idx_<field>` secondary-index CFs.
5. **Phase 3.5: Job Model & Persistence Layer:** Implement the async Job registry (including `blocked` status and the `JobExecutor`'s `kill(handle)` method, §5.5), the `result_cursors` table sharing the Job protocol's create/poll/resolve/GC lifecycle (§5.4), the `JobExecutor` abstraction with `LocalCLIExecutor` as the only backend, the 80/20 core-pool split (§2), and the split persistence layer (§4.4): `JLD2.jl` for index-struct snapshots, Avro for dataset content and API wire format — all laid out on disk per the §4.6 naming convention (`{uuid}.{kind}.{function}.{format}`, uuid-bearing paths) from the start, since retrofitting file layout after `dump`/`load` and job-result tooling already assume a shape is expensive. This must land *before* the web layer exposes any heavy operation, since those endpoints depend on it directly. `SlurmExecutor` is explicitly deferred past this phase — it's a backend swap behind the same interface, not a prerequisite. `similarity-search-ctl`'s job-control surface (`jobs queue|result|block|resume|kill|gc`, §1) is implemented against this same registry.
6. **Phase 4: Web Layer:** Implement `Oxygen.jl` routers, segmenting into `/api/v1/simsearch/` (data ops §5.1, administration §5.2, full-text §5.3), `/api/v1/jobs/`, `/api/v1/datasets/`, plus `/healthz`/`/readyz`/`/metrics`. Implement the `join_group`/`holds_metadata`/`key` dataset fields (§1, §5.3, §7), including the `key` validation whitelist (§4.6), so the multi-representation and multi-field join pattern is available before Phase 5 needs it for hybrid and per-field text search.
7. **Phase 5: Full-Text & Hybrid:** Integrate `TextSearch.jl`, establish `TextConfig` defaults (using its current nested `normalization`/`tokenization`/`transformation` shape, §5.3), implement the `StemmerRegistry` wiring up `TextSearch.jl`'s already-shipped `SnowballTokenTransformation` extension (add `Snowball`/`Languages` as this app's own dependencies to activate it — no new stemmer implementation needed, §5.3) as its first entry, implement vocabulary-drift detection (OOV-rate tracking + `rebuild`, tracked per `key`), implement `ftsearch`'s `key`/`"*"` fan-out and grouped-by-key response (§5.3), and wire up hybrid querying against the two-dataset join-group pattern (§6) rather than a single shared-index dataset.
8. **Phase 6: Scripting Packages (§8):** Once the HTTP surface (Phase 4) is stable, build `similarity-search-scripts` (Python) and `SimilaritySearchScripts.jl` against it — deliberately last, since both are thin wrappers over an API that should not still be shifting weekly. Ship the `run_job` blocking-poll helper and cursor iterator first (the two things that make scripting against §5.4/§5.5 tolerable), plus the §1 stress-client as the Python package's first worked-example script; Avro binary-mode support can follow once the plain-JSON path is exercised against a real deployment.

## DEVELOPMENT_STRATEGY.md until 2026-11-24

The text of `DEVELOPMENT_STRATEGY.md` at commit `2aa0be7`. Only the levels of the headings
changed. `PLAN.md` holds its rules now, in "Development Strategy".

**Development strategy**

### One repository, two packages (as of 2026-09-12)

This repository holds two packages, and the split is the point:

```
SimilaritySearchEngine.jl/     the engine -- an embedded library, no HTTP, no CLI
└── server/                    SimilaritySearchServer -- REST API, CLIs, jobs, the three apps
```

They are **kept in sync on features and separate on failure handling**. One pull request
changes both when an engine change reaches the surface the server exposes; one CI run tests
both, so an engine rename breaks the server's build in the commit that caused it rather than
weeks later.

**Why they are not one package.** Loading the server's dependencies costs 1.32s and 28
transitive packages (Oxygen, HTTP, JLD2, ArgParse and their trees, measured 2026-09-12).
The engine's whole point is to be embeddable -- `using SimilaritySearchEngine` takes 1.45s
and a first search 2.3s, both of which a merged package would roughly double for a caller
who never serves a request. So: separate `Project.toml`s, separate dependency sets,
separate registration, one repository.

**Why they are not two repositories,** which is what they were until now: the server sat
three engine-breaking changes behind for twenty days, and nothing noticed. There is no
automation that makes two repositories notice each other; a single suite does it for free.

**How to apply.** Develop against `server/`'s environment with the engine developed by path
(`julia --project=server -e 'using Pkg; Pkg.develop(path=".")'`). A change that alters an
exported engine name, a keyword, or an error is not done until the server compiles and its
suite passes in the same commit. Release-wise the two are independent: the server declares a
`[compat]` range on the engine like any other dependency, and the registry records it as a
subdirectory package.

### Errors: typed in the engine, mapped at each boundary (as of 2026-09-12)

The engine raises typed exceptions (`EngineError` and its subtypes, `src/errors.jl`). It
does not know what an HTTP status code is, and it never will. Each consumer maps categories
to its own vocabulary:

- The HTTP server maps them to status codes -- not found to 404, a conflicting state to 409,
  an invalid request to 400, anything else to 500.
- The CLIs map them to exit codes, so a script can branch on the reason without parsing
  output.
- A caller using the engine as a library catches whichever type it cares about.

**Why typed rather than `error("...")`:** classifying by message text is what a consumer is
forced into otherwise, and it breaks silently the first time somebody improves the wording.
The category is the contract; the message is for humans.

### Audience: the server is a consumer, not the audience (as of 2026-08-25, still true in one repo)

`SimilaritySearchEngine.jl` **also expects people who reach for it as a Julia package** — a
script or an application that does `using SimilaritySearchEngine`, indexes its own data and
searches it, with no HTTP server and no CLI anywhere in the picture. That is what
`src/embedded.jl` is for, and the paragraph-search tutorial is written for exactly that reader.

Living in the same repository as the server does not make the server the audience. The two
travel together; the engine is still written for the reader who has it as a dependency and
nothing else.

**Why it changes decisions, not just framing:**

- **The public surface is published, not a seam.** What `SimilaritySearchEngine` exports is an
  API somebody outside this repository reads, calls and depends on. It has to be ergonomic on
  its own terms — which is also why that is exactly where defaults belong (see the policy
  below): a caller choosing `create_project(workdir, name)` should not have to name everything
  the internals name.
- **A breaking change costs more than a port.** Renaming an exported type or reshaping a
  keyword used to mean "update the server's call sites". It now also means somebody else's
  script stops working. Breaks are still on the table at `0.x` — the engine-kind redesign is
  one — but they are a cost to weigh rather than a free move, and they belong in a version
  bump and the README rather than in a quiet commit.
- **The submodules are not the API.** `IndexEngine`, `Persistence`, `Project` and `Schema` are
  reachable from outside, and the server does call into them, but the package's exports are
  what an outside user is invited to use. Anything a package user genuinely needs should be
  exported from `SimilaritySearchEngine` rather than reached for as `IndexEngine.something`.

**How to apply:** when a change touches an exported name or the shape of a public call, ask
what it does to a reader who has this package as a dependency and nothing else — not only what
it does to the server. When something is only for the server, keep it out of the package's
exports. And when a public function grows an argument, give it a default: the surface is where
defaults are supposed to live.

### Policy: no defaults below the public surface (as of 2026-08-25)

**Defaults live on the package's public surface — what `SimilaritySearchEngine` exports — and
nowhere below it.** Every function under that line takes every argument explicitly, positional
and keyword alike.

**Why:** a default is an answer to a question. Put one on an internal function and the same
question now has two answers in two places, and nothing tells you they disagree. This package
had exactly that: `create_project` took `distance=nothing` and `create_engine` took
`distance=SqL2()`, so the caller could not pass its own sentinel down without overriding the
other default, and the code arbitrated with a `?:` whose only purpose was to decide whose
default won:

```julia
engine = distance === nothing ?
    IndexEngine.create_engine(index_type; minrecall, textmodel, on_change) :
    IndexEngine.create_engine(index_type; distance, minrecall, textmodel, on_change)
```

The same shape appeared with `verbose`: this package's `fit_profile` adapter defaulted it to
`false` while the library's own method defaults it to `true`, so which one you got depended on
which layer you called. Neither was a bug yet. Both were a bug waiting for a reader.

**How to apply:** when an internal function needs a value it does not have, the answer is to
name it at the boundary and pass it down — not to guess. Since issue #2 (2026-11-21), the
defaults of a project are on the constructors of its specification: `DenseVectors()` is
`SqL2`, `Graph(minrecall=0.9)` and `Float32Vectors()`, and every function below
`create_project` receives a complete spec.

Two exemptions, both narrow:

- **Qualified definitions** (`Base.show`, `TextSearch.fit_profile`) implement somebody else's
  contract, and the shape of that signature — defaults included — belongs to whoever owns it.
- **Public constructors of public types** are on the surface by definition (`TextItem(text;
  doc_id=nothing, ...)`).

`test/policy.jl` enforces this, parsing `src/` with Julia's own parser and failing with the file
and function name of any offender. It is a test rather than a note because a policy nobody
verifies drifts exactly the way the two cases above did — and because adding a default to an
internal function breaks nothing and reads like a convenience, so nothing else would catch it.

**Second level, not yet enforced:** the mechanical rule is *visibility* (not exported by the
package), which is checkable but not quite the real rule. The real rule is *direction of call*:
a function should not carry a default if all its callers are our own code — which includes
submodule APIs that `SimilaritySearchServer` happens to call, and excludes nothing. That pass
comes after this one is secured, and it needs judgement per function rather than a script.

## server/test/TEST_PLAN.md until 2026-11-24

The text of `server/test/TEST_PLAN.md` at commit `2aa0be7`. Only the levels of the headings
changed. It is the plan of tests written before the server was built, in Spanish. Its section
numbers are not cited with §. The tests that exist are listed in `PLAN.md`, "Tests".

**Plan de Pruebas: SimilaritySearchServer**

Este documento describe la batería de pruebas planificada para validar la funcionalidad del CLI y de la API web de `SimilaritySearchServer` antes y durante la implementación. Las pruebas estarán basadas en bases de datos pseudo-sintéticas generadas a partir de textos del Proyecto Gutenberg.

### 1. Bases de Datos de Prueba

Se generarán 10 bases de datos correspondientes a 10 libros clásicos (ej. Frankenstein, Dracula, Moby Dick).
Para cada libro, los datos se dividirán en párrafos.

**Formato de cada registro:**
*   `id`: Identificador único del párrafo (ej. `doc_1`, `doc_2`).
*   `text`: Texto crudo del párrafo.
*   `vector`: Vector de 128 dimensiones que representa un histograma de los caracteres ASCII imprimibles presentes en el párrafo.
*   `meta`: Diccionario de metadatos del párrafo que incluye:
    *   `word_count` (int): Número de palabras en el párrafo.
    *   `verb_count` (int): Conteo de verbos de uso común (ej. *is, are, was, said, have, go*).
    *   `characters_mentioned` (list): Lista de nombres de personajes principales detectados en el párrafo (obtenidos extrayendo automáticamente las palabras capitalizadas más frecuentes a nivel del libro).

Estas bases de datos se exportarán en formato JSON Lines (`.jsonl`) dentro del directorio `test/data/` para ser fácilmente consumibles tanto por la CLI (mediante `build` y `searchbatch`) como por el servidor HTTP.

### 2. Escenarios de Prueba a Validar

#### 2.1. Construcción de Índices (CLI)
*   **Comando:** `similarity-search build`
*   **Archivos de prueba:** Scripts que llamen al comando para cada una de las 10 bases de datos.
*   **Validaciones (Expected Results):**
    *   Creación exitosa del índice `SearchGraph` sobre los vectores densos (histogramas).
    *   Creación de un índice secundario invertido (`BM25InvertedFile` o `InvertedFile`) sobre la columna `text`.
    *   Extracción y almacenamiento correctos de `meta` en una Column Family (RocksDB) que soporte consultas.
    *   Generación de los archivos bajo la estructura `data/{dataset_uuid}/`.

#### 2.2. Búsqueda y Filtrado (API Web y CLI)
*   **Búsqueda Métrica pura:** 
    *   **Acción:** Realizar búsquedas de k-vecinos más cercanos (k-NN) usando vectores de histogramas como queries.
    *   **Esperado:** Recuperar los `k` párrafos cuya distribución de caracteres sea más similar. Las métricas a usar serán L2 o Cosine.
*   **Búsqueda Lexical (BM25):**
    *   **Acción:** Buscar palabras clave como `"blood"`, `"ship"`, `"love"`.
    *   **Esperado:** Recuperar párrafos que contengan estas palabras ordenados por relevancia.
*   **Filtrado de Metadatos (Pre-filtro/Post-filtro):**
    *   **Acción:** Buscar vectores pero acotando a párrafos donde `word_count > 50` y `characters_mentioned` contenga `"Alice"`.
    *   **Esperado:** Los resultados devueltos por la búsqueda deben cumplir obligatoriamente con el predicado.
*   **Búsqueda Híbrida (Hybrid Search):**
    *   **Acción:** Búsqueda combinada que proporcione tanto el texto como el vector, haciendo join de los resultados usando Reciprocal Rank Fusion (RRF).

#### 2.3. Tareas Pesadas (Jobs)
*   **Batch Search:** Validar `searchbatch` desde la CLI proporcionando un archivo con miles de queries (ej. usando 1 libro como queries sobre el índice de otro libro).
*   **allknn / closestpair:** Someter un Job para calcular el grafo exacto o pares más cercanos. Validar que la API web retorne `202 Accepted` e interactuar con `/api/v1/jobs/*` para ver el progreso.
*   **fft / neardup:** Validar rutinas sin-índice (`fft`) y rutinas de de-duplicación.

#### 2.4. Telemetría y Límites
*   **Acción:** Saturar el servidor con múltiples consultas concurrentes de `search`.
*   **Esperado:** Comprobar que el 80% del pool dinámico responde, mientras que la ejecución de `allknn` usa el 20% reservado, sin bloquear el hilo principal.
*   **Token API:** Crear tokens y verificar que rechace llamadas a la API sin token (o con uno expirado/sin permisos).

### 3. Estructura de Scripts
*   `test/generate_datasets.jl`: (Independiente) Descarga los libros, genera vectores y metadatos, emite `test/data/*.jsonl`.
*   `test/run_tests.jl`: Batería de pruebas automatizadas en Julia. Arranca un servidor de prueba y consume los JSONL generados. Utilizará `Test` de Julia para hacer aserciones sobre las respuestas HTTP y los resultados CLI.

## PLAN.md from 2026-11-24 to 2026-12-10

The text that the cleanup of 2026-12-10 removed from `PLAN.md`, as it was at commit `840acce`.
Only the levels of the headings changed. It holds the section "State on 2026-11-24", the
designs §5.17 and §5.18, and the items of "Known Work, Not Scheduled", "Possible Later Work"
and "Open Questions" that were done, void or answered. An item of a numbered list keeps the
number that it had in `PLAN.md`: the items 1, 2 and 10 of "Known Work, Not Scheduled", and the
questions 1, 3 and 4 of "Open Questions".

### State on 2026-11-24

**Read §5.18 first.** The design "The Engine Keeps Rows" was built on 2026-12-09, after this
section was written, and it removed part of what the section describes: `meta`, `refs`, the
partitions inside a project, the graphs of the partitions, `OnWrite()`, the text that a text
project stored, and the tokens of the server. The next cleanup rewrites this section. Until
then, "As built" of §5.18 and the two lists "Incompatible Changes in 0.3.0" of the README say
what the packages do.

#### Engine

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

#### Server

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

#### Command Lines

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

#### Clients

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

#### Tests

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

#### Documentation

- `manual/architecture.qmd` and the tutorials of `manual/tutorials/` describe the engine.
- `manual/server/manual.qmd`, `manual/server/tutorial.qmd` and
  `manual/server/julia-client.qmd` describe the server and the clients.
- `docs/make.jl` generates the reference of the three packages.
- The rendered manual is committed under `manual/docs/`. `publish-docs.sh` publishes it with the
  reference.

### Planned Work

The design in progress is §5.18, "The Engine Keeps Rows" (2026-12-09). §5.17, a client for
Node.js, was built on 2026-11-24, and the next cleanup moves it to `CHANGELOG.md`.

#### §5.17. A Client for Node.js (design, 2026-11-24)

Status: designed on 2026-11-24, and phases 10a and 10b built on the same date. It was item 10
of "Known Work". The user decided the shape of the API, the language, the installation of Node.js
and the four questions of the design on 2026-11-24.

##### What exists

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

##### Decided (2026-11-24)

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

##### Design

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

##### Phases

- **10a.** The package: the client with every route, the errors, the helpers, the tests
  without a server, the check of the light suite, and the CI job.
- **10b.** `api/21` against the test server, the manual page `manual/server/node-client.qmd`,
  the README, and "Clients" in this file.

##### As built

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

#### §5.18. The Engine Keeps Rows (design, 2026-12-09)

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

##### Decided (the user, 2026-12-08)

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

##### Proposed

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

##### Who gives the text of a text project, and when (decided, the user, 2026-12-09: A)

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

##### Phases

1. Partitions as followers only, without graphs, and no earlier layouts (decisions 1 to 3).
2. `refs` and `OnWrite` (decisions 4 and 7).
3. `meta` and `schema_version`, with `KeywordField` and the filter (decision 5).
4. The text (decision 6), after the open question.
5. The tokens of the server (decision 8).

The engine is changed first, phase by phase, with its suite passing after each one. The
server, the three clients and their manual pages follow the engine once for phases 1 to 3,
and again after phases 4 and 5. The design is finished when the manual, the tutorials and the
README describe it and the suites of the three packages pass.

##### As built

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

#### Known Work, Not Scheduled

1. ~~**Tokens stored as a hash.**~~ Void since 2026-12-09: §5.18 removed the tokens. The token database stores each token as a RocksDB key, and
   `GET /api/v1/admin/tokens` returns the tokens in full. With a hash, a token is shown once,
   when it is created, and it is revoked by its fingerprint. The operation log stores a
   fingerprint since 2026-09-14 (`CHANGELOG.md` §0, item 8).
2. ~~**The default `graph_min` of a dense partition.**~~ Void since 2026-12-09: a partition has
   no graph (§5.18). `DEFAULT_PARTITION_GRAPH_MIN` was not
   measured on real embeddings. This was phase 3 of §5.10.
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

#### Possible Later Work

- Loading the graph of a partition at its first query (§5.10).

### Open Questions

1. ~~**When are `PartitionBy` and `declare_partition!` removed?**~~ Answered on 2026-12-09:
   §5.18 removed them, with `migrate_partitions!`.
3. ~~**Is an index of `refs` worth its cost?**~~ Answered on 2026-12-09: §5.18 removed `refs`
   and `idx_refs`.
4. ~~**What happens with `[search] long_query_policy`?**~~ Answered on 2026-12-09: the key was
   removed. The reader of `config.toml` refuses a section that no code reads (§5.18). The key was in `config.toml`, and no code
   reads it. §3 of the first specification proposed to answer `429` to a search whose cost
   exceeds a threshold, with a pointer to a job. The options are to build it or to remove the
   key.
