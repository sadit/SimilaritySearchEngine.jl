```@meta
CurrentModule = SimilaritySearchEngine
DocTestSetup = quote
    using SimilaritySearchEngine
end
```

# SimilaritySearchEngine API

## Embedded API

The surface that needs no HTTP: the life of a project, its items, calibration, `allknn`, the
followers of a project, and the events of a project (`observe!`, `on_event`).

```@autodocs
Modules = [SimilaritySearchEngine]
Order   = [:type, :function, :constant]
```

## `Errors`

The typed failures every other module raises: four categories (`InvalidRequest`, `NotFound`,
`ConflictingState`, `StorageFailure`) and the concrete types beneath them. A consumer maps
categories to its own vocabulary -- status codes, exit codes -- rather than reading messages.

```@autodocs
Modules = [SimilaritySearchEngine.Errors]
Order   = [:type, :function, :constant]
```

## `IndexEngine`

The `AbstractSearchEngine` type hierarchy, insertion/search, calibration, and the
concurrency (`ReadWriteLock`/`ContextPool`) and logging (reporters and observers, see
`SimilaritySearch.jl`'s `log.jl`) machinery underneath the embedded API.

```@autodocs
Modules = [SimilaritySearchEngine.IndexEngine]
Order   = [:type, :function, :constant]
```

## `Persistence`

The stores of a project (`EngineStore`, `AdjacencyStore`, `InvertedFileObjectStore`,
`InvertedIndexStore`, `PartitionStore`). Each one is a directory of the project in its tree.

```@autodocs
Modules = [SimilaritySearchEngine.Persistence]
Order   = [:type, :function, :constant]
```

## `Project`

Project-level metadata storage (`ProjectManager`), independent of any search engine.

```@autodocs
Modules = [SimilaritySearchEngine.Project]
Order   = [:type, :function, :constant]
```

## `Tree`

The directory of a project in a tree of `RocksDB.RocksFS`, and the names of its paths
(`PLAN.md` §5.19).

```@docs
SimilaritySearchEngine.Tree
```

```@autodocs
Modules = [SimilaritySearchEngine.Tree]
Order   = [:type, :function, :constant]
```

## `Schema`

The items, the row of an item, and the filter over rows.

```@autodocs
Modules = [SimilaritySearchEngine.Schema]
Order   = [:type, :function, :constant]
```
