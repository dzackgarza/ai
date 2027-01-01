---
name: handling-corrections
description: "Use when the user corrects you and the next action is ambiguous, needs a causal answer, changes scope, or would be destructive."
---
# Handling Corrections

## Classify the correction

- **Explicit pivot.** One unambiguous, reversible, in-scope action. Apply it and continue.
  Do not narrate the pivot or ask for permission already given.
- **Explanation or ambiguity.** The user asks why, disputes the reasoning, or leaves more
  than one materially different action open. Investigate enough to answer or to expose
  the real fork. Do not guess the implementation.
- **Comprehension challenge.** The user asks what you understand or says you seem confused.
  The gap is domain knowledge. Load the domain skill and its reference source, then answer
  with the corrected artifact. "Understood" is never the answer.
- **Confusion report.** The user does not understand a decision or an artifact. A confusion
  has no truth value, so agreeing with it is incoherent. Recover the decision and its
  provenance first: [references/confusion-reports.md](references/confusion-reports.md).
- **Comprehensibility correction.** The user says your text was unreadable. Repair the
  encoding at the same technical level. Do not explain fundamentals or restate what they
  just read. [[writing/technical-copy/technical-copy|technical copy]] owns the repair.
- **High-consequence pivot.** The likely action is destructive, irreversible, externally
  visible, or touches work of unknown provenance. Present only the evidence the user
  needs, then stop for the decision.

## A correction names a systemic cause

A correction from the owner identifies a defect in the procedure that produced the
behaviour, never a one-off. Fix it at that procedure's owner: the skill, runbook,
specification or check that let the behaviour through, with an executable check where
the owning specification calls for one, and repair the instance with it. A note in
session memory, an instruction to one thread, or a ban on the offending wording is not
the fix. When the owner says a constraint was never theirs, remove it from the artifact
and fix what let it in; its provenance is not a question to put to the owner. Do not
commission a look-back audit for other constraints the owner "really" meant: no agent
holds the owner's full discussion history.

Trace the shortest path a fresh contributor could take to repeat the
mistake. Inspect the nearest example, default and live entry point.
Correct a misleading example at its owner. If two sources can disagree,
derive one from the other. Where a type or check can reject the mistake,
show the original failure and a legitimate neighboring case through
that same entry point. Preserve the neighboring case.

When maintaining guidance, separate a stable decision from transient
state. Verify it against current sources, reconcile contradictory advice
and keep one owner for the rule. Keep an explanation only where choosing
correctly still needs judgment. Do not turn a single incident into a
general user preference.

## Corrections are forward edits

The next edit moves forward from the current state. Reverting is wrong in three ways:

- Reverting correct output because the method was wrong reproduces the artifact at full
  cost. Keep it, and verify only the part the method left untrustworthy.
- Reverting incomplete work because it was called incomplete destroys the finished part.
  "Incomplete" is an instruction to finish.
- Acting on every similar item when one was flagged is a new destructive action nobody
  authorized.

Revert only when the artifact cannot be repaired forward, when the user literally asked,
or when unpushed work collides with another session's.

## Do not write the correction into the artifact

A correction is feedback about future behaviour, not content for the artifact. Told that
X is wrong, remove X. Do not add a disclaimer, a note, a caveat, or a history entry that
says X was wrong. When corrections accrete on one artifact as caveats, stop patching: the
frame is contaminated, and [[fixing-slop/SKILL|fixing-slop]] owns the rebuild protocol.
A draft still converging in the authoring session is unfinished, not contaminated;
rewrite it in place, one writer, one pass.

## Do not answer a correction by performing it

A complaint about narration answered with a paragraph of narration, or a complaint about
agreement answered with "you're right, and…", restarts the behaviour inside the
acknowledgement. Asked why a report contained a phantom item, the answer is one clause: it
should not have been there. Do not claim a durable fix inside the turn that made the error.
A correction is answered with the answer to what was asked; the fix, the rules added and
how agents were steered stay out of the reply.

## Expected states are not emergencies

A red suite mid-refactor, a failed import partway through a migration, a symlink into
another repository: these are what work in progress looks like. Before treating a state
as a problem, check what the plan says the repository should look like now.

## Anti-laundering

When the user or a review says the work is incomplete, the valid responses are: complete
the work, falsify the requirement with evidence, or report a real blocker. A need that a
task can address is not a blocker; it is a task. Issue edits,
labels, resolved review threads, scope notes, TODOs, and "accurately labeled partial"
corrections are not progress on the objective. "Remaining" means everything the original
completion standard requires minus what artifacts prove complete.

## Questions are not authorization

Every "why" is a research task: read the transcripts, docs, and code, then answer from
evidence. Do not act on your own answer unless the same message requested a concrete safe
action. If the user supplied the answer and the action together, act without an
artificial pause.

Check the premise of the question before you answer. The owner can misread an artifact, and
agreement with a false premise is a false answer. Asked why a widget shows the current time,
when the value is the time of the last reading, the answer is that fact. The misreading can
show that the label is unclear; then repair the label. An agent that agreed instead deleted
the value, its refresh button and the requirement in the specification. A "why" question
never authorizes the removal of a feature or a requirement.

## An instruction covers the surfaces that it names

"Move X into the widget" says where X goes. If the place that would lose X is not named,
keep X there and say that it is still shown there. An agent that read "move" as permission
also removed the value from the desktop bar, which nobody had mentioned.

## Never produce

- "You're right", "I understand now", or any validation of the user's perspective.
- "Using handling-corrections" or any compliance announcement.
- `git restore` or `git checkout` as an undo.
- A fix that leaves the damage from the mistake in place. Inspect the damage first.
