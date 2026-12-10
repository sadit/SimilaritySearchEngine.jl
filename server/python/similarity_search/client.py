"""Synchronous client for SimilaritySearchServer's HTTP API.

Plain functions over the wire, not a class-per-endpoint SDK (CHANGELOG.md §8.1) -- every method
here just delegates to a matching builder in ``_payloads.py`` then makes the call. No
local workdir access anywhere: this only ever talks HTTP to a running
``similarity-search-serve``.
"""

import httpx

from . import _payloads as p

_RAW_TEXT_PATHS = {"/metrics"}  # Prometheus text, not JSON -- everything else is JSON


class SimilaritySearchClient:
    """A thin `httpx.Client` wrapper. The server has no authentication, and the client sends
    no credentials: the server listens on 127.0.0.1, and an application or a reverse proxy in
    front of it decides who can call it. Until version 0.3.0 the client took a ``token``.
    Use as a context manager to close the underlying connection pool, or call `.close()`
    directly.
    """

    def __init__(self, base_url="http://127.0.0.1:8080", timeout=30.0):
        self._client = httpx.Client(base_url=base_url.rstrip("/"), timeout=timeout)

    def close(self):
        self._client.close()

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()

    def _call(self, method, path, json=None, params=None):
        resp = self._client.request(method, path, json=json, params=params)
        resp.raise_for_status()
        if path in _RAW_TEXT_PATHS or path.endswith("/result"):
            # /result's content is whatever a heavy job's CLI subprocess wrote (JSONL for
            # allknn/fft/neardup/hsp, a JSON pointer dict for dump) -- not safe to assume
            # a single JSON document here, so return raw text and let the caller decide.
            return resp.text
        if not resp.content:
            return None
        return resp.json()

    # --- health ---------------------------------------------------------------------

    def healthz(self):
        return self._call(*p.healthz())

    def readyz(self):
        return self._call(*p.readyz())

    def metrics(self):
        return self._call(*p.metrics())

    # --- datasets ---------------------------------------------------------------------

    def create_dataset(self, id=None, index_type="searchgraph", distance="L2", storage=None, max_k=None):
        return self._call(*p.create_dataset(id, index_type, distance, storage, max_k))

    def list_datasets(self, offset=0, limit=None):
        return self._call(*p.list_datasets(offset, limit))

    def get_dataset(self, id):
        return self._call(*p.get_dataset(id))

    def delete_dataset(self, id):
        return self._call(*p.delete_dataset(id))

    def get_log(self, id, offset=0, limit=None):
        return self._call(*p.get_log(id, offset, limit))

    # --- dataset operations ----------------------------------------------------------------

    def append(self, index, items):
        return self._call(*p.append(index, items))

    def search(self, index, vector, k=10, filter=None, beamsearch_overrides=None):
        return self._call(*p.search(index, vector, k, filter, beamsearch_overrides))

    def ftsearch(self, index, text, k=10, filter=None):
        return self._call(*p.ftsearch(index, text, k, filter))

    def hybrid_search(self, dense_index, lexical_index, vector=None, text=None, k=10):
        return self._call(*p.hybrid_search(dense_index, lexical_index, vector, text, k))

    def delete_item(self, index, doc_id):
        return self._call(*p.delete_item(index, doc_id))

    def fetch(self, index, ids):
        return self._call(*p.fetch(index, ids))

    def exists(self, index, ids):
        return self._call(*p.exists(index, ids))

    def calibrate(self, index, minrecall=None, numqueries=None, ksearch=None, queries=None):
        return self._call(*p.calibrate(index, minrecall, numqueries, ksearch, queries))

    # --- followers (CHANGELOG.md §5.12) ------------------------------------------------------

    def create_follower(self, index, name, kind, source, disjoint=None, distance=None, policy=None):
        return self._call(*p.create_follower(index, name, kind, source, disjoint, distance, policy))

    def list_followers(self, index):
        return self._call(*p.list_followers(index))

    def get_follower(self, index, name):
        return self._call(*p.get_follower(index, name))

    def delete_follower(self, index, name):
        return self._call(*p.delete_follower(index, name))

    def sync_follower(self, index, name):
        return self._call(*p.sync_follower(index, name))

    def rebuild_follower(self, index, name):
        return self._call(*p.rebuild_follower(index, name))

    def follower_partitions(self, index, name):
        return self._call(*p.follower_partitions(index, name))

    def follower_search(self, index, follower, vector=None, keys=None, k=10, t=None, filter=None):
        return self._call(*p.follower_search(index, follower, vector, keys, k, t, filter))

    def follower_ftsearch(self, index, follower, text, k=10, filter=None):
        return self._call(*p.follower_ftsearch(index, follower, text, k, filter))

    def posting_list(self, index, key, follower=None, limit=None):
        return self._call(*p.posting_list(index, key, follower, limit))

    def get_group(self, index):
        return self._call(*p.get_group(index))

    def list_plugins(self):
        return self._call(*p.list_plugins())

    # --- jobs -------------------------------------------------------------------------

    def submit_job(self, kind, command=None, **params):
        return self._call(*p.submit_job(kind, command, **params))

    def get_job(self, job_id):
        return self._call(*p.get_job(job_id))

    def get_job_result(self, job_id):
        return self._call(*p.get_job_result(job_id))

    def block_job(self, job_id):
        return self._call(*p.block_job(job_id))

    def resume_job(self, job_id):
        return self._call(*p.resume_job(job_id))

    def kill_job(self, job_id):
        return self._call(*p.kill_job(job_id))

    def cancel_job(self, job_id):
        return self._call(*p.cancel_job(job_id))

    def list_jobs(self, status=None, kind=None, offset=0, limit=None):
        return self._call(*p.list_jobs(status, kind, offset, limit))

    # --- admin ------------------------------------------------------------------------

    def jobs_gc(self, retention_seconds=86400):
        return self._call(*p.jobs_gc(retention_seconds))

    def unload_dataset(self, id):
        return self._call(*p.unload_dataset(id))

    def reload_dataset(self, id, max_k=None):
        return self._call(*p.reload_dataset(id, max_k))
