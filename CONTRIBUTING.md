# Contribution lessons

Each policy records a class of mistake. An identifier does not change after it is
assigned. Add a policy when a defect shows a new class.

The other rules of this repository are in [AGENTS.md](AGENTS.md), [README.md](README.md), the [constitution](.specify/memory/constitution.md).

## CONTEXT: downstream agent inputs

### CTX001: deliver the context permitted for the receiving role

Apply `AGENT002`, `AGENT005`, `AGENT021`, and `AGENT022` in
[writing-for-agent-audiences](opencode/skills/writing/agent-audiences/agent-audiences.md)
when authoring or reviewing agent-facing contributions.

Define permitted inputs for each role and phase before assembling its context.
Inspect what the recipient will actually receive: prompts, inherited
conversations, automatic context, required and linked reads, retrieved material,
packaged resources, supplied artifacts, and handoff or recovery summaries.

- Bad: give a mathematical worker the history or attribution caveats of how its
  workflow was inferred; give a blind reviewer the claimant's assurance or
  another reviewer's verdict; give a statement-only reconstructor an earlier
  proof or a hint that a particular route succeeded.
- Good: supply the assigned task, permitted definitions, hypotheses and sources,
  direct working instructions, constraints, and output requirements. Keep design
  history and evaluation notes in author documentation outside the recipient's
  supplied context. Preserve mathematical citations, dependencies, and evidence
  that the assigned role needs.

Remove excluded information before delivery. An instruction to ignore it does
not restore independence. Evaluate each input against the recipient's task;
attribution and prior work needed to inspect the mathematics remain available.

## Workflow requirements

### FLOW001: justify each additional workflow requirement

Use the evidence the system already produces. Before adding a mandatory check,
approval, or record, explain in the commit body which required outcome can fail
under the existing process, why the existing evidence or checks are insufficient,
and how the addition prevents or detects that failure. If the outcome is already
covered, omit the extra requirement.

- Bad: reject a completed unit's push because the workflow has no record of
  creating a clean merge commit.
- Good: trigger the push when the unit finishes and return the hook results to
  the agent. Git history shows which changes landed.
