"""
    DatasetTree

What the server keeps in the tree of a dataset, beside the project of the engine (PLAN.md
§5.19). A dataset is a tree of `RocksDB.RocksFS` at `<root>/<id>`:

- `/project`: the project of the engine, which `SimilaritySearchEngine.create_project(root, id, spec)`
  writes. The server does not read or write under it.
- `/descriptor.json`: what the server knows about the dataset and the project does not save:
  `id`, `index_kind`, `distance`, `created_at`, `edit_correction`, `max_k`, and the calibration.
- `/oplog/<name>.json`: one file for each record of the operation log (see [`oplog_name`](@ref)).

The memory-mapped files of the project are outside the tree, in `<root>/<id>.mapped`. A dataset
id has no `.`, so that directory is never taken for a dataset.

A loaded dataset is read and written through the tree of its open handle. A dataset that is not
loaded is opened for the call, and closed.
"""
module DatasetTree

import RocksDB
import RocksDB.RocksFS
import SimilaritySearchEngine as SSE
using JSON
using Dates

export DESCRIPTOR_PATH, OPLOG_DIR, is_dataset_dir, tree_of, read_descriptor, write_descriptor!,
       update_descriptor!, with_dataset_tree, oplog_name, write_oplog!, read_oplog, row_count

"The path of the descriptor of a dataset in its tree."
const DESCRIPTOR_PATH = "/descriptor.json"

"The directory of the operation log of a dataset in its tree."
const OPLOG_DIR = "/oplog"

"""
    is_dataset_dir(root, id) -> Bool

Whether `<root>/<id>` holds a database: a dataset that `create_project`, `build` or `load` wrote.
"""
is_dataset_dir(root::AbstractString, id::AbstractString) = isfile(joinpath(root, id, "CURRENT"))

"""
    tree_of(handle) -> RocksFS.FS

The tree of the dataset of an open handle. It is read-only when the handle is.
"""
tree_of(handle) = handle.project.dir.fs

"""
    with_dataset_tree(f, root, id; readonly) -> the value of f, or nothing

Opens the tree of the dataset `id` of `root`, calls `f(fs)` and closes the tree. Returns `nothing`
when `<root>/<id>` holds no database. A read-only open works while another process holds the
dataset for writing, and it sees the tree as it was when it was opened.

Raises `CorruptedStorage` when the database is not a tree: a dataset of version 0.3 or earlier
is a database with column families, and no earlier layout is read (PLAN.md §5.19).
"""
function with_dataset_tree(f, root::AbstractString, id::AbstractString; readonly::Bool)
    is_dataset_dir(root, id) || return nothing
    path = joinpath(root, id)
    fs = try
        RocksFS.openfs(path; readonly)
    catch e
        e isa RocksFS.FSError || rethrow()
        throw(SSE.CorruptedStorage(string("the dataset at ", path, " is not a tree of this version (", sprint(showerror, e),
            "): an earlier version wrote it. Create the dataset again and append its items")))
    end
    try
        return f(fs)
    finally
        close(fs)
    end
end

"""
    read_descriptor(fs) -> Union{Dict{String,Any}, Nothing}

The descriptor of the dataset of the tree `fs`, or `nothing` when the tree has none: a project
that the embedded API created has no descriptor.
"""
function read_descriptor(fs::RocksFS.FS)
    raw = get(fs, DESCRIPTOR_PATH, nothing)
    return raw === nothing ? nothing : JSON.parse(raw; dicttype=Dict{String,Any})
end

"""
    read_descriptor(root, id) -> Union{Dict{String,Any}, Nothing}

The descriptor of a dataset that is not loaded, read with a read-only open of its tree.
"""
read_descriptor(root::AbstractString, id::AbstractString) = with_dataset_tree(read_descriptor, root, id; readonly=true)

"""
    write_descriptor!(fs, descriptor)

Writes `descriptor` as the descriptor of the dataset of the tree `fs`.
"""
write_descriptor!(fs::RocksFS.FS, descriptor::AbstractDict) = (write(fs, DESCRIPTOR_PATH, JSON.json(descriptor)); nothing)

"""
    update_descriptor!(fs, id, updates) -> Dict{String,Any}

Reads the descriptor of the tree `fs`, merges `updates` into it, writes it and returns it. A
tree without a descriptor gets one with `id` and `updates`.
"""
function update_descriptor!(fs::RocksFS.FS, id::AbstractString, updates::AbstractDict)
    current = something(read_descriptor(fs), Dict{String,Any}("id" => String(id)))
    merge!(current, updates)
    write_descriptor!(fs, current)
    return current
end

# The records of the operation log written by this process, counted from 1.
const OPLOG_COUNTER = Threads.Atomic{Int}(0)

"""
    oplog_name() -> String

The name of a new record of the operation log: the UTC time, to the millisecond, a counter of
the process and the extension of a JSON file, as `20261210T153012123-0000000042.json`. The name
has one dot, before its extension, as the name of a file of a tree has. The names of the
records of a dataset are then in the order of the time, also across two runs of the server. Until version 0.3 a key was
the text of `time_ns()`, a clock that starts again with the machine.
"""
function oplog_name()
    n = Threads.atomic_add!(OPLOG_COUNTER, 1) + 1
    return string(Dates.format(now(UTC), dateformat"yyyymmddTHHMMSSsss"), "-", lpad(n, 10, '0'), ".json")
end

"""
    write_oplog!(fs, record)

Writes `record`, a JSON value, as a new file of the operation log of the tree `fs`.
"""
write_oplog!(fs::RocksFS.FS, record) = (write(fs, string(OPLOG_DIR, "/", oplog_name()), JSON.json(record)); nothing)

"""
    read_oplog(fs) -> Vector{Any}

Every record of the operation log of the tree `fs`, the newest first.
"""
function read_oplog(fs::RocksFS.FS)
    entries = Any[]
    isdir(fs, OPLOG_DIR) || return entries
    RocksFS.eachfile(fs, OPLOG_DIR) do _, bytes
        push!(entries, JSON.parse(bytes; dicttype=Dict{String,Any}))
    end
    return reverse!(entries)
end

"""
    row_count(fs, rows_path) -> Int

The number of rows of a project: the largest `n` such that the file of the row `n` exists in the
directory `rows_path` of the tree `fs`. The rows of a project are numbered from 1 without gaps,
and a row is never removed, so the count is found with a few lookups, without listing the
directory.
"""
function row_count(fs::RocksFS.FS, rows_path::AbstractString)
    has(n) = isfile(fs, string(rows_path, "/", SSE.Project.row_name(n)))
    has(1) || return 0
    lo, hi = 1, 2
    while hi < typemax(UInt32) && has(hi)
        lo, hi = hi, 2 * hi
    end
    # The row `lo` exists and the row `hi` does not.
    while hi - lo > 1
        mid = (lo + hi) ÷ 2
        has(mid) ? (lo = mid) : (hi = mid)
    end
    return lo
end

end # module
