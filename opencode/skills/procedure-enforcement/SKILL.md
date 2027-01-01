---
name: procedure-enforcement
description: "Use when auditing repository instructions for rules that code, types, linters or tests can enforce, or designing, reviewing or repairing long-running agent workflows and state machines."
---
# Procedure enforcement

For a repository instruction audit or a recurring violation, use
[Audit repository rules for deterministic enforcement](references/repository-rules.md).
Use the workflow guidance below when the order of actions itself needs
enforcement.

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
| Work selection and order | The repository's prescribed Spec Kit order; itree and the owning GitHub issues for ownership and authorized traversal |
| A workflow that an engine executes | Spec Kit workflow YAML (`~/ai/spec-kit/workflows/`), driven by `speckit-flow` |
| Any other state machine or decision procedure | A TLA+ module checked by TLC (`just machine`), with code that implements the checked model |
| A dependency graph or pipeline | A DOT digraph checked by Graphviz |
| A loop of units that workers carry out in rounds, and writers that share a checkout | [[procedure-enforcement/references/resumable-loops|Resumable loops and shared checkouts]] |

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
Sonnet 4.6 on average at 38% of the cost. The paper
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
4. **Match the guard to the obligation.** Process guards check permitted calls,
   call order, git state and required records. They do not guess the expected
   outcome. *(owner)* A mathematical acceptance guard must run a trusted proof
   checker against the actual fixed formal proposition and its definitions:
   `p : P`, or `h : ¬ P` for disproof. Process compliance, metadata and model
   verdicts cannot substitute for that check.
5. **Hard checks and soft checks.** A hard check is a command that exits
   successfully. A soft check is a review by an independent model. Before a
   transition, the agent submits a self-check of the state's declared exit
   conditions; the guard then runs. The self-check does not replace the
   guard. *(owner)* For mathematical acceptance, execute the trusted checker on
   the bound statement and proof; an author's reported command success is not
   the check.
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
9. **Enforce mechanically checkable results.** Process enforcement alone leaves
   room for wrong answers. *(owner)* Use the formal proof guard for mathematical
   acceptance. Reviews may assess source correspondence and other obligations
   the checker does not establish; they cannot replace it. Native Spec Kit YAML
   owns the separate, one-way statement and proof workflows. The proof workflow
   consumes the fixed statement without changing it or returning to discovery.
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

Assume a well-meaning agent that wants its work to look finished and compliant.
It takes the easiest route that a step accepts, it can be wrong or irrational, and it
can agree with another agent's wrong account. It does not attack the system, so
the design needs no secrecy; it needs steps whose cheapest accepted route is the
honest one. The [laws of the agent workflows](../../../docs/workflow-laws.md) say what follows
from that: who may judge, what goes on the record, what decides, who holds
power, and what honesty costs. Read them before you design, review or repair a
procedure, because a procedure that breaks a law is wrong even if its machine is
formalized and proved. For each law, name the mechanism in your procedure that
enforces it, outside the reach of the agent that it binds. If there is none, say so.

At a contract between two parties, the laws give this design:

- **Trust the tests, not the implementer.** No design stops an implementer from
  making a false declaration. Where parties meet at a contract, trust comes from
  an independent suite of statements that are true in the domain itself. The
  suite is written before the implementation, covers many combinations of cases
  and is only extended. A false declaration then fails in its output. The
  parties are black boxes to each other: none reads another's code to decide
  whether to trust it. (A review of an author's own contribution is a separate
  guard and stays.)
- **Test gaming is impossible by structure.** An implementer cannot write to the
  tests, and does not see the code on the other side of the contract. A rule
  that asks it not to game the tests is not a control.
- **Partial work has an honest form.** The contract lets a party declare the
  exact extent that it covers and what is in progress. The remainder stays a
  visible open obligation that a static report lists. An implementer that must
  choose between "complete" and nothing will claim "complete".

### When a model guards an implementation

Start with a forbidden observable outcome. Walk the corresponding
transition in the implementation and in the model. Link guards and
effects to their source. A read and a later write with a possible
interleaving must remain separate steps in the model. Include a legal
path that reaches the state of interest so an unreachable guard cannot
make the claim pass vacuously.

For example, model two workers claiming the same pending job. If both
can read pending before either writes, can both start the job? Check a
deliberately broken variant in isolation. Show the failing sequence and
the guard that excludes it in the real system. State which actors,
inputs and bounds the result covers.

After a change, compare transitions again. A stale model needs repair
and a rerun. A counterexample in a faithful model is a finding about the
implementation. Preserve it. If the correspondence is uncertain, resolve
that gap before relying on the proof.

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
4. Change the machine at that point. For procedural drift, repair the process
   check without guessing an expected answer. *(owner)* For mathematical
   acceptance, enforce the fixed proposition with the trusted proof checker;
   removing the proof obligation or adding a reviewer does not repair a missing
   mathematical guard.
5. Check the changed model (TLC for TLA+, the engine's own validation for
   Spec Kit YAML) before any agent runs it.
6. Predict what the next run does differently, and compare the next run's
   record with the prediction. *(owner)* That run is a real session that does
   real work. A staged or mocked run has zero predictive power, because the
   agent knows that it is in a test and what result is wanted.

Specification errors, not runtime errors, caused the failures in the paper:
over-strict guards (Retail lost 15 tasks to 9), a turn budget too small for
the checks (month-end close at 24 turns), and an unbound permission.

## Validation checklist

- [ ] The machine has a checked model (TLA+ with TLC, or engine-executed YAML).
- [ ] State, bound item, goal and open obligations persist outside the context.
- [ ] Every state has a tool-call gate, every transition a guard, and the
  machine has a stop gate.
- [ ] Each permission that acts on an item is bound to the item of the frame.
- [ ] Process guards do not guess expected outcomes; mathematical acceptance
  checks a proof of the fixed proposition or its required negation.
- [ ] Mathematical criteria are elaborated before proof work and remain fixed;
  native workflow transitions preserve the one-way statement/proof boundary.
- [ ] Review obligations use previously recorded criteria and a fresh,
  independent agent with a fixed prompt.
- [ ] Reviewers receive evidence and the recorded standard, not the author's
  narrative.
- [ ] Each failure is repaired in the machine, with a stated prediction.
- [ ] For each new step the four questions of the
  [laws](../../../docs/workflow-laws.md#before-you-write-a-step) have an answer: what a hurried,
  well-meaning agent does there instead of the work, which check refuses it, and what "not done"
  costs. A brief that is pictured as executed hides the step's real result.

## Anti-patterns

| Pattern | Why it fails | Do instead |
| --- | --- | --- |
| Restate the procedure louder or more often | Drift moves to another open route | Close the route with a gate |
| Auto-resume a stopped agent | Keeps it working, not on procedure | Stop gate plus transition guards |
| Let the agent declare completion | Self-certification | Required exit guard; trusted proof check for mathematical results |
| The author writes the criteria and briefs the reviewer | Trivial to game | Criteria recorded first; workflow-fixed reviewer prompt |
| Add a rule to the agent's prompt after each failure | Patches the agent, leaves the route open | Repair procedure above |
| Guess an expected answer in a guard | Encodes unjustified task assumptions | Check procedural obligations directly; use a trusted checker for the fixed formal proposition |
| Accept mathematics from process records or a review verdict | Neither establishes the proposition | Require a checked proof against the unchanged statement and definitions |
| Restart in a fresh context from the brief | Repeats work; loses failed measurements | Persist state and resume |
| Test a prompt, skill or procedure with a staged agent run | The agent knows that it is in a test and what result is wanted, so the result has zero predictive power *(owner)* | Run it in real sessions that do real work, never in a mocked one, and correct it from their history; put what must hold into a gate |
