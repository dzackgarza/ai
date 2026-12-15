# Tasks for [blacklist-only provider validation](https://github.com/dzackgarza/ai/issues/62)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: opencode/scripts/tests/test_build_config.py
- [ ] T001 id = "T001"
    order = 0
    prerequisites = ["dzackgarza/ai#74:T001"]
    requirements = ["FR-001", "FR-002", "FR-004", "SC-001", "SC-002", "SC-003"]
    evidence = {"pending":"focused red regression"}
    goals = []
    description = "Add focused validator tests using the accepted #74 captured inventory seam. Include an empty-whitelist Ollama fixture with a blacklisted ID, a local-discovery completion model absent from both lists, a strict-versus-debug exit discriminator, a fully accounted success case, unavailable-inventory failure, and the provider-ID narrow-allowlist discriminator without restoring a VectorEngine fragment."
    acceptance = "On the parent revision, just test-build-config BuildConfigTest.test_blacklist_only_fragment_reports_unclassified_live_id and BuildConfigTest.test_ollama_local_discovery_inventory_reaches_partition_diff fail because _diff_live_ids returns no unclassified issue for the empty whitelist or the local discovery inventory does not reach the diff."

### Unit 2: T002
Paths: opencode/scripts/build_config.py, opencode/scripts/tests/test_build_config.py
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-001", "FR-002", "FR-003", "FR-004", "FR-005", "SC-001", "SC-002", "SC-003", "SC-004"]
    evidence = {"pending":"focused validator checks"}
    goals = []
    description = "Remove the empty-whitelist skip in _diff_live_ids while preserving the independent NARROW_ALLOWLIST_PROVIDERS branch, strict providers-validate exit, warn-only providers-debug behavior, and the #74 inventory snapshot for Ollama local discovery. Do not add a catalog client or alter current Kilo policy."
    acceptance = "The T001 checks pass; just test-build-config BuildConfigTest.test_blacklist_only_strict_validation_and_debug_exit_codes and BuildConfigTest.test_narrow_allowlist_exception_is_provider_id_selected pass; every live ID in the fixture reaches the existing partition diff, strict validation returns nonzero on drift, and debug remains warn-only."
<!-- itree-task-document:v1:end -->
