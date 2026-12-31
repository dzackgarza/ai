# Data model

| Entity | Place | Written by | Read by | Content |
| --- | --- | --- | --- | --- |
| Members file | `production-python/members` in this repository | a person, one line for each member | generator, provisioning | `PATH` (a selected member) or `PATH after OWNER/REPO#N[,OWNER/REPO#N]` (a member that is installed and not yet selected, with the work units that precede its selection); PATH is relative to `~/Dropbox/repos`; `#` starts a comment |
| Definition | `production-python/pyproject.toml` | generator, in the lock job | uv | members as dependencies with each of their extras, the requirements of each of their dependency groups, one path source for each member (`/home/dzack/Dropbox/repos/PATH`; `editable = true` for a package, `package = false` for a virtual member), `override-dependencies`, `requires-python = ">=3.14"`, `package = false`, and the table `[tool.production-python]` with `generated-by` and `generated-from`, which names the generator in place of a comment and by which the pin check knows the generated file |
| Lock | `production-python/uv.lock` | lock job only | provisioning (`uv sync --locked`) | uv's lock of the definition |
| Copy of the definition | `~/.local/share/production-python/venv.definition` (for the candidate: `venv.next.definition`) | provisioning, lock job | uv | `pyproject.toml` and `uv.lock` of the definition, copied before each uv command that reads or writes the lock, because the lock holds paths relative to its directory ([research.md](research.md), R21) |
| HOST_ENV | `~/.local/share/production-python/venv` | provisioning | launcher (as the project environment), linked commands | the locked packages and each member that is a package, in editable form |
| Candidate environment | `~/.local/share/production-python/venv.next` | lock job | lock job's validation | the same, from a lock that is not yet published; removed with `trash` when the job ends |
| Member list | `~/.local/share/production-python/members` | provisioning, only when validation passed | launcher, retirement | absolute real path of each selected member's checkout, one for each line |
| Validation record | `~/.local/share/production-python/validated` | provisioning, only when validation passed | retirement, `scripts/production-sync` | the hash: SHA-256 over `production-python/uv.lock`, `production-python/members` and each member's `pyproject.toml`, in the order of the members file, as they were installed and validated |
| Lock clone | `~/.local/share/production-python/lock-clone` on rack | lock job | lock job | a clone of this repository at `origin/main` with no local change |
| Launcher | `~/.local/bin/uv`, source `production-python/uv-launcher` | `just install` | every caller of `uv` | see [contracts/launcher.md](contracts/launcher.md) |
| Real uv | `~/.local/libexec/uv/uv`, `uvx` | `just install` (moved once), `uv self update` | launcher | the uv binaries |

State of a machine: *not provisioned* (no member list; the launcher starts the real uv unchanged) → *validated* (member list, links and a record that equals the present hash) → *behind* (the member list and links of the last pass, and a record that differs from the present hash). The retirement acts only in *validated*. A new published lock or a changed `pyproject.toml` of a member makes the machine *behind* until provisioning passes again.
