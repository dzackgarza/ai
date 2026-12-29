<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks for PDF extraction failure contract (dzackgarza/ai#77)

- **Feature:** `023-pdf-extraction-failure-contract`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks for PDF extraction failure contract
- **Deliverable:** Tasks for PDF extraction failure contract
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 2h

### U01 (T001) — 1h [standard]
Paths: tests/pdf-reading/test_failure_boundary.py, justfile
- [ ] T001 Add focused public-entrypoint regression fixtures for a Docling exception, explicit ConversionResult failure status/errors, partial conversion, an existing weaker .layout.txt, previous valid artifact preservation on a failed replacement, artifact-publication failure, and cache identity/reuse including genuine zero tables versus failed table extraction. Add the bounded just test-pdf-extraction case recipe; use injected provider outcomes and disposable files so the focused check needs no network or heavy extraction.
  - Acceptance: On the parent revision, just test-pdf-extraction PdfExtractionFailureTest.test_failed_conversion_publishes_no_empty_manifest_or_fallback_success fails because the command exits zero, runs pdftotext and writes empty requested manifests, and PdfExtractionFailureTest.test_fallback_layout_file_is_never_served_as_cached_docling fails because the layout file is reported as a cached Docling result.

### U02 (T002) — 1h [standard]
Paths: opencode/skills/reading-pdfs/extraction/scripts/pdf_extract.py, opencode/skills/reading-pdfs/extraction/extraction.md, tests/pdf-reading/test_failure_boundary.py
- [ ] T002 Remove _run_pdftotext and the blanket exception-to-success path; validate Docling status/errors and the requested output contract; stage and publish artifacts atomically only after success while preserving prior valid outputs; derive cache metadata from actual successful conversion, options and artifact set; delete the mtime-only fallback upgrade and stale fallback documentation; preserve Zotero routing. Keep issue #75's table-engine removal separate. *(after: T001)*
  - Acceptance: The unchanged T001 checks pass; successful fixture extraction and cache reuse pass with true producer/completion metadata and zero-table distinction; extraction.md names no pdftotext fallback result; a real PDF with figures/tables through the actual selected provider publishes complete readable artifacts and a later unchanged request reuses cache; failure reopens without empty manifests or false cached Docling labels.
