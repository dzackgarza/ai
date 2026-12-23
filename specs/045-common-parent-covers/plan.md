# Plan: Evaluate common-parent covers for complete pairwise mathematical exclusion

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `opencode/skills/mathematics/research/references/computation.md`, `.specify/extensions/mathematical-research/skills/research-explore/SKILL.md` and native exploration workflow.
- Existing job machinery, maintained enumerators/Lean; recipe only if the real assignment needs reproducible parent batching.
- Research report: `docs/research/common-parent-covers.md`.

## Design decisions

- Pair coverage must be proved independently of object enumeration; a singleton/global-shard split is insufficient.
- Compare against global exact join and do not implement if it is simpler.

## Test boundary

Future focused checks use the graph-atlas control and the real assignment's independent exclusion/counterexample verification; acceptance is the unchanged mathematical comparison obligation, not a job-array test.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
