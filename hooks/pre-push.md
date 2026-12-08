# Push publication directive

The push hook has run its declared bounded checks. Do not repeat them by hand. Read their actual scope:
syntax checks do not establish behavioral correctness.

In native-Git repositories only the workflow publishes the recorded work-unit
commits to main. Read the repository's `AGENTS.md` (for chat-on-steroids,
**Workflow-owned Git checkpoints**) and [Native Git checkpoints](../spec-kit/workflows/README.md#native-git-checkpoints)
for the stage, staging and publication rules. Do not retry a rejected native
push outside the workflow.

The shared Spec Kit contribution-alignment stage owns the substantive review before
final delivery. Reuse its evidence while the relevant inputs are unchanged.
Checkpoint pushes do not restart that review, a full suite, a build, or provisioning.
After a hook changes files, inspect the diff and repeat only the checks and review
whose inputs changed. Correct every actual finding before claiming completion.
