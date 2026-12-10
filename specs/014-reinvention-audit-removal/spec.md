# Remove redundant live tooling and unused implementations

**Issue**: [dzackgarza/ai#12](https://github.com/dzackgarza/ai/issues/12). File locators are at `08f283a8`.

## Findings and dispositions

| ID | Finding | Present state | Callers | Disposition |
| --- | --- | --- | --- | --- |
| F2 | `anti-slop/scripts/detect_slop.py` | Lives in `dzackgarza/automated-reviews` | no referenced caller in `ai` | Remove unused code or simplify at the owner |
| F5 | `anti-slop/scripts/clean_slop.py` | Same | no referenced caller in `ai` | Remove unused code or simplify at the owner |
| F3 | `parse_amp_time`, `opencode/skills/reading-transcripts/scripts/list_all_sessions.py:275-293` | Present | One (`get_amp_sessions`); it needs the program `amp`, which neither `rack` nor `bahamut` has | Remove Amp support |
| F4 | `parse_transcript.py:35-66` starts each harness script as a second Python process | Present, live (the skill text teaches the command) | The skill text | Keep the command line; call the in-process parsers as functions. The OpenCode branch stays unchanged for #52 |
| F7 | HTTP probe, `scripts/openrouter_tool.py` | Present | none. Live validation is `validate_openrouter` in `opencode/scripts/build_config.py` | Delete |
| F8 | GraphQL text built with `%`, `opencode/skills/git-guidelines/scripts/extract_unresolved_issues_old.py` | Present | none | Delete the old file; the live collector belongs to #39 |

## Requirements

- **FR-001 (F4)** `parse_transcript.py --harness <harness> <identifier>` keeps its command line. For `claude`, `codex`, `kilocode`, `gemini`, `agy` and `qwen` it calls that harness's parser function in its own process. Standard output and exit status equal those of the harness script for the same identifier. Each harness script still runs alone.
- **FR-002 (F4)** The OpenCode branch (the start of `ocm transcript`) and `parse_opencode_log.py` do not change.
- **FR-003 (F3)** The lister has no Amp code (`parse_amp_time`, `get_amp_sessions`, the `amp` choice). `parse_amp_log.py` is deleted. The skill text names no Amp command.
- **FR-004 (F7, F8)** `scripts/openrouter_tool.py` and `extract_unresolved_issues_old.py` are deleted, with the manifest entries and references that only they need (`httpx`, `typer`, `rich` in `scripts/pyproject.toml` when no other script imports them).
- **FR-006 (F2, F5)** At `dzackgarza/automated-reviews`, remove unused prose-detector and cleaner code or replace redundant generic prose processing with maintained tooling while preserving supported consumers. No duplicate implementation in `ai`.

## Acceptance

- For one real session of each in-process harness that has a session on the host, the output of `parse_transcript.py` before and after the change is identical (`diff` of the two outputs is empty).
- `rg -n "amp" opencode/skills/reading-transcripts` finds no Amp command; `git ls-files` finds none of the three deleted files.
- `just` recipes that the repository's commit hook runs pass with the manifest change.
- The actual upstream redundant prose code is removed or simplified, and any supported consumer retains its behavior.

## Out of scope

The OpenCode transcript path (#52, control-plane#24); a change of the live `extract_unresolved_issues` package (#39).
