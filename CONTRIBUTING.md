# Contribution lessons

Each policy records a class of mistake. An identifier does not change after it is
assigned. Add a policy when a defect shows a new class.

The other rules of this repository are in [AGENTS.md](AGENTS.md), [README.md](README.md), the [constitution](.specify/memory/constitution.json).

## Writing contribution policies

### POL001: read the draft as someone who still believes the mistaken premise

Find the decision that went wrong and the premise that made it seem reasonable.
Apply the draft policy to that case while keeping the premise. Can the author
follow every instruction, give a convincing account, and still make the same
mistake? If so, revise the policy. Name something the reader can observe that
could overturn the premise, and say what decision that observation changes.

For example, “justify why the check is essential” let an author assume that
every commit needed proof of authorship and explain how the check supplied it.
A reader who already believed the premise could satisfy the policy in full.
Asking the reader to inspect what reached remote `main` and what feedback the
agent received gave that same reader a way to discover that the work succeeded
without the check. The warranted decision in that case was to omit it.

## CONTEXT: downstream agent inputs

### CTX001: deliver the context permitted for the receiving role

Apply `AGENT002`, `AGENT005`, `AGENT021`, `AGENT022`, and `AGENT024` in
[writing-for-agent-audiences](opencode/skills/writing/agent-audiences/agent-audiences.md)
when authoring or reviewing agent-facing contributions.

Define permitted inputs for each role and phase before assembling its context.
Inspect what the recipient will actually receive: prompts, inherited
conversations, automatic context, required and linked reads, retrieved material,
packaged resources, supplied artifacts, and handoff or recovery summaries.

For a maintainer, start at [Working in this repo](README.md#working-in-this-repo)
with a description of the observed behavior. Follow the links without searching
for a filename or guessing a term from the implementation. Can the reader reach
the design constraint and a case that illustrates it before choosing a fix?
If the path breaks, add the missing link where the reader had to guess.
Keep the rationale with the component.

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

## Package delivery

### PKG001: deliver through the extension system named in the task

Read the named host's manifest and installation interface before choosing a
package format. Use that host's native command and workflow registration. Include
the resources those installed commands actually read.

- Bad: publish a similarly named plugin for another platform and report it as
  delivery of the requested extension.
- Good: install a Spec Kit extension through `specify extension add`, register
  its native workflows, and inspect the resulting commands and resources.

## Workflow requirements

### FLOW001: try the existing workflow before adding a requirement

Start with the task the owner asked someone to do. Before introducing a check,
approval, or record of your own, try that task through its normal entry point
without the proposed requirement, or inspect an actual run. Judge the result
using evidence independent of the proposed rule. If the task succeeded, leave
the rule out. A missing record alone establishes a failure only when producing
that record is itself part of the assignment.

If the task failed, use the same case to check whether the proposed change
prevents or detects the observed failure. Cite the case and the observed
results in the commit body. A test written to demand the new rule cannot
establish that anyone needs it.

- Bad: demonstrate that the push guard rejects a merge commit absent from its
  records, then cite that rejection as evidence that authorship must be checked.
- Good: have two writers change different files and advance the completed unit.
  Inspect remote `main` for both changes and the workflow output for push-hook
  feedback. Both outcomes can be checked directly from Git and the workflow.
