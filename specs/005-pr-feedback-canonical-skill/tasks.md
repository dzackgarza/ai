# Tasks: canonical PR-feedback skill

One commit per task. Changes in `ai-review-ci` land under that repository's workflow.

- [x] **T001** List each sentence of the adapter's prompts that is procedure, with the card passage that owns its rule or "no card" (four are known to have none). Add each "no card" rule to the canonical cards in `ai-review-ci`, replace the deleted gate by the collector there (FR-002), and correct the collector path of the collect card (FR-000). Acceptance: the list is in the commit body and has no "no card" row left.
- [x] **T002** (after T001) Add the collector test of FR-004 in `ai-review-ci`. Acceptance: it passes on the present collector and fails when the pending count is altered.
- [x] **T003** (after T001) Thin `opencode/workflows/pr-feedback-triage.js` to FR-001, add the workflow link to `just install` (FR-000), and correct `opencode/skills/git-guidelines` to FR-005. Acceptance: the first check of `spec.md`, "Acceptance", holds; the adapter's arguments, phases and routing are unchanged in the diff.
- [x] **T004** Add the validator to the `test` recipe (FR-006), move `version` and `prerequisites` under `metadata` in the five skills, and post the question of OD-1 on #39. Acceptance: the third check of "Acceptance" holds.
- [ ] **T005** (after T002 to T004) Run the installed command on one real pull request and post the comment of FR-007. Acceptance: each originating item has its reply URL in the comment.
