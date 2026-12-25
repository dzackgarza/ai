# Draft: a typed authoring form for workflows

Status: stopped before any code, because the goal was reset to research first and then a general
tool for authoring workflows. This file is material for that work, not a plan in force. The Lean
statements below were **not compiled** and nothing here is proved unless a module is named for it.

## What an authoring tool has to give

An author writes a workflow in a formal language, runs one check, and is told which law fails at
which step. A workflow that passes has every law on every run, with no new proof. Only a new
command brings a proof obligation: its contract, once. Prose is display text; nothing is decided
from it. The answers of agents are arbitrary in every theorem.

## What exists and can be reused

Read in `spec-kit/workflows/formal` at 5ae63ba3.

| Module | Content |
| --- | --- |
| `Machine`, `Progress`, `Control`, `Execution` | Structured programs (`Code`: sequence, gate, shell, halt, branch, bounded loop), their next-state relation `Next`, and traces. `Execution.invariant` lifts a property that `Next` keeps to every replayed run. General; nothing in it belongs to one workflow. |
| `Paths` | `Promise.held`, a decidable analysis of a program, and `conclusion`: what it accepts holds at the end of every run that ends without a halt, for all answers and all outputs. This is the pattern "check on the value, one theorem that the check implies the property". |
| `Clerk` | An append-only log with `World` and `Step`; `approved_by_reviewer`, `approval_covers_work`, `no_self_approval`, `only_filed_accepted`, `Step.adds`. Assumptions are named: `Unforged`, `Distinct`, and that `Step` describes the environment. |
| `Author` | `Instruction` and `Workflow`, the structure of a Spec Kit workflow, and the JSON document made from it. |

## What is wrong with the present form

- `Shell.run` is a string, and `Code.shell` keeps only the id and `strict`. The machine lets any
  output follow it, so no property of the record or of what is published can be stated of a run.
- `Gate.conduct` is a declaration by the author beside the text. The laws in `Laws.lean` judge the
  declaration, not a run.
- `Env` maps strings to strings, and conditions name step outputs by text.
- The laws are checks on each definition with a ledger of accepted breaches, not theorems about
  every workflow.
- A new workflow needs edits outside its own file (the hand list `catalog` in `Generate.lean`).

## Proposed form

- `Command`: an inductive type with one constructor for each program step and typed arguments.
  The text for the engine is computed from it, and the program parses its arguments back into it
  (theorem: `parse (text c) = some c`).
- A gate names who answers, the form, and what each answer allows. Evidence has no constructor
  that an author or an agent can use: it comes only from a command's result or a clerk's entry.
- State: the run of the existing machine together with a world, the clerk's log, the present
  digest of each reviewed work, which check passed on which revision, and what is published.
- Next: the existing `Next` on the run, and on the world the contract of the step's command. A
  refusal changes neither `passed` nor `published`. At a gate the works may change arbitrarily.

```lean
structure Society where
  log : Laws.Log
  work : String → String
  passed : List (String × String)
  published : List String

abbrev Contract := Society → Option Result → Society → Prop

def Command.contract : Command → Contract

inductive Moves (w : Workflow) : Run × Society → Run × Society → Prop

def Reaches (w : Workflow) (env : Env) (s : Run × Society) : Prop
```

`Moves` projects to `Next` on the first component, so the theorems on runs carry over. `Reaches`
starts from an empty record and takes any number of moves.

Three laws as statements (numbers of [the laws](../../docs/workflow-laws.md)):

```lean
theorem nobody_judges_own_work (w : Workflow) (ok : w.lawful = true) (h : Reaches w env (r, s)) :
    ∀ p ∈ s.published, ∃ e ∈ s.log, e.role = .reviewer ∧ e.subject = p ∧ e.verdict = some true

theorem burden_on_the_claim (w : Workflow) (ok : w.lawful = true)
    (h : Reaches w env (.active ⟨[], out⟩, s)) (complete : out "$failed" = "") :
    ∀ c ∈ w.acceptance, (c, s.work c) ∈ s.passed

theorem verdict_binds (w : Workflow) (ok : w.lawful = true) (h : Reaches w env (r, s))
    (against : ∃ e ∈ s.log, e.subject = p ∧ e.verdict = some false) (fresh : p ∉ s.published)
    (more : Moves.star w (r, s) (r', s')) : p ∉ s'.published
```

`verdict_binds` follows from three facts: the log only grows, `judge` never approves a subject with
an adverse verdict, and a publishing command refuses a subject that `judge` does not approve. If a
command checks the evidence itself at the moment it acts, the law needs no analysis of the steps
before it. Otherwise `lawful` has to show that the evidence step stands on every path after the
last change, and the law still fails if the work changes between the check and the act.

Three definitions that the check has to refuse, each for its own law: the author's gate stands as
the review (L1); a run completes on an answer word with no command result (L10); a step that asks
for the review is not strict, so the run goes on after an adverse verdict (L12).

Laws that are no property of a run: L14 (who may change the clerk and the definitions) and L6 (no
back channels) are kept by the operating system and the repository; L17 (admitting failure is
cheap) is a check on the answers that a gate offers; L16 can be stated only of the fields of a form.
"The run gets done" depends on agents and belongs in no law.

## Known gaps between the programs and these contracts

- `Contribution.publication` asks the register again only at the steps of two gates,
  `audit-contribution` and `independent-review`. Every other `stage push` publishes without it.
- `Decompose` writes and publishes the task list after the review of the decomposition. The
  published commit is not the reviewed subject, so L11 cannot be stated for it as it stands.

## The steps that the 16 workflows use

251 shell steps, 182 branches, 111 gates, 27 loops, as counted in the generated files at 452ea884.
77 shell steps only print a reason and stop. Nearly all others call one program:

- `stage`: commit, push, guard-commission, prepare-focused, validate-tasks
- `review`: prepare, consume, capture, check-plan, freeze, published, complete, review-issue,
  review-bind, premises, obtain, complete-mathematical
- `observe`: reviewed, published, retained, finished, defect, decomposed, conclusion
- `coordinate`: portfolio, usable, uptake, outcome, fulfilled, existing, capacity
- `design`: document, proposal, installed, authority; `disk`: compilers, measure, floor, empty
- `research`: links; `hourly`: verify, defer, bind; `install project`; `account-cycle`
- `orchestrator`: stop, snapshot, receipts, inspect-holds, holds, dispatch, decide, compose,
  command-receipts, collect, check-returns, check-dispatch, answers
- `investigation`: verify, seal, prepare-review, observe, invalidate, intake, diagnosis,
  authority, assess
- outside that program: `proof-assignment` of `speckit-flow`, two `test -s` and one `actions.sh`

## Related work, read in part

- Morgenstern and Licata, "Security-Typed Programming within Dependently Typed Programming":
  operations take proofs of authorization, so each well-typed program has the guarantee.
- Aura: evidence that a principal said something is an abstract type.
- Lean4Agent (arXiv 2606.06523): workflows verified one by one, assuming that the model's step meets
  its postcondition. That assumption is not made here.
- Agenra (arXiv 2608.22868): a Lean core enforces permits around an untrusted model at run time.
- Not read closely: ConCert, Marlowe, CSLib `FreeM`, session types.

On TLA+: `Next` and traces are already a transition system with fairness, and `Emit.lean` writes
TLA+ text from it. What TLC checks is one finite instance; a law for every workflow quantifies over
programs, which here is a Lean theorem. Whether TLAPS or another tool does this well was not studied.
