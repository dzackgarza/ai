# Experiments behind the research

Throwaway code. It settled questions of the research in
[the document on the authoring tool](../../workflow-authoring-tool.md) and is kept so that each measured
claim there can be repeated. It is not the tool and nothing builds on it.

## Lean

The files need [Lasso](https://github.com/verse-lab/Lasso) at commit `221eed6f` and its toolchain,
Lean 4.36.0. Copy `lean/Exp` into a checkout of Lasso and add this to its `lakefile.toml`:

    [[lean_lib]]
    name = "Exp"
    globs = ["Exp.Model"]

    [[lean_exe]]
    name = "cost"
    root = "Exp.WorkflowCost"

The other executables are declared in the same way.

| File | Question | How to run |
|---|---|---|
| `Exp/Model.lean` | Can one proof cover every workflow and every property? | `lake build Exp` |
| `Exp/Language.lean` | Can Lean read an author's text into that object, with errors at the author's word? | `lake env lean Exp/Language.lean`. The three errors at the end are the expected result. |
| `Exp/WorkflowCost.lean` | Verdicts, breaking runs and cost for five workflows and three properties | `lake build cost && .lake/build/bin/cost` |
| `Exp/LoopCost.lean` | Cost of one long loop | argument: the maximum |
| `Exp/NestedLoopCost.lean` | Cost of two nested loops, with counters and with counters forgotten | arguments: the two maxima, and `forget` to forget the counters |
| `Exp/BranchCost.lean` | Cost of review loops that run side by side | arguments: the number of branches and the maximum of each |

## TLA+

`tla/check.sh path/to/tla2tools.jar`, run in `tla/`, checks three workflows against three properties.
`Workflow.tla` holds the meaning of a run for any workflow and seven of the laws, written by hand as
invariants. `Properties.tla` evaluates any property of the proposed property language, given as data.
`Nested.tla` with `Nested.cfg` measures two nested loops of 1000.

## Spec Kit

`spec-kit/loop-limit.yml` is a workflow whose loop reaches its limit.
`specify workflow run loop-limit.yml` ends with the status `completed` after three rejections.
