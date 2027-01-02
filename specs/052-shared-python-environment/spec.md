# Feature Specification: One shared Python environment for the host projects

**Feature Directory**: `specs/052-shared-python-environment`

**Created**: 2026-12-31

**Status**: Draft

**Owner**: [#232](https://github.com/dzackgarza/ai/issues/232)

**Input**: the request recorded for work unit #232 (`request.md` of run 5046e4c2, kept on the owner's machine), and the Description and Expected Behavior of the issue.

## Terms

- **Host project**: a Python project of this account that does not import Sage and runs on bahamut or on rack outside the Sage container.
- **HOST_ENV**: the one shared environment of the host projects on a machine. Its path is `~/.local/share/production-python/venv` (labelled default: a fixed path under the user's data directory, outside the Dropbox tree, the same on both machines).
- **Definition**: the directory `production-python/` of this repository, with one `pyproject.toml` and one `uv.lock`. Its dependencies are the member projects.
- **SOURCES**: the directory `~/.local/share/production-python/sources` of a machine. On bahamut each entry `SOURCES/DIRECTORY` is a link to `~/Dropbox/repos/DIRECTORY`, and a checkout whose repository `production-python/repositories` names is brought forward to its published branch when it can follow. On rack the entry is a clone of the repository's published branch, which `production-python/repositories` names; the entries of `ai` and `openmath-status`, which `scripts/production-sync` keeps at `origin/main`, are links there too ([research.md](research.md), R23 and R24).
- **Member**: a host project that the definition names, with each of its dependency groups and extras. A member that is a package (its `pyproject.toml` has a `[build-system]` table and does not set `tool.uv.package = false`) is installed into HOST_ENV from its checkout `SOURCES/PATH`, in editable form. A member that is no package is a **virtual member**: HOST_ENV holds its requirements, and its files run from the checkout. On 2026-12-31 five members were virtual: ai/opencode, ai/spec-kit/workflows, ai/spec-kit/extensions/mathematical-research, coordinator and lean-cas-dsl-leaf-contracts.
- **Member checkout**: the directory that `SOURCES/PATH` of a member leads to, as HOST_ENV installed it: a directory under `~/Dropbox/repos` where the entry of SOURCES is a link, and the directory in SOURCES itself where it is a clone. A linked one may hold work of the owner that is not published: it follows its branch by a fast-forward only. A second copy of the same project elsewhere is no member checkout.
- **Selected member**: a member whose checkout the launcher serves from HOST_ENV. A member is installed into HOST_ENV from the start. It is selected once no recipe, hook or service of its repository needs the project's own `.venv` any more; `production-python/members` names the work unit that removes that need. Where this specification speaks of the launcher, the linked commands, the retirement and SC-001 to SC-005, "member checkout" means the checkout of a selected member. At the end of version 2 every member is selected.
- **Launcher**: the `uv` command that PATH finds first on bahamut and on rack.
- **Lock job**: the one operation that writes the definition's lock.
- **Pin**: in a project's `pyproject.toml`, an exact version, an upper bound, a commit `rev`, a release cooldown, or a direct reference (a dependency that a Git or URL source names, with or without a branch or a `rev`). A path source names code on the same machine and is no pin.
- **Production use**: a start or an installation of a host project on bahamut or on rack for the owner's work. The setup of CI and of any other host is not production use.

## Versions

- **Version 1** (work unit dzackgarza/ai#232): User Stories 1 to 5, FR-001 to FR-020, FR-022 and FR-027. It proves the core in this repository and on both hosts: the definition with every member installed, the launcher, provisioning, the retirement, the lock job, the pin check, the pins and call sites of this repository, and the four selected members.
- **Version 2** (work unit dzackgarza/ai#234): User Story 6, FR-021 and FR-023 to FR-025. It selects `ai/opencode` and each member of another repository, adds agent-memory and zotero-local-write-api as members, and brings the pins, causes and call sites of the other repositories to the rule. dzackgarza/ai#234 lists the work unit of each repository.

A success criterion that speaks of each host project, or of each project of this account, holds in version 1 for the selected members and for this repository, and in version 2 as written.

## Design decisions and their reasons

The design record of run 5046e4c2 (`product-design.md`) holds the measurements. This section states what was decided.

1. **Two shared environments.** Projects that import Sage keep `/sage/.venv` inside the Sage container. All other projects share HOST_ENV. One environment for everything, inside the Sage container, was considered and rejected. Measured on 2026-12-31: 10 of 29 host projects do not resolve against the versions in the Sage image; a change of the image's lock is a full image build (the environment layer lies under about 27 GB of later layers, and the weekly build takes about 1 hour 45 minutes); `docs/operating-constraints.md` keeps Git, hooks and the workflow on the host, where they must run while the container is stopped.
2. **HOST_ENV is the environment of an ordinary uv project.** One lock for many projects follows the One Version Rule (https://opensource.google/documentation/reference/thirdparty/oneversion): an upgrade reaches every project at once, and a conflict shows to whoever upgrades. Measured: `uv lock` and `uv sync` build the environment with members installed from their directories, and one `override-dependencies` line in the definition replaces a member's Git source for another member.
3. **The launcher selects HOST_ENV for member checkouts only.** uv names one project environment with UV_PROJECT_ENVIRONMENT and skips its implicit update with UV_NO_SYNC (https://docs.astral.sh/uv/concepts/projects/config/, https://docs.astral.sh/uv/reference/environment/). Set for the whole machine, they failed three measurements: a clone ran the installed checkout's code with no message; a project outside HOST_ENV failed on import; `uv sync` removed the other projects' packages (301 list lines to 50). uv has no setting that limits them to some directories, and direnv does not reach the agents' shells. A launcher that sets them for one call in a member checkout passed each of these cases in a spike.
4. **One job owns the lock.** Two hosts that each lock for themselves hold two locks. The lock job publishes one, and each host installs it with a locked sync.
5. **Rejected:** one uv workspace over all repositories (a member that names another member through a Git source does not lock, and with workspace sources the member no longer resolves alone); the two variables for the whole machine or for one directory tree (above); production use only, with `uv run` left at the uv default (does not meet the issue's asserts).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Provision the shared environment (Priority: P1)

The owner, or an agent for him, runs one recipe on a machine. HOST_ENV then exists at its fixed path with every member installed from its checkout, and the selected members' commands on PATH start from it.

**Why this priority**: every other story needs HOST_ENV.

**Independent Test**: on a machine without HOST_ENV, run the recipe, then start each command of a selected member with `--help` and read where it resolves.

**Acceptance Scenarios**:

1. **Given** no HOST_ENV, **When** the owner runs `just -g production-python`, **Then** the recipe installs the published lock without changing it, and prints uv's own summary and then one line: `production-python: HOST_ENV, N members, M commands linked`, with the path and the two counts.
2. **Given** the recipe ended with status 0, **When** the owner runs `readlink -f ~/.local/bin/skill-cli`, **Then** the result lies inside HOST_ENV, and the same holds for each command that a selected member declares.
3. **Given** the recipe installed HOST_ENV, **When** it validates, **Then** it starts each command that a selected member declares, from HOST_ENV, with `--help` and imports each top-level module of each member that is a package from HOST_ENV, and it prints one line for each failure and ends with a non-zero status when one fails. After a failure it has removed the validation record of this machine, so that the retirement refuses, and no tool and no `.venv`, and it has written no link and no member list.
4. **Given** the lock in the checkout is behind a member's requirements, **When** the owner runs the recipe, **Then** it ends with a non-zero status and uv's message that the lock is behind, and HOST_ENV is as before.
5. **Given** HOST_ENV exists and matches the lock, **When** the owner runs the recipe again, **Then** it ends with status 0 and the package list of HOST_ENV is unchanged.

---

### User Story 2 - `uv run` in a host project uses the shared environment (Priority: P1)

In the checkout of a member, the owner or an agent types `uv run ...` or `just test`, as today. The interpreter is HOST_ENV's, the code is the checkout's, and no `.venv` appears. In a clone, in a third-party project and in CI, `uv` behaves as its documentation describes.

**Why this priority**: this is the published behavior of the issue, and it removes the most separate environments.

**Independent Test**: with HOST_ENV provisioned, run the commands of the scenarios in one member checkout, one clone of it and one project that is not a member.

**Acceptance Scenarios**:

1. **Given** a member checkout, **When** a person runs `uv run python -c 'import sys; print(sys.prefix)'` there or in one of its subdirectories, **Then** the output is the path of HOST_ENV.
2. **Given** the same checkout, **When** the member's package is imported under `uv run` (the member is a package), **Then** its file lies inside that checkout.
3. **Given** the same checkout with no `.venv`, **When** a person runs `uv run`, `uv run --with PACKAGE ...`, `uv add PACKAGE`, `uv lock` or `uv run --script FILE` there, **Then** no `.venv` exists afterwards.
4. **Given** a member checkout, **When** a person runs `uv sync` or `uv venv` there, with or without global options before the command, **Then** the command ends with status 2, prints `uv COMMAND: CHECKOUT runs from the shared environment HOST_ENV. Change it through production-python in ~/ai.` on standard error, with the three names filled in, and the package list of HOST_ENV is the same before and after.
5. **Given** another directory, **When** a person runs `uv --directory CHECKOUT run ...` or `uv run --project CHECKOUT ...`, **Then** the result is that of scenarios 1 to 3.
6. **Given** a clone of a member in another directory, **When** a person runs `uv run` there, **Then** uv makes or uses the clone's own `.venv` and imports the clone's code, and `uv sync` there works as uv documents.
7. **Given** a project that is not a member, **When** a person runs any uv command there, **Then** the result is the same as with the real uv.
8. **Given** a member checkout, **When** a person runs `uv add PACKAGE`, **Then** uv writes the requirement to the project's `pyproject.toml` and lock, and HOST_ENV is unchanged.
9. **Given** an interactive shell of the owner, an agent's shell and the environment of the systemd user manager, **When** each resolves `uv`, **Then** each finds the launcher.

---

### User Story 3 - Retire the environments that HOST_ENV replaces (Priority: P2)

After a validated provisioning, the owner runs a second recipe. The `uv tool` installations of the selected members' projects and the `.venv` directories of their checkouts are retired directly after confirming that callers use the shared environment.

**Why this priority**: until they are gone, two environments can serve the same project.

**Independent Test**: with one user service running from a member's `.venv`, run the recipe and read the service's interpreter afterwards.

**Acceptance Scenarios**:

1. **Given** a provisioning whose validation passed, **When** the owner runs `just -g production-python-retire`, **Then** each `uv tool` installation of a selected member's project and each `.venv` of a selected member's checkout is removed, and the recipe prints `retired: PATH` for each.
2. **Given** the last provisioning on this machine failed validation or did not run, **When** the owner runs the recipe, **Then** it ends with a non-zero status and removes nothing.
3. **Given** a systemd user service whose process runs from an environment to retire, **When** the recipe reaches that environment, **Then** it stops the service, moves the environment, starts the service, and the service's new process runs from HOST_ENV.
4. **Given** any other process that runs from an environment to retire, **When** the recipe reaches that environment, **Then** it leaves it, prints `in use, retry later: PATH (PID)`, continues with the next one, and ends with a non-zero status.
5. **Given** the recipe ended with status 0, **When** the owner runs `uv tool list`, **Then** no line names the project of a selected member.
6. **Given** the retirement is complete, **When** `just install`, one run of `scripts/production-sync` and one start of each timer, hook and user service of this repository that runs a host project have finished, **Then** each of them worked, no member checkout has a `.venv`, scenario 5 still holds, and the package list of HOST_ENV is unchanged.

---

### User Story 4 - One published lock, upgraded on a schedule (Priority: P2)

The owner gets the newest versions without acting. The lock job on rack upgrades the lock on its schedule and when a member's requirements changed, validates the result, and publishes it. Each host installs the published lock.

**Why this priority**: a lock that nobody upgrades is a pin.

**Independent Test**: change one member's requirement in its checkout, let the lock job run, then read the lock and the state of the production checkout on both hosts.

**Acceptance Scenarios**:

1. **Given** the schedule fires, **When** the lock job runs, **Then** it locks with every package at the newest version that the members' requirements allow, in a clean clone of this repository, provisions a fresh environment from the new lock, validates it as in User Story 1, and publishes the lock to the main branch.
2. **Given** two members cannot agree on a package, **When** the lock job runs, **Then** it ends with a non-zero status and uv's message that names both, and the published lock is unchanged.
3. **Given** the validation of the new lock fails, **When** the lock job ends, **Then** the published lock is unchanged and the job's output names the failed command or import.
4. **Given** a member's merged `pyproject.toml` has a new requirement, **When** the member's checkout on rack holds that change, **Then** the lock job runs, and after it both hosts pass a locked install of the same published lock, and `git status` in the production checkout of this repository is clean on both.
5. **Given** a new lock is on the main branch, **When** `scripts/production-sync` runs on a host, **Then** it provisions HOST_ENV from that lock as in User Story 1 and does not write the lock.

---

### User Story 5 - A pin states its reason and its end (Priority: P3)

The owner reads a project's `pyproject.toml` and sees, at each pin, why it is there and what removes it. A pin without both is gone.

**Why this priority**: the pins decide how new "newest" is; the environment works before they are all removed.

**Independent Test**: run the pin check over one repository and compare with a reading of its `pyproject.toml` files.

**Acceptance Scenarios**:

1. **Given** the `pyproject.toml` files of this repository, **When** the pin check runs, **Then** it prints each pin that lacks its reason in the table `[tool.pins]` of the same file, and each exact version, upper bound, commit `rev` and cooldown whose entry states no condition that removes it, and it ends with a non-zero status when it printed one.
2. **Given** a pin whose reason no longer holds, **When** the work on that repository is done, **Then** the pin is removed and the requirement is a lower bound.
3. **Given** a project that is in neither shared environment, **When** a person reads its `pyproject.toml`, **Then** the key `own-environment` of its table `[tool.production-python]` states the cause.
4. **Given** every repository of this account that holds a project, **When** the pin check runs over each, **Then** it prints nothing.

---

### User Story 6 - Call sites and guidance in the other repositories (Priority: P3, version 2)

Every place that starts or installs a host project uses HOST_ENV, in every repository of this account, and the provisioning guidance that agents read prescribes the two shared environments.

**Why this priority**: an unchanged call site either fails after the retirement or recreates a separate environment.

**Independent Test**: after the changes of one repository, run its install and service entry points once and read `uv tool list` and the member checkouts.

**Acceptance Scenarios**:

1. **Given** a line of production use in any repository of this account that names `.venv/bin` of a host project, runs `uv tool install` for a project of this account, runs `uv pip` against a project environment, or names the real uv by an absolute path to run a host project, **When** the work on that repository is done, **Then** the line starts the command from HOST_ENV or calls `uv` through PATH.
4. **Given** a line that sets up CI or another host for a project, **When** the work on that repository is done, **Then** the line is unchanged in effect: it resolves, installs and runs the project alone from the project's own `pyproject.toml`, and it names no HOST_ENV.
2. **Given** the user services under `~/.config/systemd/user` that start a host project, **When** each has started once after the change, **Then** its process runs from HOST_ENV, or its project states the cause for a separate environment.
3. **Given** the skill tool-provisioning-and-environment-hygiene of dzackgarza/ai-review-ci, **When** an agent reads it, **Then** it prescribes HOST_ENV for host projects and `/sage/.venv` for projects that import Sage, and no environment for each project.

---

### Edge Cases

- **A member checkout is absent on a machine.** The provisioning recipe ends with a non-zero status and the line `PATH: no pyproject.toml`, with the member's PATH of the members file, before it starts uv. HOST_ENV is as before.
- **A repository of a member cannot be fetched on rack.** The provisioning recipe names it and ends with a non-zero status, after it tried the other repositories. HOST_ENV is as before.
- **The launcher cannot resolve the directory of the call** (the directory was removed). It starts the real uv with the arguments unchanged.
- **The member list is absent** (HOST_ENV was never provisioned). The launcher starts the real uv with the arguments unchanged for every directory.
- **A caller names the real uv by its absolute path in a member checkout.** uv behaves as documented and makes the project's own `.venv`. HOST_ENV is unchanged. The pin check does not cover this; User Story 6 removes such call sites.
- **A person's own command has an option named `--project`** (`uv run TOOL --project X`). The launcher reads `--project` only before the command of `uv run`, so the option of TOOL does not select an environment.
- **A member needs a package that HOST_ENV lacks** (its requirement is merged and the lock is not yet published). The member fails with Python's ModuleNotFoundError for that package. The provisioning recipe reports that the lock is behind.
- **A job that runs no Sage starts while the Sage container is stopped.** It starts, because HOST_ENV is on the host.
- **CI and other hosts.** No launcher and no HOST_ENV exist there. Each project resolves and runs alone from its own `pyproject.toml`.
- **A project stops being a member.** The next provisioning removes it from the member list, and `uv run` in its checkout is uv's default again.

## Requirements *(mandatory)*

### Functional Requirements

**The definition and HOST_ENV**

- **FR-001**: The repository MUST hold one definition of HOST_ENV in `production-python/`: one `pyproject.toml` whose dependencies are the members, each with a path source to `SOURCES/PATH` (in editable form for a package, with `package = false` for a virtual member) and with each dependency group and each extra of the member, and one `uv.lock`.
- **FR-002**: The initial members MUST be the host projects that lock together at the newest versions on CPython 3.14. On 2026-12-31 these were: agent-conversations, ai/opencode, ai/scripts, ai/spec-kit/structured, ai/spec-kit/workflows, ai/opencode/scripts/skill, ai/opencode/skills/git-guidelines/scripts/extract_unresolved_issues, ai/spec-kit/extensions/mathematical-research, ai-review-ci, automated-reviews, coordinator, github-summary, itree, lean-cas-dsl-leaf-contracts, lean-jupyter-kernel/nbdsl_kernel, lean-sage-port/tools/inventory, math-pdf-reader, mathread, openmath-status, project-management, usage-limits, user-emulator, zotero-library/lib/book_finder, spec-kit, flowmark, new-qual-site. A project of this list that no longer locks with the others is left out, with its cause stated as FR-021 requires. Later that day coordinator left the list for another cause, stated at dzackgarza/coordinator#25: its checkout is on rack only ([research.md](research.md), R18), and the definition names a member by one path that both hosts need. The list had 25 members since then. On 2027-01-01 zotero-library/lib/book_finder left the list, with its cause stated at dzackgarza/zotero-library#26: the commits that hold it were not published, because the push check of zotero-library refused them ([research.md](research.md), R24), and rack reads a member from its published branch. They were published later that day, and the member returns with dzackgarza/ai#234. That left 24 members. The Lean port removed the Python projects at `ai/spec-kit/structured` and `ai/spec-kit/extensions/mathematical-research`, leaving 22 members. The four selected checkouts are `ai/scripts`, `ai/spec-kit/workflows`, `ai/opencode/scripts/skill` and `ai/opencode/skills/git-guidelines/scripts/extract_unresolved_issues`. `ai/opencode` and each member of another repository are selected in version 2, by a change of `production-python/members` after the work unit that the file names on the member's line.
- **FR-003**: Where a member names another member through a Git source, the definition MUST replace that source with the member's checkout, and the member's own `pyproject.toml` MUST stay unchanged for this.
- **FR-004**: `just -g production-python` MUST install the published lock into HOST_ENV without writing the lock and validate (FR-005). After a validation that passed it MUST write the list of the selected members' checkouts beside HOST_ENV, link each command that a selected member declares into `~/.local/bin`, and print the line of User Story 1, scenario 1.
- **FR-005**: Validation MUST start each command that a selected member declares, from HOST_ENV, with `--help`, and import each top-level module of each member that is a package under HOST_ENV. It MUST print one line for each failure, end with a non-zero status when one failed, and record on the machine whether the last validation passed.
- **FR-006**: HOST_ENV MUST exist on bahamut and on rack at the same path, from the same published lock.

**The launcher**

- **FR-007**: The launcher MUST be the `uv` that an interactive shell of the owner, an agent's shell and the systemd user manager find first on PATH, on bahamut and on rack.
- **FR-008**: The launcher MUST find the project directory of a call: the value of `--directory`, else the value of `--project` (for `uv run`: when it stands before the program to run), else the working directory, and with both options the value of `--project` read from the directory of `--directory`, as uv reads it; from there the nearest directory upwards that holds a `pyproject.toml`.
- **FR-009**: When that directory is a member checkout, the launcher MUST make the call use HOST_ENV as the project environment with no implicit update of it, and otherwise MUST start the real uv with the arguments and the environment unchanged.
- **FR-010**: In a member checkout the launcher MUST refuse `uv sync` and `uv venv` with status 2 and the message of User Story 2, scenario 4, and MUST NOT start uv for them.
- **FR-011**: The launcher MUST pass every other command through, with its exit status and its output unchanged.
- **FR-012**: With no member list on the machine, the launcher MUST start the real uv unchanged.

**Retirement and call sites in this repository**

- **FR-013**: `just -g production-python-retire` MUST act only after a validation that passed, MUST remove each `uv tool` installation of a selected member's project and each `.venv` of a selected member's checkout, and MUST print `retired: PATH` for each.
- **FR-014**: Before it moves an environment, the recipe MUST look for a running process that uses it. For a systemd user service it MUST stop the service, move the environment and start the service. For any other process it MUST leave the environment, print `in use, retry later: PATH (PID)` and end with a non-zero status after the others are done.
- **FR-015**: On a provisioned machine (one that has a member list), `just install` and `scripts/production-sync` MUST NOT run `uv tool install` for the project of a selected member, and `scripts/production-sync` MUST provision HOST_ENV when the published lock, the member file or a member's `pyproject.toml` changed. On a machine without a member list both MUST install those projects as before this feature. `scripts/production-sync` MUST NOT write the lock.
- **FR-016**: Each line of production use in this repository that runs `uv sync` for a host project, runs `uv pip` against a project environment, names `.venv/bin` of a host project or runs `uv tool install` for the project of a selected member MUST start the command from HOST_ENV or through `uv run` in the member checkout. A line that sets up CI or another host MUST keep installing and running its project alone from the project's own `pyproject.toml`.

**The lock**

- **FR-017**: One lock job on rack MUST be the only writer of `production-python/uv.lock`. It MUST run on a schedule and when a member's requirements changed in its member checkout on rack, which for a repository that `production-python/repositories` names is the newest commit of its published branch.
- **FR-018**: The lock job MUST lock every package at the newest version that the members' requirements allow, in a clean clone, provision a fresh environment from the new lock, validate it (FR-005), and publish the lock to the main branch only when the validation passed. On a conflict or a failed validation it MUST leave the published lock unchanged and end with a non-zero status.

**Pins and exceptions**

- **FR-019**: Each pin in a `pyproject.toml` of this repository MUST be removed, or MUST have its reason in the table `[tool.pins]` of the same file, under the name of the pinned package ([contracts/pin-comment.md](contracts/pin-comment.md)). An exact version, an upper bound, a commit `rev` and a release cooldown MUST also state there the condition that removes it. The reason is no comment, because the commit hook of this account's repositories refuses every code comment, in a `pyproject.toml` too ([research.md](research.md), R19). Source: issue 232, Expected Behavior ("A pin states its reason at the pin"), and `docs/operating-constraints.md` at d9e60315, line 837 ("needs its reason at the pin, with the condition that removes it").
- **FR-020**: The repository MUST hold a pin check that reads the `pyproject.toml` files of a repository, prints each pin that FR-019 does not allow, and ends with a non-zero status when it printed one. A direct reference is a pin, also when it names a branch or no revision. A path source names code on the same machine and is no pin. The check MUST also print an entry of `[tool.pins]` that has no pin.
- **FR-021**: A project in neither shared environment MUST state the cause in the key `own-environment` of the table `[tool.production-python]` of its `pyproject.toml` (no comment, for the cause of R19), and MUST be absent from the definition.
- **FR-022**: `docs/operating-constraints.md` MUST state the rule: one shared production environment where requirements resolve together; lower bounds only; a pin with its reason and removal condition; each shared lock upgraded on a schedule. (On main since d9e60315.) It MUST also name the shared host environment: its path, its definition `production-python/` in this repository, its owner (the lock job on rack, this repository), and how a project selects it (the launcher in a selected member's checkout; `uv sync` and `uv venv` are refused there).

**Other repositories**

- **FR-023**: For every other repository of this account that holds a project, FR-019 and FR-021 MUST hold, and each call site of User Story 6, scenario 1 MUST be changed, and scenario 4 of that story MUST hold. Each change is made and verified in the owning repository through a work unit of that repository.
- **FR-024**: The user services under `~/.config/systemd/user` that start a host project MUST run from HOST_ENV, or their project states its cause (FR-021).
- **FR-025**: The skill tool-provisioning-and-environment-hygiene of dzackgarza/ai-review-ci MUST prescribe the two shared environments.
- **FR-026**: The report of dzackgarza/ai#232 MUST state that version 2 (dzackgarza/ai#234) is open, and MUST NOT state that FR-021 or FR-023 to FR-025 hold. Version 2 is complete when they hold.

**Not changed**

- **FR-027**: Third-party tools started with `uvx`, scripts with inline metadata, the lock files inside member repositories, CI of each project, and the Sage environment MUST keep their present behavior.

### Key Entities

- **Definition**: `production-python/pyproject.toml` and `production-python/uv.lock`; names the members and their sources.
- **HOST_ENV**: the environment at `~/.local/share/production-python/venv`; holds the locked packages and each member that is a package, in editable form.
- **Member list**: a file beside HOST_ENV with the absolute path of each member checkout, one for each line; written by provisioning, read by the launcher.
- **Validation record**: a file beside HOST_ENV that says whether the last validation passed and for which lock; written by provisioning, read by the retirement.
- **Launcher**: the first `uv` on PATH; reads the member list.
- **Lock job**: the scheduled operation on rack that writes and publishes the lock.

## Success Criteria *(mandatory)*

### Measurable Outcomes

On bahamut and on rack, with HOST_ENV provisioned from its definition and lock:

- **SC-001**: In the checkout of each host project without a stated cause, `uv run python -c 'import sys; print(sys.prefix)'` prints the path of HOST_ENV.
- **SC-002**: In the same checkout, the project's package, where the project is one, is imported from a file inside that checkout.
- **SC-003**: No such checkout has a `.venv`, before and after those commands.
- **SC-004**: No tool that `uv tool list` prints is a project of this account.
- **SC-005**: `uv sync` in the checkout of any host project exits non-zero or changes nothing: the package list of HOST_ENV is the same before and after.
- **SC-006**: For each project of this account, in every repository, each pin (direct references included) has its reason at the pin, and each exact version, upper bound, commit `rev` and cooldown also has there the condition that removes it.
- **SC-007**: A job that runs no Sage starts while the Sage container is stopped.
- **SC-008**: Each project resolves and runs alone from its own `pyproject.toml`: in a clone on the same machine, plain `uv run` imports the clone's code from the clone's own environment, and the project's CI passes on a host with no HOST_ENV.
- **SC-009**: Projects that import Sage run from `/sage/.venv`. A project outside both environments states the cause in its `pyproject.toml`.
- **SC-010**: One upgrade of the definition's lock moves every member, and a conflict between two members is reported by that operation.
- **SC-011**: After `just install`, one run of `scripts/production-sync`, and one start of each timer, hook and user service that runs a host project, each of them has worked, SC-003 and SC-004 still hold, and the package list of HOST_ENV is unchanged.
- **SC-012**: After a member's requirement changed and the lock job ran, both hosts pass a locked install of the same published lock, and the production checkout of this repository is clean on both.
- **SC-013**: After the retirement with an old environment in use, a user service that ran from a member's `.venv` runs from HOST_ENV, a job that was running during the retirement ends without an import error, and the selected commands resolve to the validated installation.

## Assumptions

- The Dropbox daemon does not keep `~/Dropbox/repos` the same on bahamut and on rack. Measured on 2027-01-01: 1,509 tracked files of the members' repositories were absent on rack ([research.md](research.md), R23). Rack therefore reads the members from their published branches: `scripts/production-python --sources` brings the clones to them, and `scripts/production-sync` runs it at each pass. On bahamut the same command brings a member's checkout forward to its published branch with a fast-forward, and `scripts/production-sync` itself updates this repository and openmath-status. A checkout on another branch, with commits of its own beside new ones, or with local changes in the way stays as it is and is named on standard error; it follows after its owner has settled that (R24). The checkout of coordinator exists on rack only, and coordinator is no member (R18).
- HOST_ENV runs on CPython 3.14, the version on which the members were measured to lock together.
- A member's tests run in its checkout against HOST_ENV, so the definition includes each dependency group and each extra of each member. A member whose groups cannot join (agent-memory holds `pytest<9` with a stated reason) stays outside until its pin is removed.
- A project is developed in a clone, where uv's default applies; the member checkout is the production copy. (`docs/operating-constraints.md`, Environments and disk use.)
- Directly remove validated, reproducible environments once their users have moved. Follow [Recoverable deletion](../../docs/operating-constraints.md#recoverable-deletion) for other files.
- The work units of the other repositories (FR-023 to FR-025) are filed as issues in the owning repositories; dzackgarza/ai#234 lists them. An archived repository (sage-categories, project-management) takes no change.
- The spike launcher did not read `--project`; FR-008 requires it. The other launcher behavior of this specification was measured in the spike on 2026-12-31 (evidence/launcher-spike-results.json of run 5046e4c2).
