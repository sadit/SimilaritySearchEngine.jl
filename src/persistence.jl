module Persistence

using JSON
using Serialization: serialize, deserialize
import RocksDB.RocksFS
using SimilaritySearch
using TextSearch
using SparseArrays: SparseArrays, AbstractSparseVector
using ..Schema
using ..Tree
import ..IndexEngine
using ..Errors

export EngineStore, open_engine_store, save_field!, load_field, has_field, delete_field!, save_fields!, add_field!
export AdjacencyStore, open_adjacency_store, save_neighbors!, load_neighbors
export DENSE_VECTORS_FILENAME, dense_vectors_path, open_dense_vectors, load_dense_vector_blocks
export DENSE_CODES_FILENAME, DENSE_CODE_RANGES_FILENAME, dense_codes_path, dense_code_ranges_path, open_dense_codes
export InvertedFileObjectStore, open_invertedfile_object_store, append_objects!, load_object_blocks
export InvertedIndexStore, open_inverted_index_store, has_inverted_index,
       write_invfile_block!, load_invfile_docvecs, docvec_nnz, DocVec, WeightedDocVec, BagDocVec
export LazyPostings, trim_postings_cache!, invalidate_postings!
export assign_new_partitions!, append_partition_postings!
export PartitionStore, PartitionPostings,
       open_partition_store, partition_number, partition_names, partition_counts, assign_partitions!,
       load_partition_membership, trim_partition_cache!

# Every store of this module is a directory under the directory of a project or of a follower
# (PLAN.md §5.19). `Tree` has the calls that read and write the files. A store has no `close`:
# the tree is closed by whoever opened it.

# A value of any Julia type, as the bytes of the `Serialization` library. The fields of a
# project and the blocks of a sparse project are written this way. The manual of Julia does not
# promise that a later version of Julia reads them.
function _serialized(value)
    io = IOBuffer()
    serialize(io, value)
    return take!(io)
end

_deserialized(bytes::Vector{UInt8}) = deserialize(IOBuffer(bytes))

_encode_ids(ids::AbstractVector{<:Integer}) = Vector{UInt8}(reinterpret(UInt8, Vector{UInt32}(ids)))
_decode_ids(bytes::Vector{UInt8}) = Vector{UInt32}(reinterpret(UInt32, bytes))

# ---------------------------------------------------------
# The saved fields of a project or of a follower: `fields/<name>.jls`
# ---------------------------------------------------------

"""
    EngineStore

The saved fields of a project or of a follower: one file `fields/<name>.jls` for each field, such
as the spec, the profile, the deleted ids and the generation. A change of one field writes one
file, and the index is not a field: it has its own directories.
"""
struct EngineStore
    dir::Tree.Dir
end

# The file of a field: its name and `.jls`, the extension of a value of the `Serialization` library.
_field_file(field::Symbol) = string(field, ".jls")

"""
    open_engine_store(dir::Tree.Dir) -> EngineStore

The fields of the project or of the follower in `dir`.
"""
open_engine_store(dir::Tree.Dir) = EngineStore(Tree.child(dir, "fields"))

"""
    save_field!(store::EngineStore, field::Symbol, value)

Writes `value` as the field `field`. The other fields are not touched.
"""
save_field!(store::EngineStore, field::Symbol, value) = Tree.write_file(store.dir, _field_file(field), _serialized(value))

"""
    add_field!(batch, store::EngineStore, field::Symbol, value)

The write of [`save_field!`](@ref), added to `batch` instead of written.
"""
add_field!(b::RocksFS.Batch, store::EngineStore, field::Symbol, value) =
    Tree.write!(b, store.dir, _field_file(field), _serialized(value))

"""
    load_field(store::EngineStore, field::Symbol, default)

The value last saved as `field`, or `default` when the field was never saved.
"""
function load_field(store::EngineStore, field::Symbol, default)
    raw = Tree.read_file(store.dir, _field_file(field))
    return raw === nothing ? default : _deserialized(raw)
end

"""
    delete_field!(store::EngineStore, field::Symbol)

Removes the value saved under `field`. Does nothing when there is none.
"""
delete_field!(store::EngineStore, field::Symbol) = Tree.remove_file(store.dir, _field_file(field))

"""
    has_field(store::EngineStore, field::Symbol) -> Bool
"""
has_field(store::EngineStore, field::Symbol) = Tree.has_file(store.dir, _field_file(field))

"""
    save_fields!(store::EngineStore, fields::NamedTuple)

Writes every `field => value` pair of `fields` in one batch: all of them are written, or none.
It is used for the first save of a project and for a change of several fields at once.
"""
function save_fields!(store::EngineStore, fields::NamedTuple)
    Tree.batch(store.dir) do b
        for (k, v) in pairs(fields)
            add_field!(b, store, k, v)
        end
    end
    return nothing
end

# ---------------------------------------------------------
# The links of a graph: `adjacency/<_id>.u32`
# ---------------------------------------------------------

"""
    AdjacencyStore

The direct neighbors of each item of a `SearchGraph`: one file `adjacency/<_id>.u32` for each
item, with the ids as `UInt32` (see `IndexEngine.direct_neighbors` and
`IndexEngine.build_searchgraph`). An inverted file has no such lists.
"""
struct AdjacencyStore
    dir::Tree.Dir
end

"""
    open_adjacency_store(dir::Tree.Dir) -> AdjacencyStore

The links of the graph of the project in `dir`.
"""
open_adjacency_store(dir::Tree.Dir) = AdjacencyStore(Tree.child(dir, "adjacency"))

"""
    save_neighbors!(store::AdjacencyStore, object_id::Integer, neighbors::Vector{UInt32})

Writes the direct neighbors of `object_id`. The lists of the other items are not touched.
"""
save_neighbors!(store::AdjacencyStore, object_id::Integer, neighbors::Vector{UInt32}) =
    Tree.write_file(store.dir, Tree.number_file(object_id, "u32"), _encode_ids(neighbors))

"""
    add_neighbors!(batch, store::AdjacencyStore, object_id::Integer, neighbors::Vector{UInt32})

The write of [`save_neighbors!`](@ref), added to `batch` instead of written.
"""
add_neighbors!(b::RocksFS.Batch, store::AdjacencyStore, object_id::Integer, neighbors::Vector{UInt32}) =
    Tree.write!(b, store.dir, Tree.number_file(object_id, "u32"), _encode_ids(neighbors))

"""
    load_neighbors(store::AdjacencyStore, object_id::Integer) -> Vector{UInt32}

The direct neighbors saved for `object_id`, or an empty vector when none were saved.
"""
function load_neighbors(store::AdjacencyStore, object_id::Integer)
    raw = Tree.read_file(store.dir, Tree.number_file(object_id, "u32"))
    return raw === nothing ? UInt32[] : _decode_ids(raw)
end

# ---------------------------------------------------------
# The vectors and the codes of a dense project. They are not in the tree: each is a
# `SimilaritySearch.MMapMatrixDatabase` file in the directory of the mapped files of the
# project (`Tree.mapped_dir`). The vectors have a fixed dimension, and reading one from a
# memory-mapped file costs much less than reading a file of the tree. `append_items!` of
# `embedded.jl` flushes the file after each batch (see "Durability" in the docstring of
# `MMapMatrixDatabase`).
# ---------------------------------------------------------

"""
    DENSE_VECTORS_FILENAME

Filename, in the directory of the mapped files of a project (`Tree.mapped_dir`), of the
`SimilaritySearch.MMapMatrixDatabase` file that holds the appended vectors of a dense project.
Every dense project writes it: a graph, an exact index of `Float32` vectors (issue #3), and a
quantized project until its vectors are encoded.
"""
const DENSE_VECTORS_FILENAME = "dense_vectors.mmapdb"

"""
    dense_vectors_path(dir::String) -> String

The on-disk path of a project's dense-vector file (see [`open_dense_vectors`](@ref)).
"""
dense_vectors_path(dir::String) = joinpath(dir, DENSE_VECTORS_FILENAME)

"""
    open_dense_vectors(dir::String; read_only::Bool) -> Union{SimilaritySearch.MMapMatrixDatabase, Nothing}

Reopens this project's dense-vector file if it exists, or `nothing` if it doesn't -- which
is the normal state for a project that has never had a dense item appended yet (the file
is created lazily, on the very first append, since its dimension isn't known before then;
see `embedded.jl`'s `_searchgraph_on_change`), not an error condition.
"""
function open_dense_vectors(dir::String; read_only::Bool)
    path = dense_vectors_path(dir)
    isfile(path) || return nothing
    MMapMatrixDatabase(path; read_only)
end

"""
    DENSE_CODES_FILENAME

Filename of the `SimilaritySearch.MMapMatrixDatabase{UInt8}` file that holds the codes of a
quantized dense project (issue #1), one row per vector.
"""
const DENSE_CODES_FILENAME = "dense_codes.mmapdb"

"""
    DENSE_CODE_RANGES_FILENAME

Filename of the `SimilaritySearch.MMapMatrixDatabase{Float32}` file that holds the `(min, c)`
pair of each vector of a project with a per-vector quantizer (issue #1). A project with a
global quantizer has no such file.
"""
const DENSE_CODE_RANGES_FILENAME = "dense_code_ranges.mmapdb"

dense_codes_path(dir::String) = joinpath(dir, DENSE_CODES_FILENAME)
dense_code_ranges_path(dir::String) = joinpath(dir, DENSE_CODE_RANGES_FILENAME)

"""
    open_dense_codes(dir; read_only) -> (codes, ranges)

Reopens the codes of a quantized project and, for a per-vector quantizer, the file of its
ranges. Each is `nothing` when its file does not exist.
"""
function open_dense_codes(dir::String; read_only::Bool)
    cpath = dense_codes_path(dir)
    rpath = dense_code_ranges_path(dir)
    codes = isfile(cpath) ? MMapMatrixDatabase(cpath; read_only) : nothing
    ranges = isfile(rpath) ? MMapMatrixDatabase(rpath; read_only) : nothing
    return codes, ranges
end

"""
    load_dense_vector_blocks(dense_db) -> Vector

Reads back every vector in `dense_db` (as returned by [`open_dense_vectors`](@ref), or
`nothing`) as a single `(sp=1, ep=n, vectors)` block -- the shape that
`IndexEngine.build_searchgraph` expects from a `vector_blocks` sequence. There is exactly one
block: a memory-mapped file keeps no boundary between the batches that were appended to it.
Returns an empty `Vector` (no blocks at all) for `dense_db === nothing` (nothing ever
appended).

Copies every vector out of the memory-mapped file (`copy(dense_db[i])`, not the raw view
`getindex` normally returns) since these vectors are handed to a fresh, independent, RAM-
backed `VectorDatabase` that must outlive this read and never alias the mapped memory.
"""
function load_dense_vector_blocks(dense_db)
    dense_db === nothing && return []
    n = length(dense_db)
    n == 0 && return []
    return [(sp=1, ep=n, vectors=[copy(dense_db[i]) for i in 1:n])]
end

# ---------------------------------------------------------
# The vectors of a sparse project: `sparse/<first _id of the block>.jls`
# ---------------------------------------------------------

"""
    InvertedFileObjectStore

The vectors of a sparse project (a `SparseEngine`), in the order in which they were indexed
(see `IndexEngine.invertedfile_objects`): one file `sparse/<sp>.jls` for each insertion, named
by the `_id` of its first item. A file is written once.

A sparse project does not save its posting lists. `open_project` reads every block and builds
the index again (`IndexEngine.build_sparseinvertedfile`). So every vector and the whole index
are in memory, and the open takes the time of the indexing. A text project saves its index
instead (see [`InvertedIndexStore`](@ref)).
"""
struct InvertedFileObjectStore
    dir::Tree.Dir
end

"""
    open_invertedfile_object_store(dir::Tree.Dir) -> InvertedFileObjectStore

The blocks of vectors of the sparse project in `dir`.
"""
open_invertedfile_object_store(dir::Tree.Dir) = InvertedFileObjectStore(Tree.child(dir, "sparse"))

"""
    append_objects!(store::InvertedFileObjectStore, sp::Integer, objects::Vector)

Saves `objects`, the vectors of one insertion over the range `sp:ep` (see
`IndexEngine.invertedfile_objects`), as the block `sp`. No earlier block is written again.
"""
function append_objects!(store::InvertedFileObjectStore, sp::Integer, objects::Vector)
    Tree.write_file(store.dir, Tree.number_file(sp, "jls"), _serialized(objects))
    return nothing
end

"""
    load_object_blocks(store::InvertedFileObjectStore) -> Vector{<:Vector}

Every block that [`append_objects!`](@ref) wrote, in ascending order of `sp`. The order comes
from the number in each name, not from the order of the iteration: a block in the wrong place
changes the `_id` of every item after it, without an error.
"""
function load_object_blocks(store::InvertedFileObjectStore)
    blocks = Tuple{Int,Any}[]
    Tree.each_file(store.dir) do name, bytes
        push!(blocks, (Tree.parse_number_file(name, "jls"), _deserialized(bytes)))
    end
    sort!(blocks; by=first)
    [objects for (_, objects) in blocks]
end

# ---------------------------------------------------------
# The index of a text project: `postings/<token>.u32` and `docvecs/<first _id>.dv`
# ---------------------------------------------------------

"""
    DOCVECS_PER_FILE

The largest number of document vectors in one file of `docvecs/` (PLAN.md §5.19). Measured on
2026-12-09 on a text project of 342,668 documents, copied as paths of a tree: with one path for
each document the project took 477 MB and 5.2 s to open, and with files of 1,024 documents it
took 406 MB and 3.4 s.
"""
const DOCVECS_PER_FILE = 1024

"""
    DocVec
    WeightedDocVec

The two shapes a document is stored as, one per text backend: `BM25InvertedFile` keeps integer
term frequencies (`bm25score` recomputes the query-document intersection from them), while the
weighted backend keeps the model's `Float32` weights. Both are named here because this module
writes and reconstructs them, and the first lives several modules deep inside
`SimilaritySearch.jl`.
"""
const DocVec = SimilaritySearch.Special.Sparse.SparseVecView{Vector{Int32},Vector{UInt32}}

"See [`DocVec`](@ref)."
const WeightedDocVec = SparseArrays.SparseVector{Float32,Int32}

"""
    BagDocVec

The third shape, and the reason the stored values carry a tag: a weighted project under a *set*
distance (`Dist.Sets.*`) indexes bags of words rather than weighted vectors, because those
distances read set membership and not weights at all. `TextSearch.jl` picks the encoding from
the distance, so the store has to accept whichever one the project ended up with.
"""
const BagDocVec = Dict{UInt32,Int32}

const _DOCVEC_TAG_FREQ = 0x01
const _DOCVEC_TAG_WEIGHT = 0x02
const _DOCVEC_TAG_BAG = 0x03

"""
    InvertedIndexStore

The saved index of a text project, in two directories of the project:

- `postings/<token>.u32`: the ascending ids of the documents that hold the token, as `UInt32`.
- `docvecs/<first _id>.dv`: the vectors of at most [`DOCVECS_PER_FILE`](@ref) consecutive
  documents, the first with the `_id` of the name. The file holds the number of vectors as a
  `UInt32`, and then, for each one, its length in bytes as a `UInt32` and its bytes (see
  [`_encode_docvec`](@ref)). A file is written once.

They hold the index, and not the texts that were indexed. A project is opened by reading the
document vectors, and a posting list is read when a query needs it (see [`LazyPostings`](@ref)).
"""
struct InvertedIndexStore
    postings::Tree.Dir
    docvecs::Tree.Dir
end

"""
    open_inverted_index_store(dir::Tree.Dir) -> InvertedIndexStore

The saved index of the text project in `dir`.
"""
open_inverted_index_store(dir::Tree.Dir) = InvertedIndexStore(Tree.child(dir, "postings"), Tree.child(dir, "docvecs"))

"""
    _encode_docvec(v) -> Vector{UInt8}
    _decode_docvec(bytes) -> DocVec

A document's term vector as `(n::Int32, nnz::Int32, nzind::Vector{Int32}, nzval::Vector{UInt32})`,
written by hand rather than through a generic serializer.

This is the high-volume, hot path of the whole store -- one value per document, read once per
scored candidate -- which is exactly the case where a generic object-graph format is not worth
its overhead (the same reasoning that keeps the vocabulary in a hand-written format rather
than JLD2).
"""
function _encode_docvec(v::DocVec)
    io = IOBuffer()
    write(io, _DOCVEC_TAG_FREQ)
    write(io, Int32(v.n))
    write(io, Int32(length(v.nzind)))
    write(io, reinterpret(UInt8, Vector{Int32}(v.nzind)))
    write(io, reinterpret(UInt8, Vector{UInt32}(v.nzval)))
    take!(io)
end

function _encode_docvec(v::AbstractSparseVector)
    io = IOBuffer()
    write(io, _DOCVEC_TAG_WEIGHT)
    write(io, Int32(length(v)))
    write(io, Int32(length(SparseArrays.nonzeroinds(v))))
    write(io, reinterpret(UInt8, Vector{Int32}(SparseArrays.nonzeroinds(v))))
    write(io, reinterpret(UInt8, Vector{Float32}(SparseArrays.nonzeros(v))))
    take!(io)
end

function _encode_docvec(v::AbstractDict)
    io = IOBuffer()
    write(io, _DOCVEC_TAG_BAG)
    write(io, Int32(length(v)))
    write(io, reinterpret(UInt8, UInt32[UInt32(k) for k in keys(v)]))
    write(io, reinterpret(UInt8, Int32[Int32(x) for x in values(v)]))
    take!(io)
end

function _decode_docvec(bytes::Vector{UInt8})
    io = IOBuffer(bytes)
    tag = read(io, UInt8)
    if tag == _DOCVEC_TAG_BAG
        nnz = read(io, Int32)
        ids = Vector{UInt32}(undef, nnz)
        read!(io, ids)
        freqs = Vector{Int32}(undef, nnz)
        read!(io, freqs)
        return BagDocVec(zip(ids, freqs))
    end
    n = read(io, Int32)
    nnz = read(io, Int32)
    nzind = Vector{Int32}(undef, nnz)
    read!(io, nzind)
    if tag == _DOCVEC_TAG_FREQ
        nzval = Vector{UInt32}(undef, nnz)
        read!(io, nzval)
        return DocVec(Int(n), nzind, nzval)
    end
    tag == _DOCVEC_TAG_WEIGHT ||
        corrupted_storage("unknown document-vector tag $(repr(tag)) in a file of docvecs/")
    nzval = Vector{Float32}(undef, nnz)
    read!(io, nzval)
    SparseArrays.sparsevec(nzind, nzval, Int(n))
end

"""
    has_inverted_index(store::InvertedIndexStore) -> Bool

Whether a block was ever written to this store. `open_project` asks it to tell a project whose
index is assembled from storage from one that has indexed nothing.
"""
has_inverted_index(store::InvertedIndexStore) = Tree.exists(store.docvecs)

"""
    write_invfile_block!(store::InvertedIndexStore, base::Integer, docvecs, postings::Dict{UInt32,Vector{UInt32}})

Saves one indexed block: the `docvecs` of the documents `base+1 … base+length(docvecs)`, and
the new document ids that each token of `postings` gained, which are global ids in ascending
order.

For each token it reads the list, appends the new ids and writes the list. A block changes
only the lists of the tokens that it holds. The whole block is one batch: a process that stops
in the middle leaves the store at the end of the block before.

Appending is correct because the ids of the documents grow: every id of this block is larger
than every id of a list, so the list stays in ascending order, which the search of
`TextSearch.jl` needs.
"""
function write_invfile_block!(store::InvertedIndexStore, base::Integer, docvecs, postings::Dict{UInt32,Vector{UInt32}})
    Tree.batch(store.docvecs) do b
        _add_invfile_block!(b, store, base, docvecs, postings)
    end
    return nothing
end

"""
    _add_invfile_block!(batch, store::InvertedIndexStore, base, docvecs, postings)

The writes of [`write_invfile_block!`](@ref), added to `batch` instead of written.
"""
function _add_invfile_block!(b::RocksFS.Batch, store::InvertedIndexStore, base::Integer, docvecs,
                             postings::Dict{UInt32,Vector{UInt32}})
    vecs = docvecs isa AbstractVector ? docvecs : collect(docvecs)
    n = length(vecs)
    for sp in 1:DOCVECS_PER_FILE:n
        ep = min(sp + DOCVECS_PER_FILE - 1, n)
        io = IOBuffer()
        write(io, UInt32(ep - sp + 1))
        for i in sp:ep
            bytes = _encode_docvec(vecs[i])
            write(io, UInt32(length(bytes)))
            write(io, bytes)
        end
        Tree.write!(b, store.docvecs, Tree.number_file(base + sp, "dv"), take!(io))
    end
    for (token, newids) in postings
        name = Tree.number_file(token, "u32")
        raw = Tree.read_file(store.postings, name)
        merged = raw === nothing ? Vector{UInt32}(newids) : vcat(_decode_ids(raw), UInt32.(newids))
        Tree.write!(b, store.postings, name, _encode_ids(merged))
    end
    return b
end

"""
    docvec_nnz(v) -> Int

How many terms a stored document vector holds, whichever of the three shapes it is -- what the
weighted backend keeps in its `sizes` array, recomputed at assembly instead of stored twice.
"""
docvec_nnz(v::AbstractDict) = length(v)
docvec_nnz(v::AbstractSparseVector) = length(SparseArrays.nonzeroinds(v))
docvec_nnz(v) = length(v.nzind)

"""
    load_invfile_docvecs(store::InvertedIndexStore) -> Vector{DocVec}

Every saved document vector, in the order of the document ids.

The vectors stay in memory, and the posting lists do not. `TextSearch.jl` scores a candidate
by reading its vector (`bm25score(..., idx.db[docID])` in `onmatch!`), and every document that
holds a token of the query is a candidate. So a query with a frequent token would read one
vector from storage for each document of the collection. Measured on 2026-09-11 on 265,000
paragraphs of Project Gutenberg, with the storage of that date: one query took 66.8 ms with
the vectors in memory, and 1,771.9 ms with the vectors read when needed. The posting lists are
read once for each term of a query, and they cost 1.8 % (see [`LazyPostings`](@ref)).

The files are read in the order of their names. A file that does not start at the document
after the last one of the file before raises `CorruptedStorage`: a vector under the wrong id
would change every score without an error.
"""
function load_invfile_docvecs(store::InvertedIndexStore)
    out = Ref{Any}(nothing)
    next = Ref(1)
    Tree.each_file(store.docvecs) do name, bytes
        first_id = Tree.parse_number_file(name, "dv")
        first_id == next[] || corrupted_storage("the file docvecs/", name, " starts at document ", first_id,
            ", and the files before it end at document ", next[] - 1)
        decoded = _decode_docvec_file(bytes)
        # The element type follows the tag of the first value: the store says what it holds, so
        # a project is not assembled with the vectors of another backend.
        out[] === nothing ? (out[] = decoded) : append!(out[], decoded)
        next[] += length(decoded)
    end
    return out[] === nothing ? DocVec[] : out[]
end

# The vectors of one file of `docvecs/`.
function _decode_docvec_file(bytes::Vector{UInt8})
    io = IOBuffer(bytes)
    n = Int(read(io, UInt32))
    n >= 1 || corrupted_storage("a file of docvecs/ holds no document vector")
    first = _decode_docvec(read(io, read(io, UInt32)))
    out = Vector{typeof(first)}(undef, n)
    out[1] = first
    for i in 2:n
        out[i] = _decode_docvec(read(io, read(io, UInt32)))
    end
    return out
end

# ---------------------------------------------------------
# The partitions of a partition follower (CHANGELOG.md §5.9, §5.11)
# ---------------------------------------------------------

"""
    PartitionStore

The partitions of one partition follower (CHANGELOG.md §5.9, §5.11): its three directories, the
partition table held in memory, and one cache of decoded partition lists for every
[`PartitionPostings`](@ref) built from it. A partition is the set of items of the leader that
have a given key. The directories are under the directory of the follower:

- `table/<name>.part`: one file for each partition, named by its escaped name
  (`Tree.escape_name`) and the extension `.part`. It holds the number of the partition (`UInt32`), the number of items
  appended to it (`Int64`), and the name as it is. Numbers start at 1, are assigned in the
  order in which the names first appear, and are never reused.
- `members/<_id>.u32`: the numbers of the partitions of an item. An item without a key has no
  file.
- `postings/<partition>/<token>.u32`: the ascending ids of the documents of the partition that
  hold the token, for a text leader, as `UInt32`. A dense leader has no such files: its
  partitions are scanned.

`field` is a label of the key source of the follower. `names[i]` is the name of partition
`i`, `numbers` maps a name back to it, and `counts[i]` is the number of items appended to
partition `i`, deleted ones included. `lk` guards the table and the cache: an append updates
the table while searches read it.

The cache follows the rule of [`LazyPostings`](@ref): a read never evicts, and
[`trim_partition_cache!`](@ref) runs only after a query has resolved.
"""
mutable struct PartitionStore
    table::Tree.Dir
    members::Tree.Dir
    postings::Tree.Dir
    field::String
    numbers::Dict{String,UInt32}
    names::Vector{String}
    counts::Vector{Int}
    cache::Dict{UInt64,Vector{UInt32}}
    uses::Dict{UInt64,Int}
    lk::Threads.ReentrantLock
    maxlists::Int
    baselists::Int
end

_encode_table_row(number::UInt32, count::Integer, name::AbstractString) =
    vcat(Vector{UInt8}(reinterpret(UInt8, [number])), Vector{UInt8}(reinterpret(UInt8, [Int64(count)])),
         Vector{UInt8}(codeunits(String(name))))

# The cache key of a partition list: the partition number in the high half, the token in the
# low one. Both are `UInt32`, so the pair is one integer and the cache is one flat `Dict`.
_partition_cache_key(number::Integer, token::Integer) = (UInt64(number) << 32) | UInt64(UInt32(token))

# The directory of the lists of one partition, and the name of the list of a token in it.
_partition_postings_dir(store::PartitionStore, number::Integer) = Tree.child(store.postings, Tree.number_name(number))

"""
    open_partition_store(dir::Tree.Dir, field::String, maxlists::Integer, baselists::Integer) -> PartitionStore

The partitions of the follower in `dir`, with the label `field`. Reads the partition table into
memory. `maxlists` and `baselists` bound the cache of partition lists, as for
[`LazyPostings`](@ref).
"""
function open_partition_store(dir::Tree.Dir, field::String, maxlists::Integer, baselists::Integer)
    baselists <= maxlists ||
        invalid_option(:postings_cache_base, "the posting cache's base size ($baselists) cannot exceed its maximum ($maxlists)")
    table = Tree.child(dir, "table")
    rows = Tuple{UInt32,String,Int}[]
    Tree.each_file(table) do _, v
        length(v) >= 12 ||
            corrupted_storage("a file of table/ of a partition follower holds $(length(v)) bytes; it holds at least 12")
        number = reinterpret(UInt32, v[1:4])[1]
        count = Int(reinterpret(Int64, v[5:12])[1])
        push!(rows, (number, String(v[13:end]), count))
    end
    sort!(rows)
    all(i -> rows[i][1] == i, eachindex(rows)) ||
        corrupted_storage("the partition numbers in table/ of a partition follower are not 1 to $(length(rows))")
    names = String[r[2] for r in rows]
    PartitionStore(table, Tree.child(dir, "members"), Tree.child(dir, "postings"),
                   field, Dict{String,UInt32}(n => UInt32(i) for (i, n) in enumerate(names)), names,
                   Int[r[3] for r in rows], Dict{UInt64,Vector{UInt32}}(), Dict{UInt64,Int}(),
                   Threads.ReentrantLock(), Int(maxlists), Int(baselists))
end

"""
    partition_number(store::PartitionStore, name::AbstractString) -> Union{Nothing,UInt32}

The number of partition `name`, or `nothing` when the table does not hold it.
"""
partition_number(store::PartitionStore, name::AbstractString) =
    lock(() -> get(store.numbers, String(name), nothing), store.lk)

"The partition names, in number order. A copy: the table can grow while the caller reads it."
partition_names(store::PartitionStore) = lock(() -> copy(store.names), store.lk)

"The number of items appended to each partition, in number order. A copy, as for [`partition_names`](@ref)."
partition_counts(store::PartitionStore) = lock(() -> copy(store.counts), store.lk)

"""
    assign_partitions!(store::PartitionStore, first_id::Integer, values::AbstractVector) -> Vector{Vector{UInt32}}

Records the partitions of the items `first_id`, `first_id + 1`, ...: `values[i]` holds the
partition names of item `first_id + i - 1`, possibly none. Adds the names the table does not
hold yet, writes the files of `members/` and the counts in one batch, and returns the partition
numbers of each item.

The table in memory changes only after the batch is written, so a failed write leaves the
store as it was.
"""
function assign_partitions!(store::PartitionStore, first_id::Integer, values::AbstractVector)
    lock(store.lk) do
        newnames = String[]
        provisional = Dict{String,UInt32}()
        delta = Dict{UInt32,Int}()
        numbers_of = Vector{Vector{UInt32}}(undef, length(values))
        Tree.batch(store.table) do b
            for (i, names) in enumerate(values)
                nums = UInt32[]
                for name in names
                    num = get(store.numbers, name, get(provisional, name, UInt32(0)))
                    if num == 0
                        push!(newnames, name)
                        num = UInt32(length(store.names) + length(newnames))
                        provisional[name] = num
                    end
                    delta[num] = get(delta, num, 0) + 1
                    push!(nums, num)
                end
                numbers_of[i] = nums
                isempty(nums) || Tree.write!(b, store.members, Tree.number_file(first_id + i - 1, "u32"), _encode_ids(nums))
            end
            nold = length(store.names)
            for (num, d) in delta
                name = num <= nold ? store.names[num] : newnames[num - nold]
                count = (num <= nold ? store.counts[num] : 0) + d
                Tree.write!(b, store.table, string(Tree.escape_name(name), ".part"), _encode_table_row(num, count, name))
            end
        end
        append!(store.names, newnames)
        append!(store.counts, zeros(Int, length(newnames)))
        merge!(store.numbers, provisional)
        for (num, d) in delta
            store.counts[num] += d
        end
        numbers_of
    end
end

"""
    _load_members(store::PartitionStore, ids::AbstractUnitRange) -> Vector{Vector{UInt32}}

The partition numbers of each item in `ids`, empty for an item without a key.
"""
function _load_members(store::PartitionStore, ids::AbstractUnitRange)
    map(ids) do id
        raw = Tree.read_file(store.members, Tree.number_file(id, "u32"))
        raw === nothing ? UInt32[] : _decode_ids(raw)
    end
end

"""
    load_partition_membership(store::PartitionStore, maxid::Integer) -> Dict{UInt32,Vector{UInt32}}

The members of each partition among the items `1:maxid`, by partition number, each list
ascending. Reads the files of `members/` once, in the order of their names, which is the order
of the `_id`. Used to rebuild the partitions of a dense leader when the follower is opened.
"""
function load_partition_membership(store::PartitionStore, maxid::Integer)
    out = Dict{UInt32,Vector{UInt32}}()
    Tree.each_file(store.members) do name, v
        id = Tree.parse_number_file(name, "u32")
        id > maxid && return nothing
        for num in _decode_ids(v)
            push!(get!(Vector{UInt32}, out, num), UInt32(id))
        end
    end
    return out
end

"""
    assign_new_partitions!(store::PartitionStore, first_id::Integer, values::AbstractVector) -> Vector{Vector{UInt32}}

[`assign_partitions!`](@ref) for the items that have no file in `members/` yet. An item that has one keeps it, its count is not added again, and its numbers are returned
as they are stored. A partition follower repeats a block after an interruption (CHANGELOG.md §5.11),
and this makes the repetition leave the table and the counts as they were.
"""
function assign_new_partitions!(store::PartitionStore, first_id::Integer, values::AbstractVector)
    stored = _load_members(store, first_id:(first_id + length(values) - 1))
    fresh = [isempty(stored[i]) ? values[i] : String[] for i in eachindex(values)]
    assigned = assign_partitions!(store, first_id, fresh)
    return [isempty(stored[i]) ? assigned[i] : stored[i] for i in eachindex(values)]
end

"""
    append_partition_postings!(store::PartitionStore, lists::Dict{UInt64,Vector{UInt32}}) -> Int

Appends to each partition list the ascending ids in `lists`, keyed by
`_partition_cache_key(number, token)`, in one batch, and drops those lists from the
cache. An id that is not larger than the last id of the stored list is skipped, so appending the
same ids twice leaves the list as it was. Returns the number of ids written.
"""
function append_partition_postings!(store::PartitionStore, lists::Dict{UInt64,Vector{UInt32}})
    total = 0
    Tree.batch(store.postings) do b
        for (ck, ids) in lists
            dir = _partition_postings_dir(store, ck >> 32)
            name = Tree.number_file(ck & 0xffffffff, "u32")
            raw = Tree.read_file(dir, name)
            old = raw === nothing ? UInt32[] : _decode_ids(raw)
            last_id = isempty(old) ? UInt32(0) : old[end]
            fresh = UInt32[id for id in ids if id > last_id]
            isempty(fresh) && continue
            Tree.write!(b, dir, name, _encode_ids(vcat(old, fresh)))
            total += length(fresh)
        end
    end
    lock(store.lk) do
        for ck in keys(lists)
            delete!(store.cache, ck)
            delete!(store.uses, ck)
        end
    end
    return total
end

"""
    PartitionPostings(store::PartitionStore, number::UInt32, vocsize::Int)

The posting lists of partition `number`, as an `AbstractAdjList{UInt32}` that a text index
can be built around in place of its global lists. It reads `postings/<number>/<token>.u32` of the
follower on demand, through the store's cache.

A search over it evaluates only the documents of the partition. Each document gets the score
the global index gives it, because the index built around these lists keeps the global
vocabulary, scorer and document vectors (CHANGELOG.md §5.9).
"""
struct PartitionPostings <: SimilaritySearch.AbstractAdjList{UInt32}
    store::PartitionStore
    number::UInt32
    n::Int
end

function SimilaritySearch.neighbors(a::PartitionPostings, i)
    store = a.store
    ck = _partition_cache_key(a.number, i)
    hit = lock(store.lk) do
        cached = get(store.cache, ck, nothing)
        cached === nothing || (store.uses[ck] = get(store.uses, ck, 0) + 1)
        cached
    end
    hit === nothing || return hit
    raw = Tree.read_file(_partition_postings_dir(store, a.number), Tree.number_file(i, "u32"))
    ids = raw === nothing ? UInt32[] : _decode_ids(raw)
    lock(store.lk) do
        store.cache[ck] = ids
        store.uses[ck] = get(store.uses, ck, 0) + 1
    end
    ids
end

SimilaritySearch.neighbors_length(a::PartitionPostings, i) = length(SimilaritySearch.neighbors(a, i))
Base.eachindex(a::PartitionPostings) = Base.OneTo(a.n)
Base.length(a::PartitionPostings) = a.n

SimilaritySearch.add!(::PartitionPostings, args...) =
    unsupported_operation(:add!, "PartitionPostings is read-only: the lists of a partition are written " *
          "by append_partition_postings!")

"""
    trim_partition_cache!(store::PartitionStore) -> Int

Evicts the least used partition lists down to `store.baselists` when the cache holds more than
`store.maxlists`; returns how many it dropped. Same rule as [`trim_postings_cache!`](@ref).
"""
trim_partition_cache!(store::PartitionStore) =
    lock(() -> _trim_lfu!(store.cache, store.uses, store.maxlists, store.baselists), store.lk)

"""
    _trim_lfu!(cache, uses, maxlists, baselists) -> Int

Evicts the least used entries of `cache` down to `baselists` when it holds more than
`maxlists`, and returns how many it dropped. The caller holds the lock that guards `cache`.
"""
function _trim_lfu!(cache::AbstractDict, uses::AbstractDict, maxlists::Int, baselists::Int)
    length(cache) <= maxlists && return 0
    victims = sort!(collect(keys(cache)); by=t -> get(uses, t, 0))
    ndrop = length(cache) - baselists
    for t in view(victims, 1:ndrop)
        delete!(cache, t)
        delete!(uses, t)
    end
    ndrop
end

"""
    LazyPostings(store::InvertedIndexStore, vocsize::Int, maxlists::Int, baselists::Int, with_block)

The posting lists of a text index, read from the files `postings/<token>.u32` of the project on
demand instead of held in memory, with a bounded cache in front.

This is the extension point `SimilaritySearch.jl` documents: an `AbstractAdjList{UInt32}`
needs only `neighbors`/`neighbors_length`/`eachindex`, so the search code neither knows nor
cares that a list came from disk. Being lazy here is close to free -- a query reads one list
per *term*, not one per candidate -- which is why this half is lazy and the document vectors
are not (see [`load_invfile_docvecs`](@ref)). Measured on 265k Gutenberg paragraphs, 2026-09-11:
66.8 ms per query fully resident against 68.0 ms with these lists on disk, while the resident
lists cost 55.8 MB of the index's 237.5 MB.

# The cache, and why trimming is not part of a read

`cache` holds decoded lists; `uses` counts how often each was asked for. When
`trim_postings_cache!` finds more than `maxlists` entries it evicts the least frequently used
down to `baselists`, so the cost is paid in bulk rather than on the unlucky read that crossed
the threshold, and a hot list is never evicted by a burst of one-off lookups within a single
query.

**Eviction happens only between queries, never inside one.** `trim_postings_cache!` is called
by the engine once a search has fully resolved; a read never evicts. The reason is
correctness under concurrency as much as latency: several searches run against this index at
once (they take a read lock, not an exclusive one), and a list evicted mid-query would be
re-read and re-decoded by whichever of them was still walking it.

Counting *lists* rather than bytes is deliberate too: what the cache is protecting against is
re-reading and re-decoding, and that cost tracks the number of lookups, not their size.

# Writing a block with the records of its documents

`with_block` is `nothing` or a function `(batch, base, n) -> nothing`. `persist_block!` calls it
with the batch that holds a block of `n` documents after document `base`, before the batch is
written. The handle of a text project uses it to add the records of those documents,
so that the block and its records are written together or not at all (CHANGELOG.md §5.18).
"""
mutable struct LazyPostings <: SimilaritySearch.AbstractAdjList{UInt32}
    store::InvertedIndexStore
    n::Int
    cache::Dict{UInt32,Vector{UInt32}}
    uses::Dict{UInt32,Int}
    lk::Threads.ReentrantLock
    maxlists::Int
    baselists::Int
    with_block::Union{Nothing,Function}
end

function LazyPostings(store::InvertedIndexStore, vocsize::Integer, maxlists::Integer, baselists::Integer,
                      with_block::Union{Nothing,Function})
    baselists <= maxlists ||
        invalid_option(:postings_cache_base, "the posting cache's base size ($baselists) cannot exceed its maximum ($maxlists)")
    LazyPostings(store, Int(vocsize), Dict{UInt32,Vector{UInt32}}(), Dict{UInt32,Int}(),
                 Threads.ReentrantLock(), Int(maxlists), Int(baselists), with_block)
end

function SimilaritySearch.neighbors(a::LazyPostings, i)
    token = UInt32(i)
    hit = lock(a.lk) do
        cached = get(a.cache, token, nothing)
        cached === nothing || (a.uses[token] = get(a.uses, token, 0) + 1)
        cached
    end
    hit === nothing || return hit

    raw = Tree.read_file(a.store.postings, Tree.number_file(token, "u32"))
    ids = raw === nothing ? UInt32[] : _decode_ids(raw)
    lock(a.lk) do
        a.cache[token] = ids
        a.uses[token] = get(a.uses, token, 0) + 1
    end
    ids
end

SimilaritySearch.neighbors_length(a::LazyPostings, i) = length(SimilaritySearch.neighbors(a, i))
Base.eachindex(a::LazyPostings) = Base.OneTo(a.n)
Base.length(a::LazyPostings) = a.n

SimilaritySearch.add!(::LazyPostings, args...) =
    unsupported_operation(:add!, "LazyPostings is read-only from the index's side: a block's new postings are written " *
          "by IndexEngine.persist_block! and reach this list through invalidate_postings!")

"""
    trim_postings_cache!(a::LazyPostings) -> Int

Evicts the least frequently used cached lists down to `a.baselists`, but only if there are
more than `a.maxlists` of them; returns how many it dropped.

Call it after a query (or a batch of them) has fully resolved -- never from inside one. See
[`LazyPostings`](@ref).
"""
trim_postings_cache!(a::LazyPostings) = lock(() -> _trim_lfu!(a.cache, a.uses, a.maxlists, a.baselists), a.lk)

"""
    invalidate_postings!(a::LazyPostings, tokens)

Drops the cached lists of `tokens`, which a just-written block has lengthened on disk.

Dropping rather than patching: a token whose list just grew is not necessarily one anybody
queries, and the next read pays a single point lookup either way.
"""
function invalidate_postings!(a::LazyPostings, tokens)
    lock(a.lk) do
        for t in tokens
            delete!(a.cache, UInt32(t))
        end
    end
    return nothing
end

# The two hooks `IndexEngine` leaves open for an adjacency list that lives somewhere other than
# memory (see its `persist_block!`/`maybe_trim_cache!`): this module is loaded after that one
# so that it adds these methods and `IndexEngine` never names the storage.
function IndexEngine.persist_block!(a::LazyPostings, base::Int, docvecs, postings::Dict{UInt32,Vector{UInt32}})
    Tree.batch(a.store.postings) do b
        _add_invfile_block!(b, a.store, base, docvecs, postings)
        a.with_block === nothing || a.with_block(b, base, length(docvecs))
    end
    invalidate_postings!(a, keys(postings))
    return nothing
end

IndexEngine.maybe_trim_cache!(a::LazyPostings) = trim_postings_cache!(a)
IndexEngine.maybe_trim_cache!(a::PartitionPostings) = trim_partition_cache!(a.store)

end # module
