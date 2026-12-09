# Tasks: reinvention audit

One commit per task. Code runs under `owner-sdd` in its owning repository.

- [x] **T001** Delete `scripts/openrouter_tool.py` and `opencode/skills/git-guidelines/scripts/extract_unresolved_issues_old.py` with what only they need (FR-004). First record the caller search (`rg` for each file name and import over the repository) in the commit body. Acceptance: the search finds no caller; the commit hook passes.
- [x] **T002** Remove Amp support from `opencode/skills/reading-transcripts` (FR-003). Acceptance: `list_all_sessions.py --help` lists no `amp`; `rg -n "amp" opencode/skills/reading-transcripts` finds no Amp command.
- [ ] **T003** Change `parse_transcript.py` to call the in-process parsers as functions (FR-001, FR-002). Before the change, save the output of the command for one real session of each in-process harness; after it, compare. Acceptance: each `diff` is empty; each harness script still runs alone on the same session.
- [ ] **T004** At `automated-reviews`, remove unused prose detector/cleaner implementations or simplify redundant generic processing with maintained tooling (FR-006). Acceptance: actual unnecessary code is removed and supported consumer behavior is preserved.
