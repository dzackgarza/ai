import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
SOURCE = 'scripts/openmath-cycle-reap'
RUN = 'ab12cd34'


class InstallDeliveredSourceTest(unittest.TestCase):
    def command(self, *args, cwd, env=None):
        result = subprocess.run(args, cwd=cwd, env=env or {**os.environ, "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null"}, text=True,
                                capture_output=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout

    def test_native_install_uses_only_reviewed_source(self):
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
            for path in ('AGENTS.global.md', 'dotfiles/tmux.conf',
                         'dotfiles/tmux-powerline/config.sh', 'dotfiles/tmux-powerline/themes/my-theme.sh',
                         'dotfiles/systemd/openmath-cycle.service', 'dotfiles/systemd/openmath-cycle.timer'):
                target = primary / path
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text(path + '\n')
            (primary / 'opencode/skills').mkdir(parents=True)
            (primary / 'scripts').mkdir()
            original = 'foreign=original\n\n\n\nresponse=decode\n\nend=unchanged\n'
            (primary / SOURCE).write_text(original)
            (primary / SOURCE).chmod(0o755)
            shutil.copyfile(ROOT / 'justfile', primary / 'justfile')
            implementation = ROOT / 'scripts/install-delivered-source'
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
            accepted = original.replace('response=decode', 'response=checked')
            (candidate / SOURCE).write_text(accepted)
            self.command('git', 'add', SOURCE, cwd=candidate)
            self.command('git', 'commit', '-qm', f'accepted source\n\nSpec-Kit-Run: {RUN}', cwd=candidate)
            foreign = original.replace('foreign=original', 'foreign=uncommitted')
            (primary / SOURCE).write_text(foreign)
            unit = primary / 'dotfiles/systemd/openmath-cycle.service'
            unit.write_text('foreign unit bytes\n')
            links = home / '.config/systemd/user'
            links.mkdir(parents=True)
            for name in ('openmath-cycle.service', 'openmath-cycle.timer'):
                (links / name).symlink_to(primary / 'dotfiles/systemd' / name)
            before = {p.name: p.readlink() for p in links.iterdir()}
            tools = top / 'tools'
            tools.mkdir()
            systemctl_calls = top / 'systemctl.calls'
            (tools / 'systemctl').write_text(f'#!/bin/sh\nprintf "%s\\n" "$*" >> {systemctl_calls}\n')
            (tools / 'systemctl').chmod(0o755)
            real_just = shutil.which('just')
            (tools / 'just').write_text(f'#!/bin/sh\nif [ "$1" = --justfile ]; then exit 0; fi\nexec {real_just} "$@"\n')
            (tools / 'just').chmod(0o755)
            spec = candidate / '.specify'
            spec.mkdir()
            (spec / 'integration.json').write_text(json.dumps({
                'version': '1.4.4', 'integration_state_schema': 1,
                'installed_integrations': ['claude'],
                'integration_settings': {'claude': {'script': 'sh', 'invoke_separator': '-'}},
                'integration': 'claude', 'default_integration': 'claude',
            }))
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
            env = {**os.environ, 'HOME': str(home), 'PATH': f'{tools}:{os.environ["PATH"]}',
                   'GIT_CONFIG_GLOBAL': '/dev/null', 'GIT_CONFIG_SYSTEM': '/dev/null', 'SPECIFY_INIT_DIR': str(candidate), 'SPECKIT_WORKFLOW_RUN_ID': RUN,
                   'REPO': str(primary)}
            specify = shutil.which('specify')
            started = json.loads(self.command(specify, 'workflow', 'run', str(graph), '--json', cwd=candidate, env=env))
            self.assertEqual(started['run_id'], RUN)
            self.assertEqual(started['status'], 'paused')
            run = spec / 'workflows/runs' / RUN
            (run / 'install-paths.txt').write_text(SOURCE + '\n')
            finished = json.loads(self.command(specify, 'workflow', 'resume', RUN, '--input', 'audit_contribution_result=aligned', '--json', cwd=candidate, env=env))
            state = json.loads((run / 'state.json').read_text())
            self.assertEqual(finished['status'], 'completed', state['step_results'])
            self.assertEqual(state['step_results']['install-delivered']['output']['exit_code'], 0)
            self.assertFalse(systemctl_calls.exists(), systemctl_calls.read_text() if systemctl_calls.exists() else '')
            self.assertEqual({p.name: p.readlink() for p in links.iterdir()}, before)
            self.assertEqual(unit.read_text(), 'foreign unit bytes\n')
            self.assertEqual((primary / SOURCE).read_text(), foreign.replace('response=decode', 'response=checked'))
            self.assertTrue((primary / SOURCE).stat().st_mode & 0o111)
            self.assertEqual(self.command('git', 'diff', '--cached', '--name-only', cwd=primary), '')


if __name__ == '__main__':
    unittest.main()
