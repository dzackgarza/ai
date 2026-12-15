# Feature Specification: Provider-owned table geometry and existing LaTeX writer

**Feature Directory**: `specs/021-pdf-table-provider-ownership`

**Issue**: [dzackgarza/ai#75](https://github.com/dzackgarza/ai/issues/75)

**Status**: Draft

**Input**: Issue #75, its specification-analysis comment (AI-75-TABLE-ARTIFACT-CONTRACT-01), `opencode/skills/reading-pdfs/extraction/extraction.md`, and `opencode/skills/reading-pdfs/extraction/scripts/{pdf_extract.py,table_agent.py,table_cleanup.py}`.

## Problem and design rationale

The extraction skill already calls Docling and retains its typed table, HTML and structure artifacts, but the same production path runs the 1,229-line `table_agent.py`, which independently clusters rotated words into columns, guesses grouped/paired headers, drops rows, arbitrates cell text with hard-coded confidence values and writes TeX itself. That duplicates table recognition and document writing. Its handwritten `agent.json`, confidence fields and synthesized `.tex` also define the current consumer links, so deleting it requires updating the manifest and Markdown artifact block together.

Docling or an already-supported extraction provider must own cell geometry and row/column spans. A structured table goes to the existing maintained document writer (Pandoc) for LaTeX rather than a second TeX renderer. Preserve the real domain requirements: crop/source evidence, optional reviewed corrections, mathematical glyph and cell contents, notes, page/source identity and an honest refusal when providers disagree. Compare rotated, grouped-header and spanning-cell pages against original crops and provider exports; do not silently accept lower fidelity. Keep issue #77's conversion success/cache boundary as the owner of publication and failure semantics.

## User Scenarios & Testing

### User Story 1 - Documented table extraction points to provider-owned structured evidence and LaTeX (Priority: P1)

A user runs `python3 scripts/pdf_extract.py paper.pdf --extract-tables` on a PDF containing rotated, grouped-header and spanning-cell tables. The emitted Markdown and table manifest link to readable provider-owned structured table data, crop evidence and generated LaTeX for the same source table/page, preserving spans, notes and mathematical cell contents and reporting actual extraction status.

**Independent Test**: `just test-pdf-tables PdfTableTest.test_extract_tables_links_provider_data_crops_latex_and_span_fidelity`.

**Acceptance Scenarios**:

1. **Given** a fixture PDF with rotated, grouped-header and spanning-cell tables, **When** extraction runs through the documented entrypoint, **Then** every emitted Markdown table block and manifest entry resolves to readable structured provider data, its source crop and a generated `.tex` describing the same table on the same page.
2. **Given** the same fixtures, **When** the provider export and original crops are compared, **Then** row/column spans, grouped headers, notes and mathematically significant cell contents are preserved, and there is no second geometry-reconstruction or LaTeX engine in the live path.
3. **Given** a table where providers disagree, **When** extraction encounters the disagreement, **Then** it reports honest refusal or a source-coordinate-preserving repair path rather than silently choosing a weaker reconstruction or confidence claim.
4. **Given** the manifest and documentation, **When** a consumer follows the linked fields, **Then** the obsolete sidecar/confidence protocol is gone or explicitly migrated, and the documented output contract matches the actual provider-owned fields and links.

### Edge Cases

- A table with more than one header row or merged header cells must preserve the provider's span/header structure, not a guessed flattening.
- Rotated text and mathematical glyphs must remain distinguishable from confidence claims; no heuristic confidence value is presented as a measurement.
- A source table with no crop or unavailable provider export reports actual status instead of fabricating an empty artifact or placeholder link.
- The provider adapter may retain optional reviewed corrections only with source provenance; it does not own recognition.
- #75 does not duplicate #77's conversion failure/cache publication boundary.

## Requirements

- **FR-001**: Docling or an already-supported extraction provider MUST own table cell geometry, row/column spans, grouped headers and structure. Delete the parallel table recognition engine (`table_agent.py`) and its heuristic confidence protocol from the live extraction path.
- **FR-002**: Pass the provider-owned structured table (or its provider-owned HTML/structured export) to the existing maintained document writer (Pandoc) to generate LaTeX. Do not synthesize TeX from handwritten row guesses. Verify that the chosen writer preserves spans, notes, captions and mathematical content on the fixtures; a concrete writer limitation is handled by fixing/reusing the maintained path or recorded honestly, not by a second engine.
- **FR-003**: Preserve real domain value: crop/source evidence, source table/page identity, optional reviewed corrections with provenance, mathematical glyph/cell contents, notes and actual extraction status. Do not preserve the obsolete confidence protocol or handwritten sidecar schema merely for compatibility.
- **FR-004**: The documented `pdf_extract.py --extract-tables` entrypoint and its emitted Markdown/manifest links MUST remain usable end to end. Follow each emitted table link from Markdown and the manifest to readable provider-owned structured data, crop evidence and generated TeX; verify each refers to the same source table/page, spans, notes and math cell contents, and reports actual status. Migrate the manifest and documented consumer interface together when the provider schema replaces the sidecar.
- **FR-005**: Compare rotated, grouped-header and spanning-cell fixture pages against original crops and provider exports. Preserve source coordinates for any genuinely required isolated repair; do not silently accept a less faithful table to gain deletion. When providers disagree, refuse or use the source-preserving reviewed path.
- **FR-006**: Coordinate publication/cache semantics with issue #77. This feature consumes #77's conversion/publication boundary and does not create a second failure or cache policy.

## Success Criteria

- **SC-001**: No live path runs the handwritten table reconstruction/confidence engine; `table_agent.py` and its heuristic protocol are removed.
- **SC-002**: Fixture tables round-trip through the documented entrypoint with Markdown/manifest links to readable provider data, crops and Pandoc-generated LaTeX preserving spans, grouped headers, notes and math contents.
- **SC-003**: Rotated/grouped/spanning comparisons show parity or better fidelity against original crops and provider exports; provider disagreement is refused or source-coordinate-preserving.
- **SC-004**: Documentation and manifest fields state the provider-owned contract without obsolete sidecar/confidence promises.

## Assumptions

- Docling's structured table export (typed cells, spans, HTML/OTSL and crop APIs) is the baseline provider; an already-supported provider may be used if it preserves the contract.
- Pandoc is available as the existing maintained document writer; its actual span/note behavior is verified in the fixture task before adopting it for all cases.
- Issue #77's corrected publication/cache boundary is the prerequisite for the end-to-end acceptance; #75 does not reimplement it.
