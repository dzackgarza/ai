# Statement Fidelity

Owner file for the one soundness gap a proof kernel cannot close: **the kernel
verifies the proof against the formal statement, never that the formal statement
means what the informal problem says.** Every other gate in
[[mathematics/research/references/formal-release|formal-release]] assumes the
statement is right; this file owns making that assumption earn its keep.
Parent: [[mathematics/research/research|mathematical-research]]. The native checker
is [Lake's `comparator` command][lake-check]. The examples below come from the
2026 Erdős-resolution ecosystem's Challenge/Solution protocol
(`kim-em/erdos-unit-distance`, `frenzymath/Anderson-Conjecture`,
`nick-kuhn/erdos-619`) and the `agenticsnz/unsorry` red-team findings.

## The Challenge/Solution protocol

Use the native statement and proof workflows in
`~/ai/spec-kit/workflows/README.md`. Their Challenge/Solution input is checked by
`lake comparator`, using the toolchain supplied by the completed statement run:

- **Challenge module** — the statement workflow elaborates the intended `P`
  over complete definitions and pinned imports in `lean-categories`. Target proof
  holes identify the problem to solve; definition holes do not supply its objects.
  The workflow's independent source-fidelity review reads the statement, its
  defining bodies and the original source before that workflow completes.
- **Solution module** — the separate proof workflow supplies the full proof or
  refutation of that `P`. Its definitions and target remain those supplied by the
  completed statement workflow.
- **Native comparator configuration** — the workflow binds the challenge and
  solution modules and the nonempty `theorem_names` list. Keep `definition_names`
  empty and permit only `propext`, `Quot.sound` and `Classical.choice`.

Run the workflow's source-bound checker recipe. Native Lake builds and exports
inside `bwrap`, uses its bundled `leanexport`, compares exported declarations and
their defining dependencies, checks the permitted axiom closure and replays the
proof. Use `--paranoid`: Lean's default kernel, Lean paranoid, lean4lean, nanoda,
con-leche and con-ron must all succeed. `lake check --paranoid` can check a project
without a challenge; it does not replace the workflow's comparison against `P`.

Operational notes:

- Use the existing shared Sage runtime and its sandboxed checker. A sandbox
  failure requires repair at that runtime's owner; it is not permission to
  disable isolation or accept an unchecked result.
- Supply the challenge from the completed statement producer. Candidate code and
  candidate-supplied exports cannot replace that input.
- Keep independent kernel replay and all native source/export checks enabled.

## Inspect the statement and its definitions before proof work

For source reconstruction, apply `SOURCE003` and `SOURCE011` in
[[writing/source-fidelity/source-fidelity|source fidelity]]. Compare defining
data and chosen constructions under `SOURCE007` and
[[mathematics/writing/policy/references/definitions|`DEF-51`]]. The independent
statement reviewer applies `SOURCE014` through the native statement-review
policies. The formal counterparts are the complete Lean declarations and their
defining bodies. Inspect the source's page images to recover visually structured
mathematics under `SOURCE011`; express those data in Lean's native syntax.

- Everything in `Challenge.lean` is trusted, **including its definitions**. A
  misformalized definition inside the challenge file is invisible to
  comparator (`Anderson-Conjecture` defines `IsQuasiComplete` inside the
  trusted file — source review must inspect that definition). Reuse
  Mathlib definitions under `SOURCE007` and `DEF-51`; every bespoke definition
  in the trusted file is a new source-correspondence obligation in the statement workflow.
- **Audit the statement before spending prover time.** The cheapest,
  highest-leverage gate in the whole pipeline: a statement-level audit of
  `kim-em/erdos-unit-distance` caught two bugs in `key_inequality` before any
  prover compute. A wrong statement wastes every downstream token.
- Statements built on junk-value-defaulting functions can be silently
  trivial: `diam` maps disconnected graphs to `0`, `sInf`/`sSup` default to
  `0`, `Nat` subtraction truncates. Use total-honest forms (`ediam : ℕ∞`) and
  record the choice at the definition site with the reason (`erdos-619`).
- Two independent formalizations of "the same result" may prove **different,
  nested statements** — the unit-distance disproof exists in a weaker
  no-power-gain form (kim-em) and a stronger fixed-power-gain form (plby),
  and neither cites the other. Check statement identity before counting two
  artifacts as agreement.

## Vacuity and triviality attacks

Red-teamed against a live autonomous-merge system (`unsorry`), all sound at
the kernel and all wrong:

- **autoImplicit vacuity**: `theorem foo (h : p) (hn : ¬p) : ¬g` auto-binds
  `p g` as `∀ {p g : Prop}` — kernel-verified, `axioms: []`, meaningful name,
  vacuous content; the enabling option was split across two lines to defeat a
  per-line grep. Scan for `autoImplicit`/`relaxedAutoImplicit` over the
  **whole file, whitespace-collapsed** — never per-line.
- **True-but-trivial / renamed duplicate**: a one-shot `simp`/`decide` close,
  or a restatement of an existing Mathlib lemma under a new name. Machine
  probe: elaborate the statement under `import Mathlib` against a fixed
  tactic battery (`rfl | trivial | decide | norm_num | omega | simp |
  simp_all | aesop | ring | linarith | tauto`); with all of Mathlib in simp
  scope this also discharges renamed duplicates. Verdict is a trichotomy —
  and **a probe that fails to elaborate is not evidence of non-triviality**.
- **Weak-witness signatures**: `∃ _ : Witness, True` is kernel-fine and tells
  an auditor nothing; the payload is the structure's fields. Any statement
  check that reads only the final theorem's signature is fooled by a weak
  structure. Unfold witness structures when auditing.

## Bind mechanically, anchor outside the attacker's reach

- **Compare the actual declarations.** Use the native comparator on the
  statement producer's and proof candidate's exports. A source hash alone does
  not establish that the candidate proves the supplied proposition.
- **In an attacker-controlled tree, in-tree integrity checks are circular.**
  A PR that rewrites the statement file *and* its recorded SHA *and* the
  index entry passes every check derived from its own tree. The one anchor a
  proof worker cannot rewrite is the completed statement producer's output.
  The proof workflow consumes that exact revision and cannot replace `P`,
  reinterpret a definition or return to statement work.
- **Vendored benchmark statements need dual fidelity proof.** When claiming
  correspondence to a benchmark repo (e.g. `google-deepmind/formal-conjectures`),
  pin the upstream merge-commit SHA, keep the vendored text byte-identical,
  *and* use a real Lake dependency on that commit in `lean-categories` with a
  guard `example` that fails to compile unless the vendored right-hand side
  is definitionally identical to upstream's (`erdos-619`).
- **Source correspondence belongs to the statement workflow.** Use its existing
  independent review to compare the original source and formal declarations.
  Resolve discrepancies before that workflow completes. Kernel checking
  establishes the formal proposition, not its correspondence to informal prose.

## Resolving a problem negatively

A negation flips the statement discipline:

- Benchmark repos state open problems in solved-form scaffolding
  (`answer(sorry) ↔ RHS`). The negative resolution proves the **solved form**
  `answer(False) ↔ RHS`; state explicitly that upstream still carries the
  open form.
- **The bridge must run conjecture→conjecture** so the negation flows back.
  To refute `∃ c, ∀ V, P c V` you need one `V`: specialize the benchmark's
  arbitrary `V` to your witness type (`Fin n`) in the direction
  benchmark-conjecture → repo-conjecture, then refute the repo form. A
  bridge in the other direction proves nothing about the benchmark statement.
- Publish the checked negation under the original assigned problem. Complete its
  applicable editorial, consumer and external delivery requirements without
  changing the proposition supplied by the statement workflow.

## Pin the informal source

The formal statement's meaning is anchored to an informal text — which, in
practice, is a tweet, a Zulip thread, or a CDN PDF, all mutable:

- During the statement workflow, retain the exact source version through the
  repository's existing source-storage route. Cite its precise statement and
  definition locators from the existing specification and Lean documentation.
- Keep the original statement, its standing assumptions and relevant source
  definitions available to the independent source reviewer. A live URL or a
  paraphrase cannot replace the source that defines the assignment.

[lake-check]: https://github.com/leanprover/lean4/blob/v4.37.0-rc1/src/lake/Lake/CLI/Check.lean
