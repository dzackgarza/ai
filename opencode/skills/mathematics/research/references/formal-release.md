# Formal Release Engineering

Use this reference for publishing the completed proof workflow's result.
Parent: [[mathematics/research/research|mathematical-research]]. A source of the
certificate examples below is `github.com/rishigajjala/erdos-796-lean` — a model-generated,
human-verified Lean proof of the corrected second-order form of Erdős
Problem 796, released with an executable audit.

## Consume the completed statement workflow

- The completed statement workflow supplies `P`, its complete defining objects,
  source correspondence and exact dependency revisions. All owned Lean belongs
  in `lean-categories`.
- The separate proof workflow consumes that output and proves `P` or `Not P`.
  It cannot change its input statement, substitute another task or return to
  planning. Definitions, statements and proofs remain separately inspectable.
- In the statement workflow, encode asymptotics as filter limits of normalized errors
  (`Tendsto (fun n => (g n - leading n) / scale n) atTop (𝓝 c)`), with a note
  on why finitely many degenerate small cases cannot affect the limit.

## Native proof checking

Run the native workflow's actual source-bound checker through the existing shared
Sage runtime. [Lake's `comparator` command][lake-check] compares the candidate to
the completed statement producer, checks its transitive axiom closure and replays
the exported proof in the sandbox. Keep `--paranoid` enabled: it runs Lean's
default kernel and the bundled Lean paranoid, lean4lean, nanoda, con-leche and
con-ron checkers. Every required checker must succeed. Sandbox or checker setup
failures are repaired at the existing runtime owner, without bypassing the check.

`lake check --paranoid` checks a project without a challenge. It is useful for
kernel checking but does not establish that the candidate proves the assigned
`P`; the workflow's comparator check remains required. Read
[[mathematics/research/references/statement-fidelity|statement-fidelity]] for the
statement input and source-correspondence boundary.

## Dependency trust is closure-level

- Use the completed statement producer's toolchain and exact dependency revisions.
  Keep those compiler inputs in their existing Lake files and native binding.
- Both conflations are wrong: a dirty upstream (unrelated `sorry`s in an
  imported package) does not taint your theorems, and a clean scan of your own
  repo does not certify them — imports can carry `sorryAx` into the closure.
  The native axiom and kernel checks cover the transitive proof closure.

## Prove the required inputs

Formalize missing literature inputs as proved lemmas over the original definitions
in `lean-categories`. The completed target may depend only on `propext`,
`Classical.choice` and `Quot.sound`. Citations identify the literature to formalize;
they do not admit custom axioms into the proof. Discharge every supporting lemma's
hypotheses in the full original target.

## Preserve checked inputs through publication

Keep the statement producer's inputs unchanged throughout proof and delivery.
Proof changes require the affected native checks before publication; unrelated
prose changes do not invalidate unchanged mathematical evidence. Use the existing
repository documentation for navigation and exposition.

## Complete the assigned delivery

Publish the checked proof or refutation on `lean-categories` main and reference
its exact declarations and revision from other repositories. Complete the original
assignment's applicable editorial review, consumer checks and external delivery
through the native task workflow. These obligations do not reopen `P`.
Preserve append-only Git history and the existing evidence owner. A pending
verification job is not a published, checked result.

## Explicit-constant certificates in the kernel

- Ban native computation from release closures; use `decide` only on small
  finite facts.
- Numeric bounds on transcendental quantities decompose as: finite
  exact-rational cutoff certificate + coarse tail estimate, kernel-checked
  through algebraic sandwiches — e.g. `log((1+z)/(1−z)) ≥ 2(z + z³/3)` turns
  lower bounds on `log p` into rational arithmetic plus a pinned `log 2`,
  dischargeable by `norm_num`/`linarith`.
- Cite the actual classical inputs used by the proof.
- Factor certificates as conditional theorems whose obligation interface is
  explicit in the statement (`…_of_uniform_majorant (hBound : …)
  (hSummable : …)`), with the obligations discharged by separately proved
  modules. The certificate's trust interface is then visible without reading
  its proof.
- A theorem may be unconditional while its constant is only bracketed: define
  the constant, prove the theorem about it, and certify bounds
  (`4/15 ≤ Γ < 13`) as separate proved declarations. Such auxiliary bounds do
  not replace any stronger conclusion required by the original task.

## Disclosure and provenance

- Disclose AI authorship on every surface: README, `NOTICE`, and the paper
  itself ("the initial proofs were generated and formalized in Lean by
  <model>; the authors then verified and rewrote them").
- Keep a `docs/REFERENCES.md` mapping the problem's provenance — including
  the source of any *corrected* formulation being solved — and each imported
  formalized route to its human-authored source, down to crediting the note a
  library's proof was based on.

[lake-check]: https://github.com/leanprover/lean4/blob/v4.37.0-rc1/src/lake/Lake/CLI/Check.lean
