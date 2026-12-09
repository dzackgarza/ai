# SearXNG gives relevant results without its dominant engine

**Issue**: [dzackgarza/ai#1](https://github.com/dzackgarza/ai/issues/1), section "Current contract".

## Problem

The deployment on `rack` answers again (nginx, uWSGI and Valkey are active). A live query returns 20 results, all from `braveapi`. DuckDuckGo fails with an HTTP connection error, Startpage is suspended for CAPTCHA, and Wikidata is denied. Search depends on one free-tier provider with a quota.

## Requirements

- **FR-001 Measurement.** A repeatable, paced script of requests against `http://searxng.local/search?format=json` for the queries "OpenAI", "Lean mathlib theorem prover" and "SageMath quadratic forms". For each query and each enabled engine it records: results, time, and the engine's state from the response (`unresponsive_engines`). It classifies each engine failure as transport or endpoint failure, provider blocking or rate limit, irrelevant results, or a real empty result. The effective engine configuration (`settings.yml` on `rack`) is recorded with it.
- **FR-002 Engine defaults.** From the measurement, set the enabled engines so that at least two independent engines of the general category give relevant results for each of the three queries with no API key beyond the free tier. Engines that are blocked from the host are disabled, each with its reason in the operations notes of FR-005.
- **FR-003 Blocking and quota strategy.** State and configure the handling: SearXNG's own suspension times for a blocked engine, its limiter settings, and the pacing that keeps Brave inside the free-tier quota. Client-side retry, counters and health display belong to `improved-webtools#47` and are not built here.
- **FR-004 Alternatives.** Assess 4get and a browser or sidecar engine against the measurement: whether each runs on `rack` now and what it returns for the three queries. Adopt one only when FR-002 cannot be met with SearXNG's own engines. Reject the others with the live evidence or a source.
- **FR-005 Operations notes.** The deployment and recovery steps (the nginx route, the service units, how to read engine state) are written once at the owner of the deployment: the directory that holds the tracked SearXNG configuration of `rack`.
- **FR-006 Proof.** With `braveapi` disabled, the measurement of FR-001 gives relevant results for the three queries. With it enabled again, an ordinary harness search (`improved-webtools` in a real session) returns results from more than one engine.

## Acceptance

- The measurement output exists before and after the configuration change, from live requests.
- The run with `braveapi` disabled has relevant results for each of the three queries.
- The harness search of FR-006 is recorded on #1 with its engine attribution.

## Out of scope

Client orchestration, result counters and rate-limit handling in `improved-webtools` (its #47); fixture replay; another web tool as a substitute.
