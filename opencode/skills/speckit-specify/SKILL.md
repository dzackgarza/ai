---
name: "speckit-specify"
description: "Use when a Spec Kit feature needs a new or revised specification, or a research plan must fix its Lean statement."
compatibility: "Requires the shared Lean speckit command and native workflow."
metadata:
  author: "github-spec-kit"
  source: "spec-kit/workflows/formal/Feature.lean"
---

# Specify a feature

Apply [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] as mandatory
constraints. Follow [[speckit-specify/records|Spec Kit records]] for the
current assignment, native gate, data sources, extension hooks and report.

## Mathematical specifications

Use this skill for mathematics only in the native `research-plan` statement-definition
workflow. Its output is the literal Lean proposition `P` for the complete assigned
result, with the definitions that give it meaning. The separate `research-task`
proof/disproof workflow consumes that fixed output and cannot invoke this skill.
Types, definitions, quantifiers and maps are requirements.

- Read the full assigned source, standing hypotheses and referenced definitions.
  Preserve every requested conclusion and case. Associate source locators with actual
  Lean declarations in the existing specification. A prose acceptance criterion,
  arbitrary `Prop` parameter or record containing the desired conclusion is not `P`.
- Discover the available upstream CLI and MCP tools in this workflow. Read their
  actual help or tool schemas and the project's library pins before use. Follow
  Google's pinned [formalize skill](https://github.com/google-deepmind/formal-papers/blob/e40841e338ca701766205118b02a9f4339ceef94/.agents/skills/formalize/SKILL.md)
  and [agent instructions](https://github.com/google-deepmind/formal-papers/blob/e40841e338ca701766205118b02a9f4339ceef94/AGENTS.md)
  for source reading and library reuse. Search the available Mathlib, TauCeti, Cslib
  and PaperLib sources with their existing tools. Inspect declaration types and
  definition bodies at the actual dependency revisions. Search summaries do not
  replace source inspection. Implement missing semantic definitions in this workflow.
- Write all owned Lean in `~/gitclones/lean-categories`. State the actual hypotheses,
  quantifier order, universes, domains, codomains, maps and relations. A universal
  property includes existence, uniqueness and compatibility on the actual maps.
  Preserve the source domain and conclusions. Do not assume the result or substitute
  a surrogate object. Other repositories refer to the exact formal-owner sources.
- Compile the module containing `P` with its actual definitions and dependencies.
  Inspect its elaborated type and unfolded definitions against the source. Elaborate `P` without assuming
  its truth or requiring its proof at this stage. Complete source correspondence and semantic definitions here.
- Supply the exact committed module, declaration and dependency pins defining `P`
  to the native workflow's output binding. Use its actual compiler check before
  submission. The handoff fixes `P` and its semantics for proof/disproof. Neither a
  subsequent proof attempt nor a counterexample can reopen this workflow.
- Preserve the original assignment's editorial, consumer and external delivery
  requirements in the existing specification. The proof workflow completes those
  applicable obligations after its mathematical check without changing `P`.

## Feature requirements

For a new feature run `speckit feature --short-name NAME "TITLE"` once and
use its returned `FEATURE_DIR` and `SPEC_FILE`. For revision, use the bound
feature. Obtain paths even for an unfinished draft with
`speckit prerequisites --paths-only`.

Fill `speckit.spec.v1`. Each requirement carries a stable `id`, a `statement`
and observable `acceptance`. Keep the title and actual issue reference
(`owner/repo#number` when assigned). Record each scenario with `requirement`,
`given`, `when` and `then`. Use `clarifications` for decisions and sources.

Start from a person's real starting data, trigger, steps, friction, goal and
visible outcome. Link each requested capability to that experience. Retain the
full assignment, exceptions, failure and recovery cases. Give success measures
a source and comparable baseline. Separate sourced constraints from open
decisions. Resolve consequential gaps through the clarification gate.
Use `speckit setup-plan` to check the completed specification.
