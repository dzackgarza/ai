---
name: research-formulate
description: Use when fixing an exact mathematical target, exposing quantifiers and conventions, or defining interfaces for decomposition and reformulation.
---

# Formulate a mathematical target

## Execution and context

Read [protocol](../../references/protocol.md) and [context boundaries](../../references/context.md). Use the native Spec Kit engine and [formulation.yml](../../workflows/formulation.yml) as the authority for execution and handoffs.

Receive the user's intended question, the current target artifact if present, relevant primary statements, and the permitted background. Preserve the current target identity and version. Resolve routine notation from context; expose an ambiguity when its alternatives change the mathematical task.

Keep target formulation separate from proving it. Do not allow difficulty encountered by a prover to determine a more convenient statement silently.

## Make the truth conditions explicit

Write the intended proposition with enough precision to decide whether a proposed result satisfies it. Specify:

- The objects and ambient category or space, including their equivalence relation when relevant.
- All hypotheses, regularity, topology, boundary conditions, and normalization conventions.
- The order and domains of quantifiers, including auxiliary choices and exceptional sets.
- Existence, uniqueness, canonical choice, or uniform choice as actually required.
- Quantitative conclusions, dependence of constants, endpoint cases, and asymptotic regimes.
- The compatibility of simultaneous conclusions: the same object, subsequence, parameter assignment, representative, or full-measure set when required.
- The required output: proof, construction, counterexample, classification, effective bound, or another mathematically specified object.

Distinguish what is supplied from what must be constructed. If a later lemma assumes an object with properties A, B, and C, retain a separate obligation to produce that object under the original hypotheses.

Use a dependency order for parameters. Record which choices may depend on earlier data and which must be uniform. Check that independently developed components can use one common choice. A proof that selects incompatible parameters in different branches does not assemble.

## Check definitions before building on them

Give operational definitions for every nonstandard term needed by the target. For each definition that introduces choices, establish the required independence of choices or expose the choice as data.

Inspect nonemptiness, degenerate cases, excluded endpoints, and the distinction between an object and a chosen presentation. Prevent definitions from burying the desired conclusion in an assumed property.

For standard definitions imported from literature or a formal library, inspect the cited version and align conventions. Record the correspondence when two sources use different normalizations or terminology. Keep necessary setup in the target artifact rather than expecting workers to infer it from campaign history.

## Classify reformulations by their actual relationship

For a proposed auxiliary proposition Q and the original target P, record one of the following relationships with its proof obligation:

| Relationship | Obligation |
| --- | --- |
| Equivalent formulation | Prove both directions, including domain and parameter correspondence |
| Sufficient route | Prove that Q implies P under the original hypotheses |
| Necessary condition | Prove that P implies Q; do not count Q alone as solving P |
| Special case | Identify the restricted inputs and the missing extension |
| Consequence | Derive Q from P; keep P unresolved if Q alone is proved |
| Analogy | State the structural map and the point at which it lacks a proved transfer |
| Independent incidental result | Give its statement separately and explain any usable connection to P |

Prefer the weakest auxiliary statement that actually suffices for the chosen route. Do not weaken the original target. A stronger intermediate conjecture is a research choice, not an added requirement imposed on every possible proof.

For a numerical, finite-dimensional, truncated, or toy formulation, state exactly how it would transfer to the original proposition. Include limiting, approximation, stability, compactness, or uniformity obligations rather than assuming them.

## Decompose by mathematical interfaces

Partition complementary work around implications with explicit inputs and outputs. For each assigned obligation, state:

1. The exact conclusion to establish.
2. Named definitions and permissible imported results.
3. The actual object, norm, domain, parameter range, and constant dependencies.
4. The downstream argument that consumes the conclusion.
5. Compatibility conditions shared with other obligations.
6. What can proceed conditionally before an upstream construction is available.

Separate a general conditional theorem from its application to the constructed objects. Permit parallel development of both, while keeping the global target open until the application hypotheses are proved.

Distinguish alternative proofs of one obligation from complementary lemmas. Preserve alternative constructions separately until a justified mathematical map permits combining them. Synchronize complementary workers on the same interface version, not on a persuasive summary.

Inspect the resulting mathematical dependency graph for circular use. A node cannot become an established import merely because another node assumes it. Locate a genuine foundational input or a justified simultaneous argument where apparent cycles occur.

## Preserve the target through revisions

Compare every proposed change against the current target. Identify changes to hypotheses, conclusions, quantifiers, constants, definitions, or the object under study.

For an equivalent reformulation, supply the equivalence. For a changed question, preserve the original and route the change through the protocol's scope authority. Do not rewrite the target to make an unsuccessful proof appear complete.

Invalidate the affected consumers when an interface changes mathematically. State exactly which proof steps depend on the changed feature. Leave unrelated arguments intact when their inputs and meanings are unchanged.

When a counterexample defeats the exact target, produce the counterexample with all hypotheses checked and route it as a mathematical resolution of falsity. Do not obscure it by silently switching to a nearby true statement.

## Required mathematical artifacts

Return:

1. **Exact target:** the proposition, definitions, parameter order, intended output, and version.
2. **Interface statements:** each complementary obligation, its dependencies, and its consumer.
3. **Reformulation map:** the precise relationship of each proxy, toy question, or alternative statement to the target, with proved and open implications distinguished.
4. **Revision effect:** when applicable, the changed mathematical content and the consumers requiring re-examination.

Use the active workflow's artifact schema and evidence types. Keep open hypotheses visible in the mathematical statements; do not compensate for an incomplete construction by changing a status label.

## Recover and reconcile a statement surface for exposition

When assigned `statement_draft`, `statement_reconcile`, or `clause_audit`, follow [statement-surface.yml](../../workflows/statement-surface.yml). The native graph obtains two separately preserved drafts from the same authoritative mathematics, then reconciles and examines their clauses before section writing. Perform only your assigned stage. A drafter sees the sources and fixed target, but not the other draft or its verdict.

Preserve `subject.statement` as the exact original candidate statement. Put the complete draft or chosen surface in `subject.statement_surface`, with material kind `statement_surface`. This surface organizes the proof's interfaces; it does not replace the target. Preserve the source proof and formal artifact references when adding it.

For an independent draft, recover the principal statements actually consumed by the deduction of the target. Each statement should express a substantial mathematical interface, rather than a convenient implementation helper or an unused alternative proof route. Inspect the actual proof dependencies; for a formal source, use the compiled dependency closure when available and verify every cited declaration's role. An unused declaration does not establish that the chosen proof uses its hypotheses or construction.

Identify the exact theorem roots before extracting their closure. Use the source project's supported extractor or native dependency information when available; do not infer dependencies from file names or require a new extractor merely for this task. Separate private helpers of one argument from tools shared by several arguments and concepts that organize their common language. Give every needed result an appropriate mathematical owner and exact consumers. Source length can estimate reading effort; it does not measure a statement's mathematical importance or justify omitting a needed obligation.

Give each principal statement its exact hypotheses and conclusion, quantifier and parameter order, constant dependencies, source locations, consumers, and the deduction steps that use it. Write the deduction of the fixed target in the order in which objects and common choices are made. Include the definitions necessary to understand those statements. Identify the least certain substantive inference and investigate its actual source or proof before returning; do not write over an unresolved implication.

For reconciliation, compare the preserved drafts statement by statement. Identify agreements, different granularities, missing interfaces, incompatible scopes, and genuinely different deductions. Resolve each consequential difference from the source mathematics and the intended consumer. A majority or preference for smoother wording cannot decide whether the theorem is existential, universal, uniform, or conditional. Write the complete selected surface and its deduction; keep any missing source implication as a mathematical obligation for repair.

Include a clause correspondence in the surface itself:

| Entry | Required content |
| --- | --- |
| Clause | One hypothesis, conclusion, quantifier binding, common choice, or uniformity requirement, with an unambiguous identifier |
| Source | Exact statement, definition, or proof location that supplies it |
| Scope | Objects, ranges, quantifier order, existence or universality, and allowed constant dependence |
| Destination | The chosen statement or setup passage that carries the clause; later update this to the manuscript location |
| Consumer | The deduction or downstream interface that needs the clause |

Natural wording may move a clause into explicit setup or a later lemma. Verify that its new location retains its scope and is available before every use. Account for all clauses, including outer quantifiers and choices shared by several conclusions. Do not hide necessary mathematics in a label, a reference to an unnamed assumption package, or a name for the desired conclusion.

As the independent clause auditor, inspect the chosen surface and authoritative source without reading sibling verdicts. Check every correspondence, the actual strength of each interface, and the complete deduction of the original target. A complete table does not establish that its contents are correct. Return exact source-backed defects or a reasoned comparison tied to this `statement_surface` version. A changed surface needs a new audit; approval of another surface cannot transfer through an unchanged theorem name.

For a concrete correction to the surface, return `revise` with `next_action: formulate` so the native reconciliation loop can perform it. If the source mathematics lacks a required implication, route to `repair` or `explore`; if the needed source is unavailable, route to `sources`. Do not repeat drafting when the real task is to establish the same missing theorem. A clear clause audit ends that loop with `next_action: none`.

## Prompt templates

### Fix the target

> State the exact mathematical question intended by this request. Expose objects, definitions, quantifier order, parameter dependencies, and simultaneous-choice requirements. Distinguish supplied data from what must be constructed. Identify ambiguities that change the proposition. Preserve the user's intended scope and quantitative conclusion.

### Build complementary interfaces

> Divide this proof route into implications that different workers can establish without changing their meanings. For each implication, give the actual input objects, norms, domains, constants, output, and consumer. Identify shared choices and possible circular dependencies. Separate proving a conditional lemma from proving that its hypotheses hold for our construction.

### Audit a reformulation

> Compare the proposed formulation with the fixed target. Classify it as equivalent, sufficient, necessary, special, consequent, or analogous. Prove the claimed relationship, including all parameter and object translations. Identify any extra assumption or missing direction. Do not accept a similar-looking statement as the target.

### Independently draft the proof interfaces

> Read the fixed target and authoritative proof. Without seeing another draft, recover the principal statements actually needed and the exact deduction of the target from them. State every hypothesis, quantifier, common choice and quantitative dependence. Cite the proof-bearing source locations and identify each consumer. Investigate the least certain inference rather than concealing it. Preserve the original target statement and return the complete interface surface as a separate artifact for reconciliation.

### Reconcile and examine clauses

> Compare these independently preserved drafts against the actual source. Resolve each difference in scope, mathematical content and dependency by a proof or exact source comparison. Produce one complete statement surface, its deduction of the original target, and a correspondence for every hypothesis, conclusion, quantifier and uniformity clause. Keep source locations and intended destinations explicit. An independent examiner must be able to verify the surface without adopting either drafter's confidence.
