# Spec Kit records

Use the repository root and the feature selected by the current native run.
Keep its exact assignment, route, audience, sources, order and acceptance.
For a bound run set `SPECIFY_FEATURE_DIRECTORY` to its feature and
`SPECIFY_FEATURE_NO_PERSIST=1`. A saved project default cannot replace a binding.
A direct edit does not acquire a planning workflow by loading a skill.

The Lean commands return JSON. Use `speckit prerequisites --paths-only` to
locate files. `FEATURE_SPEC`, `IMPL_PLAN`, `REVIEW` and `TASKS` point to
`spec.json`, `design.json`, `review.json` and `plan.json`. Existing self-contained
plans can supply their own requirements and milestones. Edit only the record the
gate owns. Preserve the schema version, IDs, issue, prior decisions and evidence.
Write a complete object and validate it before advancing. When revising records,
carry changed requirements and milestones into dependent records at their gates.
A stale review needs a new assessment.

Use structured fields directly. Never recover state, scope, commands, requirements,
approval or completion from a rendered document, checklist, filename convention,
chat transcript or prose. Keep optional human-readable views downstream.
Give a machine recipient the whole JSON value, without wrappers. Keep user text
on this machine and out of provider requests.

## Native gates

The native run owns its transitions, leases, review, scoped Git checkpoints
and publication. Use its current occurrence and exact commands. For owner-sdd
planning use `speckit-flow planning spec show RUN_ID`, `speckit-flow planning
show RUN_ID` or `speckit-flow planning tasks show RUN_ID` at the matching gate.
Use the corresponding `answer` command with the requested object on stdin as
each answer becomes available. Use source references and evidence from the
actual records. Reuse accepted answers only while their subjects are current.

Apply the hooks assigned to this stage in `.specify/extensions.yml` and the
required shared Frontier hooks. Use the registered extension command for each
enabled mandatory before/after hook and wait for it. Offer optional hooks.
Leave nonempty conditions to the hook executor. Surface invalid registrations
and failures. Preserve role boundaries and any fixed statement or assignment.

Report the changed record paths, evidence, unresolved findings and the next
native gate. A plan-only request ends with its plan.
