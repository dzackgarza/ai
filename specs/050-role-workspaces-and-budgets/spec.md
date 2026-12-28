# Feature Specification: Role workspaces, budgets and role checks for multi-repository work

**Feature Directory**: `specs/050-role-workspaces-and-budgets`

**Status**: Draft

**Input**: The requirements register of cas-dsl ([owner-requirements.md](https://github.com/dzackgarza/cas-dsl/blob/main/docs/owner-requirements.md)), entries R12 to R15 (size limits, pushes and overruns) and R40 to R44 (separate working areas, tests that no worker can change). For work with a recorded [R79 limit](https://github.com/dzackgarza/cas-dsl/blob/618af73de11c818457d2d49fb503768ff6b8e537/docs/owner-requirements.md#L213), count generated reasoning and output separately from input and cached tokens. At the limit leave unfinished work unchecked with its outstanding acceptance. Never raise the limit implicitly.

## Problem and design rationale

One mathematical system is developed in four repositories: `cas-dsl` (the kernel and its test suite), `lean-categories` (the formal mathematics), `lean-cas-dsl-leaf-contracts` (the contract between kernel and implementations) and `lean-cas-dsl-leaves` (the implementations). Six roles work on it: formalization, contract, test, leaf, core and integration. Each role must work from its own inputs only, and no role may change what another role owns.

All repositories belong to one GitHub account. Three needs follow:

1. A worker is started in a checkout that holds only what its role needs.
2. A commit that changes files of another role is refused or reported.
3. A task or milestone that runs past its budget is noticed soon and planned again.

### What exists already

The third need is mostly met by the program `flow`, which is written in Lean in `spec-kit/workflows/formal/`. `git-stage.py` and `scripts/speckit-flow` only start it. The feature adds only what is missing.

| Capability | State |
| --- | --- |
| A unit declares at most 4 hours, a milestone at most 48 hours; publication of a larger list is refused | exists: `Stage.milestones` and `Stage.checkMilestones` in `spec-kit/workflows/formal/Stage.lean` |
| Each milestone declares its deliverable, how a person inspects it and its acceptance recipe | exists: same functions |
| One commit per unit; the push waits until the last unit of the milestone is committed | exists: `Stage.heldMilestone` |
| A bound unit that passes its budget is shown as `over_budget`; its worker submits `task_too_large`; a fresh planner splits it | exists: `SpeckitStart.describe`, the `await-decomposition` gate, `decompose.yml` |
| A unit handed to a worker twice without progress is listed as `stalled` | exists: `SpeckitLanes.lane` |
| Time in which a unit was blocked or nobody worked on it is not counted as work | missing: `SpeckitStart.describe` compares the wall time since binding |
| The hours that a task used are recorded where the next planner can read them | missing: `Stage.closeUnit` deletes `binding.json` when the unit lands and writes no hours to `units.jsonl` |
| A milestone whose used hours pass its sum stops before its next unit | missing: the runbook states the rule and no code checks it |
| A bound unit on which nothing has happened for an hour is visible | missing |
| Someone is told of these states without asking for them | missing |
| A task waits for a task of another repository | missing: `Tasks.validate` refuses the whole checkout when a list names such a task |

### Selected and rejected designs

| Question | Selected | Rejected |
| --- | --- | --- |
| Where used hours are kept | A trailer `Spec-Kit-Budget:` on the unit's own commit. It is published with the work, cannot be separated from it and needs no path exception. | A table in this repository: a second commit for each task in another repository, and conflicts between parallel roles. |
| What happens at an overrun | One number for each task and each milestone. A task past its number is handed back and split. A milestone past its sum is planned again from the first unfinished unit. | Grace factors of 1.25, 1.5 or 2. A tolerance is a second, hidden budget, and it delays the replanning that the number exists to trigger. |
| How the role of a commit is known | From the record of the task whose box the commit checks, read at the parent commit | A trailer that the worker writes: the worker could name any role. |
| Where the role check runs | In the shared commit step, in the shared CI guard and in the hourly watch, always from this repository | A copy of the script in each repository: five copies to keep equal, each editable by the workers that it checks. |
| How a task of another repository is known to be done | Its box on `main` of that repository, read from a bare, single-branch, blob-less mirror that is fetched on each call; the commit whose task lists were last read is kept under a ref of the mirror and is read when the fetch fails, as Cargo keeps a git dependency ("Cargo clones the repo as a bare repo into this directory and updates it if necessary", https://doc.rust-lang.org/cargo/guide/cargo-home.html, `git/db`). The mirror is the one `SpeckitOrder.owningFeature` already uses. A unit that names an unmet prerequisite waits; the other units bind. | A local provider document titled with the issue URL: the live lists of `lean-categories` and the leaf contracts already name the task directly, and the refusal stopped every unit. The GitHub API: a credential and a network call with no offline state. Treating the prerequisite as met: the unit would start before its input exists. |
| How a role is kept from other files | A sparse checkout, a push key for its own repository only, and the role check on each commit | Private repositories: the owner publishes this work, and one account can read all of its repositories anyway. |

### Limits of this design

A sparse checkout prevents accidental reading. It does not make a public file unreadable: `git show origin/main:tests/...` works in any clone. A process that holds the account's token can remove a ruleset, add a key or push to any repository. The feature therefore separates roles by default and detects departures; it does not claim to imprison a worker. What protects the test suite in the presence of such a worker is stated in the cas-dsl document [protection-and-audit.md](https://github.com/dzackgarza/cas-dsl/blob/main/specs/001-categorical-research-language/architecture/protection-and-audit.md).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - An overrun is noticed and leads to replanning (Priority: P1)

A coordinator runs one command and sees, for each open task and each milestone, the planned and used hours and whether something needs replanning.

#### Reading one unit during work

The worker binds a unit and reads its used hours with `speckit-flow next RUN`. Earlier work on the same tasks released for replanning still counts. Compare the sum with the budget before rounding. At the limit the unit is within budget. Above it, `over_budget` gives `used_hours` for this binding, `earlier_hours` when present, `budget_hours` and the result `task_too_large`. Three uninterrupted hours on a two-hour unit yield 3.0 used hours. The [existing replanning case](https://github.com/dzackgarza/ai/blob/77ed5f7c/scripts/tests/test_task_bound_commits.py#L2315-L2332) shows why the breakdown matters. After 2.0 hours on an earlier binding and 1.5 on the current one, the worker can see both figures and the planner knows that 3.5 exceeds the revised 3.0 hours. Nobody enters hours by hand.

The last activity is the latest of binding, changes to the run's `state.json`, `commit-message.txt` and `commit-paths.txt`, changes to the Git index and modification times of existing changed or untracked files reported by Git. Inspection must leave these times alone. When an inspection finds at least 60 minutes without such activity, it records an idle pause beginning at the last activity. After an hour of work and four hours away, the reading is one hour, even on repeated inspection. Later activity closes an idle pause at the time of that change. If a new change replaces the old timestamp before any inspection sees the gap, the gap counts as work. No second service or history of edits is needed.

At a gate or a failed step the worker can record an external dependency with `speckit-flow block`. A block during an idle pause changes its reason to blocked and keeps its start. Otherwise it begins at the block. Only `unblock` ends a blocked pause, even if files change. The whole interval is deducted once.

While an idle pause is open, the [run description](https://github.com/dzackgarza/ai/blob/77ed5f7c/spec-kit/workflows/formal/SpeckitStart.lean#L209-L232) in `next` and each `list` entry and the [lane entry](https://github.com/dzackgarza/ai/blob/77ed5f7c/spec-kit/workflows/formal/SpeckitLanes.lean#L210-L272) in `lanes` and `lanes.json` show the same `idle_since` in the lane timestamp format. The field disappears when the unit resumes or the reason becomes blocked. The lane's existing `state` retains its meaning.

After landing, a planner in another checkout can read the [Git trailers](https://git-scm.com/docs/git-interpret-trailers#Documentation/git-interpret-trailers.txt---parse) alongside the [task identity](https://github.com/dzackgarza/ai/commit/1242850ebe7097cbf01ca1eec88ad2cfd7b5a610), for example `Spec-Kit-Budget: v1.1 1.5h/2h`. The trailer gives total used hours including earlier work once, rounded to one decimal. The run's unit record gives the same milestone, total and budget, including on recovery of an already delivered commit. A unit without a budget keeps its existing record and carries no budget trailer.

**Independent Test**: In a temporary repository with a two-unit milestone, bind a unit, move its recorded times, and read `speckit-flow budget`.

**Acceptance Scenarios**:

1. **Given** a unit of 2 hours bound 3 hours ago and blocked for 1.5 of them, **When** `speckit-flow next RUN` runs, **Then** it reports 1.5 used hours and no `over_budget`.
2. **Given** a unit that lands after 2.4 hours of a 3 hour budget in milestone `v1.4`, **When** its commit is made, **Then** the commit message ends with the trailer `Spec-Kit-Budget: v1.4 2.4h/3h` among the workflow's trailers.
3. **Given** a milestone of 5 hours whose landed units used 5.2 hours and that has an unfinished unit, **When** `speckit-flow bind RUN` runs, **Then** it refuses, names the milestone and both numbers, and names the replanning command.
4. **Given** a bound unit without any change for 60 minutes, **When** `speckit-flow list` runs, **Then** its entry has `idle_since` with the time of the last change, and `speckit-flow budget` prints its state `idle`.
5. **Given** a unit whose prerequisite is an open task in another repository, **When** `speckit-flow bind RUN` runs, **Then** it refuses and names that task; after the task is checked on `main` there, the same command binds the unit.

### User Story 2 - A worker starts in the working area of its role (Priority: P1)

The integration role materializes a role's working area with one command and starts the worker there.

**Independent Test**: Materialize every role from local fixture repositories and list the files.

**Acceptance Scenarios**:

1. **Given** the role `core`, **When** `roles.py materialise --role core --task T197 --root DIR` runs, **Then** `DIR/core/cas-dsl` has no `tests/` directory and `DIR/core/ROLE.md` holds the instructions of the role.
2. **Given** any role, **When** its working area is materialized, **Then** `DIR/<role>/catalogue` holds the category catalogue and a push from there fails.
3. **Given** the role `leaf`, **When** its working area is materialized, **Then** no checkout of `cas-dsl` exists below `DIR/leaf`, and the only part of `lean-categories` is the catalogue.
4. **Given** the role `test` and a built `cas-elaborator`, **When** the working area is materialized with `--reader`, **Then** `DIR/test/bin/cas-elaborator` parses a statement file, and no file of `CasElaborator/` exists below `DIR/test`.
5. **Given** the role `core`, **When** its working area is materialized and `just leaves` has run, **Then** no Python source of a backend exists below `DIR/core`.

#### Role boundaries

The [role contract](https://github.com/dzackgarza/cas-dsl/blob/618af73de11c818457d2d49fb503768ff6b8e537/specs/001-categorical-research-language/architecture/roles.md#L10-L30) defines the work of each role. The following table specifies the checkout patterns, write permissions and key names. A path is allowed when it matches `allow` and does not match `deny`, or matches `except`. A checkout without a write table is read-only.

```toml
owner = "dzackgarza"

[catalogue]
repository = "lean-categories"
path = "specs/012-category-interfaces/items"

# Role of a commit that completes no task, and of a task without a record.
[default_role]
cas-dsl = "integration"
lean-categories = "formalization"
lean-cas-dsl-leaf-contracts = "contract"
lean-cas-dsl-leaves = "leaf"

[roles.formalization]
key = "lean-categories-formalization"
checkouts = { lean-categories = ["/*"] }
[roles.formalization.write.lean-categories]
allow = ["**"]
deny = []

[roles.contract]
key = "lean-cas-dsl-leaf-contracts-contract"
checkouts = { lean-cas-dsl-leaf-contracts = ["/*"] }
[roles.contract.write.lean-cas-dsl-leaf-contracts]
allow = ["**"]
deny = []

[roles.leaf]
key = "lean-cas-dsl-leaves-leaf"
checkouts = { lean-cas-dsl-leaves = ["/*"], lean-cas-dsl-leaf-contracts = ["/api/", "/docs/claims.md", "/python/", "/tests/scenarios/", "/README.md"] }
[roles.leaf.write.lean-cas-dsl-leaves]
allow = ["**"]
deny = []

[roles.test]
key = "cas-dsl-test"
checkouts = { cas-dsl = ["/*", "!/CasElaborator/", "!/CasElaborator.lean"] }
[roles.test.write.cas-dsl]
allow = ["tests/**", "scripts/suite_generate.py", "scripts/SuiteValues.lean", "scripts/check_corpus.py", "scripts/run_corpus.py", "scripts/compare_audit.py", "justfile"]
deny = []

[roles.core]
key = "cas-dsl-core"
checkouts = { cas-dsl = ["/*", "!/tests/"] }
suite_rows = true
[roles.core.write.cas-dsl]
allow = ["CasElaborator.lean", "CasElaborator/**", "lakefile.lean", "lake-manifest.json", "lean-toolchain", "leaves.pin", "justfile"]
deny = []

[roles.integration]
key = ""
checkouts = { cas-dsl = ["/*"], lean-categories = ["/*"], lean-cas-dsl-leaf-contracts = ["/*"], lean-cas-dsl-leaves = ["/*"], ai = ["/*"], ai-review-ci = ["/*"] }
[roles.integration.write.cas-dsl]
allow = ["**"]
deny = ["CasElaborator.lean", "CasElaborator/**", "tests/**"]
except = ["tests/green.txt"]
[roles.integration.write.lean-categories]
allow = ["**"]
deny = ["LeanCategories/**"]
[roles.integration.write.lean-cas-dsl-leaf-contracts]
allow = ["**"]
deny = ["CasContract/**"]
[roles.integration.write.lean-cas-dsl-leaves]
allow = ["**"]
deny = ["backends/**"]
[roles.integration.write.ai]
allow = ["**"]
deny = []
[roles.integration.write.ai-review-ci]
allow = ["**"]
deny = []
```

Every role sees the catalogue read-only. Leaf may receive the pinned `cas-peer` executable. Test may receive the built reader. Core receives built leaves.

The published examples explicitly assigned to core by the role contract are the only suite inputs in that view. T004 selects them from the suite tag under `.suite/` for the [corpus caller](https://github.com/dzackgarza/cas-dsl/blob/618af73de11c818457d2d49fb503768ff6b8e537/specs/001-categorical-research-language/records/v1.2.md#L105-L107). Keep the full acceptance run and hidden evaluator outside the worker view. A sparse checkout alone cannot enforce [the evaluator boundary](../024-evaluator-workspace-boundary/spec.md). The independent run restores the tagged suite in [its own checkout](https://github.com/dzackgarza/cas-dsl/blob/618af73de11c818457d2d49fb503768ff6b8e537/specs/001-categorical-research-language/architecture/protection-and-audit.md#L103-L120).

### User Story 3 - A commit outside its role is refused (Priority: P1)

A worker of one role stages a file of another role. The commit step refuses the commit and names the file. If the commit is made with hooks and workflow bypassed, the same check reports it after the push.

**Independent Test**: In a temporary repository with records for a core and a test task, commit allowed and forbidden files, then run the check on the index and on the range.

**Acceptance Scenarios**:

1. **Given** a task with `Role: core`, **When** its commit contains `tests/core/a.cas`, **Then** the check prints `role core may not change tests/core/a.cas` and exits with status 1.
2. **Given** a commit that checks no task box and changes `CasElaborator/Runtime.lean`, **When** the check runs on the range, **Then** it prints `role integration may not change CasElaborator/Runtime.lean`.

### User Story 4 - A key and two rulesets limit what a role can push (Priority: P2)

Each worker pushes with a deploy key for its own repository. Rulesets refuse a forced push of `main` and a moved or deleted tag of a suite or release.

**Independent Test**: `protect.py check` reads the live settings, and `protect.py probe` tries the refused operations on a branch and a tag that exist only for this purpose.

### Edge Cases

- For a pre-feature or split binding, a missing `paused` means zero closed-pause seconds and a missing `stopped` means no open pause. Ordinary observation then applies.
- A task that a decomposition created has no record of its own. It takes the role of the task that its description names after the word `from`.
- A commit that completes no task has the default role of its repository: integration in `cas-dsl`, formalization in `lean-categories`, contract in the contract repository and leaf in the leaves repository.
- A merge commit is not checked itself; the commits that it brings in are.
- The catalogue does not exist in a revision of `lean-categories` older than the one that adds it. The materialization reads `main`.
- A prerequisite in another repository with no network: the task lists last read from its mirror decide. They can be out of date in either direction: a later commit there can check a box or, by a revert, clear one.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The used hours of a bound unit MUST be the time since binding, minus the intervals in which its run was blocked, minus the idle intervals that a `speckit-flow` command observed. An idle interval begins at the last activity when the next inspection finds at least 60 minutes without a change to the inputs listed under Reading one unit during work.
- **FR-002**: The commit of a unit that has a budget MUST carry the trailer `Spec-Kit-Budget: <milestone> <used>h/<planned>h`, with one decimal for the used hours.
- **FR-003**: `speckit-flow bind` MUST refuse a unit of a milestone when its total used hours exceed the sum of its budgets. Count each landed unit by its trailer, each bound unit by its earlier hours and current active time, and each unbound unit by its releases. Count each interval once. The refusal MUST name the milestone, both numbers and the command that starts the replanning.
- **FR-004**: `speckit-flow budget [CHECKOUT ...]` MUST show all planned units by their task IDs and all milestones including untouched, released, bound and finished work. The tab-separated columns in order are `milestone`, `unit`, `checkout`, `planned`, `used`, `state`. Group by milestone number across checkouts, ignoring trailing letters. Each milestone follows its units. Mark any overrun, even of a completed part. Exit 1 for an overrun or an idle unit and 0 otherwise.
- **FR-005**: The owner’s timer MUST run every 30 minutes. Post a unit finding once on the owning run or task-list issue. For an aggregate notify each issue owning an overrun part once. Deduplicate by marker within each issue. A finished overrun still triggers notification. Only an unfinished overrun permits replanning.
- **FR-006**: `roles.py` MUST materialize and check the working area of each of the six roles from one table, `roles.toml`.
- **FR-012**: A working area MUST NOT contain the source of a component that its role may not read. A program built from such a component MAY be given to it: `cas-peer` to the leaf role, `cas-elaborator` to the test role, the compiled leaf package to the core role.
- **FR-007**: The working area of every role MUST contain the category catalogue as a read-only checkout.
- **FR-008**: Every checkout MUST have one remote, `origin`, and `speckit.nativeGit=true`. Use its role key for writable role checkouts. Integration uses HTTPS without a role key. Use HTTPS and an unusable push address for each read-only checkout, including the catalogue.
- **FR-009**: `check_role_diff.py` MUST refuse a commit whose changed paths are outside the paths of its role. It MUST derive the role from the task record at the parent commit, and MUST refuse a commit that changes the role in an existing task record.
- **FR-010**: The native commit step MUST run the role check for each repository that `roles.toml` names, before it creates the commit.
- **FR-014**: The replanning command of FR-003 MUST be admitted while the milestone is over its sum and has an unfinished unit, and at no other time. Its run MUST change the plan only.
- **FR-011**: `protect.py` MUST create, check and export the deploy keys and the rulesets, MUST change nothing when they are already right, and MUST be able to show on a live repository that a forced push and a moved tag are refused.

- **FR-013**: The task graph MUST accept a prerequisite in another repository. The prerequisite is met when its box is checked in a task list on `main` of that repository. An unmet one, and one that no task list there has, MUST stop the binding of the unit that names it and of no other unit, and the refusal MUST name it in full. The task list there is the `specs/*/tasks.md` whose first line names the prerequisite's issue. The refusal lists an unmet prerequisite as `<owner>/<name>#<issue>:<task>`, followed by the words "(no task list on main there has it)" when no such list, or no such task in it, exists. The other repository is read from a bare mirror of its `main` at `<dir>/<owner>/<name>.git`, fetched once per call per repository; `<dir>` is `SPECKIT_MIRRORS` when it is set, else `~/.local/share/speckit-allocate`. After it reads the task lists of the mirror's head, the command sets the ref `refs/speckit/published` of the mirror to that commit and writes the time of that read to the file `<dir>/<owner>/<name>.git/published-at`. The mirror holds no file contents of its own, so only a commit whose task lists were read is known to have them in the mirror. When the fetch of an existing mirror fails, the task lists at `refs/speckit/published` are used and one line on stderr names the repository and the time in `published-at`; when that ref does not exist, the command fails with the message of the failed fetch, and when there is no mirror and the clone fails, with Git's message. A prerequisite of a completed task is not looked up and adds no node and no edge to the graph. A prerequisite that names the own repository and has no local task list keeps the present refusal. The publication check of a task list runs `acyclic -n` on its graph and no `dot` layout (records/v1.1.md T008 item 5: the layout takes more than five minutes on the `lean-categories` lists).

### Key Entities

- **Role**: a name, the repositories that it receives, the sparse patterns, the paths that it may write in each repository and its push key.
- **Task record**: the section `## T<number>:` in `specs/<feature>/records/<milestone>.md` with a `Role:` line.
- **Used hours**: defined in FR-001.

## Success Criteria *(mandatory)*

- **SC-001**: For a milestone that spans four checkouts, one command prints its planned and used hours, and the used hours equal the sum over the trailers of its commits. This equality applies after all units land. During work add active hours of current bindings and the previous releases of each unfinished unit once. A bound unit carries the latter in `earlier_hours`. An unbound unit retains them through its release events. An untouched unit contributes zero.
- **SC-002**: A task or milestone that passes its budget, and a unit without activity for one hour, each lead to a comment on the owning issue within 90 minutes.
- **SC-003**: A worker of each role can be started from the output of one command, and the listing of its working area contains no file that the role table excludes.
- **SC-004**: For each role, one commit with an allowed path passes and one with a forbidden path is refused, before the commit and in the range check. Every role is forbidden to alter an existing role assignment, even in a repository where it may edit every ordinary source path. Exercise each role’s actual path restrictions and read-only repositories as well.
- **SC-005**: On each of the four repositories a forced push to a protected branch and the move of a protected tag are refused by GitHub.
- **SC-006**: In each of the four repositories the first unit of a task list can be bound although later units name tasks of other repositories.

## Already in place

These were part of the first outline of this feature. They exist, so no task builds them, and their task numbers are not used again.

- **T001**, push control per unit: `Stage.heldMilestone` lets the push happen only when the milestone's last unit is committed. The records of the four repositories therefore have no field that asks for a push.
- **T002** was never assigned.

## Assumptions

- The integration role runs on the owner's host, where the account is signed in to `gh`.
- Records and task lists use the format of "Milestones and budgets" in `spec-kit/workflows/README.md`.
