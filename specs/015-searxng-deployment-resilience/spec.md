# SearXNG gives relevant results without its dominant engine

**Issue**: [dzackgarza/ai#1](https://github.com/dzackgarza/ai/issues/1), section "Current contract".

This feature has `spec.md` and `tasks.md` and no `plan.md`, as the other short specifications of 2026-12-09.

## Problem

The deployment on `rack` answers again (nginx, uWSGI and Valkey are active). A live query returns 20 results, all from `braveapi`. DuckDuckGo fails with an HTTP connection error, Startpage is suspended for CAPTCHA, and Wikidata is denied. Search depends on one free-tier provider with a quota.

## Established facts (rack, 2026-12-09, read-only observation)

- The instance is a script installation: checkout `/var/search/searxng`, branch `math-engines` of the fork `dzackgarza/searxng` at `bfda6d97e` (last upstream merge 2026-06-25). uWSGI reads `/etc/searxng/settings.yml`, which Git does not track. nginx loads `/etc/nginx/conf.d/searxng.conf`. `~/web-server.conf` and the repository's `nginx.conf` are not loaded.
- The host settings disable `bing`, `brave` and `wikispecies`, activate `braveapi`, set `limiter: false` and enable metrics. Enabled general engines: `braveapi`, `google`, `startpage`, `duckduckgo browser`, `wikipedia`, `wikidata`.
- `duckduckgo browser` needs a render service on port 3003. Its unit `searxng-scrape.service` has failed since 2026-10-28 and its directory does not exist.
- Default engines: 20 results, all from `braveapi`, for each of the three queries. The default engines without `braveapi`: 0 results. `google` times out, `startpage` is suspended for CAPTCHA, `wikidata` is denied.
- Disabled engines, asked singly with `engines=`: `bing` answers (10 results; relevant for "OpenAI" and "SageMath quadratic forms", poor for the Lean query, and it timed out on a second run). `mwmbl` answers with relevant first results for all three queries. `mojeek`, `brave`, `duckduckgo`, `qwant`, `presearch`, `yep`, `yahoo` and `yandex` return 0.
- The request parameter `disabled_engines=braveapi` removes nothing; `engines=` selects engines.
- Upstream changed `google`, `startpage`, `duckduckgo`, `mojeek` and `bing` after 2026-06-25, and moved the network layer to `curl_cffi` on 2026-09-04. The upstream update command runs `git reset --hard origin/master`, which drops the fork branch's commits from the checkout.
- The agent user can reload and restart `uwsgi` and `nginx` without a password. It cannot write under `/etc/nginx`.

## Owners

The fork holds engine code and the operations notes. The host file `/etc/searxng/settings.yml` holds each engine toggle and each host value. `ai` holds the client wiring and the measurement recipe. The repository's `nginx.conf` loses its two SearXNG locations, which nginx does not load.

## Requirements

- **FR-001 Measurement.** A repeatable, paced script of requests against `http://searxng.local/search?format=json` for the queries "OpenAI", "Lean mathlib theorem prover" and "SageMath quadratic forms". For each query and each enabled engine of the general category it records: results, time, and the engine's state from the response (`unresponsive_engines`). It classifies each engine failure as transport or endpoint failure, provider blocking or rate limit, irrelevant results, or a real empty result. The effective engine configuration (`settings.yml` on `rack`) is recorded with it: its `search` section, `server.limiter` and `engines` list, without `api_key` values.
  - Each request selects one engine with `engines=NAME`. The engines are the enabled `general` engines of `GET /config` and each candidate engine of FR-007 that the operator names. Three more requests per run use the default engines. The time is the wall-clock time of the request. Output: one JSON object per line.
  - Classes. The reason text of `unresponsive_engines` comes from `exception_classname_to_text` in `searx/webutils.py`. `blocked`: no result and a reason that holds `CAPTCHA`, `access denied` or `too many requests`. `transport`: no result and any other reason, or a response that is not HTTP 200. `empty`: no result and no reason. `relevant`: the first result is at a relevant location of the query. `irrelevant`: results, and the first is not. Each record prints its first three URLs. An `irrelevant` record whose first page answers the query is a correction of this table, not of the engine.

    | Query | Relevant locations (a host covers its subdomains) |
    | --- | --- |
    | OpenAI | `openai.com`, `wikipedia.org/wiki/OpenAI` |
    | Lean mathlib theorem prover | `lean-lang.org`, `leanprover-community.github.io`, `github.com/leanprover-community/`, `github.com/leanprover/`, `mathlib.org`, `mathlib-initiative.org`, `wikipedia.org/wiki/Lean_(proof_assistant)` |
    | SageMath quadratic forms | `sagemath.org`, `github.com/sagemath/`, `wikipedia.org/wiki/SageMath` |

- **FR-002 Engine defaults.** From the measurement, set the enabled engines so that at least two independent engines (different search services) of the general category give relevant results for each of the three queries with no API key beyond the free tier. Engines that are blocked from the host are disabled, each with its reason in the operations notes of FR-005.
- **FR-003 Blocking and quota strategy.** State and configure the handling: SearXNG's own suspension times for a blocked engine, its limiter settings, and the pacing that keeps Brave inside the free-tier quota. Client-side retry, counters and health display belong to `improved-webtools#47` and are not built here.
  - Values: the upstream `suspended_times` stay in force. `limiter` stays `false`: nginx admits loopback only, and the limiter's `http_accept` check (`searx/botdetection/http_accept.py`) rejects a `/search` request whose `Accept` header lacks `text/html`, which the JSON clients send. Brave quota: the key's response headers of 2026-12-10 give 1 request per second and 2000 per 2678400 seconds (1959 remaining). The pacing is the instance's own rate: one Brave request per default search, and the key had used 41 requests of the window on 2026-12-10, far inside the quota. An HTTP 429 suspends `braveapi` for `SearxEngineTooManyRequests` seconds and the other default engines answer. The operations notes state these values.
- **FR-004 Alternatives.** Assess the 4get sidecar (`cra88y/4get-hijacked`) and the browser-backed engine `duckduckgo browser`, in the order of FR-007, against the measurement: whether each runs on `rack` now and what it returns for the three queries. Adopt one only when FR-002 cannot be met with SearXNG's own engines. Reject the others with the live evidence or a source.
- **FR-005 Operations notes.** The deployment and recovery steps (the nginx route, the service units, how to read engine state) are written once at the owner of the deployment: `deploy/rack/README.md` in the fork, beside `deploy/rack/searxng.conf`, a copy of `/etc/nginx/conf.d/searxng.conf` that T003 adds. The notes name the dependency install into `/usr/local/searxng/searx-pyenv` after a merge, and that `/usr/local/searxng/searxng-src` is a link to the checkout.
- **FR-006 Proof.** With `braveapi` disabled (`disabled: true` in the host file and a uWSGI reload, restored after the run), the measurement of FR-001 gives relevant results for the three queries. With it enabled again, an ordinary harness search (`improved-webtools` in a real session) returns results from more than one engine. Attribution: the harness result URLs matched to `results[].engines` of a `format=json` request for the same query at the same time.

- **FR-007 Order of candidates.** Cheapest first: the upstream merge into the fork branch (`git merge` of a fetched `origin/master`, whose SHA is recorded; then `pip install -r requirements.txt` in `/usr/local/searxng/searx-pyenv`, a uWSGI restart, and a check that `/search?format=json` answers HTTP 200; on failure `git revert -m 1` of the merge and the same install and restart) and its stock engines; then the repair of the browser-backed engine's render service; then 4get. A later candidate is measured only when FR-002 fails without it. An engine is enabled when it gives relevant results in two runs at least one hour apart. `duckduckgo browser` is disabled while its service is dead.

## Owner decisions

- **OD-1** `bing` is disabled in the host file by the owner, whose record calls its results poor. Default: `bing` is measured like each other engine and enabled only when it passes two runs; the comment on #1 names the change. Alternative: it stays disabled whatever the measurement.
- **OD-2** When no free engine set meets FR-002 on `rack`, the remaining options cost money or route requests through another network. Default: the best measured free set stays enabled and #1 stays open with the evidence.
- **OD-3** `AGENTS.global.md` asks for a TLA+ model of a decision procedure, and a new model needs the owner's approval. FR-007 is such a procedure in prose. Default: FR-007 stays prose; the comment on #1 names the question.

## Acceptance

- The measurement output exists before and after the configuration change, from live requests.
- The run with `braveapi` disabled has relevant default results for each of the three queries, and at least two independent engines with relevant results for each query (FR-002).
- The operations notes state the FR-003 values, and the settings record of the final measurement shows them.
- The harness search of FR-006 is recorded on #1 with its engine attribution.

## Out of scope

Client orchestration, result counters and rate-limit handling in `improved-webtools` (its #47); fixture replay; another web tool as a substitute.
