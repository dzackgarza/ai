# Planning and resume guidance agree with native Spec Kit state ownership

**Issue**: [dzackgarza/ai#21](https://github.com/dzackgarza/ai/issues/21), section "Current contract".

## Problem

`opencode/skills/plan/SKILL.md`, section "Plan ownership", says: "Write current plans, tasks and progress to the issue" and "Resolve the work from the live issue again when a session resumes". `AGENTS.global.md` ("Spec Kit workflows", last item) says the opposite: the issue keeps intake, requirements and acceptance evidence, and the feature artifacts own task order and completion. An agent that follows the skill copies state into the issue, resumes from a stale issue status, or invents an approval step.

## Solution

One runbook section, "Resuming an assignment", in `spec-kit/workflows/README.md` holds the resume rule and the cases (FR-003 to FR-006). An agent that asks how to resume looks there, and the sentence that contradicts the rule is there ("Single entry point", lines 199-202). The `plan` skill's "Plan ownership" section states the owners (FR-001) and links to it. The other texts with the same conflict are corrected and link to it. No new ledger, file or gate; `AGENTS.global.md` does not change.

## Requirements

- **FR-001** The section states one owner for each kind of state:

  | State | Owner |
  | --- | --- |
  | Intake, requirements, acceptance evidence | The owning GitHub issue |
  | Task order and completion | `tasks.md` of the feature directory |
  | Execution state, bindings, blocked state | The native run (`speckit-flow next RUN_ID`, the lane index) |
  | Durable knowledge and lessons | agent-memory |

  agent-memory holds no plan and no current-state record. An issue comment that reports progress is history, not state.
- **FR-002** The section deletes the two sentences quoted in "Problem".
- **FR-003** Resume rule: the agent finds the run of the assignment with `speckit-flow list`, reads `speckit-flow next RUN_ID`, and continues at that gate. It does not repeat an accepted stage. It adds no approval or ratification step that the run's graph does not have. It does not pass a prerequisite that the graph does require.
- **FR-004** The section separates three kinds of work:
  - plan-only work: stops when the plan is delivered, and authorizes no implementation;
  - software work with an accepted plan: goes to execution with no further approval;
  - mathematical proof work: needs the completed statement run (`research-plan`) for the exact task IDs and plan revision before `research-task` starts.
- **FR-005** The section says how to tell live state from history: the run record and the unchecked boxes of `tasks.md` are live; a changelog, an audit comment and an issue status line are history.
- **FR-006** Three calibration cases, each with the situation, the wrong action and the correct action:
  1. An issue status says "done" and `tasks.md` has an unchecked task: the task is open.
  2. A software plan is accepted and committed, with no code yet: the state is "implementation not started". The agent starts execution. This is the pandoc-preview ratification incident (negative case): an agent reported "ratification not done" for a committed corrected plan.
  3. A mathematical plan is approved and no statement run exists for its tasks: the agent does not start the proof; the statement run comes first.
- **FR-008 Other texts.** `project-initialization` and the runbook sentence at lines 199-202 are corrected to FR-001. The `agent-memory` skill names plan cards as the plan store; its text is corrected in `dzackgarza/agent-memory`, and the installed checkout is brought to that revision. The plan-card commands stay.
- **FR-007** The "approval" instruction elsewhere in the skill is read with FR-004: where the skill asks for approval of a plan, it names plan-only work.

## Acceptance

- `rg -n "progress to the issue|live issue again" opencode/skills/plan` finds nothing.
- A reader applies the section to each case of FR-006 and gets the stated correct action.
- `AGENTS.global.md` is unchanged.

## Evidence for the incident

The record is recovered: `dzackgarza/agent-transcripts` at `9e745d221bcb6c1f181d164567fcc04b793aca59`, `hosts/racknerd-dd7c4e1/claude/projects/-home-dzack-pandoc-preview-greenfield2/469e51e5-3393-4fae-b600-9c8fa72f5877.jsonl.zst`, JSONL lines 609-643 (2026-06-18).

What happened: the owner commissioned a roadmap and eight phase plans, corrected them, and had them committed. Asked if the work was done, the agent listed the plans as unratified proposals and then reported "ratification: not done" as an open item. The committed, corrected plan was the ratification; the only open item was implementation. The agent had also written a "pending ratification" gate into each plan and into the project's `AGENTS.md`, so the invented state was stored where the next reader would take it for authority.

Case 2 of FR-006 states both defects: the invented approval state, and its storage in the planning artifacts. Other texts that send an agent to the issue or to memory for plan state, found by the same reading: the `project-initialization` skill, the `agent-memory` skill (plan cards) and the runbook section "Single entry point".

## Out of scope

`speckit-plan`, agent-memory tooling, issue #22.
