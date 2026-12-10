# Debt

| ID | Source | Finding | Owner |
| --- | --- | --- | --- |
| D2 (design review 1, run 5a3d6c11) | spec.md, Owners | `tasks.md` T003 says "the tracked SearXNG configuration"; the spec's owner table puts engine toggles in the untracked host file `/etc/searxng/settings.yml`. Implementation follows the owner table. | Closed: stated in spec.md or tasks.md by the analysis repair |
| D4 (design review 1) | spec.md, Established facts | The upstream merge needs the dependency install into `/usr/local/searxng/searx-pyenv`; the checkout is the live code through the `searxng-src` symlink. | Closed: stated in spec.md or tasks.md by the analysis repair |
| S1 (spec review 1) | #1 Acceptance | The harness output names no engine. Attribution: harness result URLs matched to `results[].engines` of a `format=json` request for the same query at the same time. | Closed: stated in spec.md or tasks.md by the analysis repair |
| S2 (spec review 1) | AGENTS.global.md Hard rules | The measurement records the host file without the `api_key` value. | Closed: stated in spec.md or tasks.md by the analysis repair |
| S3 (spec review 1) | #1 Acceptance | The rule for `irrelevant` (relevant locations per query, position 1, from run 7e2b53f4 design revision 4 with its review 3 additions) lives in the recipe, not the spec. | Closed: stated in spec.md or tasks.md by the analysis repair |
| S4 (spec review 1) | #1 Acceptance | FR-001 names enabled engines only; the recipe also takes candidate engines of FR-007 as arguments. | Closed: stated in spec.md or tasks.md by the analysis repair |
| S5 (spec review 1) | #1 Acceptance | FR-004 is read in the order of FR-007: T002 may end in a deferral under FR-007. | Closed: stated in spec.md or tasks.md by the analysis repair |
| S6 (spec review 1) | #1 Ownership | No task names the removal of the two SearXNG locations of `nginx.conf`; T003 does it. | Closed: stated in spec.md or tasks.md by the analysis repair |
| D1 (analysis 1) | AGENTS.global.md, "Never write a state machine or a graph as prose" | FR-007 states an order of candidates and an enable rule in prose. A TLA+ model is a new machine and needs the owner's approval. | Owner decision |
| S12 (analysis 1) | speckit-analyze | The spec does not say where the FR-004 verdicts are kept or which repository each task commit lands in. | T004 (verdicts and measurements on #1) |
| S13 (analysis 1) | speckit-analyze | Storage of the measurement output is not stated. | T004 (JSON lines on #1) |
| E2 (analysis 1) | speckit-analyze | The Acceptance section has no item for FR-004 and FR-005. | spec.md |
| S14 (analysis 1) | speckit-analyze | OD-1 and OD-2 are not recorded on #1. | T004 comment |
| S15, S16, S17 (analysis 1) | speckit-analyze | Pacing interval, harness name and the one-hour figure are not traced to the request. | spec.md |
| N4 (analysis 3) | tasks.md "one commit per task" | T003 lands as the upstream merge commit and one notes commit in the fork, and one commit in `ai`. | plan.md T003 row |
| D1 (analyses 2 and 3) | AGENTS.global.md | Still open after three analyses: FR-007 stays prose under OD-3 until the owner decides. | Owner decision, named on #1 |
