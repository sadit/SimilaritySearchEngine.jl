"""
    Connection(url="http://127.0.0.1:8080"; read_idle_timeout=60)

The address of a `similarity-search-serve` process.

`url` is the root of the server, without `/api/v1`. `read_idle_timeout` is the number of seconds
the client waits without receiving data, and `0` waits without a limit. A calibration or a large
append can take minutes.

The server has no authentication, and the client sends no credentials: the server answers every
request that reaches its port. It listens on `127.0.0.1`, and an application or a reverse proxy
in front of it decides who can call it. Until the version 0.3.0 of the server, a `Connection`
took a `token`.

A `Connection` is a value: it holds no socket. HTTP.jl keeps a pool of connections for every
request of the process.
"""
struct Connection
    url::String
    headers::Vector{Pair{String,String}}
    read_idle_timeout::Int
end

Connection(url::AbstractString="http://127.0.0.1:8080"; read_idle_timeout::Integer=60) =
    Connection(rstrip(String(url), '/'), Pair{String,String}["Content-Type" => "application/json"], Int(read_idle_timeout))

Base.show(io::IO, c::Connection) = print(io, "Connection(", repr(c.url), ")")

"""
    request(conn, method, path; body=nothing, query=nothing) -> Union{Nothing,JSON.Object}

Sends one request to `conn.url * path`, with `body` encoded as JSON. Returns the parsed body of a
2xx response, or `nothing` when the body is empty. Any other status raises the error that
[`response_error`](@ref) selects.
"""
function request(conn::Connection, method::String, path::String; body=nothing, query=nothing)
    payload = body === nothing ? UInt8[] : JSON.json(body)
    resp = HTTP.request(method, conn.url * path, conn.headers, payload; query,
                        status_exception=false, read_idle_timeout=conn.read_idle_timeout)
    200 <= resp.status < 300 || throw(response_error(resp.status, resp.body))
    isempty(resp.body) && return nothing
    return JSON.parse(resp.body)
end

"The path of a route of dataset `id`, with the id escaped."
dataset_path(id::AbstractString, rest::AbstractString="") = "/api/v1/datasets/" * HTTP.escapeuri(id) * rest
