# One shared Python environment for the host projects [dzackgarza/ai#232](https://github.com/dzackgarza/ai/issues/232)
<!-- GENERATED FROM plan.json — DO NOT EDIT -->

- **Feature:** `052-shared-python-environment`
- **Workflow:** `owner-sdd`

<!-- itree-task-document:v1:start -->
## Milestone v1.1: A selected checkout on bahamut runs from HOST_ENV
Deliverable: On bahamut, uv run in ~/ai/scripts starts the interpreter of HOST_ENV with the code of the checkout and creates no .venv; uv sync there is refused; a clone, a member that is not selected and a project that is no member behave as uv documents.
Inspect: On bahamut after the push: just install, just -g production-python, then steps 1 to 6 of specs/052-shared-python-environment/quickstart.md.
Acceptance: just test-production-python

### Unit U01: T001
Paths: production-python/members, production-python/pyproject.toml, production-python/uv.lock, scripts/production_python_definition.py, scripts/tests/test_production_python.py, justfile, specs/052-shared-python-environment/tasks.md
Budget: 3h
Agent: standard
- [x] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001", "FR-002", "FR-003"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Write `production-python/members` (26 lines; plan.md, Design notes, \"Members file at unit U01\"; the list of FR-002; format in data-model.md), the generator `scripts/production_python_definition.py` (research.md R1 and R7; Python standard library only; an editable path source for a member that is a package and a `package = false` path source for a virtual member; prints the definition; `MEMBER: no pyproject.toml` and a non-zero status for an absent checkout; byte-identical output for the same input), the generated `production-python/pyproject.toml` and the first `production-python/uv.lock` made with `uv lock`. Add the recipe `test-production-python case=\"\"` to `justfile`, modelled on `test-file`: `ai-test-focus --runner pytest --file scripts/tests/test_production_python.py`, with `--case` when a case is given. Write the class `TestDefinition`: the generated text for two throwaway members that have two dependency groups, an extra and a Git source between them; a virtual member (no `[build-system]` table) and one that sets `tool.uv.package = false`; a line with `after`; a comment line; an absent member. The cases are `unittest.TestCase` classes in `scripts/tests/test_production_python.py`, so the hosted run and `just test-production-python` both run them. Each case makes a temporary home directory under `~/.cache` (the machine's `/tmp` is a 256 MB tmpfs), builds throwaway member projects there with the build backend `uv_build` and no third-party requirement, and runs the real uv with `--offline`."
    acceptance = "```console\n$ just test-production-python TestDefinition\n$ python3 scripts/production_python_definition.py | diff - production-python/pyproject.toml\n$ cd production-python && uv lock --check\n```"

### Unit U02: T002
Paths: production-python/uv-launcher, justfile, scripts/tests/test_production_python.py, .github/workflows/tests.yml, specs/052-shared-python-environment/tasks.md
Budget: 4h
Agent: standard
- [x] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-007", "FR-008", "FR-009", "FR-010", "FR-011", "FR-012", "FR-027"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Write the POSIX `sh` launcher `production-python/uv-launcher` exactly as contracts/launcher.md states it, and its installation by the private recipe `_install-uv-launcher`, which `just install` runs (research.md R2 and R12): move the real `uv` and `uvx` to `~/.local/libexec/uv` once, set the install prefix in `~/.config/uv/uv-receipt.json` with jq, link `~/.local/bin/uvx` to the real `uvx`, write the list of options that take a value from `uv --help` and `uv run --help`, install the launcher as `~/.local/bin/uv`. A second run changes nothing. `just install` runs `uv self update` after the recipe and then the private recipe `_uv-launcher-options`, which writes the list of options again. Write the class `TestLauncher`: one case for each numbered line and each table row of contracts/launcher.md, with `--directory`, with `--project` before the command, after the command and after an option that takes a value, from a subdirectory, through a symbolic link to the checkout, with no member list, in a clone, in a project that is no member; in the checkout of a virtual member; and the recipe `_install-uv-launcher` in a temporary home. Add one claim to the matrix of `.github/workflows/tests.yml`, \"the uv launcher serves a selected checkout from the shared environment and no other\", with the two smallest cases: a selected checkout runs from HOST_ENV, and `uv sync` is refused there (`README.md` line 57). The scenarios of User Story 2 in spec.md give the expected outputs. The cases are `unittest.TestCase` classes in `scripts/tests/test_production_python.py`, so the hosted run and `just test-production-python` both run them. Each case makes a temporary home directory under `~/.cache` (the machine's `/tmp` is a 256 MB tmpfs), builds throwaway member projects there with the build backend `uv_build` and no third-party requirement, and runs the real uv with `--offline`."
    acceptance = "```console\n$ just test-production-python TestLauncher\n```"

### Unit U03: T003
Paths: scripts/production-python, home-justfile, scripts/tests/test_production_python.py, specs/052-shared-python-environment/tasks.md
Budget: 4h
Agent: standard
- [x] T003 id = "T003"
    order = 2
    prerequisites = ["T001"]
    requirements = ["FR-004", "FR-005"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Write `scripts/production-python` (bash) and the recipe `production-python` in `home-justfile`, as contracts/recipes.md and data-model.md state: `uv sync --locked` of the definition into HOST_ENV with CPython 3.14; validation (each command of a selected member as `HOST_ENV/bin/NAME --help`, an import of each module that the installed distribution of a package member names, as contracts/recipes.md lists them, a selected member that the definition lacks, a regular file in the place of a link); after a pass the member list, the links into `~/.local/bin`, the validation record and the summary line. After a failure the member list, the links and the record are as before. Write the class `TestProvisioning`: the summary line and status 0; the member list holds the selected members only; the links; each failure line; a selected member that the lock lacks; a virtual member (its requirement is installed, the member is not, and no import is tried); an absent checkout; a lock behind the definition; a second run changes no package. The scenarios of User Story 1 in spec.md give the expected outputs. The cases are `unittest.TestCase` classes in `scripts/tests/test_production_python.py`, so the hosted run and `just test-production-python` both run them. Each case makes a temporary home directory under `~/.cache` (the machine's `/tmp` is a 256 MB tmpfs), builds throwaway member projects there with the build backend `uv_build` and no third-party requirement, and runs the real uv with `--offline`."
    acceptance = "```console\n$ just test-production-python TestProvisioning\n```"

## Milestone v1.2: The production use of this repository runs from HOST_ENV, and the environments that it replaces are in the trash on bahamut
Deliverable: just install, scripts/production-sync and each recipe of this repository start the selected members from HOST_ENV; uv tool list names neither skill-cli nor speckit-structured; no selected checkout has a .venv.
Inspect: On bahamut after the push: just install, just -g production-python-retire, one run of scripts/production-sync, then steps 7 and 8 of specs/052-shared-python-environment/quickstart.md, and SC-011 for this repository.
Acceptance: just test-production-python

### Unit U04: T004
Paths: scripts/production-python-retire, home-justfile, scripts/tests/test_production_python.py, scripts/tests/test_production_python_service.py, justfile, specs/052-shared-python-environment/tasks.md
Budget: 4h
Agent: standard
- [x] T004 id = "T004"
    order = 3
    prerequisites = ["T003"]
    requirements = ["FR-013", "FR-014"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Write `scripts/production-python-retire` (bash) and the recipe `production-python-retire` in `home-justfile`, as contracts/recipes.md states and research.md R4 and R5 decide: act only when the validation record equals the present hash of data-model.md; move with `trash` the uv tool installation of each selected member's project (found by the tool's receipt) and the `.venv` of each selected member's checkout; print `retired: PATH`; stop a systemd user service that uses an environment, move it and start the service; treat a process in the unit that the recipe itself runs in as any other process; leave an environment that another process uses, print `in use, retry later: PATH (PID)` and end non-zero after the others. Write the class `TestRetirement`: no matching record (nothing moves); the tool of a selected member, of a member that is not selected and of a third party; the `.venv` of a selected member; a process that uses an environment; a second run prints nothing. Write `scripts/tests/test_production_python_service.py` with the class `TestRetirementService`, which uses the real systemd user manager: it writes a unit `production-python-test-ID.service` into `$XDG_RUNTIME_DIR/systemd/user` whose command runs the interpreter of a throwaway `.venv` when that exists and the interpreter of the throwaway HOST_ENV otherwise, starts it, runs the retirement, and asserts that the `.venv` is in the trash, that the unit is active with a new main process, and that this process runs the interpreter of HOST_ENV; it stops the unit and removes the file at the end. Add the module to `rack_test_modules` in `justfile`, because the hosted runner has no user manager. The scenarios of User Story 3 in spec.md give the expected outputs. The cases are `unittest.TestCase` classes in `scripts/tests/test_production_python.py`, so the hosted run and `just test-production-python` both run them. Each case makes a temporary home directory under `~/.cache` (the machine's `/tmp` is a 256 MB tmpfs), builds throwaway member projects there with the build backend `uv_build` and no third-party requirement, and runs the real uv with `--offline`."
    acceptance = "```console\n$ just test-production-python TestRetirement\n$ just test-file scripts/tests/test_production_python_service.py\n```"

### Unit U05: T005
Paths: justfile, scripts/production-sync, scripts/tests/test_production_sync.py, scripts/tests/test_production_python.py, specs/052-shared-python-environment/tasks.md
Budget: 3h
Agent: standard
- [x] T005 id = "T005"
    order = 4
    prerequisites = ["T003"]
    requirements = ["FR-015"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "On a provisioned machine (one that has the member list `~/.local/share/production-python/members`), the recipes of `justfile` that hold lines 840 and 848 at 7f1338c3 (`uv tool install` of skill-cli and of speckit-structured) and `sync_structured` in `scripts/production-sync` (line 64) install nothing, and `scripts/production-sync` runs `scripts/production-python` after its fast-forward of this repository when the hash of data-model.md differs from the validation record. On a machine without a member list all three act as today, and `scripts/production-sync` starts no provisioning (research.md R17, contracts/recipes.md). `_install-specify-cli` and `sync_engine` are unchanged. The present cases of `scripts/tests/test_production_sync.py` run in a home without a member list and stay. Write the class `TestInstallAndSync`, with a stub `uv` on PATH that records its arguments where the case must not install: with a member list neither recipe and not `production-sync` calls `uv tool install`; without one each calls it as today; provisioning starts when the hash differs, does not start when it is equal, and does not start without a member list; the lock file is unchanged after each. The cases are `unittest.TestCase` classes in `scripts/tests/test_production_python.py`, so the hosted run and `just test-production-python` both run them. Each case makes a temporary home directory under `~/.cache` (the machine's `/tmp` is a 256 MB tmpfs), builds throwaway member projects there with the build backend `uv_build` and no third-party requirement, and runs the real uv with `--offline`."
    acceptance = "```console\n$ just test-production-python TestInstallAndSync\n$ just test-file scripts/tests/test_production_sync.py\n```"

### Unit U06: T006
Paths: justfile, FREE_VISION_MODELS.md, opencode/skills/code-patterns/python/references/python-patterns.md, docs/operating-constraints.md, specs/052-shared-python-environment/tasks.md
Budget: 3h
Agent: standard
- [x] T006 id = "T006"
    order = 5
    prerequisites = []
    requirements = ["FR-016", "FR-022"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Change the lines that plan.md lists under \"Lines of this repository that change (FR-016), unit U06\": `justfile` 689 (in `test-push`, with `--no-sync`, because a hook installs nothing), 1323, 1358, 1360 and 1366 use `uv run --project \"{{ opencode_dir }}\" python`; `justfile` 961 passes `--python \"$(uv run --no-sync --project \"{{ opencode_dir }}\" python -c 'import sys; print(sys.executable)')\"`; `FREE_VISION_MODELS.md` 50 gets the same command; the two example recipes of `opencode/skills/code-patterns/python/references/python-patterns.md` (519, 544) get one comment line that `uv sync` is for a clone and for CI. Add to `docs/operating-constraints.md`, in the section that holds the rule of FR-022, one paragraph that names the shared host environment: its path `~/.local/share/production-python/venv`, its definition `production-python/`, its owner (the lock job on rack, this repository) and how a project selects it (the launcher in a selected member's checkout; `uv sync` and `uv venv` are refused there). The lines that plan.md lists under \"Lines that stay\" are unchanged."
    acceptance = "```console\n$ test -z \"$(git grep -n -F -e 'opencode_dir }}/.venv/bin/python' -e 'uv run --python .venv/bin/python' -- justfile)\"\n$ uv run --no-sync --project opencode python -B opencode/scripts/build_config.py --check\n...\n$ just test-publication-config-boundary\n...\n$ grep -c -F '.local/share/production-python/venv' docs/operating-constraints.md\n<n>\n```"

## Milestone v1.3: One published lock at the newest versions, installed on both hosts
Deliverable: The lock job on rack publishes an upgraded lock after a validation that passed; bahamut and rack install the same lock; rack has the launcher and HOST_ENV.
Inspect: On rack after the push: just install, just -g production-python (it names a member checkout that Dropbox has not delivered there and changes nothing until each is present; research.md, R11), just -g production-python-retire, then step 9 of specs/052-shared-python-environment/quickstart.md on both hosts, and SC-012.
Acceptance: just test-production-python

### Unit U07: T007
Paths: scripts/production-python-lock, home-justfile, dotfiles/systemd/production-python-lock.service, dotfiles/systemd/production-python-lock.timer, scripts/production-sync, scripts/tests/test_production_sync.py, scripts/tests/test_production_python.py, specs/052-shared-python-environment/tasks.md
Budget: 4h
Agent: standard
- [x] T007 id = "T007"
    order = 6
    prerequisites = ["T003", "T005"]
    requirements = ["FR-017", "FR-018"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Write `scripts/production-python-lock` (bash), the recipe `production-python-lock` in `home-justfile`, and `dotfiles/systemd/production-python-lock.service` and `.timer` (daily, a labelled default), as contracts/recipes.md states and research.md R3 decides: in the lock clone `~/.local/share/production-python/lock-clone` at `origin/main`, regenerate the definition, `uv lock --upgrade`, build the candidate environment `venv.next`, validate it as provisioning does, commit and push the two files, and end with `production-python-lock: published COMMIT` or `production-python-lock: no change`; on a conflict, a failed validation or a refused push restore the two files and end non-zero; move the candidate environment to the trash at the end. On rack `scripts/production-sync` starts `production-python-lock.service` when the generator's output differs from the published definition or `uv lock --check` fails, and prints the generator's line and starts nothing when the generator fails. Write the class `TestLockJob` against a local bare repository: an upgrade is published; a conflict between two members and a failed validation leave the published lock and end non-zero; no change publishes nothing; the start from `production-sync` in the three states. The scenarios of User Story 4 in spec.md give the expected outputs. The cases are `unittest.TestCase` classes in `scripts/tests/test_production_python.py`, so the hosted run and `just test-production-python` both run them. Each case makes a temporary home directory under `~/.cache` (the machine's `/tmp` is a 256 MB tmpfs), builds throwaway member projects there with the build backend `uv_build` and no third-party requirement, and runs the real uv with `--offline`."
    acceptance = "```console\n$ just test-production-python TestLockJob\n$ just test-file scripts/tests/test_production_sync.py\n```"

### Unit U08: T008
Paths: justfile, scripts/tests/test_production_python.py, specs/052-shared-python-environment/tasks.md
Budget: 2h
Agent: standard
- [x] T008 id = "T008"
    order = 7
    prerequisites = ["T007"]
    requirements = ["FR-006", "FR-007"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Write the private recipe `_install-production-python-host` in `justfile`, which `just install` runs. On rack (host name `racknerd-dd7c4e1`, as `justfile` 859 reads it) it writes `~/.config/environment.d/10-local-bin.conf` so that the systemd user manager finds `~/.local/bin` first (research.md R2), links `dotfiles/systemd/production-python-lock.service` and `.timer` with `systemctl --user link` and enables `production-python-lock.timer`, in the form that `justfile` 771 and 772 use for `production-sync.timer`. On another host it does nothing. Write the class `TestRackInstall`, with stubs `hostname` and `systemctl` on PATH that record their arguments, in a temporary home: on rack the content of the file and the recorded `link` and `enable --now` calls; on another host no file and no call."
    acceptance = "```console\n$ just test-production-python TestRackInstall\n```"

## Milestone v1.4: Each pin of this repository states its reason
Deliverable: just -g pin-check ~/ai prints nothing, and the check prints one line for each pin without its reason in any other repository.
Inspect: Step 10 of specs/052-shared-python-environment/quickstart.md; just -g pin-check ~/Dropbox/repos/itree prints the pins that dzackgarza/itree#89 lists.
Acceptance: just test-production-python

### Unit U09: T009
Paths: scripts/pin_check.py, home-justfile, scripts/tests/test_production_python.py, specs/052-shared-python-environment/tasks.md
Budget: 3h
Agent: standard
- [x] T009 id = "T009"
    order = 8
    prerequisites = ["T001"]
    requirements = ["FR-020"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Write `scripts/pin_check.py` (Python standard library only, started with `python3`; research.md R7) and the recipe `pin-check DIR` in `home-justfile`, as contracts/pin-comment.md and the row of contracts/recipes.md state: read each tracked `pyproject.toml` below DIR, print `FILE:LINE: KIND: PIN: no reason at the pin` or `...: no removal condition` for each pin that FR-019 does not allow, and end with status 1 when a line was printed. Write the class `TestPinCheck`: each kind of pin of contracts/pin-comment.md with and without its comment (exact version, upper bound, commit `rev`, release cooldown, direct reference at a branch and with no revision), a lower bound, and a path source, which is no pin."
    acceptance = "```console\n$ just test-production-python TestPinCheck\n```"

### Unit U10: T010
Paths: scripts/pyproject.toml, scripts/uv.lock, spec-kit/extensions/mathematical-research/pyproject.toml, spec-kit/extensions/mathematical-research/uv.lock, .specify/extensions/mathematical-research/pyproject.toml, .specify/extensions/mathematical-research/uv.lock, spec-kit/workflows/pyproject.toml, spec-kit/workflows/uv.lock, justfile, specs/052-shared-python-environment/tasks.md
Budget: 3h
Agent: standard
- [x] T010 id = "T010"
    order = 9
    prerequisites = ["T009"]
    requirements = ["FR-019"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "For each pin that plan.md lists under \"Pins of this repository (FR-019), unit U10\" (`scripts/pyproject.toml` 15; `spec-kit/extensions/mathematical-research/pyproject.toml` 6 and its tracked copy under `.specify/extensions`; `spec-kit/workflows/pyproject.toml` 8 and 9; `graphql-core==3.2.6` in `justfile` 950, 952, 965, 973, 1001, 1125 and 1136): read the commit that introduced it, run the tests of the project that holds it without the pin, then remove the pin where they pass, or write at the pin the comment of contracts/pin-comment.md with the reason that the run showed and, where the contract requires one, the condition that removes it. A removed pin changes the project's own lock file with `uv lock`. Name each pin, the command that was run without it and its result in the commit message."
    acceptance = "```console\n$ python3 scripts/pin_check.py .\n$ just test-production-python TestPinCheck\n```"

## Milestone v1.5: The lock job publishes under the Git guard of this repository
Deliverable: In a clone of this repository with its hooks, just -g production-python-lock ends with its line "production-python-lock: published COMMIT" or "production-python-lock: no change".
Inspect: On rack after the push and after just install there: just -g production-python-lock, then git log -1 on the main branch and systemctl --user list-timers production-python-lock.timer.
Acceptance: just test-production-python

### Unit U11: T011, T012
Paths: scripts/production-python-lock, scripts/tests/test_production_python.py, specs/052-shared-python-environment/data-model.md
Budget: 2h
Agent: standard
- [x] T011 id = "T011"
    order = 10
    prerequisites = ["T007"]
    requirements = ["FR-017", "FR-018"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Correct the lock job of T007 (research.md R20; convergence finding: the Git guard of this repository refuses the job's commit): `scripts/production-python-lock` makes its commit and its push with `SPECKIT_TRIVIAL=1`, the flag that `docs/operating-constraints.md` (Git delivery) names for a direct commit and push outside a workflow step. First give the class `TestLockJob` a hooks directory in the temporary home (`core.hooksPath`) whose `pre-commit` and `pre-push` end with status 1 unless `SPECKIT_TRIVIAL` is `1`, and see the case of a published lock fail; then correct the script. The cases are `unittest.TestCase` classes in `scripts/tests/test_production_python.py`."
    acceptance = "```console\n$ just test-production-python TestLockJob\n```"
- [x] T012 id = "T012"
    order = 11
    prerequisites = ["T001", "T009"]
    requirements = ["FR-001", "FR-020"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "In `specs/052-shared-python-environment/data-model.md`, the row Definition names the table `[tool.production-python]` with the keys `generated-by` and `generated-from`, which the generator writes in place of a comment (research.md R19) and by which the pin check knows the generated file (convergence finding: the row does not name it)."
    acceptance = "```console\n$ grep -c -F 'generated-by' specs/052-shared-python-environment/data-model.md\n<n>\n```"

## Milestone v1.6: One published lock holds in every checkout and on every host
Deliverable: After the lock job ran, just -g production-python passes on bahamut from ~/ai, and production-sync provisions from its release clone, both from the same published lock.
Inspect: On bahamut after the push: just -g production-python-lock, then just -g production-python, then journalctl --user -u production-sync.service for the next run.
Acceptance: just test-production-python

### Unit U12: T013
Paths: scripts/production-python, scripts/production-python-lock, scripts/production-sync, scripts/tests/test_production_python.py, specs/052-shared-python-environment/research.md, specs/052-shared-python-environment/data-model.md, specs/052-shared-python-environment/contracts/recipes.md
Budget: 3h
Agent: standard
- [x] T013 id = "T013"
    order = 12
    prerequisites = ["T003", "T007", "T011"]
    requirements = ["FR-004", "FR-006", "FR-015", "FR-017", "FR-018"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Make the published lock independent of the directory that holds the definition (convergence finding, measured on 2026-12-31: `ai/opencode` names the member `ai/scripts` by the relative path `../scripts`, uv writes that path into the lock relative to the lock's directory, and the lock that the job published from its clone as 9eef49a2 passes `uv lock --check` in the release clone of `production-sync` and fails it in `~/Dropbox/repos/ai/production-python`). Every uv command that reads or writes the lock runs in a copy of `pyproject.toml` and `uv.lock` beside the environment: `ENVIRONMENT.definition`, which is `~/.local/share/production-python/venv.definition` for HOST_ENV and `venv.next.definition` for the candidate, so that the relative paths in the lock are the same on every host and for every checkout. `scripts/production-python` copies the two files there before `uv sync --locked` and gets the option `--lock-check`, which copies and runs `uv lock --check` there; `scripts/production-python-lock` locks in the copy of the candidate and copies the result into its clone; `scripts/production-sync` asks `--lock-check`. First give the throwaway members of the cases a relative path source between two members and see `TestLockJob.test_no_change_publishes_nothing` fail, because the job publishes a lock that differs only in that path; then correct the scripts. Add a case in which a lock that the job published from its clone provisions from a checkout in another directory. Record the measurement and the decision in research.md and name the copy in data-model.md and contracts/recipes.md. The cases are `unittest.TestCase` classes in `scripts/tests/test_production_python.py`."
    acceptance = "```console\n$ just test-production-python TestLockJob\n$ just test-production-python TestProvisioning\n$ just test-production-python TestInstallAndSync\n```"

## Milestone v1.7: A failed validation is on record
Deliverable: After a provisioning whose validation failed, just -g production-python-retire ends with a non-zero status and moves nothing, also when the lock, the members file and the member projects are unchanged.
Inspect: Read the cases of TestRetirement and TestProvisioning; on a host, ls ~/.local/share/production-python after a provisioning that failed shows no file validated.
Acceptance: just test-production-python

### Unit U13: T014
Paths: scripts/production-python, scripts/tests/test_production_python.py, specs/052-shared-python-environment/contracts/recipes.md, specs/052-shared-python-environment/data-model.md, specs/052-shared-python-environment/spec.md
Budget: 2h
Agent: standard
- [x] T014 id = "T014"
    order = 13
    prerequisites = ["T003", "T004", "T013"]
    requirements = ["FR-005", "FR-008", "FR-013"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Record a failed validation (convergence finding: FR-005 asks for a record of whether the last validation passed, and User Story 3, scenario 2 asks the retirement to refuse after a failed validation; `scripts/production-python` left the record of the earlier pass in place, so with an unchanged lock, members file and member projects the retirement still acted after a failure). After a validation that failed, `scripts/production-python` removes the validation record and leaves the member list and the links as they were; the retirement then refuses, and `scripts/production-sync` provisions again at its next run until a validation passes. First add the case to `TestRetirement` (a command of a selected member fails after a pass, the provisioning fails, the retirement moves nothing) and see it fail; then correct the script and the cases that assert the record after a failure. Bring three sentences to the delivered behavior: contracts/recipes.md and data-model.md (the record after a failed validation; the state *failed*), and FR-008 in spec.md (with `--directory` and `--project` together the launcher reads the project from the directory, as contracts/launcher.md states since 546565c6). The cases are `unittest.TestCase` classes in `scripts/tests/test_production_python.py`."
    acceptance = "```console\n$ just test-production-python TestRetirement\n$ just test-production-python TestProvisioning\n$ just test-production-python TestInstallAndSync\n```"

## Milestone v1.8: The cases prove the scripts with the real programs
Deliverable: The cases of the shared environment replace only systemctl and lake, assert no error text of another program, and the scripts hold no try/except.
Inspect: Read scripts/tests/test_production_python.py for stand-in programs and for assertions on standard error.
Acceptance: just test-production-python

### Unit U14: T015
Paths: scripts/production-python, scripts/production-sync, justfile, production-python/lock-host, scripts/tests/test_production_python.py, specs/052-shared-python-environment/research.md, specs/052-shared-python-environment/data-model.md, specs/052-shared-python-environment/contracts/recipes.md
Budget: 3h
Agent: standard
- [x] T015 id = "T015"
    order = 14
    prerequisites = ["T005", "T008", "T014"]
    requirements = ["FR-005", "FR-015", "FR-017"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Bring the provisioning script and the cases of this feature to the test guidelines of this repository (`opencode/skills/test-guidelines/SKILL.md`; convergence finding). (1) `scripts/production-python` has no `try`/`except`: it imports each module of a package member in a process of its own and reads the exit status. (2) The host of the lock job is data: the file `production-python/lock-host` holds its name (`racknerd-dd7c4e1`); `scripts/production-sync` and the recipe `_install-production-python-host` compare `hostname` with it, so that the cases run under the real `hostname` and no stand-in. (3) The cases of the recipes `_install-skill-cli` and `_install-speckit-structured` run the real uv against a throwaway checkout that holds a copy of the `justfile`, in place of a program that records the arguments of `uv`. (4) No case asserts on the text of an error message of uv or of a script; the lines that a contract fixes (`failed: ...`, `retired: ...`, `in use, retry later: ...`, the refusal of the launcher, the last line of a recipe, `MEMBER: no pyproject.toml`) stay. `systemctl` and `lake` stay replaced on PATH in the cases that need them, as in `scripts/tests/test_production_sync.py`: a real `systemctl` would start or enable units of the user manager, and a real `lake` would build the workflow engine. Record this in research.md, and name `lock-host` in data-model.md and contracts/recipes.md."
    acceptance = "```console\n$ just test-production-python\n$ test -z \"$(grep -n -E '^[[:space:]]*(try|except)\\b' scripts/production-python scripts/production-python-retire scripts/production-python-lock scripts/pin_check.py scripts/production_python_definition.py)\"\n```"

## Milestone v1.9: The hosted run tests with the bound of the recipes
Deliverable: The hosted runner and the recipes of the justfile install graphql-core under the same bound.
Inspect: Read the step "Install the programs that the tests call" of a hosted run after the push: pip installs a graphql-core below 3.3.
Acceptance: just test-production-python

### Unit U15: T016
Paths: .github/actions/test-environment/action.yml
Budget: 1h
Agent: standard
- [x] T016 id = "T016"
    order = 15
    prerequisites = ["T010"]
    requirements = ["FR-019"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The setup of the hosted runner, `.github/actions/test-environment/action.yml`, installs `graphql-core==3.2.6` with pip, while the recipes of `justfile` use the bound `graphql-core>=3.2.6,<3.3` since T010 (convergence finding: the daily hosted run and the recipes test with different versions, 3.2.6 against 3.2.15 today). The action installs the same bound. The reason and the condition that removes the bound are in the `doc` attribute of `_prepare-test`."
    acceptance = "```console\n$ test -z \"$(grep -n -F 'graphql-core==' .github/actions/test-environment/action.yml justfile)\"\n$ grep -c -F 'graphql-core>=3.2.6,<3.3' .github/actions/test-environment/action.yml\n<n>\n```"

## Milestone v1.10: The cases replace no program
Deliverable: The cases of the shared environment run every program for real, and production-sync asks for the lock job through a file that a systemd path unit watches.
Inspect: Read scripts/tests/test_production_python.py for a program on PATH that a case wrote; on rack after just install: systemctl --user status production-python-lock.path.
Acceptance: just test-production-python

### Unit U16: T017
Paths: scripts/production-sync, justfile, dotfiles/systemd/production-python-lock.path, scripts/tests/test_production_python.py, specs/052-shared-python-environment/research.md, specs/052-shared-python-environment/data-model.md, specs/052-shared-python-environment/contracts/recipes.md
Budget: 3h
Agent: standard
- [x] T017 id = "T017"
    order = 16
    prerequisites = ["T015", "T016"]
    requirements = ["FR-015", "FR-017"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Remove the last stand-in programs from the cases of this feature (`opencode/skills/test-guidelines/SKILL.md` forbids them; convergence finding: the cases replace `systemctl` and `lake` on PATH). (1) `scripts/production-sync` asks for the lock job by writing the file `~/.local/share/production-python/lock-requested`, and the new unit `dotfiles/systemd/production-python-lock.path` starts `production-python-lock.service` when that file changes, as `speckit-register-sync.path` does for the register; the script calls no `systemctl start`. (2) The calls of `sync_structured`, of the provisioning and of the request for the lock job stand outside the block that builds the workflow engine, each behind its own condition, so that a production checkout without `spec-kit/workflows/formal` reaches them and the cases need no `lake`. (3) The recipe `_install-production-python-host` writes only `~/.config/environment.d/10-local-bin.conf`; the block of `install` that links and enables the units of this repository links the service, the timer and the path unit of the lock job and enables the timer and the path unit, on the host that `production-python/lock-host` names. The cases then run every program for real: they assert the request file and the environment file. Update research.md R22, data-model.md and contracts/recipes.md."
    acceptance = "```console\n$ just test-production-python\n$ just test-file scripts/tests/test_production_sync.py\n$ test -z \"$(grep -n -E 'stubs|systemctl-calls' scripts/tests/test_production_python.py)\"\n```"

## Milestone v1.11: Rack reads the members from Git
Deliverable: The lock host builds the shared environment from clones of the members' repositories at their published branches, outside Dropbox; every other host keeps its checkouts under ~/Dropbox/repos, and both use one lock.
Inspect: On rack after just -g production-python: ls -l ~/.local/share/production-python/sources shows a clone for each line of production-python/repositories and a link for ai and for openmath-status; on bahamut every entry is a link into ~/Dropbox/repos.
Acceptance: just test-production-python

### Unit U17: T018
Paths: scripts/production_python_definition.py, scripts/production-python, scripts/production-python-lock, scripts/production-sync, production-python/repositories, production-python/pyproject.toml, production-python/uv.lock, scripts/tests/test_production_python.py, specs/052-shared-python-environment/spec.md, specs/052-shared-python-environment/research.md, specs/052-shared-python-environment/data-model.md, specs/052-shared-python-environment/quickstart.md, specs/052-shared-python-environment/plan.md, specs/052-shared-python-environment/contracts/recipes.md, docs/operating-constraints.md, home-justfile
Budget: 4h
Agent: standard
- [x] T018 id = "T018"
    order = 17
    prerequisites = ["T017"]
    requirements = ["FR-001", "FR-006", "FR-017", "FR-018"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "Rack takes the checkouts of the members from Git, because the Dropbox daemon there does not deliver them. Convergence finding, measured on 2027-01-01: of the 18 repositories of the members other than this one, eight have no `.git` on rack and miss 22 to 544 of their tracked files, `README.md` of spec-kit among them, so that `uv sync --locked` ends in the build of `specify-cli`; `zotero-library/lib/book_finder` is in four commits that bahamut has not pushed; the daemon reports over 910,000 files to sync and does not answer `dropbox filestatus` (dzackgarza/ai#232, comment of 2027-01-01; dzackgarza/ai#159 asks that production run a published revision outside Dropbox). (1) The definition names each member at `~/.local/share/production-python/sources/PATH` (`scripts/production_python_definition.py`) and no longer at `~/Dropbox/repos/PATH`; uv accepts one lock for a path that is a link on one host and a directory on the other (measured with uv 0.12.5 on 2027-01-01). (2) The new file `production-python/repositories` names, one for each line as `DIRECTORY URL BRANCH`, each repository of a member that `scripts/production-sync` does not keep at `origin/main`: all but `ai` and `openmath-status`. BRANCH is the branch of the checkout on bahamut: `dzack` for spec-kit, `main` for the others. (3) `scripts/production-python --sources` writes the directory `sources`. On the host that `production-python/lock-host` names, `sources/DIRECTORY` of a named repository is a clone of URL, and each call brings it to the newest commit of BRANCH with a fetch and a forced detached checkout, so that only this command writes it. Every other entry, and each entry on another host, is a link to `~/Dropbox/repos/DIRECTORY`. A repository that cannot be fetched is named, and the status is not zero. Provisioning does the same before it installs; `scripts/production-sync` and `scripts/production-python-lock` call it before they read a member. (4) `production-python/pyproject.toml` and `production-python/uv.lock` are regenerated with the new paths and no other change: `uv lock` without `--upgrade`, in the copy beside the environment. (5) The cases use real Git repositories and replace no program. They cover: the definition names the members under `sources`; on another host each entry is a link and the member list holds the real paths under `Dropbox/repos`; on the lock host a named repository is cloned from its origin, follows a new commit of its branch and loses a local change, and the environment imports the member from the clone; a repository whose remote is absent is named. (6) Correct spec.md (the terms Member and Member checkout, FR-001, FR-017, and the assumption about the Dropbox daemon), research.md (a new entry with the measurement, which corrects R11 and R18, and the consequence: a member whose requirements are not published cannot be provisioned on rack, and the host that has them fails the lock check until they are pushed), data-model.md, contracts/recipes.md, quickstart.md, plan.md and the entry of the shared host environment in `docs/operating-constraints.md`."
    acceptance = "```console\n$ just test-production-python\n$ test -z \"$(grep -n -F 'Dropbox/repos' production-python/pyproject.toml production-python/uv.lock)\"\n$ grep -c -F '.local/share/production-python/sources/' production-python/pyproject.toml\n<n>\n$ scripts/production-python --sources\n$ scripts/production-python --lock-check\n```"

## Milestone v1.12: The checkouts follow their published branches
Deliverable: A member checkout under ~/Dropbox/repos is brought forward to its published branch at each pass of the sync, a checkout that cannot follow is named, and the members are the projects whose source is published.
Inspect: On bahamut: scripts/production-python --sources prints one line for each checkout that cannot follow its branch; git -C ~/Dropbox/repos/flowmark status -sb shows no commit behind origin/main. On rack: du -sh ~/.local/share/production-python/sources/new-qual-site/.git stays near the size of the files of one commit after a new commit of its branch.
Acceptance: just test-production-python

### Unit U18: T019, T020
Paths: scripts/production-python, production-python/members, production-python/repositories, production-python/pyproject.toml, production-python/uv.lock, scripts/tests/test_production_python.py, specs/052-shared-python-environment/spec.md, specs/052-shared-python-environment/research.md, specs/052-shared-python-environment/data-model.md, specs/052-shared-python-environment/quickstart.md, specs/052-shared-python-environment/contracts/recipes.md, docs/operating-constraints.md
Budget: 4h
Agent: standard
- [x] T019 id = "T019"
    order = 18
    prerequisites = ["T018"]
    requirements = ["FR-002", "FR-006", "FR-017", "FR-018"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "The hosts agree on each member only while a checkout under `~/Dropbox/repos` is at its published branch, and nothing keeps it there. Convergence finding, measured on bahamut on 2027-01-01 after a fetch of each repository (research.md, R23): the checkout of flowmark is 17 commits behind `origin/main`, which adds the requirements `pebble>=5.2.3` and `pygls>=3.0.0`; the checkout of spec-kit is on the branch `dzack`, which was merged into `main` and deleted on origin on 2026-12-30, and has version 1.4.4 where `main` has 1.4.9.dev0; six more checkouts are behind without a change of their requirements; `zotero-library/lib/book_finder` is in four commits that the push check of zotero-library refuses, so it is not published. The lock that rack makes from the published branches would not fit bahamut, and rack cannot read spec-kit or book_finder at all. (1) `production-python/repositories` names `main` for spec-kit. (2) `zotero-library/lib/book_finder` leaves `production-python/members`, and the line of zotero-library leaves `production-python/repositories`: a project whose source is not published cannot be a member on rack. Its line returns with dzackgarza/zotero-library#26, as the line of coordinator returns with dzackgarza/coordinator#25 (research.md, R18). (3) `scripts/production-python --sources` brings forward a checkout that it links to and that `production-python/repositories` names: it fetches BRANCH from URL into `refs/remotes/origin/BRANCH` of the checkout and merges it with `--ff-only` when the checkout is on BRANCH. A checkout that is on another branch, that has commits of its own beside new ones of the branch, or whose local changes stand in the way of the merge stays as it is and is named in one line on standard error with that cause; the status stays zero, because the lock check decides whether the host can install. This is what `scripts/production-sync` does for this repository and for openmath-status, and what research.md R11 left out while no requirement needed it. (4) On bahamut the checkout of spec-kit is switched to `main` and brought to `origin/main` (its tree is clean, and the tip of `dzack` is an ancestor of `origin/main`), and `scripts/production-python --sources` brings flowmark and the other checkouts forward. Then `production-python/pyproject.toml` and `production-python/uv.lock` are regenerated: `uv lock` without `--upgrade`, in the copy beside the environment. (5) The cases use real Git repositories and replace no program. They cover, on a host that is not the lock host: a linked checkout behind its branch is brought forward; one on another branch, one with a commit of its own beside a new commit of the branch, and one with a local change in a file that the new commit changes each stay as they are and are named; a linked checkout that `repositories` does not name is not fetched. The file of the cases keeps a margin under the limit of 60 seconds of `just test-production-python`: measure the duration before and after, and where the new cases bring it above 50 seconds, remove repeated work from the fixtures (the two `uv` calls of `Machine.setUp` give the same answer for every case) without removing a case or an assertion. (6) Correct spec.md (FR-002: book_finder left the list, with its cause; the terms SOURCES and Member checkout; the assumption about bahamut's checkouts), research.md (a new entry R24 with the measurement and the decision, which corrects R11 and R23), data-model.md, contracts/recipes.md, quickstart.md and the entry of the shared host environment in `docs/operating-constraints.md`."
    acceptance = "```console\n$ just test-production-python\n$ grep -c -F 'spec-kit git@github.com:dzackgarza/spec-kit.git main' production-python/repositories\n1\n$ test -z \"$(grep -n -F -e book_finder -e book-finder production-python/members production-python/repositories production-python/pyproject.toml)\"\n$ git -C /home/dzack/Dropbox/repos/spec-kit symbolic-ref --short HEAD\nmain\n$ scripts/production-python --sources\n...\n$ scripts/production-python --lock-check\n```"
- [x] T020 id = "T020"
    order = 19
    prerequisites = ["T019"]
    requirements = ["FR-002", "FR-006", "FR-017"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "A clone on the lock host takes the files of a whole commit again at each new commit of its branch. Convergence finding, measured on rack on 2027-01-01: `bring_the_clone_to_the_published_commit` fetches with `--depth 1`, and GitHub answers a shallow fetch of a new commit with every file of that commit and not with the difference. After two commits of its branch the clone of new-qual-site held four packs of 353 MB each (10:20 to 10:47 UTC; `.git` 1.4 GB on a disk with 2.5 GB free), and the clone of math-pdf-reader two packs of 16 MB. Measured again on bahamut against dzackgarza/math-pdf-reader by the planner and by the reviewer of this task, with `du -sk .git`: the fetch of the committed form takes a clone of 16.2 MB to 32.1 MB at the next commit of the branch, in two packs of 16.2 MB; a fetch without `--depth` in that shallow clone takes 899 commits and 76 MB, because a merge brings history from outside the shallow boundary; the committed fetch with `--filter=blob:none` added takes a clone of 16.4 MB to 16.5 MB after the checkout, and does the same in a clone that was made without the filter. (1) The fetch of a clone on the lock host asks for no blob (`--filter=blob:none`) and keeps `--depth 1`, the URL of `production-python/repositories` and the forced detached checkout, which fetches the blobs that the commit needs and the clone lacks. A clone that exists needs no replacement. (2) A fetch or a checkout that fails is still `production-python: cannot fetch DIRECTORY from URL` and status 1. (3) A case with real Git, on a source that is read through `file://` and allows a filter (`uploadpack.allowFilter`), with a file large enough to tell: after a second commit of the published branch that changes a small file, `--sources` on the lock host brings the clone to that commit and the object store of the clone grows by less than the large file; the case fails on the committed form. (4) research.md R25 holds the measurement; contracts/recipes.md and data-model.md say what a clone holds. The task changes no package of the lock."
    acceptance = "```console\n$ just test-production-python\n$ scripts/production-python --lock-check\n```"

## Milestone v1.13: The documents say what the code does
Deliverable: SOURCES holds an entry for each directory of the members file and no other, and spec.md, plan.md and data-model.md state what the recipes do.
Inspect: On bahamut: ls ~/.local/share/production-python/sources lists 18 entries and no zotero-library; plan.md names 24 members.
Acceptance: just test-production-python

### Unit U19: T021
Paths: scripts/production-python, scripts/tests/test_production_python.py, specs/052-shared-python-environment/spec.md, specs/052-shared-python-environment/plan.md, specs/052-shared-python-environment/data-model.md, specs/052-shared-python-environment/research.md, specs/052-shared-python-environment/contracts/recipes.md
Budget: 2h
Agent: standard
- [ ] T021 id = "T021"
    order = 20
    prerequisites = ["T020"]
    requirements = ["FR-002", "FR-006"]
    evidence = {"pending": "Output of the acceptance commands at the commit of this task."}
    goals = []
    description = "SOURCES keeps the entry of a project that left the members, and seven lines of the documents state what the code does not do. Convergence finding, read on 2027-01-01 at 1ffb5e32: (1) `data-model.md` line 9 and `contracts/recipes.md` give the content of SOURCES as one entry for each DIRECTORY of the members file, and `write_the_sources` of `scripts/production-python` only adds or replaces entries: on bahamut SOURCES has 19 entries for 18 directories, and the extra one is `zotero-library`, which left the members in T019. `--sources` removes an entry whose directory the members file no longer names: it unlinks a link, and a clone goes to the trash. A case removes a member, runs `--sources` and provisions again (the edge case 'A project stops being a member' of spec.md), on a host with links and on the lock host. (2) `plan.md` line 33 says 25 members and line 53 eighteen member checkouts of other repositories; the members file has 24 and 17. (3) `spec.md` line 159 promises uv's message for an absent checkout; the generator stops first with `PATH: no pyproject.toml`, which `plan.md` and the case `test_an_absent_checkout` expect: the spec names that line. (4) `spec.md` line 58 says that a failed validation has removed nothing; the recipe removes the validation record, as its contract requires: the spec says so. (5) `plan.md` line 23 says that `systemctl`, `hostname` and the network side of uv are stubs on PATH; research.md says that no program is replaced, and the test file has none: the sentence states what the cases do. (6) `plan.md` line 153 gives the linking of the units of the lock job and the enabling of the timer to `_install-production-python-host`; the recipe `install` does both: the clause moves. (7) The source tree of `plan.md` lacks `production-python/repositories`, `production-python/lock-host` and `production-python-lock.path`. (8) `data-model.md` line 5 names two readers of `lock-host`; `scripts/production-python` and the recipe `install` read it too. (9) Two cases that the same read found missing: a clone of a member imports its own code and not the member's checkout (User Story 2 scenario 6, SC-008), where today the case clones a project that is no member and checks only `sys.prefix`; and no `.venv` exists in a selected checkout after `uv run --with` and `uv run --script` (User Story 2 scenario 3), where today the cases check only the package list of HOST_ENV. Each new case is run once red where the code can fail it. The test file stays under 40 s on a loaded machine."
    acceptance = "```console\n$ just test-production-python\n$ test -z \"$(grep -n -F -e '25 members' -e 'eighteen member checkouts' specs/052-shared-python-environment/plan.md)\"\n$ scripts/production-python --sources\n$ test ! -L /home/dzack/.local/share/production-python/sources/zotero-library\n$ scripts/production-python --lock-check\n```"

<!-- itree-task-document:v1:end -->
