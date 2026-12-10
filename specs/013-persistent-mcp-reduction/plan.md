# Plan: persistent MCP reduction

Spec: [spec.md](spec.md). Tasks: [tasks.md](tasks.md).

- Measurement (T001, T004): PSS plus swap from `/proc/PID/smaps_rollup`, summed over each server's process tree, for one idle session and one session that calls one tool of the server. The commands are recorded in the #2 comment; T001 commits the script it uses under `mcp/`.
- Symbol operations (T002): `ast-grep` for regex and body replacement and insertion; the harness LSP tool for references and rename; gaps are named for T003.
- Sync (T003): `mcp/` sync code gains a `projects` list per manifest entry and writes the project-level files of the spec's "Defaults added at intake". Its test covers a listed and an unlisted directory. The manifest drops `sdl-mcp` leftovers and moves the four editor servers to `projects`. `improved-webtools` stays in the manifest (FR-005; debt F1).
- Discovery text (T003): the Skills table and tool rows of `AGENTS.global.md` name `ast-grep`, the LSP tool and the new scripts.
- Result (T004): one comment on #2 with before and after numbers, the decision table and the six checks.
