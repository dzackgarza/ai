# Discharge the eight findings of the reinvention audit

**Issue**: [dzackgarza/ai#12](https://github.com/dzackgarza/ai/issues/12), section "Current contract". File locators are at `08f283a8`.

## Findings and dispositions

| ID | Finding | Present state | Callers | Disposition |
| --- | --- | --- | --- | --- |
| F1 | Markdown parsed with regular expressions, `caveman-compress/scripts/validate.py` | Deleted in `c27597f6` | none | Confirm retired; do not resurrect |
| F6 | File type guessed with regular expressions, `caveman-compress/scripts/detect.py` | Deleted in `c27597f6` | none | Confirm retired |
| F2 | `anti-slop/scripts/detect_slop.py` | Lives in `dzackgarza/automated-reviews` | none in `ai` | One issue in `automated-reviews` |
| F5 | `anti-slop/scripts/clean_slop.py` | Same | none in `ai` | The same issue |
| F3 | `parse_amp_time`, `opencode/skills/reading-transcripts/scripts/list_all_sessions.py:275-293` | Present | One (`get_amp_sessions`); it needs the program `amp`, which neither `rack` nor `bahamut` has | Remove Amp support |
| F4 | `parse_transcript.py:35-66` starts each harness script as a second Python process | Present, live (the skill text teaches the command) | The skill text | Keep the command line; call the in-process parsers as functions. The OpenCode branch stays unchanged for #52 |
| F7 | HTTP probe, `scripts/openrouter_tool.py` | Present | none. Live validation is `validate_openrouter` in `opencode/scripts/build_config.py` | Delete |
| F8 | GraphQL text built with `%`, `opencode/skills/git-guidelines/scripts/extract_unresolved_issues_old.py` | Present | none | Delete the old file; report the same construction in the live package on #39 |

## Requirements

- **FR-001 (F4)** `parse_transcript.py --harness <harness> <identifier>` keeps its command line. For `claude`, `codex`, `kilocode`, `gemini`, `agy` and `qwen` it calls that harness's parser function in its own process. Standard output and exit status equal those of the harness script for the same identifier. Each harness script still runs alone.
- **FR-002 (F4)** The OpenCode branch (the start of `ocm transcript`) and `parse_opencode_log.py` do not change. One comment on #52 says so and links #12.
- **FR-003 (F3)** The lister has no Amp code (`parse_amp_time`, `get_amp_sessions`, the `amp` choice). `parse_amp_log.py` is deleted. The skill text names no Amp command.
- **FR-004 (F7, F8)** `scripts/openrouter_tool.py` and `extract_unresolved_issues_old.py` are deleted, with the manifest entries and references that only they need (`httpx`, `typer`, `rich` in `scripts/pyproject.toml` when no other script imports them).
- **FR-005 (F8)** One comment on #39 states that the live `extract_unresolved_issues` package builds GraphQL text with `%`, that `gh api graphql -f/-F` takes variables, and that #39 decides whether the package stays.
- **FR-006 (F2, F5)** One issue in `dzackgarza/automated-reviews`, reachable from its ledger issue, states the two findings with their current locators. No script is copied to or deleted from `ai`.
- **FR-007 (F1, F6)** The evidence comment records `c27597f6` and a search for a live successor (`git ls-files` for `caveman`; `rg -i caveman` in the installed skill and plugin directories). A prose hit is not a successor.
- **FR-008** One comment on #12 holds one table: each finding, its owner, its disposition, the source locator, the caller evidence (search command and result), and the commit or link that discharges it. No child issue under #12. The feature does not close #12.

## Acceptance

- For one real session of each in-process harness that has a session on the host, the output of `parse_transcript.py` before and after the change is identical (`diff` of the two outputs is empty).
- `rg -n "amp" opencode/skills/reading-transcripts` finds no Amp command; `git ls-files` finds none of the three deleted files.
- `just` recipes that the repository's commit hook runs pass with the manifest change.
- The comment of FR-008 exists with eight rows.

## Out of scope

The OpenCode transcript path (#52, control-plane#24); a change of the live `extract_unresolved_issues` package (#39); resurrecting caveman-compress.
