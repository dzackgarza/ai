---
name: lean4
description: "Use when writing Lean 4 proofs, using mathlib or lake, running Aristotle, or searching for a computational counterexample."
---
# Theorem Proving and Formalization (Lean 4 & Beyond)

Start here when working on formal mathematics, theorem proving, or computational counterexamples. This skill routes to the appropriate toolchain for the formalization task.

## Native workflow phase

For an assigned mathematical task, use the two Spec Kit workflows in
`~/ai/spec-kit/workflows/README.md`. The mathematical `research-plan` workflow owns
source and library discovery, definitions and the formal proposition. Complete its
native statement check and source-fidelity review before starting `research-task`.
The mathematical `research-task` workflow consumes that completed statement run for
the exact assigned tasks and approved revision. Its only successful mathematical
outputs are a native-checked proof of that proposition or its negation, published at
the Lean owner. Complete the original assignment's applicable editorial, consumer
and external delivery requirements after the mathematical check. Its graph has no
return to statement construction.

Select the subskill below within the current native phase. Auxiliary declarations
and exploratory results may have their own statements. The accepted task output
must have the producer-supplied type or its negation. An executable
counterexample becomes a completed refutation only when Lean checks a proof of the
supplied proposition's negation. Submit either proof candidate to the native gate;
agent review and a successful source build do not replace that gate. Keep its
independent kernel replay enabled through native Lake's `--paranoid` check.

Route to exactly one primary subskill based on the requested tool or workflow:

- [[lean4/skills/lean4/lean4|lean4 core]] — For all local, hands-on Lean 4 work. Use when editing `.lean` files, debugging builds, formalizing mathematics locally, searching mathlib, using Lean LSP tools, or working with lakefiles.
- [[lean4/skills/aristotle/aristotle|aristotle]] — For automated theorem proving in Lean projects using the Aristotle cloud service. Use to submit, offload, or poll parallel/difficult proofs and sorry-fillers without blocking local compute.
- [[lean4/skills/theorem-proving-and-counterexamples/theorem-proving-and-counterexamples|theorem-proving-and-counterexamples]] — For non-Lean formalization or specialized computation. Route here for Coq (Rocq), Isabelle/HOL, SMT solvers (Z3), combinatorial solvers (PySAT, MiniZinc), equational reasoning (Prover9/Mace4), or specialized CAS (GAP, PARI/GP).
- [[lean4/skills/lean4-workflows/lean4-workflows|lean4-workflows]] — For the cameronfreer/lean4-skills structured workflow pack: draft, formalize, autoformalize, prove, autoprove, disprove, checkpoint, review, refactor, golf, learn, diagnose. Use when the user asks for a Lean 4 workflow loop or invokes a `lean4-skills-*` wrapper. Helper runtime at `$LEAN4_SCRIPTS`.

## Before Formalizing Anything

Read before starting: *Mathematics in Lean*; the mathlib4 contribution guide and its
naming and style conventions; the mathlib overview of what is already formalized. Search
mathlib with Loogle, LeanSearch, or Moogle before defining anything, and check the Lean
Zulip for prior attempts at the same object.

These are the mistakes that cost the most on a formalization task, in the order they
usually occur.

**Prior art before code.** The landscape of existing formalizations is vast. Searching
mathlib, Lean community projects, and published formalizations for the objects you need
is not a delay on the way to writing code — it is the step that decides whether the
task is days or months. Rushing into Lean source cripples velocity on a long-horizon
formalization, because every definition written in ignorance of mathlib's must later be
reconciled with it. [[known-solution-first/SKILL|known-solution-first]] owns the search
discipline; the Lean-specific search tools are in the core leaf.

**No section of a paper is out of scope.** Formalizing a paper means formalizing
everything that lies between the paper and mathlib. A claim that some part is out of
scope is really one of two claims, and you must say which: either the foundational
material is already in mathlib — name it — or you are proposing to define the theory
away, which changes what the formalization proves. Silently narrowing scope to what is
reachable produces a document that looks like a formalization of the paper and is not.

**Definitions written by a model are not trustworthy.** There is no reason to trust a
definition a language model produced and every reason to distrust it: a plausible
definition that is subtly wrong can change every downstream theorem while still
typechecking. In the statement workflow, trace each definition to its source and
check that the formal proposition expresses the assigned problem. Resolve missing
or incorrect definitions before that workflow releases its output to proof work.

Substituting a theorem for a definition is the sharpest form of this error. A
characterization that is provably equivalent under the paper's hypotheses is not the
definition, and installing it as one silently imports those hypotheses into everything
downstream — including the statements where they are exactly what is in question.

**Inspect dependencies during statement work.** Search the actual dependency graph
and reuse the required definitions and results. Once the proof workflow starts, its
proposition remains the assigned goal regardless of proof difficulty. Missing
prerequisites and auxiliary results matter to task completion only through a
checked term of the producer-supplied proposition or its negation.
