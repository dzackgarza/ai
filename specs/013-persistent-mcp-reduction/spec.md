# Remove unnecessary persistent MCP processes and redundant tool interfaces

**Issue**: [dzackgarza/ai#2](https://github.com/dzackgarza/ai/issues/2), section "Current contract".

## Problem

Each agent session starts the MCP servers of `mcp/mcp-servers.yml` and of the harness overrides. Some are long-lived local processes that few sessions use; some duplicate a native harness tool, a CLI or an LSP. The old five-server inventory and its 80% estimate are stale.

## Established facts (2026-12-09)

- `mcp/mcp-servers.yml` has eight entries: `improved-webtools`, `lean-lsp`, `blender`, `blender-b`, `unreal`, `node_repl`, `aseprite`, `octo`. Its only scoping field is `exclude_harnesses`, used once. Each other definition goes to each harness on each host.
- `rack`: OpenCode has `lean-lsp`, `blender`, `blender-b`, `unreal`, `aseprite`, `octo`. Claude Code, Codex, Amp and Qwen have `sdl-mcp`, `improved-webtools` and `octo`. `sdl-mcp` left the manifest in `a45918f`, and nothing listens on its port 39150. `improved-webtools` there starts from the repository's old name. The sync has not run on `rack` since `a45918f`; a sync today adds `lean-lsp`, `blender`, `blender-b`, `unreal` and `aseprite` to those four harnesses. `rack` has no Blender, Aseprite or Unreal Editor.
- `bahamut` (reached with `ssh -F ~/.config/bahamut-login/client.conf bahamut` while the laptop tunnel is up): OpenCode as on `rack`; Claude Code has `improved-webtools` and `lean-lsp`; Codex, Amp, Gemini and Antigravity have `aseprite`, `blender`, `blender-b`, `improved-webtools`, `lean-lsp`, `unreal` (Codex also `node_repl`).
- No Serena definition and no Serena process exists on either host.
- Not yet measured: memory and process cost (FR-002), and the six symbol operations (FR-004).

## Requirements

- **FR-001 Inventory.** For each host (`rack`, `bahamut`) and each harness (Claude Code, OpenCode, Codex), list each effective enabled MCP definition, with its source file and its kind: local persistent process, remote endpoint, or app-owned section (for example `node_repl`). Serena's presence is checked in the effective configs, not assumed.
- **FR-002 Baseline.** For each local persistent process, measure resident memory and process count for one idle session and for one session that does a real task with the tool. Record the commands.
- **FR-003 Decision for each server.** One row for each server: keep, on demand, or remove.
  - Remove when a native harness tool, a CLI, an LSP or a plugin gives the same capability. Before removal, compare latency and fidelity on one real operation.
  - On demand when the capability is needed and rarely used and the harness can start the server only when it is called.
  - Keep when a concrete capability needs MCP (the Lean LSP tools, the editor tools of Blender, Unreal and Aseprite, remote Octo, `improved-webtools`). The row names that capability.
  - App-owned sections do not change.
- **FR-004 Symbol operations.** Each of these works through the current tool surface, shown on a real file of this repository: find references; regex replacement; replacement of a symbol's body; insertion before a symbol; insertion after a symbol; cross-file rename. The expected surface is the harness's LSP tool and `ast-grep`. Where one is missing, the simplest faithful replacement is supplied; it uses real LSP or syntax-tree semantics. Serena is not reinstalled.
- **FR-005 improved-webtools.** Its search, fetch and domain adapters stay at its maintained owner. No `webtools-manager` copy.
- **FR-006 Change.** The manifest and the harness configs are edited to the decisions. The canonical tool-discovery text (the Skills table and the tool rows of `AGENTS.global.md`) names the surface for each removed interface.
- **FR-007 Result.** The measurement of FR-002 is repeated on the same workload after the change. The before and after numbers, the decision table and the six operation checks go in one comment on #2.

## Decisions

| Definition | Decision | Reason |
| --- | --- | --- |
| `sdl-mcp` on `rack` | Remove | Not in the manifest; endpoint dead |
| `node_repl` | Unchanged | Owned by the desktop application |
| `octo` | Keep | Remote; no local process |
| `blender`, `blender-b`, `unreal`, `aseprite` | Project scope: `~/Dropbox/yipe-remake` on `bahamut` | The only project with their files; `rack` has no editor |
| `lean-lsp` | Keep in every session | Lean calls come from directories that are not Lean projects |
| `improved-webtools` | Keep for now; replace by the repository's command once it ships one and the same calls give the same output through both | The server keeps no state and starts a process for each call; the repository has no command today |

Project scope needs one new manifest field, `projects`: the sync writes such a definition into the project-level configuration of each listed directory (Claude Code, OpenCode, Codex) and into no user-level section. A harness with no project-level place keeps the definition at user level.

For the symbol operations of FR-004: no mature command-line client was found for references, rename and symbol range. The earlier design proposes two short scripts over Jedi (Python) and ts-morph (TypeScript), in one skill.

## Owner decisions

The defaults below are applied. Scope: the table applies to Claude Code, OpenCode and Codex on both hosts; for Amp, Qwen, Gemini and Antigravity, which have no project-level place, a definition with `projects` stays at user level (OD-3). The symbol-operation surface for FR-004 is the harness LSP tool, `ast-grep`, and the two Jedi and ts-morph scripts of OD-1 for the operations those two lack, for Python and TypeScript.

- **OD-1** The two scripts are hand-written glue over mature libraries. Default: they are written. Alternative: `@lsproxy/cli` with a language server for each language.
- **OD-2** `lean-lsp` in Claude Code holds one Lean server (about 67 MB) for each session, and few Claude Code sessions call it. Default: it stays. Alternative: exclude Claude Code.
- **OD-3** Antigravity has no project scope and starts the editor servers in each session on `bahamut`. Default: they stay there. Alternative: exclude Antigravity.

## Acceptance

- Each effective MCP definition has a row with a decision and, for keep, a named capability.
- The six operations of FR-004 each have a recorded real invocation and result.
- The after measurement shows the removed processes absent in a new session on both hosts.
- Each consumer of a removed server (skill text, recipe, config) names its replacement.

## Out of scope

The microagent stack (#52); permission machinery (#31); SearXNG engines (#1).

## Defaults added at intake

- Project-level files written by the sync for a `projects` entry: Claude Code `<dir>/.mcp.json` (key `mcpServers`), OpenCode `<dir>/opencode.json` (key `mcp`), Codex `<dir>/.codex/config.toml` (table `mcp_servers`).
- A listed directory that does not exist on the host is skipped with a printed notice; nothing is created. The definition is written to no user-level section, including for a harness with no project-level place: such a harness gets it at user level only on a host where a listed directory exists.
- `improved-webtools` on 2026-12-09: the repository `dzackgarza/improved-webtools` holds an OpenCode plugin and `mcp-server` (FastMCP); it holds no command-line entry point. The comparison "same calls through both" therefore cannot run; the manifest row stays until the owner's repository ships one.
