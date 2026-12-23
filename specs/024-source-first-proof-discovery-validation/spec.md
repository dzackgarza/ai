# Feature Specification: Validate source-first proof discovery on real mathematical assignments

**Feature Directory**: `specs/024-source-first-proof-discovery-validation`

**Issue**: [dzackgarza/ai#51](https://github.com/dzackgarza/ai/issues/51)

**Status**: Draft

**Input**: Issue #51 body and all its comments, including any specification-analysis corrections. Existing feature `specs/003-source-first-proof-discovery` delivered the skill section, gate references and `new_obstruction` return. This feature owns only the remaining open work recorded in issue #51's revised body and its 2026-12-12 specification analysis, without editing feature directories 000–016.

## Problem and design rationale

The source-first workflow and skill changes for #51 are delivered, but issue #51's completion condition is not established. The remaining requirement (`specs/003` FR-007/T004) is a real-assignment inspection: on an actual statement assignment read the existing statement source context, actual definitions and source/library locators; on an actual proof assignment that reached an obstruction read `scout.md` and `attempts.md`, and determine whether the worker found and used or adapted pertinent mathematics and changed its route at the obstruction. The 2026-12-12 audit found that the old evidence contract named `attempts.md` for the statement run and allowed a proof run that never exercised `diagnose-attempt`. The thirty-plus evidence comments after #51 describe candidate discovery methods and failed/successful research examples; #51's revised completion section says they are evidence for a possible follow-up change, not 26 extra closure experiments or closure conditions, and any needed method is filed as its own work unit.

## User Scenarios & Testing

### User Story 1 - Statement evidence uses the existing statement artifacts (Priority: P1)

**Independent Test**: Inspect a real statement run under the changed workflow and read its source context, actual definitions and source/library locators.

**Acceptance Scenarios**:

1. Given a real statement assignment, When the inspection reads the run directory, Then it uses the statement source/context artifacts, not a nonexistent proof `attempts.md`.
2. Given the same run, When the report records what happened, Then it cites exact source/library locators and whether the worker reused or adapted pertinent mathematics.

### User Story 2 - Proof evidence exercises an actual obstruction (Priority: P1)

**Independent Test**: Choose or inspect a real proof assignment that reached the obstruction path and read its `scout.md` and `attempts.md`.

**Acceptance Scenarios**:

1. Given a proof run that reached `diagnose-attempt` with `new_obstruction`, When inspected, Then the report records the mathematical reason, the new search and whether the route changed, with locators.
2. Given a proof run that accepted on the first candidate without an obstruction, When it is the only available run, Then inspect an additional real run rather than claiming the obstruction behavior was exercised.
3. Given the inspection shows the method was not followed or ineffective, When it warrants a change, Then the minimal skill/workflow change is made under a new authorized work unit rather than silently closing #51.

### Edge Cases

- A statement run has no `attempts.md`; absence is normal, not a defect.
- A proof run need not reach an obstruction; an additional real run is required for the obstruction evidence.
- Search logs, gate advances and synthetic workflow tests do not demonstrate mathematical research effectiveness.
- One real inspection does not prove a population-wide success rate; report facts and limits separately.

## Requirements

- **FR-001**: Read a real statement assignment's existing source context, definitions, source/library locators and statement artifacts; do not require proof-run artifacts from the statement workflow.
- **FR-002**: Read a real proof assignment that reached the obstruction path; inspect `scout.md` and `attempts.md` for the mathematical obstruction, the search performed, the route chosen and any adapted mathematics, with locators.
- **FR-003**: Record on #51 whether the worker found and used/adapted pertinent mathematics and whether its approach changed at an obstruction; report the actual mathematical outcome and resource evidence, not gate advances or search counts.
- **FR-004**: If the inspection shows the method is not followed or not effective, make only the smallest evidence-supported change to the existing mathematics skill and/or research workflow; otherwise record the no-change finding. A needed new method is its own work unit.
- **FR-005**: Preserve P, defining semantics, one-way statement/proof separation, native Comparator/kernel checks and publication. Do not implement a second search service, mandatory literature inventory, reviewer role, stage or ledger from the candidate comments.
- **FR-006**: Keep the candidate methods and research examples in #51 comments as evidence/calibration, not closure obligations; no new experiment is required to close #51 beyond the real-run inspection and any change it warrants.
- **FR-007**: Analyze the relevant original transcripts and corroborate them with actual work, artifacts and outcomes; ground every proposed remediation in a traceable, previously observed concrete failure; establish a real baseline and evaluate effectiveness on comparable actual mathematical assignments, distinguishing measured outcomes from hypotheses and untested recommendations, as required by #109's owner clarification of 2026-12-14.

## Success Criteria

- **SC-001**: #51 records the corrected real-run inspection with statement source/context locators and a proof run that actually exercised the obstruction path.
- **SC-002**: The inspection states whether pertinent mathematics was found and used/adapted and whether the route changed, with exact locators.
- **SC-003**: Any change is minimal, confined to the existing skill/workflow owners, and supported by the observed failure; the no-change outcome is also explicit.

## Assumptions

- Feature 003 and its completed T001–T003 are prior delivered work and remain unchanged.
- The issue's revised completion section and 2026-12-12 audit define the binding scope; individual comment requests are candidate evidence unless re-derived.
