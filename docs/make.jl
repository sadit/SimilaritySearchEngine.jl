using Documenter, SimilaritySearchEngine, SimilaritySearchServer, SimilaritySearchClient
using Documenter: Remotes
using SimilaritySearchEngine: Errors, Schema, Project, IndexEngine, Persistence

# One site for one repository, assembled by publish-docs.sh:
#
#     /       the Quarto manual (manual/), prose for both packages
#     /api/   this reference, generated from the docstrings of both packages
#
# GitHub Pages serves one site per repository, so the two packages share it; the structure
# above is what makes that a feature rather than an accident. Hence `canonical` pointing at
# the subdirectory this build is mounted under, and hence no `deploydocs()` call: Documenter's
# deployment writes its own redirect at the branch root, which is where the manual's landing
# page lives now. publish-docs.sh is the one publishing path.
makedocs(;
    modules=[SimilaritySearchEngine, Errors, Schema, SimilaritySearchEngine.Tree, Project, IndexEngine, Persistence,
             SimilaritySearchServer, SimilaritySearchServer.Server, SimilaritySearchServer.Jobs,
             SimilaritySearchServer.Executors, SimilaritySearchServer.Telemetry,
             SimilaritySearchServer.DatasetTree,
             SimilaritySearchClient],
    authors="Eric S. Tellez",
    # A `Remotes.Remote`, not the equivalent URL template. Both produce the same "Edit on
    # GitHub" links per docstring, but a bare string tells Documenter nothing about where the
    # repository itself lives, so it cannot build the navbar's own repository link and says so
    # on every build. The object states host, owner and name once, and both uses follow.
    repo=Remotes.GitHub("sadit", "SimilaritySearchEngine.jl"),
    sitename="SimilaritySearchEngine.jl",
    format=Documenter.HTML(;
        prettyurls=get(ENV, "CI", nothing) == "true",
        canonical="https://sadit.github.io/SimilaritySearchEngine.jl/api",
        assets=String[],
        # engine.md holds every docstring of the engine on one page, so that a link such as
        # engine.html#SimilaritySearchEngine.IndexEngine.SparseVectors keeps working. The
        # docstrings of the project specs (issue #2) made it 500.5 KiB on 2026-11-21.
        size_threshold=700_000,
        size_threshold_warn=300_000,
        # The search index holds every docstring of the three packages. The follower functions
        # of the Julia client (issue #5) made it 503.4 KiB on 2026-11-23, over the default
        # warning size of 500 KiB.
        search_size_threshold_warn=600_000,
    ),
    pages=[
        "Home" => "index.md",
        "Engine API" => "engine.md",
        "Server API" => "server.md",
        "Julia client API" => "client.md",
        # No entry for the manual: Documenter validates `pages` as file paths and rejects a
        # URL ("'https:/…/manual/' is not an existing page!"), so the links to it live in
        # index.md instead, which the sidebar always reaches as "Home".
    ],
    doctest=false,
    warnonly=true
)
