---
name: "speckit-implement"
description: "Execute the implementation plan by processing and executing all tasks defined in tasks.md"
compatibility: "Requires spec-kit project structure with .specify/ directory"
metadata:
  author: "github-spec-kit"
  source: "templates/commands/implement.md"
---


## Mathematical execution

Use this skill for mathematics in the native `research-task` proof/disproof workflow.
The completed `research-plan` statement-definition workflow supplies literal `P`.
This workflow consumes `P`; it cannot invoke specify, plan or tasks to change it.
Follow [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] for code changes.

- Read `P` from the native binding's exact committed module and declaration in
  `~/gitclones/lean-categories`, including its definitions and dependency pins.
  Run the workflow's actual input check. A missing or invalid binding fails that
  check; it grants no authority to create a replacement target or reopen planning.
- Preserve `P`, its hypotheses, quantifiers, semantic definition bodies, maps and
  imported dependency revisions throughout the run. Add proof helpers as needed
  without changing those inputs. Write owned Lean proofs in `lean-categories`;
  other repositories reference the formal owner's exact sources.
- Produce a Lean term of type `P` or `¬ P`. A counterexample counts only when its
  formal proof refutes this exact `P`. Failed tactics, failed compilation and a
  proof of another proposition do not establish either result.
- Run the native checker declared by the workflow on the actual proof artifact,
  with `--paranoid` for independent kernel replay in the existing shared Sage runtime.
  Require kernel checking against the fixed statement and dependencies, with only
  the permitted standard axioms (`propext`, `Classical.choice`, `Quot.sound`).
  Preserve the checker's sandbox and source-to-export binding. `sorry`, new axioms,
  substituted exports and a report of success cannot discharge the proof.
- Submit a checked term of the producer-supplied `P` or `¬ P`. Continue proof work
  after an unsuccessful attempt. The proof/disproof workflow cannot replace its
  supplied proposition or return to statement definition.
- After the native mathematical check, complete the original assignment's applicable
  editorial review, consumer checks, external delivery and publication. These stages
  preserve `P`; they neither replace its proof nor reopen statement definition.

## Fixed-task execution

In a native `research-task` run, use this section instead of the general
Outline and Completion Report below. The native binding supplies the
feature directory, exact ordered task IDs and approved planning revision.

1. At the repository root run
   `SPECIFY_FEATURE_DIRECTORY="$FEATURE" SPECIFY_FEATURE_NO_PERSIST=1 ~/ai/scripts/speckit-prerequisites --json --require-spec --require-tasks --include-tasks`,
   substituting the bound feature for `FEATURE`. Verify the returned
   feature directory. Read the bound plan, specification, exact task
   blocks, actual prerequisites, contracts and governing order. Read the
   approved revision, not an alternative active feature or a chat summary.
2. For mathematical proof/disproof, apply the fixed-input checks above; the
   statement and its definitions are read-only. For nonmathematical tasks,
   preserve evidence of a prerequisite or requirements-quality defect at
   the native dependency gate. The executor cannot change its planning
   authority, task order, acceptance or checklists.
3. Perform the assigned task IDs only, using their prescribed method,
   mathematical and repository skills, and required evidence. A task can
   itself require a proof, disproof, computation or reader-facing text.
   Mathematical statement definitions belong to the completed statement
   workflow. Run the applicable mandatory project
   hooks and shared Frontier hooks at their prescribed boundaries. Keep
   feedback on the exact focused case; reuse unchanged evidence. Do not
   perform generic project setup or alter unrelated files.
4. Do not commit or push: stage the task's paths and advance, and the workflow
   lands the task and runs its acceptance. Record the resulting commits and the required source, check and
   consumer evidence. Verify each assigned task's full acceptance, then
   submit at the applicable native result boundary. Do not choose more tasks,
   mark them complete, regenerate planning artifacts or close issues.
   The native workflow owns independent review, delivery and the assigned
   completion checkboxes.

The Pre-Execution Checks and Mandatory Post-Execution Hooks below still
apply to the assigned scope. A hook cannot authorize a change to the fixed
input or a return from proof/disproof to statement formalization. The
general Outline, feature-wide task selection and Done When conditions
are for ordinary nonmathematical, non-fixed-task assignments only.

## User Input

```text
$ARGUMENTS
```

You **MUST** consider the user input before proceeding (if not empty).

## Pre-Execution Checks

**Check for extension hooks (before implementation)**:
- Check if `.specify/extensions.yml` exists in the project root.
- If it exists, read it and look for entries under the `hooks.before_implement` key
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

## General implementation outline

Use this outline only for nonmathematical work outside a bound native research-task run.

Keep the edit loop on one exact case or one small relevant file. Use the repository's
focused recipe, as `docs/feedback-loops.md` of the `ai` repository explains, and save the
complete output.
Run the red proof once and the post-fix proof once; inspect the first failure before
changing inputs or rerunning. A file list, regex union, story loop, parallel suite
fan-out, or repeated flake hunt is a broader campaign and belongs only in an explicit
acceptance plan. Preparation, builds, provisioning, and live-service tests have
separate named owners and measured bounds; imports/preloads do none of them.

1. Run `~/ai/scripts/speckit-prerequisites --json --require-spec --require-tasks --include-tasks` from repo root and parse FEATURE_DIR and AVAILABLE_DOCS list. All paths must be absolute. For single quotes in args like "I'm Groot", use escape syntax: e.g 'I'\''m Groot' (or double-quote if possible: "I'm Groot").

2. **Check checklists status** (if FEATURE_DIR/checklists/ exists):
   - Treat checklist markers as evidence from the checklist owner: inspect their actual criteria; do not change markers merely to pass the gate
   - `checklists/requirements.md` is the built-in spec-quality checklist maintained by `$speckit-specify` and `$speckit-clarify`; custom checklists generated by `$speckit-checklist` are reviewer-owned requirements-quality review artifacts
   - For custom checklists, `[x]` means the reviewer determined the requirements-quality criterion is satisfied; it does NOT mean implementation work is complete
   - Scan all checklist files in the checklists/ directory
   - For each checklist, count:
     - Total items: All lines matching `- [ ]` or `- [X]` or `- [x]`
     - Checked items: Lines matching `- [X]` or `- [x]`
     - Unchecked items: Lines matching `- [ ]`
   - Create a status table:

     ```text
     | Checklist | Total | Checked | Unchecked | Status |
     |-----------|-------|---------|-----------|--------|
     | ux.md     | 12    | 12      | 0         | ✓ PASS |
     | test.md   | 8     | 5       | 3         | ✗ FAIL |
     | security.md | 6   | 6       | 0         | ✓ PASS |
     ```

   - Calculate overall status:
     - **PASS**: All checklists have 0 unchecked items
     - **FAIL**: One or more checklists have unchecked items

   - **If any checklist has unchecked items**:
     - Display the table with unchecked item counts
     - Investigate each unchecked item and correct the underlying specification, plan, task or implementation deficiency at its owner. Re-run the appropriate requirements review and record its actual verdict.
     - Do not request routine permission to ignore deficiencies or stop on a checkbox count. Continue authorized repair; use an explicit workflow blocker only for an unmet external dependency.

   - **If all checklists are checked**:
     - Display the table showing all checklists passed
     - Automatically proceed to step 3

3. Load and analyze the implementation context:
   - **REQUIRED**: Read tasks.md for the complete task list and execution plan
   - **REQUIRED**: Read plan.md for tech stack, architecture, and file structure
   - **IF EXISTS**: Read data-model.md for entities and relationships
   - **IF EXISTS**: Read contracts/ for API specifications and test requirements
   - **IF EXISTS**: Read research.md for technical decisions and constraints
   - **IF EXISTS**: Read .specify/memory/constitution.md for governance constraints
   - **IF EXISTS**: Read quickstart.md for integration scenarios

4. **Project Setup Verification**:
   - **REQUIRED**: Create/verify ignore files based on actual project setup:

   **Detection & Creation Logic**:
   - Check if the following command succeeds to determine if the repository is a git repo (create/verify .gitignore if so):

     ```sh
     git rev-parse --git-dir 2>/dev/null
     ```

   - Check if Dockerfile* exists or Docker in plan.md → create/verify .dockerignore
   - Check if .eslintrc* exists → create/verify .eslintignore
   - Check if eslint.config.* exists → ensure the config's `ignores` entries cover required patterns
   - Check if .prettierrc* exists → create/verify .prettierignore
   - Check if .npmrc or package.json exists → create/verify .npmignore (if publishing)
   - Check if terraform files (*.tf) exist → create/verify .terraformignore
   - Check if .helmignore needed (helm charts present) → create/verify .helmignore

   **If ignore file already exists**: Verify it contains essential patterns, append missing critical patterns only
   **If ignore file missing**: Create with full pattern set for detected technology

   **Common Patterns by Technology** (from plan.md tech stack):
   - **Node.js/JavaScript/TypeScript**: `node_modules/`, `dist/`, `build/`, `*.log`, `.env*`
   - **Python**: `__pycache__/`, `*.pyc`, `.venv/`, `venv/`, `dist/`, `*.egg-info/`
   - **Java**: `target/`, `*.class`, `*.jar`, `.gradle/`, `build/`
   - **C#/.NET**: `bin/`, `obj/`, `*.user`, `*.suo`, `packages/`
   - **Go**: `*.exe`, `*.test`, `vendor/`, `*.out`
   - **Ruby**: `.bundle/`, `log/`, `tmp/`, `*.gem`, `vendor/bundle/`
   - **PHP**: `vendor/`, `*.log`, `*.cache`, `*.env`
   - **Rust**: `target/`, `debug/`, `release/`, `*.rs.bk`, `*.rlib`, `*.prof*`, `.idea/`, `*.log`, `.env*`
   - **Kotlin**: `build/`, `out/`, `.gradle/`, `.idea/`, `*.class`, `*.jar`, `*.iml`, `*.log`, `.env*`
   - **C++**: `build/`, `bin/`, `obj/`, `out/`, `*.o`, `*.so`, `*.a`, `*.exe`, `*.dll`, `.idea/`, `*.log`, `.env*`
   - **C**: `build/`, `bin/`, `obj/`, `out/`, `*.o`, `*.a`, `*.so`, `*.exe`, `*.dll`, `autom4te.cache/`, `config.status`, `config.log`, `.idea/`, `*.log`, `.env*`
   - **Swift**: `.build/`, `DerivedData/`, `*.swiftpm/`, `Packages/`
   - **R**: `.Rproj.user/`, `.Rhistory`, `.RData`, `.Ruserdata`, `*.Rproj`, `packrat/`, `renv/`
   - **Universal**: `.DS_Store`, `Thumbs.db`, `*.tmp`, `*.swp`, `.vscode/`, `.idea/`

   **Tool-Specific Patterns**:
   - **Docker**: `node_modules/`, `.git/`, `Dockerfile*`, `.dockerignore`, `*.log*`, `.env*`, `coverage/`
   - **ESLint**: `node_modules/`, `dist/`, `build/`, `coverage/`, `*.min.js`
   - **Prettier**: `node_modules/`, `dist/`, `build/`, `coverage/`, `package-lock.json`, `yarn.lock`, `pnpm-lock.yaml`
   - **Terraform**: `.terraform/`, `*.tfstate*`, `*.tfvars`, `.terraform.lock.hcl`
   - **Kubernetes/k8s**: `*.secret.yaml`, `secrets/`, `.kube/`, `kubeconfig*`, `*.key`, `*.crt`

5. For `owner-sdd`, use the existing binding or run `speckit-flow bind RUN_ID`
   before editing. Apply steps 6–9 and the completion checklist only to the
   bound unit. Preserve the itree records and check only its boxes with `[x]`.
   The workflow checks committed prerequisites again before it lands the unit.
   For other software routes, parse tasks.md structure and extract:
   - **Task phases**: Setup, Tests, Core, Integration, Polish
   - **Task dependencies**: Sequential vs parallel execution rules
   - **Task details**: ID, description, file paths, parallel markers [P]
   - **Execution flow**: Order and dependency requirements

6. Execute implementation following the task plan:
   - **Phase-by-phase execution**: Complete each phase before moving to the next
   - **Respect dependencies**: Run sequential tasks in order, parallel tasks [P] can run together
   - **Follow TDD approach**: Execute test tasks before their corresponding implementation tasks
   - **File-based coordination**: Tasks affecting the same files must run sequentially
   - **Validation checkpoints**: Verify the phase's changed behavior with its focused proof. Reuse unaffected evidence; a phase boundary does not imply a new full-suite or coverage run.

7. Implementation execution rules:
   - **Setup first**: Initialize project structure, dependencies, configuration
   - **Tests before code**: If you need to write tests for contracts, entities, and integration scenarios
   - **Core development**: Implement models, services, CLI commands, endpoints
   - **Integration work**: Database connections, middleware, logging, external services
   - **Polish and validation**: Unit tests, documentation, and performance work only for a stated requirement or a measured problem

8. Progress tracking and error handling:
   - Report progress after each completed task
   - Halt execution if any non-parallel task fails
   - For parallel tasks [P], continue with successful tasks, report failed ones
   - Provide clear error messages with context for debugging
   - Suggest next steps if implementation cannot proceed
   - **IMPORTANT** For completed tasks, make sure to mark the task off as [x] in the tasks file.

9. Completion validation:
   - Verify all required tasks are completed
   - Check that implemented features match the original specification
   - Validate focused regressions and every specified acceptance condition. The workflow runs each task's and milestone's acceptance at its commit and push, and broader suites/coverage in CI; do not run them by hand; do not invent coverage requirements or repeat unchanged checks.
   - Confirm the implementation follows the technical plan

Note: This command assumes a complete task breakdown exists in tasks.md. If tasks are incomplete or missing, suggest running `$speckit-tasks` first to regenerate the task list.

## Mandatory Post-Execution Hooks

**You MUST complete this section before reporting completion to the user.**

Check if `.specify/extensions.yml` exists in the project root.
- If it does not exist, or no hooks are registered under `hooks.after_implement`, skip to the Completion Report.
- If it exists, read it and look for entries under the `hooks.after_implement` key.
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

For a bound native research-task, submit the exact assigned evidence and
continue through its native review and delivery stages. For other
assignments report final status with a summary of completed work.

## Done When

- [ ] All tasks in tasks.md completed and marked `[x]`
- [ ] Implementation validated against specification, plan, and test coverage
- [ ] Extension hooks dispatched or skipped according to the rules in Mandatory Post-Execution Hooks above
- [ ] Completion reported to user with summary of completed work
