# A tool for authoring checked workflows

This document states the goal, the owner's requirements and the plan. The research and the design are
added to it as they are finished. The failures that motivate the work are described in the issue on
verifying all Spec Kit workflows, [dzackgarza/ai#158](https://github.com/dzackgarza/ai/issues/158).

## Goal

One general tool for authoring agent workflows. A person writes a workflow in a small language
embedded in Lean. Lean elaborates it into one formal object. The tool answers, for each property in a
library that ships with it, whether that workflow satisfies the property, and it emits the workflow in
the formats that other tools consume, such as Spec Kit workflows and TLA+ files.

The tool audits. Its result is a report: each property, satisfied or not, and for each one that is not
satisfied a run that breaks it. A workflow that fails a property is still a valid workflow and is still
exported, because the purpose is to know exactly what a workflow guarantees. What another system does
with a report is outside the tool.

This replaces the earlier aim of the formalization work, which was to prove statements one at a time
about the programs and workflow files that exist today. That aim had no end, and it helped nobody who
adds a workflow tomorrow.

## Owner's requirements

Status: decided by the owner on December 25, 2026, and paraphrased here. An agent may not reopen these.

1. **It is an authoring tool.** The subject is workflows in general, not particular scripts, programs or
   runs.
2. **Research comes first.** Study how workflows are formalized and proved, the formal data structures
   that Spec Kit and similar tools use, and what TLA+ can and cannot check here. Adopt or adapt existing
   tools before writing anything.
3. **The source is formal.** A workflow is authored as a formal data structure. No prose and no free
   string carries meaning that a check or a later step depends on. It is not a translation of prose into
   Lean.
4. **One language, several back ends.** Lean elaborates the language. Spec Kit workflows, TLA+ files and
   other formats are outputs, and external tools may check properties of those outputs.
5. **Theorems come first, as a library.** Properties are stated once, over any workflow of the language,
   and ship with the tool. The library grows over time. No entry is written for one workflow.
6. **No proof per workflow.** The author of a workflow never proves anything. For any workflow one asks
   which library properties hold and sees the answer. Seeing that a property fails is a normal, useful
   result, and it is never a reason to refuse the workflow.
7. **Loops are bounded.** The language has no unbounded loop.
8. **The check covers only what the workflow owns.** It never reasons about data or behaviour outside
   what the author declares.
9. **It scales to the next workflow.** Adding a workflow tomorrow needs no change to the library and no
   new proof.
10. **Output is not progress.** Commits, theorems and finished tasks measure nothing. The acceptance test
    below does.

## Plan

Each step needs the one before it, so no step starts early.

1. **Research.** Compare Petri nets and workflow nets, process algebras, the event calculus and temporal
   logics, TLA+, graph models, existing Lean languages and authoring tools, and Spec Kit's own data
   structures. It ends with what is reused and what is missing, from primary sources. Small throwaway
   experiments that settle a research question belong here.
2. **Design.** Fix the formal object, the language, the language in which properties are stated, and what
   each back end must preserve. It ends as part of this document. If the research finds a tool that
   already does this, the design is an adaptation of that tool.
3. **Thin version.** Two workflows, two library properties, and output to Spec Kit and TLA+. It ends when
   the report is right for each workflow and each property, the failing ones included, with the run that
   breaks each failing one.
4. **Test.** The acceptance test below, with workflows that the tool's author has not seen.
5. **Real use.** Move the existing workflows into the language and grow the library.

## Acceptance

Someone other than the tool's author, using workflows that its author has not seen:

- writes four workflows and records in advance which properties each one satisfies. The tool's report
  matches for every pair of workflow and property, and shows a run for each property that fails. All four
  are exported and run in Spec Kit, with no proof written and no change to the library;
- adds a property to the library and asks it of the existing workflows without changing them.

## Consequences for the design

Status: a technical reading of the requirements by the agents that do the work. The research may correct
these, with evidence.

- A library entry is a property over the states and runs of any workflow, an automatic check, and one
  proof, made when the entry is added, that a passing check implies the property.
- Every loop, and every repetition over a list, declares a maximum. A loop without one
  cannot be written in the language, and only what the language cannot express fails to elaborate. A
  property is never a condition of elaboration.
- A step declares its possible results. Whatever happens inside it, an agent's reasoning included, enters
  the check only as a choice among those results, and the check covers every choice.
- The state space of each workflow is therefore finite. A property stated over it gets a yes, or a no with
  the run that breaks it, shown at the author's line. The property language is chosen so that this holds.
- The formal object is not shaped by Spec Kit alone. A back end that cannot represent something reports it
  and never drops it.
- A result about an emitted file says something about the workflow only if the back end preserves meaning.
  The design states how that is secured and what stays trusted.

## Open questions for the research

- **Petri nets and process algebras.** Whether a bounded workflow with declared results is a workflow net,
  or a small extension of one, whose soundness is a known decidable property. What the pi-calculus, CSP,
  the workflow patterns catalogue, YAWL and the semantics of BPMN add.
- **Logic and time.** Which of the event calculus, TLA+, and linear and branching temporal logic states
  the library's properties best over finite runs.
- **Graphs and sets.** What acyclic graphs with constraint graphs give for control flow and data flow, and
  whether the language describes one run or several that share resources at the same time.
- Which existing language, checker and property collection to reuse.
- Which properties need an external checker, and which Lean decides by itself on a finite state space.
- What large declared maximums cost: files on `main` declare up to 1000 iterations.
- Whether the [laws of the agent workflows](workflow-laws.md) are the right first content of the library.

## Relation to existing work

- The plan to prove statements about each program ([PLAN.md](../spec-kit/workflows/formal/PLAN.md)) and
  the [list of invariants](../specs/051-workflow-invariants/spec.md) are superseded as plans. They remain a
  source of failure cases and candidate properties.
- The branch `work/typed-workflows` holds a draft design from before this decision. It is one candidate in
  the comparison, not the starting design.
