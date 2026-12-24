---
name: reading-pdfs
description: "Use when reading, searching, or extracting from a PDF. First checks whether the PDF is a Zotero attachment."
---
# Reading PDFs

Start here for any PDF request. **Step 1 is always: is this PDF in Zotero?** Do not
skip it and do not assume the answer — run the check.

## Step 1 — Check Zotero first

The live Zotero library on this workstation is reached through the running Zotero
desktop's local API (`http://127.0.0.1:23119`). Every read and every write to the
library goes through the [[zotero/SKILL|zotero]] skill's `lib/zotero.py` client. Do
not call the translation server or an external proxy.

The library is also synced online. When the local API does not answer, or answers with
no item for the source, search the cloud Web API before you report the source as
absent: the [[zotero/SKILL|zotero]] skill's "Cloud Web API" section has the read route.
A source that the local API does not show is not a missing source.

Probe health, then resolve the PDF against the library:

```python
from lib.zotero import health, iter_top, get_children

health()  # raises if the desktop/addon is down — that is the blocker to report
# Walk top-level items and their children to find a PDF child whose
# data.contentType == "application/pdf" and whose attachment path resolves to
# this PDF (or whose bytes match, if you have the file in hand).
```

For a paper you already have in hand (file path, title, DOI, or arXiv id), match it
against library items by identifier or title, then confirm the PDF child. The
[[zotero/SKILL|zotero]] skill owns the full surface; load it for the read + any
follow-up writes.

If the PDF is **already attached to a Zotero library item**, go to Step 2A.
If the PDF is **not** in the library, go to Step 2B.

## Step 2A — In Zotero: use the extraction loop

Do not run ad-hoc OCR against library items. The [[zotero/SKILL|zotero]] skill's
extraction loop owns provider order (MinerU primary, Mistral fallback, reversed for
>200pp), page-count routing, artifact staging (`/tmp/<KEY>_content_list.json`,
`/tmp/<KEY>_middle.json`, `/tmp/<KEY>_extracted.md`), attach order (JSON first,
markdown sentinel last), retries, and the blocker ledger.

```bash
just extraction-loop --search "Publication status unknown" --max-items 5
just extraction-candidates --checklist --limit 25
just attach-extraction ABCD1234 /tmp/ABCD1234_extracted.md
```

Completion = a live Zotero `*_extracted.md` child attachment for the item, not a
checked box or a successful provider call. If the item already has a `*_extracted.md`
child, read that — do not re-extract.

An existing `*_extracted.md` is the owner's artifact and is read-only. Never extract
the item again, whole textbooks included. Never replace, re-render or edit the
attachment, for example to insert page markers or page offsets. A consumer that needs
a different form (page markers, a slice, a translation) gets a derived copy outside
Zotero; the attachment stays as it is.

Give a consumer the existing extraction. For comparisons or reviews of handwritten
or visually structured sources, also supply original page images under `SOURCE011`
and `SOURCE014` in [[writing/source-fidelity/source-fidelity|source fidelity]].
Extracted text alone cannot establish preservation of the source's structure.
The PDF stays in the Zotero library; obtain the needed page images from that copy
without another extraction or a loose project copy of the PDF.

If the library item has no PDF yet, that is an **acquisition** problem owned by the
`zotero-library` repo's `PDF_ACQUISITION.md` (`just find-pdf`, `just check-lead`,
`work/<KEY>/pdf.md` ledger), not by this skill. Load the [[zotero/SKILL|zotero]] skill
and follow that ladder.

## Step 2B — Not in Zotero: ad-hoc extraction

For a loose / non-library PDF (e.g. under `~/.cache/pdfs/`), select one leaf procedure:

- [[reading-pdfs/ocr/ocr|OCR reading]] — turn a loose PDF into cached Markdown with
  MinerU (primary) or Mistral OCR (fallback).
- [[reading-pdfs/extraction/extraction|structured extraction]] — extract text, tables,
  figures, captions, or a higher-fidelity artifact for a paper or report.

Do not load both leaves unless the request requires both outputs. Read the selected
leaf before conversion or extraction.

Make an extraction once, in the session that owns the task. Store it durably, then
give every consumer that stored copy. A session scratchpad is not a store. Do not send
a worker agent or a subagent to extract a source for itself: workers that extract on
their own have used `pdftotext`, the wrong language, and truncated output, and each
recorded the result as correct.

A PDF that will be cited or used again belongs in the Zotero library. Add it there
through the [[zotero/SKILL|zotero]] skill and continue with Step 2A.

## Why the check is mandatory

Skipping the check produces two real failure modes:

1. Re-extracting a library item ad-hoc, bypassing the loop's attach order and
   completion criterion — the item's extraction state in Zotero then disagrees with
   what the agent did, and the loop re-enters it forever.
2. Downloading or OCRing a duplicate of a PDF Zotero already has, wasting provider
   quota and storage.

The check is cheap (one local API walk) and the only authoritative routing signal.
