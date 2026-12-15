# Feature Specification: Report unclassified models for blacklist-only provider fragments

**Feature Directory**: `specs/018-blacklist-provider-validation`

**Issue**: [dzackgarza/ai#62](https://github.com/dzackgarza/ai/issues/62)

**Status**: Draft

**Input**: Issue #62, its specification-analysis comment (AI-062-LOCAL-CATALOG-01 and AI-062-STRICT-02), and the provider policy in `opencode/configs/providers/AGENTS.md`.

## Problem and design rationale

`_diff_live_ids` in `opencode/scripts/build_config.py` skips the unaccounted-model check whenever a fragment has an empty whitelist. A blacklist-only fragment therefore hides every live ID that neither its whitelist nor its blacklist names. The Ollama fragment has no endpoint or model definitions and relies on OpenCode's local discovery; a newly discovered local completion model can escape the diff unless the authoritative installed-harness inventory reaches the validator. The strict exit is computed from the returned issue list, so omitted issues also produce a false successful validation.

The correction keeps the provider policy unchanged: partition drift is reported through the shared diff, `providers-validate` exits nonzero on drift, `providers-debug` remains warn-only, and the narrow-allowlist provider exception remains selected by provider ID. The local-discovery case must use the authoritative inventory contract established by #74, not a second catalog fetcher in this issue.

## User Scenarios & Testing

### User Story 1 - A blacklist-only fragment reports every unclassified live ID (Priority: P1)

A maintainer runs `just providers-validate ollama` after a new local model appears. The provider fragment has an empty whitelist and blacklists known IDs. The diagnostic names the new ID as absent from both lists and strict validation exits 1.

**Independent Test**: Run `just test-build-config BuildConfigTest.test_blacklist_only_fragment_reports_unclassified_live_id`.

**Acceptance Scenarios**:

1. **Given** an Ollama fragment with an empty whitelist and a captured local-discovery inventory containing a known blacklisted ID and a new completion ID, **When** partition validation runs, **Then** the new ID is reported through the shared diff.
2. **Given** that same fixture with a provider that is not narrow-allowlisted, **When** `providers-validate` runs in strict mode, **Then** it exits nonzero; **When** `providers-debug` runs, **Then** it reports the issue without failing.
3. **Given** every live ID is classified, **When** strict validation runs, **Then** it succeeds.
4. **Given** the narrow-allowlist exception for `vectorengine` (which remains disabled in `config_skeleton.json` and has no fragment), **When** its provider-ID branch is exercised in the existing validator test, **Then** it still skips the unaccounted-model check independently of empty-whitelist behavior.

### Edge Cases

- A missing or unavailable discovery input cannot establish that all provider models are classified; the validator must not silently succeed.
- A blacklist-only fragment with no live IDs is accounted for and reports no unclassified ID.
- Local Ollama completion inventory comes from the #74 captured native inventory or snapshot, including the local daemon discovery path; it is not the separate Ollama Cloud catalog.
- Historical Kilo authentication state is not a prerequisite or a test condition.

## Requirements

- **FR-001**: `_diff_live_ids` MUST compute `unaccounted = live_ids - (whitelist | blacklist)` and report every unclassified ID for a blacklist-only fragment exactly as it does for other fragments. The empty-whitelist skip branch is removed.
- **FR-002**: The local Ollama-discovery acceptance MUST run the production validator with an empty-whitelist Ollama fragment and an actual local-discovery inventory containing an extra completion model. The missing ID MUST reach the existing partition diff and make strict validation fail. The inventory MUST come from the authoritative native inventory/snapshot boundary of #74; no permanent second local catalog fetcher is added.
- **FR-003**: `NARROW_ALLOWLIST_PROVIDERS` remains selected by provider ID. The test exercises its exception without reintroducing a VectorEngine fragment; the disabled provider in `config_skeleton.json` stays disabled.
- **FR-004**: With a known blacklisted ID and an additional unknown ID, the diagnostic names the unknown ID, `providers-debug` stays warn-only, and `providers-validate` returns nonzero. With every ID accounted for, strict validation succeeds. A missing or unavailable inventory does not establish classification.
- **FR-005**: The current Kilo allow/account policy is unchanged; the generic blacklist-only regression does not depend on historical authentication state.

## Success Criteria

- **SC-001**: The empty-whitelist branch is absent; the shared diff reports the unknown ID for every blacklist-only fragment.
- **SC-002**: The real strict and debug entry paths produce the required exit status and warning behavior on the fixture.
- **SC-003**: The Ollama local-discovery fixture fails strict validation for the extra completion model without adding a catalog client.
- **SC-004**: The narrow-allowlist provider exception still passes its independent provider-ID discriminator.

## Assumptions

- Issue #74 owns the native inventory/snapshot seam. This feature consumes that seam and owns only the validator/regression behavior.
- Live provider calls are not required for the focused regression; captured inventory fixtures exercise the real validator boundary.
