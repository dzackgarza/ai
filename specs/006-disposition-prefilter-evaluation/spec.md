# Evaluate the disposition pre-filter of the canonical PR-feedback skill

**Issue**: [dzackgarza/ai#14](https://github.com/dzackgarza/ai/issues/14), section "Current contract".

## Question

Does the mandatory ordered pre-filter of `skills/pr-feedback-triage/references/disposition.md` (`ai-review-ci`) make role B's dispositions agree better with dispositions that the owner determined? The answer can be no.

## Design

A two-arm comparison on identical inputs. The only difference between the arms is the pre-filter section of the card.

## Requirements

- **FR-001 Pin.** After the first acceptance criterion of #39 lands, record the commits of `ai-review-ci` and `ai` and the blob ID of the card. Build both arms from `git archive` of the skill at that commit: treatment unchanged; control with the pre-filter section removed and nothing else changed (the "Disposition pressure test" stays in both). Record the difference.
- **FR-002 Cases.** A case is one real review finding with: its original text, the source diff or tree at its commit, the expected disposition (or the admissible and inadmissible sets), and the governing policy. The only ground of a label is an owner statement about that finding, with a locator (PR comment, issue comment or transcript path and line). A candidate without that ground is excluded and listed with the reason. The three examples of PR #7 named in the original issue have no such ground there and are excluded unless their source is recovered.
- **FR-003 Search.** Recover cases from the owner's PRs and from `dzackgarza/agent-transcripts`. The search record names each searched slice, the query and the result. A miss is stated for the searched slice only.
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
