import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = 'scripts/openmath-cycle-reap'
RUN = 'ab12cd34'
BASE = '''import json
import subprocess

TITLE = "OpenMath cycle"
OPENCODE = "/home/dzack/.opencode/bin/opencode"


def api(*request: str) -> dict:
    return json.loads(subprocess.run([OPENCODE, "api", *request], check=True, capture_output=True, text=True).stdout)


def main():
    api("DELETE", "/api/experimental/automation/example")
'''


def portable(source):
    return source.replace('import subprocess\n', 'import subprocess\nfrom pathlib import Path\n').replace('"/home/dzack/.opencode/bin/opencode"', 'str(Path.home() / ".opencode/bin/opencode")')


ACCEPTED = BASE.replace('def api(*request: str) -> dict:\n    return json.loads(subprocess.run([OPENCODE, "api", *request], check=True, capture_output=True, text=True).stdout)', 'def api_request(*request: str) -> str:\n    return subprocess.run([OPENCODE, "api", *request], check=True, capture_output=True, text=True).stdout\n\n\ndef api(*request: str) -> dict:\n    return json.loads(api_request(*request))').replace('    api("DELETE",', '    api_request("DELETE",')


class InstallDeliveredSourceTest(unittest.TestCase):
    def command(self, *args, cwd, env=None):
        result = subprocess.run(args, cwd=cwd, env=env or {**os.environ, 'GIT_CONFIG_GLOBAL': '/dev/null', 'GIT_CONFIG_SYSTEM': '/dev/null'}, text=True, capture_output=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout

    def replay(self, initial, success, mixed=False, self_delivery=False):
        with tempfile.TemporaryDirectory(prefix='ai-install-delivered-', dir='/dev/shm') as directory:
            top = Path(directory)
            home = top / 'home'
            primary = home / 'ai'
            primary.mkdir(parents=True)
            remote = top / 'remote.git'
            candidate = top / 'candidate'
            self.command('git', 'init', '-q', '-b', 'main', cwd=primary)
            self.command('git', 'config', 'user.name', 'Fixture', cwd=primary)
            self.command('git', 'config', 'user.email', 'fixture@example.invalid', cwd=primary)
            for path in ('AGENTS.global.md', 'dotfiles/tmux.conf', 'dotfiles/tmux-powerline/config.sh', 'dotfiles/tmux-powerline/themes/my-theme.sh', 'dotfiles/systemd/openmath-cycle.service', 'dotfiles/systemd/openmath-cycle.timer'):
                target = primary / path
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text(path + '\n')
            (primary / 'opencode/skills').mkdir(parents=True)
            (primary / 'scripts').mkdir()
            (primary / SOURCE).write_text(BASE)
            (primary / SOURCE).chmod(0o755)
            implementation = ROOT / 'scripts/install-delivered-source'
            if self_delivery:
                (primary / 'justfile').write_text('install:\n    @true\n')
            else:
                shutil.copyfile(ROOT / 'justfile', primary / 'justfile')
                if implementation.exists():
                    shutil.copyfile(implementation, primary / 'scripts/install-delivered-source')
            self.command('git', 'add', '.', cwd=primary)
            self.command('git', 'commit', '-qm', 'base', cwd=primary)
            self.command('git', 'init', '-q', '--bare', str(remote), cwd=top)
            self.command('git', 'clone', '-q', str(primary), str(candidate), cwd=top)
            self.command('git', 'remote', 'set-url', 'origin', str(remote), cwd=candidate)
            self.command('git', 'config', 'user.name', 'Fixture', cwd=candidate)
            self.command('git', 'config', 'user.email', 'fixture@example.invalid', cwd=candidate)
            self.command('git', 'push', '-q', 'origin', 'HEAD:refs/heads/main', cwd=candidate)
            if self_delivery:
                shutil.copyfile(ROOT / 'justfile', candidate / 'justfile')
                if implementation.exists():
                    shutil.copyfile(implementation, candidate / 'scripts/install-delivered-source')
            else:
                (candidate / SOURCE).write_text(ACCEPTED)
            if mixed:
                (candidate / 'dotfiles/systemd/openmath-cycle.service').write_text('unauthorized scope\n')
            self.command('git', 'add', '.', cwd=candidate)
            (primary / SOURCE).write_text(initial)
            unit = primary / 'dotfiles/systemd/openmath-cycle.service'
            unit.write_text('foreign unit bytes\n')
            self.command('git', 'add', 'dotfiles/systemd/openmath-cycle.service', cwd=primary)
            staged = self.command('git', 'diff', '--cached', '--binary', cwd=primary)
            links = home / '.config/systemd/user'
            links.mkdir(parents=True)
            for name in ('openmath-cycle.service', 'openmath-cycle.timer'):
                (links / name).symlink_to(primary / 'dotfiles/systemd' / name)
            before = {p.name: p.readlink() for p in links.iterdir()}
            tools = top / 'tools'
            tools.mkdir()
            systemctl_calls = top / 'systemctl.calls'
            (tools / 'systemctl').write_text(f'#!/bin/sh\nif [ "$*" = "--user show openmath-cycle.service -p ExecStartPre --no-pager" ]; then\n  printf "%s\\n" {shlex.quote("ExecStartPre={ path=" + str(primary / SOURCE) + " ; argv[]=fixture ; }")}\n  exit 0\nfi\nprintf "%s\\n" "$*" >> {shlex.quote(str(systemctl_calls))}\n')
            (tools / 'systemctl').chmod(0o755)
            real_just = shutil.which('just')
            (tools / 'just').write_text(f'#!/bin/sh\nif [ "$1" = --justfile ]; then exit 0; fi\nexec {shlex.quote(real_just)} "$@"\n')
            (tools / 'just').chmod(0o755)
            spec = candidate / '.specify'
            spec.mkdir()
            (spec / 'integration.json').write_text(json.dumps({'version': '1.4.4', 'integration_state_schema': 1, 'installed_integrations': ['claude'], 'integration_settings': {'claude': {'script': 'sh', 'invoke_separator': '-'}}, 'integration': 'claude', 'default_integration': 'claude'}))
            graph = top / 'workflow.yml'
            graph.write_text('''schema_version: '1.0'
workflow:
  id: owner-sdd
  name: Installation fixture
  version: 1.0.0
inputs:
  audit_contribution_result:
    type: string
    default: ''
steps:
- id: git-commit-execute
  type: shell
  strict: true
  output_format: json
  run: |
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
''')
            env = {**os.environ, 'HOME': str(home), 'PATH': f'{tools}:{os.environ["PATH"]}', 'GIT_CONFIG_GLOBAL': '/dev/null', 'GIT_CONFIG_SYSTEM': '/dev/null', 'SPECIFY_INIT_DIR': str(candidate), 'SPECKIT_WORKFLOW_RUN_ID': RUN, 'REPO': str(primary)}
            specify = shutil.which('specify')
            started = json.loads(self.command(specify, 'workflow', 'run', str(graph), '--json', cwd=candidate, env=env))
            self.assertEqual(started['run_id'], RUN)
            self.assertEqual(started['status'], 'paused')
            finished = subprocess.run([specify, 'workflow', 'resume', RUN, '--input', 'audit_contribution_result=aligned', '--json'], cwd=candidate, env=env, text=True, capture_output=True, timeout=30)
            state = json.loads((spec / 'workflows/runs' / RUN / 'state.json').read_text())
            self.assertFalse(systemctl_calls.exists(), systemctl_calls.read_text() if systemctl_calls.exists() else '')
            self.assertEqual({p.name: p.readlink() for p in links.iterdir()}, before)
            self.assertEqual(unit.read_text(), 'foreign unit bytes\n')
            self.assertEqual(self.command('git', 'diff', '--cached', '--binary', cwd=primary), staged)
            self.assertTrue((primary / SOURCE).stat().st_mode & 0o111)
            if success:
                self.assertEqual(finished.returncode, 0, finished.stdout + finished.stderr)
                self.assertEqual(state['status'], 'completed', state['step_results'])
                self.assertEqual(state['step_results']['install-delivered']['output']['exit_code'], 0)
                if self_delivery:
                    self.assertEqual((primary / 'justfile').read_bytes(), (candidate / 'justfile').read_bytes())
                    self.assertEqual((primary / 'scripts/install-delivered-source').read_bytes(), implementation.read_bytes())
                    self.assertEqual((primary / SOURCE).read_text(), initial)
                else:
                    self.assertEqual((primary / SOURCE).read_text(), portable(ACCEPTED))
            else:
                self.assertEqual(state['status'], 'failed', state['step_results'])
                self.assertNotEqual(state['step_results']['install-delivered']['output']['exit_code'], 0)
                self.assertEqual((primary / SOURCE).read_text(), initial)

    def test_native_install_uses_only_reviewed_source(self):
        self.replay(portable(BASE), True)

    def test_already_reconciled_adjacent_edit(self):
        self.replay(portable(ACCEPTED), True)

    def test_conflicting_source_refuses(self):
        self.replay(BASE.replace('return json.loads(subprocess.run', 'return json.loads(other_transport'), False)

    def test_mixed_install_scope_refuses(self):
        self.replay(portable(BASE), False, mixed=True)

    def test_native_self_delivery(self):
        self.replay(portable(BASE), True, self_delivery=True)


if __name__ == '__main__':
    unittest.main()
