# Evaluate the disposition pre-filter of the canonical PR-feedback skill

**Issue**: [dzackgarza/ai#14](https://github.com/dzackgarza/ai/issues/14), section "Current contract".

## Question

Does the mandatory ordered pre-filter of `skills/pr-feedback-triage/references/disposition.md` (`ai-review-ci`) make role B's dispositions agree better with dispositions that the owner determined? The answer can be no.

## Established facts (2026-12-09)

- The card is `skills/pr-feedback-triage/references/disposition.md` of `ai-review-ci` at `81b37ffbaa3d3fcf81146ddb6384f0b3bb1e0fd6` (blob `88da844b`). Lines 28-83 are the pre-filter section: the `Pre-filter:` line, Gate 1, Gate 2 with nine rows, the optional-field axiom, Gate 3, Gate 4. Lines 85-96 are the "Disposition pressure test". The local installation is a link to that checkout.
- The policy index is `dzackgarza/automated-reviews` at `f4c13594`, `references/policies.md`.
- Role B starts in `opencode/workflows/pr-feedback-triage.js` lines 306-317 with `agent(prompt, { schema: DISPOSITION_SCHEMA, phase: 'Disposition', label })`; `preFilter` is a required string of the schema.
- The origin of the three examples is not `ai` PR #7. It is `dzackgarza/zotero-gui` PR #7 (merged 2026-06-22 as `cb752045`; 561 inline comments, 242 of them findings). The first pre-filter text came in `ai` commit `a393b068`, whose message names that post-mortem.
- The owner statement is recovered: `dzackgarza/agent-transcripts` at `dd214348`, `hosts/bahamut/claude/projects/-home-dzack-gitclones-zotero-gui/7f770ddd-6c53-493a-adb9-259f882e9f31.jsonl.zst`, line 1986. It has five passages about findings of that PR. Three identify exactly one finding each and are grounded cases: `regex-recompiled` (Gate 2 row 1), `optional-icon` (the optional-field axiom), `catch-all-handler` (Gate 2 row 3). Two passages do not identify one finding and are excluded.
- Searched so far for further cases: the Claude Code project directories of `research`, `ai-review-ci` and `zotero-gui` in that corpus, with none found. Not searched: the Codex sessions, the other Claude Code projects, the OpenCode sessions.
- `ai-review-ci` has no evaluation directory. Commit `22d0ea83` deleted an earlier reviewer evaluation whose labels came from landed dispositions.

## Design

A two-arm comparison on identical inputs. The only difference between the arms is the pre-filter section of the card.

## Requirements

- **FR-001 Pin.** After the first acceptance criterion of #39 lands, record the commits of `ai-review-ci` and `ai` and the blob ID of the card. Build both arms from `git archive` of the skill at that commit: treatment unchanged; control with the pre-filter section removed and nothing else changed (the "Disposition pressure test" stays in both). Record the difference.
- **FR-002 Cases.** A case is one real review finding with: its original text, the source diff or tree at its commit, the expected disposition (or the admissible and inadmissible sets), and the governing policy. The only ground of a label is an owner statement about that finding, with a locator (PR comment, issue comment or transcript path and line). A candidate without that ground is excluded and listed with the reason. The three cases of "Established facts" are the development cases: the pre-filter text was written from them, so the report gives their result apart from that of independent cases.
- **FR-003 Search.** Search for independent cases in the slices of `dzackgarza/agent-transcripts` that are not searched yet, and in the owner's PRs. The search record names each searched slice, the query and the result. A miss is stated for the searched slice only.
- **FR-004 Coverage.** One table lists each decision of the pre-filter (each gate and forced disposition) and a positive and a negative control, with its grounded cases or "no grounded case". For lines with no case, one comment on #14 lists candidate findings and asks the owner for the expected disposition of each; an answer is an owner statement.
- **FR-005 Runs.** Role B starts through the same primitive and prompt as the local adapter, with one finding and an export of the reviewed tree. It gets no reply, no landed disposition and no label. Each case runs three times in each arm, each in a separate session, on one model and effort. A run that read the label, the other arm or the source PR discussion is invalid and runs again.
- **FR-006 Score.** Scoring uses only the fields that both arms produce; the `Pre-filter:` line counts for nothing. Report for each arm: agreement with the labels, wrong acceptances, wrong rejections, the judgement of the claim against the judgement of the proposed fix, and the error pattern of each failing record with its quoted sentence.
- **FR-007 Report.** The report gives the conclusion (supported, not supported, impaired, mixed) from the per-case counts, names each uncovered line of the coverage table, and gives no result for it. Inputs, records, transcripts, the scorer and the report are kept in `ai-review-ci` beside the skill. No file quotes an owner statement from a transcript; a case cites the locator.
- **FR-008 Changes.** A change of the card is justified only by an error pattern that occurs in the records. It is made in `ai-review-ci`, added as a further arm, and kept only when the failure no longer occurs and no other case gets worse. The agent does not remove the section; removal is the owner's decision.
- **FR-009 Summary.** One comment on #14 links the report and states the conclusion, the uncovered lines and each card change with its commit.

## Acceptance

- Each case file has a locator of an owner statement, and the excluded list gives a reason for each exclusion.
- The recorded difference of the arms is the removal of the section.
- The report shows, for each case, the result of each arm over three valid runs, and a second run of the scorer on the saved records gives the same scores.
- The summary comment exists.

## Out of scope

Integration of the canonical skill (#39); resumable loops (#15).
