# Benchmarks

## The Storage of a Project

`storage.jl` measures what depends on how a project is stored: the time to build it, to open
it, to query it, to read its rows and to append to it, and its size on disk. It measures a text
project and a dense project. The design `PLAN.md §5.19` uses it to compare two versions of the
engine.

The script calls only the public API of the engine: `create_project`, `open_project`,
`append_items!`, `index!`, `ftsearch`, `search`, `fetch_items`, `delete_item!` and
`close_project!`. The same script therefore runs on two versions of the engine, and their
results can be compared.

### How to Run It

```sh
julia --project=benchmarks -e 'using Pkg; Pkg.instantiate()'
julia --project=benchmarks -t 8 benchmarks/storage.jl WORKDIR TEXTS.jsonl \
    --vectors VECTORS.f32 --dim 1024 --language es
```

- `WORKDIR` is a directory for the projects of the benchmark. The script creates the datasets
  `bench_text` and `bench_dense` in it. It stops if one of them exists.
- `TEXTS.jsonl` has one JSON object per line, with `text` and, optionally, `doc_id`.
- `--vectors` is a file of `Float32` values, little-endian, one vector after another. `--dim`
  is the dimension of the vectors. Without `--vectors`, the dense project is not measured.
- `--language` is the language of the text configuration. The default is `en`.
- `--queries` is the number of queries of each kind. The default is 200.
- `--runs` is the number of times that each project is opened. The default is 5.
- `--block` is the number of items of a block of the build. The default is 10,000.
- `--holdout` is the number of items that the build does not use. The default is 5,000, and it
  is also the minimum: the appends use them.
- `--out` is the JSON file of the results. The default is `WORKDIR/storage-results.json`.

The script prints a table in Markdown. The JSON file has every number, the date, the version
of Julia, the versions of the engine, SimilaritySearch, TextSearch and RocksDB, the number of
threads and the arguments.

`benchmarks/Project.toml` takes the engine from this repository, by path.
`benchmarks/Manifest.toml` is not committed.

### What It Measures

The text project is `TextDocuments(FitFromCorpus(TextConfig(language=L); min_ndocs=3))`, with
the BM25 index. The first `index!` fits the profile from the first block. The dense project is
`DenseVectors(Dist.Cosine(); index=Exhaustive(), storage=Float32Vectors())`. The `doc_id` of a
vector is `v` and its position in the file.

| row | what is measured |
|---|---|
| build | `append_items!` and `index!` for each block, over all the items except the last `--holdout`. The first block of the text project is also reported alone, because it includes the fit of the profile. |
| `close_project!` | the close after the build, which compacts the storage |
| disk | the bytes of the directory of the dataset, and of the directories `<dataset>.mapped` and `<dataset>.followers` beside it when they exist. The files `*.mmapdb` are counted as mapped files. "Allocated" is the space that the file system reserved for them: a mapped file is created larger than its contents. |
| open | `open_project(...; read_only=true)`, `--runs` times. One open before them is not measured. The files are then in the page cache. |
| `ftsearch` | `--queries` queries with `k = 10`. A query is 8 consecutive words from the middle of a text of the project. The texts are taken at a fixed step. The first 10 queries run once before the measure. One row uses the default `QueryPolicy`. The other row uses `QueryPolicy(correction=:off, expansion=false)`. |
| `search` | `--queries` vectors of the project as queries, taken at a fixed step, with `k = 10` |
| `fetch_items` | 20 lists of 100 identifiers, chosen with a fixed seed. One row uses `_id`s. The other row uses `doc_id`s. |
| append | 5 batches of 1,000 items of the holdout. Each batch is one `append_items!` and one `index!`, on a project opened for writing. |
| `delete_item!` | 100 identifiers chosen with a fixed seed, without the repeated ones. The row is the total time. |

A time with "p90" is a median, with the 90th percentile in parentheses.

### Results

Engine 0.3.0, measured on 2026-12-10 with SimilaritySearch 1.6.14, TextSearch 1.3.1, RocksDB 1.1.0,
Julia 1.13.3 and 8 threads. The machine has two Xeon processors and an XFS disk, and other
processes were running on it. The texts were 342,668 parts of legal documents in Spanish, with
1.25 GB of JSONL, and `--language es`. The vectors were 79,389 vectors of dimension 1,024. The
other options had their defaults. The script ran twice. A cell with two values has the value of
each run, and a cell with one value had the same value in both runs. The two rows "allocated"
were measured in the second run only. One run takes 6 min 7 s to 6 min 29 s.

| measure | text project | dense project |
|---|---:|---:|
| items built | 337,668 | 74,389 |
| build: `append_items!` and `index!` in blocks of 10,000 | 108.3 s; 106.2 s | 1.8 s; 2.1 s |
| build: the first block, with the fit of the profile | 10.9 s; 11.3 s |  |
| build: `close_project!` | 10.1 s; 9.5 s | 0.1 s |
| disk after the build, mapped files | 0.0 MB | 512.0 MB |
| disk after the build, mapped files, allocated | 0.0 MB | 290.6 MB |
| disk after the build, the rest | 700.4 MB | 1.4 MB |
| open read-only, median of 5 | 4,592.4 ms; 5,077.2 ms | 174.7 ms; 192.0 ms |
| `ftsearch`, default policy, median per query | 259.8 ms; 288.5 ms |  |
| `ftsearch`, no correction and no expansion, median per query | 261.0 ms; 310.6 ms |  |
| `search`, median per query |  | 106.8 ms; 111.7 ms |
| `fetch_items` of 100 `_id`s, median | 1.59 ms; 1.63 ms | 0.57 ms; 0.81 ms |
| `fetch_items` of 100 `doc_id`s, median | 4.93 ms; 4.91 ms | 1.79 ms; 2.51 ms |
| append 1,000 items and `index!`, median of 5 | 1,520.8 ms; 1,562.0 ms | 12.2 ms; 12.1 ms |
| `delete_item!` of 100 items, total | 2,381.8 ms; 2,361.1 ms | 17.2 ms; 17.0 ms |
| `close_project!` after the appends | 5.5 s; 6.1 s | 0.1 s |
| disk after the appends, mapped files, allocated | 0.0 MB | 310.1 MB |
| disk after the appends, the rest | 410.4 MB | 1.5 MB |

Engine 0.4.0, which stores a project as a directory of a tree (`PLAN.md §5.19`), measured on
2026-12-10 on the same machine, with the same data, options and versions of the other packages.
The script ran twice with the final layout, in which the directories of large values are mount
points. Between the two runs the lookup of a `doc_id` changed from two walks of keys to one:
the row of `doc_id`s has the value of each run, and the second value is of the final code. One
run takes 5 min 50 s to 5 min 54 s.

| measure | text, 0.3.0 | text, 0.4.0 | dense, 0.3.0 | dense, 0.4.0 |
|---|---:|---:|---:|---:|
| build: `append_items!` and `index!` in blocks of 10,000 | 108.3 s; 106.2 s | 121.0 s; 122.0 s | 1.8 s; 2.1 s | 2.5 s; 2.5 s |
| build: the first block, with the fit of the profile | 10.9 s; 11.3 s | 11.3 s; 10.1 s | | |
| build: `close_project!` | 10.1 s; 9.5 s | 8.2 s; 8.3 s | 0.1 s | 0.1 s |
| disk after the build, without the mapped files | 700.4 MB | 341.3 MB | 1.4 MB | 1.3 MB |
| open read-only, median of 5 | 4,592 ms; 5,077 ms | 2,961 ms; 2,773 ms | 175 ms; 192 ms | 145 ms; 156 ms |
| `ftsearch`, default policy, median per query | 259.8 ms; 288.5 ms | 238.9 ms; 235.7 ms | | |
| `search`, median per query | | | 106.8 ms; 111.7 ms | 102.5 ms; 99.4 ms |
| `fetch_items` of 100 `_id`s, median | 1.59 ms; 1.63 ms | 1.83 ms; 1.74 ms | 0.57 ms; 0.81 ms | 0.76 ms; 0.71 ms |
| `fetch_items` of 100 `doc_id`s, median | 4.93 ms; 4.91 ms | 7.84 ms; 5.16 ms | 1.79 ms; 2.51 ms | 4.07 ms; 1.93 ms |
| append 1,000 items and `index!`, median of 5 | 1,521 ms; 1,562 ms | 2,068 ms; 2,138 ms | 12.2 ms; 12.1 ms | 22.9 ms; 23.3 ms |
| `delete_item!` of 100 items, total | 2,382 ms; 2,361 ms | 2,252 ms; 2,185 ms | 17.2 ms; 17.0 ms | 17.7 ms; 17.5 ms |
| `close_project!` after the appends | 5.5 s; 6.1 s | 6.5 s; 5.8 s | 0.1 s | 0.1 s |
| disk after the appends, without the mapped files | 410.4 MB | 346.1 MB | 1.5 MB | 1.0 MB |

The mapped files of the dense project have the same sizes in both versions. In 0.4.0 the build
of the text project takes 13 % more, and an append of 1,000 items takes 34 % to 39 % more on
the text project and about 11 ms more on the dense project: RocksFS checks the path of each
file that it writes. The open of the text project takes 35 % to 45 % less, and the text project
has half the size after the build.

A first run of 0.4.0, without mount points, did not finish in 30 minutes. From the fifth block
on, a block of the text build took 36 to 140 s, against 3 s. RocksFS checks that a new file is
not a directory with a seek, and the seek read the blocks of the posting lists and of the
document vectors, which had megabytes. With `postings` and `docvecs` as mount points, each in a
column family of its own, the seek reads the keys of the rows only.

Engine 0.4.0 on RocksDB.jl 1.2.0, measured on 2026-12-10 on the same machine and data. In
RocksFS 1.2 a name says whether a path is a file or a directory, and a write reads nothing
from the base. The two tables above are of RocksFS 1.1, which checked each write. The script
ran twice with the directories of large values as mount points, and twice without mount
points, which is the final layout: the engine makes no mount point.

| measure | text, 0.3.0 | text, mount points | text, final | dense, 0.3.0 | dense, final |
|---|---:|---:|---:|---:|---:|
| build: `append_items!` and `index!` in blocks of 10,000 | 108.3 s; 106.2 s | 120.6 s; 114.3 s | 119.1 s; 119.8 s | 1.8 s; 2.1 s | 2.0 s; 1.5 s |
| build: `close_project!` | 10.1 s; 9.5 s | 7.8 s; 8.9 s | 15.2 s; 13.3 s | 0.1 s | 0.1 s |
| disk after the build, without the mapped files | 700.4 MB | 341.5 MB | 341.6 MB | 1.4 MB | 1.2 MB |
| open read-only, median of 5 | 4,592 ms; 5,077 ms | 2,824 ms; 2,860 ms | 2,809 ms; 2,946 ms | 175 ms; 192 ms | 164 ms; 164 ms |
| `ftsearch`, default policy, median per query | 259.8 ms; 288.5 ms | 257.9 ms; 219.4 ms | 215.4 ms; 233.6 ms | | |
| `search`, median per query | | | | 106.8 ms; 111.7 ms | 100.0 ms; 100.7 ms |
| `fetch_items` of 100 `_id`s, median | 1.59 ms; 1.63 ms | 2.17 ms; 1.68 ms | 1.78 ms; 1.94 ms | 0.57 ms; 0.81 ms | 0.79 ms; 0.77 ms |
| `fetch_items` of 100 `doc_id`s, median | 4.93 ms; 4.91 ms | 6.10 ms; 5.04 ms | 4.77 ms; 4.94 ms | 1.79 ms; 2.51 ms | 2.01 ms; 1.97 ms |
| append 1,000 items and `index!`, median of 5 | 1,521 ms; 1,562 ms | 2,111 ms; 1,932 ms | 1,844 ms; 2,003 ms | 12.2 ms; 12.1 ms | 11.1 ms; 12.7 ms |
| `delete_item!` of 100 items, total | 2,382 ms; 2,361 ms | 2,216 ms; 2,365 ms | 2,509 ms; 1,984 ms | 17.2 ms; 17.0 ms | 17.0 ms; 18.0 ms |
| `close_project!` after the appends | 5.5 s; 6.1 s | 6.5 s; 6.7 s | 12.4 s; 11.6 s | 0.1 s | 0.1 s |
| disk after the appends, without the mapped files | 410.4 MB | 346.4 MB | 346.4 MB | 1.5 MB | 1.1 MB |

Without the checks of RocksFS 1.1, the mount points change one measure: `close_project!`,
which compacts the tree, takes about half the time with them. The reads and the writes take
the same time with and without them, within the difference between two runs. An append to the
dense project takes the time of 0.3.0 again. The build of the text project takes 11 % to 13 %
more than in 0.3.0, and an append to it 18 % to 32 % more. The checks of RocksFS are not the
cause, and the cause is not found yet.

Three things in the numbers of 0.3.0 are not explained yet:

- The text project has 700.4 MB after the `close_project!` of the build, and 410.4 MB after the
  second `close_project!`, which follows 5,000 more items and 100 deletions. Both calls compact
  the storage.
- A `delete_item!` of the text project takes 24 ms, and a `delete_item!` of the dense project
  takes 0.17 ms. The deletions of the text project run after the five appends.
- The mapped file of the dense project has 512.0 MB, and the file system reserved 290.6 MB for
  it after the build. The vectors of the 74,389 items have 290.6 MB.
