---
name: "speckit-tasks"
description: "Generate an actionable, dependency-ordered tasks.md for the feature based on available design artifacts."
compatibility: "Requires spec-kit project structure with .specify/ directory"
metadata:
  author: "github-spec-kit"
  source: "templates/commands/tasks.md"
---


## User Input

```text
$ARGUMENTS
```

You **MUST** consider the user input before proceeding (if not empty).

## Mathematical tasks

Generate mathematical tasks only in the native `research-plan` statement-definition
workflow, using [[speckit-specify/SKILL#mathematical-specifications|speckit-specify]]
and the actual authorized task order. Follow
[[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] for code changes.
The software-only MVP scope, optional tests and model/service/API phases below do
not determine mathematical acceptance.

- Cover the whole assigned result and retain existing task IDs and ownership.
  Complete semantic definitions and compile literal `P` in the statement workflow.
  Reference the exact committed declarations in `~/gitclones/lean-categories` from
  the existing task text and native binding; other repositories keep references.
- A proof/disproof task consumes that fixed `P` and its fixed semantic dependencies.
  Its output is a directly checked proof of `P` or `¬ P`. Use the actual native
  checker command discovered in the statement workflow, regardless of whether
  software tests were requested. Preserve independent kernel replay with native
  Lake's `--paranoid` option and the original assignment's applicable editorial,
  consumer and external delivery obligations after the mathematical check.
- Keep task order and dependencies in the existing feature artifacts. The proof
  workflow consumes the completed producer's `P` and has no return to planning.
  Auxiliary lemmas and experiments may concern other statements; task acceptance
  still requires a checked term of `P` or `¬ P`.

## Pre-Execution Checks

**Check for extension hooks (before tasks generation)**:
- Check if `.specify/extensions.yml` exists in the project root.
- If it exists, read it and look for entries under the `hooks.before_tasks` key
- If the YAML cannot be parsed or is invalid, do not skip silently: tell the user that `.specify/extensions.yml` could not be read (include the parser error) and that no hooks were checked, including any mandatory (`optional: false`) hooks registered there, then continue normally
- Filter out hooks where `enabled` is explicitly `false`. Treat hooks without an `enabled` field as enabled by default.
- For each remaining hook, do **not** attempt to interpret or evaluate hook `condition` expressions:
  - If the hook has no `condition` field, or it is null/empty, treat the hook as executable
  - If the hook defines a non-empty `condition`, skip the hook and leave condition evaluation to the HookExecutor implementation
- When constructing command invocations from hook command names, replace dots (`.`) with hyphens (`-`). For example, `speckit.git.commit` → `$speckit-git-commit`.
- For each executable hook, output the following based on its `optional` flag:
  - **Optional hook** (`optional: true`):
    ```
    ## Extension Hooks

    **Optional Pre-Hook**: {extension}
    Command: `/{command}`
    Description: {description}

    Prompt: {prompt}
    To execute: `/{command}`
    ```
  - **Mandatory hook** (`optional: false`):
    ```
    ## Extension Hooks

    **Automatic Pre-Hook**: {extension}
    Executing: `/{command}`
    EXECUTE_COMMAND: {command}

    Wait for the result of the hook command before proceeding to the Outline.
    ```
    After emitting the block above you MUST actually invoke the hook and wait for it to finish before continuing. Run it the same way you would run the command yourself in this agent/session (the invocation may differ from the literal `{command}` id shown above, e.g. a skills-mode agent runs it as `/skill:speckit-...` or `$speckit-...`). Emitting the block alone does not run the hook.
- If no hooks are registered or `.specify/extensions.yml` does not exist, skip silently

## Outline

For mathematics, retain the existing task identities, order and complete targets
under the mathematical requirements above. The software generation outline and
user-story phases below apply to software assignments.

1. **Setup**: Run `.specify/scripts/bash/setup-tasks.sh --json` from repo root and parse FEATURE_DIR, TASKS_TEMPLATE_CONTENT, TASKS_TEMPLATE, and AVAILABLE_DOCS list. `FEATURE_DIR` and `TASKS_TEMPLATE` must be absolute paths when provided. `AVAILABLE_DOCS` is a list of document names/relative paths available under `FEATURE_DIR` (for example `research.md` or `contracts/`). For single quotes in args like "I'm Groot", use escape syntax: e.g 'I'\''m Groot' (or double-quote if possible: "I'm Groot").

2. **Load design documents**: Read from FEATURE_DIR:
   - **Required**: plan.md (tech stack, libraries, structure), spec.md (user stories with priorities)
   - **Optional**: data-model.md (entities), contracts/ (interface contracts), research.md (decisions), quickstart.md (test scenarios)
   - **IF EXISTS**: Load `.specify/memory/constitution.md` for project principles and governance constraints
   - Note: Not all projects have all documents. Generate tasks based on what's available.

3. **Execute task generation workflow**:
   - Load plan.md and extract tech stack, libraries, project structure
   - Load spec.md and extract user stories with their priorities (P1, P2, P3, etc.)
   - If data-model.md exists: Extract entities and map to user stories
   - If contracts/ exists: Map interface contracts to user stories
   - If research.md exists: Extract decisions for setup tasks
   - Start with the outcomes and demonstrations in the plan. Apply [Milestones and budgets](../../../spec-kit/workflows/README.md#milestones-and-budgets) before listing tasks. Derive the tasks needed for each result.
   - Record prerequisites for each task, including work in other features, in its `prerequisites` field
   - Turn every need into a task: data, an install, a tool or connector, a review or implementation in another repository that no task meets yet becomes a task that addresses it, listed as a prerequisite. A missing specification or decision returns to planning and is written now, never made a task (see Task Generation Rules)
   - Budget each unit and check the total for each outcome across owners. Review every boundary, especially those with three or fewer tasks. Verify that every task serves the demonstration and that all parts of it are covered. Replan fragments and mixed batches without padding.
   - Create parallel execution examples per user story
   - Validate task completeness (each user story has all needed tasks, independently testable)

4. **Write the plan and render tasks.md** using the canonical structure below. For software outside owner-sdd with a phase template, fill in:
   - Correct feature name from plan.md
   - Phase 1: Setup tasks (project initialization)
   - Phase 2: Foundational tasks (blocking prerequisites for all user stories)
   - Phase 3+: One phase per user story (in priority order from spec.md)
   - Each phase includes: story goal, independent test criteria, tests (if requested), implementation tasks
   - Final Phase: Only supported tuning, hardening and rare cases that remain after the real journeys work.
   - All tasks must follow the strict checklist format (see Task Generation Rules below)
   - Clear file paths for each task
   - For `owner-sdd`, let the workflow derive the dependency graph from these records
   - Parallel execution examples per story
   - Implementation strategy section (MVP first, incremental delivery)

## Mandatory Post-Execution Hooks

**You MUST complete this section before reporting completion to the user.**

Check if `.specify/extensions.yml` exists in the project root.
- If it does not exist, or no hooks are registered under `hooks.after_tasks`, skip to the Completion Report.
- If it exists, read it and look for entries under the `hooks.after_tasks` key.
- If the YAML cannot be parsed or is invalid, do not skip silently: tell the user that `.specify/extensions.yml` could not be read (include the parser error) and that no hooks were checked, including any mandatory (`optional: false`) hooks registered there, then continue to the Completion Report.
- Filter out hooks where `enabled` is explicitly `false`. Treat hooks without an `enabled` field as enabled by default.
- For each remaining hook, do **not** attempt to interpret or evaluate hook `condition` expressions:
  - If the hook has no `condition` field, or it is null/empty, treat the hook as executable
  - If the hook defines a non-empty `condition`, skip the hook and leave condition evaluation to the HookExecutor implementation
- When constructing command invocations from hook command names, replace dots (`.`) with hyphens (`-`). For example, `speckit.git.commit` → `$speckit-git-commit`.
- For each executable hook, output the following based on its `optional` flag:
  - **Mandatory hook** (`optional: false`) — **You MUST emit `EXECUTE_COMMAND:` for each mandatory hook**:
    ```
    ## Extension Hooks

    **Automatic Hook**: {extension}
    Executing: `/{command}`
    EXECUTE_COMMAND: {command}
    ```
    After emitting the block above you MUST actually invoke the hook and wait for it to finish before continuing. Run it the same way you would run the command yourself in this agent/session (the invocation may differ from the literal `{command}` id shown above, e.g. a skills-mode agent runs it as `/skill:speckit-...` or `$speckit-...`). Emitting the block alone does not run the hook.
  - **Optional hook** (`optional: true`):
    ```
    ## Extension Hooks

    **Optional Hook**: {extension}
    Command: `/{command}`
    Description: {description}

    Prompt: {prompt}
    To execute: `/{command}`
    ```

## Completion Report

For mathematics, report the exact statement sources and native proof/disproof checks
bound to the assigned tasks. The software summary below does not define its scope.

Output path to generated tasks.md and summary:
- Total task count
- Task count per user story
- Parallel opportunities identified
- Independent test criteria for each story
- Suggested MVP scope (typically just User Story 1)
- Format validation: Confirm ALL tasks follow the checklist format (checkbox, ID, labels, file paths)

Context for task generation: $ARGUMENTS

The tasks.md should be immediately executable - each task must be specific enough that an LLM can complete it without additional context.

## Task Generation Rules

Use the [planning decisions](../../../spec-kit/workflows/README.md#software-planning-decisions).
Before any coding task, verify actual source types, module responsibilities
and ownership in the plan. Return a missing decision to planning. Link
each task to the story it serves directly or through its consumer. Start
with the minimal architecture and UI skeleton, then the happy path on
real data. Fix blockers found there immediately. Keep justified tuning
and rare cases last. Omit speculative work. Recheck every added acceptance
condition against its source and cite the evidence for numeric targets.

**Canonical structured plan (`specs/<feature>/plan.json`).** For `owner-sdd` and all new
or migrated features, write `specs/<feature>/plan.json` conforming to
`spec-kit/schemas/plan.v1.schema.json` instead of hand-editing Markdown checklists or
embedded `itree-task-document:v1` blocks. Validate with `speckit validate specs/<feature>/plan.json`,
load into the shared `workflow.*` store with `speckit load`, and generate human-readable
Markdown/DAG views strictly one-way via `speckit render tasks` / `speckit render graph`.
Never store mutable completion checkboxes inside `plan.json`.

**Search before a Lean task.** Published formalizations grow every few weeks, so a proof that
a plan calls for may already exist. Before writing a task whose unit has a `.lean` path, search
Mathlib and the recent releases through the formalization corpus, and record the result in
`formalization_search`. A result that exists becomes a task to use or port it. `speckit validate`
refuses an open Lean task without a record. The fields and results are defined in
[Search before proving](../../../spec-kit/workflows/README.md#search-before-proving).

**One unit is one commit.** A unit is one task, or tasks so tightly coupled that they land
together. Derive units from each milestone's `deliverable`, `inspect`, `acceptance_cmd`, and
`budget_hours` (at most 4h per unit and 48h per milestone). Give each task explicit
`prerequisites` (local task IDs or typed `{"issue": "owner/repo#N", "task": "T001"}` objects).
The `prerequisites` field is the only statement of order; a description or acceptance states
no order or wait of its own. A need
that no task meets yet (data, an install, a tool or connector, a review, implementation
in another repository) is a task that addresses it. A missing specification, interface or
decision is never a task: write it now, in the repository that owns it. Implementation in
another repository is a local task that links to a fully specified milestone there and is
accepted on that milestone's delivered result. No task tells its implementer to plan,
specify or decide. A version
difference between sources is a reconciliation task, not a condition on using them.
Acceptance uses the evidence that decides the question: where documented source, a
published interface or the code decides it, a task adds no runtime, live-install,
service or version gate, and no task exists only to run such a gate. Acceptance that
depends on an event (a CI run, a scheduled cycle, a deploy) makes causing the event part
of the task and bounds the check by the event's known duration.
Never write a task as something that waits for, or cannot proceed without, something
the plan could address. See the runbook,
[Native Git checkpoints](../../../spec-kit/workflows/README.md#native-git-checkpoints).
The first ready unit in list order binds. Each
task names its acceptance check and the private `just` recipe that runs it at the unit's
commit. Each milestone names the same for its push, which happens when its last unit
lands. The implementing agent cannot change
these or commit. Write them so that a unit lands whole. See
[Git delivery](../../../docs/operating-constraints.md#git-delivery).

**CRITICAL**: Tasks MUST be organized by user story to enable independent implementation and testing.

**Acceptance tests come first.** Planning writes the acceptance tests of each unit and milestone before implementation. Implementers keep them fixed. Generate further test tasks only if the feature specification or the user requests them.

### Checklist format for software outside owner-sdd

Every task MUST strictly follow this format:

```text
- [ ] [TaskID] [P?] [Story?] Description with file path
```

**Format Components**:

1. **Checkbox**: ALWAYS start with `- [ ]` (markdown checkbox)
2. **Task ID**: Sequential number (T001, T002, T003...) in execution order
3. **[P] marker**: Include ONLY if task is parallelizable (different files, no dependencies on incomplete tasks)
4. **[Story] label**: REQUIRED for user story phase tasks only
   - Format: [US1], [US2], [US3], etc. (maps to user stories from spec.md)
   - Setup phase: NO story label
   - Foundational phase: NO story label
   - User Story phases: MUST have story label
   - Polish phase: NO story label
5. **Description**: Clear action with exact file path

**Examples**:

- ✅ CORRECT: `- [ ] T001 Create project structure per implementation plan`
- ✅ CORRECT: `- [ ] T005 [P] Implement authentication middleware in src/middleware/auth.py`
- ✅ CORRECT: `- [ ] T012 [P] [US1] Create User model in src/models/user.py`
- ✅ CORRECT: `- [ ] T014 [US1] Implement UserService in src/services/user_service.py`
- ❌ WRONG: `- [ ] Create User model` (missing ID and Story label)
- ❌ WRONG: `T001 [US1] Create model` (missing checkbox)
- ❌ WRONG: `- [ ] [US1] Create User model` (missing Task ID)
- ❌ WRONG: `- [ ] T001 [US1] Create model` (missing file path)

### Task Organization

1. **From User Stories (spec.md)** - PRIMARY ORGANIZATION:
   - Each user story (P1, P2, P3...) gets its own phase
   - Map all related components to their story:
     - Models needed for that story
     - Services needed for that story
     - Interfaces/UI needed for that story
     - If tests requested: Tests specific to that story
   - Mark story dependencies (most stories should be independent)

2. **From Contracts**:
   - Map each interface contract → to the user story it serves
   - If tests requested: Each interface contract → contract test task [P] before implementation in that story's phase

3. **From Data Model**:
   - Map each entity to the user story(ies) that need it
   - If entity serves multiple stories: Put in earliest story or Setup phase
   - Relationships → service layer tasks in appropriate story phase
   - For each field with constraints in data-model.md (max length, nullable/required, enum values, validation rules), quote the constraint verbatim in the task description so it is not left to implementation-time discretion

4. **From Setup/Infrastructure**:
   - Shared infrastructure → Setup phase (Phase 1)
   - Foundational/blocking tasks → Foundational phase (Phase 2)
   - Story-specific setup → within that story's phase

### Phase Structure

- **Phase 1**: Setup (project initialization)
- **Phase 2**: Foundational (blocking prerequisites - MUST complete before user stories)
- **Phase 3+**: User Stories in priority order (P1, P2, P3...)
  - Within each story: Tests (if requested) → Models → Services → Endpoints → Integration
  - Each phase should be a complete, independently testable increment
- **Final Phase**: Remaining justified work, with cited evidence for each performance target.

## Done When

- [ ] tasks.md generated with all phases, task IDs, and file paths
- [ ] Every mathematical proof/disproof task consumes the compiled, fixed `P` and requires a directly checked proof of `P` or `¬ P`
- [ ] Extension hooks dispatched or skipped according to the rules in Mandatory Post-Execution Hooks above
- [ ] Completion reported with the mathematical statement bindings or the software task count, story breakdown and MVP scope
