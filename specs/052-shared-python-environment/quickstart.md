# Quickstart: validation of the shared Python environment

Prerequisites: bahamut or rack, on bahamut the member checkouts under `~/Dropbox/repos`, on rack access to the remotes that `production-python/repositories` names, `just install` run once after this feature landed.

| Step | Command | Expected |
| --- | --- | --- |
| 1 | `command -v uv; readlink -f ~/.local/bin/uvx` | `~/.local/bin/uv` (the launcher); a path in `~/.local/libexec/uv` |
| 2 | `just -g production-python` | last line `production-python: ~/.local/share/production-python/venv, N members, M commands linked`; status 0 |
| 3 | `readlink -f ~/.local/bin/skill-cli` | a path inside HOST_ENV |
| 4 | `cd ~/ai/scripts && uv run python -c 'import sys, scripts; print(sys.prefix); print(scripts.__file__)'; ls -d .venv` | HOST_ENV; the file `~/.local/share/production-python/sources/ai/scripts/...`, which `readlink -f` resolves to a file inside the checkout; `.venv` is absent |
| 5 | `cd ~/ai/scripts && uv sync; echo $?` | the refusal line of [contracts/launcher.md](contracts/launcher.md); `2`; `uv pip list --python HOST_ENV` is unchanged |
| 6 | in a clone of this repository in another directory, in `scripts/`: `uv run python -c 'import sys, scripts; print(sys.prefix); print(scripts.__file__)'` | the clone's `.venv`; a file inside the clone |
| 7 | `just -g production-python-retire; uv tool list` | `retired: PATH` lines; no tool of a selected member (after milestone v1.2: neither skill-cli nor speckit-structured) |
| 8 | `cd ~/ai && just test-push; echo $?; ls -d scripts/.venv spec-kit/structured/.venv` | `0`; both paths are absent |
| 9 | on rack: `just -g production-python-lock`; then on both hosts, after one run of `scripts/production-sync`: `just -g production-python; sha256sum ~/ai/production-python/uv.lock; git -C ~/ai status --short` | the lock job's last line; the summary line with status 0; the same hash on both hosts; no output |
| 10 | `just -g pin-check ~/ai` | no output; status 0 |
| 11 | after step 2: `ls -l ~/.local/share/production-python/sources` | on rack a directory for each line of `production-python/repositories`, and a link into `~/Dropbox/repos` for `ai` and for `openmath-status`; on bahamut a link into `~/Dropbox/repos` for every entry |
| 12 | on rack: `git -C ~/.local/share/production-python/sources/itree log -1 --format=%H; git ls-remote git@github.com:dzackgarza/itree.git refs/heads/main` | the same commit twice, after a run of `scripts/production-python --sources` |
| 13 | on bahamut: `scripts/production-python --sources; echo $?; git -C ~/Dropbox/repos/itree status -sb` | one line `production-python: DIRECTORY stays as it is: CAUSE` for each checkout that cannot follow its published branch; `0`; itree is not behind `origin/main` unless such a line names it |

Tests of the feature: `just test-production-python` runs the launcher, the generator, provisioning, retirement and the pin check against throwaway projects in a temporary home directory with the real uv.
