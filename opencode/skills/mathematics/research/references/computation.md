# Computational Experiments

Use this guidance when an exact computation advances a specific mathematical
question. In the statement workflow, use it to understand the intended objects
before that workflow completes. In the proof workflow, searches and auxiliary
results may explore other statements. The accepted task result must prove the
producer-supplied `P` or its negation. The workflow boundary and formalization
owner remain those in
[[mathematics/research/research|mathematical-research]]. Tool selection
(which solver/CAS) belongs to [[lean4/skills/theorem-proving-and-counterexamples/theorem-proving-and-counterexamples|theorem-proving-and-counterexamples]],
[[mathematics/computation/integer-programming/integer-programming|integer-programming]], and [[mathematics/computation/sagemath/sagemath|sagemath]].
Concrete M2/Lean/Z3 idioms are in
[[mathematics/research/references/computer-algebra-patterns|computer-algebra-patterns]].

## Before launching anything

- Identify the exact mathematical question the run decides and how its answer will
  enter the original proof.
- Check the current theory first: never spend compute on cases already retired by a
  theorem. After every theoretical advance, re-scope pending arrays and cancel retired
  lanes — the observed waste pattern is search arrays still grinding on rows a proof
  had eliminated.
- Encode the minimal question. When a case resists (timeout, blowup), check whether the
  encoding proves more than the fixed problem needs; a smaller direct encoding of the actual
  target claim often closes a case that a stronger intermediate encoding cannot.
- Run a small representative case first; size memory and wall time from measured runs,
  not guesses. Use job arrays for independent cases.
- Verify the run is bounded and its output filename is unique before starting.
- Long jobs must checkpoint. A multi-hour job that cannot checkpoint gets redesigned
  into bounded batches before launch, not relaunched after each loss.
- Use exact arithmetic everywhere (integer/bitvector models, exact rings); never
  floats in anything evidence-bearing.

## Check the encoding

For a finite solver encoding, check its structure and controls before using its
outputs in the proof:

- **Well-formedness**: check the encoded
  structure against an independent concrete model (full multiplication/carry tables,
  torsion, associativity over the whole basis). Correct a failed encoding check
  before running the mathematical query.
- **Positive control** (`expect sat`): before the real query, run a sanity instance
  that must be satisfiable. If it is not, print a refusal
  (`STOP sanity did not return SAT; no mathematical verdict`) and emit no verdict.
- **Ablation control**: at least one deliberately weakened encoding (an axiom block
  dropped) where a witness provably exists and must be found. An encoder that has
  never found anything proves nothing by returning UNSAT.
- **Cross-tactic check**: rerun representative cases under a different solver tactic
  or backend.
- **Witness re-validation**: every SAT model is re-checked outside the solver by
  exact arithmetic against the original equations before being called a candidate.
- **Negative assertions**: verifiers also assert that designated quantities are
  *nonzero* (`assert(x != 0)`), so a check cannot pass by everything collapsing to
  zero.

Retain the control inputs and results with the calculation. Reproduce a discovered
witness by exact arithmetic outside the solver, then prove its original defining
conditions in `lean-categories`.

## Reproduce the calculation

Keep the source revision, exact command, parameters and software versions needed to
rerun a calculation with its existing source or task. Retain the actual output and
exit status when they explain a failure or supply a witness or certificate.

Discipline for live jobs:

- Long jobs write intermediate results incrementally.
- Never modify a source file associated with a running job.
- Never resubmit a failed job without diagnosing the failure.
- On clusters: nothing substantive on login nodes; submit through the scheduler; record
  job IDs; read the scheduler's accounting (state, elapsed, max RSS, exit code) before
  classifying the outcome. Never claim a job ID that does not exist.

## Truth sources

Use a search to obtain a witness or certificate for the fixed formal statement:

1. **Discover** with whatever is effective — universal charts in a CAS, Groebner
   elimination, SAT/SMT sweeps, invariant optimization.
2. **Re-verify** the found object in the smallest exact model: finite enumeration,
   exact integer arithmetic, a self-contained dependency-free script that checks every
   axiom coefficient by coefficient.
3. **Prove** the certificate's implication and the required hypotheses in
   `lean-categories`. Cite the published theorem that discharges the original
   obligation or its negation, as assigned.

Supporting rules:

- Stratify searches by semantic invariants (dimension vectors, Hilbert functions,
  fiber types). Specify the exact case universe and indexing formula in the
  computation. Check every admissible case and retain unresolved or failed cases
  in the original proof obligation.
- Prefer quantifier-free finite encodings: unroll the finitely many shifts/cases
  explicitly rather than trusting solver quantifier handling.
- Optimize a semantic invariant of the object, not the superficial size of its
  presentation.
- Lift graded, truncated, or specialized discoveries back to exact equations before
  claiming anything: the phenomenon may live in exactly the terms the simplification
  discards (torsion carries, inhomogeneous corrections, constant terms).
- For minimality or uniqueness, prove the exclusion of all other admissible cases.
  A witness establishes neither; an UNSAT response requires a checked certificate
  or a mathematical proof that the encoding and decision procedure are sound for
  the exact claim.

## Search choices

- When a method fails, identify its mathematical obstruction before retrying it.
  A timeout, crash, OOM, missing output or nonzero exit proves no impossibility.
  Exclude a class of approaches only when a proved obstruction applies to the class.
- Reuse a valid reformulation or construction from an unsuccessful approach when
  it helps the original proof. Establish the equivalence needed to transport the
  result back to the original objects and quantifiers.
- For a proposed uniform formula, prove the general branch and every exceptional
  case over their stated domains. A fit to finitely many computed values does not
  establish the formula.

## Check exact certificates

Use the smallest exact representation that verifies the original equations and
nonvanishing conditions. Recompute case coverage from the mathematical indexing
formula. Assert the required identities and invariants; printing a count or a PASS
line is not a proof. Check every relevant branch of a finite enumeration, and prove
that the enumeration covers the domain asserted by the theorem.

Keep the checker separate from the search heuristics when they would otherwise
share an unverified assumption. Reuse an existing certificate checker and prove
its connection to the target statement in `lean-categories`. The native proof check,
including independent kernel replay and the original statement comparison,
establishes the mathematical result. Complete the original assignment's applicable
publication and consumer obligations through the task workflow.
