# Budgets and source dispositions for external-source cascades

**Issue**: [dzackgarza/ai#23](https://github.com/dzackgarza/ai/issues/23), section "Current contract".

## Problem

A loop that asks several external sources for each item of a batch can hang on one dead source. In the calibration case a Zotero metadata cascade ran for about two hours; with hard HTTP timeouts and the quota-dead Google Books source disabled, the same case took 44 seconds and gave a legitimate `needs_review`. No guidance tells the agent to set bounds before the loop or to record which sources it asked. The original issue also tied `needs_review` to source exhaustion, which contradicts lane 2 of `zotero-metadata-proof.md` (an edition or format conflict gives `needs_review` with no further search).

## Solution

One section, "External-source cascades", in `opencode/skills/zotero/SKILL.md`. `zotero-metadata-proof.md` links to it in one sentence. No new skill, gate or ledger file. One code correction (FR-009).

## Requirements

- **FR-001 Bounds before the loop.** Before the first call the agent states: the source order, a timeout for each call, the number of attempts for one source, a budget for one item (calls) and a budget for the batch (calls or items). The issue gives no numbers; the agent sets them for the batch and writes them in its work state.
- **FR-002 Disposition of each source for each item.** One of: `queried`, `inapplicable`, `disabled`, `quota-dead`, `unavailable`, `timed out`, `unqueried`. The agent writes the item identity and the dispositions in the work state that the workflow already has (the proof capsule's review notes, the batch report, or the run's `work.md`). It adds no new file.
- **FR-003 No repeated calls to a dead source.** A source that is `quota-dead`, `disabled` or `unavailable` is not called again in the batch. A source that is `timed out` gets its second attempt only after each other source had its first.
- **FR-004 Decision and search status are separate.** The decision (`approved`, `needs_review`, not approved) comes only from the evidence rules of the workflow; this feature does not change them. The search status says how far the search went:

  | Search status | Meaning | What the report may claim |
  | --- | --- | --- |
  | `decided` | The evidence rules gave a decision before each source was asked | The decision. Nothing about exhaustion. |
  | `exhausted` | Each applicable source is `queried` | "No source has a match" |
  | `incomplete` | A budget ended, the run was interrupted, or a source failed, with a source still `unqueried` or failed | The open sources, by name |

  A `needs_review` with status `decided` is legitimate. An `incomplete` search never claims exhaustion.
- **FR-005 Resume.** A later agent reads the dispositions and asks no `queried` source again.
- **FR-006 Calibration.** The section holds the two-hour to 44-second case with its recovered locator, and three items that show the distinction: an exact-ID edition conflict (`needs_review`, `decided`); a search in which each applicable source answered with no clean match (`exhausted`); a timed-out or quota-dead source with other sources unqueried (`incomplete`).
- **FR-007 Application.** The section names the workflows that it governs: the metadata proof cascade and the PDF acquisition ladder. The ladder keeps the outcome words of its own ledger in `zotero-library`; the section maps them to the dispositions and does not rename them. `zotero-metadata-proof.md` gets one sentence with a link; its lanes, approval conditions and capsule shape do not change.
- **FR-009 Literature script.** `literature-review/scripts/lit_search.py` prints, in its combined output, each requested source with its answer state and error. `literature-review.md` links the section.
- **FR-008 Downstream.** When a PR carries results of such a cascade, its description cites the search status of the affected items. No QC gate is added in `ai-review-ci`.

## Acceptance

- A reader applies the section to the three items of FR-006 and gets the stated decision and status.
- `git diff` of `zotero-metadata-proof.md` shows one added sentence and no change in "Lanes", "Proof Capsule Shape" or "Review Gate".
- The calibration case cites the recovered record.

## Evidence for the case

Established on 2026-12-09:

- The primary record is commit `172b0351f44e99e224830a276290c6df19df76ae` of `dzackgarza/zotero-library` (2026-06-21). Its body gives the cause: `urllib.urlopen` had no timeout, so a stalled connection blocked the run; it adds `HTTP_TIMEOUT_SECONDS=30`. Google Books had a spent daily quota and sat early in the cascade, so nearly every book spent about 155 seconds in retry backoff on it.
- The transcript that the report anchors (`7a344105`) is not on `rack`. The report itself is in the memory vault: `global/references/claude-workstream-inefficiency-report-2026-06-16-to-2026-06-23`, lines 138-147.
- The engine of the case no longer exists; commit `854914b6` of `zotero-library` replaced it. Today `lib/resolve.py` has `_TIMEOUT = 30`, and its `_get_json` returns `None` alike for a timeout, a network error and a bad body, so a caller cannot tell "did not answer" from "has no record".
- `zotero-library` `PDF_ACQUISITION.md` already has a per-item ledger (`work/<KEY>/pdf.md`) with its own closed outcome words and a skip rule for settled (item, source) pairs. `opencode/skills/zotero/SKILL.md` lines 364-368 point to it.
- `opencode/skills/zotero` did not change between the revision that the issue cites and `08f283a8`. `SKILL.md` does not link `zotero-metadata-proof.md`.
- The multi-source literature script (`literature-review/scripts/lit_search.py`) has a 30-second timeout and drops each source's error from its combined output.

## Out of scope

The multi-source literature search script, SearXNG engine health (issue #1), enforcement in code, `ai-review-ci`.
