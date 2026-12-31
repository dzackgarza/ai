# Contract: the reason of a pin

A pin is, in a `pyproject.toml`: an exact version (`==`, `===`), a compatible-release or upper bound (`~=`, `<`, `<=`) in `project.dependencies`, `project.optional-dependencies`, `dependency-groups`, `build-system.requires`, `tool.uv.constraint-dependencies` or `tool.uv.override-dependencies`; `requires-python` with an upper bound or an exact version; a `rev` or `tag` in `tool.uv.sources`; `tool.uv.exclude-newer`; and a direct reference (`NAME @ URL`, or a `git` or `url` source). A `path` source names code on the same machine and is no pin.

The reason is an entry of the table `[tool.pins]` in the same file. Its key is the name of the pinned package, compared as an index compares names (`Two_x` and `two-x` are one name), or `requires-python`, or `exclude-newer`. A comment cannot hold the reason: the commit hook refuses every code comment ([research.md](../research.md), R19).

```toml
dependencies = [
    "pytest>=8,<9",
    "itree @ git+https://github.com/dzackgarza/itree",
]

[tool.pins.pytest]
reason = "pytest 9 raises KeyError in its traceback filter under Python 3.14 (pytest issue NNNN)."
remove-when = "a pytest release contains the correction"

[tool.pins.itree]
reason = "No release on an index; the default branch is the newest version."
```

- Every pin needs an entry with a `reason` that is not empty.
- An exact version, a bound, `requires-python`, a `rev`, a `tag` and `exclude-newer` also need `remove-when` with the condition.
- A direct reference without `rev` or `tag` needs the reason only. In `NAME @ git+URL@REF`, REF is a `rev` when it is 7 to 40 hexadecimal digits, a `tag` when it starts like a version number (`1.2`, `v1.2`), and a branch otherwise.
- An entry whose name has no pin in the file is an error: a reason that outlives its pin misleads.
- The generated definition `production-python/pyproject.toml` repeats the requirements of its members, whose own files hold the reasons. The check does not read a file that has the key `tool.production-python.generated-by`.

KIND in a line of `pin-check` is one of `exact version`, `upper bound`, `requires-python`, `rev`, `tag`, `exclude-newer` and `direct reference`.
