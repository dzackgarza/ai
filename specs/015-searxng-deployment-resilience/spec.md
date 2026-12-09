# SearXNG gives relevant results without its dominant engine

**Issue**: [dzackgarza/ai#1](https://github.com/dzackgarza/ai/issues/1), section "Current contract".

## Problem

The deployment on `rack` answers again (nginx, uWSGI and Valkey are active). A live query returns 20 results, all from `braveapi`. DuckDuckGo fails with an HTTP connection error, Startpage is suspended for CAPTCHA, and Wikidata is denied. Search depends on one free-tier provider with a quota.

## Established facts (rack, 2026-12-09, read-only observation)

- The instance is a script installation: checkout `/var/search/searxng`, branch `math-engines` of the fork `dzackgarza/searxng` at `bfda6d97e` (last upstream merge 2026-06-25). uWSGI reads `/etc/searxng/settings.yml`, which Git does not track. nginx loads `/etc/nginx/conf.d/searxng.conf`. `/home/dzack/web-server.conf` and the repository's `nginx.conf` are not loaded.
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

- **FR-001 Measurement.** A repeatable, paced script of requests against `http://searxng.local/search?format=json` for the queries "OpenAI", "Lean mathlib theorem prover" and "SageMath quadratic forms". For each query and each enabled engine it records: results, time, and the engine's state from the response (`unresponsive_engines`). It classifies each engine failure as transport or endpoint failure, provider blocking or rate limit, irrelevant results, or a real empty result. The effective engine configuration (`settings.yml` on `rack`) is recorded with it.
- **FR-002 Engine defaults.** From the measurement, set the enabled engines so that at least two independent engines of the general category give relevant results for each of the three queries with no API key beyond the free tier. Engines that are blocked from the host are disabled, each with its reason in the operations notes of FR-005.
- **FR-003 Blocking and quota strategy.** State and configure the handling: SearXNG's own suspension times for a blocked engine, its limiter settings, and the pacing that keeps Brave inside the free-tier quota. Client-side retry, counters and health display belong to `improved-webtools#47` and are not built here.
- **FR-004 Alternatives.** Assess 4get and a browser or sidecar engine against the measurement: whether each runs on `rack` now and what it returns for the three queries. Adopt one only when FR-002 cannot be met with SearXNG's own engines. Reject the others with the live evidence or a source.
- **FR-005 Operations notes.** The deployment and recovery steps (the nginx route, the service units, how to read engine state) are written once at the owner of the deployment: the directory that holds the tracked SearXNG configuration of `rack`.
- **FR-006 Proof.** With `braveapi` disabled, the measurement of FR-001 gives relevant results for the three queries. With it enabled again, an ordinary harness search (`improved-webtools` in a real session) returns results from more than one engine.

- **FR-007 Order of candidates.** Cheapest first: the upstream merge into the fork branch and its stock engines; then the repair of the browser-backed engine's render service; then 4get. A later candidate is measured only when FR-002 fails without it. An engine is enabled when it gives relevant results in two runs at least one hour apart. `duckduckgo browser` is disabled while its service is dead.

## Owner decisions

- **OD-1** `bing` is disabled in the host file by the owner, whose record calls its results poor. Default: `bing` is measured like each other engine and enabled only when it passes two runs; the comment on #1 names the change. Alternative: it stays disabled whatever the measurement.
- **OD-2** When no free engine set meets FR-002 on `rack`, the remaining options cost money or route requests through another network. Default: the best measured free set stays enabled and #1 stays open with the evidence.

## Acceptance

- The measurement output exists before and after the configuration change, from live requests.
- The run with `braveapi` disabled has relevant results for each of the three queries.
- The harness search of FR-006 is recorded on #1 with its engine attribution.

## Out of scope

Client orchestration, result counters and rate-limit handling in `improved-webtools` (its #47); fixture replay; another web tool as a substitute.
