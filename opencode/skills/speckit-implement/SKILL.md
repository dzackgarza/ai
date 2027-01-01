---
name: "speckit-implement"
description: "Use when a native Spec Kit run binds an approved unit for implementation or a fixed Lean proposition for proof or disproof."
compatibility: "Requires the shared Lean speckit command and native workflow."
metadata:
  author: "github-spec-kit"
  source: "spec-kit/workflows/formal/Feature.lean"
---

# Execute a bound unit

Apply [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] as mandatory
constraints. Follow [[speckit-specify/records|Spec Kit records]] for the
current assignment, native gate, data sources, extension hooks and report.

## Mathematical execution

Use this skill for mathematics in the native `research-task` proof/disproof workflow.
The completed `research-plan` statement-definition workflow supplies literal `P`.
This workflow consumes `P`. It cannot invoke specify, plan or tasks to change it.
Follow [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] for code changes.

- Read `P` from the native binding's exact committed module and declaration in
  `~/gitclones/lean-categories`, including its definitions and dependency pins.
  Run the workflow's actual input check. A missing or invalid binding fails that
  check. It grants no authority to create a replacement target or reopen planning.
- Preserve `P`, its hypotheses, quantifiers, semantic definition bodies, maps and
  imported dependency revisions throughout the run. Add proof helpers as needed
  without changing those inputs. Write owned Lean proofs in `lean-categories`.
  Other repositories reference the formal owner's exact sources.
- Produce a Lean term of type `P` or `¬ P`. A counterexample counts only when its
  formal proof refutes this exact `P`. Failed tactics, failed compilation and a
  proof of another proposition do not establish either result.
- Run the native checker declared by the workflow on the actual proof artifact,
  with `--paranoid` for independent kernel replay in the existing shared Sage runtime.
  Require kernel checking against the fixed statement and dependencies, with only
  the permitted standard axioms (`propext`, `Classical.choice`, `Quot.sound`).
  Preserve the checker's sandbox and source-to-export binding. `sorry`, new axioms,
  substituted exports and a report of success cannot discharge the proof.
- Submit a checked term of the producer-supplied `P` or `¬ P`. Continue proof work
  after an unsuccessful attempt. The proof/disproof workflow cannot replace its
  supplied proposition or return to statement definition.
- After the native mathematical check, complete the original assignment's applicable
  editorial review, consumer checks, external delivery and publication. These stages
  preserve the checked statement and its proof.

## Bound execution

Read the run's binding and approved Git revision. Use
`speckit prerequisites --require-spec --require-tasks --include-tasks`
for the bound feature. Compare its task IDs, order, prerequisites, paths,
budgets and evidence with the binding. Use the native gate's decision on
readiness. A missing or stale prerequisite belongs at the dependency gate.

Implement only the commissioned unit and required method. Preserve the plan,
the approval, unrelated edits and evidence. Use the defined focused command
for software and kernel checking for Lean declarations. Collect evidence
from the actual consumer and applicable external boundaries. Record gaps
and exceeded budgets through the native result or decomposition gate.

Stage only the unit's files. Supply the native run's `commit-message.json`
object and `commit-paths.json` array when requested. Advance the exact
occurrence. The execution commit supplies the receipt. Never update task
state by editing a plan or rendered file, select another unit on your own,
or publish outside the run.
