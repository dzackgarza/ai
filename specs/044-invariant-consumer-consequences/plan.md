# Plan: Evaluate exact consumer consequences of unresolved mathematical quantities via invariant images

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing `.specify/extensions/mathematical-research/references/mathematical-methods.md`, `skills/research-explore/SKILL.md` and `opencode/skills/mathematics/research/references/computation.md`.
- Existing Sage/Singular/native proof tools and SSeqCpp only for spectral-sequence research; no new generic replacement.
- Research report: `docs/research/invariant-consumer-consequences.md`.

## Design decisions

- Consumer consequence must be uniform over all proved possibilities; an overapproximation difference is diagnostic, not automatically a counterexample.
- Keep unresolved upstream obligations unless a proved replacement covers all uses and the original target.

## Test boundary

Future focused checks use exact small controls and native/independent proof on a real assignment; acceptance is the original objective, not proof of the consumer alone if the assignment requires more.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
