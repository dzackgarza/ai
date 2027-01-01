---
name: "speckit-plan"
description: "Execute the implementation planning workflow using the plan template to generate design artifacts."
compatibility: "Requires spec-kit project structure with .specify/ directory"
metadata:
  author: "github-spec-kit"
  source: "templates/commands/plan.md"
---


## User Input

```text
$ARGUMENTS
```

You **MUST** consider the user input before proceeding (if not empty).

## Mathematical planning

Use this skill for mathematics only within the native `research-plan`
statement-definition workflow. Load the full source and formal declarations required
by [[speckit-specify/SKILL#mathematical-specifications|speckit-specify]]. Follow
[[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] for code changes.

- Plan and complete the source reading, library reuse, semantic definitions and
  statement compilation needed to output literal `P`. Discover the actual upstream
  tools and native checker commands here; record their concrete invocations in the
  existing plan or validation guide. Do not invent unavailable commands or wrappers.
- Keep owned Lean in `~/gitclones/lean-categories`. Other repositories reference its
  exact statement commit, modules and declarations. Use the existing feature
  artifacts; software data-model and API-contract templates do not replace Lean.
- Resolve missing definitions and failed statement checks before the statement
  workflow completes. Preserve every obligation in the assigned source. Bind the
  completed `P`, its semantic definitions and dependencies as the immutable input
  to the separate `research-task` proof/disproof workflow.
- Proof/disproof does not invoke this skill, revise this plan's statement authority
  or return to statement formalization. Its checked output must have type `P` or
  `¬ P` for the exact input; a different proposition does not resolve that task.
- Retain the original assignment's applicable editorial, consumer and external
  delivery requirements after the native proof check. Keep independent kernel
  replay in that check; use native Lake's `--paranoid` option.

## Pre-Execution Checks

**Check for extension hooks (before planning)**:
- Check if `.specify/extensions.yml` exists in the project root.
- If it exists, read it and look for entries under the `hooks.before_plan` key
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

For mathematics, use the mathematical planning requirements above and the native
workflow's existing feature artifacts. The software design phases below apply to
software assignments; they do not create a second mathematical workflow.

1. **Setup**: Run `.specify/scripts/bash/setup-plan.sh --json` from repo root and parse JSON for FEATURE_SPEC, IMPL_PLAN, FEATURE_DIR, BRANCH. For single quotes in args like "I'm Groot", use escape syntax: e.g 'I'\''m Groot' (or double-quote if possible: "I'm Groot").

2. **Load context**: Read FEATURE_SPEC and `.specify/memory/constitution.md`. Load IMPL_PLAN template (already copied).

3. **Execute plan workflow**: Follow the structure in IMPL_PLAN template to:
   - Record only sourced constraints. Treat an absent target as out of scope. Resolve unknowns that affect the real journey.
   - Fill Constitution Check section from constitution
   - Evaluate gates (ERROR if violations unjustified)
   - Start with the journeys and map the features they motivate
   - Phase 0: Research prior art, reuse and UI references in research.md
   - Phase 1: Generate data-model.md, contracts/, quickstart.md
   - Phase 2: Order delivery and audit the evidence before review
   - Re-evaluate Constitution Check post-design
   - Before deriving tasks, apply [Milestones and budgets](../../../spec-kit/workflows/README.md#milestones-and-budgets). Identify each complete behavior or mathematical result and the example a person can inspect. Decide which parts belong together by testing what that example requires.
   - Finish the planning of every repository of the owner that the work needs: write the interface, specification and milestone in the repository that owns them and link to them. Leave no decision and no planning task for implementation. Assign what does not fit this version to a later one (runbook, Constitution defaults, *Complete planning* and *Versions and milestones*)

## Mandatory Post-Execution Hooks

**You MUST complete this section before reporting completion to the user.**

Check if `.specify/extensions.yml` exists in the project root.
- If it does not exist, or no hooks are registered under `hooks.after_plan`, skip to the Completion Report.
- If it exists, read it and look for entries under the `hooks.after_plan` key.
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

Command ends after the Phase 2 audit. Report branch, IMPL_PLAN path, and generated artifacts.

## Phases

### Establish the journeys

For software follow [Software planning decisions](../../../spec-kit/workflows/README.md#software-planning-decisions).
At the owner-sdd plan gate run `speckit-flow planning show RUN_ID`.
File each answer with `speckit-flow planning answer RUN_ID` on standard
input as the evidence becomes available. Include retained plans. Reuse
the accepted design and spec. For each story record the actor, real
starting data, trigger, steps, friction and intended experience through
the visible result. Link each feature to a step.
Where the solution is open, identify the obstacle and the observation
that would change the choice of solution.

### Phase 0: Research and reuse

Look first for a complete solution, then reusable pieces in the owner's
tools, platform, libraries and comparable products. Cite what fits,
what can be removed, and why any new code, state, dependencies or
maintenance are necessary. Look for measures and published baselines
under comparable conditions. Record the sources in `research.md`.
Search for the effect under other names and settings. Compare direct
use, extension and composition against the actual cost of ownership.

For a UI, collect and inspect reference images of the same journeys in
premium iOS apps before settling the design. Record app, screen, source
and image link or local capture. Explain what the hierarchy, typography,
navigation and feedback teach and which choices follow. Reuse the
product research where it covers these states. Skip for nonvisual work.
For a redesign, preserve evidence of the current state. Use stills for
layout and a sequence of states for claims about interaction. Identify
what works today and what the reference would change.
If a choice remains open, compare the same task and content across
alternatives. State which observation would settle the choice.

1. **Extract unknowns from Technical Context** above:
   - For each NEEDS CLARIFICATION → research task
   - For each dependency → best practices task
   - For each integration → patterns task

2. **Generate and dispatch research agents**:

   ```text
   For each unknown in Technical Context:
     Task: "Research {unknown} for {feature context}"
   For each technology choice:
     Task: "Find best practices for {tech} in {domain}"
   ```

3. **Consolidate findings** in `research.md` using format:
   - Decision: [what was chosen]
   - Rationale: [why chosen]
   - Alternatives considered: [what else evaluated]

**Output**: research.md with all NEEDS CLARIFICATION resolved

### Phase 1: Design & Contracts

**Prerequisites:** `research.md` complete

1. **Model actual sources before code** in `data-model.md`. Check real records against their schemas. Assign parsing, state, persistence and presentation to modules and name their owners. Include concrete field types, units, nullability and identifiers.
   - Entity name, fields, relationships
   - Trace a real item through reads and writes to catch duplicate state
     and mistaken assumptions about identity.
   - Validation rules from requirements
   - State transitions if applicable

2. **Define interface contracts** (if project has external interfaces) → `/contracts/`:
   - Identify what interfaces the project exposes to users or other systems
   - Document the contract format appropriate for the project type
   - Examples: public APIs for libraries, command schemas for CLI tools, endpoints for web services, grammars for parsers, UI contracts for applications
   - Skip if project is purely internal (build scripts, one-off tools, etc.)

3. **Create quickstart validation guide** → `quickstart.md`:
   - Document runnable validation scenarios that prove the feature works end-to-end
   - Include prerequisites, setup commands, test/run commands, and expected outcomes
   - Use links or references to contracts and data model details instead of duplicating them
   - Do not include full implementation code, model/service/controller bodies, migrations, or complete test suites
   - Keep this artifact as a validation/run guide; implementation details belong in `tasks.md` and the implementation phase

**Output**: data-model.md, /contracts/*, quickstart.md

### Phase 2: Order and evidence audit

Start with the smallest architecture and UI skeleton that support the
first journey. Connect real data and deliver the happy path. Resolve
blockers seen on current inputs immediately. Schedule justified tuning
and rare paths later. Leave an unused path out when it has no impact
on the user, data or required contract.
Include setup with its first consumer unless it has an independent
result to check.

Read back every obligation and acceptance test against its source.
Distinguish owner constraints from observations and design choices.
Require a cited measurement or publication for each proposed numeric
target, including conditions and why it applies. A benchmark alone
does not create a requirement. Replace unsupported claims with grounded
behaviour or remove them throughout the spec, plan and checks. Revisit
the earliest affected decision and repeat the audit after edits.
Check the reverse direction too. Find the demonstration for every
original obligation. Separate deferred work from discarded ideas.
Reject a proxy that can pass while the user's actual journey fails.
Choose a starting state that would expose a missing feature. For a
claimed speedup, check that both versions did comparable work and
that ordinary variation cannot explain the difference.

## Key rules

- Use absolute paths for filesystem operations; use project-relative paths for references in documentation
- ERROR on gate failures or unresolved clarifications

## Done When

- [ ] Plan workflow executed and design artifacts generated
- [ ] Mathematical planning completes the definitions and compiled `P`, with actual native check commands and an immutable handoff to proof/disproof
- [ ] Extension hooks dispatched or skipped according to the rules in Mandatory Post-Execution Hooks above
- [ ] Completion reported to user with branch, plan path, and generated artifacts
