---
name: zotero
description: "Use when searching, reading, adding, tagging, or attaching items in the local Zotero library at http://127.0.0.1:23119."
---

# [[zotero/SKILL|Zotero]] Skill

Interact with the **live Zotero library on this workstation** through the running Zotero
desktop's own local API. There is no exported mirror, shard store, or proof ledger —
live Zotero is the only source of truth.

## Policy index

| Policy ID | Owner |
| --- | --- |
| `ZOT001` | [Citation keys and generated bibliographies](#citation-keys-and-generated-bibliographies) |

## Transport

**Reading** uses the web API, which always answers: `https://api.zotero.org/users/<id>/items...` with header `Zotero-API-Key: $ZOTERO_API_KEY` (the id from `https://api.zotero.org/keys/current`); a stored file arrives from `/items/<key>/file`, a `.md` attachment as a zip. A down local API blocks no read and is never reported as a blocker.

**Writing** (below) uses the local addon:

- **Read base:** `http://127.0.0.1:23119/api/users/0/...`
- **Write:** `POST http://127.0.0.1:23119/write` (local write-API addon)
- **File attach:** `POST http://127.0.0.1:23119/attach`
- **Health probe:** `GET http://127.0.0.1:23119/version`

Precondition: the Zotero desktop app is running with the local write-API addon loaded.
Verify with `zotero.health()` — the returned `capabilities` list names every write op
the addon currently exposes. If the desktop is down or the addon is not loaded, that is
the blocker to report — not a missing env var, not a missing server, not a missing key.

### Transport from `rack`

On `rack`, `127.0.0.1` is `rack`. It reaches this workstation only while the user's
SSH connection to `dzack@rack` supplies the reverse endpoint on rack port 2222.
The workstation SSH client must apply these options to `Host rack`:

```sshconfig
RemoteForward 127.0.0.1:2222 127.0.0.1:22222
ExitOnForwardFailure yes
```

First verify that endpoint:

```bash
ss -ltn '( sport = :2222 )'
```

If port 2222 is absent, the workstation is not connected to `rack`. Stop the write or
the loop. Do not use another Zotero server. A read of the library can still go through
the "Cloud Web API" read route below.

If port 2222 is present and rack port 23119 is absent, start the rack-local Zotero
forward in a named session:

```bash
tmux new-session -d -s zotero-forward \
  'exec ssh -N -o BatchMode=yes -o ExitOnForwardFailure=yes -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$HOME/.local/share/rack-reverse-ssh/known_hosts -i $HOME/.local/share/rack-reverse-ssh/id_ed25519 -p 2222 -L 127.0.0.1:23119:127.0.0.1:23119 dzack@127.0.0.1'
timeout 10s sh -c 'until curl -fsS http://127.0.0.1:23119/version; do sleep 1; done'
```

After the health probe succeeds, use the same base addresses and `lib/zotero.py`
workflow documented below. The forward closes when the workstation's SSH connection to
`rack` closes.

## Cloud Web API: the read route before a source is called absent

The library is synced online, and the online library is where the owner's PDFs and
their `*_extracted.md` attachments live. The local API can be down, and it can answer
with no item for a source that the online library holds (observed 2026-11-19: three
books absent from the local API and from `~/Zotero/storage`, present online with PDF
and extraction). So an empty local answer does not show that a source is absent.

Before you report an item, a PDF or an extraction as absent, search the Web API. The
key is `ZOTERO_API_KEY` in the machine environment (`~/.envrc`); never write it into a
command. The user id comes from the key itself:

```bash
curl -fsS -H "Zotero-API-Key: $ZOTERO_API_KEY" https://api.zotero.org/keys/current        # .userID
curl -fsS -H "Zotero-API-Key: $ZOTERO_API_KEY" \
  "https://api.zotero.org/users/<userID>/items/top?q=<title words>&qmode=everything"
curl -fsS -H "Zotero-API-Key: $ZOTERO_API_KEY" \
  "https://api.zotero.org/users/<userID>/items/<itemKey>/children"                         # the PDF and *_extracted.md
curl -fsS -L -H "Zotero-API-Key: $ZOTERO_API_KEY" -o out \
  "https://api.zotero.org/users/<userID>/items/<attachmentKey>/file"
```

A stored `.md` attachment arrives as a zip archive; unzip it. Read the extraction and
leave the attachment unchanged.

This section is a read route. Writes through `lib/zotero.py` and the extraction loop
still need the running desktop's local API.

## NOT used (do not confuse with the above)

- **Standalone translation server** (`:1969`) — not used here. A dead `:1969` is never a
  blocker.
- Any external read-only proxy to the cloud library is stale.

A guide, script, or memory record that makes `api.zotero.org` the transport for writes
or for the extraction loop is out of date.

## The I/O boundary: `lib/zotero.py`

The canonical client on this workstation lives in the `zotero-library` repo at
`lib/zotero.py`. Every read and every write in that repo goes through this module —
so the same client the loop writes through is the client tests read through, and no
second source of truth can drift from live state.

Payload shapes are the ones the live API actually accepts, not guessed:
`import_by_identifier`, `update_item_fields`, `trash_item`, `merge_items`,
`add_item_tags` / `remove_item_tags`, `attach_file`, `run_javascript`.

A non-2xx HTTP status or a `success != true` body is a **hard error**. There is no retry,
no fallback, no silent success.

### Public surface (read)

| Function | Returns | Notes |
| --- | --- | --- |
| `health()` | `{version, healthy, capabilities}` | Probe the write-API addon; raises if down. **Call first.** |
| `get_item(key)` | full item envelope `{key, data, meta, links, ...}` | |
| `get_data(key)` | just the `data` object | shape canonical/stamp/identity consume |
| `get_children(key)` | ALL child items, paginated | a heavily annotated item can exceed one page; truncation silently misreports "no extraction child" |
| `iter_top(page=100)` | all top-level items, paginated | |
| `biblio(items)` | items excluding attachment/note/annotation | |
| `biblio_top()` | top-level bibliographic items only | |
| `collections()` | all collections, paginated | |
| `collection_top(key, page=100)` | top-level items in a collection, paginated | |
| `saved_search_keys(name)` | item keys matching a live saved search | executes Zotero's OWN search engine via `run_javascript`; read-only, never edits the search |
| `duplicate_sets()` | Zotero's OWN duplicate sets | leverages `Zotero.Duplicates` rather than reimplementing matching |

### Public surface (write — every one is a `POST /write`)

| Function | Payload | Notes |
| --- | --- | --- |
| `import_by_identifier(identifier)` | `{identifier}` | the only provenance-bearing ingestion surface; callers MUST inspect `details.item_count` (a multi-volume identifier can create several items) and `item_key` before trusting the result |
| `update_item_fields(key, fields)` | `{item_key, fields:{...}}` | |
| `set_extra(key, extra)` | via `update_item_fields` | writes the `extra` field |
| `trash_item(key)` | `{item_key}` | recoverable |
| `merge_items(source, target)` | `{source_key, target_key}` | **target survives as master**; children move to target; redirect relation established by the API |
| `add_item_tags(key, tags)` | `{item_key, tags:[...]}` | |
| `remove_item_tags(key, tags)` | `{item_key, tags:[...]}` | |
| `attach_file(key, file_path, title)` | `POST /attach` | file must be under `/tmp` or `/var/tmp` |
| `run_javascript(code)` | `{operation:"run_javascript", code}` | run JS inside Zotero; for when no named op fits |

## Identity rule

When reporting an item to the user, include its **Zotero key + Better BibTeX citation
key + creator/author + title** whenever Zotero has those fields. A bare Zotero key is
only an implementation handle, not a useful item identity.

## Saved searches own publication status

`Published`, `Unpublished`, and `Publication status unknown` are live Zotero saved
searches — the trustable live views. Treat saved searches as **read-only implementation
scaffolding**: do not create, delete, rename, edit criteria for, or otherwise modify
them or the `_status-rule:*` helper searches. Start triage from
`Publication status unknown`; correct an item if the evidence supports a Zotero write,
or append a blocker note to the item's ledger, then move on.

## Audit Attachment Completeness

When answering whether Zotero items have PDFs, markdown extractions, or other
attachments, define the item universe before counting.

- Do not treat a collection query as a library-wide result unless the user explicitly
  scoped the question to that collection.
- For "all Zotero items" or "the library": query all top-level parent items
  (`iter_top()`), then inspect each parent's children (`get_children(key)`) for
  attachment content types.
- Count markdown extraction coverage parent-by-parent: parent has at least one PDF
  child and at least one child attachment with `data.contentType == "text/markdown"`.
- If any item is cited as a counterexample, fetch that exact key and its children
  before making or defending an aggregate claim.
- Report the exact scope used in the conclusion, e.g. "collection X" versus "all
  parent items with PDF children in the library".

The observed failure mode: a single `limit=500` collection response is not evidence of
full coverage. A full-library parent/child walk can find parents with PDF children and
no markdown child that a collection-scoped query missed entirely.

## `pdf:extraction-skip`

Live Zotero tag. Removes an item from extraction candidates. Use for reference corpora
or other PDFs that should remain attached but should not get Mistral/MinerU extraction
artifacts. Candidate reports and the automated loop must ignore PDF-bearing items with
this tag.

## Workflows

### Health check first

```python
from lib.zotero import health
h = health()
# h["version"], h["healthy"], h["capabilities"]
```

If `health()` raises, the desktop or addon is down. Report that blocker — do not
attempt cloud fallback, do not set env vars.

### Add a paper by identifier (DOI / ISBN / PMID / arXiv)

```python
from lib.zotero import import_by_identifier
r = import_by_identifier("10.1093/jamia/ocaa037")
# INSPECT r["details"]["item_count"] and r["item_key"] — a multi-volume
# identifier can create several items.
```

This is the only provenance-bearing ingestion surface. Deduplicate against existing
items first (`duplicate_sets()` or a title/identifier search), then import.

### Update metadata / tags

```python
from lib.zotero import update_item_fields, add_item_tags, remove_item_tags
update_item_fields("ABCD1234", {"title": "Corrected Title", "date": "2024"})
add_item_tags("ABCD1234", ["review"])
update_item_fields("ABCD1234", {"citationKey": "milneSG3"})
```

### Citation keys and generated bibliographies

**Policy ID: `ZOT001`**

After an identifier import, read back the returned item's identity, metadata and
native `citationKey`. Verify that the project's registered export contains that
item and key before using it in the manuscript.

When a bibliography diagnostic reports a key collision, including a case-only
collision, inspect both live records. Similar keys do not establish duplicate
items. Correct the intended item's native `citationKey` through
`update_item_fields`; preserve its unrelated fields and Extra content. Read back
the item and verify the resulting registered export and manuscript citation.

Make bibliography corrections in Zotero. Publish the regenerated export through
its repository's existing procedure; do not hand-edit generated entries or
select records from an export that the repository requires publishing whole.
Verify the affected consuming build under
[[mathematics/writing/latex-compile-qa/latex-compile-qa|compilation QA]], using
the actual regenerated bibliography; a successful import or export alone does
not resolve a build diagnostic.

### Merge duplicates (target survives)

```python
from lib.zotero import merge_items
merge_items(source_key="AAAA1111", target_key="BBBB2222")  # BBBB2222 survives
```

Used to collapse a malformed original onto a fresh add-by-identifier item so the
survivor carries canonical provenance.

### Attach a file (PDF / markdown extraction)

```python
from lib.zotero import attach_file
attach_file("ABCD1234", "/tmp/paper.md", "Extracted markdown")
# file_path MUST be under /tmp or /var/tmp
```

### Trash

```python
from lib.zotero import trash_item
trash_item("ABCD1234")  # recoverable
```

### Resolve a saved search's live membership

```python
from lib.zotero import saved_search_keys
keys = saved_search_keys("Publication status unknown")
```

Executes Zotero's OWN saved-search engine via `run_javascript`, so it always reflects
the exact live membership the user sees in the UI. Read-only — never edits the search.

## When no named operation fits: `run_javascript`

For ad-hoc work inside Zotero (resolving saved searches, running `Zotero.Duplicates`,
inspecting live state), `run_javascript(code)` runs JS inside Zotero and returns its
result. Prefer a named op when one exists; reach for `run_javascript` only when the
named surface does not cover the need.

## Anti-patterns

| Pattern | Why bad | Do instead |
| --- | --- | --- |
| Write to the library through `api.zotero.org` | the cloud is a read route here, not the write transport | `http://127.0.0.1:23119/api/users/0/...` through `lib/zotero.py` |
| Report a source absent after an empty local answer | the local API can lack an item that the online library holds | search the "Cloud Web API" read route first |
| Replace or edit an existing `*_extracted.md` | it is the owner's artifact; a rewritten extraction is no longer what the loop attached | read it; put a derived form outside Zotero |
| Fall back to translation server `:1969` | not used here; a dead `:1969` is never a blocker | use `import_by_identifier` on the local addon |
| Treat a collection `limit=500` as library-wide | silent coverage gaps | full parent/child walk with `iter_top()` + `get_children()` |
| Trust a stale report/cache over live state | live Zotero is the only source of truth | reread through `lib/zotero.py` |
| Report items by bare Zotero key | not a useful identity | key + Better BibTeX citekey + creator + title |
| Modify or rename `Published` / `Unpublished` / `Publication status unknown` saved searches | read-only scaffolding | start triage from them, never edit them |
| Retry / fallback / silent success on non-2xx | a hard error in `lib/zotero.py` | surface the error, do not mask it |

## PDF extraction policy (for items in this library)

The live Zotero library is the source of truth for what counts as extracted — not a
checked box, not a script's intended state, not a stale report. The canonical loop
lives in the `zotero-library` repo (`EXTRACTION_LOOP.md`).

### Provider order

- **MinerU precise API is primary.** Its precise API returns the more valuable artifact
  set: `full.md`, `content_list.json`, and middle JSON (`middle.json` or MinerU's
  `layout.json` middle-result spelling).
- **Mistral OCR is fallback.** The Mistral path uploads the PDF through the files API
  and OCRs the signed URL, so large PDFs do not go through a base64 request body.
- **Order reverses for PDFs over 200 pages.** MinerU's precise API rejects those
  one-shot, so Mistral runs first and MinerU is chunked into ≤200-page pieces as the
  fallback.
- A provider failure on one item does **not** crash the run: the loop retries with
  bounded backoff (rate limits: 15/20/25s; network: 2/5/10s; empty extraction: 5/15s),
  then falls through to the next provider in order, then records the failure and skips
  to the next candidate.

### Sanctioned surface

```bash
just extraction-loop --search "Publication status unknown" --max-items 5
just extraction-candidates --checklist --limit 25
just attach-extraction ABCD1234 /tmp/ABCD1234_extracted.md
```

Do not run private extraction scripts against library items. Use the loop. The loop
owns provider order, page-count routing, artifact staging, attach order, retries, and
the blocker ledger.

### Artifact staging + attach order

1. MinerU stages `/tmp/<KEY>_content_list.json` and `/tmp/<KEY>_middle.json` first,
   then `/tmp/<KEY>_extracted.md`. Mistral fallback stages only
   `/tmp/<KEY>_extracted.md`.
2. Attach JSON artifacts first and the Markdown sentinel **last**. This keeps a partial
   MinerU attach retryable: an item does not leave the live candidate view until its
   Markdown child is attached.

### Completion criterion

An item is extracted when **live Zotero shows a `*_extracted.md` child attachment** for
it. A checked checklist box, a successful provider call, or a staged `/tmp` file is not
completion. Reread live Zotero to confirm.

### Opt-out tag: `pdf:extraction-skip`

Live Zotero tag. Removes an item from extraction candidates. Use for reference corpora
or other PDFs that should remain attached but should not get MinerU/Mistral extraction
artifacts. The loop and `extraction-candidates` must ignore PDF-bearing items with this
tag.

### Candidate selection

The loop selects the first top-level item with a PDF child, no `*_extracted.md` child,
and no `pdf:extraction-skip` tag. If an item has multiple PDF children, it uses the
bibliographic-looking PDF and rejects an ambiguous choice before calling a provider.

### Failure handling

If both providers are exhausted for an item, append a blocker entry to
`work/<KEY>/notes.md` (provider, PDF path, failure, next attempt) and skip to the next
candidate for the rest of this run — do not retry that item again or halt the loop.
Re-run the loop after fixing the blocker to pick the item back up.

### Credentials

`MISTRAL_API_KEY` and `MINERU_API_TOKEN` live in the machine environment managed
outside this repo. Do not put API keys in commands, docs, or committed files.

### Manual one-off

For a manual loop: `just extraction-candidates --checklist`, extract one PDF, stage
the Markdown under `/tmp` or `/var/tmp`, then
`just attach-extraction <KEY> /tmp/<KEY>_extracted.md`. Do not bypass the loop for
library items; it owns the trust model.

## External-source cascades

This section governs a loop that asks several external sources about each item of a
batch: the metadata proof cascade
([[zotero/zotero-metadata-proof|zotero-metadata-proof]]) and the PDF acquisition
ladder (`PDF_ACQUISITION.md` in `zotero-library`). One dead source can stall the whole
batch. A cascade without timeouts ran for about two hours. With hard HTTP timeouts and
its quota-dead source disabled, the same case ran for 44 seconds and gave a legitimate
`needs_review`. The cause is in commit `172b0351f44e99e224830a276290c6df19df76ae` of
`dzackgarza/zotero-library` (2026-06-21): `urllib.urlopen` had no timeout, and Google
Books, early in the cascade with a spent daily quota, cost about 155 seconds of retry
backoff for nearly every book. The report that records the case is the note
`global/references/claude-workstream-inefficiency-report-2026-06-16-to-2026-06-23.md`
in the shared memory database (`memory search`), lines 138-147.

### Bounds before the loop

Before the first call, write these in the work state of the run:

- the source order;
- a timeout for each call;
- the number of attempts for one source;
- a budget for one item, in calls;
- a budget for the batch, in calls or items.

Choose the numbers for the batch. Do not start the loop without them.

### Disposition of each source for each item

For each item, write the item identity (key, citekey, creator, title) and one
disposition for each source in the work state that the workflow already has: the review
notes of the proof capsule, the batch report, or the `work.md` of the run. Add no file.

| Disposition | Meaning |
| --- | --- |
| `queried` | The source answered. The answer is a record or a clean miss. |
| `inapplicable` | The source cannot hold this item (an arXiv rung for a book). |
| `disabled` | The batch switched the source off before the item. |
| `quota-dead` | The source refused for quota. |
| `unavailable` | The source failed with an outage, a network error or a bad body. |
| `timed out` | The call exceeded the timeout. |
| `unqueried` | The loop did not call the source for this item. |

The PDF ladder keeps the outcome words of its ledger (`attached`, `verified`,
`needs-vision`, `absent`, `gated`, `transient`). Read `attached`, `verified`,
`needs-vision`, `absent` and `gated` as `queried`. Read `transient` as `quota-dead`,
`unavailable` or `timed out`, as its evidence says. Do not rename the ledger words.

A source that is `quota-dead`, `disabled` or `unavailable` is not called again in the
batch. A source that is `timed out` gets its second attempt only after each other
source has had its first.

### Decision and search status

The decision (`approved`, `needs_review`, not approved) comes only from the evidence
rules of the workflow. The search status says how far the search went. Write both.

| Search status | Meaning | The report may claim |
| --- | --- | --- |
| `decided` | The evidence rules gave a decision before each source was asked. | The decision. Nothing about exhaustion. |
| `exhausted` | Each applicable source is `queried`. | "No source has a match." |
| `incomplete` | A budget ended, the run stopped, or a source failed, and a source is `unqueried` or failed. | The open sources, by name. |

A `needs_review` with status `decided` is legitimate. An `incomplete` search never
claims exhaustion.

Examples:

| Item | Decision | Search status |
| --- | --- | --- |
| The PDF shows an ISBN. The exact-ID record describes the hardcover, and the PDF is a paperback. Lane 2 gives `needs_review` with no further search. | `needs_review` | `decided` |
| The PDF has no ID. A title and creator search ran at each applicable source. Each answered with no clean match. | `needs_review` | `exhausted` |
| The PDF has no ID. The first source timed out, the second is `quota-dead`, and the third is `unqueried` because the item budget ended. | `needs_review` | `incomplete`: name the three sources |

### Resume and reports

A later agent reads the dispositions and asks no `queried` source again for that item.
A pull request that carries results of such a cascade states the search status of the
affected items in its description.

## Scope boundary

This skill covers **reading and mutating the live Zotero library on this workstation**
through the running desktop's local API, including the PDF extraction loop for library
items. It does not own: ad-hoc extraction of non-library PDFs (see
[[reading-pdfs/SKILL|reading-pdfs]]), or the citation-cleanup loop and its
policy rules (those live in the `zotero-library` repo's `AGENTS.md` and `policy/`).

The repo also owns a PDF **acquisition** ladder (trust-tiered cascade from arXiv →
OA → Numdam → libgen → Sci-Hub → fuzzy → human, with a `just check-lead` agreement gate
before any download and an append-only `work/<KEY>/pdf.md` ledger with a closed
outcome vocabulary). That lives in the `zotero-library` repo's `PDF_ACQUISITION.md`,
not in this skill.
