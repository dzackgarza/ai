# Tasks for [Evaluate isolated Lean header snapshots for repeated proof attempts](https://github.com/dzackgarza/ai/issues/116)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: docs/research/isolated-lean-header-snapshots.md
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "SC-001"]
    evidence = {"pending": "focused evidence for T001"}
    goals = []
    description = "Read sources and inspect current pinned Lean/LSP/REPL and native incremental machinery; establish actual repeated-check bottleneck on real runs and write the safe header-snapshot design/controls."
    acceptance = "The report cites pinned versions/behavior, records the option-collision/dependency-byte-identity/concurrency limitations and request-relevant controls, establishes via actual run evidence whether repeated cold checks are a bottleneck, and defines fixed-goal real comparison tasks."
### Unit 2: T002
Paths: docs/research/isolated-lean-header-snapshots.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-003", "FR-004", "FR-005", "SC-002"]
    evidence = {"pending": "focused evidence for T002"}
    goals = []
    description = "Reproduce and compare ordinary workflow, persistent tooling and safely adapted isolated header snapshots on real formalization assignments with fixed budgets, including adversarial controls and authoritative final verification."
    acceptance = "Each trial has the same fixed goals/budget/independent review; the report records complete original result or route improvement under same budget, construction/memory/disk/invalidation/failure costs, correct cache rejection/fallback for changed options/dependencies/worktrees/concurrency, and final uncached native Comparator/axiom evidence."
### Unit 3: T003
Paths: opencode/skills/lean4/skills/lean4/references/lean-lsp-server.md, opencode/skills/lean4/skills/lean4/**, .specify/extensions/mathematical-research/skills/research-formalize/SKILL.md, .specify/extensions/mathematical-research/workflows/formalization.yml, scripts/lean_actions.py, justfile
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-005", "SC-003"]
    evidence = {"pending": "focused evidence for T003"}
    goals = []
    description = "Integrate only the simplest warranted reusable tool/skill/recipe via existing Spec Kit workflow, or record the substantive finding at the owning source; preserve trust/independence."
    acceptance = "The report states the decision; any adoption stays in existing tooling/skill owners, has safe immutable publication/fallback, preserves authoritative acceptance, passes focused checks and adds no new trust root/compulsory stage/scheduler."
<!-- itree-task-document:v1:end -->
