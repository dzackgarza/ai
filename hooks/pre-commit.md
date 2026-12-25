# Commit checkpoint directive

Follow the Spec Kit workflow run of this work through each stage to `deliver`. A commit does not finish the run. `speckit-flow list` shows the runs of this project, and `speckit-flow next RUN_ID` gives the stage that is due.

In native-Git repositories the workflow, not the agent, commits and pushes.
Read the repository's `AGENTS.md` (for chat-on-steroids, **Workflow-owned Git
checkpoints**) and [Native Git checkpoints](../spec-kit/workflows/README.md#native-git-checkpoints).
Stage only the current committable work unit and advance its native stage.
For a new defect reproduction, stage the failing regression and select
`red_verified`; the native workflow runs the test that the commit message names
(`Regression: COMMAND`) and makes the red commit. A repository that is
not yet enrolled is a defect: enroll it (`git config speckit.nativeGit true`)
and align its justfile and hooks, as `AGENTS.global.md` *Git delivery* states.

Every commit removes all code comments from each changed file. Keep design rationale in the specification.

- Autoformatter output is canonical. Re-stage and commit formatter rewrites.
- A commit is one complete task. Do not commit partial progress; to save work that must stop, see *Save unfinished work* in the `git-guidelines` skill (`operations`). No undecided untracked files.
- The only red commit is the planned failing regression of a defect, which the workflow makes at `red_verified`.
- The commit runs the acceptance that planning assigned to this task boundary. When it fails, continue the task; do not change the acceptance. When the task does not land within its budget, stop: a new planning agent divides it.
- Keep hooks active. Repair a wrong hook at its owner; do not bypass it or run its recipes by hand. A documentation-only change is the exception (`AGENTS.global.md`, *Git delivery*).
- Policies and messages for agents obey `AGENT024` (`writing-for-agent-audiences` skill).
- The commit message body carries the reasoning: what changed and why, what was ruled out, what evidence settled it.
