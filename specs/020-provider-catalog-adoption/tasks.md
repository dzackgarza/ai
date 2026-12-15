# Tasks for [adopt OpenCode native model inventory](https://github.com/dzackgarza/ai/issues/74)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: opencode/scripts/build_config.py, opencode/scripts/tests/test_build_config.py, opencode/configs/providers/AGENTS.md, justfile
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-003", "FR-007", "SC-001", "SC-004"]
    evidence = {"pending":"focused inventory, compile and validation fixture checks"}
    goals = []
    description = "Inspect the installed stable OpenCode release's supported native inventory/refresh and model-transform surface; state the chosen capture point and the pre-curation/effective distinction in the provider policy. Introduce one immutable captured inventory input that distinguishes pre-curation discovered IDs from effective selectable output, feeds both compile_model_filters and validate_provider_partitions, and is independently checked against effective output. Add the A/B/C/D/E fixture including a pre-existing compiled configuration hiding C, preserve existing partition branch behavior including #62's separate empty-whitelist skip until #62 T002, preserve the policy classification domain for non-chat/embedding IDs, keep any bounded provider-specific adapter for a missing capability, and add the bounded just test-build-config recipe."
    acceptance = "just test-build-config BuildConfigTest.test_one_inventory_for_compile_and_validation and BuildConfigTest.test_pre_existing_compiled_config_does_not_hide_new_id pass: strict validation reports C and D, output does not offer B, validation and compilation consume the same captured inventory, and the fixture records the native pre-curation domain; no catalog client or new provider adapter is added without a concrete missing capability."

### Unit 2: T002
Paths: opencode/scripts/build_config.py, opencode/scripts/tests/test_build_config.py, opencode/configs/providers/AGENTS.md, opencode/configs/providers/README.md
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-004", "FR-005", "FR-006", "SC-002", "SC-003"]
    evidence = {"pending":"focused no-model-call and diagnostic checks"}
    goals = []
    description = "Remove duplicated models.dev, OpenRouter, Google and OpenAI-compatible catalog fetching, credential-resolution copies, upstream error heuristics, _post_json, and the in-script model invocation probe. Make build and partition validation catalog-only against the captured inventory; move criterion 6 to the existing explicitly invoked OpenCode diagnostic using the same effective harness account and location as ordinary use, distinguishing catalog presence, auth failure and a real answer. Update provider AGENTS.md and README.md and retain only provider-specific adapters with a concrete missing upstream capability."
    acceptance = "just test-build-config BuildConfigTest.test_build_and_validation_perform_no_model_invocation, BuildConfigTest.test_diagnostic_boundary_preserves_account_and_location and BuildConfigTest.test_provider_specific_adapter_only_fills_missing_capability pass; a stub fails on any completion/post request; the existing providers-validate strict exit and providers-debug warn-only behavior remain; the provider docs state the same boundary and account/location rule."
<!-- itree-task-document:v1:end -->
