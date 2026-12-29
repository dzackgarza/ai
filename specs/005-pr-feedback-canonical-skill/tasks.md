<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks: canonical PR-feedback skill

- **Feature:** `005-pr-feedback-canonical-skill`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks: canonical PR-feedback skill
- **Deliverable:** Tasks: canonical PR-feedback skill
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 5h

### U01 (T001) — 1h [standard]
- [x] T001 List each sentence of the adapter's prompts that is procedure, with the card passage that owns its rule or "no card" (four are known to have none). Add each "no card" rule to the canonical cards in `ai-review-ci`, replace the deleted gate by the collector there (FR-002), and correct the collector path of the collect card (FR-000). Acceptance: the list is in the commit body and has no "no card" row left.
  - Acceptance: see spec.md and plan.md

### U02 (T002) — 1h [standard]
- [x] T002 (after T001) Add the collector test of FR-004 in `ai-review-ci`. Acceptance: it passes on the present collector and fails when the pending count is altered.
  - Acceptance: see spec.md and plan.md

### U03 (T003) — 1h [standard]
- [x] T003 (after T001) Thin `opencode/workflows/pr-feedback-triage.js` to FR-001, add the workflow link to `just install` (FR-000), and correct `opencode/skills/git-guidelines` to FR-005. Acceptance: the first check of `spec.md`, "Acceptance", holds; the adapter's arguments, phases and routing are unchanged in the diff.
  - Acceptance: see spec.md and plan.md

### U04 (T004) — 1h [standard]
- [x] T004 Add the validator to the `test` recipe (FR-006), move `version` and `prerequisites` under `metadata` in the five skills, and post the question of OD-1 on #39. Acceptance: the third check of "Acceptance" holds.
  - Acceptance: see spec.md and plan.md

### U05 (T005) — 1h [standard]
- [ ] T005 (after T002 to T004) Run the installed command on one real pull request and post the comment of FR-007. Acceptance: each originating item has its reply URL in the comment.
  - Acceptance: see spec.md and plan.md
