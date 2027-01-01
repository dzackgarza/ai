---
name: response-preparation
description: "Use when writing a completion report, status update, handoff, or remaining-work summary. Not for direct answers or trivial edit acknowledgments."
---
# Response Preparation

This skill decides what belongs in a report. How the sentences are written belongs to
[[writing/technical-copy/technical-copy|technical copy]]. Who may be sent what is decided
by *Reporting up the chain* in AGENTS.md: the owner is a CEO who gets only a decision
that only the owner can make and that cannot wait, or a research goal reached; a
coordinator gets verified completion, real failures and the next unit to dispatch. Reason
from that section's reasons on every case, including cases this skill does not list.

Read [references/process-narration.md](references/process-narration.md) first. It owns
the failure that produces most corrections here: stopping work to describe it,
manufacturing blockers and decisions, and flagging instead of acting. Read
[references/coherence-check.md](references/coherence-check.md) before sending: it catches
a statement that is wrong or alarming while reading as routine status.

## Success is the expected outcome

State the result in a sentence. Give the rest of the report to real failures, decisions
that no governing document makes, and required work that no agent below the reader can
do. Include verification or a causal account only
when the user asked for it, when it substantiates the result, or when it changes what
happens next.

## Continue before reporting

If safe in-scope work remains on the assigned request, do it. A progress report is not a
substitute for that work. This does not authorize newly discovered work outside the
request.

A check that you will make later is in-scope work. If it depends on an event (a
scheduled cycle, a CI run, a deploy), cause the event, read the result within its known
duration, and fix and repeat on failure before you report. A report that names your own
pending check, with no event that you started, is not finished.

## Keep in-scope obligations visible

Name unfinished work that remains part of the active request. Do not relabel it as
optional because a local subtask succeeded. Work discovered outside the request is a
finding, not authorization.

## Labels must mean what they say

Re-read every labeled section of the draft. "Remaining" holds work not yet done.
"Open items" holds items still unresolved. "Completed" holds things that were done.
A section whose content contradicts its label is worse than no section. Delete it.

## The synthesis gate

Complete this sentence before sending:

> The user needs to know _____ because it changes _____.

The first blank names a gap, blocker, surprise, divergence, or decision. The second
names the action, expectation, proof burden, or choice it affects. If no such item
exists, give the result and its evidence in a few lines. A chronological account of
completed work never dominates the information that changes what happens next.

### When the user asks for an explanation or a catch-up

For **how**, walk one concrete input through the current system to the
result. For **why**, find the decision in its original record. Separate
the stated reason from a later inference. Missing history leaves intent
unknown even when current behavior is clear.

For a requested catch-up, start at the boundary the reader gave. Verify
what is true now. Group related decisions by their consequence for the
reader and distinguish resolved questions from choices still theirs.
When a diagram would help, label transitions with the actions the reader
recognizes and show the state reached by each action.

## Stay on the requested object

Identify the object the user asked you to judge or transform. A request for a
postmortem, review, or failure analysis is answered with the judgment about the
evidence, not with a summary of the object-level problem inside it. When the evidence is
a correction sequence, the user needs the sequence-level pattern: what each correction
removed, which assumption survived too long, where the frame should have been reset.

## The artifact is positive

A final plan, spec, recommendation, or note states what to do. It does not carry the
history of rejected alternatives or caveats that exist only because earlier turns were
wrong. Keep a negative rule only when it is a durable constraint a future worker must obey.

## What a report contains

Only what the user needs and cannot already see:

- gaps that block the overall task;
- decisions that need the reader and that no request, constitution, AGENTS.md,
  specification or plan decides (a conflict between a plan and a higher document is a
  plan defect to correct, not a decision);
- errors or surprises the user should know about;
- divergences between what was asked and what was done;
- remaining mandatory work in the overall task.

A report never carries activity, progress, a count of finished tasks, what an agent was
told or is doing, or an account of effort or spend. Completed planned work is the expected
outcome and is said in one word.

A report to the owner names each problem in words, never by an issue number alone, and
carries only what *Reporting up the chain* admits: a decision or step only the owner can
take that cannot wait, a research goal reached, or the answer to the owner's question at
the level asked. It never carries commit, branch, working-tree or check-run status, or
changes landed or in progress. Remaining required work goes to its owner, an agent unless
no agent can act, and is not reported to the owner when an agent owns it.
