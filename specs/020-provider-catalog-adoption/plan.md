# Plan: Consume OpenCode's native model inventory instead of a second provider catalog

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- `opencode/scripts/build_config.py`: replace independent models.dev/OpenRouter/Google/OpenAI-compatible catalog fetches, credential resolution, upstream error classification and model-invocation probing with one captured native inventory input consumed by `compile_model_filters` and `validate_provider_partitions`; verify effective output through the installed harness; keep only the provider-specific adapter actually missing upstream.
- `opencode/configs/providers/AGENTS.md` and `opencode/configs/providers/README.md`: state the native inventory/pre-curation versus effective-selection boundary, the no-model-call build/validation rule, the criterion 6 account/location diagnostic, and the retained classification domain.
- `opencode/scripts/tests/test_build_config.py` and `just test-build-config case=""`: focused fixture tests and bounded recipe for the inventory contract, strict/warn behavior, no model invocation and diagnostic boundary.
- `justfile`: expose the focused recipe and keep existing `providers-validate` / `providers-debug` entry points.

## Design decisions

- **Inventory seam.** Before changing code, inspect the installed stable OpenCode release and its supported CLI/server model-inventory and refresh surface (including any model-catalog transform ordering) to choose the supported capture point. Capture the pre-curation discovered IDs once. The effective selectable output is read separately through the native listing. Do not treat the filtered `opencode models` output as the complete pre-curation inventory.
- **Policy domain.** Keep the provider policy's classification domain, including non-chat/embedding IDs. If the native pre-curation input omits those IDs, retain one bounded provider-specific adapter for that missing field or record the confirmed upstream gap; do not remove criterion 2 silently.
- **No build-time probes.** Filter compilation and provider partition validation use catalog/inventory data only. Remove `_post_json`, `check_openrouter_model_invocation`, rate-limit heuristics and duplicate catalog fetches as their policies move to the snapshot or a bounded adapter. Criterion 6 is an explicitly invoked diagnostic using the same effective harness account and location; `opencode run -m <provider>/<model>` is the existing ordinary-answer surface. Preserve #54 as the account/location discriminator.
- **Output verification.** Compile the V1-compatible filters from the captured catalog, using `status: "deprecated"` for hidden IDs. Independently check that effective listing omits denied B and respects the allow/deny/no-usage policy.

## Test boundary

The fixture inventory contains allowed A, denied B, new C, rotated-out D and embedding-only E; one case starts from a pre-existing compiled configuration that hides C. A stub at the HTTP/model boundary fails if any model invocation is attempted. Exact checks use `just test-build-config` one case at a time:

- `BuildConfigTest.test_one_inventory_for_compile_and_validation`
- `BuildConfigTest.test_pre_existing_compiled_config_does_not_hide_new_id`
- `BuildConfigTest.test_build_and_validation_perform_no_model_invocation`
- `BuildConfigTest.test_diagnostic_boundary_preserves_account_and_location`
- `BuildConfigTest.test_provider_specific_adapter_only_fills_missing_capability`

Preparation and provider-network calls remain outside the focused loop; fixtures use captured inventory data and a stubbed effective listing. No live model calls are made in tests.

## Order

T001 establishes the native inventory capture/snapshot contract and fixture-driven compile/validation behavior, including the pre-curation/effective distinction and classification domain. T002 removes the duplicated catalog/probe/error-heuristic code and moves criterion 6 to the existing diagnostic boundary, updating the provider documentation and keeping the focused tests passing. Issue #62 T001 consumes T001's inventory seam.
