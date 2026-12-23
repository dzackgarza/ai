# Feature Specification: Evaluate correlation-preserving p-adic computation checkpoints and precision certificates

**Feature Directory**: `specs/040-padic-precision-checkpoints`

**Issue**: [dzackgarza/ai#92](https://github.com/dzackgarza/ai/issues/92)

**Status**: Draft

**Input**: Issue #92 body and all its comments, including any specification-analysis corrections.

## Problem and design rationale

Resumed or handed-off arithmetic computations may lose joint p-adic precision when serialized or truncated, leading to repeated precision increases or treating a finite-precision zero as exact. Representing a vector by its center and a joint Z_p error lattice preserves correlations through differentiable maps; coordinate-wise precision discards digits (the u=x+y,v=x−y example loses six binary digits at p=2 when projected). Sage's lattice element pickling retains only marginal precision and precision-object pickling raises NotImplementedError, so ordinary checkpoints are not a verified round trip. The method requires proved hypotheses (differentiability/surjectivity/smallness/direct remainder); finite-precision zero is not exact zero and nonzero mod p^k proves nonzero. This is a small optional computation/Sage guidance addition, not a serialization platform.

## User Scenarios & Testing

### User Story 1 - Preserve joint precision across live computation and checkpoints (Priority: P1)

**Independent Test**: Use native Sage lattice-cap objects where appropriate; for cross-process checkpoints replay exact input/deterministic computation or export exact center/ordered basis/prime/generators with justification.

**Acceptance Scenarios**:

1. Given a live correlated tuple, When precision is checked/continued, Then the worker measures actual diffused_digits of the next required combination, keeps the joint lattice/relations, uses convert_multiple for live parent conversion, and does not replace joint state by coordinate marginals.
2. Given a persisted checkpoint, Then the worker either deterministically replays from exact inputs or exports the exact rational center, joint error-lattice basis/generators and prime with a justified enclosure; it checks enclosure direction (larger safe but lossy, smaller unsound) and does not persist bare element pickles.

### User Story 2 - Certify the exact finite congruence and resume safely (Priority: P1)

**Independent Test**: Export exact congruence/valuation certificates and prove for original inputs using exact arithmetic/formalization where required.

**Acceptance Scenarios**:

1. Given a finite congruence conclusion, Then the exact certificate is proved for the original inputs using exact ring/module arithmetic and nonlinear remainder bounds where needed; zero modulo p^k never proves zero, nonzero modulo p^k proves nonzero.
2. Given a non-surjective derivative or non-full-rank precision module, Then the worker preserves defining relations or uses a rigorously justified enclosure/replay rather than claiming a full-rank differential estimate.

### Edge Cases

- ZpL §3.3 explicitly does not prove unconditional correctness of returned precision; hypotheses must be justified.
- Differentiability alone fails at non-surjective derivative: f(t)=t² at 0 has derivative 0 but f(p^N Z_p) contains p^{2N}.
- convert_multiple is an in-process conversion, not durable interprocess serialization.
- The audit's shared-input Somos relation (u0=u1=u2=Z2(1,15)) changes the joint uncertainty set versus independent inputs with equal marginal precision; preserve the actual input relation.

## Requirements

- **FR-001**: Read cited papers and related p-adic linear algebra/characteristic-polynomial work; inspect actually installed Sage release and reproduce the correlated-value, separate-pickle and joint-conversion examples; determine whether newer public serialization solves the issue.
- **FR-002**: Add a small optional computation/Sage guidance addition triggered by actual local arithmetic bottleneck (PrecisionError, suspected cancellation/resume degradation): compare required congruence/valuation precision with the relevant combination, use native lattice-cap and diffused_digits, derive/prove differentiability/smallness/surjectivity/direct remainder conditions, and keep unproved estimates for discovery only.
- **FR-003**: For cross-process checkpoints, prefer deterministic replay from exact inputs; otherwise investigate exporting exact rational center (joint internal representative), ordered tuple/basis, prime and joint error-lattice generators with an exact enclosure justification; use existing exact constructors and correct enclosure direction, never bare element pickles or undocumented private APIs.
- **FR-004**: Certify finite congruence conclusions as exact certificates for original inputs; handle singular derivatives/non-full-rank precision with actual relations or justified enclosure/replay.
- **FR-005**: Reproduce the published Somos computation with shared-input relation and the audit's alias correction plus a singular control; evaluate on a real unresolved local-arithmetic obligation where precision loss/resume truly blocks progress with fixed statement/comparable resources/independent review/native proof where required, reporting time/precision/certification cost. No new scheduler/serialization platform/hook/stage/relaxed exactness; local recipe only if real reusable arithmetic merits it. Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: The correlated-value/pickle/joint-conversion and Somos shared-input controls reproduce with the actual installed Sage and documented precision behavior.
- **SC-002**: A real local-arithmetic obligation is established with exact precision/congruence certificates and native/independent verification where required, comparing total precision/time cost and final certification.
- **SC-003**: Any integration is optional existing computation/Sage guidance or focused recipe if justified, with no serialization platform/new role/stage/scheduler.

## Assumptions

- Existing instruction says computations verified in the reproducible Sage environment; no new platform is built.
- Published ZpL experiments use shared object aliasing; independent inputs need their own joint analysis.
