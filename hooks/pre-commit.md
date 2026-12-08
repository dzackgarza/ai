# Commit checkpoint directive

Follow the Spec Kit workflow run of this work through each stage to `deliver`. A commit does not finish the run. `speckit-flow list` shows the runs of this project, and `speckit-flow next RUN_ID` gives the stage that is due.

In native-Git repositories the workflow, not the agent, commits and pushes.
Read the repository's `AGENTS.md` (for chat-on-steroids, **Workflow-owned Git
checkpoints**) and [Native Git checkpoints](../spec-kit/workflows/README.md#native-git-checkpoints).
Stage only the current committable work unit and advance its native stage.
For a new defect reproduction, stage the failing regression and select
`red_verified`; the native workflow makes the red commit. The legacy raw
commit and red-commit instructions below apply only outside native-Git mode.

Every commit removes all code comments from each changed file. Keep design rationale in the specification.

- Autoformatter output is canonical. Re-stage and commit formatter rewrites.
- Commit everything this session produced. No undecided untracked files.
- A checkpoint may be red when it marks a step toward a fix.
- A deliberately failing red proof uses `ai-review-ci red-commit` with the focused test command and its fresh native test report; consult its help for the required arguments. A passing syntax hook is compatible with a failing behavioral regression.
- Keep commit and push hooks bounded to their declared changed-file checks. Move builds, test suites, dependency installation, and provisioning into explicit preparation or milestone/CI recipes. Keep hooks active; repair an expensive hook at its owner rather than bypassing it or manually duplicating it.
- The commit message body carries the reasoning: what changed and why, what was ruled out, what evidence settled it.
