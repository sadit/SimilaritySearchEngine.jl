module Schema

using SparseArrays: SparseVector, sparsevec, nonzeros, nonzeroinds
using ..Errors

export AbstractItem, DenseItem, SparseItem, TextItem, MetadataRecord, StoredItem
export payload, metadata_record
export get_field, matches_filter, check_filter
export be_key, decode_be_key

"""
    be_key(id::Integer) -> Vector{UInt8}
    decode_be_key(key) -> UInt32

An integer id as a RocksDB key, big-endian, and back.

**One rule for every integer key this package writes**, in any column family: big-endian, four
bytes. Not because of the machine -- every platform this runs on is little-endian, and `hton`
is a byte swap that costs nothing next to the point read that follows it (measured: 0.41s
against 0.54s per 10 million keys, both dominated by allocating the 4-byte vector) -- but
because RocksDB compares keys **bytewise**. Native little-endian bytes sort as
`[65536, 256, 1, 257, 2, 1000, 255, 65535]`; big-endian ones sort numerically.

The package no longer *depends* on that ordering to be correct -- the loaders that read a
whole column family back sort by the id they decode from each key
(`Persistence.load_invfile_docvecs`, `Persistence.load_object_blocks`) -- but iterating a range
of ids in order is a property worth keeping, and having one rule means nobody has to ask which
encoding a given column family uses.

`collect` materializes a concrete `Vector{UInt8}` rather than a lazy `reinterpret` view over a
temporary array: `WriteBatch` defers the actual write until `write!`, and a lazy view is not
reliably kept alive across that gap -- confirmed with a 200-key round-trip repro where a
handful of keys came back missing from `get` on every run.
"""
be_key(id::Integer) = collect(reinterpret(UInt8, [hton(UInt32(id))]))

"See [`be_key`](@ref)."
decode_be_key(key::AbstractVector{UInt8}) = ntoh(only(reinterpret(UInt32, Vector{UInt8}(key))))

"""
    AbstractItem

Something to append to a project: [`DenseItem`](@ref) (a dense vector), [`SparseItem`](@ref)
(a sparse one) or [`TextItem`](@ref) (a string), each with its `doc_id` and its `keywords`.

An item is a row of an index (PLAN.md §5.18). It holds what the engine indexes and what the
engine needs to give the row back to its caller: the `doc_id`, which is the identifier of the
caller, and the `keywords`, which a follower or a filter reads. The document that a row belongs
to, with its title, its fields and its text, is kept by the caller.

The concrete type of an item is the check. A project of dense vectors takes `DenseItem`s, a
project of sparse vectors takes `SparseItem`s and a text project takes `TextItem`s. An item of
another type raises `PayloadMismatch`.
"""
abstract type AbstractItem end

"""
    DenseItem(vector; doc_id=nothing, keywords=String[])

One dense vector to index. `vector` is converted to `Vector{Float32}`, the element type of the
index, once, when the item is built.
"""
struct DenseItem <: AbstractItem
    vector::Vector{Float32}
    doc_id::Union{String,Nothing}
    keywords::Vector{String}
end

DenseItem(vector::AbstractVector; doc_id=nothing, keywords=String[]) =
    DenseItem(convert(Vector{Float32}, vector), _as_doc_id(doc_id), _as_strings(keywords))

"""
    TextItem(text; doc_id=nothing, keywords=String[])

One text to index. In a project of paragraphs it is one paragraph, not one book: an item is the
unit that a search returns.
"""
struct TextItem <: AbstractItem
    text::String
    doc_id::Union{String,Nothing}
    keywords::Vector{String}
end

TextItem(text::AbstractString; doc_id=nothing, keywords=String[]) =
    TextItem(String(text), _as_doc_id(doc_id), _as_strings(keywords))

_as_doc_id(::Nothing) = nothing
_as_doc_id(id) = string(id)
_as_strings(xs) = String[string(x) for x in xs]

"""
    SparseItem(vector; doc_id=nothing, keywords=String[])

One sparse vector to index: a `SparseVector{Float32,Int32}`, converted once, when the item is
built. A dictionary of counts is not accepted in its place: a `Dict{UInt32,Int32}` and a sparse
vector mean different things to a scorer.

The length of the vector is its dimension, and it must be the dimension of the project: an
inverted file is a fixed array of posting lists.
"""
struct SparseItem <: AbstractItem
    vector::SparseVector{Float32,Int32}
    doc_id::Union{String,Nothing}
    keywords::Vector{String}
end

SparseItem(vector::SparseVector; doc_id=nothing, keywords=String[]) =
    SparseItem(convert(SparseVector{Float32,Int32}, vector), _as_doc_id(doc_id), _as_strings(keywords))

"""
    payload(item::AbstractItem)

The part of `item` that gets indexed -- the vector of a [`DenseItem`](@ref), the text of a
[`TextItem`](@ref) -- as opposed to the `doc_id` and the `keywords` that go with it.

Exists so code that treats both kinds uniformly (staging, persistence) does not branch on the
concrete type just to reach the one field whose name differs.
"""
payload(item::DenseItem) = item.vector
payload(item::SparseItem) = item.vector
payload(item::TextItem) = item.text

"""
    MetadataRecord

The record of a row, the same in every project (PLAN.md §5.18).

# Fields
- `_id::Int32`: the identifier that the engine assigns, from 1 in the order of insertion. It is
  the position of the item in the index, so the results of a search name it.
- `doc_id::Union{String,Nothing}`: the identifier of the caller, or `nothing`. It has an index,
  and it does not have to be unique.
- `keywords::Vector{String}`: free keys of the caller. The engine stores and returns them, and
  does not index them. A follower indexes them (issue #5), and a filter reads them. A key of
  the form `field=value` gives a value of a field: see `KeywordField`.
"""
struct MetadataRecord
    _id::Int32
    doc_id::Union{String,Nothing}
    keywords::Vector{String}
end

"""
    metadata_record(item::AbstractItem, _id::Int32) -> MetadataRecord

The record of `item`, with the `_id` that the project assigned to it. The payload is not in the
record: the index holds it.
"""
metadata_record(item::AbstractItem, _id::Int32) = MetadataRecord(_id, item.doc_id, item.keywords)

"""
    StoredItem

One item read from a project: the fields of its [`MetadataRecord`](@ref) and its `payload`,
the dense or sparse vector that was indexed. `payload` is `nothing` when the project does not
keep it: a quantized project without `keep_vectors`, and every text project, which keeps the
index of a text and not the text.
"""
struct StoredItem
    _id::Int32
    doc_id::Union{String,Nothing}
    keywords::Vector{String}
    payload::Union{Vector{Float32},SparseVector{Float32,Int32},Nothing}
end

StoredItem(record::MetadataRecord, payload) = StoredItem(record._id, record.doc_id, record.keywords, payload)

"""
    get_field(record::MetadataRecord, name::String) -> Any

The field `_id`, `doc_id` or `keywords` of `record`, or `nothing` for another name.
"""
function get_field(record::MetadataRecord, name::String)
    name == "_id" && return record._id
    name == "doc_id" && return record.doc_id
    name == "keywords" && return record.keywords
    return nothing
end

"""
    matches_filter(record::MetadataRecord, filter::AbstractDict) -> Bool

Whether `record` satisfies `filter`, the filter of a JSON request (CHANGELOG.md §5.4). `filter` maps
a field of the record to a condition, and every condition must hold:

- `_id` and `doc_id` take a value, which the field must equal, or an object with `eq`, `neq`,
  `gt`, `gte`, `lt`, `lte`, `in` and `nin`. A record without `doc_id` fails a condition on it.
- `keywords` takes a string, which the record must have as a keyword; a list, all of which it
  must have; or an object with `all` (it has every one) and `any` (it has at least one).

The filter is checked first (see [`check_filter`](@ref)): a field that a record does not have, a
comparison that is not in this list, and a value of another type raise `InvalidOption`.
"""
function matches_filter(record::MetadataRecord, filter::AbstractDict)
    check_filter(filter)
    for (field, spec) in filter
        name = string(field)
        if name == "keywords"
            _matches_keywords(record.keywords, spec) || return false
            continue
        end
        value = get_field(record, name)
        value === nothing && return false
        if spec isa AbstractDict
            for (op, operand) in spec
                _compare(string(op), value, operand) || return false
            end
        elseif value != spec
            return false
        end
    end
    return true
end

function _compare(op::String, value, operand)
    op == "eq" && return value == operand
    op == "neq" && return value != operand
    op == "gt" && return value > operand
    op == "gte" && return value >= operand
    op == "lt" && return value < operand
    op == "lte" && return value <= operand
    op == "in" && return value in operand
    return !(value in operand)          # "nin": `check_filter` accepted the comparison
end

_matches_keywords(keywords, spec::AbstractString) = spec in keywords
_matches_keywords(keywords, spec::AbstractVector) = all(k -> k in keywords, spec)
function _matches_keywords(keywords, spec::AbstractDict)
    for (op, operand) in spec
        holds = string(op) == "all" ? all(k -> k in keywords, operand) : any(k -> k in keywords, operand)
        holds || return false
    end
    return true
end

"The comparisons of `_id` and `doc_id` in a filter (see [`matches_filter`](@ref))."
const FILTER_COMPARISONS = ("eq", "neq", "gt", "gte", "lt", "lte", "in", "nin")

"""
    check_filter(filter::AbstractDict) -> filter

Raises `InvalidOption` when `filter` is not a filter of [`matches_filter`](@ref): a field other
than `_id`, `doc_id` and `keywords`; a comparison that is not in `FILTER_COMPARISONS`, or other
than `all` and `any` for `keywords`; a value that is not an integer for `_id`, a string for
`doc_id`, or a string or a list of strings for `keywords`. Without the check, an unknown
comparison was skipped, so the filter accepted every record, and a value of another type raised
a `MethodError`.
"""
function check_filter(filter::AbstractDict)
    for (field, spec) in filter
        name = string(field)
        if name == "keywords"
            _check_keywords(spec)
        elseif name == "_id"
            _check_comparisons(name, spec, x -> x isa Integer && !(x isa Bool), "an integer")
        elseif name == "doc_id"
            _check_comparisons(name, spec, x -> x isa AbstractString, "a string")
        else
            invalid_option(:filter, "a filter compares `_id`, `doc_id` and `keywords`; an item has no field ", repr(name),
                           ". Put the value in the keywords of the items, as \"", name, "=value\", and filter on `keywords`")
        end
    end
    return filter
end

function _check_comparisons(name::String, spec, ok::Function, what::String)
    if !(spec isa AbstractDict)
        ok(spec) || invalid_option(:filter, "`", name, "` is compared with ", what, "; got ", repr(spec))
        return nothing
    end
    for (op, operand) in spec
        o = string(op)
        o in FILTER_COMPARISONS || invalid_option(:filter, "unknown comparison ", repr(o), " on `", name,
                                                  "`; the comparisons are ", join(FILTER_COMPARISONS, ", "))
        if o == "in" || o == "nin"
            operand isa AbstractVector && all(ok, operand) ||
                invalid_option(:filter, "`", o, "` on `", name, "` takes a list, each element ", what, "; got ", repr(operand))
        else
            ok(operand) || invalid_option(:filter, "`", o, "` on `", name, "` takes ", what, "; got ", repr(operand))
        end
    end
    return nothing
end

_is_keyword_list(x) = x isa AbstractVector && all(k -> k isa AbstractString, x)

function _check_keywords(spec)
    (spec isa AbstractString || _is_keyword_list(spec)) && return nothing
    spec isa AbstractDict || invalid_option(:filter, "`keywords` takes a keyword, a list of keywords, or an object with ",
                                            "`all` and `any`; got ", repr(spec))
    for (op, operand) in spec
        o = string(op)
        o in ("all", "any") || invalid_option(:filter, "unknown comparison ", repr(o), " on `keywords`; they are all and any")
        _is_keyword_list(operand) || invalid_option(:filter, "`", o, "` on `keywords` takes a list of keywords; got ", repr(operand))
    end
    return nothing
end

end # module
