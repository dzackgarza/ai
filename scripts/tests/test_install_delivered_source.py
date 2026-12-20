import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = "scripts/openmath-cycle-reap"
REAPER_TEST = "scripts/tests/test_openmath_cycle_reap.py"
INSTALLER_TEST = "scripts/tests/test_install_delivered_source.py"
RUN = "ab12cd34"
BASE = """import json
import subprocess

TITLE = "OpenMath cycle"
OPENCODE = "/home/dzack/.opencode/bin/opencode"


def api(*request: str) -> dict:
    return json.loads(subprocess.run([OPENCODE, "api", *request], check=True, capture_output=True, text=True).stdout)


def main():
    api("DELETE", "/api/experimental/automation/example")
"""


def portable(source):
    return source.replace(
        "import subprocess\n", "import subprocess\nfrom pathlib import Path\n"
    ).replace(
        '"/home/dzack/.opencode/bin/opencode"',
        'str(Path.home() / ".opencode/bin/opencode")',
    )


ACCEPTED = BASE.replace(
    'def api(*request: str) -> dict:\n    return json.loads(subprocess.run([OPENCODE, "api", *request], check=True, capture_output=True, text=True).stdout)',
    'def api_request(*request: str) -> str:\n    return subprocess.run([OPENCODE, "api", *request], check=True, capture_output=True, text=True).stdout\n\n\ndef api(*request: str) -> dict:\n    return json.loads(api_request(*request))',
).replace('    api("DELETE",', '    api_request("DELETE",')


class InstallDeliveredSourceTest(unittest.TestCase):
    def command(self, *args, cwd, env=None):
        if env is None:
            env = {
                **os.environ,
                "GIT_CONFIG_GLOBAL": "/dev/null",
                "GIT_CONFIG_SYSTEM": "/dev/null",
            }
            for name in (
                "GIT_INDEX_FILE",
                "SPECKIT_GIT_RUN",
                "SPECKIT_GIT_STEP",
                "SPECKIT_COMMIT_MESSAGE_FILE",
            ):
                env.pop(name, None)
        result = subprocess.run(
            args, cwd=cwd, env=env, text=True, capture_output=True, timeout=30
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout

    def replay(
        self,
        initial,
        success,
        mixed=False,
        self_delivery=False,
        missing_authority=False,
        clean_primary=False,
        scope_path=None,
        scope_text=None,
        migration_receipt=False,
        scope_regression_file=None,
        expected_install_error=None,
        scope_paths=None,
        expected_cleanup=False,
    ):
        with tempfile.TemporaryDirectory(
            prefix="ai-install-delivered-", dir="/dev/shm"
        ) as directory:
            top = Path(directory)
            home = top / "home"
            primary = home / "ai"
            primary.mkdir(parents=True)
            remote = top / "remote.git"
            candidate = primary if clean_primary else top / "candidate"
            self.command("git", "init", "-q", "-b", "main", cwd=primary)
            self.command("git", "config", "user.name", "Fixture", cwd=primary)
            self.command(
                "git", "config", "user.email", "fixture@example.invalid", cwd=primary
            )
            base_paths = [
                "AGENTS.global.md",
                "dotfiles/tmux.conf",
                "dotfiles/tmux-powerline/config.sh",
                "dotfiles/tmux-powerline/themes/my-theme.sh",
                "home-justfile",
                "scripts/home-clean",
                "scripts/worker-scratch-clean",
                "dotfiles/systemd/openmath-cycle.service",
                "dotfiles/systemd/openmath-cycle.timer",
                "dotfiles/systemd/repository-issue-cycle.service",
                "dotfiles/systemd/repository-issue-cycle.timer",
                "dotfiles/systemd/home-clean.service",
                "dotfiles/systemd/home-clean.timer",
                "dotfiles/systemd/worker-scratch-clean.service",
                "dotfiles/systemd/worker-scratch-clean.timer",
                "scripts/repository-issue-cycle-reap",
            ]
            if scope_path is not None and scope_path not in base_paths:
                base_paths.append(scope_path)
            for path in base_paths:
                target = primary / path
                target.parent.mkdir(parents=True, exist_ok=True)
                if scope_paths is not None and path in scope_paths:
                    shutil.copy2(ROOT / path, target)
                else:
                    target.write_text(path + "\n")
            (primary / "opencode/skills").mkdir(parents=True)
            (primary / "scripts/tests").mkdir(parents=True)
            (primary / (scope_regression_file or REAPER_TEST)).write_text(
                "old regression\n"
            )
            (primary / SOURCE).write_text(BASE)
            (primary / SOURCE).chmod(0o755)
            implementation = ROOT / "scripts/install-delivered-source"
            if self_delivery:
                (primary / "justfile").write_text("install:\n    @true\n")
            else:
                shutil.copyfile(ROOT / "justfile", primary / "justfile")
                if implementation.exists():
                    shutil.copyfile(
                        implementation, primary / "scripts/install-delivered-source"
                    )
            self.command("git", "add", ".", cwd=primary)
            self.command("git", "commit", "-qm", "base", cwd=primary)
            self.command("git", "init", "-q", "--bare", str(remote), cwd=top)
            if not clean_primary:
                self.command(
                    "git", "clone", "-q", str(primary), str(candidate), cwd=top
                )
                self.command(
                    "git", "remote", "set-url", "origin", str(remote), cwd=candidate
                )
            else:
                self.command(
                    "git", "remote", "add", "origin", str(remote), cwd=candidate
                )
            with (candidate / ".git/info/exclude").open("a") as exclude:
                exclude.write("\n.specify/\n")
            self.command("git", "config", "user.name", "Fixture", cwd=candidate)
            self.command(
                "git", "config", "user.email", "fixture@example.invalid", cwd=candidate
            )
            self.command(
                "git", "push", "-q", "origin", "HEAD:refs/heads/main", cwd=candidate
            )
            if clean_primary:
                regression = "AGENTS.global.md"
                (candidate / regression).write_text("accepted ordinary installation\n")
            elif self_delivery:
                regression = INSTALLER_TEST
                shutil.copyfile(ROOT / INSTALLER_TEST, candidate / regression)
                shutil.copyfile(ROOT / "justfile", candidate / "justfile")
                if implementation.exists():
                    shutil.copyfile(
                        implementation, candidate / "scripts/install-delivered-source"
                    )
            else:
                regression = scope_regression_file or REAPER_TEST
                (candidate / regression).write_text("accepted regression\n")
                (candidate / SOURCE).write_text(ACCEPTED)
                if scope_path is not None:
                    regression = scope_path
                    scope_target = candidate / scope_path
                    scope_target.parent.mkdir(parents=True, exist_ok=True)
                    if scope_text is None:
                        scope_text = (ROOT / scope_path).read_text() + "\n"
                    scope_target.write_text(scope_text)
                    scope_target.chmod((ROOT / scope_path).stat().st_mode)
                for additional in scope_paths or []:
                    if additional == scope_path:
                        continue
                    source = ROOT / additional
                    target = candidate / additional
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(source, target)
                    target.write_text(target.read_text() + "\n")
                    self.command("git", "add", "--", additional, cwd=candidate)
            if mixed:
                (candidate / "dotfiles/systemd/openmath-cycle.service").write_text(
                    "unauthorized scope\n"
                )
            self.command("git", "add", "--", regression, cwd=candidate)
            unit = primary / "dotfiles/systemd/openmath-cycle.service"
            timer = primary / "dotfiles/systemd/openmath-cycle.timer"
            if not clean_primary:
                (primary / SOURCE).write_text(initial)
                (primary / SOURCE).chmod(0o751)
                unit.write_text("foreign unit bytes\n")
                self.command(
                    "git", "add", "dotfiles/systemd/openmath-cycle.service", cwd=primary
                )
            lock = home / ".local/state/openmath-orchestrator/cycle.lock"
            lock.parent.mkdir(parents=True)
            lock.write_bytes(b"existing lock state")
            lock.chmod(0o600)

            def snapshot(path):
                st = path.stat()
                return path.read_bytes(), st.st_mode, st.st_ino

            lock_before = snapshot(lock)
            source_mode = (primary / SOURCE).stat().st_mode
            unit_before, timer_before = snapshot(unit), snapshot(timer)
            regression_before = (
                (primary / regression).read_bytes()
                if (primary / regression).exists()
                else None
            )
            staged = self.command("git", "diff", "--cached", "--binary", cwd=primary)
            links = home / ".config/systemd/user"
            links.mkdir(parents=True)
            for name in (
                "openmath-cycle.service",
                "openmath-cycle.timer",
                "repository-issue-cycle.service",
                "repository-issue-cycle.timer",
            ):
                (links / name).symlink_to(primary / "dotfiles/systemd" / name)
            before = {p.name: p.readlink() for p in links.iterdir()}
            tools = top / "tools"
            tools.mkdir()
            systemctl_calls = top / "systemctl.calls"
            (tools / "systemctl").write_text(
                f'#!/bin/sh\nif [ "$*" = "--user show openmath-cycle.service -p ExecStartPre --no-pager" ]; then\n  printf "%s\\n" {shlex.quote("ExecStartPre={ path=" + str(primary / SOURCE) + " ; argv[]=fixture ; }")}\n  exit 0\nfi\nif [ "$*" = "--user show repository-issue-cycle.service -p ExecStart --no-pager" ]; then\n  printf "%s\\n" {shlex.quote("ExecStart={ path=/usr/bin/flock ; argv[]=flock ; argv[]=" + str(primary / "scripts/repository-issue-cycle-reap") + " ; }")}\n  exit 0\nfi\nprintf "%s\\n" "$*" >> {shlex.quote(str(systemctl_calls))}\n'
            )
            (tools / "systemctl").chmod(0o755)
            real_just = shutil.which("just")
            bootstrap_calls = top / "bootstrap.calls"
            (tools / "just").write_text(
                f'#!/bin/sh\nif [ "$1" = --justfile ]; then printf "%s\\n" "$*" >> {shlex.quote(str(bootstrap_calls))}; exit 0; fi\nexec {shlex.quote(real_just)} "$@"\n'
            )
            (tools / "just").chmod(0o755)
            spec = candidate / ".specify"
            spec.mkdir()
            if migration_receipt or clean_primary:
                receipt = spec / "workflows/runs/1012aa27/assert-migrated-receipt.json"
                receipt.parent.mkdir(parents=True)
                receipt.write_text(
                    json.dumps(
                        {
                            "decision": "enable-general-timer",
                            "old_roots_inactive_and_archived": True,
                            "unfinished_owned_automations": 0,
                            "returns_consumed_or_replacements_live": True,
                            "attended_unrelated_active_work_preserved": True,
                            "source_preserved": True,
                            "dispositions": [],
                        }
                    )
                    + "\n"
                )
            (spec / "integration.json").write_text(
                json.dumps(
                    {
                        "version": "1.4.4",
                        "integration_state_schema": 1,
                        "installed_integrations": ["claude"],
                        "integration_settings": {
                            "claude": {"script": "sh", "invoke_separator": "-"}
                        },
                        "integration": "claude",
                        "default_integration": "claude",
                    }
                )
            )
            graph = top / "workflow.yml"
            graph.write_text("""schema_version: '1.0'
workflow:
  id: owner-sdd
  name: Installation fixture
  version: 1.0.0
inputs:
  audit_contribution_result:
    type: string
    default: ''
steps:
- id: reproduce-history
  type: do-while
  condition: '{{ steps.git-commit-plan-repair.output.data.repeat == "again" }}'
  max_iterations: 2
  steps:
  - id: git-commit-plan-repair
    type: shell
    strict: true
    output_format: json
    run: |
      if git diff --cached --quiet; then
        printf '{"commit":null,"repeat":"stop"}\\n'
      else
        git commit -qm 'accepted regression' -m "$(printf 'Spec-Kit-Run: ab12cd34\\nSpec-Kit-Step: git-commit-plan-repair\\n')" &&
        printf '{"commit":"%s","parent":"%s","tree":"%s","repeat":"again"}\\n' "$(git rev-parse HEAD)" "$(git rev-parse HEAD^)" "$(git rev-parse HEAD^{tree})"
      fi
- id: git-commit-execute
  type: shell
  strict: true
  output_format: json
  run: |
    git add -A -- justfile scripts dotfiles &&
    if git diff --cached --quiet; then printf '{"commit":null}\\n'; exit 0; fi
    git commit -qm 'accepted source

    Spec-Kit-Run: ab12cd34
    Spec-Kit-Step: git-commit-execute' && printf '{"commit":"%s","parent":"%s","tree":"%s"}\\n' "$(git rev-parse HEAD)" "$(git rev-parse HEAD^)" "$(git rev-parse HEAD^{tree})"
- id: audit-contribution
  type: gate
  message: Fixture independent acceptance
  verdict_input: audit_contribution_result
  options: [aligned, reject]
- id: git-push-audit-contribution
  type: shell
  strict: true
  output_format: json
  run: git push origin HEAD:refs/heads/main >&2 && printf '{"published":"%s"}\\n' "$(git rev-parse HEAD)"
- id: install-delivered
  type: shell
  strict: true
  run: if just --show install >/dev/null 2>&1; then just install; fi
""")
            if missing_authority:
                graph.write_text(
                    graph.read_text().replace(
                        "id: git-push-audit-contribution",
                        "id: unassociated-publication",
                    )
                )
            env = {
                **os.environ,
                "HOME": str(home),
                "PATH": f"{tools}:{os.environ['PATH']}",
                "GIT_CONFIG_GLOBAL": "/dev/null",
                "GIT_CONFIG_SYSTEM": "/dev/null",
                "SPECIFY_INIT_DIR": str(candidate),
                "SPECKIT_WORKFLOW_RUN_ID": RUN,
                "REPO": str(primary),
            }
            for name in (
                "GIT_INDEX_FILE",
                "SPECKIT_GIT_RUN",
                "SPECKIT_GIT_STEP",
                "SPECKIT_COMMIT_MESSAGE_FILE",
            ):
                env.pop(name, None)
            specify = shutil.which("specify")
            started = json.loads(
                self.command(
                    specify,
                    "workflow",
                    "run",
                    str(graph),
                    "--json",
                    cwd=candidate,
                    env=env,
                )
            )
            self.assertEqual(started["run_id"], RUN)
            self.assertEqual(started["status"], "paused")
            finished = subprocess.run(
                [
                    specify,
                    "workflow",
                    "resume",
                    RUN,
                    "--input",
                    "audit_contribution_result=aligned",
                    "--json",
                ],
                cwd=candidate,
                env=env,
                text=True,
                capture_output=True,
                timeout=30,
            )
            state = json.loads(
                (spec / "workflows/runs" / RUN / "state.json").read_text()
            )
            self.assertIsNone(
                state["step_results"]["git-commit-plan-repair"]["output"]["data"][
                    "commit"
                ]
            )
            if finished.returncode != 0 and expected_install_error is not None:
                install_stderr = state["step_results"]["install-delivered"]["output"][
                    "stderr"
                ]
                self.assertTrue(
                    install_stderr.startswith(expected_install_error),
                    install_stderr,
                )
            if clean_primary:
                self.assertEqual(
                    finished.returncode, 0, finished.stdout + finished.stderr
                )
                self.assertEqual(state["status"], "completed", state["step_results"])
                self.assertEqual(
                    systemctl_calls.read_text().splitlines(),
                    [
                        "--user status",
                        "--user is-enabled repository-issue-cycle.timer",
                        "--user daemon-reload",
                        "--user enable --now home-clean.timer",
                        "--user enable --now worker-scratch-clean.timer",
                        "--user enable --now tmux-autosave.timer",
                        "--user enable --now openmath-cycle.timer",
                        "--user enable --now repository-issue-cycle.timer",
                    ],
                )
                self.assertEqual(
                    bootstrap_calls.read_text().splitlines(),
                    [
                        f"--justfile {primary}/justfile {recipe}"
                        for recipe in (
                            "_link-opencode-home",
                            "_update-shell-rc",
                            "_install-skill-cli",
                            "_install-specify-cli",
                            "install-speckit-flow",
                            "install-plugins",
                        )
                    ],
                )
                for destination, target in (
                    (".claude/CLAUDE.md", "AGENTS.global.md"),
                    (".codex/AGENTS.md", "AGENTS.global.md"),
                    (".tmux.conf", "dotfiles/tmux.conf"),
                    (".claude/skills", "opencode/skills"),
                    (
                        ".config/systemd/user/openmath-cycle.service",
                        "dotfiles/systemd/openmath-cycle.service",
                    ),
                    (
                        ".config/systemd/user/openmath-cycle.timer",
                        "dotfiles/systemd/openmath-cycle.timer",
                    ),
                    (
                        ".config/systemd/user/repository-issue-cycle.service",
                        "dotfiles/systemd/repository-issue-cycle.service",
                    ),
                    (
                        ".config/systemd/user/repository-issue-cycle.timer",
                        "dotfiles/systemd/repository-issue-cycle.timer",
                    ),
                ):
                    self.assertEqual((home / destination).readlink(), primary / target)
                return
            if not expected_cleanup:
                self.assertFalse(
                    bootstrap_calls.exists(),
                    bootstrap_calls.read_text() if bootstrap_calls.exists() else "",
                )
                self.assertFalse(
                    systemctl_calls.exists(),
                    systemctl_calls.read_text() if systemctl_calls.exists() else "",
                )
                self.assertEqual(
                    {p.name: p.readlink() for p in links.iterdir()}, before
                )
            self.assertEqual(snapshot(unit), unit_before)
            self.assertEqual(snapshot(timer), timer_before)
            self.assertEqual(snapshot(lock), lock_before)
            self.assertEqual(
                self.command("git", "diff", "--cached", "--binary", cwd=primary), staged
            )
            self.assertEqual((primary / SOURCE).stat().st_mode, source_mode)
            if success:
                self.assertEqual(
                    finished.returncode, 0, finished.stdout + finished.stderr
                )
                self.assertEqual(state["status"], "completed", state["step_results"])
                self.assertEqual(
                    state["step_results"]["install-delivered"]["output"]["exit_code"], 0
                )
                self.assertEqual(
                    (primary / regression).read_bytes(),
                    (candidate / regression).read_bytes(),
                )
                if expected_cleanup:
                    targets = {
                        "justfile": "home-justfile",
                        ".local/libexec/worker-scratch-clean": "scripts/worker-scratch-clean",
                        ".config/systemd/user/home-clean.service": "dotfiles/systemd/home-clean.service",
                        ".config/systemd/user/home-clean.timer": "dotfiles/systemd/home-clean.timer",
                        ".config/systemd/user/worker-scratch-clean.service": "dotfiles/systemd/worker-scratch-clean.service",
                        ".config/systemd/user/worker-scratch-clean.timer": "dotfiles/systemd/worker-scratch-clean.timer",
                    }
                    for source in (
                        "scripts/home-clean",
                        "scripts/worker-scratch-clean",
                        *targets.values(),
                    ):
                        if source == "home-justfile":
                            continue
                        self.assertEqual(
                            (primary / source).read_bytes(),
                            (candidate / source).read_bytes(),
                        )
                    self.command("git", "add", "-A", cwd=primary)
                    self.command(
                        "git",
                        "commit",
                        "-qm",
                        "Reconciled cleanup installation fixture",
                        cwd=primary,
                    )
                    full_env = dict(env)
                    full_env.pop("SPECKIT_WORKFLOW_DIR", None)
                    full_env.pop("SPECKIT_WORKFLOW_RUN_ID", None)
                    self.command("just", "install", cwd=primary, env=full_env)
                    for destination, target in targets.items():
                        self.assertEqual(
                            (home / destination).readlink(), primary / target
                        )
                    self.assertEqual(
                        systemctl_calls.read_text().splitlines(),
                        [
                            "--user status",
                            "--user is-enabled repository-issue-cycle.timer",
                            "--user daemon-reload",
                            "--user enable --now home-clean.timer",
                            "--user enable --now worker-scratch-clean.timer",
                            "--user enable --now tmux-autosave.timer",
                            "--user enable --now openmath-cycle.timer",
                            "--user enable --now repository-issue-cycle.timer",
                        ],
                    )
                    for timer in (
                        "home-clean.timer",
                        "worker-scratch-clean.timer",
                    ):
                        source = f"dotfiles/systemd/{timer}"
                        self.assertEqual(
                            (primary / source).read_bytes(),
                            (ROOT / source).read_bytes() + b"\n",
                        )
                if self_delivery:
                    self.assertEqual(
                        (primary / "justfile").read_bytes(),
                        (candidate / "justfile").read_bytes(),
                    )
                    self.assertEqual(
                        (primary / "scripts/install-delivered-source").read_bytes(),
                        implementation.read_bytes(),
                    )
                    self.assertEqual((primary / SOURCE).read_text(), initial)
                else:
                    self.assertEqual((primary / SOURCE).read_text(), portable(ACCEPTED))
            else:
                self.assertEqual(state["status"], "failed", state["step_results"])
                self.assertNotEqual(
                    state["step_results"]["install-delivered"]["output"]["exit_code"], 0
                )
                self.assertEqual((primary / SOURCE).read_text(), initial)
                self.assertEqual(
                    (primary / regression).read_bytes()
                    if (primary / regression).exists()
                    else None,
                    regression_before,
                )

    def test_native_install_uses_only_reviewed_source(self):
        self.replay(portable(BASE), True)

    def test_already_reconciled_adjacent_edit(self):
        self.replay(portable(ACCEPTED), True)

    def test_conflicting_source_refuses(self):
        self.replay(
            BASE.replace(
                "return json.loads(subprocess.run", "return json.loads(other_transport"
            ),
            False,
        )

    def test_mixed_install_scope_refuses(self):
        self.replay(portable(BASE), False, mixed=True)

    def test_native_self_delivery(self):
        self.replay(portable(BASE), True, self_delivery=True)

    def test_scoped_conflict_resolution_paths_install(self):
        self.replay(
            portable(BASE),
            False,
            scope_path="spec-kit/workflows/git-stage.py",
            scope_text="accepted conflict support\n",
            scope_regression_file="scripts/tests/test_native_conflict_resolution.py",
            expected_install_error="Installation refused: Unrecognized native scope",
        )

    def test_missing_native_authority_refuses(self):
        self.replay(portable(BASE), False, missing_authority=True)

    def test_authorized_clean_primary_install(self):
        self.replay(BASE, True, clean_primary=True)

    def test_repository_timer_scoped_install_with_migration_receipt(self):
        self.replay(
            portable(BASE),
            True,
            scope_path="dotfiles/systemd/repository-issue-cycle.timer",
            scope_text="accepted repository timer\n",
            migration_receipt=True,
        )

    def test_repository_timer_without_migration_receipt_refuses(self):
        self.replay(
            portable(BASE),
            False,
            scope_path="dotfiles/systemd/repository-issue-cycle.timer",
            scope_text="accepted repository timer\n",
            migration_receipt=False,
        )

    def test_repository_reaper_scoped_install(self):
        self.replay(
            portable(BASE),
            True,
            scope_path="scripts/repository-issue-cycle-reap",
            scope_text="accepted repository reaper\n",
            migration_receipt=True,
        )

    def test_cleanup_scoped_install_preserves_sources_links_and_timer_schedules(self):
        self.replay(
            portable(BASE),
            True,
            scope_path="dotfiles/systemd/worker-scratch-clean.timer",
            scope_text=None,
            scope_paths=[
                "scripts/home-clean",
                "scripts/worker-scratch-clean",
                "dotfiles/systemd/home-clean.service",
                "dotfiles/systemd/home-clean.timer",
                "dotfiles/systemd/worker-scratch-clean.service",
                "dotfiles/systemd/worker-scratch-clean.timer",
            ],
            expected_cleanup=True,
        )


if __name__ == "__main__":
    unittest.main()
