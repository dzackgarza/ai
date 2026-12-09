# Symbol operations (T002), 2026-12-09

Real file: `mcp/sync_mcp_configs.py`, copied with `b.py` (imports `carry_over_preserved`) to a scratch directory so the repository file stays unchanged. Tool: `uvx --from ast-grep-cli ast-grep` (the `sg` on `PATH` is not ast-grep). Each step ran on the output of the step before.

| Operation | Invocation | Result |
| --- | --- | --- |
| Find references | `ast-grep run -l python -p 'carry_over_preserved' .` | 5 hits: definition line 216, calls at 289 and 326 in `a.py`, import and use in `b.py` |
| Regex replacement | `ast-grep run -l python -p 'ENV_TOKEN_PATTERN' -r 'ENV_PATTERN' a.py -U` | 2 changes |
| Replace a symbol's body | `-p 'def expand_path($P) -> $R:\n    $$$B' -r 'def expand_path(path: str) -> Path:\n    return Path(path)'` | 1 change; the old docstring and body replaced |
| Insert before a symbol | `-p 'def expand_path($$$A) -> $R:\n    $$$B' -r 'def before_marker() -> None: ...\n\n\ndef expand_path($$$A) -> $R:\n    $$$B'` | 1 change; `before_marker` precedes `expand_path` |
| Insert after a symbol | the same pattern with the new definition after `$$$B` | 1 change; `after_marker` follows `expand_path` |
| Cross-file rename | `ast-grep run -l python -p 'carry_over_preserved' -r 'merge_preserved' . -U` | 5 changes in `a.py` and `b.py`; both files parse |

Named gap: `ast-grep` matches syntax, not scope. Find-references and rename do not separate a shadowing local, a same-named attribute or a same-named symbol of another module from the target. The LSP tool of the harness gives scope-aware answers; it is not present in the session that ran this check, and no language server (`pyright-langserver`, `typescript-language-server`, `jedi`) is installed on `rack`. The OD-1 scripts (Jedi for Python, ts-morph for TypeScript) supply scope-aware references and rename in T003.
