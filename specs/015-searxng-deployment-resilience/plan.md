# Plan: SearXNG resilience

| Task | Change lands in | Commit |
| --- | --- | --- |
| T001 | `ai`: `scripts/searxng-measure` and the public recipe `searxng-measure` in `justfile` | one commit in `ai` |
| T002 | Live checks only; the verdicts go to the comment of T004 | the checkbox commit in `ai` |
| T003 | Fork branch `math-engines`: the upstream merge and `deploy/rack/` (notes and site-file copy); host file `/etc/searxng/settings.yml` (not in Git); `ai`: `nginx.conf` | one commit in the fork for the notes after the merge commit; one commit in `ai` |
| T004 | One comment on dzackgarza/ai#1: both measurements (JSON lines), the harness search with its attribution, the T002 verdicts, the OD-1 and OD-3 notes | the checkbox commit in `ai` |

Dependencies: Python with `httpx` and `pyyaml` through `uv run --script`, as `scripts/pin-research-blobs` does. No test file: the acceptance of each task is a live run against `http://searxng.local` (fixture replay is out of scope).
