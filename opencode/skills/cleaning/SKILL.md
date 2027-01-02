---
name: cleaning
description: "Use when deleting dead code, unused files, or debris, or reorganizing a repository's files."
---
# Cleaning

Safe, reversible, context-aware cleanup for any kind of repository content.

## Core Principles

Measure the largest allocations first. Trace each growing directory to the
command, job or application writing it. Fix recurring growth at that writer
and verify the next run. Remove an unwanted writer directly. Skip the
failing-test step and any test whose only purpose is to check for absence.
Exercise the retained operation with real inputs. Keep unrelated
restructuring separate.

## Before removing files

1. Inspect the repository instructions, status, references, active readers and
   writers. Determine which data is unique and which output can be regenerated.
2. Preserve unpublished work through its owner. Verify the required revision
   exists on the remote before removing tracked material. Use the existing
   checkout. Never create a cleanup branch, stash or spare checkout for rollback.
3. Apply [Backups](../../../docs/operating-constraints.md#backups) before any
   transfer. Never archive previous software versions, public downloads,
   rebuildable output or files recoverable through Git or Dropbox history.
   Only irreplaceable data qualifies for remote cold storage. Never stage a
   local archive, including in Trash. Check scheduled jobs and failure paths.
4. Remove verified disposable output directly with the owning command. Keep
   it out of Trash and cold storage. Preserve live checkouts and check for
   object borrowers before retiring a clone. Verify the affected operation
   and measure the change with `df -B1`.

* * *

## Classification: Debris vs. Live vs. Incomplete

Before removing anything, classify it:

| Category | Description | Action |
| --- | --- | --- |
| **Debris** | Build artifacts, OS files, generated outputs, temp files, IDE state | Remove immediately |
| **Dead code/docs** | Confirmed unreferenced, no active purpose, not in-progress | Remove after verifying remote history |
| **Stale but referenced** | Dead code that other code *mentions* or hedges about | Semantic refactor (→ GAPS.md) |
| **Incomplete/in-progress** | Partial experiments, half-written docs, stub implementations | Note in GAPS.md, do NOT delete |
| **Active** | Referenced, used, currently maintained | Leave alone |
| **Unclear** | Can’t determine purpose from name + content | Ask user |

**Never mistake a partial file for a broken one.** A half-written experiment or
partially started notebook may be intentional work awaiting continuation, not a failed
implementation to discard.

* * *

## Dead References: Semantic Removal (Not Laundering)

Removing a dead item is not enough if other code references it.
Dead references must be fully resolved:

- **Laundering** (wrong): Remove `foo.py`, leave `if foo_exists: ...` and comments
  mentioning `foo` in other files.

- **Semantic removal** (correct): Find all references to removed items, analyze whether
  the referencing code now has unreachable branches, impossible conditions, or hedge
  logic, and refactor or remove that code too.

For each removed item:

1. Grep for its name, imports, and any string references across the entire repo.

2. For each hit: decide if the referencing code is now dead, nonsensical, or needs
   simplification.

3. If the cleanup is simple (remove an import, delete a dead branch): do it.

4. If the cleanup requires non-trivial restructuring: document in GAPS.md and leave a
   `# TODO(clean): ...` comment.

* * *

## What Counts as Debris

Verify the producer, active use and regeneration path for each candidate.

- Build outputs: `dist/`, `build/`, `.next/`, `out/`, `__pycache__/`, `*.pyc`, `*.pyo`

- Cache dirs: `.vite/`, `.turbo/`, `.parcel-cache/`, `.mypy_cache/`, `.pytest_cache/`

- Coverage/test reports: `coverage/`, `htmlcov/`, `.nyc_output/`, `test-results/`,
  `junit.xml`

- OS/IDE artifacts: `.DS_Store`, `Thumbs.db`, `*.swp`, `*.swo`, `.idea/` (if not shared)

- Temp/scratch files: `*.tmp`, `*.temp`, `tmp-*`, `scratch-*`, `debug-*` (verify not
  active)

- Stale logs: `*.log`, `npm-debug.log*`

**Do not remove without content inspection:**

- Anything modified in the last 7 days

- Files without a recognizable artifact/temp extension

- Anything referenced in docs, configs, or other source files

* * *

## Dead Code Detection

Use language tooling to surface candidates, then verify manually:

**Verification checklist before flagging as dead:**

- [ ] Zero direct references (LSP “find references” or grep with word boundaries)

- [ ] Not re-exported from a public module

- [ ] Not loaded dynamically (reflection, config-driven, plugin registry, string
  dispatch)

- [ ] Not behind conditional compilation for a feature that may be active elsewhere

- [ ] Not part of a public API surface (library crates, exported interfaces)

- [ ] Not referenced only in tests/examples (those usages count as “used”)

- [ ] Not referenced in docs, comments, or macro expansions

If any check fails: **do not remove**. Include in a “deferred” section of your report.

**Language-specific tools:**

- TypeScript/JS: `npx ts-prune`, `npx unimported`, `npx depcheck`

- Python: `vulture`, `autoflake --check`

- Rust: `cargo clippy -- -W dead_code -W unused_imports`

- General: LSP “find references”; grep with `\bsymbol_name\b`

* * *

## GAPS.md: Tracking Incomplete and Deferred Work

Create or update `GAPS.md` at the repo root whenever you encounter:

- **Incomplete/partial files** that are not debris but need follow-up work

- **Refactoring needs** identified during cleaning (do NOT start the refactor; document
  it)

- **Dead references** requiring non-trivial semantic cleanup

- **Unclear files** the user needs to classify

- **Interrupted cleaning work** (if the session ends mid-clean, record exactly where you
  stopped)

Format:

```markdown
## GAPS

### Incomplete Work Needing Follow-up

- `experiments/lattice-search.py` — partially implemented, needs completion or a decision on retention
- `notebooks/scratch.ipynb` — looks like an active experiment, status unknown

### Refactoring Needed (Do Not Clean Until Refactored)

- `src/loader.py` uses removed `PluginV1` interface — ~40 lines of dead branches, needs rewrite
- `configs/pipeline.yaml` references deprecated `old_format` key — downstream code needs updating

### Deferred Dead References (Non-Trivial)

- `docs/guide.md` mentions removed `foo` module in 3 places — update after confirming replacement

### Open Questions for User

- `data/legacy_export.csv` — unknown origin, 500MB, unclear if needed
```

* * *

## Subagent Delegation for Large Repos

For repos with more than ~50 files or multiple content areas, delegate exploration and
classification to subagents:

- **Exploration subagent**: Map the repo, read file contents, produce a classification
  table (debris / dead / incomplete / active / unclear) for all non-obvious files.

- **Reference-checking subagent**: Given a list of candidate dead items, grep and
  LSP-check all references and return a verified “confirmed dead” list.

- **Semantic-cleanup subagent**: Given a confirmed dead item and its reference list,
  produce the minimal diff to remove all laundered references.

This preserves your context window for decision-making and synthesis, not mechanical
scanning.

* * *

## Docs and Non-Code Cleanup

The same principles apply to documentation, prompts, notebooks, configs, downloaded
files, and experiments:

**Verify recovery** — check the published revision before removal.
**Read before deciding** — a file named `scratch.md` may contain valuable notes; a file
named `architecture.md` may be completely outdated.
**Distinguish historical from active** — check whether anyone still consults a report.
Core guides, onboarding docs, and operational references stay active.
**Preserve entry points** — if you consolidate or remove docs, ensure nothing that was
reachable from a README or TOC becomes a dead link.

For documentation specifically:

- Check the project's evidence requirements before retiring plans or reports

- Keep active: READMEs, architecture docs, guides, onboarding, operational references

- Update `.gitignore` to prevent future accumulation of generated reports

* * *

## Dependency Cleanup

When cleaning unused dependencies, always:

1. Remove one at a time

2. Run build + tests after each removal

3. Read changelogs before major version bumps

4. Commit each removal atomically (not in bulk)

5. Never touch transitive deps directly — only remove from `package.json` /
   `pyproject.toml` / `Cargo.toml`

* * *

## Continuity Over Context Breaks

Cleaning tasks frequently span multiple sessions.
`CLEANING_PLAN.md` is your continuity document:

```markdown
# Cleaning Plan — [repo] — [date]

## Scope

[What was requested and why]

## Repo Map (summary)

[Key directories, rough counts, content types]

## Classification Decisions

[File/dir → category mapping with brief reasoning]

## Completed

[What has been done and committed]

## In Progress

[Current phase, which remote revisions were verified, what still needs verification]

## Remaining

[What phases remain: reference cleanup, deletions, .gitignore, GAPS.md update]

## Open Questions

[Files or decisions waiting on user input]
```

At the start of any resumed session: read `CLEANING_PLAN.md` first, then `GAPS.md`.

* * *

## Safety Rules

**NEVER:**

- Delete unique or unverified material

- Remove a file based on its name alone (read content)

- Remove anything referenced by another file without checking all callers

- Delete test files for active features

- Start refactoring as part of cleaning

- Create a backup on live storage

- Treat an incomplete/partial file as broken without understanding its intent

**ALWAYS:**

- Verify published history before retiring tracked content

- Use `git mv` for reorganization of tracked files

- Write CLEANING_PLAN.md before starting

- Write GAPS.md for incomplete work and deferred cleanups

- Run build + tests after any structural reorganization

- Keep uncertain material until its owner and recovery path are known

* * *

## Cleaning Report Format

After completing a cleaning pass, produce a summary:

```markdown
# Cleaning Report — [repo] — [date]

## Actions Taken

- Removed N build artifacts (X MB)
- Verified remote revision and measured available bytes before and after
- Moved K misplaced files
- Removed J dead imports/references

## Confirmed Dead (Removed)

| File | Reason |
| ---- | ------ |

## Not Removed (Excluded)

| File | Reason |
| ---- | ------ |

## GAPS Logged

[Summary of entries added to GAPS.md]

## Validation

- [ ] Tests passing
- [ ] Build succeeds
- [ ] No broken imports or dead links
- [ ] .gitignore updated
```
