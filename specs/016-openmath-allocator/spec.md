# Feature Specification: the driver allocates the next task of an itree-named unit

**Work unit**: `openmath-task-binding-command` (owner-sdd run 9c1ccba3 of `~/ai`). The run directory holds the request, the product design and its three design reviews.

## Problem and design rationale

In the `start-task` gate of [openmath-orchestrator.yml](../../spec-kit/workflows/openmath-orchestrator.yml) (version 5.3.0 at the starting revision 16a97ab3) the orchestrator agent composed each `speckit-flow start` line by hand. It read issues, comments, plans and task lists, chose a domain, invented checkouts and decided whether a task was free. On 2026-12-10 one line took 8.5 minutes (sage#23). Cycle 04392f1c started four tasks of one feature (new-qual-site 200) in one checkout, with the domain `software` against the feature's recorded `qual-corpus`. select-lane compared the issue that `itree next` names with work-unit strings `FEATURE:TASKS` and could not match them.

The owner's rule: the workflow and the driver make these decisions, and the order comes from itree and the task list, not from an agent. The coordinator added: the command derives the one next task set of the feature that the named issue owns, in task-list order; the domain comes from the feature's recorded binding; `task_ready` is due only when no open run of the feature exists; at most one start per feature per cycle.

Prior art for the form: a command that prints the exact line for another party to run (`ssh-agent -s`, ssh-agent(1); `kubeadm token create --print-join-command`), and the graph's own gates `publish-index` and `resume-author`, whose message is one command line and whose "command's own output tells the chat what to do". itree's contract: it "names the single next work unit to do".

Rejected alternatives (product design, run 9c1ccba3):
- feature by the number convention `specs/NNN-*`: a naming coincidence; the `Authority:` line is the feature's own statement of its owning issue;
- domain from a new line in plan.md: changes accepted plan revisions, which the worker's plan check refuses;
- domain from the lane index: the index drops completed runs, so the next task after a completed run has no domain (design review 1, F1);
- readiness decided by a refusal at the start gate: `task_ready` would be selected for a held feature in every cycle, and the guard would rest on the agent's memory (design review 1, F2);
- a round of several tasks: one open run per feature allows one run at a time, so the first unchecked task is the unit;
- predicting each refusal of the worker's driver in the allocator: it copies the driver's rules; the refusal record (FR-009) covers each refusal that the driver makes.

The coordinator added (cycle f4bf2f10): the allocator takes the workflow and the next unit from the feature's plan and its recorded coverage (`writing` per artifact where the plan prescribes it), never a research-task start that the driver refuses; a refused start leaves a lane-index record that makes the unit not due. Cycles 46278c98, 04392f1c and f4bf2f10 sent the same refused new-qual-site #200 starts at 12:07, 12:24 and 12:54.

## Established facts (2026-12-10)

| Field | Source in the real repositories | sage#23 | new-qual-site#200 | research#797 | lean-categories#248 | lean-cas-dsl-leaf-contracts#1 |
| --- | --- | --- | --- | --- | --- | --- |
| feature | `specs/*/spec.md` at the default-branch head with a line `Authority: [#N](ISSUE_URL)` | 023 | 200 | 797 | none | none |
| authority | newest issue comment with the heading `Independent planning review — ACCEPT` | 7457689761 | 7457691159 | 7457686517 | none | none |
| plan revision | `Reviewed revision: \`SHA\`` in that comment | 78e33430 | 239e54ed | 4cc0b135 | none | none |
| task order | list order of `tasks.md`; a heading `Execution order` puts the order in prose | list | list | list | prose | prose |
| domain | no repository artifact states a feature's domain (sage `AGENTS.md` gives a prose rule by kind of work: `research-infrastructure` for image and consumer environment work); the `domain` input of the feature's runs | research-infrastructure | qual-corpus (3 runs), software (1 run) | mathematical-research (76c068fd, d78df40b; d78df40b holds the feature) | | |

Per-artifact delivery (new-qual-site feature 200, plan revision 239e54ed): plan.md names the native `writing` workflow for each artifact and selects paths with `git ls-tree -r --name-only BASE -- ROOT`; tasks.md has `BASE: \`d6140f16…\``; T002-T245 each read `all N public source artifacts under \`ROOT\` from \`A\` through \`B\` inclusive at BASE`, and each range has exactly N paths at BASE; T001 has no range. The worker's 165 runs include 34 completed `writing` runs `specs/200-reader-facing-editorial:T002:PATH`; the first path of T002's range with no completed run is `corpus/collections/SRC-AGX-VARIETIES-PROBLEMS/P-AGXVARDENSEOPEN.md`.

The worker checkouts `~/repo` are on the default branch (sage: `develop`). research-review.py `plan_check` refuses new-qual-site #200 at today's head: `AGENTS.md` changed after 239e54ed (commit 13fc6ccfe0). The signing key `~/.local/state/speckit-review/authority` on this host is the key of `research-review.allowed-signers`.

## User Scenarios & Testing *(mandatory)*

The user is the orchestrator agent of an OpenMath cycle on this host. Its interface is the shell: it runs a command and reads standard output, standard error, the exit status and a JSON file.

### User Story 1 - Readiness of each project is on record before lane selection (Priority: P1)

At the select-lane gate the agent runs the snapshot command once per cycle. The command writes `allocations.json` in the cycle's run directory. For each repository the agent reads whether a task start is due, and the reason when it is not.

**Why this priority**: without it, `task_ready` is chosen from the agent's own comparison of strings, which failed in cycle 04392f1c.

**Independent Test**: build a fixture project, run `speckit-flow allocate --lanes SNAPSHOT`, read `allocations.json`.

The agent's selection of a lane is its reading of this file at a gate, which no command observes. The mechanical guarantee is User Story 2, scenarios 2 and 3: the start form refuses an entry that is not `ready` or that is already `started`.

**Acceptance Scenarios**:

1. **Given** the feature that the itree unit owns has an open run with a holder of a task other than its next unchecked task, **When** the agent runs the cycle allocation, **Then** the repository's entry is `not_ready` and names that run.
2. **Given** the feature's recorded runs have two different domains, **When** the agent runs the cycle allocation, **Then** the entry is `not_ready` and names each domain with its runs.
3. **Given** the cycle's `allocations.json` already exists, **When** the agent runs the cycle allocation again, **Then** the command exits 1 and the file does not change.
4. **Given** the worker's driver refused a `speckit-flow start` of a task of the feature, **When** the lane index is published, **Then** the index has a `blocked` entry for that work unit with the refusal text, the feature and the task.
5. **Given** a refusal record stands for the same start that the allocator computes, **When** the agent runs the cycle allocation, **Then** the repository's entry is `not_ready` and its `refused` field names the record.
6. **Given** the next mathematical task has neither a usable completed producer nor an eligible successor, **when** the cycle allocates the feature, **then** it lists the available statement bindings under `statement_runs` and reports `not_ready`. An existing holder takes precedence.

### User Story 2 - The start line comes from the driver (Priority: P1)

At the start-task gate the agent runs the start form of the command for the repository and an idle chat, and sends its standard output to the chat unchanged.

**Why this priority**: it is the request: the agent sends the driver's line verbatim.

**Independent Test**: run `speckit-flow allocate --lanes SNAPSHOT OWNER/REPO --holder CHAT` after the cycle allocation; compare the printed line and verify its allocation.

**Acceptance Scenarios**:

1. **Given** the feature's previous task run completed, the next unchecked task has an exhausted run in a linked checkout, and the feature's runs record one domain outside the mathematical set of FR-005, **When** the agent runs the start form, **Then** it prints exactly one line with that task, the accepted plan revision, the acceptance comment URL, the recorded domain, `--supersede` of the exhausted run, the exhausted run's checkout, the holder and the work unit, and the allocation in the line verifies against the signing key and carries that binding.
2. **Given** the start form printed a line for a repository, **When** the agent runs it again for the same repository in the same cycle, **Then** it prints nothing on standard output, names the earlier start on standard error and exits 1.
3. **Given** the repository's entry is `not_ready`, **When** the agent runs the start form, **Then** it prints nothing on standard output, prints the entry's reason on standard error and exits 1.
4. **Given** the feature's plan names the `writing` workflow, its next unchecked task names an artifact range at BASE, and completed `writing` runs cover the first paths of the range, **When** the agent runs the start form, **Then** it prints exactly the `writing` start of the first path with no completed run, in `.`, with the holder.
5. **Given** that first path also has an exhausted `writing` run, **When** the agent runs the start form, **Then** the printed `writing` start has `--supersede` of that run.
6. **Given** the feature's domain is mathematical and the statement run of its next task completed in a linked checkout with its solution module and budget recorded (research#797 T001, run d83af3d9 in `.scratch/wt666`), **When** the agent runs the start form, **Then** it prints exactly the `research-task` start of that task in the statement run's checkout with `--statement-run`, `--solution-module` and `--budget` from that record, and the allocation in the line verifies and carries the binding.
7. **Given** the feature's domain is mathematical and the statement run of its next task is a research-plan 3.0.0 run in progress (research#797 T001, run d83af3d9 paused at `formalize-statement` in `.scratch/wt666`), **When** the lane index is published and the agent runs the start form, **Then** the run's lane state is `retired_workflow` and the command prints exactly the `research-plan` start of the same work unit in that checkout with `--supersede` of the run and its recorded statement inputs, and the allocation in the line verifies and carries the planner binding.

### Edge Cases

- itree names no unit (`{}`): `not_ready`, "itree next names no open work unit".
- Every other stop is a `not_ready` entry of FR-003 to FR-010. Its `reason` names the run, path, URL or record that stops it (SC-004); the named object, not the wording, is the contract.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001 Bindings.** Each `speckit-flow` command that publishes the lane index also writes `.specify/workflows/bindings.json` beside `lanes.json`, with the same keys (checkouts); like `lanes.json`, it drops each checkout whose `.specify/workflows/runs` directory no longer exists. The value of a checkout is the list of the `research-task` and `research-plan` runs of that checkout that have a `feature_directory` input, completed and superseded runs included, each with `run_id`, `workflow`, `feature`, `tasks`, `domain`, `plan_revision` and `status`, and, for a `research-plan` run of a mathematical domain, `work_unit`, `authority`, `lean_project`, `statement_module` and `proposition` from its inputs and, when its step `record-proof-assignment` completed (FR-012), `solution_module` and `budget` from that step's output; and of the `writing` runs whose work unit is `FEATURE:TASK:PATH`, each with `run_id`, `workflow`, `feature`, `tasks`, `artifact` (PATH) and `status`. Each lane entry has `feature`: the run's `feature_directory` input, or FEATURE of a work unit `FEATURE:TASKS[:PATH]` (FEATURE matches `specs/[^:]+`, TASKS matches `T[0-9]+(,T[0-9]+)*`), otherwise empty; `tasks` of a writing run is TASK. `openmath-lanes` prints the file as `bindings`.
- **FR-002 Cycle allocation.** `speckit-flow allocate --lanes FILE`, with FILE the cycle's `openmath-lanes` snapshot, writes `allocations.json` in the directory of FILE, prints it and exits 0, whatever the states of its entries. It exits 1 and writes nothing when that file exists. A failure of `gh` or `git`, or `itree` output that is not JSON, stops the command with a nonzero exit and writes no file. A stop of FR-003 to FR-010 is a result, not a failure: the command records it as the entry and goes on. It runs in any directory. `allocations.json` is one JSON object: its keys are the snapshot's OWNER/REPO keys, in the snapshot's order; each value is one entry with `state`:
  - `no_index` when the snapshot's `lanes` or `bindings` of the repository is null;
  - `tree_error` with `reason` itree's standard error when `itree next OWNER/REPO --json` exits nonzero;
  - `ready` with `issue` (URL), `feature` and `action`, an object with `kind` and `checkout`: kind `start` adds `task`, `plan_revision`, `domain`, `authority`, in a mathematical domain `statement_run`, `solution_module` and `budget`, and, when FR-005 names one, `supersede`; kind `statement` adds `task`, `work_unit`, `plan_revision`, `domain`, `authority`, `lean_project`, `statement_module`, `proposition` and `supersede`; kind `hand` adds `run_id`; kind `writing` adds `task`, `artifact` and, when FR-010 names one, `supersede`;
  - `not_ready` with `issue` when known and `reason`: the item of FR-003 to FR-010 that stops it, naming the run, the path, the URL or the missing record; a held feature adds `held_by` (the holding entries), two domains add `domains` (domain to run IDs), a refusal adds `refused` (FR-009), a missing statement run adds `statement_runs` (FR-005).

  The start form (FR-006) adds `started` to a `ready` entry.
- **FR-003 Feature.** The repository is read from a bare partial mirror of `https://github.com/OWNER/REPO` in `~/.cache/speckit-allocate/OWNER/REPO.git`, created by the first allocation and fetched by each later one; HEAD is the default branch. The feature is the one directory `specs/NAME` whose `spec.md`, at HEAD, has a line that starts with `Authority:` and links the issue URL. The issue URL and number come from `itree next`.
- **FR-004 Readiness and action.** The open runs of the feature are the lane entries, of every checkout, whose `feature` is the feature, refusal entries (FR-009) excluded. An ended run in state `retired_workflow`, `stuck` or `exhausted` releases its hold. An explicit block or owner pause always prevails. An unheld run (lane state `paused` or `review_issued`, no holder, `updated` more than 24 hours old) does not hold it. Every other open run holds the feature, and the entry is `not_ready` naming it. When the feature has unheld runs, the action is `hand` the one whose first task comes first in `tasks.md`, in its checkout. Otherwise the next task is the first unchecked task of `tasks.md` at HEAD, in list order; its action is `writing` (FR-010) or `start` (FR-005). Each task before it in the list is checked, so each `After:` prerequisite that names an earlier task of the list holds; the measured task lists name no other prerequisite. A `tasks.md` with a heading that contains `execution order`, in any case, is `not_ready`: its order is prose, not list order (the Spec Kit template heading `Dependencies & Execution Order` included); a `tasks.md` with no unchecked task is `not_ready`.
- **FR-005 Binding of a start.** For the task T of a feature whose plan.md does not name the `writing` workflow:
  - authority: the URL of the newest issue comment that has a heading line starting with `### Independent planning review — ACCEPT`; plan revision: the 40-hex SHA of its line `Reviewed revision: \`SHA\``;
  - research-review.py `plan_check` of the binding, run in the mirror against HEAD, returns no refusal; its refusal is the reason;
  - domain: the one `domain` value of the feature's bindings; none, or more than one, is `not_ready`, naming the values and their runs;
  - For a task start, only an eligible ended `research-task` for the same feature, ordered tasks and domain may be its predecessor. Select the latest by `updated`. Apply the receiver's existing revision restrictions. A retired mathematical proof preserves the approved revision. A proof ending unsettled requires its separately approved replacement revision. An inaccessible or ambiguous predecessor prevents the start. Use its own checkout or, with no predecessor, the producer checkout for mathematics and the project root for other tasks. Never move a run between checkouts. Require any proof predecessor in that same producer checkout.
  - statement run, in a domain of the mathematical set (`mathematical-research`, `lean-formalization`, `mathematical-computation`, `qual-corpus`, `lattice-records`, `research-contract`). The statement bindings of T are the `research-plan` bindings (FR-001) with feature F, tasks T, and the plan revision and the domain of the start.
    1. Exactly one unsuperseded producer has status `completed` and a recorded `solution_module` and `budget` (FR-012): the action takes `statement_run` (its run ID), `solution_module` and `budget` from it, and the checkout is its key. The proof run reads the statement run, with its Lean project, statement module, proposition and reviewed exports, from its own checkout, so the start line carries none of these three.
    2. Without a usable completion, take the latest eligible ended statement of this assignment, or its unique unsuperseded completed legacy producer if its frozen graph lacks `record-proof-assignment`. An incomplete or missing frozen graph cannot authenticate a legacy successor. For a completed legacy producer, publish that eligibility in the binding itself. Derive the signed `statement` successor only in its checkout, preserving all original planner inputs, evidence and review obligations. Supersede that exact producer. Check the planner start for refusal under FR-009. Never supersede an active worker. Do not supersede a completed current producer whose record is missing or invalid. Name invalid or ambiguous candidates and stop.
    3. Otherwise `not_ready`; `statement_runs` lists each `research-plan` binding of F and T with its checkout. An open statement run of the feature holds it already (FR-004).
  - work unit `FEATURE:T`;
  - a refusal record (FR-009) of `FEATURE:T` that stops this start is `not_ready`, naming the record in `refused`.
- **FR-006 Start form.** `speckit-flow allocate --lanes FILE OWNER/REPO --holder CHAT` reads `allocations.json` beside FILE. For a `ready` entry with no `started` field it prints one line, writes `started` (the holder) into the entry, and exits 0:
  - start: `git -C ~/ai pull -q --ff-only && cd ~/repo/CHECKOUT && speckit-flow start --workflow research-task --feature F --tasks T --plan-revision P --domain D --authority A --allocation X [--statement-run S --solution-module M --budget B] [--supersede R] --holder CHAT F:T`, with X the output of `research-review.py authorize OWNER/REPO task F:T F D A T P` on this host;
  - hand: `git -C ~/ai pull -q --ff-only && cd ~/repo/CHECKOUT && speckit-flow next RUN --holder CHAT`;
  - statement: `git -C ~/ai pull -q --ff-only && cd ~/repo/CHECKOUT && speckit-flow start --workflow research-plan --feature F --tasks T --plan-revision P --domain D --authority A --allocation X --lean-project L --statement-module M --proposition Q --supersede R --holder CHAT WORK_UNIT`, with X the output of `research-review.py authorize OWNER/REPO planner WORK_UNIT F D A T P` on this host;
  - writing: `git -C ~/ai pull -q --ff-only && cd ~/repo/CHECKOUT && speckit-flow start --workflow writing [--supersede R] --holder CHAT F:T:PATH`.

  Each value is shell-quoted. For any other entry, or no entry, it prints nothing on standard output, prints the reason on standard error and exits 1.
- **FR-007 Graph.** openmath-orchestrator.yml, version 5.7.0: select-lane runs `speckit-flow allocate --lanes RUN_DIR/openmath-lanes.json` once per cycle on the snapshot that the disk-repair gate writes. `no_index` also covers a project whose `bindings` is null. `task_ready` is due for a repository whose allocations entry is `ready` with no `started`, when capacity is free and the project has an idle chat; `tree_error` is due for an entry `tree_error` whose tree this cycle has not repaired. The file is computed once per cycle: after a repair in the cycle, the repository's next unit waits for the next cycle. The start-task gate's command is `line="$(speckit-flow allocate --lanes RUN_DIR/openmath-lanes.json OWNER/REPO --holder CHAT)" && uv run openmath-status say CHAT "$line"`; the agent composes no part of the line.
- **FR-008 Runbook.** The runbook's OpenMath orchestration, Lane index and Binding an assignment sections state the allocator, `bindings.json`, the refusal record, the source of each field and the fields that have no source.
- **FR-009 Refusal record.** When `speckit-flow start` of `research-task`, `research-plan` or `writing`, with `--feature` or a work unit `FEATURE:TASKS[:PATH]`, refuses (it exits through `SystemExit` with a message), it records in `.specify/workflows/refused.json`, keyed by the work unit: `workflow`, `feature`, `tasks`, `binding` (`workflow`, `plan_revision`, `domain`, `authority`, `supersede` and `statement_run` of the start, empty when absent), `reason` (the message) and `time` (UTC, ISO 8601). The lane index publishes each record as an entry of its checkout with `run_id` null, `status` `refused`, `state` `blocked`, `block` the reason, `feature`, `tasks`, `binding` and `updated` the time, until a run of the same work unit has a `created_at` at or after that time. A record stops a start (FR-005, FR-010) when the start has its work unit and its binding and the record's time is not before the `created_at` of the issue's newest planning acceptance comment. A start with another binding (another plan revision, domain, supersede or statement run), or a start after a newer planning acceptance, proceeds.
- **FR-010 Per-artifact writing.** When the feature's plan.md at HEAD names the `` `writing` workflow ``, it must name `public source extensions .E1, .E2, …` (new-qual-site plan.md line 7 at 239e54ed: ".md, .yaml, .yml, .qmd, .json, .tex"), and the next task T must name an artifact range `all N public source artifacts under \`ROOT\` from \`A\` through \`B\` inclusive at BASE`, with tasks.md's line `BASE: \`SHA\``. Its paths are the lines of `git ls-tree -r --name-only SHA -- ROOT` that end with one of those extensions, from A through B; their number must be N. The action is `writing` of the first path with no `completed` writing binding of F and T; supersede: the open `writing` run of that work unit in state `retired_workflow` or `exhausted` with the latest `updated` time, in its checkout, otherwise `.`. A refusal record that stops this start (FR-009) is `not_ready`; when a refusal record of the work unit has its binding and the issue has no planning acceptance comment, the entry is `not_ready` with the reason of FR-005's missing acceptance. A plan with no extensions, no range, a range under a plan that does not name the workflow, a count other than N, or a range with every path covered is `not_ready`, naming that fact.
- **FR-012 Proof assignment.** research-plan 3.1.0, mathematical route: the `publish-statement` gate has the statement author write `proof.json` in the run directory, with `solution_module` (the lean-categories module that will hold theorem `result` for P or for Not P) and `budget` (the number of candidates, 1 to 20, that the proof run submits to Lean). The last step, `record-proof-assignment`, runs `speckit-flow proof-assignment RUN`: it validates the file with the model that `start` applies to `--solution-module` and `--budget`, and outputs it. A failure stops the run at that step; the author corrects the file and resumes. Once its active turn has returned, a `research-plan` run of a mathematical domain whose definition has no `record-proof-assignment` step (research-plan 3.0.0) is retired, as a mathematical research-task without the `statement_run` input is: its lane state is `retired_workflow`, `next` reports the execution state `retired_workflow`, `advance`, `block`, `unblock` and `resume` refuse it, and `start` of its work unit refuses without `--supersede`. Its successor is the `statement` action of FR-005.
- **FR-013 Retain the statement.** The existing `held` check must keep the producer checkout, its frozen source, review, exports and bindings while its approved mathematical assignment can still require them. This includes the interval between producer completion and proof allocation. Release this hold only on a completed proof workflow for the same assignment using that producer or a superseding authoritative assignment which no longer requires it. Keep all other holds. As in [Argo artifact retention](https://argo-workflows.readthedocs.io/en/latest/walk-through/artifacts/#artifact-garbage-collection), producer completion and expiry of the consumer's input are distinct. The receiving driver opens the original checkout. A copy of the start line cannot replace the files.
- **FR-011 Model.** [Allocator.tla](../../spec-kit/workflows/allocator/Allocator.tla) models the allocation of one repository's feature over cycles. `just check-allocator-model` checks it with TLC. Its configuration `Allocator` satisfies the properties that SC-002, SC-003 and SC-005 state, the task order, and `StatementFirst` (no proof start of a mathematical task before its statement run records its proof assignment, FR-005). Each other configuration removes one mechanism (the refusal record, the feature-level hold, the `started` mark, the statement check, the statement successor), and TLC finds the property that fails. FR-004, FR-005, FR-006 and FR-009 implement the model.

### Key Entities

- **Binding record**: one research run's recorded feature, tasks, domain, plan revision, workflow and status, keyed by checkout.
- **Allocation entry**: one repository's readiness in one cycle: state, issue, feature, action or reason, and `started`.
- **Writing binding**: one `writing` run of a work unit `FEATURE:TASK:PATH`: run, feature, task, artifact path and status.
- **Statement run**: the completed `research-plan` run of a mathematical task at one plan revision: its checkout, run ID, solution module and budget.
- **Refusal record**: one refused start of a work unit: workflow, feature, tasks, binding, reason and time.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The agent sends a start line that it did not compose: the line it sends is the command's standard output.
- **SC-002**: A cycle never starts a second run of a feature that has an open run that someone holds.
- **SC-003**: A cycle starts at most one run per repository's itree-named feature.
- **SC-004**: Each refusal names the run, path, URL or record that stops it.
- **SC-005** Suppress an unchanged refusal of either role through the present planning acceptance. The model distinguishes the task, role, planning version, eligible predecessor and producer identity. Exercise both refusal paths, including a new producer for the same approved revision. A newly authorized binding remains eligible.
- **SC-006** The receiver creates the actual proof run with the expected reviewed statement and assignment after a normal reclamation pass. A forged or mismatched binding and invalid producer output stop before a proof starts. A completed legacy producer yields only the signed planner successor. A statement predecessor never enters a proof start.

## Fields with no mechanical source

The allocator refuses for them, and names them: the domain of a feature that has no run yet; the Lean project, statement module and proposition of a mathematical task that has no statement run (its statement assignment belongs to the separately authorized planner); the feature, authority and plan revision of a unit whose feature has no Authority line or whose issue has no planning acceptance (lean-categories#248, lean-cas-dsl-leaf-contracts#1); the order of a task list with a prose execution order (lean-categories 001, lean-cas-dsl-leaf-contracts 001); the artifact set of a task with no artifact range under a per-artifact plan (new-qual-site 200 T001).

## Assumptions

- `itree next --json` prints `{}` when it names no unit (itree 0.1.0 `cli.py`, `next`).
- The issue comments come from `gh api --paginate repos/OWNER/REPO/issues/N/comments`; this host has GitHub credentials.
- A bound run's `tasks` input is a comma-separated list; the first task of a run is its first ID.
