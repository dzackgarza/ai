# Plan: Provider-owned table geometry and existing LaTeX writer

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- `opencode/skills/reading-pdfs/extraction/scripts/pdf_extract.py`: stop calling `build_agent_table`/table_agent; build the provider-owned table payload from Docling's typed table/HTML/OTSL/crop data; pass a structured export to Pandoc for LaTeX; emit manifest and inline Markdown links matching the provider-owned contract and actual extraction status.
- `opencode/skills/reading-pdfs/extraction/scripts/table_agent.py`: delete the handwritten column clustering, header reconstruction, row removal, candidate confidence arbitration and LaTeX writer.
- `opencode/skills/reading-pdfs/extraction/scripts/table_cleanup.py`: retain only any domain-preserving text normalization or reviewed correction needed with source provenance; remove the confidence/heuristic protocol and dead paths that only serve the deleted engine.
- `opencode/skills/reading-pdfs/extraction/extraction.md`: document the provider-owned structured data, crop, page/source identity, notes, math contents, status and generated TeX links; remove obsolete agent-sidecar/confidence promises.
- `tests/pdf-reading/test_tables.py` and `just test-pdf-tables case=""`: fixture PDFs and focused runner for rotated, grouped-header, spanning-cell, math-glyph, notes and provider-disagreement cases, following the documented entrypoint and emitted links.

## Design decisions

- **Provider ownership.** Use Docling's typed table cells/spans and `export_to_html`/`export_to_otsl`/`export_to_markdown` plus crop APIs as the structured source. The provider owns recognition and geometry. Keep only a small adapter for crop/source links, optional reviewed corrections with provenance and status/refusal reporting.
- **Existing LaTeX writer.** Pass provider HTML/structured table output to Pandoc (the existing maintained document writer) rather than writing another TeX renderer. T001 verifies row/col spans, grouped headers, notes, captions and math content in the Pandoc output against the fixtures. If Pandoc loses a required construct, use the existing writer's supported extension/upstream path or record the concrete limitation; do not restore a handwritten engine.
- **Consumer contract.** Migrate the manifest and Markdown artifact block together to provider-owned links. Every link resolves to readable structured data, crop evidence and generated TeX for the same source table/page; obsolete confidence fields and synthetic surrogate fields are deleted rather than preserved for compatibility.
- **Coordination with #77.** #77 T002 owns conversion success/publication/cache semantics and lands first. T001/T002 here consume that boundary without adding another failure/cache branch.

## Test boundary

The fixture runner uses recorded/real Docling table exports for rotated, grouped-header, spanning-cell, math-glyph and provider-disagreement pages plus original crop evidence; one named case per invocation via `just test-pdf-tables`. Preparation of Docling/Pandoc data is explicit and separate from the focused fixture assertion where needed. Exact cases:

- `PdfTableTest.test_extract_tables_links_provider_data_crops_latex_and_span_fidelity`
- `PdfTableTest.test_rotated_grouped_and_spanning_cells_match_crops_and_provider_exports`
- `PdfTableTest.test_provider_disagreement_refuses_or_keeps_source_coordinates`
- `PdfTableTest.test_manifest_and_markdown_follow_documented_output_links`

The end-to-end entrypoint assertions invoke `pdf_extract.py --extract-tables` and follow its emitted Markdown and manifest links. The comparison checks original crops/provider exports, spans, notes, math cell contents, page/source identity and actual status. Existing Zotero routing is untouched.

## Order

T001 adds the fixture set, focused recipe and failing end-to-end contract test after #77 T002. T002 removes `table_agent.py` and the confidence protocol, implements the provider-owned adapter with Pandoc LaTeX generation, migrates manifest/Markdown/docs, and makes T001 pass.
