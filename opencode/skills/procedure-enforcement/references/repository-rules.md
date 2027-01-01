# Audit repository rules for deterministic enforcement

Use this for a requested repository audit or a specific rule that agents
keep missing. Stay within the named scope. An audit produces findings.
Apply replacements and remove redundant guidance when edits are in scope.

> [!IMPORTANT]
> The [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] govern
> code and checks. Keep the authority for a requirement distinct from its
> enforcement. A passing check cannot authorize a change in policy.

## Find the obligation

For a repository audit, inspect the agent entry points, scoped instructions,
skills, architecture notes and specifications that direct the work. Follow
includes to their owners. For a recurring error, start at the actual failure
and trace the rule and entry points involved. A single file can contain
claims with different answers.

For each claim, identify its source, the observable violation, the place
that could prevent it and any existing enforcement. Look at what actually
runs on the relevant paths. A script no caller invokes leaves a gap.

- **Already enforced.** Verify the coverage before retiring a duplicate
  reminder. Keep the authoritative contract and any rationale needed to
  change it safely.
- **Mechanically decidable.** Find the earliest reliable place that sees
  the necessary facts. Reuse an existing tool or check before adding one.
- **Mixed.** Split the checkable fact from the judgment. A link check can
  establish that a measurement record exists. A reviewer must still decide
  whether it measured the same action under comparable conditions.
- **Judgment.** Give the responsible reader the evidence, decision and
  consequence at the point of use. Avoid global instructions for a local
  choice. Drop invented obligations instead of automating them.

## Choose where to enforce the rule

Can one owner, a generated view or a narrower public interface eliminate
the invalid path? If it remains possible, try a type or schema constraint.
For a source pattern, prefer the project's existing compiler, formatter or
linter. For a runtime property, check the boundary or test the observable
effect. Give a failing check a diagnostic that names the repair.

For example, suppose a display module may read the library only through
its public API. Stop exporting the internal store where possible. If
another package legitimately needs that export, restrict imports from
the display module with the existing dependency checker. A text search
for the store's name would flag comments and miss aliases.

## Prove the replacement

Replay a real violation through the normal entry point. Show that the
check rejects it for the right reason, accepts the corrected version and
leaves a legitimate neighboring case alone. Check any other path covered
by the rule. A local lint run alone cannot establish CI coverage. Keep
operational and safety instructions in place wherever coverage is missing.

In the existing review or plan, pair each obligation with its enforcing
location and evidence, or name the remaining judgment or gap. Do not
maintain a second copy of the rules.

## Determine whether guidance helps

When comparing instruction sets, choose representative tasks and agree on
the observable outcomes and decision rule before seeing results. Compare
full guidance, relevant domain guidance and a minimal baseline in isolated
runs with equivalent inputs and tools. Keep mandatory protections in every
condition. Check whether the instructions were actually available and read.
If participants saw another condition's output, exclude that comparison.

Judge the results without revealing the condition. Report variation,
regressions and uncertainty. Smaller files alone do not establish better
work. Where the evidence is inconclusive, leave the claim open. For
recurring failures, revisit the enforcement point.

Adapted from Lauren Tan's [four-step prompt](https://poteto.fyi/en/prompts/audit-all-unstructured-agent-facing-text-four-step-prompt/),
[pstack repository audit](https://github.com/cursor/plugins/blob/6806285baa693aa11896f68bdb1b9d12d54ff779/pstack/skills/no-prose/SKILL.md)
and [recurring mistake review](https://github.com/cursor/plugins/blob/6806285baa693aa11896f68bdb1b9d12d54ff779/pstack/skills/correct/SKILL.md).
