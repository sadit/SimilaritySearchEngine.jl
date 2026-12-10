@testset "configuration" begin
    temp_config = tempname() * ".toml"
    config = SimilaritySearchServer.load_config(temp_config)

    @test haskey(config, "paths")
    @test config["paths"]["workdir"] == "./workdir"
    @test config["resources"]["query_threads_pct"] == 80
    @test config["resources"]["batch_threads_pct"] == 20
    # The generated file has the sections and the keys that the server reads, and no other.
    @test sort!(collect(keys(config))) == ["followers", "paths", "resources", "server"]
    @test config["server"]["host"] == "127.0.0.1"
    @test all(section -> issubset(keys(config[section]), SimilaritySearchServer.CONFIG_KEYS[section]), keys(config))

    rm(temp_config, force=true)
end

@testset "the configuration has no section and no key that the server does not read" begin
    ConfigError = SimilaritySearchServer.ConfigError
    function loaded(text)
        path = tempname() * ".toml"
        write(path, text)
        try
            SimilaritySearchServer.load_config(path)
        catch e
            e
        finally
            rm(path, force=true)
        end
    end
    @test loaded("[paths]\nworkdir = \"w\"\n[server]\nport = 9000\n[plugins.P]\npath = \"p.jl\"\n") isa AbstractDict
    @test loaded("") isa AbstractDict

    # The server has no tokens since version 0.3.0: a file with [auth] is refused, with the reason.
    e = loaded("[auth]\nenabled = false\n")
    @test e isa ConfigError && occursin("[auth]", e.msg) && occursin("no authentication", e.msg)
    # The keys that no version read are refused too.
    for (text, word) in (("[search]\nlong_query_policy = \"deny\"\n", "[search]"), ("[paths]\ndatasets = \"d\"\n", "datasets"),
                         ("[paths]\nspool = \"s\"\n", "spool"), ("[paths]\nindices = \"i\"\n", "indices"))
        e = loaded(text)
        @test e isa ConfigError && occursin(word, e.msg) && occursin("does not read", e.msg)
    end
    # A section or a key with a spelling mistake does not leave its default in effect.
    e = loaded("[servr]\nport = 9000\n")
    @test e isa ConfigError && occursin("unknown section [servr]", e.msg)
    e = loaded("[server]\nprot = 9000\n")
    @test e isa ConfigError && occursin("unknown key `prot` of [server]", e.msg) && occursin("host, port", e.msg)
    @test loaded("[server]\nport = 1\nextra = 2\n") isa ConfigError
    @test loaded("server = 5\n") isa ConfigError

    # `serve` prints the error and does not start.
    path = tempname() * ".toml"
    write(path, "[auth]\nenabled = true\n")
    out = tempname()
    code = open(out, "w") do io
        redirect_stdout(() -> SimilaritySearchServer.main_serve(["-c", path, "serve", "--port", "0"]), io)
    end
    printed = read(out, String)
    @test code == 1 && occursin("Error:", printed) && occursin("[auth]", printed)
    rm(path, force=true)
end
