# Friendly, function-per-operation embedded API (CHANGELOG.md §8.5, chunk 22): a script running
# on the same machine against the same --workdir a similarity-search/similarity-search-serve
# process already uses, with no HTTP, no CLI subprocess, no running server required. Every
# function here mirrors an existing cli_handlers.jl/server.jl code path exactly (same
# on-disk layout, same insertion/search/persistence semantics) so a project touched through
# this API stays fully interoperable with the CLI and HTTP server -- this is a second way to
# reach the same shared engine, not a separate one.
#
# The scope is the lifecycle of a project, its items, its searches, `calibrate!` and the
# operations over a whole project (`allknn`, `fft`, `dnet`, `neardup`, `closestpairs`). `hsp`,
# `rebuild`, `dump` and `load` are commands of the server package.

"""
    SearchResult

One hit: the internal `_id` the engine ranked, the caller's own `doc_id` for it (`nothing`
when the item was appended without one, and when the hit is soft-deleted), the `distance`, and
whether the item is soft-deleted.

The field names match [`Schema.MetadataRecord`](@ref) on purpose. The named tuple this
replaced called the caller's external id `id` and the internal one `doc_id` -- exactly
backwards from the record, so `result.doc_id` and `record.doc_id` were different things and one
of them was always the wrong guess.

A soft-deleted hit is reported, not hidden (see [`IndexEngine.search_live`](@ref)), and carries
no `doc_id`: its metadata is not accessible through search.
"""
struct SearchResult
    _id::Int32
    doc_id::Union{String,Nothing}
    distance::Float32
    deleted::Bool
end

"""
    SearchStats

A mutable, caller-supplied box for the cost accounting of one search. Pass it as
`search(h, q, k; stats=SearchStats())` (or to [`ftsearch`](@ref)) and read
`stats.distance_evaluations` afterwards: the number of distance computations *that call*
performed, which is what a frontend logs per request and what a recall/cost experiment
measures.

It exists because the count is produced inside [`IndexEngine.search_live`](@ref), on a
context borrowed from the engine's pool for the duration of the call, and is therefore
not recoverable from outside afterwards -- the pool hands the same context to the next
concurrent search, and `ctx.costdists` is a running total, never reset. A caller that
snapshots a context around a search attributes another thread's work to its own request.

`stats.candidates` is the number of results the index returned for that call, before a
`filter` was applied. With a filter, a value equal to the `candidates` that was asked for
means the budget may have stopped the search early: asking again with a larger budget can
return more results. A smaller value means the index had no more candidates, and a larger
budget returns the same results.

Reused across calls if you want a running total of your own; each search *overwrites*
the fields rather than accumulating, so add them up yourself if that is what you want.
"""
mutable struct SearchStats
    distance_evaluations::Int
    candidates::Int
end

SearchStats() = SearchStats(0, 0)

"""
    ExistsResult

What [`exists`](@ref) reports per queried id: the id as asked for, whether a record was found,
and whether it is soft-deleted.
"""
struct ExistsResult
    id::String
    exists::Bool
    deleted::Bool
end

"""
    KnnRow

One row of [`allknn`](@ref): item `_id` and its `k` nearest neighbours, ascending by distance.
`_id` and `neighbors` are internal ids -- 1-based positions in insertion order -- not `doc_id`s.
"""
struct KnnRow
    _id::Int32
    neighbors::Vector{Int32}
    dists::Vector{Float32}
end

"""
    CenterSelectionResult

What [`fft`](@ref) and [`dnet`](@ref) return: the chosen `centers`, which center each item was
assigned to (`assign`) and its distance to it (`assigndist`), the two radii describing the
selection (`covering` and `separation`), and the two cost counters.

A faithful, typed restatement of `SimilaritySearch.CenterSelection`, with ids as `Int32` to
match every other id this package hands back.

- `centers` are internal `_id`s (1-based position in the index), not hydrated with metadata.
- `assign[i]` is a **position in `centers`**, from `1` to `length(centers)` -- not an `_id`.
  The `_id` of item `i`'s center is `centers[assign[i]]`.
- `covering` is the largest `assigndist`: the radius the centers need to cover everything.
- `separation` is the smallest distance between two centers. These two are different numbers
  and used to be conflated under one name; see `SimilaritySearch.CenterSelection`.
"""
struct CenterSelectionResult
    centers::Vector{Int32}
    assign::Vector{Int32}
    assigndist::Vector{Float32}
    covering::Float32
    separation::Float32
    costdists::Int
    costblocks::Int
end

const FFTResult = CenterSelectionResult

"""
    NearDupResult

What [`neardup`](@ref) returns: the selected `centers` (the ϵ-net of surviving non-duplicate
objects), which center covers each object (`assign`) and its distance to it (`assigndist`),
the threshold radius `epsilon` and the maximum covering radius `covering`, plus the cost counters.

A faithful, typed restatement of `SimilaritySearch.NearDupSelection`, with ids as `Int32` to
match every other id this package hands back.
"""
struct NearDupResult
    centers::Vector{Int32}
    assign::Vector{Int32}
    assigndist::Vector{Float32}
    covering::Float32
    epsilon::Float32
    costdists::Int
    costblocks::Int
end

"""
    OOVCounters

How many of the tokens this project has been asked for were not in its vocabulary.

A text project fits its vocabulary once, from the documents appended when `index!` first ran.
Everything appended afterwards is encoded against that vocabulary, and a word it does not
contain cannot be searched for: it is dropped, silently, at both ends. These counters make
that visible, so that the decision to build the project again -- which fits a vocabulary over
the texts the caller has now -- rests on a measurement.

`queries` counts the queries that were resolved, `tokens` the tokens they contained, and
`oov` the ones the vocabulary did not have as typed. Correction may still find a variant for
some of those (`ftexplain` reports which), so this is an upper bound on what a query lost.

The counts are kept in memory and written to the project when it is closed, or every
`OOV_FLUSH_EVERY` queries. A process that is killed loses the queries since the last write;
this is a signal about vocabulary drift, not accounting. A project built again starts them
again, with its new vocabulary.
"""
mutable struct OOVCounters
    queries::Int
    tokens::Int
    oov::Int
    unflushed::Int
end

OOVCounters() = OOVCounters(0, 0, 0, 0)

"How many queries pass before the counters are written to the project."
const OOV_FLUSH_EVERY = 256

"""
    EmbeddedEngine

An open project: its name, the directory of its memory-mapped files, its
`Project.ProjectManager` (the directory of the project in its tree, PLAN.md §5.19), its
`IndexEngine.AbstractSearchEngine`, and the `Persistence.EngineStore` where each change of the
engine saves its fields.

`dataset` is the name of the project in messages and in the names of its followers. For a
project that opened its tree it is the name that the caller gave. For a project in a tree of
the caller it is the last name of its directory. `mapped` is `Tree.mapped_dir` of the
directory of the project.
"""
mutable struct EmbeddedEngine
    dataset::String
    mapped::String
    project::Project.ProjectManager
    engine::IndexEngine.AbstractSearchEngine
    store::Persistence.EngineStore
    # How much of what this project is asked for, it has words for (CHANGELOG.md §5). See
    # [`OOVCounters`](@ref) and [`vocabulary_report`](@ref).
    oov::OOVCounters
    dense_vectors::Base.RefValue{Union{Nothing,MMapMatrixDatabase}}
    read_only::Bool
    wrote::Base.RefValue{Bool}
    # `postings_cache_max` and `postings_cache_base`, kept for the partition store of a
    # partition follower, which is opened after the project.
    postings_cache::Tuple{Int,Int}
    # What the project holds and how it is indexed (issue #2), as saved in `:spec`.
    spec::IndexEngine.ProjectSpec
    # Set by `close_project!`. Every other function that takes a handle checks it first and
    # raises `ProjectClosed` (issue #4): the stores behind a closed handle are closed, and an
    # operation on them returned wrong results instead of an error.
    closed::Base.RefValue{Bool}
    # The followers opened on this handle, by name (CHANGELOG.md §5.11). Each one is also an
    # observer of the events of the project, and `close_project!` closes them. The values are
    # `Follower`s, a type defined after this one.
    followers::Dict{String,Any}
    # The observers of the events of this project (CHANGELOG.md §5.15), in the order in which they
    # receive them; the number of indexed items already reported to them; and the lock that
    # reports the events one at a time. The values are `ProjectObserver`s, a type defined
    # after this one.
    observers::Vector{Any}
    reported::Base.RefValue{Int}
    events_lock::ReentrantLock
    # The records of the items of a text project that were appended and are not indexed yet
    # (CHANGELOG.md §5.18). `index!` writes them in the batch of the block that indexes their texts.
    # The posting lists of the project hold the same vector (see `_pending_writer`).
    pending_records::Vector{Schema.MetadataRecord}
    # How many vectors of the file of a dense project `open_project` did not use, because they
    # have no rows: a process stopped after it wrote them and before the batch of their rows
    # (PLAN.md §5.20). 0 when none. The next `append_items!` writes over their space.
    repaired::Int
end

"""
    _check_open(handle::EmbeddedEngine)

Raises [`ProjectClosed`](@ref) when `close_project!` already closed `handle`.
"""
_check_open(handle::EmbeddedEngine) = handle.closed[] && project_closed(handle.dataset,
    "project '", handle.dataset, "' was closed by close_project!; open it again with open_project")

"""
    _searchgraph_on_change(store::Persistence.EngineStore, adj_store::Persistence.AdjacencyStore) -> Function

The `on_change` callback for a `DenseEngine{GraphBackend}`: fires from *inside*
`IndexEngine.index!(engine::IndexEngine.DenseEngine{GraphBackend})` (never from `add_item!`/
`append_items!` anymore -- see that function's docstring for why staging and indexing are
now two separate steps), once per `sp:ep` range `SimilaritySearch.index!`'s own internal
batching processes. Saves each object `i` in that range's own direct-links-only neighbor
list in its own file of `adj_store` (`Persistence.add_neighbors!`,
`IndexEngine.direct_neighbors`; see `Persistence.AdjacencyStore`) -- never the whole (growing)
graph as one value -- and persists `ep` as the new `:graph_len` engine field, in the same
batch, so a restart mid-catch-up resumes exactly where this range left off rather than redoing
(or worse, silently forgetting) it.

Raw vectors are *not* handled here -- unlike before, they're persisted directly by
[`append_items!`](@ref) at stage time (see its own docstring), since they're durable and
meaningful the moment they're staged, well before any graph-linking work happens; only
adjacency and `:graph_len` genuinely need to wait for `SimilaritySearch.index!` itself to
compute them, which is exactly what makes it safe to do this synchronously, right inside
the callback: this is exactly the direct-links-only slice
`SimilaritySearch.CallbackLog` hands over at that point, and reconstruction
(`IndexEngine.build_searchgraph`, used by [`open_project`](@ref)) reconnects every reverse
link itself, once, up to the restored `:graph_len`, after replaying every staged vector
and looking up every graph-indexed object's saved adjacency.
"""
function _searchgraph_on_change(store::Persistence.EngineStore, adj_store::Persistence.AdjacencyStore)
    return (index, sp, ep) -> begin
        # The links of the range and its end, in one batch: a process that stops in the middle
        # leaves the graph at the end of the range before.
        Tree.batch(adj_store.dir) do b
            for i in sp:ep
                Persistence.add_neighbors!(b, adj_store, i, IndexEngine.direct_neighbors(index, i))
            end
            Persistence.add_field!(b, store, :graph_len, ep)
        end
        return nothing
    end
end

"""
    _invertedfile_on_change(obj_store::Persistence.InvertedFileObjectStore) -> Function

The `on_change` callback for a sparse project (`SparseEngine`): on every
`push_item!`/`append_items!` report for range `sp:ep`, saves *only* that range's raw
indexed objects (bags-of-words or `SparseVector`s -- see `IndexEngine.invertedfile_objects`)
as a new, never-again-rewritten block in `obj_store` (`Persistence.append_objects!`) --
never the whole (growing) index as one value. Safe to do synchronously, right inside the
callback: an inverted file's `LOG` only fires after a call's
mutation is fully done, so there's no partial-state hazard here the way there is for a
`SearchGraph` (see `SimilaritySearch.CallbackLog`'s docstring). Reconstruction
(`IndexEngine.build_sparseinvertedfile`, used by [`open_project`](@ref)) rebuilds the whole
index by replaying every saved object back through the library's own insertion -- see
`Persistence.InvertedFileObjectStore`'s docstring for the scaling trade-off that implies.

Only a sparse project is wired to this now: a text project persists its index
(`Persistence.InvertedIndexStore`) and has no observer of its own.
"""
_invertedfile_on_change(obj_store::Persistence.InvertedFileObjectStore) =
    (index, sp, ep) -> Persistence.append_objects!(obj_store, sp, IndexEngine.invertedfile_objects(index, sp, ep))

"""
    _invfile_store(project) -> Persistence.InvertedIndexStore

The project's persisted inverted index (posting lists and per-document vectors). See
`Persistence.InvertedIndexStore`.
"""
_invfile_store(project::Project.ProjectManager) = Persistence.open_inverted_index_store(project.dir)

"""
    _invfile_adj_factory(store, with_block; maxlists, baselists) -> Function

The `vocsize -> AbstractAdjList` an inverted file is built around when its posting lists live
in `store` instead of in memory. `IndexEngine` calls it when it constructs the index and never
looks inside the result -- see `IndexEngine._text_index`.
"""
_invfile_adj_factory(store::Persistence.InvertedIndexStore, with_block::Function; maxlists::Int, baselists::Int) =
    vocsize -> Persistence.LazyPostings(store, vocsize, maxlists, baselists, with_block)

"""
    _pending_writer(project, pending) -> Function

The function that adds the records in `pending` to the batch of a block of a text index (see
`Persistence.LazyPostings`). `index!` indexes every pending text as one block, so the block of
`n` documents after `base` is the block of the `n` pending records, the first with `_id`
`base + 1`. The records and the block are then written in one batch: a project holds no record
without its index entry, and no index entry without its record.
"""
function _pending_writer(project::Project.ProjectManager, pending::Vector{Schema.MetadataRecord})
    return (b, base, n) -> begin
        (length(pending) == n && (n == 0 || pending[1]._id == base + 1)) ||
            corrupted_storage("a block of ", n, " documents after document ", base, " is being indexed, and the project ",
                              "holds ", length(pending), " pending records",
                              isempty(pending) ? "" : " from _id $(pending[1]._id)")
        for record in pending
            Project.add_metadata!(b, project, record)
        end
        return nothing
    end
end

"""
    _assemble_text_index(profile, kind, distance, store, adj_factory, edit_correction) -> AbstractInvertedFile

Rebuilds a queryable text index from what was persisted, without reindexing anything.

The cheap, small half is reconstructed from the profile -- vocabulary, scorer or weighting
model, and the query pipeline all come from the library's own profile-taking constructor, which
is also what derives the spelling-variant map once instead of per query. The large half comes
from storage: document vectors read into memory, posting lists left on disk behind
`adj_factory`'s adjacency list, and the per-document bookkeeping each backend keeps
(`doclens` for BM25, `sizes` for the weighted one) recomputed from those vectors rather than
stored a second time where the two could drift.

Measured on 265k Gutenberg paragraphs, 2026-09-11: 1.1s against 20.4s to recompute a BM25
index from the raw objects, and that is *with* the document vectors loaded eagerly.
"""
function _assemble_text_index(profile::TextProfile, kind::Type, distance,
                              store::Persistence.InvertedIndexStore, adj_factory::Function,
                              edit_correction::Bool)
    docvecs = Persistence.load_invfile_docvecs(store)
    if kind === BM25InvertedFile
        template = BM25InvertedFile(profile)
        doclens = Int32[Int32(sum(v.nzval; init=UInt32(0))) for v in docvecs]
        return BM25InvertedFile(template.voc, template.bm25, adj_factory(length(template.adj)),
                                doclens, VectorDatabase(docvecs), Ref(Int64(length(docvecs))),
                                IndexEngine._query_pipeline(template.query, template.voc, edit_correction))
    end
    template = TextInvertedFile(profile; dist=distance)
    inner = template.invfile
    sizes = UInt32[UInt32(Persistence.docvec_nnz(v)) for v in docvecs]
    rebuilt = InvertedFile(inner.dist, adj_factory(length(inner.adj)), sizes,
                                            VectorDatabase(docvecs), Ref(Int64(length(docvecs))))
    TextInvertedFile(template.model, rebuilt,
                     IndexEngine._query_pipeline(template.query, template.model.voc, edit_correction))
end

"""
    OWN_PROJECT_DIR

The directory of the project in a tree that the project opened: `create_project(workdir,
dataset, spec)` opens the tree at `<workdir>/<dataset>` and puts the project in `/project`
(PLAN.md §5.19). The rest of that tree is of whoever calls the engine: the server keeps the
descriptor and the operation log of a dataset there.
"""
const OWN_PROJECT_DIR = "/project"

# The directory of a project in a tree of the caller, checked before anything is read or written.
function _caller_dir(fs::RocksFS.FS, dir::AbstractString)
    path = String(dir)
    parts = split(path, '/')
    (length(parts) >= 2 && isempty(parts[1]) && all(RocksFS.isdirname, parts[2:end])) ||
        invalid_option(:dir, "the directory of a project is a path of the tree such as \"/collections/laws\": it starts ",
                       "with '/', it is not the root, and each name has letters, digits, '_' or '-', without a dot; got ", repr(path))
    return Tree.Dir(fs, path)
end

_dataset_name(d::Tree.Dir) = String(last(split(d.path, '/')))

"""
    Runtime(; maxbatches=nothing, postings_cache_max=4096, postings_cache_base=2048, edit_correction=false,
              log_io=stderr)

The options of an open project that are not saved with it. [`create_project`](@ref) and
[`open_project`](@ref) take them, and each open decides them again.

- `maxbatches` caps the number of batches of a parallel insertion and of a batch of searches.
  `nothing` lets the engine choose (see `IndexEngine.SEARCH_CONTEXT_MAXBATCHES`). A server that
  runs several projects in one process sets it to share the threads.
- `postings_cache_max` and `postings_cache_base` bound the number of posting lists of a text
  project that stay in memory (see `Persistence.LazyPostings`).
- `edit_correction=true` lets the queries of a text project correct a token that is absent from
  the vocabulary to the only vocabulary token at Damerau-Levenshtein distance 1 from it, for
  example `guerar` -> `guerra`. [`ftexplain`](@ref) reports such a correction with the reason
  `:edit`. The correction runs only when `policy.correction` is not `:off`, only for a token the
  vocabulary does not hold, and only when the other corrections found nothing for it. It is
  `false` by default because of its cost, which `IndexEngine._query_pipeline` gives with
  measurements. It is an error on a dense or sparse project.
- `log_io` is the stream of the status lines that the project writes while it appends and indexes
  (`InformativeLog` of SimilaritySearch.jl, at most one a second). The default is the `stderr`
  of the moment `Runtime()` is called. `nothing` writes none: a program that keeps many projects
  and appends a few items to each passes it (PLAN.md §5.21).
"""
struct Runtime
    maxbatches::Union{Nothing,Int}
    postings_cache_max::Int
    postings_cache_base::Int
    edit_correction::Bool
    log_io::Union{Nothing,IO}

    function Runtime(maxbatches::Union{Nothing,Integer}, postings_cache_max::Integer,
                     postings_cache_base::Integer, edit_correction::Bool, log_io::Union{Nothing,IO})
        maxbatches === nothing || maxbatches >= 1 ||
            invalid_option(:maxbatches, "maxbatches must be at least 1, or nothing; got $maxbatches")
        new(maxbatches === nothing ? nothing : Int(maxbatches), Int(postings_cache_max),
            Int(postings_cache_base), edit_correction, log_io)
    end
end

Runtime(; maxbatches::Union{Nothing,Integer}=nothing, postings_cache_max::Integer=4096,
        postings_cache_base::Integer=2048, edit_correction::Bool=false, log_io::Union{Nothing,IO}=stderr) =
    Runtime(maxbatches, postings_cache_max, postings_cache_base, edit_correction, log_io)

"""
    create_project(workdir, dataset, spec=DenseVectors(); runtime=Runtime()) -> EmbeddedEngine
    create_project(fs, dir, spec=DenseVectors(); runtime=Runtime()) -> EmbeddedEngine

Creates a new project. A project is a directory of a tree of `RocksDB.RocksFS` (PLAN.md §5.19).

- The first form opens a tree of its own at `<workdir>/<dataset>` and puts the project in its
  directory `/project`. [`close_project!`](@ref) closes that tree. `similarity-search build`
  produces this layout, so the command line can inspect, rebuild or dump the project.
- The second form puts the project in the directory `dir` of the tree `fs`, which the caller
  opened with `RocksFS.openfs`, for example `"/collections/laws/dense"`. One tree can hold
  many projects and the files of the caller. `close_project!` does not close the tree. The
  name of the project, in messages and in the names of its followers, is the last name of
  `dir`.

The directory must not exist: `create_project` raises `InvalidOption` for a directory that
holds files. [`delete_project!`](@ref) removes a project. The memory-mapped files of a dense
project are outside the tree, in `<directory of the tree>.mapped/<dir>/`.

`spec` says what the project holds, the index that holds it and, for dense vectors, how they are
stored (see [`ProjectSpec`](@ref)):

```julia
create_project(w, "emb")                                              # SqL2, a SearchGraph, Float32
create_project(w, "emb", DenseVectors(Dist.NormCosine(); index=Exhaustive()))
create_project(w, "emb", DenseVectors(Dist.NormCosine(); index=Graph(minrecall=0.95),
                                      storage=Quantized(SQ(8); rotation=QRRotation())))
create_project(w, "sp",  SparseVectors(50_000))
create_project(w, "txt", TextDocuments(DefaultProfile(:es); index=BM25()))
create_project(fs, "/collections/laws/text", TextDocuments(DefaultProfile(:es); index=BM25()))
```

The spec is saved in the field `:spec`, and [`project_spec`](@ref) returns it. It fixes the item
type [`append_items!`](@ref) accepts: `DenseItem`, `SparseItem` or `TextItem`.

`runtime` holds the options that are not saved (see [`Runtime`](@ref)).

The index is saved as it grows. A `SearchGraph` saves the links of each block that
[`index!`](@ref index!(::EmbeddedEngine)) builds (see [`_searchgraph_on_change`](@ref)). An
inverted file saves the objects of each insertion (see [`_invertedfile_on_change`](@ref)). An
exact index of `Float32` vectors saves nothing besides its vectors, which
[`append_items!`](@ref) writes to the dense-vector file of the project (issue #3).
"""
function create_project(workdir::String, dataset::String, spec::ProjectSpec=DenseVectors();
                        runtime::Runtime=Runtime())
    # Everything checkable is checked before anything exists on disk: a call that fails after the
    # tree is made and its write lock is taken leaves both behind.
    _check_edit_correction(IndexEngine.spec_kind(spec), runtime)
    fs = Tree.open_tree(joinpath(workdir, dataset); read_only=false, create=true)
    try
        return _create_project(Tree.Dir(fs, OWN_PROJECT_DIR), dataset, true, spec, runtime)
    catch
        close(fs)
        rethrow()
    end
end

function create_project(fs::RocksFS.FS, dir::AbstractString, spec::ProjectSpec=DenseVectors();
                        runtime::Runtime=Runtime())
    _check_edit_correction(IndexEngine.spec_kind(spec), runtime)
    d = _caller_dir(fs, dir)
    return _create_project(d, _dataset_name(d), false, spec, runtime)
end

function _create_project(d::Tree.Dir, dataset::String, owns_tree::Bool, spec::ProjectSpec, runtime::Runtime)
    kind = IndexEngine.spec_kind(spec)
    d.fs.readonly && unsupported_operation(:create_project, "create_project writes to the tree at ", d.fs.dir,
        ", and the tree was opened read-only")
    project = Project.ProjectManager(dataset, d, owns_tree)
    Project.check_new(project)
    # Mapped files here belong to no project: a `delete_project!` that stopped after it removed
    # the directory of the tree left them.
    rm(Tree.mapped_dir(d); recursive=true, force=true)
    store = Persistence.open_engine_store(d)
    dense_vectors = Ref{Union{Nothing,MMapMatrixDatabase}}(nothing)
    pending_records = Schema.MetadataRecord[]
    adj_factory = kind === :text ?
        _invfile_adj_factory(_invfile_store(project), _pending_writer(project, pending_records);
                             maxlists=runtime.postings_cache_max, baselists=runtime.postings_cache_base) :
        nothing
    eng = IndexEngine.create_engine(spec; on_change=_on_change(spec, store, project), log_io=runtime.log_io,
                                    maxbatches=runtime.maxbatches, adj_factory, edit_correction=runtime.edit_correction)
    # The mark of the layout, the spec, the generation and the first state, in one batch: a
    # directory holds a whole new project or nothing. The generation is the numbering of the
    # items, which a follower checks (CHANGELOG.md §5.11).
    Tree.batch(d) do b
        Project.add_layout!(b, project)
        Persistence.add_field!(b, store, :spec, IndexEngine.spec_to_dict(spec))
        Persistence.add_field!(b, store, :generation, Project.generate_id())
        # The committed items of a dense project (PLAN.md §5.20): the batch of the rows of each
        # `append_items!` writes it.
        kind === :dense && Persistence.add_field!(b, store, :rows, 0)
        for (k, v) in pairs(IndexEngine.snapshot_state(eng))
            Persistence.add_field!(b, store, k, v)
        end
    end
    return EmbeddedEngine(dataset, Tree.mapped_dir(d), project, eng, store, OOVCounters(), dense_vectors, false, Ref(true),
                          (runtime.postings_cache_max, runtime.postings_cache_base), spec, Ref(false),
                          Dict{String,Any}(), Any[], Ref(IndexEngine.indexed_length(eng)), ReentrantLock(),
                          pending_records, 0)
end

# What a project saves as its index grows, by what its index reports per insertion: a graph
# reports link blocks, and an inverted file of sparse vectors reports encoded objects. An exact
# index has no structure besides its vectors, which `append_items!` writes to the dense-vector
# file (issue #3). A quantized exact index keeps its codes in their own file (see
# `_index_quantized!`), and a text index is written a block at a time by `IndexEngine.index!`
# itself (see `Persistence.InvertedIndexStore`).
_on_change(::DenseVectors{Graph}, store, project) =
    _searchgraph_on_change(store, Persistence.open_adjacency_store(project.dir))
_on_change(::DenseVectors{Exhaustive}, store, project) = nothing
_on_change(::SparseVectors, store, project) =
    _invertedfile_on_change(Persistence.open_invertedfile_object_store(project.dir))
_on_change(::TextDocuments, store, project) = nothing

function _check_edit_correction(kind::Symbol, runtime::Runtime)
    kind === :text || !runtime.edit_correction ||
        invalid_option(:edit_correction, "`edit_correction` only applies to a text project; this one holds " *
              "$kind vectors, and its queries have no tokens to correct")
    return nothing
end

"""
    project_spec(handle::EmbeddedEngine) -> ProjectSpec

The specification the project was created with (see [`create_project`](@ref)).
"""
project_spec(handle::EmbeddedEngine) = (_check_open(handle); handle.spec)

"""
    _load_spec(store) -> Union{Nothing,ProjectSpec}

The spec a project saved in `:spec`, or `nothing` when the field is missing.
"""
function _load_spec(store)
    saved = Persistence.load_field(store, :spec, nothing)
    return saved === nothing ? nothing : IndexEngine.spec_from_dict(saved; textmodel=_saved_textmodel(store))
end

# The text model of a text project whose spec names a `BaseProfile` or a `FitFromCorpus`: the
# deferred fit when there is one, and the profile otherwise.
function _saved_textmodel(store)
    fitspec = Persistence.load_field(store, :fitspec, nothing)
    fitspec === nothing || return fitspec
    profile = Persistence.load_field(store, :profile, nothing)
    return profile === nothing ? nothing : BaseProfile(profile)
end

"""
    open_project(workdir, dataset; read_only=false, runtime=Runtime()) -> EmbeddedEngine
    open_project(fs, dir; runtime=Runtime()) -> EmbeddedEngine

Reopens a project created by [`create_project`](@ref), in the form in which it was created.
The engine is rebuilt from the [`ProjectSpec`](@ref) saved in `:spec` and from the state saved
as the project grew: the `BeamSearch`, the hints and the calibrated levels of a graph, the graph
links (replayed by `IndexEngine.build_searchgraph`), the codes of a quantized project, the
posting lists of an inverted file.

A directory that holds no project raises [`UnknownProject`](@ref): `open_project` creates
nothing. A project of another layout, and a database of an earlier version of the engine, raise
`CorruptedStorage` (PLAN.md §5.19).

In the first form, `read_only=true` opens a project that another process, such as a running
`similarity-search-serve`, has open for writing. A writable open of such a directory raises the
lock error of RocksDB. In the second form the project is read-only when `fs` was opened
read-only. A read-only handle sees the project as it was when its tree was opened.

`runtime` holds the options that are not saved with the project (see [`Runtime`](@ref)).
"""
function open_project(workdir::String, dataset::String; read_only::Bool=false, runtime::Runtime=Runtime())
    fs = Tree.open_tree(joinpath(workdir, dataset); read_only, create=false)
    try
        return _open_project(Tree.Dir(fs, OWN_PROJECT_DIR), dataset, true, runtime)
    catch
        close(fs)
        rethrow()
    end
end

function open_project(fs::RocksFS.FS, dir::AbstractString; runtime::Runtime=Runtime())
    d = _caller_dir(fs, dir)
    return _open_project(d, _dataset_name(d), false, runtime)
end

function _open_project(d::Tree.Dir, dataset::String, owns_tree::Bool, runtime::Runtime)
    read_only = d.fs.readonly
    dir = Tree.mapped_dir(d)
    project = Project.ProjectManager(dataset, d, owns_tree)
    Project.check_layout(project)
    store = Persistence.open_engine_store(d)
    dense_vectors = Ref{Union{Nothing,MMapMatrixDatabase}}(nothing)
    pending_records = Schema.MetadataRecord[]
    maxbatches = runtime.maxbatches
    spec = _load_spec(store)
    spec === nothing && corrupted_storage("the project at ", d.path, " of the tree at ", d.fs.dir, " has no saved spec")
    _check_edit_correction(IndexEngine.spec_kind(spec), runtime)

    # A dense project uses the vectors of its committed items only (PLAN.md §5.20): `rows`, the
    # field that the batch of the rows of each `append_items!` writes. The file can hold more
    # vectors, written by a call that stopped before its rows.
    rows, repaired = nothing, 0
    if IndexEngine.spec_kind(spec) === :dense
        rows = Persistence.load_field(store, :rows, nothing)
        rows === nothing && corrupted_storage("the dense project at ", d.path, " of the tree at ", d.fs.dir,
            " has no field `rows`. Create the project again and append its items")
        dense_vectors[] = Persistence.open_dense_vectors(dir; read_only)
        offset = IndexEngine.isquantized(spec) ? Persistence.load_field(store, :raw_offset, 0) : 0
        repaired = _use_committed_vectors!(dense_vectors[], rows - offset)
    end

    engine = if IndexEngine.isquantized(spec)
        _open_quantized_engine(dir, store, project, spec, dense_vectors; read_only, maxbatches, log_io=runtime.log_io)
    elseif spec isa DenseVectors{Graph}
        adj_store = Persistence.open_adjacency_store(project.dir)
        state = (
            kind=:dense, backend=:graph,
            distance=spec.distance,
            vector_blocks=Persistence.load_dense_vector_blocks(dense_vectors[]),
            load_neighbors=(i -> Persistence.load_neighbors(adj_store, i)),
            graph_len=Persistence.load_field(store, :graph_len, 0),
            minrecall=spec.index.minrecall,
            opt_beamsearch=Persistence.load_field(store, :opt_beamsearch, nothing),
            beamsearch=Persistence.load_field(store, :beamsearch, nothing),
            hints=Persistence.load_field(store, :hints, nothing),
            deleted_ids=Persistence.load_field(store, :deleted_ids, nothing),
        )
        IndexEngine.restore_engine(state; on_change=_searchgraph_on_change(store, adj_store), log_io=runtime.log_io, maxbatches)
    elseif spec isa DenseVectors
        state = (
            kind=:dense, backend=IndexEngine.backend_symbol(spec),
            index=IndexEngine.build_exact_index(spec, Persistence.load_dense_vector_blocks(dense_vectors[])),
            deleted_ids=Persistence.load_field(store, :deleted_ids, nothing),
        )
        IndexEngine.restore_engine(state; on_change=_on_change(spec, store, project), log_io=runtime.log_io, maxbatches)
    elseif spec isa SparseVectors
        obj_store = Persistence.open_invertedfile_object_store(project.dir)
        state = (
            kind=:sparse, backend=:inverted_file,
            distance=spec.distance,
            dimension=spec.dimension,
            object_blocks=Persistence.load_object_blocks(obj_store),
            deleted_ids=Persistence.load_field(store, :deleted_ids, nothing),
        )
        IndexEngine.restore_engine(state; on_change=_invertedfile_on_change(obj_store), log_io=runtime.log_io, maxbatches)
    else
        # One branch for both text indexes: which inverted file to assemble is the spec's to say.
        profile = Persistence.load_field(store, :profile, nothing)
        invfile_store = _invfile_store(project)
        distance = IndexEngine.text_distance(spec)
        adj_factory = _invfile_adj_factory(invfile_store, _pending_writer(project, pending_records);
                                           maxlists=runtime.postings_cache_max, baselists=runtime.postings_cache_base)
        # No index on disk means no index: a text project is assembled from what was persisted or
        # it has none, and `index!` builds one from the texts appended to this handle.
        prebuilt = profile !== nothing && Persistence.has_inverted_index(invfile_store) ?
            _assemble_text_index(profile, IndexEngine.index_type(spec), distance, invfile_store, adj_factory,
                                 runtime.edit_correction) : nothing
        state = (
            kind=:text, backend=IndexEngine.backend_symbol(spec),
            profile=profile,
            fitspec=Persistence.load_field(store, :fitspec, nothing),
            distance=distance,
            prebuilt_index=prebuilt,
            adj_factory=adj_factory,
            edit_correction=runtime.edit_correction,
            deleted_ids=Persistence.load_field(store, :deleted_ids, nothing),
        )
        IndexEngine.restore_engine(state; on_change=nothing, log_io=runtime.log_io, maxbatches)
    end
    # Fewer vectors than rows: only a lost or damaged file of vectors leaves it (PLAN.md §5.20).
    rows === nothing || _current_size(engine) == rows ||
        corrupted_storage("the dense project at ", d.path, " of the tree at ", d.fs.dir, " has ", rows,
            " rows and ", _current_size(engine), " vectors: its file of vectors at ", dir, " lost vectors")
    handle = EmbeddedEngine(dataset, dir, project, engine, store,
                            Persistence.load_field(store, :oov_counters, OOVCounters()),
                            dense_vectors, read_only, Ref(false),
                            (runtime.postings_cache_max, runtime.postings_cache_base), spec, Ref(false),
                            Dict{String,Any}(), Any[], Ref(IndexEngine.indexed_length(engine)), ReentrantLock(),
                            pending_records, repaired)
    return handle
end

"""
    _use_committed_vectors!(raw, committed) -> Int

Makes the file of vectors `raw` show its first `committed` vectors only, and returns how many it
held after them (PLAN.md §5.20). Those vectors have no rows: a process stopped after it wrote
them and before the batch of their rows. Nothing is written here. The length is the field `n` of
`SimilaritySearch.MMapMatrixDatabase`, the logical length that its header keeps: with it set,
`length` and every read stop at `committed`, the next `append_items!` writes from
`committed + 1` over the space of the old vectors, and its `flush` writes the new length to the
header. The test `test/rows_and_vectors.jl` fails if that type changes how it keeps the length.
"""
function _use_committed_vectors!(raw, committed::Integer)
    raw === nothing && return 0
    committed >= 0 || corrupted_storage("the field `rows` of a dense project is before the first vector of its file")
    n = length(raw)
    n <= committed && return 0                 # fewer: the check after the engine is built raises
    raw.n = committed
    return n - committed
end

"""
    _open_quantized_engine(dir, store, project, spec, dense_vectors; read_only, maxbatches) -> DenseEngine

Rebuilds the engine of a quantized dense project (issue #1): an empty engine of `spec` with its
quantizer, and, once the encoder exists, the index over the codes file with the saved graph. The
staged vectors not yet encoded are counted from the dense-vector file and `:raw_offset`. A file
that holds only encoded vectors of a project that does not keep them is what an `index!`
interrupted before removing it leaves, and it is removed here.
"""
function _open_quantized_engine(dir::String, store, project, spec::DenseVectors, dense_vectors;
                                read_only::Bool, maxbatches, log_io::Union{Nothing,IO})
    is_graph = spec.index isa Graph
    adj_store = is_graph ? Persistence.open_adjacency_store(project.dir) : nothing
    on_change = is_graph ? _searchgraph_on_change(store, adj_store) : nothing
    engine = IndexEngine.create_engine(spec; on_change, log_io, maxbatches, adj_factory=nothing,
                                       edit_correction=false)
    engine.deleted_ids = something(Persistence.load_field(store, :deleted_ids, nothing), Set{UInt32}())
    if is_graph
        opt = Persistence.load_field(store, :opt_beamsearch, nothing)
        opt === nothing || (engine.backend.opt_beamsearch = opt)
        bs = Persistence.load_field(store, :beamsearch, nothing)
        bs === nothing || (engine.backend.index.algo[] = bs)
        hints = Persistence.load_field(store, :hints, nothing)
        hints === nothing || append!(engine.backend.index.hints, hints)
    end
    q = engine.quant
    encoder = Persistence.load_field(store, :encoder, nothing)
    if encoder !== nothing
        codes, ranges = Persistence.open_dense_codes(dir; read_only)
        if codes === nothing
            read_only && corrupted_storage("the codes file of this quantized project is missing; open it for writing once to create it")
            codes, ranges = _create_code_files(dir, encoder)
        end
        per_vector = ranges === nothing ? ScalarQuant.SQMinC[] :
            [ScalarQuant.SQMinC(r[1], r[2]) for r in (ranges[i] for i in 1:length(ranges))]
        IndexEngine.install_encoder!(engine, encoder, codes, ranges, per_vector)
        if is_graph
            graph_len = min(Persistence.load_field(store, :graph_len, 0), length(codes))
            IndexEngine.restore_adjacency!(engine.backend.index, i -> Persistence.load_neighbors(adj_store, i), graph_len)
        end
    end
    raw = dense_vectors[]
    if raw !== nothing
        pending = Persistence.load_field(store, :raw_offset, 0) + length(raw) - IndexEngine.quantized_length(q)
        pending >= 0 || corrupted_storage("the staged vectors of this quantized project end before its codes do")
        q.npending = pending
        if pending == 0 && !spec.storage.keep_vectors && !read_only
            close(raw)
            dense_vectors[] = nothing
            rm(Persistence.dense_vectors_path(dir); force=true)
        end
    end
    return engine
end

"""
    close_project!(handle::EmbeddedEngine; compact::Bool=true)

Closes the project. A project that opened its tree closes the tree. A project in a tree of the
caller leaves the tree open. A dense project that has vectors also has its `MMapMatrixDatabase`
file, and this closes that file too.

No index is saved here. Each block of an index was saved when it was built. Every other field
(`deleted_ids`, `opt_beamsearch`, ...) is saved by the call that changed it (`delete_item!`,
`calibrate!`, ...). Before it closes the project, this function saves one value: the count of
query words not found in the vocabulary (see [`vocabulary_report`](@ref)).

Then, unless `compact=false`, it compacts the project's storage through
[`compact_project!`](@ref) -- a no-op for a read-only handle, for a session that only read, and
for a project in a tree of the caller, which the caller compacts. That is what keeps the *next*
open fast (2.97s versus 0.28s on a 50k-vector project, measured 2026-09-10); pass
`compact=false` when closing is on a latency path and the next open is not.

A text project keeps no text (CHANGELOG.md §5.18): the items appended after the last
[`index!`](@ref index!(::EmbeddedEngine)) are in memory only. Closing the project drops them,
and writes a warning to the log with their number. Call `index!` before closing.

After it, every other function that takes `handle` raises [`ProjectClosed`](@ref). A second
`close_project!` on the same handle does nothing.
"""
function close_project!(handle::EmbeddedEngine; compact::Bool=true)
    handle.closed[] && return nothing
    isempty(handle.pending_records) ||
        @warn "the text project $(handle.dataset) is closed with $(length(handle.pending_records)) item(s) appended and not indexed; they are not saved. Call index! before close_project!"
    # A follower reads the index of its leader, so it is closed first.
    for f in collect(values(handle.followers))
        close_follower!(f)
    end
    lock(() -> empty!(handle.observers), handle.events_lock)
    # The queries counted since the last write (see `OOVCounters`). A read-only handle counted
    # them for its own report and has nowhere to put them.
    if !handle.read_only && handle.oov.unflushed > 0
        handle.oov.unflushed = 0
        Persistence.save_field!(handle.store, :oov_counters, handle.oov)
    end
    handle.dense_vectors[] === nothing || close(handle.dense_vectors[])
    IndexEngine.isquantized(handle.engine) && IndexEngine.close_quantized!(handle.engine)
    compact && compact_project!(handle)
    handle.closed[] = true
    Project.close_project(handle.project)
    return nothing
end

"""
    compact_project!(handle::EmbeddedEngine; force::Bool=false) -> Bool

Compacts the tree of the project now, and reports whether it actually ran.

Skipped, and `false` returned, when the handle is read-only (it cannot write), when this
session has not written anything -- opening a project to run queries and closing it again
leaves nothing to compact, and compaction is not free -- and when the project is in a tree of
the caller: that tree holds more than this project, and its owner compacts it
(`RocksFS.compact!`). `force=true` runs it for a session that has not written, for a caller
that knows another process did the writing.

Worth understanding rather than treating as housekeeping: what a bulk write session leaves
behind is a write-ahead log the *next* open has to replay, and that shows up as open
latency, not write latency. Measured 2026-09-10 on a 50k-vector dense project: 2.97s to
reopen without this, 0.28s with it, for 0.03s of compaction. It runs automatically from
[`close_project!`](@ref) (pass `compact=false` there to skip it), so an explicit call is for
compacting mid-session -- after a big ingest that the process will keep serving from, say.
"""
function compact_project!(handle::EmbeddedEngine; force::Bool=false)
    _check_open(handle)
    (handle.read_only || !(force || handle.wrote[])) && return false
    ran = Project.compact_all!(handle.project)
    handle.wrote[] = false
    return ran
end

"""
    delete_project!(workdir, dataset)
    delete_project!(fs, dir)

Removes a project, its followers and its memory-mapped files (PLAN.md §5.19). The project must
not be open, in this process or in another one.

- The first form removes the tree at `<workdir>/<dataset>`, with everything that it holds, and
  the directory `<workdir>/<dataset>.mapped`.
- The second form removes the directory `dir` of the tree `fs` with one range deletion, and
  then the mapped files of the project. The rest of the tree is not touched.

Raises [`UnknownProject`](@ref) when there is nothing to remove.
"""
function delete_project!(workdir::String, dataset::String)
    path = joinpath(workdir, dataset)
    mapped = string(rstrip(path, ['/', '\\']), ".mapped")
    (ispath(path) || ispath(mapped)) || unknown_project(path, "the directory ", path, " holds no project")
    rm(path; recursive=true, force=true)
    rm(mapped; recursive=true, force=true)
    return nothing
end

function delete_project!(fs::RocksFS.FS, dir::AbstractString)
    d = _caller_dir(fs, dir)
    fs.readonly && unsupported_operation(:delete_project!, "delete_project! writes to the tree at ", fs.dir,
        ", and the tree was opened read-only")
    mapped = Tree.mapped_dir(d)
    (Tree.exists(d) || ispath(mapped)) || unknown_project(d.path, "the directory ", d.path, " of the tree at ",
        fs.dir, " holds no project")
    Tree.batch(d) do b
        Tree.remove!(b, d)
    end
    rm(mapped; recursive=true, force=true)
    return nothing
end

"""
    _save_search_state!(handle::EmbeddedEngine) -> Nothing

Saves what a search of a graph project starts from, so that [`open_project`](@ref) sets it on
the rebuilt graph (CHANGELOG.md §0, item 13): the `BeamSearch` (`index.algo[]`) as the engine field
`:beamsearch`, and the starting points of the search (`index.hints`) as `:hints`. Two calls
change them: [`index!`](@ref index!(::EmbeddedEngine)), whose context tunes the beam and picks
the hints while the graph grows, and [`calibrate!`](@ref), which leaves the last level it tuned.
Does nothing for any other project.
"""
function _save_search_state!(handle::EmbeddedEngine)
    engine = handle.engine
    engine isa IndexEngine.DenseEngine{IndexEngine.GraphBackend} || return nothing
    state = IndexEngine.read_lock(engine.lock) do
        index = engine.backend.index
        (beamsearch=index.algo[], hints=collect(UInt32, index.hints))
    end
    Persistence.save_fields!(handle.store, state)
    return nothing
end

"""
    index!(handle::EmbeddedEngine)

Catches up encoding/indexing over whatever's been staged via [`append_items!`](@ref)
since the last call (or since creation) -- one uniform entry point for every project kind:
idempotent, safe to call repeatedly, only ever processes the backlog (see
`IndexEngine.index!(engine::IndexEngine.DenseEngine{IndexEngine.GraphBackend})`'s docstring for
the exact contract, shared verbatim by the text engines). Nothing staged via `append_items!` becomes
visible to [`search`](@ref)/[`ftsearch`](@ref)/[`allknn`](@ref)/[`fft`](@ref)/
[`closestpairs`](@ref)/[`bichromatic_kclosestpairs`](@ref) until this runs at least once.

A text project keeps the items appended since the last call in memory, and this call makes
them durable: it indexes their texts as one block, and writes the block and the records of the
items in one batch (CHANGELOG.md §5.18). The texts are then dropped: a text project keeps its index,
and the caller keeps the texts. A process that stops before this call loses the items appended
since the last one, and the project never holds a record without its index entry.

For a text project created with a `FitFromCorpus` or a `DefaultProfile`, the first call also
fits the profile (vocabulary, weights and lineage) on the items appended before it, and saves
it before it writes the first block. Those items are the training corpus: a token that is not
in them is out of vocabulary afterwards. A project created with a `BaseProfile` (see
[`create_project`](@ref)) was trained before its first item.

A no-op for the backends that have no staging split -- a sparse project's `InvertedFile` and a
dense project's `ExhaustiveSearch`/`ParallelExhaustiveSearch` both index on insertion, so there
is never a backlog here to catch up. It is deliberately a no-op and not an error: a caller
writing `create_project` / `append_items!` / `index!` / `search` gets four lines that mean the
same thing for every kind of project, and does not have to know which backends need the third
one. The cost of that is a call that does nothing, which is the cheaper mistake -- the
alternative made switching a project from a graph to a brute-force scan a change to every script
that fed it.
"""
function index!(handle::EmbeddedEngine)
    _check_open(handle)
    handle.wrote[] = true
    engine = handle.engine
    if IndexEngine.isquantized(engine)
        _index_quantized!(handle, Random.default_rng())
    elseif engine isa IndexEngine.DenseEngine{IndexEngine.GraphBackend}
        IndexEngine.index!(engine)
        _save_search_state!(handle)
    elseif IndexEngine.payload_kind(engine) === :text
        # The profile is saved before the first block of the index is written: a project never
        # holds an index without the profile that reads it.
        IndexEngine.text_profile(engine) === nothing && !isempty(handle.pending_records) &&
            IndexEngine.fit_text_profile!(engine) &&
            Persistence.save_field!(handle.store, :profile, IndexEngine.text_profile(engine))
        # The block and the pending records are written in one batch (`_pending_writer`).
        IndexEngine.index!(engine)
        empty!(handle.pending_records)
    else
        IndexEngine.index!(engine)   # sparse and exact: already indexed on append, a no-op
    end
    # The followers are observers: each one processes the new items as its policy says.
    _report_indexed!(handle)
    return handle
end

"""
    QUANT_ENCODE_BLOCK

The number of staged vectors [`index!`](@ref index!(::EmbeddedEngine)) reads, encodes and inserts
at a time in a quantized project. It bounds the `Float32` vectors held in memory during an
`index!` to `QUANT_ENCODE_BLOCK × dim × 4` bytes: 64 MB at dimension 1024.
"""
const QUANT_ENCODE_BLOCK = 16_384

# `index!` of a quantized project (issue #1): fit the encoder if there is none, encode the staged
# vectors a block at a time, insert the codes, connect them on a graph, and remove the staged
# vectors that `keep_vectors=false` does not keep.
function _index_quantized!(handle::EmbeddedEngine, rng::AbstractRNG)
    engine = handle.engine
    q = engine.quant
    _fit_quantizer!(handle, rng)
    # A sketched project with 64 staged vectors or fewer has no encoder yet: its vectors stay
    # staged until an `index!` has more of them (CHANGELOG.md §5.14).
    q.encoder === nothing && return handle
    raw = handle.dense_vectors[]
    is_graph = engine isa IndexEngine.DenseEngine{IndexEngine.GraphBackend}
    if raw !== nothing && q.npending > 0
        offset = Persistence.load_field(handle.store, :raw_offset, 0)
        first_row = IndexEngine.quantized_length(q) - offset + 1
        for rows in Iterators.partition(first_row:length(raw), QUANT_ENCODE_BLOCK)
            codes = IndexEngine.encode_vectors(q.encoder, [raw[i] for i in rows])
            IndexEngine.insert_codes!(engine, codes)
        end
        IndexEngine.flush_quantized!(engine)
    end
    if is_graph
        IndexEngine.index!(engine)
        _save_search_state!(handle)
    end
    _drop_encoded_vectors!(handle)
    return handle
end

# Fits the encoder of a quantized or sketched project on a sample of its staged vectors, saves it,
# creates the files of the codes, and installs the index over them. Does nothing when the encoder
# exists. Returns whether the project has an encoder: a sketched project needs more than 64
# staged vectors, and with fewer it is left without one.
function _fit_quantizer!(handle::EmbeddedEngine, rng::AbstractRNG)
    engine = handle.engine
    q = engine.quant
    q.encoder === nothing || return true
    raw = handle.dense_vectors[]
    (raw === nothing || length(raw) == 0) &&
        nothing_staged("this project has nothing staged yet -- append_items! at least one vector " *
                       "before index!; its encoder is fitted on a sample of the staged vectors")
    n = length(raw)
    q.spec isa Sketched && n <= 64 && return false
    s = min(IndexEngine.fit_samplesize(q.spec), n)
    rows = s == n ? (1:n) : sort!(Random.shuffle(rng, collect(1:n))[1:s])
    # Filled column by column: `reduce(hcat, generator)` copies the whole matrix at each step,
    # which took 77 s for a sample of 16,384 vectors of dimension 384.
    sample = Matrix{Float32}(undef, length(raw[first(rows)]), length(rows))
    for (j, i) in enumerate(rows)
        sample[:, j] .= raw[i]
    end
    encoder = IndexEngine.fit_encoder(q.spec, q.distance, sample, rng)
    # The encoder is saved before the files exist: a project reopened after an interruption
    # between the two creates empty files, and never holds codes without their encoder.
    Persistence.save_field!(handle.store, :encoder, encoder)
    codes, ranges = _create_code_files(handle.mapped, encoder)
    IndexEngine.install_encoder!(engine, encoder, codes, ranges, ScalarQuant.SQMinC[])
    return true
end

function _create_code_files(dir::String, encoder::IndexEngine.SketchEncoder)
    mkpath(dir)
    cpath = Persistence.dense_codes_path(dir)
    rm(cpath; force=true)
    return IndexEngine.create_sketch_codes(cpath, encoder), nothing
end

function _create_code_files(dir::String, encoder)
    B = ScalarQuant.codewidth(encoder)
    mkpath(dir)
    cpath = Persistence.dense_codes_path(dir)
    rpath = Persistence.dense_code_ranges_path(dir)
    rm(cpath; force=true)
    rm(rpath; force=true)
    codes = MMapMatrixDatabase(cpath, cld(encoder.dim * B, 8), UInt8)
    ranges = ScalarQuant.isglobal(encoder) ? nothing : MMapMatrixDatabase(rpath, 2, Float32)
    return codes, ranges
end

# Removes the staged vectors of a quantized project once every one of them is encoded, unless
# the project keeps them. The next append starts a new file, whose first row is the next item
# (`:raw_offset`).
function _drop_encoded_vectors!(handle::EmbeddedEngine)
    q = handle.engine.quant
    raw = handle.dense_vectors[]
    (raw === nothing || q.spec.keep_vectors || q.npending > 0 || handle.read_only) && return nothing
    close(raw)
    handle.dense_vectors[] = nothing
    rm(Persistence.dense_vectors_path(handle.mapped); force=true)
    return nothing
end

"""
    fit_quantizer!(handle::EmbeddedEngine; rng=Random.default_rng()) -> EmbeddedEngine

Fits the encoder of a quantized (issue #1) or sketched (CHANGELOG.md §5.14) project on a sample of
its staged vectors, without encoding them. [`index!`](@ref index!(::EmbeddedEngine)) fits it on
its first call, so this is needed only to choose the `rng` of the sample and of a random
rotation, or to fit before the whole collection is staged. Does nothing when the encoder exists.
Raises `NothingStaged` when nothing is staged, `NotTrained` for a sketched project with 64
staged vectors or fewer, and `InvalidOption` for a project that stores `Float32` vectors.
"""
function fit_quantizer!(handle::EmbeddedEngine; rng::AbstractRNG=Random.default_rng())
    _check_open(handle)
    IndexEngine.isquantized(handle.engine) ||
        invalid_option(:quantizer, "fit_quantizer! applies to a project with Quantized or Sketched storage; this one stores Float32 vectors")
    handle.wrote[] = true
    _fit_quantizer!(handle, rng) || not_trained("a sketched project fits its encoder on more than 64 staged vectors; ",
        "this one has $(handle.engine.quant.npending)")
    return handle
end

"""
    quantizer_info(handle::EmbeddedEngine) -> Union{QuantizerInfo,Nothing}

The quantizer of a dense project (issue #1), or `nothing` for a project that stores `Float32`
vectors. See [`QuantizerInfo`](@ref) for the fields.
"""
quantizer_info(handle::EmbeddedEngine) = (_check_open(handle);
    IndexEngine.isquantized(handle.engine) && handle.engine.quant.spec isa Quantized ?
        IndexEngine.quantizer_info(handle.engine.quant) : nothing)

"""
    sketch_info(handle::EmbeddedEngine) -> Union{SketchInfo,Nothing}

The sketches of a dense project (CHANGELOG.md §5.14), or `nothing` for a project that does not store
sketches. See [`SketchInfo`](@ref) for the fields.
"""
sketch_info(handle::EmbeddedEngine) = (_check_open(handle);
    IndexEngine.issketched(handle.engine) ? IndexEngine.sketch_info(handle.engine.quant) : nothing)

# A project indexes one kind of thing, and the item type says which. Checked per item rather
# than once per batch so a heterogeneous `Vector{AbstractItem}` is caught on the offending
# element instead of on whatever happened to be first.
# Which item a project takes is `payload_kind` spelled the other way round, so it is derived
# rather than restated: a fourth engine kind would otherwise need remembering here too.
const _ITEM_KIND = Dict(Schema.DenseItem => :dense, Schema.SparseItem => :sparse,
                        Schema.TextItem => :text)
const _KIND_ITEM = Dict(v => k for (k, v) in _ITEM_KIND)

_check_item(engine, item::Schema.AbstractItem) =
    _ITEM_KIND[typeof(item)] === IndexEngine.payload_kind(engine) || payload_mismatch(
        "this project indexes $(IndexEngine.payload_kind(engine)), so it takes " *
        "$(nameof(_KIND_ITEM[IndexEngine.payload_kind(engine)]))s; got a $(typeof(item))" *
        (item.doc_id === nothing ? "" : " (doc_id $(item.doc_id))"))

"""
    _dense_dimension(handle::EmbeddedEngine) -> Union{Nothing,Int}

The dimension of the dense project of `handle`, or `nothing` before its first vector. The file
of vectors gives it first. A graph project and a quantized project stage their vectors in that
file before `index!`, so the file can hold vectors while the index is empty. Without the file,
the engine gives it (`IndexEngine.dense_dimension`).
"""
function _dense_dimension(handle::EmbeddedEngine)
    raw = handle.dense_vectors[]
    raw === nothing || return _file_dimension(raw)
    return IndexEngine.dense_dimension(handle.engine)
end

_file_dimension(::MMapMatrixDatabase{Dim}) where {Dim} = Int(Dim)

"""
    _check_dense_dimensions(handle::EmbeddedEngine, items)

Raises `WrongDimension` when a `DenseItem` of `items` has a length other than the dimension of
the project. A project without vectors takes the length of the first item. `append_items!` calls
it before it writes anything. Without this check, an exact project indexed a vector of another
length in memory, and stored its metadata. Then the file of vectors refused the vector with
`DimensionMismatch`, and the project was left with an item that the file did not hold.
"""
function _check_dense_dimensions(handle::EmbeddedEngine, items)
    dim = _dense_dimension(handle)
    for item in items
        item isa Schema.DenseItem || continue
        n = length(Schema.payload(item))
        dim === nothing && (dim = n)
        n == dim || wrong_dimension(dim, n, "item dimension $n does not match the project's $dim" *
                                    (item.doc_id === nothing ? "" : " (doc_id $(item.doc_id))"))
    end
    return nothing
end

"""
    append_items!(handle::EmbeddedEngine, items) -> Int

Appends a batch of typed items -- [`DenseItem`](@ref)s for a dense project,
[`TextItem`](@ref)s for a text one, each with its `doc_id` and its
`keywords`. Returns the number inserted, which is always `length(items)`:
every item in the batch is inserted, and an item of the wrong kind for this project raises
rather than being skipped.

That is the change from the dictionary form this replaced, and it is worth being explicit
about. Appending `Dict("txt" => "...")` to a text project used to insert nothing and report
zero, because the item had no `"text"` key and the loop skipped it -- a typo in a key name
produced a silent no-op and a count the caller had to think to check. There is no key to
misspell now, and nothing is skipped.

What the call does depends on the kind of project:

- A dense project with a `SearchGraph`, and a quantized or sketched project of any index,
  **stage** the items: the vectors and the records are written and durable, and the items are
  searchable after [`index!`](@ref index!(::EmbeddedEngine)).
- An exact dense project of `Float32` vectors and a sparse project index each item here, and
  write it.
- A text project **holds the items in memory**: their texts and their records. `index!`
  indexes them and writes the records and the block of the index in one batch (CHANGELOG.md §5.18).
  Until then [`fetch_items`](@ref) and [`exists`](@ref) find them in this handle, a search does
  not return them, and a process that stops loses them. The project never keeps the text.

A dense project writes the vectors of each batch to its `MMapMatrixDatabase` file. An exact
dense project of `Float32` vectors rebuilds its index from that file when the project is opened
(issue #3).

# Performance: batch size matters a lot for a `SearchGraph` (dense) project

Every call here does *one* `SimilaritySearch.append_items!` call into the project's
`MMapMatrixDatabase` for its whole batch of staged vectors, followed by *one*
`SimilaritySearch.flush` of it (durability is opt-in on that type now -- see its docstring's
"Durability" section -- and staying durable right away, as documented above, is this
function's job to arrange, not the database's). So the number of calls to *this* function a
caller makes (not the total vector count) is what drives wall-clock time, exactly as before:
confirmed empirically, 200,000 128-dim vectors written as one project's
dense store: one 200,000-item call (1 fsync) took ~0.10s; the same total split into calls
of 1,000 items (200 fsyncs) took ~0.14s; split into calls of 100 items (2,000 fsyncs) took
~0.31s; split into calls of 10 items (20,000 fsyncs) took ~2.1s. Calling this function once
per single item (the worst case, one fsync per item) is dramatically worse still --
measured independently at roughly 1000x slower than an all-at-once call for the same total
count. Prefer fewer, larger calls to this function over many small ones whenever a caller
controls the batching.
"""
function append_items!(handle::EmbeddedEngine, items::AbstractVector{<:Schema.AbstractItem})
    _check_open(handle)
    handle.wrote[] = true
    engine = handle.engine
    project = handle.project
    is_text = IndexEngine.payload_kind(engine) === :text
    # A graph project and a quantized project of any backend stage the vectors in the
    # dense-vector file, and `index!` indexes them. An exact project of `Float32` vectors indexes
    # them here, and it writes them to the same file, from which its index is rebuilt (issue #3).
    writes_vectors = IndexEngine.payload_kind(engine) === :dense
    writes_vectors && _check_dense_dimensions(handle, items)
    staged_vectors = Vector{Float32}[]
    dense_sp = _current_size(engine) + 1

    # The whole batch is checked before any item is taken: an item of another kind in the middle
    # of a batch leaves no item of the batch behind.
    foreach(item -> _check_item(engine, item), items)
    records = Schema.MetadataRecord[]
    try
        for item in items
            p = Schema.payload(item)
            IndexEngine.add_item!(engine, p)
            writes_vectors && push!(staged_vectors, p)

            _id = Int32(_current_size(engine))
            record = Schema.metadata_record(item, _id)
            # The record of a text item is written with the block that indexes its text.
            push!(is_text ? handle.pending_records : records, record)
        end
    finally
        # When an item fails, the items that the engine took before it are stored whole: their
        # vectors, then their rows (PLAN.md §5.20). The engine has no function that drops them.
        if writes_vectors && !isempty(staged_vectors)
            _write_vectors!(handle, staged_vectors, dense_sp)
            _STOP_AFTER_VECTORS[] && error("append_items!: stopped after the vectors (_STOP_AFTER_VECTORS)")
        end
        # The records of the call in one batch (PLAN.md §5.19): one write of the tree, in place
        # of one write for each record. In a dense project the same batch writes `rows`, the
        # number of committed items: the batch is the commit point of the call (PLAN.md §5.20).
        isempty(records) || Tree.batch(project.dir) do b
            for record in records
                Project.add_metadata!(b, project, record)
            end
            writes_vectors && Persistence.add_field!(b, handle.store, :rows, _current_size(engine))
        end
    end

    # An exact or sparse project indexed the items here (CHANGELOG.md §5.15).
    _report_indexed!(handle)
    return length(items)
end

"""
For the tests of PLAN.md §5.20: when set, `append_items!` of a dense project raises an error after it
wrote the vectors of a call and before the batch of their rows, as a process that stops there.
"""
const _STOP_AFTER_VECTORS = Ref(false)

"""
    _write_vectors!(handle, vectors, dense_sp)

Writes the vectors of the items `dense_sp`, `dense_sp + 1`, … to the file of vectors of a dense
project, and flushes it. The file may hold vectors after the committed items, of a call that
stopped before its rows: `open_project` set the length of the file to the committed items
(`_use_committed_vectors!`), so these vectors are written over them.
"""
function _write_vectors!(handle::EmbeddedEngine, vectors::Vector{Vector{Float32}}, dense_sp::Int)
    if handle.dense_vectors[] === nothing
        # The first row of a new file of a quantized project is the item after the ones
        # already encoded (see `_drop_encoded_vectors!`). Saved before the file exists, so
        # the file never exists without it.
        IndexEngine.isquantized(handle.engine) && Persistence.save_field!(handle.store, :raw_offset, dense_sp - 1)
        mkpath(handle.mapped)
        handle.dense_vectors[] = MMapMatrixDatabase(Persistence.dense_vectors_path(handle.mapped), length(vectors[1]), Float32)
    end
    SimilaritySearch.append_items!(handle.dense_vectors[], vectors)
    # `MMapMatrixDatabase` does not msync or fsync on its own (see its docstring's "Durability"
    # section): the vectors of a call are durable before the batch of their rows.
    SimilaritySearch.flush(handle.dense_vectors[])
    return nothing
end

"""
    discard_pending!(handle::EmbeddedEngine) -> Int

Drops the items of a text project that were appended and are not indexed, and returns how many
they were. They are in memory only (CHANGELOG.md §5.18), so nothing is written. The next item takes
the `_id` after the last indexed one. A caller uses it when an `index!` failed and it does not
want a later `index!` to store those items. Returns 0 for a project of another kind, whose
appended items are stored.
"""
function discard_pending!(handle::EmbeddedEngine)
    _check_open(handle)
    engine = handle.engine
    engine isa IndexEngine.FullTextEngine || return 0
    IndexEngine.write_lock(engine.lock) do
        n = length(handle.pending_records)
        empty!(engine.pending)
        empty!(handle.pending_records)
        n
    end
end

"""
    append_items!(handle::EmbeddedEngine, item::Schema.AbstractItem) -> Int

One item, for a caller that has one. Note the performance warning above: this is the
single-item call, and for a dense project it costs one `fsync` for one vector.
"""
append_items!(handle::EmbeddedEngine, item::Schema.AbstractItem) = append_items!(handle, [item])

"""
    _current_size(engine::IndexEngine.AbstractSearchEngine) -> Int

The count that determines the next item's `_id`, which has to be the *staged* count wherever
staging and indexing are separate: for a `DenseEngine{GraphBackend}`, the number of staged vectors
(`length(database(engine.backend.index))`, i.e. `engine.backend.index.db`'s own count), and for a
`FullTextEngine`, the indexed texts plus the pending ones. Since
[`append_items!`](@ref) only stages on those two, `length(engine.backend.index)` (the
encoded/indexed count) would lag behind and hand out `_id`s already taken.

The fallback method is `length(engine.backend.index)`, which is right for every backend that
indexes on insertion -- the exact dense ones and a sparse project's `InvertedFile` -- because
there the index already reflects the item just added.
"""
_current_size(engine::IndexEngine.DenseEngine{IndexEngine.GraphBackend}) =
    length(SimilaritySearch.database(engine.backend.index)) + _quant_pending(engine)
_current_size(engine::IndexEngine.DenseEngine) = length(engine.backend.index) + _quant_pending(engine)
_quant_pending(engine::IndexEngine.DenseEngine) = IndexEngine.isquantized(engine) ? engine.quant.npending : 0
_current_size(engine::IndexEngine.FullTextEngine) = IndexEngine.indexed_length(engine) + length(engine.pending)
_current_size(engine::IndexEngine.AbstractSearchEngine) = length(engine.backend.index)

"""
    _search_with_filter(engine, project, query, k, predicate; minrecall, candidates)

Top-`k` under a `predicate` over the record of each hit: asks the index for `candidates` hits, keeps the ones
the predicate accepts, stops at `k`.

One pass, not a widening loop. The candidate budget is what the caller pays for and what
the caller therefore names: every candidate costs one read of the tree and one decode (its
record), so a budget that grows itself until `k` is satisfied would let a
selective predicate turn one query into a full scan without anybody asking for it. See
[`search`](@ref) for what to set it to.
"""
function _search_with_filter(engine::IndexEngine.AbstractSearchEngine, project::Project.ProjectManager, query, k::Int, predicate; minrecall, candidates::Int)
    raw = IndexEngine.search_live(engine, query, max(candidates, k); bs_override=nothing, minrecall, policy=nothing)
    return _filter_hits(project, raw, k, predicate)
end

"""
    _filter_hits(project, raw, k, predicate) -> (id=..., dist=..., deleted=..., distance_evaluations=..., candidates=...)

The first `k` hits of `raw`, in the order of `raw`, whose record satisfies
`predicate`. A deleted hit never satisfies it. `candidates` is the length of `raw`. Shared by
[`search`](@ref) and [`ftsearch`](@ref).
"""
function _filter_hits(project::Project.ProjectManager, raw, k::Int, predicate)
    ids = Int32[]
    dists = Float32[]
    for (_id, dist, deleted) in zip(raw.id, raw.dist, raw.deleted)
        # A deleted id has no record that a caller can see, so it never satisfies a predicate.
        deleted && continue
        record = get_metadata(project, _id)
        record === nothing && continue
        predicate(record) || continue
        push!(ids, _id)
        push!(dists, dist)
        length(ids) == k && break
    end
    return (id=ids, dist=dists, deleted=falses(length(ids)), distance_evaluations=raw.distance_evaluations,
            candidates=length(raw.id))
end

"""
    _record_stats!(stats, res_knn) -> Nothing

Writes the cost of one search into `stats` (see [`SearchStats`](@ref)), if a `SearchStats` was
given. Without a filter, the number of candidates is the number of results.
"""
function _record_stats!(stats::Union{Nothing,SearchStats}, res_knn)
    stats === nothing && return nothing
    stats.distance_evaluations = res_knn.distance_evaluations
    stats.candidates = hasproperty(res_knn, :candidates) ? res_knn.candidates : length(res_knn.id)
    return nothing
end

function _hydrate_results(project::Project.ProjectManager, res_knn)
    results = SearchResult[]
    for (_id, dist, deleted) in zip(res_knn.id, res_knn.dist, res_knn.deleted)
        if deleted
            # Metadata for a soft-deleted _id is not accessible through search, so there is no
            # doc_id to report -- `nothing`, rather than the internal id stringified into the
            # external id's field, which is what the named-tuple version did and which a caller
            # had no way to tell apart from a real doc_id that happened to look like a number.
            push!(results, SearchResult(Int32(_id), nothing, Float32(dist), true))
            continue
        end
        record = get_metadata(project, _id)
        push!(results, SearchResult(Int32(_id), record === nothing ? nothing : record.doc_id,
                                    Float32(dist), false))
    end
    return results
end

"""
    _resolve_records(handle, raw_id) -> Vector{Schema.MetadataRecord}

The records `raw_id` names, whether it is an internal `_id` or a `doc_id` of the caller.

The numeric reading is tried first: it is a direct key lookup, and it names one record. A
`doc_id` that looks like a number therefore resolves as an `_id` when a record has that `_id`.
[`fetch_items`](@ref) and [`exists`](@ref) share this function, so that they have one
precedence.

Everything else is a `doc_id` lookup through `Project.find_all_by_doc_id`, which returns every
record with that `doc_id`: zero, one or several, because a `doc_id` does not have to be unique.

The items of a text project that were appended and are not indexed yet have their records in
the handle (CHANGELOG.md §5.18), and they are found there, by `_id` and by `doc_id`.
"""
function _resolve_records(handle::EmbeddedEngine, raw_id)
    project = handle.project
    pending = handle.pending_records
    id_str = string(raw_id)
    maybe_int = tryparse(Int, id_str)
    if maybe_int !== nothing
        record = get_metadata(project, maybe_int)
        record === nothing || return [record]
        i = findfirst(r -> r._id == maybe_int, pending)
        i === nothing || return [pending[i]]
    end
    records = find_all_by_doc_id(project, id_str)
    isempty(pending) || append!(records, (r for r in pending if r.doc_id == id_str))
    return records
end

"""
    _search_query(engine, vector) -> Vector{Float32} | SparseVector{Float32,Int32}

`vector` in the form this project's backend searches with.

A dense project's index evaluates a distance against a contiguous vector; a sparse project's
`InvertedFile` walks the query's nonzero positions to pick posting lists, and reads its
`nzind`/`nzval` directly. So the conversion is the project's, not the caller's -- and the sparse
case cannot fall back on the dense one: `convert(Vector{Float32}, sparse_query)` type-checks,
densifies, and then dies inside `select_posting_lists` on a `Float32` used as an index.

A dense vector handed to a sparse project is rejected rather than sparsified. It would usually
be a mistake worth naming (a project's items are `SparseItem`s, so its queries are sparse too),
and sparsifying silently would turn a dimension mismatch into posting lists selected from
whatever the values happened to be.

A dense project compares the length of `vector` with the length of its indexed vectors (see
`IndexEngine.dense_dimension`), and raises `WrongDimension` when they differ. Without this
check, the distance raises `DimensionMismatch` of Julia, which is not an `EngineError`, and the
server answers `500`. An index without vectors has no dimension, and a query of any length
finds nothing in it.
"""
function _search_query(engine::IndexEngine.AbstractSearchEngine, vector)
    kind = IndexEngine.payload_kind(engine)
    if kind === :dense && IndexEngine.isquantized(engine)
        q = engine.quant
        q.encoder === nothing && q.spec isa Sketched && q.npending > 0 && not_trained(
            "this sketched project holds $(q.npending) staged vector(s) and no encoder: the encoder is fitted at an ",
            "index! with more than 64 staged vectors, and until then the project has nothing to search")
        return IndexEngine.prepare_query(engine, convert(Vector{Float32}, vector))
    end
    if kind === :dense
        dim = IndexEngine.dense_dimension(engine)
        dim === nothing || length(vector) == dim ||
            wrong_dimension(dim, length(vector), "query dimension $(length(vector)) does not match the project's $dim")
        return convert(Vector{Float32}, vector)
    end
    kind === :sparse || payload_mismatch("search(handle, vector) needs a dense or sparse project; this one holds $kind")
    vector isa AbstractSparseVector ||
        payload_mismatch("a sparse project searches with a SparseVector{Float32,Int32}, not a $(typeof(vector)); " *
              "build one with `sparsevec(indices, values, dimension)` over the same dimension the " *
              "project was created with ($(engine.backend.dimension))")
    length(vector) == engine.backend.dimension ||
        wrong_dimension(engine.backend.dimension, length(vector),
              "query dimension $(length(vector)) does not match the project's $(engine.backend.dimension)")
    convert(SparseVector{Float32,Int32}, vector)
end

"""
    search(handle::EmbeddedEngine, vector, k::Int=10; filter=nothing, minrecall=nothing, candidates=2k,
           stats=nothing) -> Vector{SearchResult}

Dense vector search, hydrated with each hit's original id (mirrors `Server.handle_search`
minus the HTTP/telemetry/pagination machinery). `filter`, if given, is a
`record::Schema.MetadataRecord -> Bool` function, called on the record of each candidate: for
example `record -> "lang=es" in record.keywords`. The values that a filter needs go in the
`keywords` of the items.

`candidates` is how many hits the index is asked for before filtering, and it matters
whenever `filter` is given: **the search returns fewer than `k` results when fewer than `k`
of those candidates satisfy the predicate**, quietly, because the alternative -- growing the
budget until `k` is met -- turns a selective predicate into a full scan of the collection at
one read of the tree per item. The default of `2k` suits a predicate that most items pass (a
language, a type, a recent date). Match it to how selective yours is: a predicate that
roughly one item in `n` satisfies needs about `n * k` candidates to fill a page of `k`, so
`search(h, q, 10; filter=f, candidates=8192)` is the shape of a query filtering on something
rare, and the cost of that is ~8k candidate reads. Without `filter`, `candidates` is unused.

Without `filter`, this is a plain top-`k` search: soft-deleted candidates are not hidden
or backfilled -- they're returned with `deleted=true` and no hydrated metadata (see
[`IndexEngine.search_live`](@ref)), so `doc_id` is `nothing` for them.
Getting `k` *live* results back is a paging concern for a layer above this one (e.g. a
server walking successive windows via a cursor), not something this function does itself.

`minrecall`, for a `DenseEngine{GraphBackend}`, searches at (approximately) that target recall
using a calibrated `BeamSearch` from `engine.backend.opt_beamsearch` instead of its current
default (see [`IndexEngine.search_live`](@ref)) -- if that table is still empty, this
triggers a one-off `calibrate!` over `IndexEngine.DEFAULT_MINRECALL_LEVELS` and persists
the resulting `opt_beamsearch` so that calibration isn't silently repeated on every future
search. Ignored for any other engine kind.

Returns a `Vector{`[`SearchResult`](@ref)`}` -- `_id` is the internal id, `doc_id` the
caller's own, and note that those two field names sit the opposite way round from the named
tuple this replaced.

`stats`, if given a [`SearchStats`](@ref), receives this call's distance-evaluation count --
the only way to get it, since the context that counted them goes back to the engine's pool
when the call returns.

To search the items that have one value of a key, create a [`PartitionFollower`](@ref) and
search `open_follower(handle, "name=value")`.

A project with [`Sketched`](@ref) storage (CHANGELOG.md §5.14) answers with the distance between
sketches, which orders the results and is not the distance of the project. With `rerank > 0`,
it asks the sketches for `rerank * k` candidates and scores them again with its own distance
and its `Float32` vectors, so the results have the distance of the project. Before its encoder
exists, a sketched project raises `NotTrained`.
"""
function search(handle::EmbeddedEngine, vector, k::Int=10; filter=nothing, minrecall=nothing, candidates::Int=2k,
                stats::Union{Nothing,SearchStats}=nothing)
    _check_open(handle)
    query = _search_query(handle.engine, vector)
    needs_save = minrecall !== nothing && handle.engine isa IndexEngine.DenseEngine{IndexEngine.GraphBackend} && isempty(handle.engine.backend.opt_beamsearch)
    # A sketched project with a second evaluation asks the sketches for `rerank * k`
    # candidates, and scores them again with its own distance (CHANGELOG.md §5.14).
    r = _rerank_factor(handle.engine)
    kk = r == 0 ? k : r * k
    res_knn = filter === nothing ?
        IndexEngine.search_live(handle.engine, query, kk; bs_override=nothing, minrecall, policy=nothing) :
        _search_with_filter(handle.engine, handle.project, query, kk, filter; minrecall, candidates=max(candidates, kk))
    r == 0 || (res_knn = _rerank(handle, vector, res_knn, k))
    if needs_save
        Persistence.save_field!(handle.store, :opt_beamsearch, handle.engine.backend.opt_beamsearch)
        _save_search_state!(handle)
    end
    _record_stats!(stats, res_knn)
    return _hydrate_results(handle.project, res_knn)
end

"""
    _batch_query_database(engine, queries) -> SimilaritySearch.AbstractDatabase

`queries` in the form this project's index searches a whole batch with: a `MatrixDatabase`
of `Float32` columns for a dense project, a `VectorDatabase` of `SparseVector{Float32,Int32}`
for a sparse one.

Each query goes through [`_search_query`](@ref) first, so a batch rejects exactly what a
single query rejects (wrong payload kind, wrong dimension) and says the same thing when it
does -- the batch entry point is not a second, laxer door into the same index.
"""
function _batch_query_database(engine::IndexEngine.AbstractSearchEngine, queries)
    isempty(queries) && invalid_option(:queries, "searchbatch needs at least one query")
    kind = IndexEngine.payload_kind(engine)
    kind === :text &&
        unsupported_operation(:searchbatch, "searchbatch is for dense and sparse projects; a text project answers strings, " *
              "so batch it with `[ftsearch(h, q, k) for q in queries]` (one query at a time)")
    prepared = [_search_query(engine, q) for q in queries]
    if kind === :dense
        dim = length(first(prepared))
        bad = findfirst(q -> length(q) != dim, prepared)
        bad === nothing ||
            wrong_dimension(dim, length(prepared[bad]),
                  "every query in a batch must have the same dimension: query 1 has $dim, query $bad has $(length(prepared[bad]))")
        # The codes of a sketched project are `UInt64` or `UInt8`, not `Float32`.
        M = Matrix{eltype(first(prepared))}(undef, dim, length(prepared))
        for (j, q) in enumerate(prepared)
            M[:, j] = q
        end
        return MatrixDatabase(M)
    end
    return VectorDatabase(prepared)
end

"""
    searchbatch(handle::EmbeddedEngine, queries, k::Int=10) -> (ids, dists)

`k` nearest neighbours for every query at once: two `(k, length(queries))` matrices, of
`UInt32` internal ids and `Float32` distances, exactly as the library returns them. A column
with fewer than `k` hits is padded with `0` ids and `typemax(Float32)` distances.

This is the raw, unhydrated form -- no `doc_id`, no soft-delete flags, no reads of the tree at
all -- and it exists because that is what the operations built on a batch of queries
(evaluation loops, offline scoring, feeding another index) actually want.
`search(handle, queries, k)` is the hydrated form.

**A whole-dataset operation, in the same family as [`allknn`](@ref)/[`fft`](@ref)**, not a
concurrent search: it takes the project's write lock (full exclusivity, including from other
batch calls and from `index!`) and refuses to run while items are staged but not yet indexed.
See `IndexEngine.searchbatch_live` for why that is not a choice.

Worth it whenever there are many queries: measured 2026-09-10 over 50k dense vectors on 8
threads, 39k queries/s here against 3.6k/s calling [`search`](@ref) one query at a time.

A text project has no batch entry point here -- its queries are strings the library resolves
one at a time -- so call [`ftsearch`](@ref) in a loop.
"""
function searchbatch(handle::EmbeddedEngine, queries, k::Int=10)
    _check_open(handle)
    Q = _batch_query_database(handle.engine, queries)
    r = _rerank_factor(handle.engine)
    r == 0 && return IndexEngine.searchbatch_live(handle.engine, Q, k)
    ids, dists = IndexEngine.searchbatch_live(handle.engine, Q, r * k)
    return _rerank_batch(handle, queries, ids, dists, k)
end

# --- The second evaluation of a sketched project (CHANGELOG.md §5.14) -------------------------

# The number of candidates per result that a sketched project scores again with its own
# distance and its `Float32` vectors, or 0.
_rerank_factor(engine) = IndexEngine.issketched(engine) ? engine.quant.spec.rerank : 0

# The kept vectors of a sketched project with a second evaluation, and the `_id` of their first
# row. `Sketched` refuses `rerank > 0` without `keep_vectors`, so the file exists once an item
# was appended. They are read as `fetch_items` reads them.
function _kept_vectors(handle::EmbeddedEngine)
    raw = handle.dense_vectors[]
    raw === nothing && corrupted_storage("this sketched project keeps its Float32 vectors for the second evaluation, ",
                                         "and their file is missing")
    return raw, Persistence.load_field(handle.store, :raw_offset, 0)
end

# The `k` candidates of `res` nearest to `vector` under the distance of the project, in that
# order and with that distance.
function _rerank(handle::EmbeddedEngine, vector, res, k::Int)
    raw, offset = _kept_vectors(handle)
    dist = handle.engine.quant.distance
    q = convert(Vector{Float32}, vector)
    n = length(res.id)
    d = Float32[SimilaritySearch.evaluate(dist, q, raw[Int(res.id[i]) - offset]) for i in 1:n]
    order = sortperm(d)[1:min(k, n)]
    out = (id=res.id[order], dist=d[order], deleted=res.deleted[order], distance_evaluations=res.distance_evaluations + n)
    return hasproperty(res, :candidates) ? merge(out, (candidates=res.candidates,)) : out
end

# `_rerank` for the matrices of `searchbatch`: each column keeps its `k` nearest candidates,
# padded with `0` ids and `typemax(Float32)` distances.
function _rerank_batch(handle::EmbeddedEngine, queries, ids::AbstractMatrix, dists::AbstractMatrix, k::Int)
    raw, offset = _kept_vectors(handle)
    dist = handle.engine.quant.distance
    m = size(ids, 2)
    out_ids = zeros(eltype(ids), k, m)
    out_dists = fill(typemax(Float32), k, m)
    for j in 1:m
        q = convert(Vector{Float32}, queries[j])
        cand = [ids[i, j] for i in axes(ids, 1) if ids[i, j] != 0]
        d = Float32[SimilaritySearch.evaluate(dist, q, raw[Int(c) - offset]) for c in cand]
        order = sortperm(d)
        for (r, o) in enumerate(order[1:min(k, length(order))])
            out_ids[r, j] = cand[o]
            out_dists[r, j] = d[o]
        end
    end
    return out_ids, out_dists
end

"""
    search(handle::EmbeddedEngine, queries::AbstractVector{<:AbstractVector{<:Real}}, k::Int=10) -> Vector{Vector{SearchResult}}

Hydrated batch search: one inner vector of [`SearchResult`](@ref) per query, in the order
`queries` gave, each ordered by ascending distance.

The same results [`search`](@ref) returns for one query, computed for all of them in one
parallel pass ([`searchbatch`](@ref)) and hydrated the same way -- one `doc_id` lookup and one
soft-delete check per hit. It carries `searchbatch`'s constraints with it (write lock, no
staged backlog, dense or sparse only), because it is that call plus hydration.

No `filter` keyword here: filtering is a per-query candidate budget (see [`search`](@ref)'s
`candidates`), and mixing that with a batch whose whole point is one uniform `k` for every
query would make the cost of a call impossible to read off it. Ask for a larger `k` and apply
the predicate yourself, or loop over the single-query [`search`](@ref) when the predicate is
what matters.
"""
function search(handle::EmbeddedEngine, queries::AbstractVector{<:AbstractVector{<:Real}}, k::Int=10)
    _check_open(handle)
    ids, dists = searchbatch(handle, queries, k)
    engine = handle.engine
    out = Vector{Vector{SearchResult}}(undef, size(ids, 2))
    for j in axes(ids, 2)
        hits = SearchResult[]
        for i in axes(ids, 1)
            id = ids[i, j]
            id == 0 && continue
            _id = Int32(id)
            if _id in engine.deleted_ids
                push!(hits, SearchResult(_id, nothing, Float32(dists[i, j]), true))
            else
                record = get_metadata(handle.project, _id)
                push!(hits, SearchResult(_id, record === nothing ? nothing : record.doc_id,
                                         Float32(dists[i, j]), false))
            end
        end
        out[j] = hits
    end
    return out
end

"""
    ftsearch(handle::EmbeddedEngine, text, k::Int=10; policy=QueryPolicy(), filter=nothing, candidates=2k,
             stats=nothing) -> Vector{SearchResult}
    ftsearch(handle::EmbeddedEngine, tokens::AbstractVector{<:AbstractString}, k::Int=10; ...)

Text search against a bm25/weighted-inverted-file project (mirrors `Server.handle_ftsearch`).
Same soft-delete marker behavior as [`search`](@ref); `minrecall` is accepted only for
parity with `search` and is a no-op here since no text engine has a `BeamSearch` to
calibrate.

`policy::TextSearch.QueryPolicy` says how to treat the query: whether to correct its
spelling against the project's vocabulary (`correction=:auto` by default, `:off` to search
exactly what was typed, `:always` to bridge every token) and whether to widen it with the
profile's query-expansion network (`expansion`, `expansion_k`). Both are guesses about
intent rather than properties of the index, which is why they travel with the query instead
of being fixed at project creation. The default is inert for a project fitted under the
default `TextConfig()`, whose policy already folds case and diacritics; it starts mattering
for one built on a profile that preserves them. Use [`ftexplain`](@ref) to see what a query
was actually searched as.

`stats` behaves exactly as in [`search`](@ref).

To search the items that have one value of a key, create a [`PartitionFollower`](@ref) and
search `open_follower(handle, "name=value")`: only the items of that partition are evaluated,
and each gets the score the global search gives it.

`filter` and `candidates` work as in [`search`](@ref): `filter` is a `record -> Bool`
predicate, and the search examines the best `candidates` results in order of score and returns
the first `k` that satisfy it. It returns fewer than `k` results when fewer than `k` of those
candidates satisfy it. `stats.candidates` then tells whether a larger budget can find more (see
[`SearchStats`](@ref)). The
predicate reads the record of each candidate it examines, one read of the tree per
candidate. Without `filter`, `candidates` is unused.

A query given as a list of tokens is searched with those tokens, without tokenizing them again.
Each token is a token of the project's vocabulary, as `TextSearch.query_tokens` or
`text_profile(handle).model.voc` gives them. `policy` still applies correction and expansion to
them; pass `QueryPolicy(correction=:off, expansion=false)` to search exactly those tokens. A
caller that selects the tokens of a long text, for example the ones with the highest idf, can
search exactly its selection this way. Tokenizing a token again can change it: a tokenizer that
replaces digits turns `A2` into `A0`.
"""
function ftsearch(handle::EmbeddedEngine, query::Union{AbstractString,AbstractVector{<:AbstractString}}, k::Int=10;
                  minrecall=nothing, policy::QueryPolicy=QueryPolicy(),
                  stats::Union{Nothing,SearchStats}=nothing, filter=nothing, candidates::Int=2k)
    _check_open(handle)
    n = filter === nothing ? k : max(candidates, k)
    raw = IndexEngine.search_live(handle.engine, query, n; bs_override=nothing, minrecall, policy)
    res_knn = filter === nothing ? raw : _filter_hits(handle.project, raw, k, filter)
    _count_oov!(handle, query)
    _record_stats!(stats, res_knn)
    return _hydrate_results(handle.project, res_knn)
end

"""
    _closest_names(names, name::String, n::Int) -> Vector{String}

Up to `n` of `names`, the closest to `name` by edit distance, for the message of an unknown
partition. Ties are broken by name.
"""
function _closest_names(names::AbstractVector{String}, name::String, n::Int)
    scored = sort!([(_edit_distance(lowercase(c), lowercase(name)), c) for c in names])
    String[c for (_, c) in first(scored, n)]
end

"Levenshtein distance between two strings, counted in characters."
function _edit_distance(a::AbstractString, b::AbstractString)
    x, y = collect(a), collect(b)
    prev = collect(0:length(y))
    for i in eachindex(x)
        cur = similar(prev)
        cur[1] = i
        for j in eachindex(y)
            cur[j+1] = min(prev[j+1] + 1, cur[j] + 1, prev[j] + (x[i] == y[j] ? 0 : 1))
        end
        prev = cur
    end
    prev[end]
end

"""
    text_profile(handle::EmbeddedEngine) -> Union{Nothing, TextSearch.TextProfile}

The text model this project searches with: the one handed to [`create_project`](@ref), or the
one its first [`index!`](@ref index!(::EmbeddedEngine)) call fitted from the items appended before it.
`nothing` for a dense project, and for a text project that has not been indexed yet.

Worth reaching for after a `FitFromCorpus`: `save_profile(dir, text_profile(h))` writes the
fitted vocabulary and weights out as a portable profile, so a sibling project can be created
against the same model (`TextDocuments(BaseProfile(load_profile(dir)))`) instead of fitting its own
and ending up with a different vocabulary over the same language.

Written as an explicit extension of `IndexEngine.text_profile` rather than as a bare
`text_profile(handle::EmbeddedEngine) = ...`. The bare form compiles -- `using .IndexEngine`
makes the name available but not yet resolved in this scope, so Julia quietly creates a
*second*, unrelated function shadowing the first -- and that is the hazard, not a convenience:
the two would then be one name with two disjoint method tables, and which one a call site got
would depend on whether it had already touched the imported binding. Extending keeps a single
generic function whose methods cover an engine and a handle alike (the same reasoning as the
`open_project` note in `SimilaritySearchEngine.jl`).
"""
IndexEngine.text_profile(handle::EmbeddedEngine) = (_check_open(handle); IndexEngine.text_profile(handle.engine))

"""
    _count_oov!(handle::EmbeddedEngine, text)

Adds one query to [`OOVCounters`](@ref): its tokens, and how many of them the vocabulary
does not contain as typed. `text` is a query string or a list of tokens; a list is counted
without tokenizing it.

The query is tokenized once more here, with the vocabulary's own `TextConfig`, rather than
read out of the search that just ran: the library resolves and encodes a query inside
`search`, and none of that resolution comes back. Tokenizing a query string costs a few
microseconds against a search that walks posting lists, and the alternative is for this
module to assemble the query pipeline itself again, which is the arrangement
[`IndexEngine.resolve_query`](@ref)'s docstring records as removed.

Counts nothing for a project whose vocabulary has not been fitted, and never raises: a
failure to measure must not fail the search that was measured.
"""
function _count_oov!(handle::EmbeddedEngine, text::Union{AbstractString,AbstractVector{<:AbstractString}})
    voc = IndexEngine.text_vocabulary(handle.engine)
    voc === nothing && return nothing
    counters = handle.oov
    try
        tokens = 0
        oov = 0
        # A list of tokens is counted as it is, the way `ftsearch` searches it.
        for tok in (text isa AbstractString ? TextSearch.tokenize(voc.textconfig, text) : text)
            tokens += 1
            TextSearch.token2id(voc, tok) == 0 && (oov += 1)
        end
        counters.queries += 1
        counters.tokens += tokens
        counters.oov += oov
        counters.unflushed += 1
    catch
        return nothing
    end
    if counters.unflushed >= OOV_FLUSH_EVERY && !handle.read_only
        counters.unflushed = 0
        Persistence.save_field!(handle.store, :oov_counters, counters)
    end
    return nothing
end

"""
    vocabulary_report(handle::EmbeddedEngine; texts=nothing) -> Union{Nothing, Dict{String,Any}}

What the vocabulary of this project covers, and what it does not (CHANGELOG.md §5).

Reports the size of the vocabulary, how many documents it was fitted from, its ten most
frequent tokens, and the counters of [`OOVCounters`](@ref): how many queries were resolved
against it, how many tokens they had, and what fraction of those the vocabulary did not have.

That fraction says whether the vocabulary still covers what is asked. A vocabulary is fitted
once, from the documents appended when `index!` first ran. To fit another one, the caller
creates a project and appends its texts again.

`texts`, a collection of strings, adds the same fraction measured over those texts: each one is
tokenized, and its tokens are looked up in the vocabulary. The project keeps no text (CHANGELOG.md
§5.18), so the caller gives the documents to measure, all of them or a sample. The two
fractions answer different questions. The fraction of the queries says that the words that are
asked for are missing, and a new vocabulary has them only if the documents have them. The
fraction of the texts says that words of the documents are missing from the vocabulary, which
a new vocabulary fitted on them fixes. The report then has `texts_measured`, `texts_tokens`,
`texts_oov_tokens` and `texts_oov_rate`. Reading 12.3 million tokens took 11.6 s (2026-09-14).

Returns `nothing` for a project that does not hold text, and for one whose vocabulary has
not been fitted yet.
"""
function vocabulary_report(handle::EmbeddedEngine; texts=nothing)
    _check_open(handle)
    engine = handle.engine
    IndexEngine.payload_kind(engine) === :text || return nothing
    voc = IndexEngine.text_vocabulary(engine)
    voc === nothing && return nothing

    top_n = min(10, length(voc.token))
    order = top_n == 0 ? Int[] : partialsortperm(voc.ndocs, 1:top_n, rev=true)
    counters = handle.oov

    report = Dict{String,Any}(
        "vocsize" => Int(TextSearch.vocsize(voc)),
        "trainsize" => Int(TextSearch.gettrainsize(voc)),
        "numtokens" => Int(TextSearch.getnumtokens(voc)),
        "avgdoclen" => Float64(TextSearch.avgdoclen(voc)),
        "top_tokens" => [Dict("token" => voc.token[i], "ndocs" => Int(voc.ndocs[i]),
                              "occs" => Int(voc.occs[i])) for i in order],
        "queries" => counters.queries,
        "query_tokens" => counters.tokens,
        "query_oov_tokens" => counters.oov,
        "query_oov_rate" => counters.tokens == 0 ? 0.0 : counters.oov / counters.tokens,
    )
    texts === nothing && return report

    oov = 0
    total = 0
    measured = 0
    for text in texts
        measured += 1
        for tok in TextSearch.tokenize(voc.textconfig, text)
            total += 1
            TextSearch.token2id(voc, tok) == 0 && (oov += 1)
        end
    end
    report["texts_measured"] = measured
    report["texts_tokens"] = total
    report["texts_oov_tokens"] = oov
    report["texts_oov_rate"] = total == 0 ? 0.0 : oov / total
    return report
end

"""
    ftexplain(handle::EmbeddedEngine, text; policy=QueryPolicy()) -> Vector{String}

One human-readable line per query token that [`ftsearch`](@ref) would search as something
other than what was typed -- `"musica appears in only 9 documents, searched as música
instead"` -- and an empty vector when the query is searched verbatim.

A search that silently substitutes what was asked for owes the person a way to see it: this
is the "showing results for ..." half, and `QueryPolicy(correction=:off)` is the "search
instead for ..." half. Resolves the query the same way `ftsearch` does under the same
`policy`, so the two never disagree; it does not run the search itself.

Errors for a project whose text engine has not been trained yet, and for a dense project
(which has no query text to resolve).
"""
function ftexplain(handle::EmbeddedEngine, text::AbstractString; policy::QueryPolicy=QueryPolicy())
    _check_open(handle)
    engine = handle.engine
    IndexEngine.payload_kind(engine) === :text ||
        unsupported_operation(:ftexplain, "ftexplain is only meaningful for a text project (BM25InvertedFile/InvertedFile); this one is $(typeof(engine))")
    return TextSearch.explain(IndexEngine.resolve_query(engine, text, policy).resolution)
end

"""
    delete_item!(handle::EmbeddedEngine, _id::Integer)

Marks `_id` as deleted and saves the field `deleted_ids`. The index is not changed: a search
returns the item with `deleted=true` and without its `doc_id`, and a filter never accepts it.

An item of a text project that was appended and is not indexed yet raises `PendingBacklog`: it
is not saved, and a deleted mark for it would be saved. Call `index!` first.
"""
function delete_item!(handle::EmbeddedEngine, _id::Integer)
    _check_open(handle)
    any(r -> r._id == _id, handle.pending_records) &&
        pending_backlog(:delete_item!, _current_size(handle.engine), IndexEngine.indexed_length(handle.engine),
                        "item $_id was appended and is not indexed yet; call index!(handle) before deleting it")
    handle.wrote[] = true
    IndexEngine.mark_deleted!(handle.engine, _id)
    Persistence.save_field!(handle.store, :deleted_ids, handle.engine.deleted_ids)
    return nothing
end

"""
    fetch_items(handle::EmbeddedEngine, ids) -> Vector{Schema.StoredItem}

Batch retrieval by id -- each element of `ids` may be the internal `_id` or a `doc_id` (see
[`_resolve_records`](@ref)). An id that resolves to nothing is skipped and a `doc_id` shared
by several items brings back all of them, so the result can be shorter *or longer* than
`ids`: it is a flat vector of whatever matched, in the order `ids` gave, ties broken by
ascending `_id`.

Each item has the fields of its record and its `payload`, the vector that was indexed, read
from the engine via [`IndexEngine.stored_payload`](@ref). The `payload` of an item of a text
project is `nothing`: the project keeps the index of the text, and the caller keeps the text
(see [`Schema.StoredItem`](@ref)).
"""
function fetch_items(handle::EmbeddedEngine, ids)
    _check_open(handle)
    project = handle.project
    results = Schema.StoredItem[]
    for raw_id in ids
        for record in _resolve_records(handle, raw_id)
            push!(results, Schema.StoredItem(record, _stored_payload(handle, record._id)))
        end
    end
    return results
end

# The payload `fetch_items` returns. A quantized project returns the vector it kept in its
# dense-vector file, or `nothing`: its index holds codes, not the vectors that were appended.
function _stored_payload(handle::EmbeddedEngine, id::Integer)
    IndexEngine.isquantized(handle.engine) || return IndexEngine.stored_payload(handle.engine, id)
    raw = handle.dense_vectors[]
    raw === nothing && return nothing
    row = id - Persistence.load_field(handle.store, :raw_offset, 0)
    1 <= row <= length(raw) || return nothing
    return Vector{Float32}(raw[row])
end

"""
    exists(handle::EmbeddedEngine, ids) -> Vector{ExistsResult}

For each id in `ids` (internal `_id` or a `doc_id`, see [`_resolve_records`](@ref)), reports
whether a record exists and, if so, whether it's been soft-deleted. One result per *queried
id*, in order, including the ones that were not found -- unlike [`fetch_items`](@ref), which
drops those and returns one entry per matching record.

Since a `doc_id` may be carried by several items, the two flags summarize them: `exists` is
true when at least one record matched, and `deleted` is true only when *every* match is
soft-deleted, i.e. when asking for that id leaves nothing live to retrieve.
"""
function exists(handle::EmbeddedEngine, ids)
    _check_open(handle)
    project = handle.project
    engine = handle.engine
    results = ExistsResult[]
    for raw_id in ids
        records = _resolve_records(handle, raw_id)
        found = !isempty(records)
        deleted = found && all(r -> r._id in engine.deleted_ids, records)
        push!(results, ExistsResult(string(raw_id), found, deleted))
    end
    return results
end

"""
    calibrate!(handle::EmbeddedEngine; levels=IndexEngine.DEFAULT_MINRECALL_LEVELS, numqueries=64,
               ksearch=10, queries=nothing, tradeoff=1.5, transition=(-1, 1), nboot=1000,
               confidence=0.95, rng=Random.default_rng()) -> Vector{CalibrationLevel}

Tunes the project's `BeamSearch` for each recall level in `levels`, and measures the recall
each chosen configuration reaches, with an interval (see `IndexEngine.calibrate!` for the goal,
the query samples and each keyword). Returns one [`CalibrationLevel`](@ref) per level.

For example, over the 724 vectors of 128 dimensions in `test/data/frankenstein.jsonl`, measured
on 2026-11-07 with 64 threads and SimilaritySearch 1.6.11:

```julia
julia> calibrate!(h; levels=[0.9, 0.95], rng=Xoshiro(1))
2-element Vector{CalibrationLevel}:
 CalibrationLevel(minrecall=0.9, recall=0.9323, 95.0% [0.9062, 0.9549], 64 held-out queries, 317.2 evaluations/query)
 CalibrationLevel(minrecall=0.95, recall=0.9687, 95.0% [0.9531, 0.9827], 64 held-out queries, 379.2 evaluations/query)
```

The goal accepts a recall a little below the target when it saves enough cost (see
`IndexEngine.calibrate!`), so a level can end below its target. The construction of the graph is
not deterministic, so the result changes from one build to the next. Over 7 builds of the same
collection, the first level reached a recall from 0.920 to 0.950. The second level reached a
recall from 0.951 to 0.993. None of the 7 builds ended below its target.

The table of configurations, one per level, is persisted at once, so that `search`'s
`minrecall` keyword finds it after a `close_project!` and `open_project`. The measurements are
returned and not persisted.
"""
function calibrate!(handle::EmbeddedEngine; levels=IndexEngine.DEFAULT_MINRECALL_LEVELS, numqueries::Int=64,
                    ksearch::Int=10, queries=nothing, tradeoff::Real=1.5, transition=(-1, 1),
                    nboot::Int=1000, confidence::Real=0.95, rng::AbstractRNG=Random.default_rng())
    _check_open(handle)
    handle.wrote[] = true
    # The queries of a quantized project are evaluated against codes, as in `search`.
    if queries !== nothing && IndexEngine.isquantized(handle.engine)
        queries = [_search_query(handle.engine, q) for q in queries]
    end
    report = IndexEngine.calibrate!(handle.engine; levels, numqueries, ksearch, queries, tradeoff,
                                    transition, nboot, confidence, rng)
    Persistence.save_field!(handle.store, :opt_beamsearch, handle.engine.backend.opt_beamsearch)
    _save_search_state!(handle)
    return report
end

"""
    allknn(handle::EmbeddedEngine; k=10) -> Vector{KnnRow}

Runs `SimilaritySearch.allknn` synchronously against the project's dense index -- no
Job/spool machinery at all, unlike the HTTP API's `POST /api/v1/jobs/allknn` (CHANGELOG.md
§8.5's "runs in-process" framing for the embedded surface). Errors if the project is a text
index or empty (mirrors `cli_handlers.jl`'s `_require_dense`). Returns one [`KnnRow`](@ref)
per item, its `_id` being the item's 1-based position in insertion order (matching
`execute_allknn`'s own output convention), not its `doc_id`.

A row can be shorter than `k`: the library pads unfilled neighbour slots with id `0`, and this
stops at the first one rather than reporting a neighbour that does not exist.
"""
function allknn(handle::EmbeddedEngine; k::Int=10)
    _check_open(handle)
    engine = handle.engine
    IndexEngine.payload_kind(engine) === :dense ||
        unsupported_operation(:allknn, "allknn requires a dense (vector) project; this one indexes $(IndexEngine.payload_kind(engine))")
    length(engine.backend.index) == 0 && empty_project(:allknn, "allknn requires a non-empty dense index")

    ids, dists = IndexEngine.allknn_live(engine, k)
    n = size(ids, 2)
    results = KnnRow[]
    for i in 1:n
        neighbor_ids = Int32[]
        neighbor_dists = Float32[]
        for j in 1:k
            ids[j, i] == 0 && break
            push!(neighbor_ids, Int32(ids[j, i]))
            push!(neighbor_dists, Float32(dists[j, i]))
        end
        push!(results, KnnRow(Int32(i), neighbor_ids, neighbor_dists))
    end
    return results
end

"""
    fft(handle::EmbeddedEngine, k::Integer; start::Int=0, verbose::Bool=false) -> FFTResult

Runs `SimilaritySearch.fft`'s Farthest-First-Traversal synchronously against the
project's dense index -- picks `k` well-separated items (e.g. as diverse candidate
cluster centers), the same "runs in-process, no job queue" framing as [`allknn`](@ref).
Errors if the project is a text index or empty (same guard as `allknn`). Unlike
`allknn`/`closestpairs`/`bichromatic_kclosestpairs`, this is a brute-force sweep over the
raw vectors (`SimilaritySearch.distance`/`database` of the engine's index) rather than a
graph search, so it works the same regardless of how well-tuned (or untuned) the
project's `BeamSearch` is.

Returns an `FFTResult` (an alias of [`CenterSelectionResult`](@ref)) -- every field `SimilaritySearch.fft` itself reports (see its
docstring and `SimilaritySearch.CenterSelection`), with ids as `Int32` to match every other id
this package hands back. `centers` are internal `_id`s (1-based position in the index), not
hydrated with metadata -- look them up yourself (e.g. via [`fetch_items`](@ref)) if you need
it. `assign[i]` is a position in `centers`, so item `i`'s center is `centers[assign[i]]`.
"""
function fft(handle::EmbeddedEngine, k::Integer; start::Int=0, verbose::Bool=false)
    _check_open(handle)
    engine = handle.engine
    IndexEngine.payload_kind(engine) === :dense ||
        unsupported_operation(:fft, "fft requires a dense (vector) project; this one indexes $(IndexEngine.payload_kind(engine))")
    length(engine.backend.index) == 0 && empty_project(:fft, "fft requires a non-empty dense index")
    r = IndexEngine.fft_live(engine, k, start, verbose)
    CenterSelectionResult(Int32.(r.centers), Int32.(r.assign), Float32.(r.assigndist),
                          Float32(r.covering), Float32(r.separation),
                          Int(r.costdists), Int(r.costblocks))
end

"""
    dnet(handle::EmbeddedEngine, k::Integer; verbose::Bool=false) -> CenterSelectionResult

Runs `SimilaritySearch.dnet` (density-based ball partitioning) synchronously against the
project's dense index -- selects representative centers by carving the database into balls of
approximately `length(db) ÷ k` elements. Errors if the project is not a dense index or is empty.

Returns a [`CenterSelectionResult`](@ref).
"""
function dnet(handle::EmbeddedEngine, k::Integer; verbose::Bool=false)
    _check_open(handle)
    engine = handle.engine
    IndexEngine.payload_kind(engine) === :dense ||
        unsupported_operation(:dnet, "dnet requires a dense (vector) project; this one indexes $(IndexEngine.payload_kind(engine))")
    length(engine.backend.index) == 0 && empty_project(:dnet, "dnet requires a non-empty dense index")
    r = IndexEngine.dnet_live(engine, k, verbose)
    CenterSelectionResult(Int32.(r.centers), Int32.(r.assign), Float32.(r.assigndist),
                          Float32(r.covering), Float32(r.separation),
                          Int(r.costdists), Int(r.costblocks))
end

"""
    neardup(handle::EmbeddedEngine, epsilon::Real; verbose::Bool=false, recall::Real=1.0) -> NearDupResult

Runs `SimilaritySearch.neardup` synchronously against the project's dense index --
finds the ``ϵ``-net of non-duplicate objects whose mutual distances are at least `epsilon`.
Objects closer than `epsilon` to an existing center are considered near-duplicates and assigned to it.
Errors if the project is not a dense index or is empty.

`epsilon` is a distance, on the scale of the project's distance function, and it must be zero
or positive. A negative or `NaN` value raises `InvalidOption`. Since SimilaritySearch 1.6, a
value below `1f-5` is raised to `1f-5` (`SimilaritySearch.NEARDUP_NUMERICAL_ZERO`): the distance
between two identical vectors is often not exactly `0f0` after rounding, and `epsilon=0` would
then miss some exact duplicates. So `epsilon=0` finds exact duplicates, including the ones
whose distance rounds to a small positive value.

Returns a [`NearDupResult`](@ref).
"""
function neardup(handle::EmbeddedEngine, epsilon::Real; verbose::Bool=false, recall::Real=1.0)
    _check_open(handle)
    engine = handle.engine
    epsilon >= 0 ||
        invalid_option(:epsilon, "neardup needs epsilon >= 0, a distance on the scale of the project's distance function; got $epsilon")
    IndexEngine.payload_kind(engine) === :dense ||
        unsupported_operation(:neardup, "neardup requires a dense (vector) project; this one indexes $(IndexEngine.payload_kind(engine))")
    length(engine.backend.index) == 0 && empty_project(:neardup, "neardup requires a non-empty dense index")
    r = IndexEngine.neardup_live(engine, Float32(epsilon), verbose, Float32(recall))
    NearDupResult(Int32.(r.centers), Int32.(r.assign), Float32.(r.assigndist),
                  Float32(r.covering), Float32(r.epsilon),
                  Int(r.costdists), Int(r.costblocks))
end

"""
    closestpairs(handle::EmbeddedEngine; k::Int=1, min_k::Int=max(k, 8)) -> Vector{Tuple{Int32,Int32,Float32}}

Runs `SimilaritySearch.closestpairs` synchronously against the project's dense index --
the `k` globally closest pairs among every item currently indexed (approximate if the
index itself is, e.g. an untuned `SearchGraph`), same in-process framing as
[`allknn`](@ref). Errors if the project is a text index or empty (same guard as
`allknn`).

Returns up to `k` `(i, j, dist)` tuples, ascending by distance -- `i`/`j` are internal
`_id`s, not hydrated with metadata.
"""
function closestpairs(handle::EmbeddedEngine; k::Int=1, min_k::Int=max(k, 8))
    _check_open(handle)
    engine = handle.engine
    IndexEngine.payload_kind(engine) === :dense ||
        unsupported_operation(:closestpairs, "closestpairs requires a dense (vector) project; this one indexes $(IndexEngine.payload_kind(engine))")
    length(engine.backend.index) == 0 && empty_project(:closestpairs, "closestpairs requires a non-empty dense index")
    IndexEngine.closestpairs_live(engine, k, min_k)
end

"""
    bichromatic_kclosestpairs(handle::EmbeddedEngine, B; k::Int=1, min_k::Int=max(k, 8)) -> Vector{Tuple{Int32,Int32,Float32}}

Runs `SimilaritySearch.bichromatic_kclosestpairs` synchronously between the project's own
dense index (playing the role of `idxA`, already indexed) and `B` -- a second, separate
collection of vectors (any `SimilaritySearch.AbstractDatabase`, e.g. a plain
`Vector{Vector{Float32}}` or `MatrixDatabase`) that is *not* itself indexed by this
project, or by anything else -- e.g. the same LSI space's vectors for a different half of
a corpus than the one this project indexes. Errors if the project is a text index or
empty (same guard as `allknn`).

There is deliberately no way to pass two `EmbeddedEngine` projects here: this embedded API
manages one project (one index) at a time, and `B` never needs its own project/persistence
of its own to take part in this -- it's queried directly, in memory, exactly as
`SimilaritySearch.bichromatic_kclosestpairs` itself expects.

Returns up to `k` `(i, j, dist)` tuples, ascending by distance -- `i` is this project's
own internal `_id` (in `idxA`), `j` is `B`'s own position (1-based, in `B`'s own order,
*not* related to any project's `_id` space) -- neither is hydrated with metadata.
"""
function bichromatic_kclosestpairs(handle::EmbeddedEngine, B; k::Int=1, min_k::Int=max(k, 8))
    _check_open(handle)
    engine = handle.engine
    IndexEngine.payload_kind(engine) === :dense ||
        unsupported_operation(:bichromatic_kclosestpairs, "bichromatic_kclosestpairs requires a dense (vector) project; this one indexes $(IndexEngine.payload_kind(engine))")
    length(engine.backend.index) == 0 && empty_project(:bichromatic_kclosestpairs, "bichromatic_kclosestpairs requires a non-empty dense index")
    IndexEngine.bichromatic_kclosestpairs_live(engine, B, k, min_k)
end
