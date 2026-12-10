# Tutorial Datasets and Preparation Pipeline

The preparation script `prepare.jl` builds the experimental datasets and linguistic models referenced in the [Multilingual Paragraph Search Tutorial](../manual/tutorials/paragraph-search.qmd):

| Corpus Identifier | Source Collection | Language | Document Count | Approximate Paragraph Count |
| :--- | :--- | :--- | ---:| ---:|
| `gutenberg-en` | Project Gutenberg | English | 100 books | ~200,000 |
| `gutenberg-es` | Project Gutenberg | Spanish | 100 books | ~200,000 |
| `gutenberg-pt` | Project Gutenberg | Portuguese | 100 books | ~200,000 |
| `wikipedia-en` | Wikipedia (2023-11-01 dump) | English | 1,000 articles | ~60,000 |

Paragraphs serve as the fundamental unit of retrieval and linguistic profile calibration throughout the benchmark suite.

---

## Execution Instructions

Execute `prepare.jl` from the repository root:

```sh
# Full benchmark dataset preparation (~1 hour execution time)
julia --project=tutorials tutorials/prepare.jl

# Lightweight smoke-test build (~5 minutes execution time)
julia --project=tutorials tutorials/prepare.jl --smoke

# Target specific pipeline stages
julia --project=tutorials tutorials/prepare.jl corpora
julia --project=tutorials tutorials/prepare.jl profiles projects

# Force re-execution of previously completed stages
julia --project=tutorials tutorials/prepare.jl --force
```

### Pipeline Stages

1. **`corpora`**: Downloads raw texts and segments documents into paragraph-delimited JSONL files under `data/`.
2. **`profiles`**: Executes `textsearch fit` to construct `TextProfile` models with LSI embeddings and query-expansion networks under `profiles/`.
3. **`projects`**: Indexes paragraph corpora into persistent `SimilaritySearchEngine` projects under `projects/`. Each project is a tree of `RocksDB.RocksFS` in its own directory, `projects/<corpus>`, and it needs RocksDB.jl 1.2. A project holds the index of its corpus and the `doc_id` of each paragraph. It does not hold the text or the other fields of a paragraph: the tutorial page reads them from the JSONL files under `data/`, by the `doc_id` of each result.

Each stage caches intermediate artifacts to disk, allowing interrupted runs to resume without re-downloading or re-fitting data.

A project built by an earlier version of the engine is not opened by this version: `open_project` raises `CorruptedStorage`. Build the projects again from the corpora and the profiles that are on disk:

```sh
julia -t 8 --project=tutorials tutorials/prepare.jl projects --force
```

A text project holds the appended paragraphs in memory until `index!` writes them. A run of the `projects` stage that stops before it finishes a project leaves that project without items, so build it again with `--force`.

The script writes the counts and the times of each stage to `data/manifest.json`. An entry with times also has the date of the measurement, and the entry of a project has the number of threads and the versions of the packages. The tutorial page prints them.

---

## Environmental Dependencies

- **Local `TextSearch.jl` Repository**: By default located at `../../TextSearch.jl` (or specified via the `TEXTSEARCH_REPO` environment variable).
- **Network Access**: HTTP access to `gutendex.com` and `gutenberg.org` for initial corpus retrieval. Downloaded texts are cached locally under `data/raw/`.

---

## Rendering the Quarto Manual

To render the complete manual locally:

```sh
XDG_RUNTIME_DIR=$(mktemp -d) quarto render manual
```
