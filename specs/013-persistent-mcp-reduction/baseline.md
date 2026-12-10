# Baseline (T001), 2026-12-09

Method: `mcp/measure_mcp_server.py` starts one server over stdio, runs `initialize` and `tools/list`, waits 5 s, records process count and PSS plus swap in MB of the process tree ("idle"); then makes one tool call and records again ("task"). `mcp/measure_mcp_processes.py PATTERN` totals the live processes of all running sessions. Memory is PSS plus swap from `/proc/PID/smaps_rollup`. Workloads are fixed here and reused at T004.

Command form: `uv run --script mcp/measure_mcp_server.py --tool TOOL --arguments JSON -- SERVER_COMMAND`.

| Host | Server | Workload (tool, arguments) | Idle: processes, MB | Task: processes, MB | Note |
| --- | --- | --- | --- | --- | --- |
| rack | improved-webtools | `websearch` `{"query":"lean mathlib"}` | 1, 94.8 | 1, 94.9 | call 13.6 s |
| rack | lean-lsp | `lean_local_search` `{"query":"Nat.add_comm","limit":3}`, `LEAN_PROJECT_PATH=~/gitclones/lean-categories` | 1, 73.8 | 1, 74.1 | |
| rack | lean-lsp | `lean_diagnostic_messages` on `LeanCategories/AlgebraicFamilies.lean` | 1, 69.7 | 1, 84.0 | shared Lean LSP failed to start (error result) |
| rack | blender, blender-b | `get_scene_info` | 1, 55.9 | 1, 56.7 | no Blender: connect refused |
| rack | aseprite | none | not measurable | not measurable | `~/gitclones/aseprite-mcp` absent; the server cannot start |
| bahamut | improved-webtools | `websearch` | server exits at start | server exits at start | SearxNG `http://searxng.local` answers 502 |
| bahamut | lean-lsp | `lean_local_search`, `LEAN_PROJECT_PATH=~/gitclones/lean-cas-dsl` | 1, 67.8 | 1, 68.0 | |
| bahamut | blender, blender-b | `get_scene_info` | 1, 53.1 | 1, 56.2 | Blender installed, not running: connect refused |
| bahamut | aseprite | `create_canvas` `{"width":8,"height":8,"filename":"/tmp/m.aseprite"}` | 2, 85.3 | 2, 85.3 | |

Live sessions on rack (`measure_mcp_processes.py`, one run, many sessions): `blender-mcp` 8 processes, 147.1 MB; `improved-webtools-mcp` 12 processes, 449.6 MB; `lean-lsp-mcp|lake serve|lean --server` 4 processes, 29.7 MB.

`unreal` and `octo` are remote endpoints: no local process. `node_repl` is app-owned.
