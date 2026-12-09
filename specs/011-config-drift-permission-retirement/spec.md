# Portable configuration and retirement of the generated permission machinery

**Issue**: [dzackgarza/ai#31](https://github.com/dzackgarza/ai/issues/31), section "Current contract".

## Problem

Two things remain after the move to native, hand-authored permission rulesets:

1. Tracked configuration holds machine-local paths: `.agent-memory.toml` (vault path), `.envrc` (Gemini, Qwen and Codex instruction paths), `opencode/configs/config_skeleton.json` (absolute paths, legacy `permission` and `external_directory` entries).
2. Parts of the old generated or injected permission path can survive: the permission compiler, external-directory injection, subagent task-deny patches, their docs and bootstrap paths, and references to the superseded `opencode-plugins` umbrella.

## Established facts (`08f283a8`, 2026-12-09)

Already gone, nothing to do: the generated agent files with home-path allowlists; `inject_agent_permissions.py` and `permissions/src/agent_markdown.py` (deleted in `a890727`); the `_build-opencode-inject-agent-ext-dirs` step; `mcp/sdlmcp.config.json` and `codex-mcp-config.json` (deleted in `a45918f`). `opencode/AGENTS.md` is already a relative link.

Still present:

- Tracked absolute links: `.agents` and `.hermes` (to the memory vault); `.antigravitycli/*.json` and `mcp/.antigravitycli/*.json`; 15 skill links in `opencode/skills/` (to `~/ai-review-ci`, `~/gitclones/automated-reviews`, `~/gitclones/agent-memory`, `~/gitclones/taste-skill`) and two inside `opencode/skills/lean4/`. `scripts/setup-openmath-os:84-87` already rewrites such links for a worker's home.
- `.agent-memory.toml`: agent-memory does not read it (its skill text says the file "is not part of the binding").
- `.envrc` lines 3-4 and 23-25: the Gemini and Qwen instruction paths and the `codex` wrapper.
- `opencode/configs/config_skeleton.json`: a V1 `permission` map (lines 27-87) that `build_config.py:109` discards; an `instructions` entry for a deleted file (`AGENTS.caveman.md`); four `file:///home/dzack/ai/opencode/node_modules/...` plugin entries; Aseprite paths (also in `mcp/mcp-servers.yml:61,67`).
- The three hand-written agents `opencode/agents/{interactive,orchestrator,plan}.md` each carry the same two rules: allow every action, allow `external_directory`.
- `home-justfile:46-59` calls recipes that do not exist (`permissions-apply`, `rebuild`, `config-build`).
- Literal home paths in executed files: `opencode/scripts/skill/config.toml:1` (copied to `~/.config/skill/config.toml` by `just install`), `opencode/scripts/maintenance/opencode_gc.sh:4`, `dotfiles/tmux-powerline/config.sh`, `opencode/scripts/tests/test_rate_limit_fallback_runtime.py:110`, and the tracked `.claude/settings.local.json`.
- Stale docs: `README.md` ("System Prompt Override", "Environment Configuration") describes shell-rc behaviour that `_update-shell-rc` no longer has; `opencode/README.md` names `plugins/`, `docs/`, `configs/local-plugins.json`, `just check-plugins` and `just opencode-harness`, none of which exists; `opencode/skills/opencode-plugin-development/AUDIT.md` and `README_STANDARDS.md` point to the umbrella checkout; `.claude/tags` names `permissions/main.py`.

One earlier design for the permission rules was rejected in review because it contradicted the OpenCode documentation and source and gave the read-only and deny-all agents full access. FR-005 exists for that reason.

## Proposed action for each item

The rule: source configuration holds no literal home path. Each tool's own substitution carries the home directory: `{env:HOME}` (OpenCode, the MCP sync), a path relative to the configuration file (plugins), `$HOME` and `expand_path` (shell, direnv), `~` (`skills_dir`). Nothing is generated at install time for this purpose. A tracked link is relative when its target is another checkout at a documented place, and is not tracked when a tool writes it.

| Item | Action |
| --- | --- |
| `.agents`, `.hermes` | Untrack and ignore; `agent-memory init project` writes them |
| `.antigravitycli/*.json`, `mcp/.antigravitycli/*.json`, `.claude/tags`, `.agent-memory.toml` | Delete (nothing reads them) |
| `.claude/settings.local.json` | Untrack and ignore; the file stays on disk |
| The 15 skill links and the two in `lean4/` | Relative targets; `scripts/setup-openmath-os` drops its prefix rewrite |
| `.envrc` | One `QWEN_SYSTEM_MD` export through `expand_path`; no Gemini export, no `codex` function |
| `config_skeleton.json`: V1 `permission` map and `build_config.py:109` | Delete both |
| `config_skeleton.json`: `instructions` entry for the deleted file | Delete |
| `config_skeleton.json`: plugin entries | `./node_modules/...` |
| Aseprite paths in `mcp/mcp-servers.yml` | `{env:HOME}/...` |
| `home-justfile`: the two permission recipes | Delete; the other two call `build` and `build-config` |
| `opencode/scripts/skill/config.toml` | `skills_dir = "~/ai/opencode/skills"` |
| `opencode_gc.sh:4`, `dotfiles/tmux-powerline/config.sh` | `$HOME` |
| `test_rate_limit_fallback_runtime.py:110` | Path relative to the fixture |
| Umbrella references in `opencode-plugin-development` | Remove |
| The stale README sections | State what is true now |
| Home paths in prose | `~/...` |
| The `permissions` block of the three hand-written agents | See OD-2 |

T001 confirms each row by FR-001 before it is applied.

## Requirements

- **FR-001 Inventory first.** One table of each absolute `/home/dzack` path and each legacy permission or injection item in tracked files, with: its file and line, the install or build caller that reads it, and its class: (a) accidental source path, (b) intentional installed-host binding, (c) obsolete machinery, (d) active native permission rule. The table is the commit body of the first task; it is not a tracked document.
- **FR-002 Class (a).** Each accidental path becomes a path relative to the repository root, or a value that the install step derives from `$HOME` and the repository root. No new configuration layer is added.
- **FR-003 Class (b).** Each intentional host binding stays and is stated once at its owner (`opencode/configs/AGENTS.md` or the owning README).
- **FR-004 Class (c).** Each obsolete item is deleted at its owner, with its docs, bootstrap path and tests. No replacement compiler. SDL-MCP and the old Codex MCP configuration are not restored.
- **FR-005 Class (d).** Active native rules stay. Before a control is removed as obsolete, its effective runtime behaviour is read from the running harness (the effective config and one real tool or subagent call), not from the source text. A control that still enforces a needed restriction is class (d), whatever its age.
- **FR-006 Portability proof.** In a checkout at a path outside `/home/dzack` (a temporary clone with a temporary `HOME`), the install and build recipes give: a working agent-memory binding, the shell instruction-path overrides, the harness and MCP configuration, and the installed links. Each is checked by reading the generated file or link target.
- **FR-007 Host proof.** On `rack` and on `bahamut`, with the current stable harness, after install: an ordinary tool call, a subagent call and an `improved-webtools` call work, and `opencode debug agents` shows the same effective permissions as before for each agent that OD-2 leaves unchanged.

## Acceptance

- `rg -n "/home/dzack" $(git ls-files)` returns only the class (b) lines of the inventory.
- The checks of FR-006 pass in the temporary clone through the repository's existing build and test recipes.
- The checks of FR-007 have their recorded results for both hosts on #31.

## Owner decisions

- **OD-2** The earlier design removes the `permissions` block from `interactive.md` and `orchestrator.md` and leaves `plan.md` one rule (`edit` allowed), so that OpenCode's native policy applies. Whether that keeps each needed restriction is read with `opencode debug agents` before and after (FR-005). The observed result goes to #31 with the question. Default until the answer: the three blocks stay.
- **OD-1** When the inventory finds a control whose class (c or d) the runtime check does not settle, the question goes to #31 with the observed behaviour. Default until the answer: the control stays.

## Out of scope

Legacy microagent consolidation (#52); redundant tool interfaces and persistent MCP processes (#2).
