# Open obligations: configuration drift (#31)

From the independent review of `a1cc4c8` and `1943825` (run `79cba4e4`). The review had no finding against the content of the two commits.

| ID | Obligation | Blocked by |
| --- | --- | --- |
| F1 | T004: host proof on `rack` and `bahamut`, recorded on #31 | The rebuild of F2 |
| F2 | Rebuild `opencode/opencode.json` from the skeleton, then repeat the `rg "/home/dzack"` check. Until then T002 stays open. | The file holds uncommitted edits of another session |
| F3 | Complete the FR-006 portability checks in a temporary clone: the tool-install steps of `just install` and a full `build_config.py` run did not finish on the network | None |
