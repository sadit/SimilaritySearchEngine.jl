# A project is a directory of a tree of `RocksDB.RocksFS` (PLAN.md §5.19): the names of the
# paths, a project in a tree of the caller, a project that opens its tree, and the files of the
# document vectors.

const RFS = RocksDB.RocksFS
const TREE = SimilaritySearchEngine.Tree

@testset "names of the tree: numbers and escaped strings" begin
    ids = [0, 1, 2, 255, 256, 257, 1000, 65535, 65536, 2^20, Int(typemax(UInt32))]
    names = [TREE.number_name(i) for i in ids]
    @test all(n -> ncodeunits(n) == 10, names)
    # RocksFS keeps the paths in the order of their bytes, so this is what makes the files of a
    # directory come back in the order of their numbers.
    @test issorted(names)
    @test [TREE.parse_number(n) for n in names] == ids
    @test_throws InvalidOption TREE.number_name(-1)
    @test_throws InvalidOption TREE.number_name(Int(typemax(UInt32)) + 1)
    @test_throws CorruptedStorage TREE.parse_number("12")
    @test_throws CorruptedStorage TREE.parse_number("00000000x1")

    @test TREE.escape_name("frankenstein_2") == "frankenstein_5F2"
    @test TREE.escape_name("lang=es") == "lang_3Des"
    @test TREE.escape_name("a.b-c") == "a_2Eb-c"
    @test TREE.escape_name("") == "_"
    @test TREE.escape_name(".") == "_2E" && TREE.escape_name("..") == "_2E_2E"
    @test TREE.escape_name("ñ") == "_C3_B1"
    # Two different strings have different names, and every name is one that RocksFS accepts.
    strings = ["", ".", "..", "_", "_2E", "a/b", "a_2Fb", "a b", "A", "a", "ñ", "n", "doc_2", "doc_20"]
    escaped = TREE.escape_name.(strings)
    # The name of a directory has no dot, and RocksFS accepts it.
    @test allunique(escaped) && all(RFS.isdirname, escaped)
    @test TREE.number_file(42, "json") == "0000000042.json" && TREE.parse_number_file("0000000042.json", "json") == 42
    @test_throws CorruptedStorage TREE.parse_number_file("0000000042.u32", "json")
    @test_throws CorruptedStorage TREE.parse_number_file("0000000042", "json")
end

@testset "a project in a tree of the caller: two projects, a follower and the files of the caller" begin
    mktempworkdir() do workdir
        base = joinpath(workdir, "tree")
        fs = RFS.openfs(base)
        write(fs, "/notes/readme.txt", "of the caller")
        items = [JSON.parse(l) for l in readlines(FRANKENSTEIN_PATH)[1:40]]
        dense_dir, text_dir = "/collections/novel/dense", "/collections/novel/text"

        d = create_project(fs, dense_dir, DenseVectors(Dist.SqL2(); index=Exhaustive()))
        @test d.dataset == "dense" && !d.read_only
        append_items!(d, dense_items(items))
        t = create_project(fs, text_dir, TextDocuments(FitFromCorpus()))
        append_items!(t, text_items(items))
        index!(t)
        f = create_follower(d, "kw", KeywordFollower())
        @test f.position == 40

        # The layout of §5.19.
        @test read(fs, dense_dir * "/layout.txt", String) == "2"
        @test readdir(fs, dense_dir) == ["docid", "fields", "followers", "layout.txt", "rows"]
        @test readdir(fs, text_dir) == ["docid", "docvecs", "fields", "layout.txt", "postings", "rows"]
        @test length(readdir(fs, dense_dir * "/rows")) == 40 && first(readdir(fs, dense_dir * "/rows")) == "0000000001.json"
        @test readdir(fs, dense_dir * "/docid/frankenstein_5F2") == ["0000000002.id"]
        @test readdir(fs, text_dir * "/docvecs") == ["0000000001.dv"]
        @test readdir(fs, dense_dir * "/followers") == ["kw"]
        @test "fields" in readdir(fs, dense_dir * "/followers/kw")
        # The mapped files are outside the tree, at the path of the project. A text project has none.
        mapped = joinpath(base * ".mapped", "collections", "novel")
        @test isfile(joinpath(mapped, "dense", "dense_vectors.mmapdb"))
        @test !ispath(joinpath(mapped, "text"))

        q = Float32.(items[7]["vector"])
        dense_hits(h) = [(r._id, r.doc_id) for r in search(h, q, 5)]
        text_hits(h) = [(r._id, r.doc_id) for r in ftsearch(h, items[7]["text"], 5)]
        before_dense, before_text = dense_hits(d), text_hits(t)
        @test first(before_dense) == (7, "frankenstein_7") && first(before_text) == (7, "frankenstein_7")

        # `create_project` writes over nothing, and the directory of a project is checked.
        @test_throws InvalidOption create_project(fs, dense_dir, DenseVectors())
        @test_throws InvalidOption create_project(fs, "/notes", DenseVectors())
        @test_throws InvalidOption create_project(fs, "/", DenseVectors())
        @test_throws InvalidOption create_project(fs, "collections/x", DenseVectors())
        @test_throws InvalidOption create_project(fs, "/a b", DenseVectors())
        @test_throws InvalidOption create_project(fs, "/collections/v1.2", DenseVectors())   # a directory has no dot
        @test_throws InvalidOption open_project(fs, "/collections/")
        # `open_project` creates nothing.
        @test_throws UnknownProject open_project(fs, "/collections/novel/absent")
        @test readdir(fs, "/collections/novel") == ["dense", "text"]
        @test_throws CorruptedStorage open_project(fs, "/notes")          # files, and no mark of a project

        close_project!(d)
        close_project!(t)
        @test isopen(fs)                                                   # the tree is of the caller
        @test read(fs, "/notes/readme.txt", String) == "of the caller"

        d = open_project(fs, dense_dir)
        t = open_project(fs, text_dir)
        @test dense_hits(d) == before_dense && text_hits(t) == before_text
        @test open_follower(d, "kw").position == 40
        @test only(followers(d)).name == "dense/kw"
        @test !compact_project!(d; force=true)                             # the owner of the tree compacts it
        close_project!(d)
        close_project!(t)

        # A project of another layout is refused, the layout before (1, without the field `rows`) too.
        for old in ("0", "1")
            write(fs, text_dir * "/layout.txt", old)
            @test_throws CorruptedStorage open_project(fs, text_dir)
        end
        write(fs, text_dir * "/layout.txt", "2")
        close(fs)

        # A read-only tree gives a read-only project.
        ro = RFS.openfs(base; readonly=true)
        d = open_project(ro, dense_dir)
        @test d.read_only && dense_hits(d) == before_dense
        @test_throws UnsupportedOperation create_project(ro, "/collections/other", DenseVectors())
        @test_throws UnsupportedOperation delete_project!(ro, dense_dir)
        close_project!(d)
        t = open_project(ro, text_dir)
        @test t.read_only && text_hits(t) == before_text
        close_project!(t)
        close(ro)

        # `delete_project!` removes one project and its mapped files, and nothing else.
        fs = RFS.openfs(base)
        delete_project!(fs, dense_dir)
        @test readdir(fs, "/collections/novel") == ["text"]
        @test !ispath(joinpath(mapped, "dense"))
        @test_throws UnknownProject delete_project!(fs, dense_dir)
        @test_throws UnknownProject open_project(fs, dense_dir)
        d = create_project(fs, dense_dir, DenseVectors(Dist.SqL2(); index=Exhaustive()))
        append_items!(d, dense_items(items[1:5]))
        @test length(search(d, q, 10)) == 5 && isempty(followers(d))
        close_project!(d)

        # The engine makes no mount point. The owner of the tree can make one for a directory of
        # a project before the project is created. RocksFS keeps a mount point after its files
        # are removed, and mount points without files are no project.
        @test isempty(RFS.mounts(fs))
        delete_project!(fs, text_dir)
        RFS.mount!(fs, text_dir * "/postings")
        @test isdir(fs, text_dir)
        @test_throws UnknownProject open_project(fs, text_dir)
        @test_throws UnknownProject delete_project!(fs, text_dir)
        t = create_project(fs, text_dir, TextDocuments(FitFromCorpus()))
        append_items!(t, text_items(items[1:5]))
        index!(t)
        @test first(ftsearch(t, items[3]["text"], 1)).doc_id == "frankenstein_3"
        close_project!(t)
        @test RFS.mounts(fs) == [text_dir * "/postings"] && !isempty(readdir(fs, text_dir * "/postings"))
        delete_project!(fs, text_dir)
        @test RFS.mounts(fs) == [text_dir * "/postings"] && isempty(readdir(fs, text_dir * "/postings"))
        @test_throws UnknownProject open_project(fs, text_dir)
        @test read(fs, "/notes/readme.txt", String) == "of the caller"
        close(fs)
    end
end

@testset "a project that opens its tree: /project, its mapped files, delete_project!" begin
    mktempworkdir() do workdir
        items = [JSON.parse(l) for l in readlines(FRANKENSTEIN_PATH)[1:10]]
        h = create_project(workdir, "own", DenseVectors(Dist.SqL2(); index=Exhaustive()))
        @test h.dataset == "own"
        append_items!(h, dense_items(items))
        @test compact_project!(h)
        close_project!(h)
        @test !isopen(h.project.dir.fs)                                    # the project closed its tree

        fs = RFS.openfs(joinpath(workdir, "own"); readonly=true)
        @test readdir(fs, "/") == ["project"]
        @test read(fs, "/project/layout.txt", String) == "2"
        close(fs)
        @test isfile(mapped_file(workdir, "own", "dense_vectors.mmapdb"))

        @test_throws InvalidOption create_project(workdir, "own", DenseVectors())
        h = open_project(workdir, "own")                                   # the refused call left the project as it was
        @test length(search(h, Float32.(items[3]["vector"]), 10)) == 10
        close_project!(h)

        # `open_project` creates nothing, for writing or for reading.
        @test_throws UnknownProject open_project(workdir, "absent")
        @test_throws UnknownProject open_project(workdir, "absent"; read_only=true)
        @test !ispath(joinpath(workdir, "absent"))

        delete_project!(workdir, "own")
        @test !ispath(joinpath(workdir, "own")) && !ispath(joinpath(workdir, "own.mapped"))
        @test_throws UnknownProject delete_project!(workdir, "own")
        @test_throws UnknownProject open_project(workdir, "own")
    end
end

@testset "a doc_id with any characters is found, and only its own items" begin
    mktempworkdir() do workdir
        doc_ids = ["a/b c=ñ", ".", "..", "_", "doc_2", "doc_20", "with space", "MAYÚS", "mayús", "v1.2.json", repeat("x", 300)]
        h = create_project(workdir, "ids", DenseVectors(Dist.SqL2(); index=Exhaustive()))
        append_items!(h, [DenseItem(Float32[i, 1, 0, 0]; doc_id=id) for (i, id) in enumerate(doc_ids)])
        append_items!(h, [DenseItem(Float32[99, 1, 0, 0]; doc_id="doc_2")])    # a doc_id is not unique
        close_project!(h)
        h = open_project(workdir, "ids")
        for (i, id) in enumerate(doc_ids)
            found = fetch_items(h, [id])
            @test [it._id for it in found] == (id == "doc_2" ? [i, 12] : [i])
            @test all(it -> it.doc_id == id, found)
        end
        @test isempty(fetch_items(h, ["doc"])) && isempty(fetch_items(h, ["doc_200"]))
        close_project!(h)
    end
end

@testset "document vectors are saved in files of at most 1,024 documents" begin
    mktempworkdir() do workdir
        P = SimilaritySearchEngine.Persistence
        @test P.DOCVECS_PER_FILE == 1024
        # 2,500 documents. Each one has a word of each of three lists, by the digits of its
        # number in base 26, so every bag of words is of one document. The words are letters
        # only, because a text configuration writes every run of digits as one "0". Every word
        # is in the first 2,100 documents, which fit the vocabulary.
        word(prefix, d) = string(prefix, Char('a' + d ÷ 26), Char('a' + d % 26), "x")
        text(i) = (ds = digits(i; base=26, pad=3); "documento $(word("p", ds[1])) $(word("q", ds[2])) $(word("r", ds[3]))")
        texts = [text(i) for i in 1:2500]
        @test allunique(texts)
        items = [TextItem(t; doc_id="d$i") for (i, t) in enumerate(texts)]

        h = create_project(workdir, "dv", TextDocuments(FitFromCorpus()))
        append_items!(h, items[1:2100])
        index!(h)
        docvecs = "/project/docvecs"
        @test readdir(h.project.dir.fs, docvecs) == ["0000000001.dv", "0000001025.dv", "0000002049.dv"]
        # A later block starts a new file: no file is written twice.
        append_items!(h, items[2101:2500])
        index!(h)
        @test readdir(h.project.dir.fs, docvecs) == ["0000000001.dv", "0000001025.dv", "0000002049.dv", "0000002101.dv"]
        probes = (1, 1024, 1025, 2048, 2049, 2100, 2101, 2500)
        for i in probes
            hit = first(ftsearch(h, texts[i], 1))
            @test hit.doc_id == "d$i" && hit._id == i
        end
        close_project!(h)

        h = open_project(workdir, "dv")
        @test length(h.engine.backend.index) == 2500
        for i in probes
            hit = first(ftsearch(h, texts[i], 1))
            @test hit.doc_id == "d$i" && hit._id == i
        end
        # A file that does not continue the one before is refused: a document vector under the
        # wrong id would change the scores without an error.
        store = SimilaritySearchEngine._invfile_store(h.project)
        bytes = TREE.read_file(store.docvecs, "0000002101.dv")
        TREE.batch(store.docvecs) do b
            TREE.remove!(b, store.docvecs, "0000002101.dv")
            TREE.write!(b, store.docvecs, "0000002102.dv", bytes)
        end
        @test_throws CorruptedStorage P.load_invfile_docvecs(store)
        close_project!(h)
    end
end
