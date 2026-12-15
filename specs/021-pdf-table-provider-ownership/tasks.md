# Tasks for [provider-owned PDF tables](https://github.com/dzackgarza/ai/issues/75)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: tests/pdf-reading/test_tables.py, justfile
- [ ] T001 id = "T001"
    order = 0
    prerequisites = ["dzackgarza/ai#77:T002"]
    requirements = ["FR-004", "FR-005", "SC-002", "SC-003"]
    evidence = {"pending":"focused table fixture and contract regression"}
    goals = []
    description = "Add a fixture-driven focused runner and bounded just test-pdf-tables recipe for rotated, grouped-header, spanning-cell, mathematical-glyph, notes and provider-disagreement pages. Invoke the documented pdf_extract.py --extract-tables entrypoint on each fixture and follow every emitted Markdown and manifest link to readable provider-owned structured data, crop evidence and generated TeX; compare spans, headers, notes, math contents and page/source identity against original crops and provider exports. Verify the existing Pandoc writer's handling of these fixtures."
    acceptance = "On the parent revision after #77 T002, just test-pdf-tables PdfTableTest.test_extract_tables_links_provider_data_crops_latex_and_span_fidelity fails at its assertion because the emitted links point to the handwritten confidence-based agent.json/synthesized TeX instead of provider-owned span/source data and the existing writer."

### Unit 2: T002
Paths: opencode/skills/reading-pdfs/extraction/scripts/pdf_extract.py, opencode/skills/reading-pdfs/extraction/scripts/table_agent.py, opencode/skills/reading-pdfs/extraction/scripts/table_cleanup.py, opencode/skills/reading-pdfs/extraction/extraction.md, tests/pdf-reading/test_tables.py
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-001", "FR-002", "FR-003", "FR-004", "FR-005", "FR-006", "SC-001", "SC-002", "SC-003", "SC-004"]
    evidence = {"pending":"focused table fixture suite"}
    goals = []
    description = "Delete table_agent.py and the heuristic confidence/table-recognition protocol, implement a small provider-owned table adapter from Docling typed cells/spans/HTML/OTSL and crop APIs, pass the structured/HTML table to the existing Pandoc writer for LaTeX, migrate the manifest and Markdown artifact links and extraction.md together, and preserve source/page identity, optional reviewed corrections, math contents, notes, honest provider-disagreement refusal and actual status. Consume #77's publication/cache boundary without duplicating it."
    acceptance = "The T001 tests pass for all fixture cases, one case per just test-pdf-tables invocation; every emitted Markdown and manifest link resolves to the same source table/page, provider span data, crop and Pandoc-generated TeX with notes/math preserved; no live path imports or calls table_agent.py; obsolete confidence fields and synthesized row-guess TeX are absent; provider disagreement refuses or keeps source coordinates."
<!-- itree-task-document:v1:end -->
