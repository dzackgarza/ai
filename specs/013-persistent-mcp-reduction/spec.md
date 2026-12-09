# Remove unnecessary persistent MCP processes and redundant tool interfaces

**Issue**: [dzackgarza/ai#2](https://github.com/dzackgarza/ai/issues/2), section "Current contract".

## Problem

Each agent session starts the MCP servers of `mcp/mcp-servers.yml` and of the harness overrides. Some are long-lived local processes that few sessions use; some duplicate a native harness tool, a CLI or an LSP. The old five-server inventory and its 80% estimate are stale.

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

## Acceptance

- Each effective MCP definition has a row with a decision and, for keep, a named capability.
- The six operations of FR-004 each have a recorded real invocation and result.
- The after measurement shows the removed processes absent in a new session on both hosts.
- Each consumer of a removed server (skill text, recipe, config) names its replacement.

## Out of scope

The microagent stack (#52); permission machinery (#31); SearXNG engines (#1).
