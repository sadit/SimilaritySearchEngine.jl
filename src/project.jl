module Project

using JSON
import RocksDB.RocksFS
using ..Schema
using ..Errors
using ..Tree

export ProjectManager, close_project, compact_all!, put_metadata!, add_metadata!, replace_metadata!,
       get_metadata, add_layout!,
       find_all_by_doc_id, generate_id

"""
    LAYOUT

The number of the layout of a project in its directory (PLAN.md §5.19). The file `layout.txt` of
a project holds it. A version of the engine that changes the paths or the bytes of a project
changes this number, and it then refuses the projects of the number before: no earlier layout
is read. Layout 2 (PLAN.md §5.20) adds the field `rows` of a dense project, the number of its
committed items.
"""
const LAYOUT = 2

"The name of the file of a project that holds [`LAYOUT`](@ref)."
const LAYOUT_FILE = "layout.txt"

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

A project in its directory of a tree (PLAN.md §5.19).

# Fields
- `dataset::String`: the name of the project, for messages and for the names of its followers.
- `dir::Tree.Dir`: the directory of the project.
- `owns_tree::Bool`: whether the project opened the tree. [`close_project`](@ref) then closes
  the tree, and [`compact_all!`](@ref) compacts it. A project in a tree of the caller does
  neither.
- `rows::Tree.Dir`: `rows/<_id>.json`, the `Schema.MetadataRecord` of each item, as JSON (see
  [`put_metadata!`](@ref)).
- `docid::Tree.Dir`: `docid/<doc_id>/<_id>.id`, an empty file for each item that has the
  `doc_id`. The `doc_id` is escaped (`Tree.escape_name`). It is a directory because a `doc_id`
  is not unique.

`keywords` are not indexed (issue #5).
"""
mutable struct ProjectManager
    dataset::String
    dir::Tree.Dir
    owns_tree::Bool
    rows::Tree.Dir
    docid::Tree.Dir
end

ProjectManager(dataset::AbstractString, dir::Tree.Dir, owns_tree::Bool) =
    ProjectManager(String(dataset), dir, owns_tree, Tree.child(dir, "rows"), Tree.child(dir, "docid"))

"""
    add_layout!(batch, manager)

Adds to `batch` the file `layout.txt` of a new project, with [`LAYOUT`](@ref).
"""
add_layout!(b::RocksFS.Batch, manager::ProjectManager) = Tree.write!(b, manager.dir, LAYOUT_FILE, string(LAYOUT))

"""
    check_new(manager::ProjectManager)

Raises `InvalidOption` when the directory of `manager` already holds files: `create_project`
does not write over a project, or over the files of the caller.
"""
function check_new(manager::ProjectManager)
    Tree.exists(manager.dir) && invalid_option(:dir, "the directory ", manager.dir.path, " of the tree at ",
        manager.dir.fs.dir, " already holds files; create_project needs a directory that does not exist. ",
        "delete_project! removes a project")
    return nothing
end

"""
    check_layout(manager::ProjectManager)

Checks the file `layout.txt` of an existing project. Raises [`UnknownProject`](@ref) when the
directory does not exist, and `CorruptedStorage` when it holds files without the mark of a
project, or the mark of another layout.
"""
function check_layout(manager::ProjectManager)
    raw = Tree.read_file(manager.dir, LAYOUT_FILE)
    if raw === nothing
        Tree.exists(manager.dir) || unknown_project(manager.dir.path, "the directory ", manager.dir.path,
            " of the tree at ", manager.dir.fs.dir, " holds no project")
        corrupted_storage("the directory ", manager.dir.path, " of the tree at ", manager.dir.fs.dir,
            " holds files and no `layout.txt` file, so it is not a project")
    end
    text = String(raw)
    text == string(LAYOUT) || corrupted_storage("the project at ", manager.dir.path, " of the tree at ",
        manager.dir.fs.dir, " has the layout ", repr(text), ", and this version reads the layout ", LAYOUT,
        ". Create the project again and append its items")
    return nothing
end

"""
    close_project(manager::ProjectManager)

Closes the tree of a project that opened it. A project in a tree of the caller closes nothing.
"""
function close_project(manager::ProjectManager)
    manager.owns_tree && isopen(manager.dir.fs) && close(manager.dir.fs)
    return nothing
end

"""
    compact_all!(manager::ProjectManager) -> Bool

Compacts the tree of a project that opened it, and returns whether it did. A project in a tree
of the caller does nothing: the owner of the tree compacts it, for all that it holds.

A session that wrote leaves a write-ahead log, which the next open reads again. Measured on
2026-09-10 on a dense project of 50,000 vectors, with the storage of that date: the next open
took 2.97 s without the compaction and 0.28 s with it, and the compaction took 0.03 s.
"""
function compact_all!(manager::ProjectManager)
    manager.owns_tree || return false
    RocksFS.compact!(manager.dir.fs)
    return true
end

"""
    row_name(id) -> String

The name of the file of the row `id` in `rows/`: its number and the extension `.json`.
"""
row_name(id::Integer) = Tree.number_file(id, "json")

# The name of the entry of the item `id` in the directory of its `doc_id`. The file is empty.
_docid_name(id::Integer) = Tree.number_file(id, "id")

"""
    put_metadata!(manager::ProjectManager, record::MetadataRecord)

Writes `record` under its `_id`, and the entry of its `doc_id`, in one batch. It is for a new
record: it does not read the record that the `_id` had. To write another record over one that
exists, use [`replace_metadata!`](@ref), which also removes the entry of the `doc_id` that the
record had.
"""
function put_metadata!(manager::ProjectManager, record::MetadataRecord)
    Tree.batch(manager.dir) do b
        add_metadata!(b, manager, record)
    end
    return nothing
end

"""
    replace_metadata!(manager::ProjectManager, record::MetadataRecord)

Writes `record` over the record that its `_id` has, in one batch: the record, the entry of its
`doc_id`, and the removal of the entry of the `doc_id` that the record had, when it is another
one. A lookup by the earlier `doc_id` then does not find the item. It costs one read more than
[`put_metadata!`](@ref), which is why an append does not use it.
"""
function replace_metadata!(manager::ProjectManager, record::MetadataRecord)
    old = get_metadata(manager, record._id)
    Tree.batch(manager.dir) do b
        if old !== nothing && something(old.doc_id, "") != "" && old.doc_id != record.doc_id
            Tree.remove!(b, Tree.child(manager.docid, Tree.escape_name(old.doc_id)), _docid_name(old._id))
        end
        add_metadata!(b, manager, record)
    end
    return nothing
end

"""
    add_metadata!(batch, manager::ProjectManager, record::MetadataRecord)

The writes of [`put_metadata!`](@ref), added to `batch` instead of written. A text project
writes the records of a block of documents in the batch of the block.
"""
function add_metadata!(b::RocksFS.Batch, manager::ProjectManager, record::MetadataRecord)
    Tree.write!(b, manager.rows, row_name(record._id), JSON.json(record))
    # `doc_id` is optional: an item without one has nothing to index under
    something(record.doc_id, "") == "" ||
        Tree.write!(b, Tree.child(manager.docid, Tree.escape_name(record.doc_id)), _docid_name(record._id), UInt8[])
    return b
end

"""
    get_metadata(manager::ProjectManager, id::Integer) -> Union{MetadataRecord, Nothing}

Retrieves a [`Schema.MetadataRecord`](@ref) from the project by its internal `_id`.
"""
function get_metadata(manager::ProjectManager, id::Integer)
    val_bytes = Tree.read_file(manager.rows, row_name(id))
    val_bytes === nothing && return nothing
    return JSON.parse(val_bytes, MetadataRecord)
end

"""
    find_all_by_doc_id(manager::ProjectManager, doc_id::AbstractString) -> Vector{MetadataRecord}

Every record that has exactly this `doc_id`, in ascending `_id` order. It is a vector because
a `doc_id` is not unique: the caller chooses it, and two items can have the same one.

The cost is the number of records that it returns, not the number that the project holds. The
items of a `doc_id` are the files `<_id>.id` of the directory `docid/<doc_id>`, so a `doc_id` that is the
start of another one, as `doc_2` of `doc_20`, does not see the items of the other.
"""
function find_all_by_doc_id(manager::ProjectManager, doc_id::AbstractString)
    isempty(doc_id) && return MetadataRecord[]
    ids = Int[Tree.parse_number_file(name, "id") for name in Tree.file_names(Tree.child(manager.docid, Tree.escape_name(doc_id)))]
    sort!(ids)
    records = MetadataRecord[]
    for id in ids
        record = get_metadata(manager, id)
        record === nothing || push!(records, record)
    end
    return records
end

end # module
