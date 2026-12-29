<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks for provider-owned PDF tables (dzackgarza/ai#75)

- **Feature:** `021-pdf-table-provider-ownership`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks for provider-owned PDF tables
- **Deliverable:** Tasks for provider-owned PDF tables
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 2h

### U01 (T001) — 1h [standard]
Paths: tests/pdf-reading/test_tables.py, justfile
- [ ] T001 Add a fixture-driven focused runner and bounded just test-pdf-tables recipe for rotated, grouped-header, spanning-cell, mathematical-glyph, notes and provider-disagreement pages. Invoke the documented pdf_extract.py --extract-tables entrypoint on each fixture and follow every emitted Markdown and manifest link to readable provider-owned structured data, crop evidence and generated TeX; compare spans, headers, notes, math contents and page/source identity against original crops and provider exports. Verify the existing Pandoc writer's handling of these fixtures. *(after: dzackgarza/ai#77:T002)*
  - Acceptance: On the parent revision after #77 T002, just test-pdf-tables PdfTableTest.test_extract_tables_links_provider_data_crops_latex_and_span_fidelity fails at its assertion because the emitted links point to the handwritten confidence-based agent.json/synthesized TeX instead of provider-owned span/source data and the existing writer.

### U02 (T002) — 1h [standard]
Paths: opencode/skills/reading-pdfs/extraction/scripts/pdf_extract.py, opencode/skills/reading-pdfs/extraction/scripts/table_agent.py, opencode/skills/reading-pdfs/extraction/scripts/table_cleanup.py, opencode/skills/reading-pdfs/extraction/extraction.md, tests/pdf-reading/test_tables.py
- [ ] T002 Delete table_agent.py and the heuristic confidence/table-recognition protocol, implement a small provider-owned table adapter from Docling typed cells/spans/HTML/OTSL and crop APIs, pass the structured/HTML table to the existing Pandoc writer for LaTeX, migrate the manifest and Markdown artifact links and extraction.md together, and preserve source/page identity, optional reviewed corrections, math contents, notes, honest provider-disagreement refusal and actual status. Consume #77's publication/cache boundary without duplicating it. *(after: T001)*
  - Acceptance: The T001 tests pass for all fixture cases, one case per just test-pdf-tables invocation; every emitted Markdown and manifest link resolves to the same source table/page, provider span data, crop and Pandoc-generated TeX with notes/math preserved; no live path imports or calls table_agent.py; obsolete confidence fields and synthesized row-guess TeX are absent; provider disagreement refuses or keeps source coordinates.
