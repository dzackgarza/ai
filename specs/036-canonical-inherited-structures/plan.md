# Plan: Evaluate canonical inherited structures before freezing shared Lean interfaces

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- Existing statement/definition guidance `opencode/skills/mathematics/research/research.md` and Lean skill diagnostics/references under `opencode/skills/lean4/skills/lean4/`.
- Existing Mathlib constructors/linter and pinned `lean-categories` consumers; focused Lean check recipe only if justified.
- Research report: `docs/research/canonical-inherited-structures.md`.

## Design decisions

- Diagnose with fully elaborated declarations and explicit projections, not notation.
- Keep intentionally different structures explicit; never use axioms or priority to identify them.

## Test boundary

Future focused checks are the scoped Lean examples/linter and existing restricted-axiom kernel check; acceptance is complete mathematical development and independent review, not fewer errors or a passing linter.

## Order

T001 grounds the source/transcript evidence and selects fixed real mathematical assignments with baseline controls. T002 executes the real comparison or implementation demonstration and checks the original mathematical outcome. T003 is conditional on the evidence and applies only the smallest supported change at an existing owner, or records the substantive no-change finding. No task in this planning artifact implements code now.
