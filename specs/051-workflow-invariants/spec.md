# Feature Specification: Invariants of the agent workflows

**Feature Directory**: `specs/051-workflow-invariants`

**Status**: The list of invariants is complete as a first derivation and **has had no
independent review**. The failure classes are in [failure-classes.md](failure-classes.md);
the invariants with their marks are in [invariants.md](invariants.md) and
[invariants.tsv](invariants.tsv). What closes each breach of a law is in
[breaches.md](breaches.md). The first units of work are in
[tasks.md](tasks.md); most open entries have none yet. The register is checked: see "The check".

**Owner**: [#158](https://github.com/dzackgarza/ai/issues/158), requirements R1 to R6.

## The laws

The invariants serve the [laws of the agent workflows](../../docs/workflow-laws.md), which
state the threat and the plain rules that answer it. The column `law` of the
[list](invariants.tsv) names the laws that each entry serves, or `program` for ordinary
correctness of one program, such as a file format or a loop that ends. The check refuses an entry
that names neither, and a law that no entry serves.

- An entry `L1-01`, `L2-01`, … states a law itself: no gate of a workflow breaks it. It is false as
  long as the [computed list of breaches](../../spec-kit/workflows/breaches.tsv) has a row for the
  law, also a row `unjudged`. L7, L14 and L16 cannot be read off one gate and have no such entry.
- The further entries `L1-02`, … state what the first cannot: the clerk, the environments of the
  roles, and who judges a definition.
- The other entries were derived from the programs, before the laws were written. Their law was
  assigned later, by reading the opening of each of the 368 entries about evidence, authority,
  review, records or results. The rest have `program` by rule, among them the 88 cells of the
  phase table (`kind` = `cell`). Whoever finds a law in one of them corrects the column.

## What the owner requires

Issue 158 holds R1 to R6. The requirements for the laws are kept in the coordinator repository as
W1 to W19. This table says which law and which entries cover each one. "Stated" means that the
documents say it and that no program can check it.

| Requirement | Laws | Entries |
| --- | --- | --- |
| W1: an account of one's own work is never evidence | L1, L2, L4, L10 | L1-01, L4-01, L10-01, W3-019 |
| W2: a reviewer makes an independent record, and the reviewed or supervising party never relays the verdict | L2, L4, L5 | L2-01, L2-02, L4-01, L5-01, W3-020 |
| W3: the workflows are a behavioural system whose members are the threat | all | each entry `Lk-01` |
| W4: plain laws first, then the formal ones; a definition that breaks a law is refused | all | L1-02, and the check of new breaches in the build (enforced) |
| W5: no agent writes a file of the formal record | L18 | L18-01, L18-04 |
| W6: each workflow specifies its intake forms | L18 | L18-04, L16-01, L17-02 |
| W7: a program checks a form against its schema and files it, behind a real barrier | L18, L5 | L18-05, L18-06, L5-02 |
| W8: the threat is a well-meaning member that takes the easiest accepted route | L17, L10 | L17-01, L17-02, L10-01, L1-02 (design answers 1 to 3) |
| W9: a foreign page among the filed ones is never accepted | L18, L7 | L7-01, L7-02 |
| W10: the human cases stay in the formalization | all | stated: one case for each law |
| W11: members are nondeterministic and can be irrational | all | "Where a proof assumes a member that obeys" below |
| W12: the software is the only author of formal records, by standard means | L18, L7 | L18-01, L7-01, L7-03 |
| W13: only the clerk can make the clerk's signature | L18, L5 | L18-02, L18-03, W3-002 |
| W14: one secret, kept from almost all agents, without reliance on permissions of an agent harness | L18 | L18-02 |
| W15: use the standard mechanism before you invent one | L9, L14 | L9-02, L1-02 (design answer 4) |
| W16: the secret lies outside the repositories of the workflows, with a log | L18 | L18-02 |
| W17: agents work in an environment that shows only what the task needs | L6, L13, L2 | L6-02, L2-02, L14-03 |
| W18: a user of the operating system for each role | L5, L18 | L5-02, L18-02, L18-06 |
| W19: a program uses the secret for a user who cannot read it | L18 | L18-06, L18-03 |

## Where a proof assumes a member that obeys

A member is an arbitrary choice among the acts that its position offers. A theorem that needs "the
agent does what the brief says" is a statement about a machine and not about the workflow. These
places of the present proofs need it, or read as if it were proved. None of them may be cited as
the reason why a law is kept. "Progress" means that the theorem says what happens if members go on
with the work; it is of use only with a program that observes when they do not.

| Place | What it assumes of the members | What it can be used for |
| --- | --- | --- |
| `formal/Obligations.lean`, `cannot_skip` | Nothing, but it reads as more. A successful run passed the gate. That the work was done is not in the statement. | The order of gates. The truth of what a gate accepts is L1-01, L4-01, L10-01. |
| `formal/Completion.lean`, `Successful` | Some member exists whose answers lead to success. | A definition that nobody could finish is refused. It says nothing about the usual member. |
| `formal/FlowProof.lean`, `read_provenance` | Nothing. It names the last writer of a value, not whether the value is true. | Where a value came from. |
| `formal/Ordered.lean`, `progress`, hypothesis `responds` | While work remains, the member makes a legal request, and it refuses only a finite number of times. | Progress |
| `formal/Fleet.lean`, `live` and the later variants, hypotheses `fair`, `available`, `resolved`; emitted by `Emit.lean` | Each run that can go on is served, an actor is there, and each blocker gets resolved. | Progress |
| `formal/Fan.lean`, `eventual`, hypothesis `fair` | A batch that can move moves. | Progress |
| `formal/Supervision.lean`, `no_starvation`, hypothesis `Adequate` in four rounds that follow each other | The provider delivers, the worker applies the message, and the check accepts the result, each time at once. | Progress |
| `formal/Refinement.lean`, `fair_iff` | The same fairness, in both models. | Progress |
| `allocator/Allocator.tla`, line 158 | An agent completes and states each unit that stays completable (strong fairness), and a planner plans again (weak fairness). | Progress |
| `openmath-cycle/DeadHold.tla`, line 71 | The repair frees the space or says truthfully that it is blocked, and each lane goes on. | Progress |
| `openmath-cycle/OrderedSystem.tla`, line 86, and `Orchestrator.tla`, line 162 | In each round each member answers, and a repair succeeds: the member is a machine with a fixed next state. | The order of rounds |
| `formal/Evidence.lean`, `Discharge.lean`, `Collect.lean`; `Assurance.lean`, line 603 | Identities and observations are authentic. No program authenticates them. | Only after L5-02 and L18-02 hold |
| Each gate with a row for L5 or L10 in the list of breaches | The chosen result is true. | Nothing, until the row is gone |

`formal/Clerk.lean` makes no such assumption: its agents do any sequence of the acts that their
environment offers. Its assumptions concern the machine: the key is not readable from their
environments, and the operating system keeps users apart as documented.

## Problem

The workflows were moved to Lean so that the recorded failures could not occur
again. They occur again. [failure-classes.md](failure-classes.md) groups 853
records into 40 classes; 20 classes occurred again after a theorem, a register row
or a Lean port was recorded for the program in question.

The cause is measurable in the source at `2a8371d1`. The register
`spec-kit/workflows/formal/Assurance.lean` has 115 rows. The call closure of each
`flow` subcommand was computed from the compiled definitions and compared with the
functions that each cited theorem is about. For 49 rows no cited theorem is about a
function that `flow` calls. For 25 more rows only the generator of the YAML
definitions calls it. The guards that refuse a run (`bind`, `releaseUnit`, the order
check, `planCheck`, the push check, `reclaim`) are IO functions without a theorem.

## Proof status

Each invariant is marked **proved** or **open**. An open entry has one reason.

| Mark | Reason | Meaning |
| --- | --- | --- |
| proved | | A theorem states the whole entry about a function that the live program calls, and the program tests each hypothesis before the decision. |
| open | part proved | A theorem about a live function states only a part of the entry. |
| open | model only | A theorem states it about a definition that no running workflow evaluates, or with a hypothesis that the program does not test. |
| open | false | A reachable state of the present program is a counterexample, which the entry gives. |
| open | not-stated | No theorem states it, and no counterexample is known. |
| open | assumption | It is a fact about the world outside the program. The entry names the mechanism that observes or enforces it, or states that there is none. |

A mark is evidence only with its method: "run" (the program was executed on the
state), "read" (the source was read) or "computed" (the call closure).

## The check

`just check-invariants` refuses a mark that has no proof behind it. The check is part of
`just check-workflow-definitions`, so CI runs it. Its rules are in
`spec-kit/workflows/invariants/Coverage.lean`:

- A constant is **live** if the executable `flow` reaches it, or if it belongs to the
  generator that `flow workflows check` runs. Compiled definitions decide this, not names.
- A theorem of the register's column "running program", and each theorem in the column
  `proofs` of the list, must be about a live function, and may use only the axioms
  `propext`, `Quot.sound` and `Classical.choice`. `sorry` is an axiom outside that set.
- Each entry names the laws that it serves, or `program`, and each law has an entry.
- An entry is `proved` if and only if its column `proofs` names at least one theorem.
- `spec-kit/workflows/invariants/Goals.lean` holds the statement that the planner fixed for
  an entry, as `OpenMath.Goals.<ID>`. The proof is `OpenMath.Invariants.<ID>` in
  `Invariants/<ID>.lean` and must have exactly this goal as its type, so a worker cannot
  weaken a statement.

The check cannot decide whether a statement says what its entry means. That is read by the
planner who writes the goal and by the reviewer of the entry.

`just check-invariants W5-031` checks one entry and builds only what it needs.
`just record-invariants` enters accepted proofs in the list and refreshes the counts.

## The search for missing entries

The list names what somebody thought of. The review units ask the opposite question: each has one source
file, and for each function that no entry about this file names, its table in `reviews/` gives the entries
that cover it, the reason why nothing depends on it, or a new property. `just check-review NAME unnamed`
prints these functions and checks the form of the table; a second agent reads the rows. After a table has
landed, `just record-invariants` enters its new properties as `R-001` and so on. Their column `merged_from`
names the row of the table, so a second run enters nothing twice. A new entry has no unit yet: the planner
gives it one, or a goal and a proof.
