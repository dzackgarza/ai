# Contract: the uv launcher

`~/.local/bin/uv ARGS...`

1. **Project directory.** Read ARGS from the left. `--directory DIR`, `--directory=DIR`, `--project DIR` or `--project=DIR` names the directory; with both, `--project` is read from `--directory`, as uv reads it. The first argument that is no option and no value of an option is the command. For the command `run`, reading stops at the program to run (the first argument after `run` that is no option and no value of an option) or at `--`. For every other command, reading goes to the end. Options that take a value are skipped with their value; the list of these options is generated from `uv --help` and `uv run --help` of the real uv when the launcher is installed. Without either option the directory is the working directory. From there, the project directory is the nearest directory upwards that holds a `pyproject.toml`, with links resolved.
2. **Selected.** The project directory is selected when it is a line of `~/.local/share/production-python/members`.
3. **In a selected checkout.**
   - Command `sync` or `venv`: print `uv COMMAND: CHECKOUT runs from the shared environment HOST_ENV. Change it through production-python in ~/ai.` on standard error and exit with status 2. The real uv does not start.
   - Any other command: start the real uv with the same arguments, with `UV_PROJECT_ENVIRONMENT` set to HOST_ENV and `UV_NO_SYNC=1`.
4. **Elsewhere**, or with no member list, or when the directory cannot be resolved: start the real uv with the arguments and the environment unchanged.
5. The launcher replaces itself with the real uv (`exec`), so the exit status and both output streams are those of uv.

## Effect of each uv command that can write an environment, in a selected checkout

Measured on 2026-12-31 with uv 0.12.5 on a throwaway project with the two variables set ([research.md](../research.md), R13). The row of `uv lock` is from uv's documentation.

| Command | Result | Launcher |
| --- | --- | --- |
| `uv sync` | would remove every package that the project does not require | refused |
| `uv venv` | fails because the environment exists; with `--clear` it empties the environment | refused |
| `uv run` | runs from HOST_ENV; package list unchanged | passed |
| `uv run --with PKG` | runs from an overlay over HOST_ENV; package list unchanged | passed |
| `uv run --script` | runs from the script's own cached environment | passed |
| `uv add`, `uv remove` | edit the project's `pyproject.toml` and `uv.lock`; package list unchanged | passed |
| `uv lock`, `uv tree`, `uv export`, `uv build` | do not write an environment | passed |
| `uv pip install`, `uv pip uninstall`, `uv pip sync` | look for `.venv` of the directory, not for HOST_ENV; with no `.venv` they end with status 2 and uv's message that no environment was found | passed |
| `uv tool`, `uvx` | use the tool directory | passed |

Not covered: a caller that names `~/.local/libexec/uv/uv`, or that names HOST_ENV itself (`uv pip install --python HOST_ENV/bin/python`), acts as it says.
