import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

FIXTURES = Path(__file__).resolve().parent / "fixtures"
SAGE = "dzackgarza/sage"
SAGE_FEATURE = "specs/023-research-image-consumer-revisions"
SAGE_REVISION = "78e334304d5f5baedc68adaac0cc4db0424cd682"
SAGE_AUTHORITY = "https://github.com/dzackgarza/sage/issues/23#issuecomment-7457689761"
COMPLETED = "1c0e5a11"


class AllocateTest(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="openmath-allocate-test-")))
        source = Path(__file__).resolve().parents[2]
        shared = self.home / "ai"
        (shared / "scripts").mkdir(parents=True)
        (shared / "spec-kit/workflows").mkdir(parents=True)
        self.runner = shared / "scripts/speckit-flow"
        for name in ("speckit-flow", "lean_statement.py", "lean_actions.py"):
            shutil.copy2(source / "scripts" / name, shared / "scripts" / name)
        for name in ("research-review.py", "research-task.yml", "writing.yml"):
            shutil.copy2(source / "spec-kit/workflows" / name, shared / "spec-kit/workflows" / name)
        self.key = self.home / ".local/state/speckit-review/authority"
        self.key.parent.mkdir(parents=True)
        subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", str(self.key)], check=True)
        (self.home / ".gitconfig").write_text("[user]\n\tname = Allocation fixture\n\temail = fixture@example.invalid\n")
        self.env = {
            **os.environ, "HOME": str(self.home), "GIT_CONFIG_GLOBAL": str(self.home / ".gitconfig"),
            "GIT_CONFIG_SYSTEM": "/dev/null", "PATH": f"{self.home / 'bin'}{os.pathsep}{os.environ['PATH']}",
            "UV_CACHE_DIR": subprocess.check_output(["uv", "cache", "dir"], text=True).strip(),
            "UV_PYTHON_INSTALL_DIR": subprocess.check_output(["uv", "python", "dir"], text=True).strip(),
        }
        self.env.pop("SPECIFY_INIT_DIR", None)
        (self.home / "bin").mkdir()
        self.answers = {"itree": {}, "gh": {}}
        self.cycle = self.home / "cycle"
        self.cycle.mkdir()
        self.snapshot = self.cycle / "openmath-lanes.json"

    def answer(self, program, arguments, path):
        self.answers[program][json.dumps(arguments)] = str(path)
        stub = self.home / "bin" / program
        stub.write_text(
            "#!/usr/bin/env python3\nimport json, sys\n"
            f"answers = {self.answers[program]!r}\n"
            "key = json.dumps(sys.argv[1:])\n"
            "if key not in answers:\n    sys.exit(f'unexpected call: {sys.argv[1:]}')\n"
            "sys.stdout.write(open(answers[key]).read())\n"
        )
        stub.chmod(0o755)

    def command(self, *args, cwd, ok=True):
        result = subprocess.run(list(map(str, args)), cwd=cwd, env=self.env, capture_output=True, text=True, timeout=60)
        if ok:
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result

    def repository(self, name, branch, files):
        approved = self.home / "approved" / name
        for path, content in files.items():
            (approved / path).parent.mkdir(parents=True, exist_ok=True)
            (approved / path).write_text(content)
        self.command("git", "init", "-q", "-b", branch, cwd=approved)
        self.command("git", "add", ".", cwd=approved)
        self.command("git", "commit", "-qm", "Approved planning revision", cwd=approved)
        origin = self.home / "origin" / f"{name}.git"
        with (self.home / ".gitconfig").open("a") as config:
            config.write(f'[url "{origin}"]\n\tinsteadOf = https://github.com/{name}.git\n')
        return approved, origin

    def publish_origin(self, approved, origin):
        origin.parent.mkdir(parents=True, exist_ok=True)
        self.command("git", "clone", "-q", "--bare", approved, origin, cwd=self.home)

    def worker(self, name):
        checkout = self.home / "repo" / name.split("/")[1]
        self.command("git", "clone", "-q", f"https://github.com/{name}.git", checkout, cwd=self.home)
        return checkout

    def sage(self):
        files = {f"{SAGE_FEATURE}/{name}": (FIXTURES / "allocate" / name).read_text() for name in ("spec.md", "plan.md", "tasks.md")}
        files["AGENTS.md"] = (FIXTURES / "allocate/AGENTS.md").read_text()
        files[".specify/memory/constitution.md"] = (FIXTURES / "allocate/constitution.md").read_text()
        approved, origin = self.repository(SAGE, "develop", files)
        self.plan = self.command("git", "rev-parse", "HEAD", cwd=approved).stdout.strip()
        tasks = approved / SAGE_FEATURE / "tasks.md"
        tasks.write_text(tasks.read_text().replace("- [ ] T001 ", "- [x] T001 "))
        self.command("git", "commit", "-qam", "Complete T001", cwd=approved)
        self.publish_origin(approved, origin)
        comments = self.home / "sage-comments.ndjson"
        comments.write_text((FIXTURES / "allocate/comments.ndjson").read_text().replace(SAGE_REVISION, self.plan))
        self.answer("itree", ["next", SAGE, "--json"], FIXTURES / "allocate/itree-next.json")
        self.answer("gh", ["api", "--paginate", f"repos/{SAGE}/issues/23/comments", "--jq", ".[] | {html_url, created_at, body}"], comments)
        self.checkout = self.worker(SAGE)
        self.linked = self.checkout / ".scratch/w"
        self.command("git", "worktree", "add", "-q", "--detach", self.linked, cwd=self.checkout)

    def run_record(self, checkout, run_id, status, step, tasks, domain, holder=None):
        state = json.loads((FIXTURES / "allocate/run-state.json").read_text())
        state.update(run_id=run_id, status=status, current_step_id=step)
        state["inputs"].update(task_ids=tasks, work_unit=f"{SAGE_FEATURE}:{tasks}", domain=domain, plan_revision=self.plan)
        directory = checkout / ".specify/workflows/runs" / run_id
        directory.mkdir(parents=True)
        (directory / "state.json").write_text(json.dumps(state))
        if holder:
            (directory / "holder").write_text(holder + "\n")

    def refuse_mathematical_start(self):
        (self.checkout / ".specify/integration.json").write_text(json.dumps({
            "version": "1.4.4", "integration_state_schema": 1, "installed_integrations": ["claude"],
            "integration_settings": {"claude": {"script": "sh", "invoke_separator": "-"}},
            "integration": "claude", "default_integration": "claude",
        }))
        refused = self.command(
            self.runner, "start", "--workflow", "research-task", "--feature", SAGE_FEATURE, "--tasks", "T002",
            "--plan-revision", self.plan, "--domain", "qual-corpus", "--authority", SAGE_AUTHORITY,
            "--allocation", "unsigned", "--holder", "chat-a", f"{SAGE_FEATURE}:T002", cwd=self.checkout, ok=False,
        )
        self.assertEqual((refused.returncode, refused.stdout), (1, ""), refused.stderr)
        return refused.stderr.strip().splitlines()[-1]

    def test_a_refused_start_is_recorded_in_the_lane_index(self):
        self.sage()
        self.run_record(self.checkout, COMPLETED, "completed", "complete-task", "T001", "qual-corpus")
        reason = self.refuse_mathematical_start()
        self.command(self.runner, "lanes", cwd=self.checkout)
        lanes = json.loads((self.checkout / ".specify/workflows/lanes.json").read_text())
        blocked = [entry for entry in lanes["."] if entry["work_unit"] == f"{SAGE_FEATURE}:T002"]
        self.assertEqual(
            [(entry["state"], entry["block"], entry.get("feature"), entry["tasks"]) for entry in blocked],
            [("blocked", reason, SAGE_FEATURE, "T002")],
            lanes,
        )

if __name__ == "__main__":
    unittest.main()
