# Implementation Plan: Writing workflow

**Feature Directory**: `specs/001-writing-workflow` | **Date**: 2026-12-02 | **Spec**: [spec.md](spec.md)

## Summary

Add a second shared Spec Kit workflow definition, `spec-kit/workflows/writing.yml`,
whose stages require the writing skills and the source text to be read before
any text is written. Let `scripts/speckit-flow start` select a definition by its
identifier. State in the runbook and in the global instruction file which
assignments use it.

## Technical Context

**Language/Version**: Python 3 (standard library) for `scripts/speckit-flow` and
the test; YAML for the definition.

**Primary Dependencies**: the installed `specify` CLI, version 1.4.4. Its native
workflow engine runs a definition from a local YAML path and keeps the run
state. No new dependency.

**Storage**: the engine's run state under `.specify/workflows/runs/` of the
project where the command runs. Unchanged.

**Testing**: a script that drives the real `speckit-flow` command and the real
engine in a disposable project, as `spec-kit/workflows/test_owner_sdd.py` does.

**Project Type**: CLI and configuration.

**Constraints**: the existing workflow's test takes 86 s for about 100 engine
calls at 0.37 s each plus the wrapper's own calls. The writing test is a
separate file, so one focused run stays under 60 s.

## Constitution Check

- The constitution requires all work to follow the shared workflow and forbids
  local substitutes. This feature adds a second *shared* definition in the same
  directory, run by the same command and the same engine. It adds no local
  workflow. The constitution's sentence that names one workflow is updated in
  the same change.
- Tests exercise the real command and engine. No mock.

## Design

### The definition: `spec-kit/workflows/writing.yml`

It uses the same engine primitives and the same input conventions as
`owner-sdd.yml` (`work_unit`, the three blocker inputs, one `*_result` input for
each gate), so the command needs no stage knowledge.

| Stage | Routes | Results | What the instruction requires |
| --- | --- | --- | --- |
| `intake` | all | `draft`, `transfer`, `review` | Read the assignment. Select the route. Name the operation for a transfer. |
| `read-skills` | all | `skills_read` | Read in full, through `skill-cli get`, the skills that FR-003 names. |
| `read-source` | transfer, review | `source_read` | Read the source in full. For a transfer: `SOURCE001`, `SOURCE003`, `SOURCE011`. |
| `write` | all | `written` | Draft, perform the named operation inside its licence, or write review findings. No edit on the review route. |
| `compare` | all | `converged`, `tasks_appended` | Compare destination and source unit by unit; check the text against the policy indexes of the skills read. |
| `independent-review` | all, after `converged` | `aligned`, `tasks_appended` | A fresh reader who did not write the text reads the same skills and the source, and returns the verdict. |
| `deliver` | all, after `aligned` | `delivered`, `tasks_appended` | Report every unit not kept (`SOURCE012`); the source stays (`SOURCE013`); commit and publish as the repository requires. |

`write`, `compare`, `independent-review` and `deliver` sit in one do-while loop
with the same exit condition shape as the delivery loop of `owner-sdd.yml`. A
final shell step fails the run if the loop ends without delivery.

The stage instructions name a skill and the act it requires. They do not restate
a skill's rules; the skills own them.

The file is produced by a script and edited with `yq` afterwards, as the
repository requires for YAML.

### The command: `scripts/speckit-flow`

- `start` gains `--workflow ID`. The identifiers are the stems of the `*.yml`
  files beside `owner-sdd.yml`. The default is `owner-sdd`. An unknown
  identifier is an argument error.
- `start` matches an existing run only among runs of the selected workflow.
- `list` shows runs of every shared workflow. Each row already has the engine's
  `workflow_id`.
- `next`, `advance`, `block`, `unblock` and `resume` accept a run of any shared
  workflow. They read the gates from the run's own stored definition, as now.

Alternative considered: a new intake route inside `owner-sdd.yml`. Rejected: the
owner requires a separate workflow, and the stages after intake (specification,
plan, tasks, test-quality audit) do not apply to a text.

### The test: `spec-kit/workflows/test_writing.py`

It drives the real command through the acceptance scenarios of the spec: the
stage order on each route, the return to `write` on a finding, a fresh
occurrence after a return, completion, the two-workflow identity rule, the
default workflow, an unknown workflow, an unpermitted result, and a blocker on a
writing run. The disposable-project setup that `test_owner_sdd.py` has moves to
a shared module, `spec-kit/workflows/flow_project.py`, because it now has two
callers. `just test-speckit-flow` takes the workflow name and runs its file.

Each call of the command starts the Spec Kit CLI, so the time of an exercise is
its number of calls. The existing exercise took 86 s before this feature and
82 s after it: it was over the 60-second focused budget before, and this
feature does not change its number of calls. The writing exercise took 57 s on
a loaded host and is run with a 60-second bound.

### The instructions

- `spec-kit/workflows/README.md`: the opening and the scope section name two
  shared definitions; a section "Writing workflow" gives the assignment kinds,
  the start command and the stages; the independent-review rules say which
  skills the reader of a text applies.
- `AGENTS.global.md`, section "Spec Kit workflows": one bullet that routes
  writing assignments to the writing workflow.
- `.specify/memory/constitution.md`: the sentence that names the workflow.

## Project Structure

```text
spec-kit/workflows/
├── owner-sdd.yml
├── writing.yml            # new
├── flow_project.py        # new: disposable project for the tests
├── test_owner_sdd.py      # uses flow_project
├── test_writing.py        # new
└── README.md              # edited
scripts/speckit-flow       # edited
justfile                   # test-speckit-flow takes the workflow name
AGENTS.global.md           # edited
```

skipped: ceremony — research.md, data-model.md, contracts/, quickstart.md. The
design above holds their content.
