"""
    RemoteProject

A dataset of a remote server, as returned by [`create_project`](@ref) and
[`open_project`](@ref). It is the remote counterpart of the engine's `EmbeddedEngine`, and the
functions of this package take it where the engine's functions take an `EmbeddedEngine`.

It holds the [`Connection`](@ref) and the id of the dataset, and nothing else. Every call sends
a request, so two `RemoteProject`s of the same dataset see the same data.
"""
struct RemoteProject
    conn::Connection
    id::String
end

Base.show(io::IO, h::RemoteProject) = print(io, "RemoteProject(", repr(h.conn.url), ", ", repr(h.id), ")")

"""
    create_project(conn::Connection, dataset; index_type=nothing, distance=nothing, dimension=nothing,
                   edit_correction=nothing, storage=nothing, max_k=nothing) -> RemoteProject

Creates the dataset `dataset` on the server (`POST /api/v1/datasets`) and returns its handle.

The server decides every keyword that is `nothing`: `index_type` is then `"searchgraph"` and
`distance` is `"L2"`. The index types are `"searchgraph"`, `"exhaustive_search"`,
`"parallel_exhaustive_search"`, `"bm25_invfile"`, `"invfile"` and `"sparse_invfile"`, which
also needs `dimension`.

`storage` says how a dense dataset stores its vectors, as the `storage` object of the server: a
`Dict` or a `NamedTuple` with a `kind`, `"float32"`, `"quantized"` or `"sketched"`, and the
fields of that kind. For example, `(kind="quantized", bits=4)` or
`(kind="sketched", hyperplanes=256, bits=8)`. The fields are described in the server manual.
[`project_info`](@ref) reports the storage with every field, and its encoder.

`max_k` is the largest `k` that a search of the dataset can ask for, 100 when it is `nothing`.
A search answers its `k` results in one response, and a larger `k` raises
[`InvalidOption`](@ref). The server manual describes how to change it after the dataset is
created. [`project_info`](@ref) reports it.
"""
function create_project(conn::Connection, dataset::AbstractString; index_type=nothing, distance=nothing,
                        dimension=nothing, edit_correction=nothing, storage=nothing, max_k=nothing)
    body = Dict{String,Any}("id" => String(dataset))
    for (key, value) in (("index_type", index_type), ("distance", distance), ("dimension", dimension),
                         ("edit_correction", edit_correction), ("storage", storage), ("max_k", max_k))
        value === nothing || (body[key] = value)
    end
    request(conn, "POST", "/api/v1/datasets"; body)
    return RemoteProject(conn, String(dataset))
end

"""
    open_project(conn::Connection, dataset) -> RemoteProject

The handle of the dataset `dataset`. Raises [`ResourceNotFound`](@ref) when the server does not
have it. The server must have the dataset loaded to serve it. [`project_info`](@ref) reports
whether it is loaded.
"""
function open_project(conn::Connection, dataset::AbstractString)
    request(conn, "GET", dataset_path(dataset))
    return RemoteProject(conn, String(dataset))
end

"""
    close_project!(h::RemoteProject) -> nothing

Does nothing, because a `RemoteProject` holds no resource. It exists so that a script written for
the engine runs unchanged. The server keeps the dataset open.
"""
close_project!(::RemoteProject) = nothing

"""
    delete_project!(h::RemoteProject) -> nothing

Deletes the dataset from the server, with its files (`DELETE /api/v1/datasets/{id}`). It cannot
be undone.
"""
function delete_project!(h::RemoteProject)
    request(h.conn, "DELETE", dataset_path(h.id))
    return nothing
end

"""
    list_projects(conn::Connection) -> Vector{String}

The ids of every dataset of the server, sorted, loaded or not.
"""
list_projects(conn::Connection) =
    String[string(d[:id]) for d in request(conn, "GET", "/api/v1/datasets")[:datasets]]

"""
    project_info(h::RemoteProject) -> Dict{String,Any}

The descriptor of the dataset (`GET /api/v1/datasets/{id}`): `index_kind`, `distance`,
`created_at`, `loaded`, and for a loaded dataset `doc_count`, `tombstone_count`,
`beamsearch_baseline`, `storage`, `encoder` and `followers`.
`storage` has every field of the storage of a dense dataset. `encoder` is `nothing` for a
dataset that stores `Float32` vectors, and otherwise says whether the encoder is `fitted`, its
`dimension`, its range (`min`, `max`), its `bytes_per_vector`, and the number of `staged`
vectors that are not encoded yet.
"""
project_info(h::RemoteProject) = _plain(request(h.conn, "GET", dataset_path(h.id)))

"""
    vocabulary_report(h::RemoteProject) -> Dict{String,Any}

The vocabulary report of a text dataset (`GET /api/v1/datasets/{id}/vocab`): the size of the
vocabulary, its most frequent tokens, and the fraction of the tokens of the queries that the
vocabulary does not have. The engine's keyword `texts`, which measures texts that the caller
gives, does not exist here: the server has no route that takes them.
"""
vocabulary_report(h::RemoteProject) = _plain(request(h.conn, "GET", dataset_path(h.id, "/vocab")))

"A parsed JSON value as plain `Dict{String,Any}` and `Vector{Any}` values."
_plain(x::JSON.Object) = Dict{String,Any}(string(k) => _plain(v) for (k, v) in x)
_plain(x::AbstractVector) = Any[_plain(v) for v in x]
_plain(x) = x
