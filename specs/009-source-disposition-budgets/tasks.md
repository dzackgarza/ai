<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks: budgets and source dispositions

- **Feature:** `009-source-disposition-budgets`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks: budgets and source dispositions
- **Deliverable:** Tasks: budgets and source dispositions
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 2h

### U01 (T001) — 1h [standard]
- [x] T001 Write the section "External-source cascades" (FR-001 to FR-007) in `opencode/skills/zotero/SKILL.md` and add the one linking sentence to `opencode/skills/zotero/zotero-metadata-proof.md`. Acceptance: the three checks of `spec.md`, "Acceptance", hold; the skill-link check of the commit hook passes.
  - Acceptance: see spec.md and plan.md

### U02 (T002) — 1h [standard]
- [x] T002 Bug route: a test that runs `lit_search.py --source all` with one failing source and expects that source and its error in the output; then the correction (FR-009). Acceptance: the test fails before and passes after.
  - Acceptance: see spec.md and plan.md
