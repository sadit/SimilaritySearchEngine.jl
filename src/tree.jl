"""
    Tree

The storage of a project: a directory of a tree of `RocksDB.RocksFS` (PLAN.md §5.19). A tree is
one RocksDB database whose keys are paths. A project, and each of its followers, is a directory
of it. This module has the names of the paths and the calls that the other modules use to read
and to write them. No other module builds a path.

In a tree, a name says whether it is a file or a directory (RocksFS, RocksDB.jl 1.2): the name
of a file is a stem, a dot and an extension of 1 to 16 letters or digits, and the name of a
directory has no dot. RocksFS checks the text of each path, and it reads nothing from the tree
to write a file.
"""
module Tree

import RocksDB
import RocksDB.RocksFS
using ..Errors

export Dir, child, file, number_name, parse_number, number_file, parse_number_file, escape_name, mapped_dir

"""
    Dir(fs, path)

A directory of the tree `fs`. `path` starts with `/` and does not end with one, as RocksFS
writes paths: `"/project"`, `"/project/followers/by_lang"`. A directory exists while a file is
under it, so making a `Dir` writes nothing.
"""
struct Dir
    fs::RocksFS.FS
    path::String
end

Base.show(io::IO, d::Dir) = print(io, "Tree.Dir(", repr(d.fs.dir), ", ", repr(d.path), ")")

"""
    child(dir, name) -> Dir

The directory `name` under `dir`.
"""
child(d::Dir, name::AbstractString) = Dir(d.fs, string(d.path, "/", name))

"""
    file(dir, name) -> String

The path of the file `name` under `dir`.
"""
file(d::Dir, name::AbstractString) = string(d.path, "/", name)

"""
    number_name(n) -> String

The name of a directory that is a number: `n` with 10 decimal digits, with zeros on the left.
RocksFS keeps the paths in the order of their bytes, so the names of a directory are then in
the order of their numbers. 10 digits hold every `UInt32`. [`number_file`](@ref) is the name of
a file.
"""
function number_name(n::Integer)
    0 <= n <= typemax(UInt32) || invalid_option(:number, "a number in a path is between 0 and $(typemax(UInt32)); got $n")
    return string(n; pad=10)
end

"""
    number_file(n, extension) -> String

The name of a file that is a number: [`number_name`](@ref)`(n)`, a dot and `extension`, as
`0000000042.json`. In a tree, the name of a file has an extension and the name of a directory
has no dot, so a path is a file or a directory by its text (RocksFS 1.2). The extension also
says what the bytes of the file are.
"""
number_file(n::Integer, extension::AbstractString) = string(number_name(n), ".", extension)

"""
    parse_number_file(name, extension) -> Int

The number that [`number_file`](@ref) wrote as `name`. Raises `CorruptedStorage` for a name
that is not 10 decimal digits, a dot and `extension`.
"""
function parse_number_file(name::AbstractString, extension::AbstractString)
    (ncodeunits(name) == 11 + ncodeunits(extension) && endswith(name, extension) && name[11] == '.') ||
        corrupted_storage("the name ", repr(name), " in a project is not a number of 10 digits with the extension .", extension)
    return parse_number(SubString(name, 1, 10))
end

"""
    parse_number(name) -> Int

The number that [`number_name`](@ref) wrote as `name`. Raises `CorruptedStorage` for a name
that is not 10 decimal digits.
"""
function parse_number(name::AbstractString)
    (ncodeunits(name) == 10 && all(isdigit, name)) ||
        corrupted_storage("the name ", repr(name), " in a project is not a number of 10 digits")
    return parse(Int, name)
end

"""
    escape_name(s) -> String

`s` as the name of a directory of a path. A letter of ASCII, a digit and `-` stay. Every other
byte becomes `_` and its two hexadecimal digits, so `lang=es` is `lang_3Des` and `a.b` is
`a_2Eb`: the name of a directory has no dot. The empty string is `_`. Two different strings
have different names. A `doc_id` and the name of a partition are escaped this way; with an
extension after it, the escaped name is the name of a file.
"""
function escape_name(s::AbstractString)
    isempty(s) && return "_"
    io = IOBuffer()
    for b in codeunits(s)
        c = Char(b)
        if ('a' <= c <= 'z') || ('A' <= c <= 'Z') || ('0' <= c <= '9') || c == '-'
            write(io, b)
        else
            print(io, '_', uppercase(string(b; base=16, pad=2)))
        end
    end
    return String(take!(io))
end

"""
    mapped_dir(dir) -> String

The directory of the file system that holds the memory-mapped files of the project in `dir`:
`<base>.mapped/<path of dir>`, where `<base>` is the directory of the tree. The mapped files of
a dense project are large and are read through the page cache, so they stay outside the tree.
"""
mapped_dir(d::Dir) = joinpath(string(rstrip(d.fs.dir, ['/', '\\']), ".mapped"), split(d.path, '/'; keepempty=false)...)

"""
    read_file(dir, name) -> Union{Vector{UInt8},Nothing}

The bytes of the file `name` under `dir`, or `nothing` when there is none.
"""
read_file(d::Dir, name::AbstractString) = get(d.fs, file(d, name), nothing)

"Whether `dir` has the file `name`."
has_file(d::Dir, name::AbstractString) = isfile(d.fs, file(d, name))

# Raised by the walk of `exists` at the first file, to end the walk.
struct _FileFound <: Exception end

"""
    exists(dir) -> Bool

Whether a file is under `dir`, at any depth. A mount point under `dir` does not count. The
engine makes no mount point, and the owner of a tree can make one for a directory of a project
before the project is created (`RocksFS.mount!`), for example to give the posting lists a
column family of their own. RocksFS keeps a mount point after its files are removed, so a
directory that held such a project has its mount points and no file, and it is no project.
"""
function exists(d::Dir)
    isdir(d.fs, d.path) || return false
    try
        RocksFS.eachfile((_, _) -> throw(_FileFound()), d.fs, d.path)
    catch e
        e isa _FileFound && return true
        rethrow()
    end
    return false
end

"""
    names(dir) -> Vector{String}

The names of the files and the directories directly under `dir`, sorted. Empty when `dir` does
not exist.
"""
names(d::Dir) = isdir(d.fs, d.path) ? readdir(d.fs, d.path) : String[]

"""
    file_names(dir) -> Vector{String}

The paths of the files under `dir`, at any depth, after the path of `dir`, sorted. Empty when
`dir` does not exist. It reads no contents, and it costs one walk of the keys of `dir`: for a
directory that holds only files it is the cheap form of [`names`](@ref), which checks first
that the directory exists and then looks for directories among its names.
"""
function file_names(d::Dir)
    skip = ncodeunits(d.path) + 2
    return String[p[skip:end] for p in RocksFS.filepaths(d.fs, d.path) if ncodeunits(p) >= skip]
end

"""
    each_file(f, dir)

Calls `f(name, bytes)` for each file directly or indirectly under `dir`, in the order of the
paths. `name` is the path of the file after the path of `dir`, without the first `/`.
"""
function each_file(f, d::Dir)
    isdir(d.fs, d.path) || return nothing
    skip = ncodeunits(d.path) + 2
    RocksFS.eachfile(d.fs, d.path) do path, bytes
        f(SubString(path, skip), bytes)
    end
    return nothing
end

"""
    write!(batch, dir, name, bytes)

Adds to `batch` the write of the file `name` under `dir`.
"""
write!(b::RocksFS.Batch, d::Dir, name::AbstractString, bytes) = (write(b, file(d, name), bytes); b)

"""
    remove!(batch, dir, name)

Adds to `batch` the removal of the file `name` under `dir`. A file that does not exist is not
an error.
"""
remove!(b::RocksFS.Batch, d::Dir, name::AbstractString) = (rm(b, file(d, name); force=true); b)

"""
    remove!(batch, dir)

Adds to `batch` the removal of `dir` and of everything under it, as one range deletion.
"""
remove!(b::RocksFS.Batch, d::Dir) = (rm(b, d.path; recursive=true, force=true); b)

"""
    batch(f, dir) -> the value of f

Runs `f(batch)` and writes what it added to `batch` at once: all of it, or nothing when `f`
fails or RocksFS refuses a path. RocksFS 1.2 checks the text of each path, and it reads nothing
from the tree for a write.
"""
batch(f, d::Dir) = RocksFS.batch(f, d.fs)

"""
    write_file(dir, name, bytes)

Writes the file `name` under `dir`.
"""
write_file(d::Dir, name::AbstractString, bytes) = (write(d.fs, file(d, name), bytes); nothing)

"""
    remove_file(dir, name)

Removes the file `name` under `dir`. A file that does not exist is not an error.
"""
remove_file(d::Dir, name::AbstractString) = (rm(d.fs, file(d, name); force=true); nothing)

"""
    open_tree(path; read_only, create) -> RocksFS.FS

Opens the tree at the directory `path` of the file system, for a project that owns its tree.
`create` allows a directory that holds no tree yet. Raises `CorruptedStorage` when the
directory holds a database with column families that RocksFS did not make: an earlier version
of the engine wrote it, and no earlier layout is read (PLAN.md §5.19).
"""
function open_tree(path::AbstractString; read_only::Bool, create::Bool)
    has_db = isfile(joinpath(path, "CURRENT"))
    if has_db
        foreign = filter(n -> n != "default" && !startswith(n, "/"), RocksDB.list_column_families(String(path)))
        isempty(foreign) || corrupted_storage("the database at ", path, " has the column families ", join(foreign, ", "),
            ", which this version does not write: an earlier version of the engine wrote it. Create the project ",
            "again and append its items")
    elseif !create || read_only
        unknown_project(String(path), "the directory ", path, " holds no project")
    end
    return RocksFS.openfs(String(path); readonly=read_only)
end

end # module
