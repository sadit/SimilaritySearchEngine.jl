module Project

using RocksDB
using JSON
using ..Schema
using ..Errors

export ProjectManager, open_project, close_project, compact_all!, put_metadata!, add_metadata!, replace_metadata!,
       get_metadata,
       find_all_by_doc_id, generate_id

"""
    DOCID_CF

Column family holding the secondary index from `doc_id` to `_id`. Its keys are
`doc_id`'s bytes followed by the 4 bytes of [`_id_key`](@ref), so a seek to a `doc_id` lands on the run of
entries that carry it -- see [`find_all_by_doc_id`](@ref). Composite because `doc_id` is not
unique: a plain `doc_id` key would keep only the last item appended under it.
"""
const DOCID_CF = "idx_docid"

"""
    generate_id() -> String

Generates a collision-safe 64-bit identifier (16 hex chars).

# Returns
- `String`: A randomly generated hex string.
"""
function generate_id()
    return string(rand(UInt64), base=16, pad=16)
end

"""
    ProjectManager

Manages a project backed by RocksDB.

# Fields
- `dataset::String`: Unique identifier of the dataset stored in this project.
- `db::RocksDB.DB`: The main RocksDB database handle.
- `cf_records::RocksDB.ColumnFamily`: the `Schema.MetadataRecord` of each item, by `_id` (see
  [`put_metadata!`](@ref)).
- `cf_op_log::RocksDB.ColumnFamily`: Column family for operation logs.
- `cf_idx_docid::RocksDB.ColumnFamily`: the index from a `doc_id` to the `_id`s of the items
  that have it ([`DOCID_CF`](@ref)).

Every project has these column families. `keywords` are not indexed (issue #5).
"""
mutable struct ProjectManager
    dataset::String
    db::RocksDB.DB
    cf_records::RocksDB.ColumnFamily
    cf_op_log::RocksDB.ColumnFamily
    cf_idx_docid::RocksDB.ColumnFamily
end

"""
    open_project(path::String, dataset::String; read_only::Bool=false, extra_cf_names::Vector{String}=String[]) -> ProjectManager

Opens or creates a RocksDB-backed project at the given path.

# Arguments
- `path::String`: The directory path where the project will be stored.
- `dataset::String`: The unique identifier of the dataset held by this project.

# Keyword Arguments
- `read_only::Bool`: Opens without acquiring RocksDB's exclusive per-process write lock
  (`RocksDB.jl`'s `opendb(...; read_only=true)`) -- lets a read-only caller (e.g. the CLI
  `describe` command) inspect a project a `similarity-search-serve` process still has open
  for writing, instead of failing with a lock-contention error. Never pass this when the
  caller intends to write (e.g. `rebuild`): a read-only handle can't `put!`/`delete!`.
- `extra_cf_names::Vector{String}`: additional column family names to open alongside this
  module's own (`"records"`/`"op_log"`/`"idx_docid"`), for a
  caller (e.g. `IndexEngine`'s persistence layer) that wants to share this same RocksDB
  connection/directory for its own column family rather than opening a second `DB`.
  `Project` doesn't interpret these names at all -- it just makes sure RocksDB knows about
  them, since every column family that exists on disk must be listed at `opendb` time on
  *every* open, not only the first (see `RocksDB.create_column_family`'s docstring): a
  caller that creates one ad hoc after the fact and never adds it here would find the
  *next* `open_project` call failing.

  A writable open creates the listed column families that do not exist yet. A read-only open
  cannot create one, and RocksDB refuses to open a column family that does not exist, so a
  read-only open opens only the listed ones that exist.

# Returns
- `ProjectManager`: The initialized project manager object.
"""
function open_project(path::String, dataset::String; read_only::Bool=false, extra_cf_names::Vector{String}=String[])
    # Note: In a production environment, we would also need to gracefully handle
    # the known ColumnFamily handle leak in RocksDB.jl when closing/reopening frequently.
    cf_names = ["default", "records", "op_log", DOCID_CF]
    append!(cf_names, extra_cf_names)

    # No earlier layout is read (PLAN.md §5.18). A project of an earlier version has column
    # families that this version does not write, and it is refused with a message that says so,
    # in place of the error of RocksDB about column families that were not opened.
    existing = isfile(joinpath(path, "CURRENT")) ? RocksDB.list_column_families(path) : String[]
    unknown = setdiff(existing, cf_names)
    isempty(unknown) || corrupted_storage("the project at ", path, " has the column families ", join(unknown, ", "),
        ", which this version does not write: an earlier version of the engine wrote it. Create the project ",
        "again and append its items")
    read_only && (cf_names = intersect(cf_names, existing))
    db = read_only ?
        RocksDB.opendb(path, column_families=cf_names, read_only=true) :
        RocksDB.opendb(path, column_families=cf_names, create_if_missing=true, create_missing_column_families=true)

    cfs = db.column_families
    return ProjectManager(dataset, db, cfs["records"], cfs["op_log"], cfs[DOCID_CF])
end

"""
    close_project(manager::ProjectManager)

Closes the project and its underlying RocksDB connection.

# Arguments
- `manager::ProjectManager`: The project manager to close.
"""
function close_project(manager::ProjectManager)
    # WARNING: RocksDB.jl currently leaks CF handles on close.
    # Documenting here as per design decisions.
    close(manager.db)
end

"""
    compact_all!(manager::ProjectManager)

Forces a full manual compaction of every column family in the project.

Every one of them, not just the default: `RocksDB.compact!(db)` without a `cf` compacts the
default column family alone, and a project keeps its records, the index of `doc_id` and
the engine's own state in separate ones.

This is what turns a bulk write session's leftovers into flat SST files. Without it the next
open pays for replaying the write-ahead log, which is not a small effect: measured
2026-09-10 on a 50k-vector dense project, reopening took 2.97s before compacting and 0.28s
after, for a compaction that itself cost 0.03s.
"""
function compact_all!(manager::ProjectManager)
    for (_, cf) in manager.db.column_families
        RocksDB.compact!(manager.db; cf=cf)
    end
    return nothing
end

"""
    _id_key(id::Int32)

The 4 bytes an `_id` is stored and compared as. Every integer key in this package is
big-endian, for the one reason [`Schema.be_key`](@ref) documents: RocksDB sorts keys
bytewise, so this is what makes a range of ids iterate in numeric order. These keys used to
be native little-endian, which only ever ordered correctly below 256.
"""
_id_key(id::Int32) = Schema.be_key(id)

"""
    docid_key(doc_id::AbstractString, id::Int32) -> Vector{UInt8}

The [`DOCID_CF`](@ref) key for `(doc_id, _id)`: `doc_id`'s bytes, then [`_id_key`](@ref)'s
4. Composite rather than plain `doc_id` because nothing in this package makes `doc_id`
unique -- two items may legitimately carry the same one -- and a plain key would silently
keep only the last of them.
"""
docid_key(doc_id::AbstractString, id::Int32) = vcat(Vector{UInt8}(String(doc_id)), _id_key(id))

"""
    put_metadata!(manager::ProjectManager, record::MetadataRecord)

Writes `record` under its `_id`, and the entry of its `doc_id` in [`DOCID_CF`](@ref), in one
batch. It is for a new record: it does not read the record that the `_id` had. To write another
record over one that exists, use [`replace_metadata!`](@ref), which also removes the entry of the
`doc_id` that the record had.
"""
function put_metadata!(manager::ProjectManager, record::MetadataRecord)
    b = RocksDB.WriteBatch()
    add_metadata!(b, manager, record)
    RocksDB.write!(manager.db, b)
end

"""
    replace_metadata!(manager::ProjectManager, record::MetadataRecord)

Writes `record` over the record that its `_id` has, in one batch: the record, the entry of its
`doc_id` in [`DOCID_CF`](@ref), and the removal of the entry of the `doc_id` that the record had,
when it is another one. A lookup by the earlier `doc_id` then does not find the item. It costs
one read more than [`put_metadata!`](@ref), which is why an append does not use it.
"""
function replace_metadata!(manager::ProjectManager, record::MetadataRecord)
    old = get_metadata(manager, record._id)
    b = RocksDB.WriteBatch()
    if old !== nothing && something(old.doc_id, "") != "" && old.doc_id != record.doc_id
        RocksDB.delete!(b, docid_key(old.doc_id, old._id), cf=manager.cf_idx_docid)
    end
    add_metadata!(b, manager, record)
    RocksDB.write!(manager.db, b)
end

"""
    add_metadata!(b::RocksDB.WriteBatch, manager::ProjectManager, record::MetadataRecord)

The writes of [`put_metadata!`](@ref), added to `b` instead of written. A text project writes
the records of a block of documents in the batch of the block.
"""
function add_metadata!(b::RocksDB.WriteBatch, manager::ProjectManager, record::MetadataRecord)
    RocksDB.put!(b, _id_key(record._id), JSON.json(record), cf=manager.cf_records)
    # `doc_id` is optional: an item without one has nothing to index under
    something(record.doc_id, "") == "" ||
        RocksDB.put!(b, docid_key(record.doc_id, record._id), UInt8[], cf=manager.cf_idx_docid)
    return b
end

"""
    get_metadata(manager::ProjectManager, id::Integer) -> Union{MetadataRecord, Nothing}

Retrieves a [`Schema.MetadataRecord`](@ref) from the project by its internal `_id`.
"""
function get_metadata(manager::ProjectManager, id::Integer)
    val_bytes = get(manager.db, _id_key(Int32(id)), cf=manager.cf_records)
    val_bytes === nothing && return nothing
    return JSON.parse(val_bytes, MetadataRecord)
end

"""
    find_all_by_doc_id(manager::ProjectManager, doc_id::AbstractString) -> Vector{MetadataRecord}

Every record carrying exactly this `doc_id`, in ascending `_id` order.

A vector rather than a single record because nothing in this package makes `doc_id` unique:
it is a caller-chosen external id, and appending two items that share one is allowed. The old
`doc_id` path returned whichever of them a full scan happened to reach first, which is a
coin flip dressed as an answer.

Cost is the number of records it returns, not the number the project holds -- the point of
[`DOCID_CF`](@ref). It seeks to `doc_id`'s bytes and walks while they still prefix the key,
keeping only keys of exactly `length(doc_id) + 4` bytes: the longer ones belong to a
*different*, longer `doc_id` that happens to start the same way (`"doc_2"` walking over
`"doc_20"`'s entries), and they are skipped rather than decoded. A `doc_id` that prefixes
many others therefore costs a short walk over their keys -- never a record read, never a scan
of the collection.
"""
function find_all_by_doc_id(manager::ProjectManager, doc_id::AbstractString)
    isempty(doc_id) && return MetadataRecord[]

    dbytes = Vector{UInt8}(String(doc_id))
    n = length(dbytes)
    ids = Int32[]
    it = RocksDB.DBIterator(manager.db; cf=manager.cf_idx_docid)
    RocksDB.seek!(it, dbytes)
    while RocksDB.valid(it)
        k = RocksDB.key(it)
        # Keys are sorted bytewise, so the first one that stops carrying this prefix ends
        # the run that could possibly contain this doc_id's entries.
        (length(k) >= n && view(k, 1:n) == dbytes) || break
        length(k) == n + 4 && push!(ids, Int32(Schema.decode_be_key(view(k, (length(k)-3):length(k)))))
        RocksDB.advance!(it)
    end

    sort!(ids)
    records = MetadataRecord[]
    for id in ids
        record = get_metadata(manager, id)
        record === nothing || push!(records, record)
    end
    return records
end

end # module
