---
name: mathematical-research
description: Use when defining a mathematical problem in Lean, proving or disproving its fixed statement, or running exact mathematical computations.
---

# Mathematical Research

Run mathematical work through two separate, one-way Spec Kit workflows, using the
original assignment's feature and itree owner:

1. **`research-plan`: discover and define the problem.** Read the sources, discover
   existing formal mathematics, and elaborate the exact proposition `P` over its
   intended definitions. Complete this workflow before proof work starts.
2. **`research-task`: prove or disprove that fixed problem.** Consume the statement
   workflow's published declarations and pinned environment. Produce a
   kernel-checked proof of `P` or `¬ P`, as the assignment requires. This workflow
   cannot edit `P`, its defining objects or quantifiers, or transition back to the
   statement workflow.

All owned definitions, statements and proofs belong in `lean-categories`. Research
notes, papers, computation repositories and consumers cite its published
declarations and exact revision. Apply the
[[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] to code work.

## Preserve the mathematics as it is discovered

Apply the mandatory Research preservation rule in `AGENTS.global.md` throughout mathematical research, not just after a successful proof. Read the complete relevant issue discussion alongside the maintained sources. Incorporate substantive findings into their existing mathematical owners as they become established: actual statements, arguments and counterexamples, exact computations and reproducible methods, precise hypotheses and citations, and mathematically informative unsuccessful approaches or unresolved obstructions. Distinguish established results from conjectures and failed attempts. Keep formal definitions and proofs at their formal owner; integrate the useful exposition and precise formal references in the research source that motivated the work. Before handing off, transferring, retiring, exhausting a proof attempt, or completing a research issue, publish the applicable substantive source contributions through the authorized delivery path. Run-local notes and issue comments are working evidence, not the permanent repository contribution. Do not make a second report when existing mathematical sources are the correct home. Preserving an unsettled result never settles the original problem.

## Proof discovery

Use this method in both workflows, for definitions, statements, proofs and every
obstruction.

For literature-derived mathematics, apply the [Literature Links procedure](../../../../spec-kit/workflows/README.md#literature-links)
during source and declaration discovery. Search by exact source work and
result as well as by mathematical content; use established correspondences
to find actual definitions and proof mechanisms. Record newly established
correspondences at their mathematical owner, not as substitutes for the
checks below.

1. **Start from the source.** Start from the exact problem, its source proof when
   one exists, and the hypotheses and conclusions of the cited results. For a new
   result, find the nearest established theorems. Read how their proofs work and
   which parts transfer. Search under alternate names, dual formulations and
   equivalent constructions.
2. **Read actual formalizations.** Find the definitions, statements and proofs in
   local declarations (also by goal or type in Lean search), Mathlib, external Lean
   projects and paper formalizations, the `formalization-corpus` (read its agent
   instructions and OpenAPI first), and the upstream repositories directly when an
   index does not cover them. A proof in another prover can inform the argument.
   Read the source and the proofs that it depends on, not names or summaries. An
   index hit is not evidence that a result exists or is valid.
3. **Check before reuse.** Check semantic correspondence, hypotheses, version
   compatibility and proof dependencies. Then reuse the declaration or adapt the
   construction.
4. **Build what is missing.** Choose the approach from what you learned. Name the
   steps that are really missing and build them. Use small compilable experiments,
   actual goals, counterexamples and exact computation.
5. **Search again at an obstruction.** At a new obstruction or a failed approach,
   state the mathematical reason first. Then search again for that obstruction
   before another tactic attempt.
6. **Know when to stop searching.** Use a directly applicable known solution at
   once. A novel argument is right when the known methods do not settle the
   problem. You do not need to prove that prior art is absent.

## Statement workflow: discover before defining

Read the exact source version, its definitions, theorem statements, proofs and
standing conventions. Recover hypotheses from the surrounding prose and earlier
sections. For TeX, follow the active includes and macros through the compiled
document. Cite the source version and precise locator in the existing specification
and corresponding Lean declaration documentation.

Read [[mathematics/research/references/statement-fidelity|statement fidelity]]
before reconstructing the source and selecting its Lean representation.

Search Mathlib, TauCeti, Cslib, CslibFrontier, PaperLib and `lean-categories` before
introducing definitions or lemmas. Discover the available upstream interfaces below
from the harness's tool schemas and actual installed commands. Inspect the returned
declaration and its defining bodies before adopting it.

| Interface | Required operation when used |
| --- | --- |
| [Google Formal Papers formalize skill][google-formalize] | Use its source preparation, TeX outline, library search and selective Lean reader from an actual checkout or package. Resolve `FP_DIR` to that directory; keep source material in gitignored `.source/`. The formalization owner and workflow boundaries remain those above. |
| [LeanExplore MCP][leanexplore-tools], `https://www.leanexplore.com/mcp` | Call `search_summary(query, limit=10, rerank_top=50, packages=...)`, then retrieve `get_source_code`, `get_source_link`, `get_module` and `get_dependencies` by the returned `declaration_id`. Fetch the needed declarations, not full search-result bodies. |
| [Octo Search MCP][octo-agents], `https://search.octo.axiomatic-ai.com/mcp/` | Call `list_scopes`, then `search_lean` by mathematical meaning with the relevant scope, including `repo:owner/name` for indexed public projects. Check the actually served version: a requested version may fall back to an older one. |
| Local `octo-mcp` | Call `status` for the actual project folder before `query`. Missing corpora can be silently skipped; fetch the required corpus before interpreting an empty search. Local scopes differ from hosted scopes and do not include `repo:owner/name`. |

Google's published commands include:

```bash
python3 "$FP_DIR/scripts/prepare_source.py" --arxiv "$arxiv_id" --out-dir .source
python3 "$FP_DIR/scripts/tex_outline.py" .source --out .lake/tex_map.md
python3 "$FP_DIR/scripts/search_paper_lib.py" --repo-root "$FP_DIR" --carriers "$concept"
python3 "$FP_DIR/scripts/search_paper_lib.py" --repo-root "$FP_DIR" --doi "$citation"
python3 "$FP_DIR/scripts/read_lean.py" "$module"
```

Read statements and complete definition bodies first; open theorem proofs when the
argument or dependency matters. Search summaries and AI-generated descriptions
are discovery aids. Resolve actual sources at the intended revision and check
imports, toolchain and definitions in `lean-categories` before reuse. A similarly
named object in another library requires a proved identification or equivalence.

## Statement workflow: elaborate the original problem

Write actual Lean declarations for `P`. Match every parameter, binder, universe,
quantifier, domain, morphism and universal property to the source. Use genuine
mathematical structures with their operations and relations. A named surrogate,
chosen special case or structure field that assumes the target does not express
the original problem. An abstract interface must express the actual hypotheses
and supply its required construction or equivalence.

Formalize missing defining objects in `lean-categories` during the statement
workflow, before it completes.
For custom predicates or structures, construct a nondegenerate example satisfying
the joint hypotheses. Check source domains and totalizations such as division by
zero, natural subtraction, logarithms, integrals, infinite sums, derivatives and
dimension conventions. Universal statements must retain every original object and
base. Resolve these definition and statement questions in this workflow.

Run the workflow's statement elaboration check against the intended imports and
pinned toolchain. Definitions must be complete; deliberate proof holes identify
the problem still to solve. Inspect `#check @declaration` and unfolded defining
bodies against the source before publishing the statement workflow's output.
Elaboration establishes a well-formed problem, not its proof.

## Proof workflow: prove or disprove `P`

Load the exact statement workflow output and
[[lean4/skills/lean4/lean4|lean4]] for the repository's proof tools and scoped
recipes. Use current Lean goals and diagnostics, library search and focused
compiler feedback to construct the complete proof. Add and prove the supporting
lemmas the original problem requires. Keep the statement's declarations, defining
objects, imports and pinned dependency versions fixed throughout the run;
proof-only lemmas and imports must preserve that environment.

Auxiliary lemmas and exploratory results may have their own statements. Mathematical
acceptance requires a checked term of the producer-supplied `P` or `¬ P`; a term
of another type does not meet that condition. For disproof, prove `¬ P`; a
counterexample must satisfy the original hypotheses and violate the original
conclusion. A failed search or proof attempt is not a refutation.

Use exact computation for concrete proof questions and replay its witnesses or
certificates in Lean. Discharge their soundness, domain and coverage obligations.
Finite samples, solver assertions and conditional lemmas with undischarged
hypotheses cannot complete the original task.

Run the scoped build and the workflow's fixed-statement proof check with native
Lake's `--paranoid` option. Require all bundled kernel replays to succeed; the
independent-kernel requirement remains mandatory. Use the existing shared Sage
runtime and keep the checker's sandbox enabled. Inspect elaborated types,
definition bodies and transitive `#print axioms` footprints.
Completed proofs may depend only on `propext`, `Classical.choice` and `Quot.sound`;
eliminate every `sorry`, custom axiom and unproved dependency, including PaperLib
megatheorems. Keep source-option and kernel checks enabled. A passing build of a
replacement proposition does not solve `P`.

Publish the complete proof or refutation in `lean-categories` through the proof
workflow. Cite its exact declaration and revision from consumers. Completion
requires every original assigned target to be settled; supporting lemmas,
computations and review decisions do not replace the required proofs. After the
mathematical check, complete the original assignment's applicable editorial review,
consumer verification and external delivery through the same native task workflow.
Those obligations do not change `P` or return the task to statement work.

[google-formalize]: https://github.com/google-deepmind/formal-papers/blob/e40841e338ca701766205118b02a9f4339ceef94/.agents/skills/formalize/SKILL.md
[leanexplore-tools]: https://github.com/lean-explore/lean-explore/blob/49fa8c12d3c37bec9407a933ba090765be9a6622/src/lean_explore/mcp/tools.py
[octo-agents]: https://github.com/Axiomatic-AI/octo/blob/afd599da36cbfe8abea9769fc7ca7a592fafcaa4/docs/agents.md

## Task-specific aids

Read an aid only when the assigned mathematics requires its operation:

| Operation | Reference |
| --- | --- |
| Run an exact search or validate a computational witness | [[mathematics/research/references/computation|computation]] |
| Use Macaulay2, Lean or Z3 certificate patterns | [[mathematics/research/references/computer-algebra-patterns|computer-algebra-patterns]] |
| Select a solver or counterexample method | [[lean4/skills/theorem-proving-and-counterexamples/theorem-proving-and-counterexamples|theorem-proving-and-counterexamples]] |
| Use SageMath, integer programming or lattice algorithms | [[mathematics/computation/sagemath/sagemath|sagemath]], [[mathematics/computation/integer-programming/integer-programming|integer-programming]], [[mathematics/lattices/lattices|lattices]] |
| Present the proved mathematics in prose or LaTeX | [[mathematics/writing/writing|mathematical-writing]] |
