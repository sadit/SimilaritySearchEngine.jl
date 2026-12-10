# Configuration handling

"""
    generate_default_config() -> String

Generates a default TOML configuration with explanatory comments.

# Returns
- `String`: The default configuration content as a string.
"""
function generate_default_config()
    return """
# SimilaritySearchServer Configuration File
# This file contains all possible instance startup configurations.

# The server reads the sections and the keys of this file, and it refuses to start with a
# section or a key that it does not read.
#
# The server has no authentication: it answers every request that reaches its port. Keep it on
# 127.0.0.1, and put an application or a reverse proxy that authenticates its callers in front
# of it.

[paths]
# Base working directory (relative to the execution directory or absolute). The datasets are
# in <workdir>/datasets and the jobs in <workdir>/jobs.
workdir = "./workdir"

[resources]
# How this server's threads are divided between answering queries and executing jobs.
#
# A job (allknn, fft, neardup, hsp, searchbatch, closestpair, build, dump, load) runs as its
# own process, so the reserved share is spent as a number of processes and a number of threads
# each: at most 4 jobs at once, each with `floor(threads * batch_threads_pct / 100) / 4`
# threads, and never more than the share in total. The rest of the threads stay with the
# server, which answers queries on them. `serve` prints the resulting numbers when it starts.
#
# Percentage of threads dedicated to live queries (0-100)
query_threads_pct = 80
# Percentage of threads dedicated to batch or heavy jobs. This is the one that applies when
# both are present and they do not add up to 100.
batch_threads_pct = 20
# How many searches may run at once. 0 derives it from the split above: the threads not
# reserved for jobs. A request that arrives when every slot is taken waits for one; `/metrics`
# reports how many are running, how many are waiting, and the time spent waiting, which is
# what says whether this bound is ever reached.
max_concurrent_queries = 0

[followers]
# How often, in seconds, the server looks for followers with a periodic policy whose period
# has passed or whose lag has reached its number of items, and processes them. A follower with
# the policy on_index is processed in the request that writes its leader instead.
check_seconds = 10

# Plugins: Julia modules that add key sources and kinds of follower. serve loads them when it
# starts, before it opens any dataset, and does not start when one cannot be loaded. The name of
# a table is the name of the module.
#
# [plugins.Decades]
# path = "plugins/decades.jl"   # a file that defines `module Decades`, relative to this file
# package = "Decades"           # or a package of the active environment: one of the two
#
# [plugins.Decades.settings]    # optional; passed to Decades.setup(settings)
# labels = "short"

[server]
# Listen address. The server has no authentication, so every route is open on this address:
# serve writes a warning when it is not a loopback address.
host = "127.0.0.1"
# Server port
port = 8080
# A response is compressed with gzip when the request accepts it (Accept-Encoding: gzip) and
# its body has at least gzip_min_bytes bytes. The Julia and the Python clients accept gzip.
gzip = true
gzip_min_bytes = 1024
"""
end

"""
    ConfigError(msg)

A configuration file that the server does not accept: a section or a key that it does not read,
or a value of another type. `serve` prints the message and does not start.
"""
struct ConfigError <: Exception
    msg::String
end
Base.showerror(io::IO, e::ConfigError) = print(io, e.msg)

"""
    CONFIG_KEYS

The sections of the configuration file and the keys of each one that the server reads.
`[plugins]` holds one table per plugin, which `Server.load_plugins!` checks.
"""
const CONFIG_KEYS = Dict{String,Tuple}(
    "paths" => ("workdir",),
    "resources" => ("query_threads_pct", "batch_threads_pct", "max_concurrent_queries"),
    "followers" => ("check_seconds",),
    "server" => ("host", "port", "gzip", "gzip_min_bytes"),
)

"""
    REMOVED_CONFIG

The sections and the keys that an earlier configuration file can have and that this version
does not read, each with the reason. A key is written `section.key`.
"""
const REMOVED_CONFIG = Dict{String,String}(
    "auth" => "the server has no tokens and no authentication since version 0.3.0. It answers every request that " *
              "reaches its port: keep it on 127.0.0.1, behind an application or a reverse proxy that authenticates " *
              "its callers. Remove the section [auth]",
    "search" => "no version of the server read [search] long_query_policy. Remove the section [search]",
    "paths.datasets" => "the datasets are in <workdir>/datasets. Remove the key",
    "paths.indices" => "a dataset holds its own index. Remove the key",
    "paths.spool" => "the jobs are in <workdir>/jobs. Remove the key",
)

"""
    check_config(config::AbstractDict, path) -> config

Raises [`ConfigError`](@ref) when `config`, the parsed file `path`, has a section or a key that
the server does not read ([`CONFIG_KEYS`](@ref)). The server ignores nothing of its
configuration: a key with a spelling mistake would otherwise leave its default in effect
without an error. The message of a section or a key of [`REMOVED_CONFIG`](@ref) says why it is
not read.
"""
function check_config(config::AbstractDict, path::AbstractString)
    for section in sort!(collect(String, keys(config)))
        section == "plugins" && continue
        haskey(REMOVED_CONFIG, section) &&
            throw(ConfigError("$path has the section [$section], which this version does not read: $(REMOVED_CONFIG[section])"))
        haskey(CONFIG_KEYS, section) || throw(ConfigError("$path has the unknown section [$section]; the sections are " *
            join(("[$k]" for k in sort!(vcat(collect(keys(CONFIG_KEYS)), "plugins"))), ", ")))
        table = config[section]
        table isa AbstractDict || throw(ConfigError("$path: [$section] must be a table"))
        for key in sort!(collect(String, keys(table)))
            key in CONFIG_KEYS[section] && continue
            haskey(REMOVED_CONFIG, "$section.$key") &&
                throw(ConfigError("$path has the key `$key` of [$section], which this version does not read: " *
                                  REMOVED_CONFIG["$section.$key"]))
            throw(ConfigError("$path has the unknown key `$key` of [$section]; its keys are $(join(CONFIG_KEYS[section], ", "))"))
        end
    end
    return config
end

"""
    load_config(path::String) -> Dict

Loads the TOML configuration from the given path, and checks it with [`check_config`](@ref).
If the file does not exist, it generates a default one.

# Arguments
- `path::String`: Path to the TOML configuration file.

# Returns
- `Dict`: The parsed TOML configuration dictionary.
"""
function load_config(path::String)
    if !isfile(path)
        println("Configuration file not found at ", path, ". Generating default configuration.")
        # Ensure directory exists if needed
        dir = dirname(path)
        if dir != "" && !isdir(dir)
            mkpath(dir)
        end
        open(path, "w") do io
            write(io, generate_default_config())
        end
    end

    return check_config(TOML.parsefile(path), path)
end
