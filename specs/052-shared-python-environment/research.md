# Research: one shared Python environment for the host projects

Every "measured" line was run on 2026-12-31 on bahamut with uv 0.12.5, or on rack with uv 0.11.17 where the line says so. The measurements of the design are in the design record of run 5046e4c2; this file holds the decisions that the plan adds.

## R1. How the definition includes each member's dependency groups and extras

- **Decision**: `production-python/pyproject.toml` is generated from `production-python/members`. The generator reads each member's `pyproject.toml` and writes the member with each of its extras as a dependency (`NAME[EXTRA,...]`), the requirements of each of its dependency groups (with `include-group` entries followed) into the definition's own `dev` group, one path source for the member, and the member's name in `override-dependencies`. The source of a member that is a package (a `[build-system]` table, and no `tool.uv.package = false`) is `{ path = PATH, editable = true }`. The source of a virtual member is `{ path = PATH, package = false }`: uv then installs the member's requirements and not the member (uv documentation, Dependencies, "Virtual dependencies").
- **Rationale**: uv includes the dependency groups of workspace members in a lock, and not those of a path dependency (uv source, `crates/uv-workspace/src/workspace.rs`, `group_requirements`; pip-interface docs `docs/pip/packages.md`: `--group` reads the current project). Members name their test requirements in different places: `spec-kit/structured` has a group `test`. The measurement that the 25 members lock together read the dependencies, each extra and each dependency group of each project (issue 232, E2). Measured for the generator: a generated definition with four members and their groups locks (87 packages). Five members have no build backend (ai/opencode, ai/spec-kit/workflows, ai/spec-kit/extensions/mathematical-research, coordinator and lean-cas-dsl-leaf-contracts); without `package = false` uv would build them with the legacy setuptools backend (uv 0.8 changelog). Measured on 2026-12-31: a definition with three of them as `package = false` sources, their names in `override-dependencies`, and two packages locks (155 packages), and the lock records them as `source = { virtual = PATH }`. `ai/scripts` is a package with a setuptools layout; its editable installation exists today in `opencode/.venv`, and its `workspace_scripts.egg-info` directory is ignored by Git.
- **Alternatives considered**: `uv pip install --group PATH:dev` after the sync (documented, but its result is not in the lock); the group `dev` only (a member whose tests need another group could not run them in its checkout).

## R2. Where the launcher and the real uv live

- **Decision**: the launcher is `~/.local/bin/uv`. The real `uv` and `uvx` move to `~/.local/libexec/uv/`, and the install receipt `~/.config/uv/uv-receipt.json` gets that directory as `install_prefix`. `~/.local/bin/uvx` becomes a symbolic link to the real `uvx`.
- **Rationale**: on bahamut `~/.local/bin` is the first directory with a `uv` in the PATH of an interactive shell (`~/.zshenv`), of an agent's shell and of the systemd user manager. On rack the units name `/home/dzack/.local/bin/uv` by its absolute path, and the user manager's PATH has no `uv`. A launcher at this one path serves each of these callers with no change to any PATH file or unit. `uv self update` keeps the prefix of the receipt (uv source, `self_update.rs`; docs `reference/installer.md`). Measured: `uvx` starts the `uv` beside its own real path, so a link to the real `uvx` works and does not pass through the launcher.
- **Alternatives considered**: a new directory before `~/.local/bin` on PATH (needs edits in three shell files, the session wrapper and an environment file on each host, and does not serve the absolute paths in units).
- **Rack**: the user manager's PATH gets `~/.local/bin` through `~/.config/environment.d/10-local-bin.conf`, so that FR-007 holds there for a unit that calls `uv` by name.

## R3. Where the lock job works, and how it publishes

- **Decision**: the lock job works in its own clone of this repository on rack, `~/.local/share/production-python/lock-clone`, which it brings to `origin/main` with a detached checkout before each run and refuses to use when `git status --porcelain` prints a line. The path sources of the definition are absolute (`/home/dzack/Dropbox/repos/PATH`), so the lock has the same content wherever the definition lies. The job regenerates the definition, locks with `uv lock --upgrade`, builds the candidate environment `~/.local/share/production-python/venv.next` with `uv sync --locked`, validates it, commits the two files with the hooks of the repository and pushes to the main branch. On any failure it restores the two files with `git checkout` and ends with a non-zero status.
- **Rationale**: measured: with an absolute path source uv writes the absolute path into the lock (`source = { editable = "/home/dzack/Dropbox/repos/itree" }`). Both hosts have the home directory `/home/dzack`. The commit hook of this repository (`just test-commit`) checks the staged files and needs no task trailer outside a workflow step (`justfile`, `test-native-unit-acceptance`).
- **Trigger**: `production-python-lock.timer` once a day (labelled default: the request asks for the newest versions and states no interval), and `scripts/production-sync` on rack, which starts `production-python-lock.service` when the generator's output differs from the published definition or `uv lock --check` fails. Measured: after a member gained a requirement, `uv lock --check` and `uv sync --locked` both fail with uv's hint to update the lock.
- **Alternatives considered**: a lock on each host (two locks, rejected by the design review); a lock in CI (CI has no member checkouts); relative path sources (the lock would then depend on the place of the clone).

## R4. How the retirement finds a user of an environment

- **Decision**: a process uses an environment when its `/proc/PID/cmdline` or `/proc/PID/maps` names a path inside it. Its unit is the last `*.service` component of `/proc/PID/cgroup` below `user@UID.service`. A process in the unit that the recipe itself runs in is no service process: the recipe reports it as in use and stops nothing, so a recipe that an agent starts from inside a user service never stops that service.
- **Rationale**: the interpreter of a uv environment is a link to a shared CPython under `~/.local/share/uv/python`, so `/proc/PID/exe` does not name the environment (measured on the three services that run from `research/subrepos/jupyter-assistant-api/.venv`).

## R5. Which uv tool installations belong to this account

- **Decision**: a tool is this account's installation of a member's project when its `uv-receipt.toml` names that project with a local directory or with a Git URL under `github.com/dzackgarza/`. A tool of the same name from an index names neither and stays.
- **Rationale**: measured on bahamut on 2026-12-31: the receipts name the directories `/home/dzack/ai/opencode/scripts/skill` (skill-cli, through the link `~/ai`), `/home/dzack/.local/state/production-sync/ai/spec-kit/structured` (speckit-structured, from the clone of `scripts/production-sync`) and `/home/dzack/gitclones/itree` (itree). The second is not under `~/Dropbox/repos`, so the place of the directory cannot decide.

## R6. The form of a reason at a pin

- **Decision**: a comment on the pin's line or on the comment lines directly above it. For an exact version, an upper bound, a commit `rev` and a release cooldown the comment contains the words `Remove when` followed by the condition. Contract: [contracts/pin-comment.md](contracts/pin-comment.md).
- **Rationale**: a program can check the place and the two words; a reviewer reads the reason.

## R7. Interpreter of the scripts

- **Decision**: the launcher is POSIX `sh` (about 5 ms a call, measured). Provisioning, retirement and the lock job are `bash` scripts beside `scripts/production-sync`, which they extend. The generator and the pin check are single Python files with no third-party import, started with `python3` (3.14 on bahamut, 3.12 on rack; `tomllib` needs 3.11).
- **Rationale**: none of them can run from HOST_ENV, which they build.

## R8. specify-cli

- **Decision**: the member `spec-kit` is the one source. Its checkout holds the fork release, of which the upstream revision that `spec-kit/workflows/pyproject.toml` names is an ancestor (measured: 26 commits later). The `rev` in `spec-kit/workflows/pyproject.toml` and the exact version in itree (dzackgarza/itree#89) are pins under FR-019.

## R9. Work units of the other repositories

Filed on 2026-12-31. They are version 2 of this feature; dzackgarza/ai#234 lists them and carries the asserts that range over the other repositories. No unit of version 1 needs one of them.

- Pins that state no reason, one unit for each repository: dzackgarza/agent-memory#132, dzackgarza/zotero-local-write-api#76, dzackgarza/zotero-library#26, dzackgarza/new-qual-site#218, dzackgarza/itree#89, dzackgarza/math-pdf-reader#87, dzackgarza/automated-reviews#10, dzackgarza/ai-review-ci#606, dzackgarza/lean-jupyter-kernel#26, dzackgarza/sage-indefinite-port#98, dzackgarza/sagemath-mypy-plugin#19, dzackgarza/jupyter-mcp-server#14, dzackgarza/sage#60, dzackgarza/research#971, dzackgarza/sage-extensions#689, dzackgarza/sage-lsp-server#8, dzackgarza/textext-v2#5.
- Call sites that need the project's own `.venv`, `uv sync` or `uv tool install` (R14): dzackgarza/agent-conversations#10, dzackgarza/coordinator#25, dzackgarza/lean-cas-dsl-leaf-contracts#27, dzackgarza/usage-limits#26, dzackgarza/openmath-status#51, and a comment with the lines and the added expected behavior on dzackgarza/ai-review-ci#606, dzackgarza/itree#89, dzackgarza/math-pdf-reader#87, dzackgarza/new-qual-site#218, dzackgarza/agent-memory#132.
- dzackgarza/jupyter-mcp-server#15: the project that three user services start from its own environment (FR-024). Decided there: it states its cause and does not join, because the services start the copy in the repositories volume of the Sage container.
- dzackgarza/sage-categories and dzackgarza/project-management are archived on GitHub and read-only. They take no change and have no unit.
- dzackgarza/tree-sitter-sage and dzackgarza/pandoc-flowmark (the checkout `flowmark`) are forks whose matching lines are their upstream's. They have no unit.
- `lattice-database` under `~/Dropbox/repos` is not a Git repository. It has no unit.
- The ledgers of dzackgarza/research and dzackgarza/new-qual-site held 100 sub-issues, the limit of GitHub. One closed issue with no sub-issues was detached from each (research#931, closed as not planned with the title of the open #930; new-qual-site#189, closed as a duplicate), and the new unit was attached in its place. A comment on each ledger records the change and the two commands that undo it.
- dzackgarza/textext-v2 had a work unit as its root. It now has the ledger textext-v2#4 with the former root #2 and the new unit below it.

## R10. Editable members after a change

- **Decision**: provisioning runs when the hash differs from the validation record. The hash is one value in every script: the SHA-256 over `production-python/uv.lock`, `production-python/members` and each member's `pyproject.toml`, in the order of the members file (data-model.md).
- **Rationale**: measured: after a member gained a console command with no change of its requirements, `uv lock --check` passed and `uv sync --locked` installed the member again and created the command. The lock alone does not show this change.

## R11. Member checkouts on rack

Measured on 2026-12-31: the Dropbox daemon runs on rack and keeps `~/Dropbox/repos` (`dropbox status`: "Syncing 865,404 files"). At that time rack had no `~/Dropbox/repos/coordinator` and no `zotero-library/lib/book_finder/pyproject.toml`. Of the other 24 members, 23 had a `pyproject.toml` with the same SHA-256 on both hosts, and new-qual-site differed in one line (`qualc.cli:command` on rack, `qualc.cli:main` on bahamut). Neither absent directory carries the attribute `user.com.dropbox.ignored` on bahamut, so both are in the daemon's queue. The provider of the checkouts on rack is that daemon, which runs today. Nothing is cloned into the tree: a clone there would be uploaded back. The provisioning recipe on rack ends with a non-zero status and names a checkout that is not there yet, and changes nothing (specification, Edge Cases). `scripts/production-sync` provisions only a machine that has a validation record, so rack is untouched until its first provisioning by hand in milestone v1.3. While a member's `pyproject.toml` on rack is older than on bahamut, the published lock is behind for bahamut: `uv sync --locked` there ends with uv's message that the lock needs an update, HOST_ENV stays as it was, and the next provisioning after the daemon delivered the file and the lock job ran passes. Rack has 6.3 GB free; uv links the files of an environment from its cache, so HOST_ENV and the candidate environment share one copy of each package.

**How a member's change reaches its checkout.** `scripts/production-sync` updates this repository and openmath-status (its loop, line 69). Every other checkout changes when somebody pulls or merges in it on bahamut, and Dropbox carries the tree to rack. This plan keeps that: the lock job and the provisioning read each member's `pyproject.toml` as it is in its checkout. A fast-forward of nineteen other repositories by `scripts/production-sync` was considered and left out: measured on bahamut, 17 of the 19 checkouts hold uncommitted changes and `spec-kit` is on the branch `dzack`, and no requirement needs it.

## R12. One uv version on both hosts

Measured: bahamut runs uv 0.12.5 and rack 0.11.17. `just install` runs `uv self update` after it has installed the launcher, on each host.

## R13. uv commands that can write an environment

Measured on 2026-12-31 with uv 0.12.5, in a throwaway project with a path dependency, with `UV_PROJECT_ENVIRONMENT` set to a throwaway environment and `UV_NO_SYNC=1`. The package list is that of `uv pip list --python ENV`.

| Command | Exit | Package list of the environment |
| --- | --- | --- |
| `uv add pyfiglet` | 0 | unchanged; `pyproject.toml` and `uv.lock` edited |
| `uv remove pyfiglet` | 0 | unchanged |
| `uv run --with pyfiglet python ...` | 0 | unchanged; `sys.prefix` is the environment |
| `uv venv` | 2, "A virtual environment already exists" | unchanged |
| `uv venv --clear` | 0 | empty: the environment was made again |
| `uv pip install pyfiglet`, with no `.venv` in the directory | 2, "No virtual environment found" | unchanged |
| `uv pip install`, `uv pip uninstall`, with a `.venv` in the directory | 0 | unchanged; the `.venv` changed |

`uv sync` under the two variables was measured in the design record: it removes what the project does not require. The launcher therefore refuses `sync` and `venv`, and passes every other command ([contracts/launcher.md](contracts/launcher.md)).

## R14. Callers that break when a checkout is served from HOST_ENV

Measured on 2026-12-31 with `git grep` over the tracked files of each repository under `~/Dropbox/repos`.

- `uv sync` in a recipe that a person runs in the checkout: agent-conversations `justfile` 20, coordinator `justfile` 68 and 76, itree `justfile` 22, lean-cas-dsl-leaf-contracts `justfile` 26, math-pdf-reader `justfile` 74, 90, 292 and `scripts/provision.sh` 15, usage-limits `justfile` 19, new-qual-site `justfile` 96, ai-review-ci `justfile` 91. The launcher refuses these in a selected checkout.
- `.venv/bin` of the project: agent-conversations (`justfile`, 11 lines, and `systemd/agent-conversations-sync@.service` 9), ai-review-ci (`justfile` 107 and 112, `repo-hooks/pre-commit` 15 and 19), math-pdf-reader (`justfile` 253, `server/src/config.rs` 70, `src/contract/config.ts` 53, `scripts/test-runtime.py` 38), new-qual-site (`justfile` 91, 161, 166), openmath-status (`justfile` 65). These fail once the `.venv` is in the trash.
- ai-review-ci `src/ai_review_ci/focused_test.py` 197 and `src/ai_review_ci/red_commit.py` 54 take `.venv/bin/python` of the repository under test as the default interpreter. The commit hook of every repository that ai-review-ci serves depends on it.
- **Decision**: a member is installed into HOST_ENV from the start and is selected for the launcher, the linked commands and the retirement only after the work unit of its repository, and never before dzackgarza/ai-review-ci#606. `production-python/members` records this on the member's line. Six of the seven members inside this repository have no such caller and are selected from the start: the tests of this repository run from the `.venv` of the repository root, which is no project and stays. `ai/opencode` is selected after dzackgarza/dotfiles#14 (R15). The selection of the other members is version 2, dzackgarza/ai#234: it needs a change in eleven other repositories, and version 1 proves the launcher, the provisioning, the retirement and the lock job on the six members first.
- Callers that need no change: a service that starts `~/.local/bin/uv run` (dotfiles, ai-studio-apps, mathread, local-apps, jupyter-mcp-server) reaches the launcher, which is at that path. `mathread.service` uses `uv run --project`, which the launcher reads.

## R15. A caller in an archived repository

`~/.config/systemd/user/workstreams-dashboard-refresh.service` (dotfiles) starts `scripts/refresh_workstreams_dashboard.py` of the archived repository project-management, which names `~/ai/opencode/.venv/bin/llm-invoke` (line 38). Measured: the service is `static`, has no timer and is inactive. After the retirement of `opencode/.venv` that path would be absent. The script's repository is read-only, so the unit is in the repository of the service: dzackgarza/dotfiles#14. `ai/opencode` is selected after it.

## R16. A seventh project inside this repository

`opencode/skills/git-guidelines/scripts/extract_unresolved_issues` is a tracked project of this repository that the first survey missed. The skill git-guidelines starts it with `uv run --directory ~/ai/opencode/skills/git-guidelines/scripts/extract_unresolved_issues -m extract_unresolved_issues` (`operations/operations.md` 301 to 322, `creating-prs.md` 480). Its requirements are cyclopts, pydantic and rich with no bound, and each of the three is in the measured lock already.

- **Decision**: it is a member and is selected from the start. The launcher serves those `uv run --directory` calls from HOST_ENV, and no text of the skill changes.
- **Measured on 2026-12-31**: a generated definition with four members and this project locks (88 packages: the 87 of R1 and the project). Its checkout has no `.venv`, and no recipe, hook or service names one. Its `pyproject.toml` has the same SHA-256 on both hosts.

## R17. A machine that is not provisioned

- **Decision**: the member list is the mark of a provisioned machine. On a machine without it, `just install` and `scripts/production-sync` install skill-cli and speckit-structured with `uv tool install` as they do today, and `scripts/production-sync` starts no provisioning. On a machine with it, they install neither, and `scripts/production-sync` provisions when the hash differs from the validation record.
- **Rationale**: `sync_structured` in `scripts/production-sync` keeps the `speckit` command of each host at the published source. Rack is provisioned at milestone v1.3 at the earliest, and only when Dropbox has delivered each member checkout (R11). Until then its commands stay current by the present path, and nothing on rack changes when milestone v1.2 is pushed.
- **Alternatives considered**: remove the two installations on every machine (rack's `speckit` would stay at its last version until rack is provisioned); let `just install` provision (it would fail on rack while a checkout is absent).

## R18. coordinator is a project of rack only

Measured on 2026-12-31 between 19:47 and 19:50 UTC, when the generator of unit U01 named `coordinator: no pyproject.toml` on bahamut.

- On rack the checkout is `~/gitclones/coordinator`, a directory outside `~/Dropbox/repos`: its HEAD is of 2026-12-31, it has 1235 tracked files and no change. Rack has no `~/Dropbox/repos/coordinator`.
- On bahamut `~/gitclones` is a link to `~/Dropbox/repos`. `~/Dropbox/repos/coordinator` there is a copy whose HEAD is of 2026-12-26, and 902 of its 962 tracked files, `pyproject.toml` among them, were absent from its working tree.
- The link `~/coordinator` on each host is of 2026-12-26: on rack it leads to `~/gitclones/coordinator`, on bahamut to a directory outside every checkout.

- **Decision**: coordinator leaves the member list, which has 25 members since then. The definition names each member by one absolute path that both hosts need (R3), and the generator refuses an absent checkout. FR-021 has its cause at dzackgarza/coordinator#25. Its line returns to `production-python/members` when a checkout of it exists at one path on both hosts.
- **Correction of R11**: the Dropbox daemon was never to deliver this directory to rack. The other absent file of R11, `zotero-library/lib/book_finder/pyproject.toml`, is in the daemon's queue as R11 says.
- **Task T001** names 26 lines for the members file. The file has the 25 lines of FR-002 as it stands now.

## R19. A comment cannot hold a reason

Measured at the commit of unit U01: the commit hook refused `production-python/pyproject.toml:1: remove code comment`. The check (`ai-review-ci`, `scripts/check_staged_comments.py`) reads each staged file that has a lexer, TOML, shell, Python and `justfile` among them, and refuses the first comment that it finds in the whole file. Every repository of this account that uses these hooks has the same check.

- **Decision**: the reason of a pin is an entry of the table `[tool.pins]` in the same `pyproject.toml` ([contracts/pin-comment.md](contracts/pin-comment.md)), and the cause of a project that keeps its own environment is the key `tool.production-python.own-environment`. Both are data that a check reads without parsing prose. This replaces the comment of R6.
- **What stays**: the rule of the owner, that a pin states its reason and its removal condition in the project's own file, at the pin's name.
- **Tasks T009 and T010** name the comment and the two messages of the earlier contract. They are carried out with the table and the messages of [contracts/pin-comment.md](contracts/pin-comment.md) as it stands now.
- **Alternatives considered**: a file beside `pyproject.toml` (the reason would leave the file that holds the pin); an exemption for `pyproject.toml` in the hook (a change of another repository's check for this one use).

## R20. The lock job under the Git guard

Measured on 2026-12-31 in a clone of this repository at `4403a6cf` on bahamut, with a commit that changed only `production-python/uv.lock`:

- `git commit` ended with status 1: "A trivial task ... needs no run. Commit it with: SPECKIT_TRIVIAL=1 git commit".
- `SPECKIT_TRIVIAL=1 git commit` passed the hook in 0.7 s.
- `SPECKIT_TRIVIAL=1 git push --dry-run origin HEAD:main` passed the push hook in 30.5 s.

So the lock job of U07 could not publish: its cases ran against a repository without hooks. `docs/operating-constraints.md` (Git delivery) names the flag for a direct commit and push outside a workflow step, which the publication of a generated lock is.

- **Decision**: the lock job sets `SPECKIT_TRIVIAL=1` for its commit and for its push. Its cases get a hook that refuses both without the flag. The correction is a task that the convergence of the run appends, because a unit cannot change the task list.
- **Correction of R3**: the sentence that the commit hook needs no task trailer outside a workflow step was not measured in a clone.

## R21. The lock holds paths relative to its directory

Measured on 2026-12-31 with the first real run of the lock job, on bahamut: the job published 9eef49a2, which differs from the lock before in one line, `{ name = "workspace-scripts", editable = "../scripts" }` against `editable = "../../../../../Dropbox/repos/ai/scripts"`. `ai/opencode` names the member `ai/scripts` by the relative path `../scripts` in its own `pyproject.toml`, and uv writes such a path into the lock relative to the directory of the lock. After that commit `uv lock --check` passed in the release clone of `production-sync` (`~/.local/state/production-sync/ai/production-python`, as deep below the home directory as the job's clone) and failed in `~/Dropbox/repos/ai/production-python`.

- **Decision**: every uv command that reads or writes the lock runs in a copy of `pyproject.toml` and `uv.lock` beside the environment, `ENVIRONMENT.definition`: `~/.local/share/production-python/venv.definition` for HOST_ENV and `venv.next.definition` for the candidate of the lock job. Both lie in one directory, which is the same path on both hosts, so the relative paths of the lock are the same for every checkout and every host. `scripts/production-python --lock-check` is the check of the lock; `uv lock --check` in `production-python/` of a checkout says nothing.
- **Correction of R3**: the sentence that the lock has the same content wherever the definition lies holds for the path sources of the definition, which are absolute, and not for a relative source that one member has for another.
- **Alternatives considered**: an absolute source in `ai/opencode` (FR-003 leaves a member's file as it is, and the next member with a relative source would bring the defect back); a clone of the job at the depth of the checkout (the release clone and the Dropbox checkout differ in depth on the same host).

## R22. The cases and the test guidelines

The fourth convergence read the cases and scripts against `opencode/skills/test-guidelines/SKILL.md`.

- **Decision**: the provisioning script imports each module in a process of its own and reads the exit status; it has no `try`/`except`. The host of the lock job is the content of `production-python/lock-host`, so the cases run under the real `hostname`. The cases of the two install recipes run the real uv against a throwaway checkout with a copy of the `justfile`. No case asserts on the text of an error message; the lines that a contract fixes stay.
- **No program is replaced** (unit U16). The cases had replaced `systemctl` and `lake` on PATH. `scripts/production-sync` now asks for the lock job by writing `~/.local/share/production-python/lock-requested`, and the unit `production-python-lock.path` starts the service when that file changes, as `speckit-register-sync.path` does for the register; a case reads the file. The calls for the structured CLI, the provisioning and the request stand outside the block that builds the workflow engine, so a production checkout without `spec-kit/workflows/formal` reaches them and no case needs `lake`. The units of the lock job are linked and enabled in the block of `install` that does the same for the other units of this repository, which no case runs; the recipe `_install-production-python-host` writes only the environment file, and a case reads that file. The one case that needs a real unit, the retirement of a service, uses the real user manager with a unit of its own name (`scripts/tests/test_production_python_service.py`).

## R23. Rack reads the members from Git

Measured on 2027-01-01, bahamut against rack, with the SHA-256 of every file of `git ls-files` in the repository of each member other than this one:

| Repository | Tracked | Missing on rack | Different on rack |
| --- | --- | --- | --- |
| agent-conversations | 144 | 0 | 0 |
| automated-reviews | 114 | 0 | 0 |
| ai-review-ci | 666 | 0 | 1 |
| lean-jupyter-kernel | 140 | 0 | 1 |
| openmath-status | 10377 | 0 | 1 |
| itree | 136 | 0 | 10 |
| usage-limits | 196 | 0 | 13 |
| lean-cas-dsl-leaf-contracts | 132 | 0 | 32 |
| new-qual-site | 19527 | 3 | 42 |
| zotero-library | 2872 | 15 | 13 |
| user-emulator | 49 | 22 | 1 |
| github-summary | 63 | 31 | 0 |
| project-management | 106 | 42 | 5 |
| lean-sage-port | 215 | 90 | 0 |
| flowmark | 284 | 107 | 1 |
| math-pdf-reader | 1606 | 256 | 0 |
| mathread | 943 | 399 | 0 |
| spec-kit | 1070 | 544 | 0 |

- 1,509 tracked files were missing. The eight repositories with 22 or more missing files have no `.git` on rack. Ten of the fifteen missing files of zotero-library are in `lib/book_finder`.
- `dropbox status` on rack said "Syncing 909,944 files" at 09:05 UTC and "Syncing 910,690 files" at 09:22 UTC. `dropbox filestatus` said "Dropbox isn't responding!". The last entry of `sync_history.db` is of 2026-12-31 19:48 UTC.
- `just -g production-python` on rack at 09:16 UTC ended with status 1 in the build of `specify-cli`: "OSError: Readme file does not exist: README.md". `spec-kit/pyproject.toml` names `README.md` as its readme, and the file is one of the 544.
- `zotero-library/lib/book_finder` is on bahamut in four commits of the branch `main` (8bb1d1dc, 586a4e61, 78ca051e, af831334) that were not pushed. Its publication belongs to dzackgarza/zotero-library#26.
- The `pyproject.toml` of each member in a repository of `production-python/repositories` was compared on bahamut at 10:04 UTC with the one that GitHub served for the published branch. It is equal but for four members. book_finder is not published. new-qual-site differs in one line of `[project.scripts]`, a table that the lock does not hold. flowmark has the two requirements `pebble>=5.2.3` and `pygls>=3.0.0` on origin and lacks them on bahamut, whose checkout is behind. spec-kit has version 1.4.4 on bahamut and 1.4.9.dev0 on origin.
- The branch `dzack` of spec-kit, which the checkout on bahamut is on, was deleted on origin on 2026-12-30 at 12:25 UTC, after a merge into `main`, which holds each of its commits. `git ls-remote` finds no such branch. The line `spec-kit ... dzack` of `production-python/repositories` therefore cannot be fetched until it names `main` or the branch is published again.
- With uv 0.12.5 a lock for a path source is byte-identical whether the path is a link to a directory or a directory, and `uv lock --check` and `uv sync --locked` pass in both cases.

- **Decision**: the definition names each member at `~/.local/share/production-python/sources/PATH`. On rack the entries of that directory are clones of the published branches that `production-python/repositories` names, and only `scripts/production-python --sources` writes them, with a fetch and a forced detached checkout. `ai` and `openmath-status` are links to `~/Dropbox/repos` there, because `scripts/production-sync` keeps those two at `origin/main`. On bahamut every entry is a link to `~/Dropbox/repos`, so the owner's checkouts stay in use, in editable form. One published lock serves both hosts.
- **Rationale**: dzackgarza/ai#159 states the rule: production runs a published revision in a checkout outside Dropbox that only a deploy step writes.
- **Correction of R11**: the Dropbox daemon is not the provider of the checkouts on rack. The sentence of R11 that nothing is cloned into the tree still holds, because the clones lie outside `~/Dropbox`. The path of R3 (`/home/dzack/Dropbox/repos/PATH`) is replaced by the path above.
- **Correction of R18**: the last bullet on R11 there says that `zotero-library/lib/book_finder/pyproject.toml` is in the daemon's queue. It was absent because its commits were not pushed.
- **Consequences**:
  - A member whose requirements are not published cannot be provisioned on rack. When its `pyproject.toml` is absent from the branch, the generator names it, and the lock job then publishes nothing.
  - A host whose checkout differs in a member's requirements or version from the published branch (measured with uv 0.12.5: `uv lock --check` fails after a change of the version alone) fails the lock check until the change is pushed or pulled. Its installed environment stays as it was.
  - A module of a member is imported from a path under `sources` on both hosts. On bahamut that path resolves to the file in the checkout.
  - A clone of depth 1 has no tags. flowmark takes its version from Git: measured on 2027-01-01, such a clone gives `0.0.1.dev1` and the checkout on bahamut gives `0.7.1.dev330`. The lock holds no version for it, and no member states a bound on flowmark.
- **Alternatives considered**: wait for the daemon (it did not answer, and its queue grew between the two readings); a clone of every member on bahamut too (an edit in the owner's checkout would reach HOST_ENV only after a push).

## R24. The checkouts on bahamut follow their published branches

Measured on bahamut on 2027-01-01, after a fetch of each repository of `production-python/repositories`:

- R23 has the differences between the checkouts and the published branches that matter for the lock: flowmark (17 commits behind, which add `pebble` and `pygls`), spec-kit (on the merged and deleted branch `dzack`) and `zotero-library/lib/book_finder` (not published). A lock that rack makes from the published branches does not fit bahamut while its checkouts are elsewhere.
- `git push --dry-run origin main` in `~/Dropbox/repos/zotero-library` at 10:15 UTC ended with "ai-review-ci push gate failed: just test-push". This is why the four commits with `lib/book_finder` were not published until then. They were published later that day: `origin/main` has the directory at b261e32d.
- At 10:25 UTC spec-kit was switched to `main` and brought to `origin/main` (50d5b04e). The local branch `dzack` is kept; its tip is an ancestor of `origin/main`.
- The first run of `scripts/production-python --sources` with the fast-forward, directly after that, ended with status 0. It brought itree forward by 4 commits. Seven checkouts had nothing to fetch: agent-conversations, ai-review-ci, automated-reviews, github-summary and spec-kit were at `origin/main`, and mathread and project-management had only commits of their own beyond it. Eight checkouts stayed as they were at that run:

| Checkout | Behind | Cause |
| --- | --- | --- |
| flowmark | 17 | local changes in `README.md`, `docs/shared/flowmark-readme-shared.md`, `src/flowmark/lint_authoring.py` and `tests/test_lint_authoring.py` |
| lean-cas-dsl-leaf-contracts | 75 | two untracked `plan.json` files that the branch has too |
| lean-jupyter-kernel | 35 | local changes in seven files, and an untracked `plan.json` that the branch has too |
| lean-sage-port | 6 | five untracked `plan.json` files that the branch has too |
| user-emulator | 6 | an untracked `plan.json` that the branch has too |
| math-pdf-reader | 22 | one commit of its own |
| new-qual-site | 11 | one commit of its own |
| usage-limits | 5 | one commit of its own |

- Of these eight, only flowmark differed from its branch in a requirement or a version.
- Later on 2027-01-01 the work that blocked these eight was committed and merged with `origin/main`. At 10:47 UTC `--sources` printed no line. Every checkout that the repositories file names was level with its branch except mathread (one commit of its own) and project-management (six): both repositories are archived on GitHub, so these commits cannot be pushed. They have nothing to fetch and get no line.
- The lock of this change was made after that, so it holds `pebble` and `pygls`.

- **Decision**: on a host that is not the lock host, `scripts/production-python --sources` brings each linked checkout that `production-python/repositories` names forward to its published branch, with a fetch and `git merge --ff-only`. A checkout that cannot follow stays as it is and is named with the cause, and the status stays zero. spec-kit follows `main`. `zotero-library/lib/book_finder` leaves the member list, which has 24 members since then, and zotero-library leaves the repositories file. It was not published when this was decided; both lines return with dzackgarza/ai#234. The line of coordinator returns with dzackgarza/coordinator#25 (R18).
- **Rationale**: one lock serves both hosts only while both read the same revision of each member. A fast-forward loses nothing: Git refuses it when it would overwrite a local change, and it is not tried when the checkout has commits of its own beside new ones. The lock check already decides whether a host can install, so a checkout that stays behind does not stop the other members.
- **Correction of R11**: R11 left out a fast-forward of the other repositories, because most checkouts hold uncommitted changes and no requirement needed it. An uncommitted change stops a fast-forward only where the new commits change the same file, and the common lock needs it since rack reads the published branches.
- **Corrections of R23**: a checkout on bahamut no longer changes only when somebody pulls or merges in it. The line of spec-kit in `production-python/repositories` names `main`, so it can be fetched.
- **Consequence**: while a checkout on bahamut stays behind a change of a requirement or a version on its branch, a lock that rack makes does not fit it, and the lock check on bahamut fails. The installed environment stays as it was until the checkout follows.
- **Alternatives considered**: a stash or a forced checkout (it would move or lose the owner's work); a status other than zero for a checkout that stays (every pass of the sync would fail for work in progress in any one repository).

## R25. A clone on the lock host takes only the files that it lacks

Measured on rack on 2027-01-01. `scripts/production-python --sources` fetched each clone with `--depth 1`, and GitHub answers a shallow fetch of a new commit with every file of that commit, not with the difference:

- After two commits of its branch the clone of new-qual-site held four packs of 353 MB each (10:20 to 10:47 UTC). Its `.git` had 1.4 GB, on a disk with 2.5 GB free.
- The clone of math-pdf-reader held two packs of 16 MB.

Measured on bahamut on the same day against dzackgarza/math-pdf-reader, with `du -sk .git`:

| Fetch of the next commit | Before | After |
| --- | --- | --- |
| `--depth 1` | 16.2 MB | 32.1 MB, in two packs of 16.2 MB |
| without `--depth`, in a shallow clone | 15.9 MB | 76 MB, with 899 commits, because a merge brings history from outside the shallow boundary |
| `--depth 1 --filter=blob:none`, after the checkout | 16.4 MB | 16.5 MB, also in a clone that was made without the filter |

Measured on bahamut with Git 2.56.1 and a local source that is read through `file://`, with one file of 1 MB and 121 small ones:

- `git upload-pack` sends the whole commit too: after a second commit that changes one small file the object store grew from 987 KB to 1973 KB, and with the filter from 998 KB to 1002 KB.
- With fewer than 100 objects (`fetch.unpackLimit`) the growth does not show, because Git unpacks the fetch into loose objects and the second copy of a file falls together with the first. The case of this behavior therefore has more files.
- The maintenance that Git starts in the background after a fetch folded the two packs into one within three seconds there. It does not save the download, and the packs of new-qual-site on rack were not folded.

- **Decision**: the fetch of a clone on the lock host keeps `--depth 1`, the URL and the forced detached checkout, and asks for no blob with `--filter=blob:none`. The checkout fetches the files that the commit needs and the clone lacks. A clone that exists stays and needs no replacement.
- **Rationale**: the filter is the one change that removes the repeated download, and it works in the clones that rack has.
- **Alternatives considered**: a fetch without `--depth` (the second row of the table); a new partial clone with the whole history of the branch in place of each present one (every clone would be downloaded once more, and the earlier ones would fill the trash of rack).
