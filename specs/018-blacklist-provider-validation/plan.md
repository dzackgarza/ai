# Plan: Report unclassified models for blacklist-only provider fragments

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- `opencode/scripts/build_config.py`: remove the `elif not whitelist:` skip in `_diff_live_ids`, retaining the independent `NARROW_ALLOWLIST_PROVIDERS` provider-ID branch and the shared partition arithmetic. Consume the #74 inventory snapshot for Ollama local discovery; do not add another catalog fetch.
- `opencode/scripts/tests/test_build_config.py`: add the blacklist-only fixture, local Ollama discovery fixture, strict/debug assertion and narrow-allowlist discriminator against the real validator and recipe behavior.
- The #74 inventory seam is a prerequisite: `dzackgarza/ai#74:T001`.

## Design decisions

- The generic empty-whitelist skip is deleted. The narrow-allowlist exception remains a provider-ID decision (`vectorengine`) and is tested without restoring its disabled fragment.
- The local Ollama fixture uses an immutable captured inventory from #74's native discovery boundary. It must contain a completion model absent from the fragment and from any stale catalog view; that ID reaches `_diff_live_ids`.
- Warn-only and strict behavior stay in the existing `providers-debug` and `providers-validate` paths; no new validation command or catalog client is introduced.

## Test boundary

The focused recipe is `just test-build-config <case>` (added by #74 T001) and exact cases:

- `just test-build-config BuildConfigTest.test_blacklist_only_fragment_reports_unclassified_live_id`
- `just test-build-config BuildConfigTest.test_blacklist_only_strict_validation_and_debug_exit_codes`
- `just test-build-config BuildConfigTest.test_ollama_local_discovery_inventory_reaches_partition_diff`
- `just test-build-config BuildConfigTest.test_narrow_allowlist_exception_is_provider_id_selected`

T001 adds the failing regression before the one-line branch removal and acceptance checks. T002 removes the branch and keeps the independent exception; the unchanged T001 tests must pass.

## Order

T001 depends on #74 T001 for the captured inventory seam and adds the red regression. T002 fixes `_diff_live_ids` and the inventory consumption path while preserving the existing recipes.
