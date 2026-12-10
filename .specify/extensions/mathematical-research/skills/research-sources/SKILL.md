---
name: research-sources
description: Use when finding primary mathematical arguments, identifying exact imports and transfer obligations, or comparing a claim with prior art.
---

# Research sources

## Execution and context

Read [protocol](../../references/protocol.md) and [context boundaries](../../references/context.md). Execute through the native Spec Kit engine with [sources.yml](../../workflows/sources.yml); let that workflow determine dispatch, persistence, handoffs, and stopping. Use the artifact locations and evidence types established by the active run.

Receive the exact target and version, definitions, permitted sources, known source leads, and the particular mathematical uncertainty to resolve. Read predecessor artifacts only when the context contract permits them. For a novelty investigation, receive the actual claim and mechanism; disregard the claimant's confidence that it is new.

Respect a declared independence experiment or embargo. Do not fetch a competing solution into a restricted discovery context. Report the missing input through the workflow, or perform comparison in the separately authorized source context. Record exposure before transferring material back. Treat access instructions as the declared boundary; do not claim operating-system isolation unless the run actually provides it.

## Find the argument that bears on the target

1. Express the search question in mathematical terms: objects, hypotheses, conclusion, decisive operation, and obstruction. Search both the result and the mechanism.
2. Search equivalent formulations, customary notation, earlier terminology, and neighboring theories. Follow citations backward to the proof-bearing source and forward to corrections, extensions, and simplifications. Prefer original papers, authoritative books, and official formalization repositories.
3. Identify the nearest theorem and the nearest proof separately. A weaker theorem with the right mechanism may be more useful than a stronger theorem proved by an unsuitable route.
4. Read the statement and the proof passages needed for the intended import. Inspect definitions, conventions, and any cited results carrying the difficult step. Use an abstract or search snippet to locate a source, not to certify its contents.
5. Preserve an exact locator: author, title, version or date, stable URL, theorem or section, and page when available. Distinguish a corrected edition from a superseded one. Record unavailable passages as unavailable.

6. When the context permits access to formalizations, search existing
   [Literature Links](https://github.com/mathlib-initiative/literature-links)
   annotations by work identifier, source locator and declaration name. Use
   the owning project's annotations, [PaperLib](https://github.com/google-deepmind/formal-papers/tree/main/annotations/PaperLib)
   and the [pinned companion registry](https://github.com/Deicyde/formal-companions/blob/main/companions.json).
   Resolve inherited defaults with the upstream reader. Read the actual source
   and formal declaration at the recorded revisions, and establish the
   direction and scope of the correspondence before reuse. Do not retrieve
   links that expose a proof or source withheld by the assigned context.
   For new useful correspondences, write a JSONL evidence file in the assigned
   output directory in the [1.0.2 format](https://github.com/mathlib-initiative/literature-links/blob/v1.0.2/docs/companion.md).
   Use the exact source and declaration endpoints, preserve joint bundles,
   and distinguish a partial or specialized result from an exact match.
   Validate with `uvx --from 'git+https://github.com/mathlib-initiative/literature-links@v1.0.2' literature-links validate FILE`.
   Return the file as provenance evidence with the source dossier, not as
   proof evidence or a new shared claim. Keep it within the allowed context
   until the workflow's integration role accepts the mathematical comparison.

Stop broad searching when the next uncertainty is a specific mathematical implication. Continue source work when an unresolved citation, equivalent formulation, or plausible prior treatment could settle that implication. Exhausting a search budget does not establish absence from the literature.

## Reconstruct before transferring

Extract the source's actual mathematical interface:

| Component | Record precisely |
| --- | --- |
| Objects | Ambient category or space, structures, regularity, topology, and conventions |
| Hypotheses | Every assumption needed by the cited result, including those inherited from a section |
| Quantifiers | Parameter order, ranges, exceptional sets, and choices shared across conclusions |
| Output | Exact conclusion, uniqueness or existence scope, and quantitative losses |
| Uniformity | Dependence of constants, cutoffs, auxiliary choices, and dimensions |
| Mechanism | The construction or implication doing the decisive work |
| Imports | The upstream results actually used and their roles |

Rebuild the chain from inputs to conclusion at the granularity needed for adaptation. Reproduce the delicate calculation or lemma when the transfer depends on it. Do not reprove routine established background when the contract permits importing it, but verify that its hypotheses match.

Name the first step that is not justified by the inspected source. Determine whether it is supplied elsewhere, merely asserted, or introduced by the proposed adaptation. Keep these cases separate.

Distinguish a theorem proved under explicit hypotheses from the availability of those hypotheses for the present construction. Do not turn a source's conditional implication into an unconditional imported fact.

## Build the source-to-target map

Map objects, operations, hypotheses, and conclusions from the source into the target setting. For each map:

- Establish well-definedness and preservation of the structures consumed by the proof.
- Check normalization, boundary conditions, parameter order, and uniformity after translation.
- Identify which source steps transfer verbatim, which need a proved translation, and which require new mathematics.
- Test the proposed translation on an explicit example and a case exposing the changed difficulty.
- Keep any newly required assumption visible as an open obligation. Do not add it to the target without authority.

For a modified setting, formulate the exact missing lemma whose conclusion would complete the transfer. Include its intended consumer. Prefer an actual estimate, construction, or compatibility statement over an unnamed package of “standard hypotheses.”

If the source contains the desired argument already, import it with proper attribution and finish the requested target. Do not manufacture novelty by changing notation. If it solves only a neighboring question, preserve the missing implication to the target.

## Compare novelty at the level of mathematics

Compare both statements and proof ingredients. Determine whether the candidate is an existing result, an equivalent formulation, an independent rediscovery, a new application, a changed range, a quantitative improvement, a new combination, or a genuinely different mechanism.

Give the exact residual contribution after established ingredients are removed. Check whether that residual has also appeared under another formulation. Record the sources and queries actually examined; report novelty relative to that inspection, not as an exhaustive guarantee.

Distinguish a result imported into the final proof from an earlier construction or obstruction that suggested the successful direction. Identify contributions made during review, reconstruction, and repair when their arguments are adopted. Check the actual dated artifacts when a retrospective account assigns an idea to a worker; the director's recollection need not identify its origin correctly.

Keep three questions independent: whether an argument is correct, whether it is known, and whether this attempt saw the competing argument. Evidence for one does not answer the others.

## Required mathematical artifacts

Return the following in the locations assigned by the workflow:

1. **Source dossier:** concise source entries with exact locators, inspected passages, actual hypotheses and conclusions, and version/exposure information.
2. **Reusable argument:** a reconstruction of the mechanism with its decisive proof steps and permitted imports.
3. **Transfer obligations:** explicit source-to-target correspondences and the first new implication that remains to prove.
4. **Attribution comparison:** established ingredients, candidate residual contribution, and limits of the comparison when novelty is in scope.

Attach an evidence type to each substantive assertion using the protocol. Separate inspected source claims, deductions proved in this task, numerical observations, and unproved proposals. Link to the argument supporting the assertion rather than replacing it with a confidence score.

Do not change the target, mark the campaign complete, or install a candidate result as shared established knowledge. Return the precise mathematics for the workflow's designated examination and integration.

## Prompt templates

### Reconstruct a source

> Read the supplied primary sources for the exact target and version below. Recover the closest usable argument, including its inherited assumptions, parameter choices, uniformity, and decisive mechanism. Inspect the proof-bearing passages. State the first implication you cannot justify from them and search the cited source for it. Return the reusable argument with exact locators and the specific new obligation in our setting.

### Transfer a mechanism

> Map this source construction into the target setting. Specify each object and operation on both sides. Prove the preservation properties required by the argument. Identify the first step that does not transfer, test it on an explicit example, and formulate the missing lemma with its actual consumer. Preserve the target's hypotheses and quantitative content.

### Investigate attribution

> Compare this precise statement and mechanism with primary literature under equivalent formulations. Identify which ingredients are established, which are adaptations, and which difference still requires new mathematics. Check the original theorem hypotheses. Report the inspected scope and attribution; do not infer novelty from unsuccessful keyword searches or the claimant's account.
