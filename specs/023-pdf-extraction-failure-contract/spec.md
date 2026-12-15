# Feature Specification: Successful PDF extraction must reflect actual provider success

**Feature Directory**: `specs/023-pdf-extraction-failure-contract`

**Issue**: [dzackgarza/ai#77](https://github.com/dzackgarza/ai/issues/77)

**Status**: Draft

**Input**: Issue #77, its audit-classification correction comment, `opencode/skills/reading-pdfs/extraction/extraction.md`, `opencode/skills/reading-pdfs/extraction/scripts/pdf_extract.py`, and the top-level `reading-pdfs` routing rules.

## Problem and design rationale

The structured extraction entrypoint catches every Docling exception, runs `pdftotext -layout`, writes `[]` into requested figure and table manifests, prints a summary and returns zero. This turns failure to perform structured extraction into apparent success and empty artifacts. A later run can also choose a pre-existing `.layout.txt` when Docling Markdown is absent and label the fallback as a cached Docling result because freshness checks only presence/mtime and the engine string. `_run_docling` also ignores `ConversionResult.status` and `errors` and removes/writes artifacts before all requested extraction has completed.

The required correction removes this success path. Build configuration is not involved: the structured PDF path must use Docling's actual provider outcome and the existing OCR/shared extraction owners, preserve valid previous output while a new attempt runs, publish complete artifacts only after the requested extraction succeeds, and keep cache identity tied to the actual successful conversion, options and artifact set. The `pdftotext` fallback and stale documentation that lists it as a normal result are deleted. Zotero's existing attachment extraction ownership remains untouched.

## User Scenarios & Testing

### User Story 1 - A failed conversion fails the command and publishes no false success (Priority: P1)

A user runs the documented extraction command on a PDF whose conversion or artifact publication fails. The command returns a non-success result with the actual provider error/status. It neither writes empty requested manifests nor relabels an existing fallback as a fresh Docling cache.

**Independent Test**: `just test-pdf-extraction PdfExtractionFailureTest.test_failed_conversion_publishes_no_empty_manifest_or_fallback_success` and `test_fallback_layout_file_is_never_served_as_cached_docling`.

**Acceptance Scenarios**:

1. **Given** a Docling exception during conversion, **When** `pdf_extract.py` runs, **Then** it exits nonzero, leaves no newly written empty `figures.json`/`tables.json`, and does not publish a `pdftotext-fallback` success summary.
2. **Given** an existing valid extraction and a failed new attempt, **When** the new attempt exits, **Then** the previous valid artifacts remain intact and readable, and no partial new artifact becomes a fresh success sentinel.
3. **Given** an existing `.layout.txt` from a weaker path and no Docling Markdown, **When** the command runs, **Then** it never serves the layout file as a cached Docling success.
4. **Given** a partially converted `ConversionResult` or one with errors, **When** extraction runs, **Then** the status/errors are validated and partial conversion cannot become a complete artifact.

### User Story 2 - Successful extraction and cache reuse remain available (Priority: P1)

A user runs the documented command on a real PDF with figures and tables through the actual selected provider. Successful normal requests deliver requested text, figures, tables, labels, crops and provenance; a later unchanged request reuses the complete cache.

**Independent Test**: The real-provider acceptance on #77 runs the normal command on a real PDF and reopens/re-runs it; the fixture tests verify cache metadata and artifact set identity.

**Acceptance Scenarios**:

1. **Given** a genuine successful conversion with requested figures and tables, **When** extraction completes, **Then** all requested artifacts, manifests, labels, crops and provenance are published together and readable.
2. **Given** a successful extraction where the document genuinely has zero tables, **When** extraction reports completion, **Then** success is distinguished from failed table extraction by the validated provider outcome and requested options.
3. **Given** a later request with unchanged inputs and options, **When** extraction runs, **Then** the complete cached result is reused with its true producer and completion state; a request for another presentation does not invalidate the expensive extraction.
4. **Given** an artifact-publication failure partway through a new attempt, **When** the command returns, **Then** no incomplete files are published as fresh successful artifacts and previous valid outputs remain.

### Edge Cases

- Provider credential or service failure is not converted to another extraction engine's success; the existing OCR leaf/provider owner handles fallback by explicit choice, not inside this success path.
- Existing Zotero attachments remain read-only and are never re-extracted; the top-level `reading-pdfs` library routing stays unchanged.
- The cache identity includes actual successful conversion outcome, requested options and artifact set; mtime/presence alone cannot upgrade an older weaker run.
- Issue #75's removal of the handwritten table engine is separate; replacing that engine alone does not fix the conversion failure boundary.

## Requirements

- **FR-001**: Remove `_run_pdftotext` and the blanket exception-to-success fallback from `pdf_extract.py`. Correct `extraction.md` and any other stale output documentation that lists the fallback as a normal result.
- **FR-002**: Validate the provider's actual `ConversionResult` status/errors and the requested output contract before declaring success. A partial conversion or an error result must not become a complete artifact merely because a document object exists. A genuine successful extraction with zero tables is distinct from failed table extraction.
- **FR-003**: Preserve the supported conversion/artifact integration so successful normal requests deliver requested text, figures, tables, labels, crops and provenance through established provider exports and existing owners. Do not build another extraction engine or write placeholder arrays.
- **FR-004**: Publish completed artifacts together only after the requested extraction succeeds. Preserve valid previous outputs while a new extraction is attempted. Failed attempts must not overwrite genuine results with empty arrays or publish incomplete files as fresh successful sentinels.
- **FR-005**: Derive cache identity and result metadata from the actual successful conversion, requested options and artifact set. A cached artifact must retain its true producer and completion state. Remove the mtime-only branch that upgrades a weaker or failed run into Docling success; do not invalidate a complete expensive extraction merely for a different presentation request.
- **FR-006**: Focused failure tests exercise a provider exception, explicit failure status/errors, partial conversion, artifact-publication failure, previous-output preservation and reopen/re-run cache checks through the public entrypoint. A real-provider acceptance on #77 runs the normal command on a real PDF containing figures/tables, verifies artifacts, and verifies failure isolation in isolated files.
- **FR-007**: Preserve top-level `reading-pdfs` Zotero-first routing and do not re-extract existing Zotero attachments. Issue #75 owns the separate removal of the copied table engine and LaTeX writer.

## Success Criteria

- **SC-001**: No Docling failure path executes `pdftotext`, writes empty requested manifests or returns zero success.
- **SC-002**: A genuine success publishes complete requested artifacts and supports cache reuse with true producer/completion metadata; genuine zero tables are not confused with failure.
- **SC-003**: A failure or publication failure preserves previous valid output and never produces a false cached Docling result.
- **SC-004**: The documented command works on a real PDF through the actual provider, and `extraction.md` contains no stale fallback promise.

## Assumptions

- Docling remains the default structured provider; existing OCR leaves remain the owner of explicitly chosen OCR fallback.
- Real-provider acceptance uses an available PDF fixture and provider environment; focused fixture tests do not require network calls or model inference.
