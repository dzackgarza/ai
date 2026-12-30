# A tool for authoring checked workflows

This document states the goal, the owner's requirements, the plan, the research and the proposed design.
The failures that motivate the work are described in the issue on
verifying all Spec Kit workflows, [dzackgarza/ai#158](https://github.com/dzackgarza/ai/issues/158).
The work is tracked in [dzackgarza/ai#218](https://github.com/dzackgarza/ai/issues/218).
The tool is in [workflow-authoring](../workflow-authoring/README.md), whose README says how to use it.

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
   which library properties hold and sees the answer. The tool audits and is not a gate: a workflow that
   fails properties is reported on and exported like any other, and what to do about it is its author's
   decision.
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

- A library entry is a property over the runs of any workflow, with an automatic check. The research found
  that no entry needs a proof of its own: two theorems cover every entry.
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

## Research

Status: finished on December 25, 2026, for the questions that the plan asks. The marks say what a claim
rests on.

- **[run]** An experiment that was run for this document. The code is in
  [experiments](workflow-authoring-tool/experiments/README.md). The times are from one 4-core Linux
  container and show orders of magnitude.
- **[code]** Read in the source of the tool at the commit that is named.
- **[paper]** Read in the paper or page that is linked, through a tool that returns a summary of it. Check
  the wording at the source before you rely on a detail.
- **[tool]** Checked with the thin version of the tool, by its own [checks](../workflow-authoring/tests/run.py).
- **[inferred]** A conclusion from the above that no source states.

### Result

No tool that was found does the whole job, and each part of the job exists somewhere. So the design adapts
existing parts.

| Need | Exists in | Missing there |
|---|---|---|
| A proved, automatic check of any property on any finite system, inside Lean | [Lasso](https://github.com/verse-lab/Lasso) | Any notion of a workflow |
| A library of named properties with parameters | Dwyer's patterns, Declare, the compliance patterns of Elgammal and others | A checker with a proof, versions of a document, output to other tools |
| Roles and separation of duty | The literature on workflow satisfiability and the resource patterns | Loops with limits together with versions, and a maintained tool |
| Control flow with a decidable correctness notion | Workflow nets, BPMN analyzers | Roles, versions, properties other than soundness |
| An independent checker for the output | TLA+ with TLC | A typed source for authors, and other outputs |
| Execution | Spec Kit | Roles, versions, any check of what a run guarantees |

What has to be written is the workflow type and its meaning, the authors' language, the library, and the
back ends.

### The hypothesis on workflow nets

*Is a bounded workflow with declared results a workflow net whose soundness is already decidable?* Its
control flow is one, and that does not give the library.

- Soundness asks whether every run can still finish, ends cleanly, and uses every task. It is decidable for
  plain workflow nets and undecidable once reset or inhibitor arcs are added [paper:
  [van der Aalst and others 2011](https://scispace.com/pdf/soundness-of-workflow-nets-classification-decidability-and-57tz9ytseq.pdf)].
  For plain nets it is EXPSPACE-complete, and polynomial for free-choice nets [paper:
  [2201.05588](https://arxiv.org/pdf/2201.05588)].
- The proposed language has structured blocks and a maximum on every loop. A workflow in it can always
  finish, because every step makes a natural number smaller. This is proved once for all workflows [run:
  `step_lt` in `Exp/Model.lean`]. So most of what soundness checks holds by construction. What remains is
  the question whether each step can be reached, which one library entry answers.
- The properties that motivate this work say who did what to which version of a document. A plain token
  carries no such data. Colored nets carry it and then need the same exploration of states as any other
  finite model [inferred].

### Petri nets, process algebras, BPMN and YAWL

| Candidate | Formal object | Decided automatically, and cost | Maintained tools, Lean included | Cannot express what these workflows need | Reuse |
|---|---|---|---|---|---|
| Workflow nets | Petri net with one source and one sink | Soundness, see above | [pm4py](https://github.com/process-intelligence-solutions/pm4py) has the Woflan check (AGPL-3) [code, `4129361`]. In Lean, [petri-nets-lean4](https://github.com/franck44/petri-nets-lean4) verifies a coverability algorithm, and [CSLib](https://github.com/leanprover/cslib) has basic weighted nets [code]. No Lean formalization of workflow nets or soundness was found. | Roles, versions, results of a step | The idea of soundness, as library entries |
| Nets with data | Workflow net whose tasks read, write and destroy data | Nine data-flow faults, such as missing, lost and redundant data, stated in CTL and LTL [paper: [Trčka, van der Aalst, Sidorova](https://www.vdaalst.com/publications/p514.pdf)] | CPN Tools in the paper | Roles, versions | The nine faults, as library entries |
| pi-calculus | Processes that exchange names | Bisimulation in principle; the paper gives no checker [paper: [Puhlmann and Weske](https://scispace.com/pdf/using-the-p-calculus-for-formalizing-workflow-patterns-56timncidc.pdf)] | None for workflows | Data, roles. Its strength, links that change at run time, is not needed: a workflow declares its parties. | Nothing |
| CSP | Processes that synchronize on events | Refinement with FDR, exponential in the number of users [paper: [RZ3726](https://dominoweb.draco.res.ibm.com/reports/rz3726.pdf); [Wong and Gibbons](https://www.cs.ox.ac.uk/publications/publication2131-abstract.html)] | FDR | A library as data: each specification is another process | The view of a run as a sequence of events |
| Message sequence charts | Global choreography projected to each agent | Deadlock freedom by construction [paper: [ZipperGen 2604.17612](https://arxiv.org/pdf/2604.17612)] | [zippergen](https://github.com/zippergen-io/zippergen) [code, `349e0c0`] | A property library, versions | Nothing now. It is the reference if parties ever run without a common engine. |
| BPMN | Token game on a diagram | Safeness and soundness by exploration. 17 parallel branches took 790 ms [paper: [BPMN Analyzer 2.0](https://ceur-ws.org/Vol-3758/paper-11.pdf); [2311.05243](https://arxiv.org/pdf/2311.05243v3)] | BPMN Analyzer 2.0. [fbpmn](https://github.com/pascalpoizat/fbpmn) translates BPMN to TLA+ for TLC [code, `a43a26c`]. | Lanes name roles, but the analyzers ignore them. Versions. | The shape of fbpmn's TLA+ output: one generic module and one data module for each model |
| YAWL and the workflow patterns | Nets with the catalogued patterns; newYAWL has a colored-net semantics [paper: [p397](https://www.vdaalst.com/publications/p397.pdf)] | Soundness for parts of it | The patterns are a catalogue, not a tool | Versions | The resource patterns, as a checklist for roles: direct and role-based allocation, separation of duties, case handling, retain familiar [paper: [p250](https://www.vdaalst.com/publications/p250.pdf)] |

### Event calculus, TLA+ and temporal logics

| Candidate | States the library's properties | Decided automatically, and cost | Tools | Verdict |
|---|---|---|---|---|
| Event calculus | Facts that events start and end. The workflow paper uses it to run and query workflows in Prolog, not to verify them [paper: [Cicekli](https://scispace.com/pdf/formalizing-workflows-using-the-event-calculus-4lf6txb0ch.pdf)] | Queries on given events | None in Lean found | Not used. "Approved since the last hand-in" is the only pattern of it that the laws need, and temporal logic states it. |
| LTL over finite runs | "Before", "since" and "never again" directly. [LTLf](https://www.diag.uniroma1.it/~degiacomo/papers/2013/IJCAI13dv.pdf) is PSPACE-complete in the formula [paper]. The formulas here are small. | Linear in the product of the workflow's states and the formula's automaton [inferred, and matches the measurements] | [Lasso](https://github.com/verse-lab/Lasso): LTL, checked by a program that is proved correct in Lean [code, `221eed6f`] | **Chosen** |
| CTL | Adds "from here, some continuation" | Linear in the model and the formula [paper: p514 above] | No verified checker in Lean found | Not needed. Of the nine data-flow faults, two need nested branching. All other known entries are "every run" or "some run", and "some run satisfies P" is the failure of "every run satisfies not P" [inferred]. |
| TLA+ | Anything about states and steps | TLC explores all states | TLC, Apalache and TLAPS, all with activity in December 2026 | An output and a second checker, see below |
| LeanLTL | Finite and infinite traces in one logic [paper: [2507.01780](https://arxiv.org/html/2507.01780v1)] | No checker | [LeanLTL](https://github.com/UCSCFormalMethods/LeanLTL) | Not used |

**Property collections.** Dwyer and others give patterns (absence, existence, precedence, response) and
scopes [paper: [ICSE 1999](https://scispace.com/pdf/property-specification-patterns-for-finite-state-54kiobhf1o.pdf)].
Declare gives constraints over tasks, translated to LTLf [paper:
[BPM 2014](https://www.diag.uniroma1.it/~degiacomo/papers/2014/BPM14.pdf)]. Elgammal and others add resource
patterns, such as *performed by* and *segregated from*, and check with SPIN [paper:
[compliance patterns](https://scispace.com/pdf/formalizing-and-appling-compliance-patterns-for-business-5aknl5w4s5.pdf)].
That collection is the model for this library: named entries whose parameters are the names in the workflow,
each translated to a formula.

### Graphs and constraints

- **Acyclic graphs with constraint graphs.** One primary source with this shape was found: Arpinar and others
  1999, a workflow as a control-flow graph, a data-flow graph and constraint graphs [paper:
  [text](https://open.metu.edu.tr/bitstream/handle/11511/38640/10.1023a1008758612291.pdf), last part not read].
  It is a scheduler that locks or revalidates constraints while instances interleave. It verifies nothing in
  advance, and the author declares which activity preserves which constraint. An acyclic graph also cannot
  hold a review loop without unrolling it.
- **Who may do what.** Whether people can be assigned to steps under constraints such as "a different person"
  is the workflow satisfiability problem. It is NP-hard and fixed-parameter tractable in the number of steps
  [paper: [1205.0852](https://arxiv.org/pdf/1205.0852), [1904.07234](https://arxiv.org/pdf/1904.07234)]. An
  audit asks the opposite question: does the property hold for every assignment that the workflow permits?
  The model answers it by trying every way in which roles may be the same party [run].

**One run or several.** The language describes one run. Papers on several instances exist, and their
decidable cases have no usable tool [paper: [CEUR 3167-6](https://ceur-ws.org/Vol-3167/paper6.pdf),
[2112.14994](https://arxiv.org/pdf/2112.14994)]. Three cases need more than one run:

1. *Another run changes something shared.* The author declares the document as shared. The model then lets an
   outsider change it between any two steps. This covers any number of other runs of any workflow, because it
   assumes nothing about them. It can report a failure that the real other workflows never cause.
2. *A property names two runs*, such as "two runs never both deliver the same document". It is checked on two
   copies side by side. It says nothing about three.
3. *Fairness and starvation between runs* belong to the engine that schedules them. They stay with the
   allocator's own TLA+ model.

The first version contains none of the three. They extend the type and change no library entry [inferred].

### Lean languages and tools for agent workflows

| Tool | What it does | Why it is not the tool |
|---|---|---|
| [Veil 2](https://github.com/verse-lab/veil) [code, `d7f140a`] | Transition systems in Lean, model checking, temporal checks through Lasso, SMT proofs | Its commands work on one module at a time. A library here has to be a function of the workflow as a value. Its use of Lasso is the precedent. |
| [Lean4Agent](https://github.com/RickySkywalker/Lean4Agent) [code, `e6a78cb`; paper: [2606.06523](https://arxiv.org/pdf/2606.06523)] | YAML workflow to a typed graph in Lean, with structural checks | YAML is the source. No roles, no temporal library, no TLA+ or Spec Kit output. |
| [AgentProof](https://github.com/NordicAgents/AgentProof) [code, `784d66b`; paper: [2603.20356](https://arxiv.org/html/2603.20356)] | Extracts graphs from agent frameworks, checks structure and seven temporal forms | Not mechanically proved. No roles, versions or loop limits. |
| [AgentVerify](https://www.preprints.org/manuscript/202604.1029) [paper] | 23 LTL templates for agents | No roles, and no public code was found |
| [AgentRun](https://github.com/Parcha-ai/agentrun) [code, `5509713`] | Lean semantics of a workflow engine. Work inside a step is an unknown that the theorems quantify over. A corpus runs through the model and the real interpreter. | One engine's semantics, no property library. Both ideas are reused. |
| [Strata](https://github.com/strata-org/Strata) [code, `aea4281`] | A framework for defining languages in Lean | Useful for several interoperating languages. Lean's own syntax extension is enough for one [run: `Exp/Language.lean`]. |
| [spock](https://github.com/leostera/spock) [code, `11cc5f3`], P, Quint, Alloy, Dafny | Specification languages with checkers | No common object in Lean, no roles, no Spec Kit output |

### Spec Kit's data structure

Read in the fork that runs the workflows, [dzackgarza/spec-kit](https://github.com/dzackgarza/spec-kit) at
`f8845882`, under `src/specify_cli/workflows/` [code]. The fork differs from upstream in the executor, the
expression language and the shell step, and the differences were not reviewed, so claims hold for the fork.

- **A definition** is a mapping with `schema_version`, `workflow` (id, name, version, author, description,
  default integration and model), `requires`, typed `inputs`, `outputs` and a list of `steps`. A step has an
  `id`, a `type` and the fields of that type.
- **Step types**: `command`, `shell`, `prompt`, `gate`, `if`, `switch`, `while`, `do-while`, `fan-out`,
  `fan-in`, `workflow`, `init`, `slot`, `github`. The general definitions in `spec-kit/workflows` use `shell`,
  `if`, `gate` and `do-while` only. The research extensions also call other workflows (95 steps) and use
  `fan-out` and `fan-in` (9 steps each, some with four workers), `switch`, `while` and `command`.
- **A run** is a saved tree of steps with the phases ready, children, outputs, blocked and done. One function
  makes every transition and saves before it reports. The outcomes are completed, paused, failed and aborted.
- **There is no field for a role, a document or a version.** A gate records the option that was chosen and not
  who chose it. The files of a run carry no signature.
- **A loop that reaches `max_iterations` ends as completed.** In the probe a loop whose review never approved
  ran three times, the run went on and its status was `completed` [run]. The default limit is 10.
- **Expressions fail silently.** An unknown path is `None`, and a comparison of things that cannot be compared
  is false. So a misspelled step or result in a condition selects a branch without an error.
- **A gate stops the run on a rejection unless told otherwise.** `on_reject` is `abort` by default.
- **Only a gate checks its answer against declared options.** A `shell` or `prompt` step that answers `aproved`
  goes on, and the next `if` takes its other branch [run].
- **No step ends a run early as completed.** A failing step ends it early as `failed`, also inside an `if`
  [run: `spec-kit/early-end.yml`].
- **A `fan-out` item works on a copy of the results.** What a review inside the list answered is not visible after
  the list [run, by the independent review of this document].

The silent ones are properties of the target that the source language has to make impossible to hit by
accident. They are also why Spec Kit's YAML is an output and not the formal object.

### Is TLA+ enough?

**For checking, yes.** The experiment has three parts, and none of them is the finished back end.

- Seven laws, written by hand in one generic module, and three workflows given as data. TLC reports the two
  faulty workflows with a run each [run: `tla/Workflow.tla`].
- The proposed property language passed to TLC as data, with one evaluator. It gave the right verdict for the
  nine pairs of these workflows and three properties [run: `tla/Properties.tla`]. The third property, that every
  run ends, cannot fail on these three, so that verdict shows little.
- Two nested loops of 1000: 2,003,000 states in 11 seconds [run: `tla/Nested.tla`].

The experiment's module cut runs at a fixed length, let a run give up at any point, and did not vary which roles are the
same party. The tool's module ([`tla/WorkflowRun.tla`](../workflow-authoring/tla/WorkflowRun.tla)) counts the rounds of
each loop, gives up only where the workflow says so, and tries every way in which roles can be the same party [tool].

**As the authoring tool, no**, for these reasons.

- TLA+ is untyped. A misspelled role in the data is a value like any other and changes the verdict without an
  error. The Lean front end marks the misspelled word [run].
- TLC reports states of the module. The author's line has to be mapped back.
- TLC writes no other format. Spec Kit output would need a second translator from a second source.
- That the generic evaluator means what the library says is not proved by TLC.

So TLA+ is a back end, and TLC is a second, independent answer to the same question. It shares no code with
the checker in Lean.

### Can Lean decide the whole library?

Yes, with one proof for everything. The experiment defines one workflow type and its meaning, and proves two
theorems, for **every** workflow and **every** property of the property language [run: `Exp/Model.lean`]:

- `ask_holds`: if the check answers "satisfied", every run of the workflow satisfies the property.
- `ask_fails`: if it answers "not satisfied", the run that it returns is a run of the workflow and breaks the
  property.

Neither uses `sorry` or an axiom beyond Lean's three standard ones.

The first version of the type was reviewed independently, and it gave wrong reports: giving up did not end a
run, the library took the first listed result for the approval, one reviewer's approval hid another's
rejection, and the items of a list shared one document. The type was corrected and the theorems were proved
again. The corrected experiment gives the verdict that was expected for eleven workflows and ten properties,
with the author's line numbers in the breaking runs [run: `Exp/Cases.lean`]. They include these cases, an appeal
to an owner, a standard that changes during the work, and a step that no run reaches. The expected verdicts
were written by the author of the experiment, so this does not replace the acceptance test.

### What large limits cost

Measured on the corrected type [run: `Exp/Cost.lean`], unless marked. A property that speaks of every document or
role is asked as separate questions, because one automaton for all of them grows exponentially with their
number. In the first attempt, a list of 20 items did not finish for that reason. It now takes half a second for all five properties.

| Case | States explored | Time |
|---|---|---|
| One review loop of 1000, five properties | 2,004 to 6,014 for each | under 0.1 s for each |
| Two nested loops of 100, five properties | 41,008 to 164,038 for each | 0.2 to 1.5 s for each |
| Two nested loops of 1000, the largest in this repository, one property | 4,010,008 | 29 s, 1.0 GB |
| Loop of 100 in which two reviewers must both accept | 2,004 to 11,154 for each | 0.1 s for each |
| The same with four reviewers | 116,550 to 1,279,905 for each | 0.8 to 15 s for each |
| A list of 20 items, each with a review loop of 3 | up to 11,170 for each | under 0.2 s for each |
| A list of 100 such items | up to 275,850 for each | 3 to 8 s for each |
| Two nested loops of 1000 with counters forgotten, on a small hand-written machine | 10 | 1 ms |
| 3, 4, 5, 6 review loops of 3 attempts side by side, on a small hand-written machine | 898, 7,170, 57,346, 458,754 | 6 ms, 67 ms, 0.5 s, 7.5 s |

Long loops and lists are affordable. What multiplies the cost is the number of results that the workflow still
has to remember at the same time, and the ways in which roles can be the same party. **Once for every limit**: if
a loop's counter is forgotten and the loop may stop after any round, the model contains the runs for every limit
at once. "Satisfied" there means satisfied for every maximum. "Not satisfied" may be false for the declared
maximum and has to be checked with the counter. This is an optimization for later. It needs its own proof, and
"every run ends" cannot use it.

Work that runs side by side is what costs: about eight times more for each branch of this size. The general
workflows here have none. The research extensions do, so step 5 of the plan needs them.

### Sizes in the tool

Wall time of `workflow audit` for the first three entries, with four processor cores. The entries are answered at the same
time, and each has 60 seconds unless `--seconds` says otherwise.

With seven entries, lists of 10 and 30 items with a loop of 3 took 3.0 s and 8.7 s, no more than with three.

| Case | Time | Result |
|---|---|---|
| A list of 10, 30, 60 items, each with a review loop of 3 | 2.3 s, 8.7 s, 55 s | answered |
| A list of 100 such items | 105 s | all three "not finished" |
| A list of 10 items with a loop of 20 | 6.4 s | answered |
| A list of 30 items with a loop of 100 | 64 s | answered, only just within the limit |
| A list of 60 items with a loop of 100 | 80 s | all three "not finished" |
| A list of 30 items with a loop of 3, and a person who can deliver the item after the last rejection, so that L10 and L12 are broken | 20 s and 60 s, in two versions of this case on two machines | answered |
| A list of 3 items with a loop of 100, of 1000 | 4.5 s, 3.9 s | answered |
| A loop of 1000, then a loop of 10 around a loop of 1000 | 15 s | answered |

One to six seconds of this are the start and the elaboration of the file; for 60 items it is about twenty.

What grows is the audit, and the list is what makes it grow. The computing time of L1 alone is 0.03 s, 1.4 s and 20 s for 10, 30 and
60 items, which is about the fourth power of the number of items. Each item brings its own document and so its own
questions, each question goes through the copies of all items, and each situation carries what is remembered about all
of them. The maximum of the loop costs much less than the list: from 3 to 100 rounds, the time for 30 items grows by a
factor of 23, and from 3 to 1000 rounds the time for 3 items stays under half a second. The list of replay runs does
not grow in this way (63 runs for 30 items, 123 for 60).

The engines are slower than the audit on long lists. One run of 30 items, 128 events, takes Spec Kit 16 s. The longest
run of 60 items did not end within 100 s. TLC did not answer every question on 30 items within 100 s.

Compared with the workflow files in this repository: the largest `max_iterations` is 1000 (in `owner-sdd` and
`systemic-investigation`), the largest nesting is 1000 inside 10, and all other limits are between 3 and 100. The
literal lists have 2 and 4 items. These sizes are answered. The other lists, in the research extension, get their items
while the workflow runs, so the files don't say how long they become. An author has to declare a maximum. A maximum of
tens of items with a long loop inside, or of 100 items with a short one, is outside what the tool audits in its time limit today.
A list is audited as separate copies although its items are alike, so a proof that a few copies stand for all of them would remove this
limit. That is not part of the thin version.

## Design

Status: proposed by the agents that did the research, corrected after an independent review of the first version, and
accepted on December 25, 2026, by the agent that coordinates the work as the basis for the thin version. What the thin
version settled is worked in below.

It adapts existing parts: Lasso as the checker, the compliance patterns as the shape of the library, fbpmn's
split into a generic TLA+ module and data, and AgentRun's treatment of work inside a step as an unknown.

### How an author works

The author writes a file. The [README of the tool](../workflow-authoring/README.md) describes the language. This text is
one of its test workflows.

    workflow late_polish where
      roles author, reviewer
      documents design
      goal design
      steps
        at_most 3 times
          draft: author writes design
          review: reviewer judges design accepts approve rejects reject
        until review is approve
        if review is approve then
          polish: author writes design
          ship: author delivers design
          finish

One command audits it. No proof is written and no property is named in the file. The experiment had a larger library
than the thin version has. These are four of the ten lines of its report, with the line number, step and result of each
event [run: `Exp/Cases.lean`]:

    late_polish
      NOT satisfied   L1 nobody judges a document that they wrote (same party: author = reviewer)
          28 draft; 29 review = reject; 28 draft; 29 review = reject; 28 draft; 29 review = approve; 32 polish; ...
      NOT satisfied   L10 nothing is delivered before somebody accepted it as it stands
          28 draft; 29 review = approve; 32 polish; 33 ship; 34 finish
      does not apply  L9 after a standard changes, nothing written before is judged against it
      NOT satisfied   every run ends by finishing or giving up
          28 draft; 29 review = reject; 28 draft; 29 review = reject; 28 draft; 29 review = reject; 27 limit reached

The first fails because the file does not say that author and reviewer are different parties. The second fails
because the design is changed after its approval. The last fails because three rejections lead past the last
step. Another command exports the same workflow, in this state, to Spec Kit and TLA+.

There are three verdicts. *Satisfied* means that every run satisfies the property. *Not satisfied* comes with a
run that breaks it. The report looks for a run in which each loop has one or two rounds and each list at most two items
before it shows a longer one, and it names two roles as the same party only if no run breaks the property with all roles
apart [tool]. *Does not apply* means that no run contains what the property speaks about, so that a pass
that says nothing does not look like a pass.

What does not elaborate is what the language cannot express. The experiment marks each of these at the
author's word: a role, document or step that is not declared, a result that the step does not declare, a loop
without a maximum or with the maximum 0, a role that is kept apart from itself.

### The formal object

A workflow is one value of one Lean type. It holds no text that a check depends on.

- **Declarations**: roles, pairs of roles that must be different parties, documents, the documents that exist
  before the run with the role that supplied them, and the goals (documents that a finished run has delivered).
- **Steps**, each with the line where the author wrote it.
  - *Write* a document. The author can declare results that say that the attempt did not succeed. Such an attempt may
    have changed the document, so an earlier acceptance no longer covers it, but it is no answer to a rejection.
  - *Judge* a document, against a standard if there is one. The author declares which results accept and which
    reject. No check reads the word or its position. A judgement can be declared an appeal from an earlier one.
  - *Answer* with declared results. This covers a check by a program, a decision by a person and any other
    question.
  - *Deliver* a document, by a role. An attempt that did not succeed delivers nothing.
  - *Finish* and *give up*. Each ends the whole run wherever it stands.
- **Structure**:
  - sequence;
  - choice on a condition over the latest results of earlier steps, with "and", "or" and "not";
  - a loop with a maximum and an exit condition. Ending at the maximum is an event of its own;
  - repetition over a list with a maximum. Each item has documents of its own. It is elaborated into one copy of
    the body for each item, behind the question whether there is another item, so it needs no meaning of its own.
- **References are typed.** A reference to a role, document, step or result is an index into the declarations,
  so an object with a dangling reference does not exist. A condition that asks a step for a result that the step does not
  declare cannot be written down either [tool: `tests/language.lean`]. Names are kept only to print them.
- **Instructions for whoever performs a step** are text. The type marks them as text that no check reads, and
  the back ends pass them on.
- **How a step is performed** (which program, model or person stands for a role) is a separate binding for each
  back end. The same workflow can then run elsewhere, and the type is not shaped by Spec Kit. The binding can name another
  performer for a single step, and it holds what only the engine knows: time limits, the inputs of a run, the title.

Structure is kept, because Spec Kit is structured and a graph would have to be turned back into blocks.

**Later, for step 5 of the plan:**

- *A workflow inside a workflow.* It is a value, so it is included by inlining with its roles and documents
  replaced. Its finish and give up then end only the included part and become a result that the caller can test.
  The audit covers the whole. The research extensions use this most.
- *Parallel branches*, with the measured cost in the report. The meaning is every interleaving of the events.

### What a run is

A run is a sequence of events. A state is the rest of the work, the latest results that the rest can still
read, and which party stands behind each role. An event has its step, kind, role, document and result, and
whether the result accepts or rejects. Every position of a run is an event: moves that are not events are
skipped, and this is proved [run: `start_quiet`, `step_quiet`]. Three choices are left open, and the check
covers all of them:

- each step returns any of its declared results, which includes how many items a list has;
- the same party may stand behind two roles unless the workflow declares them apart;
- a loop runs any number of rounds up to its maximum that its exit condition allows.

Versions need no numbers. "Accepted as it stands" means that no write of the document came after the acceptance.

**Two assumptions** are printed with each report.

1. *A step that starts returns one of its declared results.* If a step crashes, the run stops early. A property
   that says something never happens still holds for the part that ran. A property that says something does
   happen, such as "every run ends", does not cover that case.
2. *A role is one party for the whole run.* If a new party takes over a role in each round, a party could write
   in one round and judge in the next, and the audit would not see it. Whoever binds the roles has to keep to it.

### The property language and the library

A property is a formula of linear temporal logic over these events. Its atoms are event patterns: "a judgement
of document *d* that accepts, by whoever stands behind role *p*". "Next" means the next event. A property says
"every run", or "some run", which is the failure of "every run satisfies not P". For "some run" a pass can show
the run. A failure has none to show, and the report names the line that is never reached.

A **library entry** has a name, a sentence that says what it means, and two functions from any workflow to lists of
formulas. The first list says when the entry applies: when some run satisfies one of them. The second list is the property:
every run satisfies all of them. Each formula is asked by itself, because one automaton for all of them grows exponentially
with their number. The functions read their parameters from the declarations: every
role, every document, every judgement with its standard. So an entry applies to a workflow that is written later,
and an entry that is added later applies to the workflows that exist.

- *A new workflow* costs no proof and no change to the library.
- *A new entry* costs its formula and no proof, because the two theorems cover every formula. What must be
  reviewed is whether the formula says what the sentence says. Each entry therefore ships with small workflows
  that satisfy it, break it, and fall outside it. One of them has more than one reviewer, and one has more than one
  document, because an entry that says "somebody accepted" without naming the document is satisfied by the acceptance of
  another one.
- *A new kind of step* costs work: the type, its meaning, the one proof that steps make progress, and each back
  end change.

A few entries are about the text of the workflow and not its runs, such as "every judgement names a standard" (a
decidable statement about the object). The report shows them in the same table.

**Is anything useful left out?** Properties about time in hours, about probabilities, about what a document
says, and nested branching ("from every point some continuation...") are outside. The first three are not data
that a workflow declares. The last was needed by two of the nine data-flow faults and by none of the formulas
below. Counting is possible for small fixed numbers only ("at least two acceptances").

### The laws as the first content

The [laws of the agent workflows](workflow-laws.md) are the candidates. L1, L10, L11, L12, L16 and L17 are in the tool [tool]. The entries
marked [run] exist in `Exp/Library.lean` and gave the expected verdicts. Their formulas are fixed when an entry is added
to the tool, with the cases that its row names.

| Law | In the library |
|---|---|
| L1 nobody judges their own work | [tool] After a party writes a document, that party never judges it. Writing includes supplying it before the run. |
| L2 separate reviewer | Partly [run]: after a party judges a document, that party never writes it. Who chooses and briefs the reviewer is outside. |
| L9 the standard is fixed before the work | Partly [run]: after a standard changes, no judgement against it before the document is written again. That the author of the work does not write its standard is a second entry. |
| L10 the burden is on the claimant | [tool] A document is not delivered before somebody accepted that document, and after each write of it not before somebody accepts it again |
| L11 a verdict covers what was examined | [tool] After a role accepted a document and the document or its standard changes, that document is not delivered before that role accepts it again |
| L12 a verdict binds | [tool] After a judgement rejects a document, that document is not delivered before it changes or is accepted in a declared appeal from that judgement. Another reviewer's acceptance does not count, and neither does the same reviewer's acceptance of unchanged work. |
| L16 bad news is reported | Partly [tool]: a run that finishes has delivered every goal, each by name (L16), and every other run gives up openly (L16b). What a report leaves out is outside. |
| L17 admitting failure | Partly [tool]. After a loop ends at its limit: for each judgement that the loop's exit condition reads and that last rejected its document, no finish before a judgement accepts that document. It does not apply to a loop whose exit condition reads no judgement. The formula in the experiment named no document, so any acceptance after the limit satisfied it. The test workflow `half_done` shows the difference: the loop gives up on one document, another one is accepted afterwards, and the run finishes. It is reported as not satisfied. Whether giving up costs less is not a property of runs. |
| L3 the reviewer examines the whole, L4 no hearsay | Partly: a judgement names the document itself. What the reviewer reads is outside. |
| L8 every attempt counts, L5 every entry shows its maker, L7 append-only, L18 only the registry writes | Hold in the model by construction. In a real run they are a property of the back end, see below. |
| L13 no self-granted power, L15 exceptions | Need steps that grant and waive. Added to the type when a workflow needs them. |
| L6 no back channels, L14 nobody above the laws | Not properties of a workflow's runs. The report says so. |

Every entry was read again for the fault that L17 had. The others name the document: L10 and L11 the one that is delivered,
L12 the one that was rejected, L16 each goal, and L1, L2 and L9 speak of one document throughout.

### What each back end must preserve

A back end maps a workflow to a file. It must preserve this: **the sequences of events that the file allows are
exactly the runs of the workflow.** What it cannot represent it lists in the export report. It never drops
anything silently.

**Spec Kit.**

| In the workflow | In the file | What the export report says |
|---|---|---|
| Judge, answer, by a person | `gate`; the declared results become its options, and `on_reject` is always written, because the default stops the run: `skip`, or `retry` if the binding keeps the question open on `reject` | |
| Write, judge, answer, by a program or an agent | `prompt` or strict `shell`, followed by a check that fails the run if the answer is not a declared result | An undeclared answer ends the run as `failed` |
| Choice | `if`, with a condition that the exporter builds from typed references | |
| Loop with a maximum | `do-while` with `max_iterations`. The exporter always writes the maximum. | Spec Kit ends a loop at its limit without an error. The workflow's own next step decides what happens. |
| Repetition over a list | The copies, one after the other, each inside an `if`. `fan-out` is not used, because it hides the results of the items. | The size of the file grows with the maximum |
| Give up | A `shell` step that says why, if the author wrote it down, and fails, which ends the run where it stands | Spec Kit shows `failed`, as for a crash. The recorded outcome tells them apart. |
| Finish | The end of the file. Where it stands earlier, everything after it is put behind an `if`. | |
| Role | A label in the step id and message | Spec Kit does not check who answers |
| Roles kept apart | Nothing | Spec Kit does not enforce it. The verdict assumes it. |
| Version of a document | A digest that the step records, when the binding names a file | Without a file, versions are not recorded |

Failing in place to give up, and the check after an answer, were tried in the engine first [run:
`spec-kit/early-end.yml`]. The guard after an early finish, also inside loops, and the copies for a list work there too, as
the table says [tool].

What Spec Kit cannot enforce, a clerk can: a program that is given the workflow, accepts only a move that the
workflow allows next, and records who made it. This repository has a clerk for two uses. Generating it from any
workflow is a later back end, and the thin version does not include it.

**TLA+.** One generic module says what a run is, one evaluates the property language, and the exporter writes
only data. A TLA+ file is therefore readable, and the generic modules are reviewed once.

**Others** (a diagram, BPMN, a net for the soundness tools) are further functions from the same object.

### How a back end is trusted

Three ways were compared.

| Way | Gives | Costs |
|---|---|---|
| Proof in Lean that the exporter preserves runs | Covers every workflow, but against a Lean model of the target, which itself has to be believed | [chisel](https://github.com/toiroakr/chisel) does this for TypeScript to TLA+ [code, `61f7875`]. For Spec Kit it needs a model of a Python engine that changes. |
| Tests that run the exporter's output and compare | Finds mapping errors, in the real engine, for the workflows tried | Small. Cedar and AgentRun do this [paper: [2407.01688](https://arxiv.org/pdf/2407.01688)]. |
| A check of each exported file | Covers exactly the file that will run | Small for one file. It is repeated at each export. |

**Chosen: the third, with the second when the exporter changes.** For Spec Kit, an export is replayed in the real
engine. Simulated performers give the answers of chosen runs of the workflow, and the engine's event sequence
must equal the run. The chosen runs take, from every situation that a run can reach, each result of the next step, so also
each early end and each loop to its limit, and each breaking run in the audit. Loops are replayed with a maximum of at
most three, and the declared maximum is compared in the file. Whether the comparison notices an error was tried with
damaged exports: results swapped, a maximum dropped or changed, a guard removed, steps exchanged
[tool]. In a sweep that was run once, every single change of a result, a connective or a negation in the conditions of fourteen
exports was made, 98 in all. The comparison noticed each one. For TLA+, TLC must give the same verdict as Lean for each pair where it finishes.

**What stays trusted:**

- Lean's kernel for the two theorems, and Lean's compiler, because the check runs as compiled code;
- that the formula of an entry says what its sentence says;
- that Spec Kit treats the paths that were not replayed like those that were;
- in a real run, that the performers are who the binding says, wherever no clerk checks it.

If a check does not finish, the report says "not finished" for that pair. It gives no verdict.

### What was considered and not chosen

- **Spec Kit's YAML as the source.** It has no roles or versions, its conditions are strings, and errors in them
  select a branch silently.
- **TLA+ as the source.** See [Is TLA+ enough?](#is-tla-enough).
- **A workflow net as the formal object.** It would lose the block structure that Spec Kit needs and still need
  data for roles and versions.
- **Building on Veil.** Its unit is a module with its own commands. Its checker, Lasso, is used directly.
- **The draft on `work/typed-workflows`.** Its conditions, commands and environments are strings, each property is
  proved for each definition, and its exporter imports every program's proof. Its cases stay useful as tests.
- **A property as a precondition of elaboration.** It would make the tool a gate, against requirement 6.
- **A property language without "next".** It was in the first version, to make formulas independent of moves that
  are no events. The review showed that this fails for "until". Now every position is an event, and "next" is safe.

### Limits and risks

- Lasso is young and pinned to Lean 4.36.0. The tool follows its toolchain in a package of its own, apart from the
  Mathlib projects. If Lasso is abandoned, its Apache-2.0 source is kept in a fork, or TLC remains as the checker
  without the proof.
- The number of ways in which roles can be the same party grows fast: 2, 5, 15 and 52 for two to five roles. Only
  roles that a property compares need to be varied, and that saving needs its own proof.
- A list is copied for each item, so the object and the Spec Kit file grow with the maximum. Lists of tens of items are at
  the limit of what the tool and Spec Kit can do, see [the sizes](#sizes-in-the-tool).
- Parallel branches multiply the states. They are added only with their measured cost in the report.
- The verdict is about the workflow and not about the work. A reviewer who approves without reading satisfies
  every entry.

### The thin version

One Lean package with the type, the language, two entries (L10 and L12), the audit command and the two
exporters. Two workflows: `design_review` (a review loop that ends by delivering or by giving up) and
`panel_or`, in which two reviewers judge and one acceptance is enough, against the other's rejection. The second
ends early and breaks L12, not L10. It is finished when the report is right for the four pairs, both workflows run
in Spec Kit with the replay, TLC agrees on the four pairs, and a third entry (L1) is added and asked without a
change to either workflow. The other workflows of `Exp/Cases.lean` become its tests, because a workflow with one
reviewer and no early end would have passed with the faults that the review found.

Status: built, on December 25, 2026, in [workflow-authoring](../workflow-authoring/README.md). By the tool's own checks it meets
this end condition: the report is right for the pairs, every exported run is the same in Spec Kit, TLC gives the same
answers, and L1 was added without a change to a workflow [tool]. The expected reports were worked out by the tool's author,
so this did not replace the acceptance test. The coordinating agent made that test on the same day with
five workflows of its own. It reports that every verdict and every export was right. Step 5 has begun.

### The first real workflow

`writing` is the workflow for new prose and for reviews of prose. It is one of the shared workflows in use, and it was chosen
because it has what most workflows of this repository share: a loop with several exit conditions, an independent review,
programs that commit and push between the steps, and a clerk that reads the run. It is written in the language in
[workflows/writing.lean](../workflow-authoring/workflows/writing.lean). Nothing that runs was switched.

**What the language could not say.** Each item was decided by one question: does a verdict depend on it? If it does, it
belongs in the language. If only the engine needs it, it belongs in the binding. If it is about what happens while a step
is performed, it stays inside the step.

| In the workflow in use | Decision | Now |
|---|---|---|
| An author answers `not_done`, or a delivery comes back with an open obligation | Language. L12 has to know that a failed attempt is no repair, and L10 and L16 that a failed delivery delivers nothing. | `writes DOC succeeds A fails B`, and the same with `delivers` |
| Each early end has a name, by which the clerk recognizes it, and a sentence that says why | Language. The ends are steps of the workflow. No verdict reads the sentence. | `NAME: give_up "TEXT"` |
| Commits, pushes and other bookkeeping are done by several commands of one program | Language as it was: a role `clerk` that answers. Binding: a command for each step. | `STEP is program "..."` |
| Programs print a record that later programs read, have their own time limits, and need to know the run | Binding | `json`, `timeout N`, `WORKFLOW_RUN` |
| The assignment is typed in at the start and shown with each question | Language as it was: a document that is given. Binding: where it comes from. | `DOC is input "QUESTION"` |
| Inputs that no step reads, for blocking and for a successor run | Binding | `more inputs` |
| `reject` at a question leaves it open | Binding. The workflow does not see it. | `reject asks again` |
| Name, version and description | Binding | `title`, `version`, `about` |
| The author types in the reviewer's verdict, and a program checks it against the register | Inside the step. The language says that the reviewer judges, which is true only as long as the clerk refuses an answer that is not in the register. | Unchanged. The report says that Spec Kit does not check who answers. |
| At the review and at the delivery the author can also answer `tasks_appended` for a gap that they found themselves | Inside the step. It counts as a rejection, or as a delivery that did not succeed, which is the careful reading. | |
| At the end a program evaluates two sentences about the finished run in the engine's own records | Inside a step, the last one before `finish`. The audit answers such questions for all runs before the first one starts. The program checks one real run against the records, which the audit cannot do. | A command of the step `conclusion` |

Nothing in the workflow was left without a place. The words `succeeds`, `fails` and the named `give_up` are the only
additions to the language itself.

**The audit.** Six entries are satisfied: L10, L11, L12, L16, L16b and L17. One is not:

    NOT satisfied   L1 nobody judges a document that they wrote
        10 work_unit_is_given; 13 intake = draft; 20 read_skills = skills_read; 47 guard_commission_write;
        48 write = written; 57 git_commit_write; 58 git_push_write; 59 compare = converged; ...

In the step `compare` the author reads their own text against the assignment and answers `converged` or
`tasks_appended`. The loop ends only if this answer accepts, and the last step of the run states it as a guarantee: "The
last text converged against its sources". That guarantee rests on the author's own word. The delivery does not rest on it
alone, because the independent review has to accept each version as well (L10 and L11 hold, and the reviewer is a
party of its own). The finding is recorded here and not repaired. A repair is a change to the workflow: either another party
compares, or the step only records that the author has read the text again, and the guarantee no longer speaks of
convergence.

**The export and the file in use.** `check/in_use.py` played all 30 runs of the comparison through both files in the real
engine, with a stand-in for the one program that they call. The two ask the same questions in the same order with the
same options, make the same 246 calls with the same arguments and variables, fail with the same messages and end the
same way. The inputs, the time limits and the maximum of the loop are the same. A changed variable, condition or message
in one of the files is caught. This is what differs:

- The export has three steps more: `work-unit-is-given`, `limit-reached` and `finish`. They print a line.
- The branches and the loop have ids that the exporter makes, such as `h1__if` and `limit-reached__loop`. No program reads
  the old ones.
- Commit and push stand after the branch for `not_done` and not in a branch for `written`, and the delivery stands inside
  the branch of the review. The runs are the same.
- The questions open with the input, the step, the role and the document, and the sentence about `not_done` at `write` is
  the exporter's.
- The author's name in the file.

**What a switch needs.** The file in use is generated from its definition, its digest is in the manifest, and the checks of
the invariants read the definition. The clerk runs the file and finds its steps by their ids, which are the same. So the switch
is one change that makes the generator take this file from the export, and that moves the checks which read the
definition, or drops those that an entry of the library now answers. It has not been made. Not tried: the export with the
real program instead of the stand-in.

**For the next workflows.** Most of what was missing was in the binding, and it is shared: the other workflows call the same
program in the same way. What this workflow did not need and others do is listed under "Later" in
[the formal object](#the-formal-object): a workflow inside a workflow, and branches that run side by side.

## Relation to existing work

- The plan to prove statements about each program ([PLAN.md](../spec-kit/workflows/formal/PLAN.md)) and
  the [list of invariants](../specs/051-workflow-invariants/spec.md) are superseded as plans. They remain a
  source of failure cases and candidate properties.
- The branch `work/typed-workflows` holds a draft design from before this decision. It is one candidate in
  the comparison, not the starting design.
