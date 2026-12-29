<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks: planning and resume guidance

- **Feature:** `007-native-state-ownership-guidance`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks: planning and resume guidance
- **Deliverable:** Tasks: planning and resume guidance
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 2h

### U01 (T001) — 1h [standard]
- [x] T001 Find each place in `opencode/skills/plan/` (the skill and its `references/`), `project-initialization`, `agent-memory` and the runbook section "Single entry point" that tells the agent to write plans, tasks or progress to an issue or to agent-memory, or to wait for approval. Acceptance: the commit body lists each locator.
  - Acceptance: see spec.md and plan.md

### U02 (T002) — 1h [standard]
- [x] T002 (after T001) Write the runbook section (FR-003 to FR-006), rewrite "Plan ownership" in `opencode/skills/plan/SKILL.md` (FR-001, FR-002), and correct each place from T001 (FR-007, FR-008). Acceptance: the three checks of `spec.md`, "Acceptance", hold; the skill-link check of the commit hook passes.
  - Acceptance: see spec.md and plan.md
