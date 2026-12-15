# Plan: Successful PDF extraction must reflect actual provider success

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- `opencode/skills/reading-pdfs/extraction/scripts/pdf_extract.py`: delete `_run_pdftotext` and the exception-to-success fallback; validate Docling `ConversionResult.status`/`errors` and requested output contract; stage artifacts privately and publish them together after success; preserve previous valid outputs on failure; carry explicit conversion/producer/completion metadata into cache identity and summaries; remove the mtime-only fallback upgrade and fallback relabeling.
- `opencode/skills/reading-pdfs/extraction/extraction.md`: remove the fallback output promise and state the actual failure/publication/cache contract.
- New focused tests under `tests/pdf-reading/` and a bounded `just test-pdf-extraction case=""` recipe; keep provider preparation and real-provider checks outside the focused fixture loop.

## Design decisions

- Success is determined by the provider's actual successful conversion status plus the requested artifact contract, never by catching an exception and writing another engine's text/empty arrays.
- Artifact generation happens in a temporary staging location and only replaces the published artifact set after all requested outputs succeed; a prior valid set stays untouched on failure. The cache metadata records producer, options, artifact set and completion state.
- `pdftotext` and text-layer fallbacks are removed from this path. Explicit OCR provider routing remains owned by the OCR leaf, and Zotero library routing is unchanged.
- Issue #75's table-engine removal is coordinated but separate: this plan removes the false conversion/cache success boundary; #75 removes the handwritten table reconstruction and LaTeX writer. Publication/cache semantics are owned here and must not be duplicated by #75.

## Test boundary

Focused fixture checks use injected/recorded Docling outcomes and disposable temporary directories through `pdf_extract.main`:

- `just test-pdf-extraction PdfExtractionFailureTest.test_failed_conversion_publishes_no_empty_manifest_or_fallback_success`
- `just test-pdf-extraction PdfExtractionFailureTest.test_fallback_layout_file_is_never_served_as_cached_docling`
- `just test-pdf-extraction PdfExtractionFailureTest.test_failure_preserves_previous_valid_artifacts_and_no_fresh_sentinel`
- `just test-pdf-extraction PdfExtractionFailureTest.test_successful_cache_identity_and_reuse_distinguish_zero_tables_from_failure`

The real-provider acceptance on #77 runs the actual selected Docling provider on a real PDF with figures/tables in an isolated directory, checks all published links and metadata, then reruns for cache reuse. Provider installation/preparation is explicit and separate; no broad suite or network probe is part of the focused edit loop.

## Order

T001 lands the failing regression fixture/recipe before correction (bug route). T002 removes the forbidden fallback, validates provider outcome, makes publication atomic and repairs cache metadata, then the unchanged T001 tests and real-provider acceptance pass.
