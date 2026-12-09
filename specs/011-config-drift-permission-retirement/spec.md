# Portable configuration and retirement of the generated permission machinery

**Issue**: [dzackgarza/ai#31](https://github.com/dzackgarza/ai/issues/31), section "Current contract".

## Problem

Two things remain after the move to native, hand-authored permission rulesets:

1. Tracked configuration holds machine-local paths: `.agent-memory.toml` (vault path), `.envrc` (Gemini, Qwen and Codex instruction paths), `opencode/configs/config_skeleton.json` (absolute paths, legacy `permission` and `external_directory` entries).
2. Parts of the old generated or injected permission path can survive: the permission compiler, external-directory injection, subagent task-deny patches, their docs and bootstrap paths, and references to the superseded `opencode-plugins` umbrella.

## Requirements

- **FR-001 Inventory first.** One table of each absolute `/home/dzack` path and each legacy permission or injection item in tracked files, with: its file and line, the install or build caller that reads it, and its class: (a) accidental source path, (b) intentional installed-host binding, (c) obsolete machinery, (d) active native permission rule. The table is the commit body of the first task; it is not a tracked document.
- **FR-002 Class (a).** Each accidental path becomes a path relative to the repository root, or a value that the install step derives from `$HOME` and the repository root. No new configuration layer is added.
- **FR-003 Class (b).** Each intentional host binding stays and is stated once at its owner (`opencode/configs/AGENTS.md` or the owning README).
- **FR-004 Class (c).** Each obsolete item is deleted at its owner, with its docs, bootstrap path and tests. No replacement compiler. SDL-MCP and the old Codex MCP configuration are not restored.
- **FR-005 Class (d).** Active native rules stay. Before a control is removed as obsolete, its effective runtime behaviour is read from the running harness (the effective config and one real tool or subagent call), not from the source text. A control that still enforces a needed restriction is class (d), whatever its age. In particular the shipped read-only and deny-all agents keep their restrictions.
- **FR-006 Portability proof.** In a checkout at a path outside `/home/dzack` (a temporary clone with a temporary `HOME`), the install and build recipes give: a working agent-memory binding, the shell instruction-path overrides, the harness and MCP configuration, and the installed links. Each is checked by reading the generated file or link target.
- **FR-007 Host proof.** On `rack` and on `bahamut`, with the current stable harness, after install: an ordinary tool call, a subagent call and an `improved-webtools` call work, and the read-only agent is refused a write.

## Acceptance

- `rg -n "/home/dzack" $(git ls-files)` returns only the class (b) lines of the inventory.
- The checks of FR-006 pass in the temporary clone through the repository's existing build and test recipes.
- The four calls of FR-007 have their recorded results for both hosts on #31.

## Owner decisions

- **OD-1** When the inventory finds a control whose class (c or d) the runtime check does not settle, the question goes to #31 with the observed behaviour. Default until the answer: the control stays.

## Out of scope

Legacy microagent consolidation (#52); redundant tool interfaces and persistent MCP processes (#2).
