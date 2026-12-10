"""Search several text datasets with one query, one dataset per field of a record.

The server has no route for this: join groups were removed on 2026-11-10 (CHANGELOG.md §0, item
11). Each field of a record is a text dataset of its own, appended with the same `doc_id` in
every field dataset, and the caller keeps the map from field name to dataset id. These
helpers send one `ftsearch` request per dataset and return the results by field name. A dataset
keeps the index of its texts and not the texts, so the caller reads the texts and the other
fields of a record from its own storage, with the `doc_id` of a result.
"""

import asyncio


def ftsearch_fields(client, fields, text, k=10, filter=None, follower=None):
    """Searches `text` in every dataset of `fields`, a dict from field name to dataset id,
    with a `SimilaritySearchClient`. Sends the requests one after the other. Returns a dict
    from field name to the `results` list of that dataset's `ftsearch` response. Each result
    carries the `doc_id` the item was appended with, which identifies the record across
    fields. `filter`, if given, is sent to every dataset. `follower`, if given, is one
    partition of a partition follower, as `name=value`: the search then runs in that partition
    of every dataset, so every dataset needs a partition follower with that name. The first
    request that fails raises `httpx.HTTPStatusError`.
    """
    return {name: _ftsearch(client, dataset, text, k, filter, follower)["results"]
            for name, dataset in fields.items()}


async def ftsearch_fields_async(client, fields, text, k=10, filter=None, follower=None):
    """Same as `ftsearch_fields`, with an `AsyncSimilaritySearchClient`: sends all the
    requests at once and waits for all of them. The time is that of the slowest request,
    instead of the sum of all of them.
    """
    names = list(fields)
    responses = await asyncio.gather(
        *(_ftsearch(client, fields[name], text, k, filter, follower) for name in names))
    return {name: resp["results"] for name, resp in zip(names, responses)}


def _ftsearch(client, dataset, text, k, filter, follower):
    """The `ftsearch` of a dataset, or of one partition of its follower. With an async client
    the result is awaitable."""
    if follower is None:
        return client.ftsearch(dataset, text, k, filter)
    return client.follower_ftsearch(dataset, follower, text, k, filter)
