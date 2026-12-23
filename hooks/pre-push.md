# Push publication directive

The push hook has run the checks that planning assigned to this milestone boundary. Do not repeat
them by hand. Read their actual scope: a check establishes only what it tests.

In native-Git repositories the workflow commits when a unit lands, and pushes to main
when the unit completes its milestone or ends the run's assignment.
Read the repository's `AGENTS.md` (for chat-on-steroids,
**Workflow-owned Git checkpoints**) and [Native Git checkpoints](../spec-kit/workflows/README.md#native-git-checkpoints)
for the stage, staging and publication rules. Do not retry a rejected native
push outside the workflow.

The shared Spec Kit contribution-alignment stage owns the substantive review before
final delivery. Reuse its evidence while the relevant inputs are unchanged.
A push does not restart that review or a check whose inputs did not change.
After a hook changes files, inspect the diff and repeat only the checks and review
whose inputs changed. Correct every actual finding before claiming completion.
