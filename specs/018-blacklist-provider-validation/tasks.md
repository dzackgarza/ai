<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks for blacklist-only provider validation (dzackgarza/ai#62)

- **Feature:** `018-blacklist-provider-validation`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks for blacklist-only provider validation
- **Deliverable:** Tasks for blacklist-only provider validation
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 2h

### U01 (T001) — 1h [standard]
Paths: opencode/scripts/tests/test_build_config.py
- [ ] T001 Add focused validator tests using the accepted #74 captured inventory seam. Include an empty-whitelist Ollama fixture with a blacklisted ID, a local-discovery completion model absent from both lists, a strict-versus-debug exit discriminator, a fully accounted success case, unavailable-inventory failure, and the provider-ID narrow-allowlist discriminator without restoring a VectorEngine fragment. *(after: dzackgarza/ai#74:T001)*
  - Acceptance: On the parent revision, just test-build-config BuildConfigTest.test_blacklist_only_fragment_reports_unclassified_live_id and BuildConfigTest.test_ollama_local_discovery_inventory_reaches_partition_diff fail because _diff_live_ids returns no unclassified issue for the empty whitelist or the local discovery inventory does not reach the diff.

### U02 (T002) — 1h [standard]
Paths: opencode/scripts/build_config.py, opencode/scripts/tests/test_build_config.py
- [ ] T002 Remove the empty-whitelist skip in _diff_live_ids while preserving the independent NARROW_ALLOWLIST_PROVIDERS branch, strict providers-validate exit, warn-only providers-debug behavior, and the #74 inventory snapshot for Ollama local discovery. Do not add a catalog client or alter current Kilo policy. *(after: T001)*
  - Acceptance: The T001 checks pass; just test-build-config BuildConfigTest.test_blacklist_only_strict_validation_and_debug_exit_codes and BuildConfigTest.test_narrow_allowlist_exception_is_provider_id_selected pass; every live ID in the fixture reaches the existing partition diff, strict validation returns nonzero on drift, and debug remains warn-only.
