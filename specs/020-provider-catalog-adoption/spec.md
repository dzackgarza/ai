# Feature Specification: Consume OpenCode's native model inventory instead of a second provider catalog

**Feature Directory**: `specs/020-provider-catalog-adoption`

**Issue**: [dzackgarza/ai#74](https://github.com/dzackgarza/ai/issues/74)

**Status**: Draft

**Input**: Issue #74, its specification-analysis comment (AI-074-INVENTORY-01 and AI-074-CREDENTIAL-02), issue #62 and its audit, and the current `opencode/scripts/build_config.py` at `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Problem and design rationale

`build_config.py` independently fetches models.dev, OpenRouter, Google and OpenAI-compatible catalogs, resolves provider credentials, classifies upstream error responses and can send chat-completion probes. Filter compilation reads one models.dev view while partition validation performs its own reads. A filtered `opencode models` listing is not a valid pre-curation inventory: it hides denied IDs and IDs hidden by an old compiled configuration, so it cannot distinguish a genuinely removed allowed ID from one suppressed by configuration. Issue #62 is a symptom of this parallel accounting.

The compiler must consume one authoritative inventory or immutable captured snapshot per operation. The snapshot must distinguish native discovered IDs before local curation from effective selectable output; the same snapshot feeds validation and filter compilation, and the effective output is verified independently through the installed harness. Allow/deny, no-usage and strict unknown-model policies stay in force. Building configuration and catalog validation never invoke a model. A provider that needs a live-answer check uses the existing authorized OpenCode diagnostic with the same effective harness account and location as ordinary use. Only a provider-specific adapter for a capability genuinely absent upstream remains.

## User Scenarios & Testing

### User Story 1 - One captured inventory drives policy and output (Priority: P1)

A maintainer builds or validates provider configuration. The compiler captures the native discovery input once, checks allow/deny/no-usage classifications and unknown IDs against it, compiles the output filters from the same input, and verifies the effective selectable output.

**Independent Test**: `just test-build-config BuildConfigTest.test_one_inventory_for_compile_and_validation` and `BuildConfigTest.test_pre_existing_compiled_config_does_not_hide_new_id`.

**Acceptance Scenarios**:

1. **Given** a fixture with allowed A, denied B, new C, rotated-out D and embedding-only E, plus a pre-existing compiled configuration that hides C, **When** validation runs, **Then** strict mode reports both C (new) and D (rotated-out) and the effective output does not offer B.
2. **Given** the same captured snapshot, **When** filters are compiled, **Then** the compiled configuration and validation use the same object; a second catalog read is not performed.
3. **Given** a provider whose raw catalog includes an embedding-only ID that the native selectable discovery omits, **When** policy validation runs, **Then** the rule in `opencode/configs/providers/AGENTS.md` criterion 2 is preserved or the confirmed upstream gap is recorded explicitly; the domain is not silently shrunk.
4. **Given** the installed stable OpenCode release, **When** T001 inspects its supported CLI/server/plugin model-inventory or refresh surface, **Then** the selected capture point is documented and a filtered post-policy listing is not accepted as the complete pre-curation input.

### User Story 2 - Building never invokes a model; answer diagnostics are separate (Priority: P1)

A maintainer runs the build or partition validation. No chat completion or model probe occurs. An exceptional provider's live-answer criterion 6 is checked only through the existing authorized diagnostic, using the same effective harness account and location as ordinary use.

**Independent Test**: `just test-build-config BuildConfigTest.test_build_and_validation_perform_no_model_invocation` and `BuildConfigTest.test_diagnostic_boundary_preserves_account_and_location`.

**Acceptance Scenarios**:

1. **Given** a HTTP/model boundary stub, **When** `build-config`, `providers-validate` or `providers-debug` runs on captured inventory fixtures, **Then** no completion request is sent.
2. **Given** the historical #54 separation where reauthentication made an OpenCode answer work while shell `KILO_API_KEY` still returned 401, **When** the diagnostic contract is read, **Then** criterion 6 uses the effective OpenCode account and location rather than a relocated shell credential.
3. **Given** a provider whose only missing native capability is a provider-specific field, **When** the implementation is reviewed, **Then** only that bounded adapter remains and duplicated catalog querying, credential resolution and error heuristics are removed.

### Edge Cases

- A missing or unavailable native discovery input fails validation; it does not prove that all models are classified.
- OpenCode's V1 whitelist/blacklist fields are ignored and V2 model status `deprecated` maps to disabled; the compiled output remains a V1 config using `status: "deprecated"` for hidden IDs.
- A provider-specific base URL or auth account remains in provider policy only where needed; the build does not resolve credentials to query catalogs or call models.
- The native discovery input may come from a supported model-catalog transform or refresh surface only after verifying its ordering at the installed stable release; a post-filter view is insufficient.

## Requirements

- **FR-001**: `build_config.py` MUST consume one authoritative native inventory or immutable captured snapshot per compile/validation operation. The snapshot MUST distinguish the pre-curation discovered input from the effective selectable output, and both filter compilation and partition validation MUST use the same discovered input. Effective output MUST be verified independently.
- **FR-002**: The accepted raw non-chat/embedding IDs remain in the provider classification domain as required by criterion 2 of `opencode/configs/providers/AGENTS.md`. If the installed native surface omits them, the implementation must retain only a bounded provider-specific adapter for that missing capability or record a confirmed upstream gap at the owning issue; it must not silently drop the rule.
- **FR-003**: Preserve the allow/deny, no-usage and strict unknown-model policies. With allowed A, denied B, new C, rotated-out D and embedding-only E, including a pre-existing compiled configuration that hides C, strict validation reports C and D and the compiled output does not offer B. A missing or unavailable inventory cannot establish classification.
- **FR-004**: Configuration build and partition validation MUST NOT send model invocation probes or completion requests. Remove duplicated catalog querying (models.dev, OpenRouter, Google, OpenAI-compatible), credential-resolution copies, upstream error classification and the in-script OpenRouter invocation probe that become unnecessary after the native inventory and diagnostic boundary are in place.
- **FR-005**: Live-answer criterion 6 MUST remain at a separate existing authorized OpenCode diagnostic using the same effective harness account and location as the intended consumer. It MUST distinguish catalog presence, authentication failure and a real answer, and preserve the #54 discrepancy as the discriminator. Build and partition-only validation remain catalog operations. No duplicate account resolution or new diagnostic service is added.
- **FR-006**: Keep only provider-specific adapters actually missing upstream. Do not add another catalog provider whenever upstream changes. Update `opencode/configs/providers/AGENTS.md` and `README.md` so their recipes and criteria match the implemented boundary.
- **FR-007**: Issue #62's localized validation behavior consumes the same inventory seam and diff. Issue #66's cleanup work and the core harness are out of scope.

## Success Criteria

- **SC-001**: A fixture with A/B/C/D/E, including a pre-existing compiled configuration hiding C, proves that strict drift reports C and D and the output does not offer B.
- **SC-002**: Build and validation run with zero completion probes on the fixture, and the source has no duplicated catalog fetchers or model-invocation code.
- **SC-003**: The diagnostic documentation and implementation check uses the effective OpenCode account and location and separates catalog presence, auth failure and a real answer.
- **SC-004**: The provider policy classification domain is preserved or an explicit upstream gap is recorded; no new catalog client or service is introduced.

## Assumptions

- The installed stable OpenCode release exposes enough supported inventory/refresh or transform behavior to capture the pre-curation input. The first task verifies the actual mechanism before code changes; a failed capability check is a real gap to record rather than a reason to add a new catalog client.
- Issue #62 owns its regression acceptance and depends on this feature's T001 inventory seam.
