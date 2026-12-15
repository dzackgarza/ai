# Feature Specification: Complete worker disk measurement and scheduling evidence

**Feature Directory**: `specs/017-disk-measurement-completeness`

**Issue**: [dzackgarza/ai#60](https://github.com/dzackgarza/ai/issues/60)

**Status**: Draft

**Input**: The issue body and its three comments (including the specification-analysis report) for issue #60. The measured defect is the remaining incomplete-inventory path after the root-access repair in `ef6e1344` and `4978d528`.

## Problem and design rationale

`spec-kit/workflows/disk.py` checks that each measurement root can be listed, but it ignores the exit status of `du` and `find`, counts `du` stderr lines as `unreadable`, and builds a report even when a descendant or a copy scan failed. A readable root with an inaccessible project-home descendant therefore produces a successful report with `due: no` or an empty `copies` list. The disk-repair workflow trusts that report, and `scripts/openmath-disk-due` treats any recent report timestamp as a reason to skip another pass.

The required result is a measurement that is either complete for its two roots or a failure with the actual measurement error; equivalent provider-side inventory, if supplied by the environment owner, is acceptance evidence on #60. Incompleteness must not satisfy the repair prerequisite, suppress another measurement, or produce an affirmative empty inventory. The existing capacity floor and the repair ownership rules remain unchanged.

## User Scenarios & Testing

### User Story 1 - An incomplete scan fails instead of reporting an empty filesystem (Priority: P1)

An operator or workflow runs `disk.py measure` on a readable root whose descendant is inaccessible. The command fails with the failing path and status. It does not publish a successful report or an affirmative `due: no`.

**Independent Test**: Run `just test-disk-repair DiskRepairTest.test_inaccessible_descendant_fails_instead_of_publishing_complete_measurement`.

**Acceptance Scenarios**:

1. **Given** a readable root with one mode-000 descendant containing a known environment copy, **When** measurement runs, **Then** the command exits nonzero with the failed descendant, does not publish a successful report, and does not return `copies: []` or `due: no`.
2. **Given** a complete readable tree, **When** measurement runs, **Then** it returns the same stores, copies, UID, timestamps and disk usage as the existing complete path.
3. **Given** a `find` or per-copy `du` failure, **When** `copies` runs, **Then** measurement fails with the failing path instead of returning a partial copy list.
4. **Given** a measurement failure in `disk-repair.yml`, **When** the workflow runs, **Then** it stops before the no-work completion or attribution gate.

### User Story 2 - Scheduling never treats an invalid recent report as complete evidence (Priority: P1)

An orchestrator cycle reads a recent disk record. Only a complete measurement report suppresses a new measurement pass; equivalent provider-side evidence, if supplied by the environment owner, is recorded on #60 rather than treated as a runtime report convention.

**Independent Test**: Run `just test-openmath-disk-due OpenMathDiskDueTest.test_incomplete_recent_measurement_does_not_suppress_a_pass`.

**Acceptance Scenarios**:

1. **Given** a recent report from the old schema or one marked incomplete, **When** `openmath-disk-due` runs, **Then** it still names a due pass.
2. **Given** a recent complete report, **When** `openmath-disk-due` runs, **Then** it keeps the 24-hour suppression behavior.
3. **Given** an incomplete measurement on a worker, **When** the workflow and scheduler consume it, **Then** neither claims recovery nor dispatches another pass on unchanged successful-measurement inputs.

### Edge Cases

- A root cannot be listed at all: the existing root-access failure remains, with no published report.
- `du` emits a descendant error while still writing parent rows: parent rows do not establish completeness.
- A provider-side inventory supplying the whole owner/store view is external evidence recorded on #60 with explicit provider provenance and the same store/copy schema; this feature does not add a runtime inventory service.
- The capacity floor remains a separate gate and is never weakened by a measurement failure.

## Requirements

- **FR-001**: `measure` MUST check the return status of every `du` and `find` command it relies on. A nonzero status or reported failed path MUST fail the measurement with the actual path and status; neither stderr line counts nor nonempty stdout establish completeness.
- **FR-002**: A complete measurement MUST be published only after both roots and the copy scan complete. A failed measurement MUST NOT publish a report with `due`, empty `copies`, or an apparently complete store list.
- **FR-003**: The report MUST carry an explicit completion indicator and schema identity. Existing readers MUST reject legacy or incomplete reports for scheduling and prerequisite decisions.
- **FR-004**: `disk-repair.yml` MUST fail at the measurement step on an incomplete scan and MUST NOT reach its no-work completion or attribution gate from partial data. The existing capacity floor and repair policy remain in force.
- **FR-005**: `openmath-disk-due` MUST suppress a new pass only for a recent complete report. A recent invalid or legacy report MUST NOT suppress the pass. Equivalent provider-side evidence, if recorded by the environment owner, is acceptance evidence on #60 rather than a new measurement adapter in this feature.
- **FR-006**: The focused tests MUST include the reproduced separating case: readable roots, one inaccessible project-home descendant containing a known environment copy, and another readable payload; they MUST also preserve complete inventory, copy detection, floor comparison and workflow behavior.
- **FR-007**: Acceptance on #60 MUST include a real worker measurement that reaches attribution with actual store rows, or explicit provider-side inventory supplying equivalent evidence, without relaxing the capacity gate.

## Success Criteria

- **SC-001**: The inaccessible-descendant fixture exits nonzero, names the failed path and publishes no complete or no-work report.
- **SC-002**: A recent incomplete or legacy report no longer suppresses a due pass; a recent complete report still does.
- **SC-003**: Complete measurements preserve every existing store, copy, UID, floor and repair report field and behavior.
- **SC-004**: A real worker measurement or provider-side equivalent is recorded on #60 with actual attribution rows.

## Assumptions

- Provider-side inventory, if used, is supplied by the environment/provider owner at its existing boundary. This feature does not create an inventory service or a second measurement daemon.
- Issue #66 cleanup consolidation and issue #2 MCP scope are separate.
