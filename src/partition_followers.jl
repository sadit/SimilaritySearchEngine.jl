# Partition followers (CHANGELOG.md §5.11, issue #5, phase 3).
#
# A partition follower holds the partition table, the members of each partition and, for a text
# leader, the posting lists of each partition. It
# reads everything else from its leader: the vocabulary, the scorer, the document vectors, the
# vectors and the deleted items. A search in a partition therefore gives each item the score or
# the distance that the global search gives it.

"""
    PartitionFollower(source::KeySource; disjoint=true)

A follower that divides the items of its leader into partitions, one per key of `source`
(CHANGELOG.md §5.11). For example `PartitionFollower(KeywordField("repo"))` makes one partition per
value `v` of the keywords `repo=v`. An item without a key belongs to no partition.

- `disjoint=true`: an item has at most one key, and an item with several keys raises
  `PayloadMismatch`. `disjoint=false` puts an item in each partition it names: an author in each
  institution where they have documents.

The leader is a text or a dense project. `open_follower(leader, "name=value")` returns the
partition `value`, which [`search`](@ref) and [`ftsearch`](@ref) accept. A partition of a dense
leader is searched with an exact scan of its members, which reads the vectors of the leader: a
partition has no graph (PLAN.md §5.18).
"""
struct PartitionFollower <: FollowerSpec
    source::KeySource
    disjoint::Bool
end
PartitionFollower(source::KeySource; disjoint::Bool=true) = PartitionFollower(source, disjoint)

Base.show(io::IO, s::PartitionFollower) =
    print(io, "PartitionFollower(", repr(s.source), "; disjoint=", s.disjoint, ")")

follower_column_families(::PartitionFollower) =
    [Persistence.PARTITION_TABLE_CF, Persistence.PARTITION_MEMBERS_CF, Persistence.PARTITION_POSTINGS_CF]

function check_follower_spec(spec::PartitionFollower, leader::EmbeddedEngine)
    kind = IndexEngine.payload_kind(leader.engine)
    kind === :sparse && invalid_option(:spec,
        "a partition follower needs a text or a dense leader; '", leader.dataset, "' holds sparse vectors, ",
        "which cannot be partitioned yet")
    return nothing
end

"""
    PartitionState

The state of an open [`PartitionFollower`](@ref): its engine store, its `PartitionStore` (the
table, the members, the lists of a text leader), and, on a dense leader, the members of each
partition in memory.
"""
mutable struct PartitionState
    spec::PartitionFollower
    store::Persistence.EngineStore
    parts::Persistence.PartitionStore
    dense::Union{Nothing,IndexEngine.DensePartitions}
end

_partition_label(spec::PartitionFollower) = repr(spec.source)

function create_follower_state(spec::PartitionFollower, leader::EmbeddedEngine, store, db)
    parts = Persistence.open_partition_store(db, _partition_label(spec), leader.postings_cache...)
    dense = IndexEngine.payload_kind(leader.engine) === :dense ? IndexEngine.new_partitions() : nothing
    return PartitionState(spec, store, parts, dense)
end

function open_follower_state(spec::PartitionFollower, leader::EmbeddedEngine, store, db)
    parts = Persistence.open_partition_store(db, _partition_label(spec), leader.postings_cache...)
    IndexEngine.payload_kind(leader.engine) === :dense || return PartitionState(spec, store, parts, nothing)
    dense = IndexEngine.new_partitions()
    # The members of the processed items only. A block that an interruption left unsaved is
    # processed again by the next `sync!`.
    position = Persistence.load_field(store, :position, 0)
    for (number, ids) in Persistence.load_partition_membership(parts, position)
        IndexEngine.restore_partition!(dense, number, ids)
    end
    return PartitionState(spec, store, parts, dense)
end

function process_items!(st::PartitionState, leader::EmbeddedEngine, ids::UnitRange{Int}, keys::Vector{Vector{String}})
    if st.spec.disjoint
        for (j, ks) in enumerate(keys)
            length(ks) <= 1 || payload_mismatch("item $(ids[j]) has $(length(ks)) values for a disjoint partition ",
                "follower over ", repr(st.spec.source), ": ", join(repr.(ks), ", "), ". A disjoint partition takes ",
                "one value per item; create the follower with disjoint=false to put an item in several partitions")
        end
    end
    members = Persistence.assign_new_partitions!(st.parts, first(ids), keys)
    if st.dense === nothing
        # The lists of the block, by partition and token, each one ascending because the ids are.
        tokens = IndexEngine.document_tokens(leader.engine, ids)
        lists = Dict{UInt64,Vector{UInt32}}()
        for (j, nums) in enumerate(members), num in nums, t in tokens[j]
            push!(get!(Vector{UInt32}, lists, Persistence._partition_cache_key(num, t)), UInt32(ids[j]))
        end
        Persistence.append_partition_postings!(st.parts, lists)
    else
        IndexEngine.add_new_partition_members!(leader.engine, st.dense, first(ids), members)
    end
    return nothing
end

function follower_stats(st::PartitionState)
    counts = Persistence.partition_counts(st.parts)
    sizes = sort(counts)
    (partitions=length(sizes), memberships=sum(sizes; init=0),
     smallest=isempty(sizes) ? 0 : sizes[1], median=isempty(sizes) ? 0 : sizes[cld(length(sizes), 2)],
     largest=isempty(sizes) ? 0 : sizes[end])
end

function _partition_number(st::PartitionState, value::AbstractString)
    number = Persistence.partition_number(st.parts, value)
    if number === nothing
        names = Persistence.partition_names(st.parts)
        nearest = _closest_names(names, String(value), 5)
        unknown_partition(value, "this follower has no partition $(repr(String(value))) ($(length(names)) partitions)",
            isempty(nearest) ? "" : "; the closest names are $(join(repr.(nearest), ", "))")
    end
    return number
end

check_follower_value(st::PartitionState, value::String) = (_partition_number(st, value); nothing)

# The state and the partition number of a view, after the checks every operation makes.
function _partition_view(v::FollowerView, operation::Symbol)
    f = v.follower
    _check_follower_open(f)
    _check_open(f.leader)
    st = f.state
    st isa PartitionState || unsupported_operation(operation,
        "$operation on a restricted follower needs a partition follower; '", _canonical_name(f), "' is a ",
        nameof(typeof(f.spec)))
    return st, _partition_number(st, v.value)
end

"""
    search(v::FollowerView, vector, k=10; filter=nothing, candidates=2k, stats=nothing) -> Vector{SearchResult}

Searches the partition `v.value` of a partition follower of a dense leader (CHANGELOG.md §5.11),
with an exact scan of its members. The results are items of the leader, with the distances of
its index. `filter`, `candidates` and `stats` work as in the search of the leader, over the
items of the partition.
"""
function search(v::FollowerView, vector, k::Int=10; filter=nothing, candidates::Int=2k,
                stats::Union{Nothing,SearchStats}=nothing)
    st, number = _partition_view(v, :search)
    leader = v.follower.leader
    engine = leader.engine
    engine isa IndexEngine.DenseEngine || invalid_option(:query,
        "search takes a vector; the leader '", leader.dataset, "' holds text, so search its partitions with ftsearch")
    query = _search_query(engine, vector)
    # A sketched leader with a second evaluation scores `rerank * k` candidates again with its
    # own distance, as its `search` does (CHANGELOG.md §5.14).
    r = _rerank_factor(engine)
    kk = r == 0 ? k : r * k
    n = filter === nothing ? kk : max(candidates, kk)
    raw = IndexEngine.search_partition_live(engine, st.dense, number, query, n)
    res = filter === nothing ? raw : _filter_hits(leader.project, raw, kk, filter)
    r == 0 || (res = _rerank(leader, vector, res, k))
    _record_stats!(stats, res)
    return _hydrate_results(leader.project, res)
end

"""
    ftsearch(v::FollowerView, query, k=10; policy=QueryPolicy(), filter=nothing, candidates=2k, stats=nothing)
        -> Vector{SearchResult}

Searches the partition `v.value` of a partition follower of a text leader (CHANGELOG.md §5.11). Only
the documents of the partition are evaluated, and each gets the score that the global search
gives it, because the search uses the vocabulary, the scorer and the document vectors of the
leader. The arguments work as in the `ftsearch` of the leader.
"""
function ftsearch(v::FollowerView, query::Union{AbstractString,AbstractVector{<:AbstractString}}, k::Int=10;
                  policy::QueryPolicy=QueryPolicy(), stats::Union{Nothing,SearchStats}=nothing,
                  filter=nothing, candidates::Int=2k)
    st, number = _partition_view(v, :ftsearch)
    leader = v.follower.leader
    engine = leader.engine
    engine isa IndexEngine.FullTextEngine || invalid_option(:query,
        "ftsearch takes text; the leader '", leader.dataset, "' holds ", IndexEngine.payload_kind(engine),
        " items, so search its partitions with search")
    n = filter === nothing ? k : max(candidates, k)
    parts = st.parts
    raw = IndexEngine.search_partition_live(engine, vocsize -> Persistence.PartitionPostings(parts, number, vocsize),
                                            query, n; policy)
    res = filter === nothing ? raw : _filter_hits(leader.project, raw, k, filter)
    _count_oov!(leader, query)
    _record_stats!(stats, res)
    return _hydrate_results(leader.project, res)
end

"""
    calibrate!(v::FollowerView; kwargs...)

Raises `UnsupportedOperation`: a partition has no graph (PLAN.md §5.18). Its searches are exact
scans, which have nothing to calibrate.
"""
calibrate!(v::FollowerView; kwargs...) = unsupported_operation(:calibrate!,
    "a partition of a follower is searched with an exact scan of its members, which has nothing to calibrate; ",
    "calibrate!(handle) calibrates the graph of the project")

"""
    partitions(f::Follower) -> Vector{@NamedTuple{name::String, items::Int}}

The partitions of a partition follower, sorted by name, each with the number of items it holds
(deleted items of the leader included).
"""
function partitions(f::Follower)
    _check_follower_open(f)
    st = f.state
    st isa PartitionState || unsupported_operation(:partitions,
        "'", _canonical_name(f), "' is a ", nameof(typeof(f.spec)), ", not a partition follower")
    names = Persistence.partition_names(st.parts)
    counts = Persistence.partition_counts(st.parts)
    sort!([(name=n, items=c) for (n, c) in zip(names, counts)]; by=p -> p.name)
end
