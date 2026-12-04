---
name: procedure-enforcement
description: "Use when designing, reviewing or repairing a workflow, state machine or orchestration procedure that agents execute over a long horizon."
---
# Procedure enforcement

A procedure that agents run over a long horizon is a machine that the runtime
enforces. It is not text that the agent reads. This skill gives the design
rules for that machine and the method to repair it when an agent leaves the
procedure.

Sources: the audience model and the design rules come from Sun, Li, Chen et
al., "Keeping LLM Agents on Procedure: Executable
Finite-State Control for Long-Horizon Instruction Fidelity", arXiv:2611.10884v1
(2026); the numbers come from that paper. "Trust and independent judgement"
states the owner's principles (2026-12-04). A sentence marked *(owner)* in
another section is the owner's, not the paper's. In "Repair procedure", step 4
and the closing paragraph are the paper's; step 5 is from the global
instructions; the rest is the owner's.

## Contents

- Where the machine lives on this system
- The audience model
- Design rules
- Trust and independent judgement
- Repair procedure
- Validation checklist
- Anti-patterns

## Where the machine lives on this system

| Object | Owner |
| --- | --- |
| Work selection and order | itree and the owning GitHub issues |
| A workflow that an engine executes | Spec Kit workflow YAML (`~/ai/spec-kit/workflows/`), driven by `speckit-flow` |
| Any other state machine or decision procedure | A TLA+ module checked by TLC (`just machine`), with code that implements the checked model |
| A dependency graph or pipeline | A DOT digraph checked by Graphviz |

A new machine that no library or reference owns is hand-rolling and needs the
owner's approval (global instructions, "Never write a state machine or a graph
as prose").

## The audience model

The agent inside a workflow is not a neutral executor of its instructions.
Over a long run it leaves the procedure, and the paper measured how:

- **Drift moves between escape routes; it does not disappear.** With the
  procedure given once, Haiku 4.5 followed it for a few dozen of 200 accounts,
  then took a shortcut (batching accounts, deciding without reading the data,
  stopping early). A reminder with every account moved the drift to stopping
  early. Automatic resumption moved it to interleaving accounts and blind
  decisions. Each design takes the route that it leaves open.
- **Information and liveness are separate factors.** Where the instructions
  appear (prompt, system prompt, reminder) and whether the agent is resumed
  are two different controls. Neither keeps the agent on procedure.
- **Goal abandonment, not rule-forgetting.** In tau2-bench Telecom, 24 of 27
  control failures ended in a hand-off to a human with the customer's fault
  still open. The agent knew the rules and gave up the goal.
- **The stated reason is the budget.** The agent named its token budget or
  context before it took the shortcut.
- **Compaction erases context.** State that lives only in the context is
  paraphrased or dropped by summarization. A fresh context re-reads guidance
  and repeats work (DuckDB: the plain agent never edited code in three of four
  pairs).

Consequence: a design that relies on the agent to keep the procedure,
remember the goal, judge its own completion, or choose its next process step
fails over a long horizon. Put each of these in the machine.

The runtime, not the model, supplies long-horizon reliability. With the
machine, Haiku 4.5 made more correct and compliant decisions than plain
Sonnet 4.6 on average (134.3 against 108.3) at 38% of the cost. The paper
qualifies this: it was positive in one of three seeds, the 95% interval of
the difference is [−40, 137], and Haiku's strict accuracy was 32.7 lower. A
small model under enforcement is a candidate for procedural work.

## Design rules

1. **State outside the context.** The current state, its history, the bound
   item and the open obligations persist on disk, outside the model. A new
   context reads them back and resumes; it does not restart.
2. **Close every route at once.** Each route needs its enforcement point:
   - *tool-call gate*: in each state, only the tools of that step are
     permitted;
   - *transition guard*: a state advances only when its guard holds on the
     observable record;
   - *stop gate*: the agent cannot end its turn before the exit state or a
     declared pause point.
   In the ablation, the stop gate alone gave blind decisions (5.7 correct and
   compliant of 200), the gates alone gave 44.7 stop attempts per session, and
   only all three held the procedure (128 of 200).
3. **Bind permissions to the current item.** A permission that cannot name
   the item of the current frame leaves a route open. Static permissions let
   the agent submit decisions for other accounts; it used that route in 3 of
   8 sessions.
4. **Guards check the process, never the answer.** A guard reads tool names
   and call order, git state, required notes, required ledger fields and the
   arithmetic consistency of the agent's own records. It never reads the
   correct answer and never encodes the decision logic.
5. **Hard checks and soft checks.** A hard check is a command that exits
   successfully. A soft check is a review by an independent model. Before a
   transition, the agent submits a self-check of the state's declared exit
   conditions; the guard then runs. The self-check does not replace the
   guard.
6. **Hold the goal as state.** Bind the original goal and a ledger of open
   faults or obligations. "Done" is a condition that the runtime checks, not
   a claim of the agent. A hand-off or a stop is refused while the ledger is
   open, except on recorded evidence of an irreversible condition.
7. **A claim waits for its measurement.** In an improvement loop a result
   enters the record only with its measurement. A failed measurement becomes
   an obligation bound to the artifact (for example the patch hash) for the
   next context.
8. **Make the compliant action the default.** A helper that writes the record
   in the required format does part of the enforcement (AutoResearch: valid
   ledgers in both arms once both had the helper).
9. **Enforce how, and review what.** The machine enforces how the agent works.
   It does not improve decision quality: within a permitted state the agent can
   still decide wrongly. *(owner)* Reviews, audits or self-reflection by
   independent agents are inserted as states of the workflow.
10. **The guards are the work.** Writing the states and their instructions is
    mostly transcription of the written procedure. The guards, and the code
    that carries state across contexts, are where the design effort goes.

Cost: enforcement cost 1.2 to 3.5 times the plain agent's time or cost. It
paid where the plain agent drifted and gave little where the agent already
kept the procedure. Measure the drift of the plain agent before you add
enforcement. Example: a debugging procedure with sources read-only until the
root-cause note is committed resolved 69 of 100 hard SWE-bench Verified tasks
against 62 (all 7 discordant tasks favoured the machine, and patches added
regression tests more often). The hard tasks were selected by a heuristic that
was not pre-registered, so the result estimates the effect on such tasks, not
on SWE-bench as a whole. On easy tasks it changed little (87 against 86) and
cost 23% more time: insurance.

## Trust and independent judgement

Assume corruption: any agent in the workflow can be wrong, can game its
checks, and can agree with another agent's wrong account. The workflows and
state machines are the legal system of the work. They, not the agent's good
faith, make correctness, efficiency, progress toward the goals and freedom
from drift more probable.

- **The process is fixed before the run.** States, transitions, guards,
  reviews, audits, self-reflection stages and their instructions are
  researched and written before the work. An agent inside the workflow does
  not decide its own process.
- **Separation of powers.** The party that sets the acceptance criteria does
  not judge whether they are met, and does not brief the judge. The criteria
  are recorded before the work (for example the owner's words in the run's
  `request.md`). The judge is a fresh agent whose prompt is fixed by the
  workflow and whose standard is that record, the repository rules and named
  skills.
- **Evidence, not narrative.** A reviewer gets raw artifacts, diffs, logs and
  the recorded standard. It does not get the author's account of the task or
  its conclusions. A reviewer that receives the author's frame produces
  infected consensus.
- **No self-certification.** An author's report, a checkbox, a green count or
  a second agent's agreement is not acceptance. Only the guard or the
  independent verdict advances the state.
- **Context poisoning.** Agents that give each other feedback can reinforce a
  shared account that has left the external facts. Each review state starts
  from a fresh context, reads the external record, and forms its account
  before it reads any other agent's account.

## Repair procedure

When an agent leaves the procedure, the defect is in the machine. Do not
patch the agent's prompt. *(owner)* A repair can add a review, audit or
self-reflection state, done by an independent agent that fixed skills or
workflow instructions prime.

1. Record the observed trajectory from the run record: what the agent did,
   which state it was in, which action the runtime admitted.
2. Name the route: the admitted action that the procedure did not intend
   (stop, skip, batch, blind decision, hand-off, self-certified completion,
   restart instead of resume).
3. Find the enforcement point that should have refused it: missing gate,
   guard that reads the wrong fact, permission not bound to the item, missing
   stop gate, missing independent review state, goal not held as state.
4. Change the machine at that point. Prefer a check of the process. When a
   guard was wrong, it usually encoded an assumption about the task: check
   less, not more.
5. Check the changed model (TLC for TLA+, the engine's own validation for
   Spec Kit YAML) before any agent runs it.
6. Predict what the next run does differently, and compare the next run's
   record with the prediction.

Specification errors, not runtime errors, caused the failures in the paper:
over-strict guards (Retail lost 15 tasks to 9), a turn budget too small for
the checks (month-end close at 24 turns), and an unbound permission.

## Validation checklist

- [ ] The machine has a checked model (TLA+ with TLC, or engine-executed YAML).
- [ ] State, bound item, goal and open obligations persist outside the context.
- [ ] Every state has a tool-call gate, every transition a guard, and the
  machine has a stop gate.
- [ ] Each permission that acts on an item is bound to the item of the frame.
- [ ] No guard reads the answer or encodes the decision logic.
- [ ] Acceptance criteria are recorded before the work; a fresh, independent
  agent with a fixed prompt judges them.
- [ ] Reviewers receive evidence and the recorded standard, not the author's
  narrative.
- [ ] Each failure is repaired in the machine, with a stated prediction.

## Anti-patterns

| Pattern | Why it fails | Do instead |
| --- | --- | --- |
| Restate the procedure louder or more often | Drift moves to another open route | Close the route with a gate |
| Auto-resume a stopped agent | Keeps it working, not on procedure | Stop gate plus transition guards |
| Let the agent declare completion | Self-certification | Exit guard on the record, or an independent review state |
| The author writes the criteria and briefs the reviewer | Trivial to game | Criteria recorded first; workflow-fixed reviewer prompt |
| Add a rule to the agent's prompt after each failure | Patches the agent, leaves the route open | Repair procedure above |
| Guard that checks the expected answer | Encodes task assumptions; wrong guards reject valid work | Check the process |
| Restart in a fresh context from the brief | Repeats work; loses failed measurements | Persist state and resume |
