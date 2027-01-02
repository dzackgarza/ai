# Implementation Plan: One shared Python environment for the host projects

**Branch**: `main` (the workflow commits to the main branch) | **Date**: 2026-12-31 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/052-shared-python-environment/spec.md`

## Summary

The projects of this account that run on the host and import no Sage get one environment, HOST_ENV, at `~/.local/share/production-python/venv` on bahamut and on rack. `production-python/` in this repository defines it: a generated `pyproject.toml` that names each member checkout as a path source (editable for a member that is a package, `package = false` for a virtual member), and one `uv.lock` at the newest versions. A short launcher is the first `uv` on PATH. In the checkout of a selected member it makes `uv` use HOST_ENV and refuses `uv sync` and `uv venv`; everywhere else it starts the real uv unchanged. One job on rack upgrades the lock, validates it and publishes it. Each host installs the published lock. A pin needs its reason at the pin, and a check prints the pins that have none.

This plan is version 1 of the specification. Every member is installed into HOST_ENV. Six members inside this repository are selected, which means that the launcher serves their checkouts and their own `.venv` goes to the trash. The other members are selected in version 2 (dzackgarza/ai#234), because recipes, hooks and services of their repositories still need the project's own `.venv` ([research.md](research.md), R14). So no caller breaks when the launcher arrives.

Decisions and measurements: [research.md](research.md). Files and states: [data-model.md](data-model.md). Interfaces: [contracts/](contracts/). Steps a person runs to see the result: [quickstart.md](quickstart.md).

## Technical Context

**Language/Version**: POSIX `sh` (launcher), `bash` (provisioning, retirement, lock job, beside `scripts/production-sync`), Python 3.14 with the standard library only (generator, pin check)

**Primary Dependencies**: uv, just, jq, trash-cli, systemd user units, git

**Storage**: files; see [data-model.md](data-model.md)

**Testing**: `scripts/tests/test_production_python.py`, started by the recipe `test-production-python`: `ai-test-focus --runner pytest --file scripts/tests/test_production_python.py`, with the test interpreter of the repository root that `_prepare-test` builds. Each case builds throwaway projects with no third-party requirement in a temporary home directory and runs the real uv with `UV_OFFLINE=1`. No case replaces a program ([research.md](research.md), "No program is replaced"): the repositories are real Git repositories in that home directory, a case writes the name of this host or of another one into `lock-host`, and the request for the lock job is a file that a case reads. The cases that run `scripts/production-sync` reach no systemd user manager. One case needs a real systemd user manager, which the hosted runner lacks: it stands alone in `scripts/tests/test_production_python_service.py`, and `rack_test_modules` in `justfile` names that module, so `just test-rack` runs it and the hosted run leaves it out.

**Target Platform**: bahamut (Arch Linux) and rack (Ubuntu), user `dzack`

**Project Type**: host tooling of this repository

**Performance Goals**: Not stated by the request

**Constraints**: Not stated by the request

**Scale/Scope**: 24 members installed (26 until coordinator and zotero-library/lib/book_finder left the list; [research.md](research.md), R18 and R24), 6 selected, two hosts

## Constitution Check

| Rule | Result |
| --- | --- |
| Work follows the shared workflow (`owner-sdd`, unit dzackgarza/ai#232) | Holds: run 5046e4c2 |
| No local workflow, no duplicate of a global skill | Holds: the feature adds scripts and recipes, and changes no workflow |
| Order of development: behaviour first; no timing limit, retry or hardening that nobody observed | Holds: the plan has none. The one interval, the daily timer of the lock job, is a labelled default |
| Feedback cadence: no build or installation in a focused loop or a hook | Holds: the tests use throwaway local projects offline. A host is provisioned after a milestone's push, by hand |
| Versions and milestones: version 1 proves the core; an item that does not fit moves to a later version with its assignment recorded | Holds: see Versions |
| Complete planning in every repository that the work needs | Holds: the units of this plan need no other repository |

Checked again after the design: no change.

## Versions

| Version | Work unit | Content |
| --- | --- | --- |
| 1 | dzackgarza/ai#232, this plan | User Stories 1 to 5; FR-001 to FR-020, FR-022, FR-027; the success criteria for the selected members and for this repository |
| 2 | dzackgarza/ai#234 | User Story 6; FR-021, FR-023 to FR-025; the success criteria for every member and every repository. It selects `ai/opencode` and the seventeen member checkouts of other repositories (nineteen until coordinator and zotero-library/lib/book_finder left the list), adds agent-memory and zotero-local-write-api, and holds the list of the work units in the other repositories |

Version 2 is planned in its own run of dzackgarza/ai#234, after version 1 has proved the launcher, the provisioning, the retirement and the lock job on the six selected members. A consumer of the core changes only when the core's contracts are proved (constitution defaults, Complete planning). FR-026 keeps the report of dzackgarza/ai#232 from claiming version 2.

## Project Structure

### Documentation (this feature)

```text
specs/052-shared-python-environment/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── launcher.md
│   ├── recipes.md
│   └── pin-comment.md
└── checklists/requirements.md
```

### Source Code (repository root)

```text
production-python/
├── members                         # one member for each line
├── repositories                    # the published branch of each member's repository
├── lock-host                       # the host name of the machine of the lock job
├── pyproject.toml                  # generated
├── uv.lock                         # written by the lock job
└── uv-launcher                     # installed as ~/.local/bin/uv
scripts/
├── production_python_definition.py # generator
├── production-python               # provisioning and validation
├── production-python-retire        # retirement
├── production-python-lock          # lock job (rack)
├── pin_check.py                    # pin check
├── production-sync                 # changed
└── tests/
    ├── test_production_python.py
    ├── test_production_python_service.py  # the retirement with a real user service
    └── test_production_sync.py     # changed with production-sync
dotfiles/systemd/
├── production-python-lock.service
├── production-python-lock.timer
└── production-python-lock.path     # starts the lock job when production-sync asks for it
docs/operating-constraints.md       # names the shared host environment
.github/workflows/tests.yml         # one claim with the two smallest launcher cases
home-justfile                       # recipes production-python, production-python-retire, production-python-lock, pin-check
justfile                            # install, test-production-python, call sites
```

**Structure Decision**: the feature is host tooling of this repository. It follows the layout that `scripts/production-sync`, `dotfiles/systemd` and `home-justfile` already have.

## Design notes that the contracts do not hold

- **Members file at unit U01.** `ai/scripts`, `ai/spec-kit/structured`, `ai/spec-kit/workflows`, `ai/opencode/scripts/skill`, `ai/opencode/skills/git-guidelines/scripts/extract_unresolved_issues`, `ai/spec-kit/extensions/mathematical-research` are selected: one line `PATH` each. `ai/opencode` has the line `ai/opencode after dzackgarza/dotfiles#14`. Each member of another repository has the line `PATH after dzackgarza/ai#234`.
- **Generator.** `scripts/production_python_definition.py` reads `production-python/members` and each member's `pyproject.toml`, and prints the definition ([research.md](research.md), R1): an editable path source for a member that is a package, a `package = false` path source for a virtual member. Each path lies under `~/.local/share/production-python/sources`, which `scripts/production-python --sources` writes: links to `~/Dropbox/repos` on bahamut, and on rack clones of the published branches that `production-python/repositories` names (R23). It fails with `MEMBER: no pyproject.toml` when a checkout is absent. Output for the same input is byte-identical.
- **First lock.** Unit U01 makes the first lock with the generator and `uv lock`, the two commands of the lock job. From unit U07 the lock job is the only writer (FR-017).
- **Linked commands.** Provisioning reads the `[project.scripts]` table of each selected member and links `HOST_ENV/bin/NAME` to `~/.local/bin/NAME`. The old `uv tool` installations placed links of the same names there, so a link replaces a link. The uv tool of a member that is not selected stays, and so does its `uv tool install` line: `_install-specify-cli` (`justfile` 844) and `sync_engine` (`scripts/production-sync` 46) are unchanged in version 1.
- **Lines of this repository that change, unit U05.** `justfile` 840 and 848 and `sync_structured` in `scripts/production-sync` (line 64) run their `uv tool install` of skill-cli and of speckit-structured only on a machine without a member list ([research.md](research.md), R17). `scripts/tests/test_production_sync.py` asserts that installation today (lines 129 to 147) in a home without a member list; those cases stay, and U05 adds the cases with a member list.
- **Lines of this repository that change (FR-016), unit U06.** `justfile` 689, 1323, 1358, 1360 and 1366: `uv run --project "{{ opencode_dir }}" python` in place of `opencode/.venv/bin/python`; line 689 is in the push hook and adds `--no-sync`, because a hook installs nothing. `justfile` 961: `--python "$(uv run --no-sync --project "{{ opencode_dir }}" python -c 'import sys; print(sys.executable)')"`, which gives `ai-test-focus` the path of an interpreter. Both forms use `opencode/.venv` today and HOST_ENV once `ai/opencode` is selected (measured on 2026-12-31 in the checkout: the first prints the configuration check as before, the second prints `opencode/.venv/bin/python3`). `FREE_VISION_MODELS.md` 50 gets the same command. The example recipes of `opencode/skills/code-patterns/python/references/python-patterns.md` (519, 544) get one comment line: `uv sync` is for a clone and for CI. `docs/operating-constraints.md`: the paragraph of FR-022.
- **Lines that stay, each for the cause that FR-016 names.** `justfile` 1124–1125 (`_prepare-test`: the test environment of this repository, which CI builds too; the repository root is no project). `scripts/setup-openmath-os`, `scripts/units-setup.sh`, `.github/` and `scripts/openmath_units.py` 126 (setup of CI and of other hosts; the text of line 126 starts with `cd ~/repo`, a directory that exists on neither bahamut nor rack). `hooks/command-limit.sh` 21–22 (a list of command names; it runs none). `uv tool install` of a third-party tool.
- **Pins of this repository (FR-019), unit U10.** `scripts/pyproject.toml` 15 (direct reference to usage-limits), `spec-kit/extensions/mathematical-research/pyproject.toml` 6 and its tracked copy `.specify/extensions/mathematical-research/pyproject.toml` 6 (`jsonschema<5`, `PyYAML<7`), `spec-kit/workflows/pyproject.toml` 8 and 9 (`rev` of itree and of specify-cli). For each, U10 reads the commit that introduced it, runs the member's tests without it, and removes it or writes its entry in `[tool.pins]` ([contracts/pin-comment.md](contracts/pin-comment.md)). `graphql-core==3.2.6` in the test recipes of `justfile` (seven lines at 7f1338c3) is removed where the tests pass without it. A pin that must stay is named once, in a variable of the `justfile`, and the `doc` attribute of `_prepare-test` states its reason and the condition that removes it, because the commit hook refuses a comment there too (R19). These lines install a test requirement of this repository and are no `pyproject.toml`, so the pin check does not read them. `opencode/pyproject.toml` 23 is a path source and no pin.

## Milestones

Hours are continuous work. The acceptance of each milestone is the recipe `test-production-python`, which grows with each unit. A host is provisioned by hand after the push of its milestone; these steps are in the `Inspect:` line.

## Milestone v1.1: a selected checkout on bahamut runs from HOST_ENV

Deliverable: on bahamut, `uv run` in `~/ai/scripts` starts HOST_ENV's interpreter with the checkout's code and creates no `.venv`; `uv sync` there is refused; a clone, a member that is not selected and a project that is no member behave as uv documents.
Inspect: on bahamut after the push: `just install`, `just -g production-python`, then [quickstart.md](quickstart.md) steps 1 to 6.
Acceptance: `just test-production-python`

| Unit | Content | Requirements | Needs | Budget |
| --- | --- | --- | --- | --- |
| U01 | `production-python/members`, the generator, the generated definition and the first lock; cases: generated text for two throwaway members with two dependency groups, an extra and a Git source between them; a line with `after`; an absent member | FR-001, FR-002, FR-003 | uv (present) | Budget: 3h |
| U02 | `production-python/uv-launcher` and its installation by `just install` (moves the real uv to `~/.local/libexec/uv`, corrects the receipt with jq, links `uvx`, runs `uv self update`); cases: each line and each table row of [contracts/launcher.md](contracts/launcher.md), with `--directory`, `--project` before and after the command and after a value option, a subdirectory, a link to the checkout, no member list; one claim in `.github/workflows/tests.yml` with the two smallest cases (a selected checkout runs from HOST_ENV; `uv sync` is refused there), by the rule of `README.md` line 57 | FR-007 to FR-012, FR-027 | U01 (a definition to install from in the cases) | Budget: 4h |
| U03 | `scripts/production-python`, the recipe `production-python` in `home-justfile`; cases: the member list holds the selected members only, links, validation failure lines, a selected member that the lock lacks, a virtual member, record and member list only after a pass, absent checkout, lock behind the definition | FR-004, FR-005 | U01 (the generator, the test recipe) | Budget: 4h |

## Milestone v1.2: this repository's production use runs from HOST_ENV, and the environments that it replaces are in the trash on bahamut

Deliverable: `just install`, `scripts/production-sync` and each recipe of this repository start the selected members from HOST_ENV; `uv tool list` names neither skill-cli nor speckit-structured; no selected checkout has a `.venv`.
Inspect: on bahamut after the push: `just install`, `just -g production-python-retire`, one run of `scripts/production-sync`, then [quickstart.md](quickstart.md) steps 7 and 8, and SC-011 for this repository.
Acceptance: `just test-production-python`

| Unit | Content | Requirements | Needs | Budget |
| --- | --- | --- | --- | --- |
| U04 | `scripts/production-python-retire` and its recipe; cases: no matching validation record (nothing moves), the tool of a selected member, of a member that is not selected and of a third party, a selected member's `.venv`, a process that uses an environment; in `test_production_python_service.py`, a real user service that uses one ([research.md](research.md), R4 and R5) | FR-013, FR-014 | U03 (the member list and the validation record) | Budget: 4h |
| U05 | on a provisioned machine `just install` and `scripts/production-sync` install no selected member's project with `uv tool`, and `scripts/production-sync` provisions when the hash differs from the validation record; on a machine without a member list both act as today; cases for each of the four | FR-015 | U03 (provisioning links skill-cli and speckit from HOST_ENV) | Budget: 3h |
| U06 | the lines of this repository that change, and the paragraph in `docs/operating-constraints.md` (Design notes) | FR-016, FR-022 | uv (present) | Budget: 3h |

## Milestone v1.3: one published lock at the newest versions, installed on both hosts

Deliverable: the lock job on rack publishes an upgraded lock after a validation that passed; bahamut and rack install the same lock; rack has the launcher and HOST_ENV.
Inspect: on rack after the push: `just install`, `just -g production-python` (it clones the members' repositories first, and names one that it cannot fetch; [research.md](research.md), R23), `just -g production-python-retire`, then [quickstart.md](quickstart.md) step 9 on both hosts, and SC-012.
Acceptance: `just test-production-python`

| Unit | Content | Requirements | Needs | Budget |
| --- | --- | --- | --- | --- |
| U07 | `scripts/production-python-lock`, its recipe, `production-python-lock.service` and `.timer`, the start from `scripts/production-sync` on rack; cases against a local bare repository: an upgrade is published, a conflict and a failed validation leave the published lock and end non-zero, no change publishes nothing | FR-017, FR-018 | U03 (validation), U05 (the changed `production-sync`) | Budget: 4h |
| U08 | on rack the private recipe `_install-production-python-host` of `just install` writes `~/.config/environment.d/10-local-bin.conf`, and the recipe `install` itself links the units of the lock job and enables its timer and its path unit; cases: the file's content on the lock host, and no file on another host | FR-006, FR-007 (rack) | U07 (the unit files) | Budget: 2h |

## Milestone v1.4: each pin of this repository states its reason

Deliverable: `just -g pin-check ~/ai` prints nothing, and prints one line for each pin without its reason in any other repository.
Inspect: [quickstart.md](quickstart.md) step 10; `just -g pin-check ~/Dropbox/repos/itree` prints the pins of dzackgarza/itree#89.
Acceptance: `just test-production-python`

| Unit | Content | Requirements | Needs | Budget |
| --- | --- | --- | --- | --- |
| U09 | `scripts/pin_check.py` and the recipe `pin-check`; cases: each kind of pin of [contracts/pin-comment.md](contracts/pin-comment.md) with and without its entry in `[tool.pins]`, a direct reference, a lower bound, a path source, an entry without a pin, the generated definition | FR-020 | U01 (the test recipe and file) | Budget: 3h |
| U10 | the pins of this repository (Design notes) | FR-019 | U09 | Budget: 3h |

## Execution order

U01 → U02 → U03 → U04 → U05 → U06 → U07 → U08 → U09 → U10. The correction of U07 that R20 of research.md decides is a task that the convergence of the run appends. Each unit names what it needs in its row, and each need is an earlier unit or a tool that is installed today. U06 needs no other unit and can run first when its author is free.

Nothing that runs today breaks at any step:

- When the launcher arrives (U02, U03), it serves six checkouts inside this repository. No recipe, hook, timer or service runs `uv sync` or `uv venv` in them, and none names their `.venv` ([research.md](research.md), R14).
- The retirement of milestone v1.2 moves the `.venv` of those six, where one exists, and the uv tools skill-cli and speckit-structured, after U05 has stopped their reinstallation and provisioning has linked their commands from HOST_ENV. `opencode/.venv` stays, because `ai/opencode` is not selected.
- `scripts/production-sync` provisions only a machine that was provisioned by hand, so rack changes first at the inspection of milestone v1.3.
- The uv tools and the `.venv` of every other member stay until version 2.
- A machine without a member list keeps installing skill-cli and speckit-structured as today ([research.md](research.md), R17), so the commands of rack stay current until its first provisioning.

## Complexity Tracking

No violation of the constitution.
