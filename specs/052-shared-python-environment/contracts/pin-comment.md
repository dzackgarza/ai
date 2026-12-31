# Contract: the reason at a pin

A pin is, in a `pyproject.toml`: an exact version (`==`, `===`), a compatible-release or upper bound (`~=`, `<`, `<=`) in `project.dependencies`, `project.optional-dependencies`, `dependency-groups`, `build-system.requires`, `tool.uv.constraint-dependencies` or `tool.uv.override-dependencies`; `requires-python` with an upper bound or an exact version; a `rev` or `tag` in `tool.uv.sources`; `tool.uv.exclude-newer`; and a direct reference (`NAME @ URL`, or a `git` or `url` source). A `path` source names code on the same machine and is no pin.

The reason is a comment on the pin's line, or on the comment lines directly above it.

```toml
dependencies = [
    # pytest 9 raises KeyError in its traceback filter under Python 3.14 (pytest issue NNNN).
    # Remove when a pytest release contains the correction.
    "pytest>=8,<9",
    # No release on an index; the default branch is the newest version.
    "itree @ git+https://github.com/dzackgarza/itree",
]
```

- Every pin needs the comment.
- An exact version, a bound, `requires-python`, a `rev`, a `tag` and `exclude-newer` need a comment that contains `Remove when` and the condition.
- A direct reference without `rev` or `tag` needs the reason only. In `NAME @ git+URL@REF`, REF is a `rev` when it is 7 to 40 hexadecimal digits, a `tag` when it starts like a version number (`1.2`, `v1.2`), and a branch otherwise.

KIND in a line of `pin-check` is one of `exact version`, `upper bound`, `requires-python`, `rev`, `tag`, `exclude-newer` and `direct reference`.
