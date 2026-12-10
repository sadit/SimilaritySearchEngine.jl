# The partitions of a dense leader (CHANGELOG.md §5.10, §5.11). Part of `IndexEngine`: the structures
# live in memory, and a partition follower reads and writes them through `Persistence`.
#
# A partition is a `SubDatabase` of the vectors of the index of the leader: its `map` is the
# sorted list of the `_id`s of its members. A search scans that `SubDatabase`. A partition has no
# graph (CHANGELOG.md §5.18): a collection that needs one has it over all its items.

export DensePartitions, new_partitions, restore_partition!, add_new_partition_members!, search_partition_live

"""
    new_partitions() -> DensePartitions

An empty set of partitions, for a partition follower of a dense leader (CHANGELOG.md §5.11).
"""
new_partitions() = DensePartitions(Dict{UInt32,Vector{UInt32}}(), ContextPool(_search_context(GenericContext)))

# The database the partitions are views of: every staged vector of a graph project, every
# indexed vector of an exact one.
_parent_database(engine::DenseEngine) = database(engine.backend.index)
_distance(engine::DenseEngine) = SimilaritySearch.distance(engine.backend.index)

"""
    add_new_partition_members!(engine::DenseEngine, parts::DensePartitions, first_id::Integer, members::AbstractVector)
        -> Nothing

Appends the ids `first_id`, `first_id + 1`, ... to their partitions in `parts`: `members[i]`
holds the partition numbers of id `first_id + i - 1`. Ids grow, so each list stays sorted. An id
that its partition already ends with or exceeds is skipped. Adding the same ids twice therefore
gives the same partitions, which a follower needs when it repeats a block (CHANGELOG.md §5.11). It
runs under the write lock of `engine`, whose vectors the partitions are views of.
"""
function add_new_partition_members!(engine::DenseEngine, parts::DensePartitions, first_id::Integer,
                                    members::AbstractVector)
    write_lock(engine.lock) do
        for (i, nums) in enumerate(members)
            id = UInt32(first_id + i - 1)
            for num in nums
                ids = get!(Vector{UInt32}, parts.parts, UInt32(num))
                (isempty(ids) || id > ids[end]) && push!(ids, id)
            end
        end
    end
    return nothing
end

"""
    restore_partition!(parts::DensePartitions, number::Integer, ids::Vector{UInt32}) -> Vector{UInt32}

Sets the members of partition `number` when a follower is opened: `ids`, sorted.
"""
restore_partition!(parts::DensePartitions, number::Integer, ids::Vector{UInt32}) = (parts.parts[UInt32(number)] = ids)

"""
    search_partition_live(engine::DenseEngine, parts::DensePartitions, number::UInt32, query, k::Int)
        -> (id=..., dist=..., deleted=..., distance_evaluations=...)

[`search_live`](@ref) over partition `number` of `parts`, with an exact scan of its members. The
ids returned are `_id`s. A partition that is in the table and has no indexed member returns no
result.
"""
function search_partition_live(engine::DenseEngine, parts::DensePartitions, number::UInt32, query, k::Int)
    read_lock(engine.lock) do
        members = get(parts.parts, number, nothing)
        members === nothing && return (id=UInt32[], dist=Float32[], deleted=Bool[], distance_evaluations=0)
        ctx = checkout!(parts.scan_pool)
        try
            snap = copy(ctx.costdists)
            res = knnqueue(KnnSorted, max(k, 1))
            scan = ExhaustiveSearch(_distance(engine), SubDatabase(_parent_database(engine), members))
            search(scan, ctx, query, res)
            ids = UInt32[members[i] for i in view(res.ids, res.sp:res.ep)]
            dists = collect(view(res.dists, res.sp:res.ep))
            deleted = [id in engine.deleted_ids for id in ids]
            return (id=ids, dist=dists, deleted=deleted, distance_evaluations=SimilaritySearch.distance_evaluations(ctx, snap))
        finally
            checkin!(parts.scan_pool, ctx)
        end
    end
end
