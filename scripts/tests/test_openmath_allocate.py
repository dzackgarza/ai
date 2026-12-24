import base64
import json
import os
import shlex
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
SAGE_ISSUE = "https://github.com/dzackgarza/sage/issues/23"
QUAL = "dzackgarza/new-qual-site"
QUAL_FEATURE = "specs/200-reader-facing-editorial"
QUAL_BASE = "d6140f1632545d93cc064ae6100e118b2deb756b"
RESEARCH = "dzackgarza/research"
RESEARCH_FEATURE = "specs/797-coble-relative-moduli"
RESEARCH_REVISION = "4cc0b135a98e6207021e772fa8cf54f67a946270"
RESEARCH_AUTHORITY = (
    "https://github.com/dzackgarza/research/issues/797#issuecomment-7457686517"
)
STATEMENT, STATEMENT_CHECKOUT = "d83af3d9", ".scratch/wt666"
SOLUTION_MODULE, BUDGET = "LeanCategories.CobleResearch.OneNodeBoundary.Solution", "6"
STATEMENT_INPUTS = {
    "work_unit": f"{RESEARCH_FEATURE}:T001:statement",
    "authority": f"https://github.com/dzackgarza/research/blob/{RESEARCH_REVISION}/{RESEARCH_FEATURE}/tasks.md#l7",
    "lean_project": "/workspace/nucleus/work/projects/p-9fcb4ed7f4b64e008de2ee29a7197bf4/gitclones/lean-categories",
    "statement_module": "LeanCategories.CobleResearch.OneNodeBoundary",
    "proposition": "CobleResearch.OneNodeBoundary.boundedness",
}
COMPLETED, EXHAUSTED, HELD = "1c0e5a11", "2e7ba5ed", "3a9d41c2"
PREFIX = "git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && cd ~/repo/{} && "
FIRST_UNCOVERED = "corpus/collections/SRC-AGX-VARIETIES-PROBLEMS/P-AGXVARDENSEOPEN.md"


class AllocateTest(unittest.TestCase):
    def setUp(self):
        self.home = Path(
            self.enterContext(
                tempfile.TemporaryDirectory(prefix="openmath-allocate-test-")
            )
        )
        source = Path(__file__).resolve().parents[2]
        shared = self.home / "ai"
        (shared / "scripts").mkdir(parents=True)
        (shared / "spec-kit/workflows").mkdir(parents=True)
        self.runner = shared / "scripts/speckit-flow"
        for name in ("speckit-flow", "lean_statement.py", "lean_actions.py"):
            shutil.copy2(source / "scripts" / name, shared / "scripts" / name)
        for name in (
            "git-stage.py",
            "pyproject.toml",
            "uv.lock",
            "research-task.yml",
            "research-plan.yml",
            "writing.yml",
            "source-transfer.yml",
            "mathematical-monograph.yml",
        ):
            shutil.copy2(
                source / "spec-kit/workflows" / name,
                shared / "spec-kit/workflows" / name,
            )
        binary = shared / "spec-kit/workflows/formal/.lake/build/bin/flow"
        binary.parent.mkdir(parents=True)
        binary.symlink_to(source / "spec-kit/workflows/formal/.lake/build/bin/flow")
        shutil.copy2(source / "spec-kit/workflows/formal/manifest.json", shared / "spec-kit/workflows/formal")
        self.key = self.home / ".local/state/speckit-review/authority"
        self.key.parent.mkdir(parents=True)
        subprocess.run(
            ["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", str(self.key)],
            check=True,
        )
        (self.home / ".gitconfig").write_text(
            "[user]\n\tname = Allocation fixture\n\temail = fixture@example.invalid\n"
        )
        self.env = {
            **os.environ,
            "HOME": str(self.home),
            "GIT_CONFIG_GLOBAL": str(self.home / ".gitconfig"),
            "GIT_CONFIG_SYSTEM": "/dev/null",
            "PATH": f"{self.home / 'bin'}{os.pathsep}{os.environ['PATH']}",
            "UV_CACHE_DIR": subprocess.check_output(
                ["uv", "cache", "dir"], text=True
            ).strip(),
            "UV_PYTHON_INSTALL_DIR": subprocess.check_output(
                ["uv", "python", "dir"], text=True
            ).strip(),
        }
        self.env.pop("SPECIFY_INIT_DIR", None)
        for name in (
            "GIT_INDEX_FILE",
            "SPECKIT_GIT_RUN",
            "SPECKIT_GIT_STEP",
            "SPECKIT_COMMIT_MESSAGE_FILE",
        ):
            self.env.pop(name, None)
        (self.home / "bin").mkdir()
        self.answers = {"itree": {}, "gh": {}}
        self.cycle = self.home / "cycle"
        self.cycle.mkdir()
        self.snapshot = self.cycle / "openmath-lanes.json"

    def answer(self, program, arguments, path):
        if program == "itree" and arguments[0] == "next":
            issue = json.loads(path.read_text())
            tree = self.home / (arguments[1].replace("/", "-") + "-tree.json")
            tree.write_text(json.dumps({
                "issue": {"id": 1, "title": "Assigned work", "state": "open", **issue},
                "children": [],
            }))
            self.answers[program][json.dumps(["tree", arguments[1], "--json"])] = str(tree)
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
        result = subprocess.run(
            list(map(str, args)),
            cwd=cwd,
            env=self.env,
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            timeout=60,
        )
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
            config.write(
                f'[url "{origin}"]\n\tinsteadOf = https://github.com/{name}.git\n'
            )
        return approved, origin

    def publish_origin(self, approved, origin):
        origin.parent.mkdir(parents=True, exist_ok=True)
        self.command("git", "clone", "-q", "--bare", approved, origin, cwd=self.home)

    def worker(self, name):
        checkout = self.home / "repo" / name.split("/")[1]
        self.command(
            "git",
            "clone",
            "-q",
            f"https://github.com/{name}.git",
            checkout,
            cwd=self.home,
        )
        return checkout

    def sage(self, tasks=FIXTURES / "allocate/tasks.md", acceptance=lambda body: body):
        files = {
            f"{SAGE_FEATURE}/{name}": (FIXTURES / "allocate" / name).read_text()
            for name in ("spec.md", "plan.md")
        }
        files[f"{SAGE_FEATURE}/tasks.md"] = tasks.read_text()
        files["AGENTS.md"] = (FIXTURES / "allocate/AGENTS.md").read_text()
        files[".specify/memory/constitution.md"] = (
            FIXTURES / "allocate/constitution.md"
        ).read_text()
        approved, origin = self.repository(SAGE, "develop", files)
        self.plan = self.command(
            "git", "rev-parse", "HEAD", cwd=approved
        ).stdout.strip()
        tasks = approved / SAGE_FEATURE / "tasks.md"
        tasks.write_text(tasks.read_text().replace("- [ ] T001 ", "- [x] T001 "))
        self.command("git", "commit", "-qam", "Complete T001", cwd=approved)
        self.publish_origin(approved, origin)
        comments = self.home / "sage-comments.ndjson"
        comments.write_text(
            "".join(
                json.dumps(
                    {
                        **comment,
                        "body": acceptance(comment["body"])
                        if comment["html_url"] == SAGE_AUTHORITY
                        else comment["body"],
                    }
                )
                + "\n"
                for comment in map(
                    json.loads,
                    (FIXTURES / "allocate/comments.ndjson")
                    .read_text()
                    .replace(SAGE_REVISION, self.plan)
                    .splitlines(),
                )
            )
        )
        self.answer(
            "itree", ["next", SAGE, "--json"], FIXTURES / "allocate/itree-next.json"
        )
        self.answer(
            "gh",
            [
                "api",
                "--paginate",
                f"repos/{SAGE}/issues/23/comments",
                "--jq",
                ".[] | {html_url, created_at, body}",
            ],
            comments,
        )
        self.checkout = self.worker(SAGE)
        self.linked = self.checkout / ".scratch/w"
        self.command(
            "git", "worktree", "add", "-q", "--detach", self.linked, cwd=self.checkout
        )

    def run_record(self, checkout, run_id, status, step, tasks, domain, holder=None):
        state = json.loads((FIXTURES / "allocate/run-state.json").read_text())
        state.update(run_id=run_id, status=status, current_step_id=step)
        state["inputs"].update(
            task_ids=tasks,
            work_unit=f"{SAGE_FEATURE}:{tasks}",
            domain=domain,
            plan_revision=self.plan,
        )
        directory = checkout / ".specify/workflows/runs" / run_id
        directory.mkdir(parents=True)
        (directory / "state.json").write_text(json.dumps(state))
        if holder:
            (directory / "holder").write_text(holder + "\n")

    def publish(self, repository, checkout):
        self.command(self.runner, "lanes", cwd=checkout)
        index = checkout / ".specify/workflows"
        self.snapshot.write_text(
            json.dumps(
                {
                    repository: {
                        "chats": [
                            {
                                "chat": "chat-a",
                                "state": "idle",
                                "queued": [],
                                "model": "gpt-5.5",
                            }
                        ],
                        "lanes": json.loads((index / "lanes.json").read_text()),
                        "bindings": json.loads((index / "bindings.json").read_text()),
                        "reclaim": None,
                        "disk": None,
                    }
                }
            )
        )

    def allocate(self, *args, ok=True):
        return self.command(
            self.runner,
            "allocate",
            "--lanes",
            self.snapshot,
            *args,
            cwd=self.home,
            ok=ok,
        )

    def allocations(self):
        return json.loads((self.cycle / "allocations.json").read_text())

    def signed_binding(self, allocation):
        receipt = json.loads(base64.urlsafe_b64decode(allocation))
        signers = self.home / "signers"
        signers.write_text(
            "speckit-research-review "
            + " ".join(self.key.with_suffix(".pub").read_text().split()[:2])
            + "\n"
        )
        signature = self.home / "signature"
        signature.write_text(receipt["signature"])
        verified = subprocess.run(
            [
                "ssh-keygen",
                "-Y",
                "verify",
                "-f",
                str(signers),
                "-I",
                "speckit-research-review",
                "-n",
                "speckit-research-review",
                "-s",
                str(signature),
            ],
            input=receipt["payload"],
            capture_output=True,
            text=True,
        )
        self.assertEqual(verified.returncode, 0, verified.stderr)
        return json.loads(receipt["payload"])

    def test_the_next_task_after_a_completed_run_starts_in_the_checkout_of_its_exhausted_run(
        self,
    ):
        self.sage()
        self.run_record(
            self.checkout,
            COMPLETED,
            "completed",
            "complete-task",
            "T001",
            "research-infrastructure",
        )
        self.run_record(
            self.linked,
            EXHAUSTED,
            "failed",
            "task-not-complete-failure",
            "T002",
            "research-infrastructure",
        )
        self.publish(SAGE, self.checkout)
        self.allocate()
        self.assertEqual(self.allocations()[SAGE]["state"], "ready", self.allocations())
        line = self.allocate(SAGE, "--holder", "chat-a").stdout
        prefix = PREFIX.format(".scratch/w")
        self.assertTrue(line.startswith(prefix), line)
        self.assertEqual(line.count("\n"), 1, line)
        words = shlex.split(line.removeprefix(prefix))
        allocation = words.pop(words.index("--allocation") + 1)
        self.assertEqual(
            words,
            [
                "speckit-flow",
                "start",
                "--workflow",
                "research-task",
                "--feature",
                SAGE_FEATURE,
                "--tasks",
                "T002",
                "--plan-revision",
                self.plan,
                "--domain",
                "research-infrastructure",
                "--authority",
                SAGE_AUTHORITY,
                "--allocation",
                "--supersede",
                EXHAUSTED,
                "--holder",
                "chat-a",
                f"{SAGE_FEATURE}:T002",
            ],
        )
        self.assertEqual(
            self.signed_binding(allocation),
            {
                "kind": "allocation",
                "binding": {
                    "repository": SAGE,
                    "role": "task",
                    "work_unit": f"{SAGE_FEATURE}:T002",
                    "feature": SAGE_FEATURE,
                    "domain": "research-infrastructure",
                    "authority": SAGE_AUTHORITY,
                    "tasks": ["T002"],
                    "plan_revision": self.plan,
                },
            },
        )

    def test_an_open_run_of_the_first_candidate_holds_the_only_start(self):
        self.sage()
        self.run_record(
            self.checkout,
            COMPLETED,
            "completed",
            "complete-task",
            "T001",
            "research-infrastructure",
        )
        self.run_record(
            self.checkout,
            HELD,
            "paused",
            "execute-task",
            "T002",
            "research-infrastructure",
            holder="chat-b",
        )
        self.publish(SAGE, self.checkout)
        self.allocate()
        entry = self.allocations()[SAGE]
        self.assertEqual(
            (entry["state"], entry["reason"], entry["held_by"]),
            (
                "not_ready",
                f"an open run holds {SAGE_FEATURE}:T002",
                [
                    {
                        "checkout": ".",
                        "run_id": HELD,
                        "work_unit": f"{SAGE_FEATURE}:T002",
                        "state": "paused",
                        "holder": "chat-b",
                    }
                ],
            ),
            entry,
        )
        refused = self.allocate(SAGE, "--holder", "chat-a", ok=False)
        self.assertEqual((refused.returncode, refused.stdout), (1, ""), refused.stderr)

    def independent_tasks(self):
        tasks = self.home / "independent-tasks.md"
        tasks.write_text(
            (FIXTURES / "allocate/tasks.md")
            .read_text()
            .replace("**After:** T001–T002.", "**After:** T001.")
        )
        self.sage(tasks)
        self.run_record(
            self.checkout,
            COMPLETED,
            "completed",
            "complete-task",
            "T001",
            "research-infrastructure",
        )

    def test_refused_head_prevents_later_independent_start(self):
        self.independent_tasks()
        self.refuse_task_start("research-infrastructure")
        self.publish(SAGE, self.checkout)
        self.allocate()
        entry = self.allocations()[SAGE]
        self.assertEqual(entry["state"], "not_ready", entry)
        self.assertEqual(entry["head"]["task"], "T002")
        self.assertIn("refused", entry)
        self.assertNotIn("action", entry)
        self.assertNotEqual(self.allocate(SAGE, "--holder", "chat-a", ok=False).returncode, 0)

    def test_held_head_prevents_later_independent_start(self):
        self.independent_tasks()
        self.run_record(
            self.checkout,
            HELD,
            "paused",
            "execute-task",
            "T002",
            "research-infrastructure",
            holder="chat-b",
        )
        self.publish(SAGE, self.checkout)
        self.allocate()
        entry = self.allocations()[SAGE]
        self.assertEqual(entry["state"], "not_ready", entry)
        self.assertEqual(entry["head"]["task"], "T002")
        self.assertIn("held_by", entry)
        self.assertNotIn("action", entry)
        self.assertNotEqual(self.allocate(SAGE, "--holder", "chat-a", ok=False).returncode, 0)

    def unplanned_issue(self, lanes):
        repository = "dzackgarza/sage-extensions"
        issue = "https://github.com/dzackgarza/sage-extensions/issues/288"
        approved, origin = self.repository(
            repository,
            "main",
            {
                "specs/001-cas-native-prerequisites/spec.md": "Authority: [#1](https://github.com/dzackgarza/sage-extensions/issues/1)\n",
                "specs/001-cas-native-prerequisites/tasks.md": "- [ ] T001 Prerequisite\n",
            },
        )
        self.publish_origin(approved, origin)
        selected = self.home / "selected.json"
        selected.write_text(json.dumps({"number": 288, "html_url": issue}))
        self.answer("itree", ["next", repository, "--json"], selected)
        self.snapshot.write_text(
            json.dumps(
                {
                    repository: {
                        "chats": [],
                        "lanes": lanes,
                        "bindings": {},
                        "reclaim": None,
                        "disk": None,
                    }
                }
            )
        )
        self.allocate()
        return repository, issue, self.allocations()[repository]

    def test_an_issue_that_no_feature_owns_starts_its_owner_workflow(self):
        repository, issue, entry = self.unplanned_issue({})
        self.assertEqual(
            entry,
            {
                "state": "ready",
                "issue": issue,
                "head": {"issue": issue, "feature": "", "task": "", "artifact": "", "run_ids": []},
                "action": {"kind": "issue", "checkout": "."},
            },
        )
        line = self.allocate(repository, "--holder", "chat-a").stdout
        self.assertEqual(
            line.strip(),
            PREFIX.format(".")
            + "speckit-flow start --workflow owner-sdd --commission-first --holder chat-a 'dzackgarza/sage-extensions#288'",
        )
        self.assertEqual(self.allocations()[repository]["started"], "chat-a")

    def test_an_open_run_of_an_issue_that_no_feature_owns_holds_it(self):
        run = {
            "feature": "",
            "run_id": "fd103498",
            "state": "stalled",
            "status": "paused",
            "step": "isolate-root-cause",
            "tasks": "",
            "holder": "chat-b",
            "updated": "2026-12-18T10:10:00+00:00",
            "work_unit": "dzackgarza/sage-extensions#288",
            "workflow": "systemic-investigation",
        }
        repository, issue, entry = self.unplanned_issue({".scratch/lane": [run]})
        self.assertEqual(
            entry,
            {
                "state": "not_ready",
                "issue": issue,
                "head": {"issue": issue, "feature": "", "task": "", "artifact": "", "run_ids": ["fd103498"]},
                "reason": "an open run holds dzackgarza/sage-extensions#288",
                "held_by": [
                    {
                        "checkout": ".scratch/lane",
                        "run_id": "fd103498",
                        "work_unit": "dzackgarza/sage-extensions#288",
                        "state": "stalled",
                        "holder": "chat-b",
                    }
                ],
            },
        )

    def test_a_feature_with_no_run_takes_its_domain_from_the_planning_acceptance(
        self,
    ):
        self.sage(
            acceptance=lambda body: body + "\n\nDomain: `research-infrastructure`\n"
        )
        (self.checkout / ".specify/workflows/runs").mkdir(parents=True)
        self.publish(SAGE, self.checkout)
        self.allocate()
        entry = self.allocations()[SAGE]
        self.assertEqual(entry["state"], "ready", entry)
        self.assertEqual(
            (entry["action"]["task"], entry["action"]["domain"]),
            ("T002", "research-infrastructure"),
            entry,
        )

    def test_a_missing_planning_acceptance_is_named_before_a_missing_domain(self):
        self.sage(acceptance=lambda body: body.replace("— ACCEPT", "— pending"))
        (self.checkout / ".specify/workflows/runs").mkdir(parents=True)
        self.publish(SAGE, self.checkout)
        self.allocate()
        entry = self.allocations()[SAGE]
        self.assertEqual(
            (entry["state"], entry["reason"]),
            (
                "not_ready",
                f"{SAGE_ISSUE} has no comment with the heading Independent planning review — ACCEPT",
            ),
            entry,
        )

    def test_missing_current_plan_requires_reconciliation_before_handoff(self):
        repository = "dzackgarza/lean-categories"
        feature = "specs/001-catalogue-inputs-for-the-cas"
        issue = "https://github.com/dzackgarza/lean-categories/issues/248"
        authority = issue + "#issuecomment-7542542185"
        approved, origin = self.repository(
            repository,
            "wt248-native-recovery",
            {
                f"{feature}/spec.md": f"Authority: [#248]({issue})\n",
                f"{feature}/plan.md": "# Accepted plan\n",
                f"{feature}/tasks.md": "- [ ] T364 Recovery\n- [ ] T349 Observer\n",
            },
        )
        plan = self.command("git", "rev-parse", "HEAD", cwd=approved).stdout.strip()
        self.publish_origin(approved, origin)
        empty = self.command("git", "mktree", cwd=approved).stdout.strip()
        main = self.command(
            "git",
            "commit-tree",
            empty,
            "-m",
            "Default without the feature",
            cwd=approved,
        ).stdout.strip()
        self.command(
            "git", "push", "-q", origin, f"{main}:refs/heads/main", cwd=approved
        )
        self.command("git", "symbolic-ref", "HEAD", "refs/heads/main", cwd=origin)
        checkout = self.worker(repository)
        linked = checkout / ".scratch/wt248-native-recovery"
        self.command(
            "git", "worktree", "add", "-q", "--detach", linked, plan, cwd=checkout
        )
        run_id = "b5b62390"
        state = json.loads((FIXTURES / "allocate/run-state.json").read_text())
        state.update(
            run_id=run_id, status="paused", current_step_id="await-result-review"
        )
        state["inputs"].update(
            work_unit=f"{feature}:T364",
            feature_directory=feature,
            task_ids="T364",
            plan_revision=plan,
            plan_authority=authority,
        )
        directory = linked / ".specify/workflows/runs" / run_id
        directory.mkdir(parents=True)
        (directory / "state.json").write_text(json.dumps(state))
        os.utime(directory / "state.json", (1, 1))
        selected = self.home / "selected.json"
        selected.write_text(json.dumps({"number": 248, "html_url": issue}))
        self.answer("itree", ["next", repository, "--json"], selected)
        comments = self.home / "comments.ndjson"
        comments.write_text(
            json.dumps(
                {
                    "html_url": authority,
                    "created_at": "2026-11-01T00:00:00Z",
                    "body": f"## Independent final plan review — ACCEPT\n\nReview `a71fb0aa44c546e99020cc8e5e7a1a70`, candidate `{plan}`, native run `895a3bba`.\n\nVerdict: `accepted`; findings: none.",
                }
            )
            + "\n"
        )
        self.answer(
            "gh",
            [
                "api",
                "--paginate",
                f"repos/{repository}/issues/248/comments",
                "--jq",
                ".[] | {html_url, created_at, body}",
            ],
            comments,
        )
        self.command(self.runner, "lanes", cwd=linked)
        self.publish(repository, checkout)
        self.allocate()
        entry = self.allocations()[repository]
        self.assertEqual((entry["state"], entry["repair"]), ("not_ready", "planning"))
        self.assertNotIn("action", entry)
        self.assertEqual(entry["head"]["run_ids"], [])

    def lean_categories(self):
        fixture = FIXTURES / "allocate-order"
        lean = "dzackgarza/lean-categories"
        first = "specs/001-catalogue-inputs-for-the-cas"
        fifth = "specs/005-catalogue-foundation-and-release"
        approved, origin = self.repository(
            lean,
            "main",
            {
                f"{first}/spec.md": "Authority: [#248](https://github.com/dzackgarza/lean-categories/issues/248)\n",
                f"{first}/plan.md": "# Accepted plan\n",
                f"{first}/tasks.md": (fixture / "lean-001-tasks.md").read_text(),
                f"{fifth}/spec.md": "Authority: [#30](https://github.com/dzackgarza/lean-categories/issues/30)\n",
                f"{fifth}/plan.md": "# Plan\n",
                f"{fifth}/tasks.md": (fixture / "lean-005-tasks.md").read_text(),
                "specs/002-foundational-corpus-sweeps/tasks.md": (
                    fixture / "lean-002-tasks.md"
                ).read_text(),
            },
        )
        self.publish_origin(approved, origin)
        selected = self.home / "lean-selected.json"
        selected.write_text(
            json.dumps(
                {
                    "number": 30,
                    "html_url": "https://github.com/dzackgarza/lean-categories/issues/30",
                }
            )
        )
        self.answer("itree", ["next", lean, "--json"], selected)

    def test_a_late_checked_task_requires_repair_before_any_handoff(self):
        self.lean_categories()
        lean = "dzackgarza/lean-categories"
        first = "specs/001-catalogue-inputs-for-the-cas"

        def unheld(run_id, task):
            return {
                "feature": first,
                "run_id": run_id,
                "state": "paused",
                "status": "paused",
                "step": "execute-task",
                "tasks": task,
                "updated": "2026-12-01T00:00:00+00:00",
                "work_unit": f"{first}:{task}",
                "workflow": "research-task",
            }

        lanes = {".": [unheld("49a00349", "T349"), unheld("64a00364", "T364")]}
        self.snapshot.write_text(
            json.dumps(
                {
                    lean: {
                        "chats": [],
                        "lanes": lanes,
                        "bindings": {},
                        "reclaim": None,
                        "disk": None,
                    }
                }
            )
        )
        self.allocate()
        entry = self.allocations()[lean]
        self.assertEqual((entry["state"], entry["repair"]), ("not_ready", "planning"))
        self.assertIn("Checked after an unfinished task", entry["reason"])
        self.assertNotIn("action", entry)

    def test_historical_holes_and_conflicting_assignments_require_repair(self):
        fixture = FIXTURES / "allocate-order"
        self.snapshot.write_bytes((fixture / "openmath-lanes.json").read_bytes())
        self.lean_categories()
        lean = "dzackgarza/lean-categories"
        first = "specs/001-catalogue-inputs-for-the-cas"
        leaf = "dzackgarza/lean-cas-dsl-leaf-contracts"
        feature = "specs/001-released-contract-v2"
        leaf_tasks = self.home / "leaf-tasks.md"
        leaf_tasks.write_text(
            "# Tasks: Released contract, protocol 2\n\n"
            "## Execution order\n\n"
            "- [ ] T005 Implement the typed manifest.\n"
        )
        approved, origin = self.repository(
            leaf,
            "main",
            {
                f"{feature}/spec.md": "Authority: [#1](https://github.com/dzackgarza/lean-cas-dsl-leaf-contracts/issues/1)\n",
                f"{feature}/plan.md": "# Accepted plan\n",
                f"{feature}/tasks.md": leaf_tasks.read_text(),
            },
        )
        self.publish_origin(approved, origin)
        selected = self.home / "leaf-selected.json"
        selected.write_text(
            json.dumps(
                {
                    "number": 1,
                    "html_url": "https://github.com/dzackgarza/lean-cas-dsl-leaf-contracts/issues/1",
                }
            )
        )
        self.answer("itree", ["next", leaf, "--json"], selected)
        comments = self.home / "leaf-comments.ndjson"
        comments.write_text(
            json.dumps(
                {
                    "html_url": f"https://github.com/{leaf}/issues/1#issuecomment-1",
                    "created_at": "2026-12-01T00:00:00Z",
                    "body": "### Independent planning review — ACCEPT\n\n"
                    "Reviewed revision: `363ba47a39d73fa9a707e04c88dfbbdb41f957c6`\n\nDomain: `research-contract`\n",
                }
            )
            + "\n"
        )
        self.answer(
            "gh",
            ["api", "--paginate", f"repos/{leaf}/issues/1/comments", "--jq", ".[] | {html_url, created_at, body}"],
            comments,
        )
        self.allocate()
        entries = self.allocations()
        for repository in (lean, leaf):
            entry = entries[repository]
            self.assertEqual((entry["state"], entry["repair"]), ("not_ready", "planning"), entry)
            self.assertNotIn("action", entry)
        self.assertIn("Checked after an unfinished task", entries[lean]["reason"])
        self.assertIn(f"{feature}:T005", entries[leaf]["reason"])

    def test_an_itree_diagnostic_on_stdout_is_the_tree_error_reason(self):
        forest = FIXTURES / "allocate-tree/itree-next-forest.txt"
        stub = self.home / "bin/itree"
        stub.write_text(
            "#!/usr/bin/env python3\nimport sys\n"
            f"sys.stdout.write(open({str(forest)!r}).read())\nsys.exit(2)\n"
        )
        stub.chmod(0o755)
        lean = "dzackgarza/lean-categories"
        self.snapshot.write_text(
            json.dumps(
                {
                    lean: {
                        "chats": [],
                        "lanes": {},
                        "bindings": {},
                        "reclaim": None,
                        "disk": None,
                    }
                }
            )
        )
        self.allocate()
        self.assertEqual(
            self.allocations()[lean],
            {"state": "tree_error", "reason": forest.read_text().strip()},
        )

    def test_itree_rejects_a_prerequisite_after_the_unit_that_needs_it(self):
        self.sage(FIXTURES / "allocate-order/sage-ready-tasks.md")
        self.run_record(
            self.checkout,
            COMPLETED,
            "completed",
            "complete-task",
            "T001",
            "research-infrastructure",
        )
        self.publish(SAGE, self.checkout)
        self.allocate()
        entry = self.allocations()[SAGE]
        self.assertEqual((entry["state"], entry["repair"]), ("not_ready", "planning"))
        self.assertIn("Execution order cycle", entry["reason"])
        self.assertNotIn("action", entry)

    def test_a_cycle_starts_a_feature_once(self):
        self.sage()
        self.run_record(
            self.checkout,
            COMPLETED,
            "completed",
            "complete-task",
            "T001",
            "research-infrastructure",
        )
        self.publish(SAGE, self.checkout)
        self.allocate()
        self.allocate(SAGE, "--holder", "chat-a")
        recorded = self.allocations()
        self.assertEqual(recorded[SAGE]["started"], "chat-a", recorded)
        again = self.allocate(SAGE, "--holder", "chat-b", ok=False)
        self.assertEqual((again.returncode, again.stdout), (1, ""), again.stderr)
        repeated = self.allocate(ok=False)
        self.assertEqual(
            (repeated.returncode, repeated.stdout), (1, ""), repeated.stderr
        )
        self.assertEqual(self.allocations(), recorded)

    def test_recorded_domains_that_disagree_stop_the_feature(self):
        self.sage()
        self.run_record(
            self.checkout,
            COMPLETED,
            "completed",
            "complete-task",
            "T001",
            "research-infrastructure",
        )
        self.run_record(
            self.linked,
            EXHAUSTED,
            "failed",
            "task-not-complete-failure",
            "T002",
            "software",
        )
        self.publish(SAGE, self.checkout)
        self.allocate()
        entry = self.allocations()[SAGE]
        self.assertEqual(
            (entry["state"], entry["issue"], entry["domains"]),
            (
                "not_ready",
                SAGE_ISSUE,
                {"research-infrastructure": [COMPLETED], "software": [EXHAUSTED]},
            ),
            entry,
        )

    def integrate(self, checkout):
        (checkout / ".specify/integration.json").write_text(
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

    def refuse_task_start(self, domain):
        self.integrate(self.checkout)
        refused = self.command(
            self.runner,
            "start",
            "--workflow",
            "research-task",
            "--feature",
            SAGE_FEATURE,
            "--tasks",
            "T002",
            "--plan-revision",
            self.plan,
            "--domain",
            domain,
            "--authority",
            SAGE_AUTHORITY,
            "--allocation",
            "unsigned",
            "--holder",
            "chat-a",
            f"{SAGE_FEATURE}:T002",
            cwd=self.checkout,
            ok=False,
        )
        self.assertEqual((refused.returncode, refused.stdout), (1, ""), refused.stderr)
        return refused.stderr.strip().splitlines()[-1]

    def test_a_refused_start_is_recorded_in_the_lane_index(self):
        self.sage()
        self.run_record(
            self.checkout,
            COMPLETED,
            "completed",
            "complete-task",
            "T001",
            "qual-corpus",
        )
        reason = self.refuse_task_start("qual-corpus")
        self.command(self.runner, "lanes", cwd=self.checkout)
        lanes = json.loads(
            (self.checkout / ".specify/workflows/lanes.json").read_text()
        )
        blocked = [
            entry
            for entry in lanes["."]
            if entry["work_unit"] == f"{SAGE_FEATURE}:T002"
        ]
        self.assertEqual(
            [
                (entry["state"], entry["block"], entry.get("feature"), entry["tasks"])
                for entry in blocked
            ],
            [("blocked", reason, SAGE_FEATURE, "T002")],
            lanes,
        )

    def test_a_refused_start_is_not_allocated_again(self):
        checkout = self.research()
        self.completed_statement_run(checkout, recorded=True)
        statement_checkout = checkout / STATEMENT_CHECKOUT
        self.integrate(statement_checkout)
        refused = self.command(
            self.runner,
            "start",
            "--workflow",
            "research-task",
            "--feature",
            RESEARCH_FEATURE,
            "--tasks",
            "T001",
            "--plan-revision",
            self.plan,
            "--domain",
            "mathematical-research",
            "--authority",
            RESEARCH_AUTHORITY,
            "--allocation",
            "unsigned",
            "--statement-run",
            STATEMENT,
            "--solution-module",
            SOLUTION_MODULE,
            "--budget",
            BUDGET,
            "--holder",
            "chat-a",
            f"{RESEARCH_FEATURE}:T001",
            cwd=statement_checkout,
            ok=False,
        )
        self.assertEqual((refused.returncode, refused.stdout), (1, ""), refused.stderr)
        reason = refused.stderr.strip().splitlines()[-1]
        self.publish(RESEARCH, checkout)
        self.allocate()
        entry = self.allocations()[RESEARCH]
        self.assertEqual(
            (
                entry["state"],
                entry["refused"]["checkout"],
                entry["refused"]["work_unit"],
                entry["refused"]["block"],
            ),
            ("not_ready", STATEMENT_CHECKOUT, f"{RESEARCH_FEATURE}:T001", reason),
            entry,
        )
        runs = statement_checkout / ".specify/workflows/runs"
        replacement = json.loads((runs / STATEMENT / "state.json").read_text())
        replacement["run_id"] = COMPLETED
        replacement["inputs"]["supersedes"] = STATEMENT
        (runs / COMPLETED).mkdir()
        (runs / COMPLETED / "state.json").write_text(json.dumps(replacement))
        self.cycle = self.home / "replacement"
        self.cycle.mkdir()
        self.snapshot = self.cycle / "openmath-lanes.json"
        self.publish(RESEARCH, checkout)
        self.allocate()
        entry = self.allocations()[RESEARCH]
        self.assertEqual(entry["state"], "ready", entry)
        self.assertEqual(entry["action"]["statement_run"], COMPLETED, entry)

    def test_independent_work_continues_during_environment_failure(self):
        self.sage()
        self.run_record(
            self.checkout,
            COMPLETED,
            "completed",
            "complete-task",
            "T001",
            "qual-corpus",
        )
        reason = self.refuse_task_start("qual-corpus")
        self.publish(SAGE, self.checkout)
        sage_snapshot = json.loads(self.snapshot.read_text())[SAGE]
        second = "dzackgarza/sage-extensions"
        second_issue = f"https://github.com/{second}/issues/24"

        def second_text(name):
            return (
                (FIXTURES / "allocate" / name)
                .read_text()
                .replace("dzackgarza/sage/issues/23", f"{second}/issues/24")
                .replace("[#23]", "[#24]")
            )

        files = {
            f"{SAGE_FEATURE}/{name}": second_text(name)
            for name in ("spec.md", "plan.md", "tasks.md")
        }
        files["AGENTS.md"] = (FIXTURES / "allocate/AGENTS.md").read_text()
        files[".specify/memory/constitution.md"] = (
            FIXTURES / "allocate/constitution.md"
        ).read_text()
        approved, origin = self.repository(second, "develop", files)
        plan = self.command("git", "rev-parse", "HEAD", cwd=approved).stdout.strip()
        tasks = approved / SAGE_FEATURE / "tasks.md"
        tasks.write_text(tasks.read_text().replace("- [ ] T001 ", "- [x] T001 "))
        self.command("git", "commit", "-qam", "Complete T001", cwd=approved)
        self.publish_origin(approved, origin)
        comments = self.home / "second-comments.ndjson"
        comments.write_text(
            (FIXTURES / "allocate/comments.ndjson")
            .read_text()
            .replace(SAGE_REVISION, plan)
            .replace("dzackgarza/sage/issues/23", f"{second}/issues/24")
        )
        selected = self.home / "second-selected.json"
        selected.write_text(json.dumps({"number": 24, "html_url": second_issue}))
        self.answer("itree", ["next", second, "--json"], selected)
        self.answer(
            "gh",
            [
                "api",
                "--paginate",
                f"repos/{second}/issues/24/comments",
                "--jq",
                ".[] | {html_url, created_at, body}",
            ],
            comments,
        )
        checkout = self.worker(second)
        self.plan = plan
        self.run_record(
            checkout,
            COMPLETED,
            "completed",
            "complete-task",
            "T001",
            "research-infrastructure",
        )
        self.publish(second, checkout)
        second_snapshot = json.loads(self.snapshot.read_text())[second]
        self.snapshot.write_text(
            json.dumps({SAGE: sage_snapshot, second: second_snapshot})
        )
        self.allocate()
        entries = self.allocations()
        refused = entries[SAGE]
        self.assertEqual(
            (
                refused["state"],
                refused["refused"]["checkout"],
                refused["refused"]["work_unit"],
                refused["refused"]["block"],
            ),
            ("not_ready", ".", f"{SAGE_FEATURE}:T002", reason),
            refused,
        )
        self.assertEqual(entries[second]["state"], "ready", entries[second])
        line = self.allocate(second, "--holder", "chat-a").stdout
        self.assertTrue(line.startswith(PREFIX.format(".")), line)
        self.assertIn(f"{SAGE_FEATURE}:T002", line, line)

    def research(self):
        files = {
            f"{RESEARCH_FEATURE}/{name}": (
                FIXTURES / "allocate-statement" / name
            ).read_text()
            for name in ("spec.md", "plan.md", "tasks.md")
        }
        approved, origin = self.repository(RESEARCH, "main", files)
        self.plan = self.command(
            "git", "rev-parse", "HEAD", cwd=approved
        ).stdout.strip()
        self.publish_origin(approved, origin)
        comments = self.home / "research-comments.ndjson"
        comments.write_text(
            (FIXTURES / "allocate-statement/comments.ndjson")
            .read_text()
            .replace(RESEARCH_REVISION, self.plan)
        )
        self.answer(
            "itree",
            ["next", RESEARCH, "--json"],
            FIXTURES / "allocate-statement/itree-next.json",
        )
        self.answer(
            "gh",
            [
                "api",
                "--paginate",
                f"repos/{RESEARCH}/issues/797/comments",
                "--jq",
                ".[] | {html_url, created_at, body}",
            ],
            comments,
        )
        checkout = self.worker(RESEARCH)
        self.command(
            "git",
            "worktree",
            "add",
            "-q",
            "--detach",
            checkout / STATEMENT_CHECKOUT,
            cwd=checkout,
        )
        return checkout

    def completed_statement_run(self, checkout, recorded):
        state = json.loads(
            (FIXTURES / "allocate-statement/statement-state.json").read_text()
        )
        state.update(status="completed", current_step_id="")
        state["inputs"]["plan_revision"] = self.plan
        if recorded:
            assignment = {"solution_module": SOLUTION_MODULE, "budget": BUDGET}
            state["step_results"]["record-proof-assignment"] = {
                "type": "shell",
                "integration": None,
                "model": None,
                "options": {},
                "input": {},
                "status": "completed",
                "error": None,
                "output": {
                    "exit_code": 0,
                    "stdout": json.dumps(assignment) + "\n",
                    "stderr": "",
                    "data": assignment,
                },
            }
        directory = (
            checkout / STATEMENT_CHECKOUT / ".specify/workflows/runs" / STATEMENT
        )
        directory.mkdir(parents=True)
        (directory / "state.json").write_text(json.dumps(state))

    def test_a_mathematical_task_starts_on_its_completed_statement_run(self):
        checkout = self.research()
        self.completed_statement_run(checkout, recorded=True)
        self.publish(RESEARCH, checkout)
        self.allocate()
        self.assertEqual(
            self.allocations()[RESEARCH]["state"], "ready", self.allocations()
        )
        line = self.allocate(RESEARCH, "--holder", "chat-a").stdout
        prefix = PREFIX.format(STATEMENT_CHECKOUT)
        self.assertTrue(line.startswith(prefix), line)
        words = shlex.split(line.removeprefix(prefix))
        allocation = words.pop(words.index("--allocation") + 1)
        self.assertEqual(
            words,
            [
                "speckit-flow",
                "start",
                "--workflow",
                "research-task",
                "--feature",
                RESEARCH_FEATURE,
                "--tasks",
                "T001",
                "--plan-revision",
                self.plan,
                "--domain",
                "mathematical-research",
                "--authority",
                RESEARCH_AUTHORITY,
                "--allocation",
                "--statement-run",
                STATEMENT,
                "--solution-module",
                SOLUTION_MODULE,
                "--budget",
                BUDGET,
                "--holder",
                "chat-a",
                f"{RESEARCH_FEATURE}:T001",
            ],
        )
        self.assertEqual(
            self.signed_binding(allocation),
            {
                "kind": "allocation",
                "binding": {
                    "repository": RESEARCH,
                    "role": "task",
                    "work_unit": f"{RESEARCH_FEATURE}:T001",
                    "feature": RESEARCH_FEATURE,
                    "domain": "mathematical-research",
                    "authority": RESEARCH_AUTHORITY,
                    "tasks": ["T001"],
                    "plan_revision": self.plan,
                },
            },
        )

    def test_a_producer_in_another_checkout_cannot_compete_for_the_same_proof(self):
        checkout = self.research()
        self.completed_statement_run(checkout, recorded=True)
        directory = Path(".specify/workflows/runs")
        original = checkout / STATEMENT_CHECKOUT / directory / STATEMENT / "state.json"
        second = json.loads(original.read_text())
        second["run_id"] = COMPLETED
        copy = checkout / directory / COMPLETED
        copy.mkdir(parents=True)
        (copy / "state.json").write_text(json.dumps(second))
        self.publish(RESEARCH, checkout)
        self.allocate()
        entry = self.allocations()[RESEARCH]
        self.assertEqual(entry["state"], "not_ready", entry)
        for producer in (STATEMENT, COMPLETED):
            self.assertIn(producer, json.dumps(entry))

    def test_the_receiver_rejects_changes_to_a_recorded_assignment(self):
        checkout = self.research()
        self.completed_statement_run(checkout, recorded=True)
        producer = checkout / STATEMENT_CHECKOUT
        self.integrate(producer)
        self.publish(RESEARCH, checkout)
        self.allocate()
        line = self.allocate(RESEARCH, "--holder", "chat-a").stdout
        command = shlex.split(line.removeprefix(PREFIX.format(STATEMENT_CHECKOUT)))
        self.assertEqual(command[0], "speckit-flow")
        for flag, value in (
            ("--solution-module", SOLUTION_MODULE + "Other"),
            ("--budget", "7"),
        ):
            with self.subTest(flag=flag):
                args = command[1:]
                args[args.index(flag) + 1] = value
                refused = self.command(self.runner, *args, cwd=producer, ok=False)
                self.assertNotEqual(refused.returncode, 0, refused)
                self.assertIn("solution module and budget must equal", refused.stderr)
                self.assertEqual(
                    [p.name for p in (producer / ".specify/workflows/runs").iterdir()],
                    [STATEMENT],
                )

    def test_a_statement_run_without_its_proof_assignment_does_not_start_the_task(self):
        checkout = self.research()
        self.completed_statement_run(checkout, recorded=False)
        self.publish(RESEARCH, checkout)
        self.allocate()
        entry = self.allocations()[RESEARCH]
        self.assertEqual(
            (entry["state"], entry.get("statement_runs")),
            (
                "not_ready",
                [
                    {
                        "checkout": STATEMENT_CHECKOUT,
                        "run_id": STATEMENT,
                        "workflow": "research-plan",
                        "feature": RESEARCH_FEATURE,
                        "tasks": "T001",
                        "domain": "mathematical-research",
                        "plan_revision": self.plan,
                        "status": "completed",
                        **STATEMENT_INPUTS,
                    }
                ],
            ),
            entry,
        )
        refused = self.allocate(RESEARCH, "--holder", "chat-a", ok=False)
        self.assertEqual((refused.returncode, refused.stdout), (1, ""), refused.stderr)

    def test_completed_legacy_statement_returns_to_its_producer(self):
        checkout = self.research()
        self.completed_statement_run(checkout, recorded=False)
        owner = checkout / STATEMENT_CHECKOUT
        directory = owner / ".specify/workflows/runs" / STATEMENT
        shutil.copy2(
            FIXTURES / "allocate-statement/statement-workflow.yml",
            directory / "workflow.yml",
        )
        self.integrate(owner)
        self.publish(RESEARCH, checkout)
        self.allocate()
        entry = self.allocations()[RESEARCH]
        self.assertEqual(entry["state"], "ready", entry)
        line = self.allocate(RESEARCH, "--holder", "chat-a").stdout
        prefix = PREFIX.format(STATEMENT_CHECKOUT)
        self.assertTrue(line.startswith(prefix), line)
        words = shlex.split(line.removeprefix(prefix))
        self.assertEqual(words[words.index("--workflow") + 1], "research-plan")
        self.assertEqual(words[words.index("--supersede") + 1], STATEMENT)
        self.assertEqual(words[-1], STATEMENT_INPUTS["work_unit"])
        binding = self.signed_binding(words[words.index("--allocation") + 1])
        self.assertEqual(binding["binding"]["role"], "planner")
        self.assertEqual(binding["binding"]["plan_revision"], self.plan)

    def test_the_statement_run_of_a_retired_statement_graph_is_superseded(self):
        checkout = self.research()
        state = json.loads(
            (FIXTURES / "allocate-statement/statement-state.json").read_text()
        )
        state["inputs"]["plan_revision"] = self.plan
        statement_checkout = checkout / STATEMENT_CHECKOUT
        directory = statement_checkout / ".specify/workflows/runs" / STATEMENT
        directory.mkdir(parents=True)
        (directory / "state.json").write_text(json.dumps(state))
        shutil.copy2(
            FIXTURES / "allocate-statement/statement-workflow.yml",
            directory / "workflow.yml",
        )
        self.integrate(statement_checkout)
        self.publish(RESEARCH, checkout)
        lanes = json.loads(self.snapshot.read_text())[RESEARCH]["lanes"][
            STATEMENT_CHECKOUT
        ]
        self.assertEqual(
            [(entry["run_id"], entry["state"]) for entry in lanes],
            [(STATEMENT, "retired_workflow")],
            lanes,
        )
        self.allocate()
        self.assertEqual(
            self.allocations()[RESEARCH]["state"], "ready", self.allocations()
        )
        line = self.allocate(RESEARCH, "--holder", "chat-a").stdout
        prefix = PREFIX.format(STATEMENT_CHECKOUT)
        self.assertTrue(line.startswith(prefix), line)
        words = shlex.split(line.removeprefix(prefix))
        allocation = words.pop(words.index("--allocation") + 1)
        self.assertEqual(
            words,
            [
                "speckit-flow",
                "start",
                "--workflow",
                "research-plan",
                "--feature",
                RESEARCH_FEATURE,
                "--tasks",
                "T001",
                "--plan-revision",
                self.plan,
                "--domain",
                "mathematical-research",
                "--authority",
                STATEMENT_INPUTS["authority"],
                "--allocation",
                "--lean-project",
                STATEMENT_INPUTS["lean_project"],
                "--statement-module",
                STATEMENT_INPUTS["statement_module"],
                "--proposition",
                STATEMENT_INPUTS["proposition"],
                "--supersede",
                STATEMENT,
                "--holder",
                "chat-a",
                STATEMENT_INPUTS["work_unit"],
            ],
        )
        self.assertEqual(
            self.signed_binding(allocation),
            {
                "kind": "allocation",
                "binding": {
                    "repository": RESEARCH,
                    "role": "planner",
                    "work_unit": STATEMENT_INPUTS["work_unit"],
                    "feature": RESEARCH_FEATURE,
                    "domain": "mathematical-research",
                    "authority": STATEMENT_INPUTS["authority"],
                    "tasks": ["T001"],
                    "plan_revision": self.plan,
                },
            },
        )

    def qual(self):
        artifacts = (FIXTURES / "allocate-writing/artifacts.txt").read_text().split()
        corpus, origin = self.repository(
            QUAL, "main", {path: "Fixture artifact.\n" for path in artifacts}
        )
        base_revision = self.command(
            "git", "rev-parse", "HEAD", cwd=corpus
        ).stdout.strip()
        for name in ("spec.md", "plan.md", "tasks.md"):
            text = (
                (FIXTURES / "allocate-writing" / name)
                .read_text()
                .replace(QUAL_BASE, base_revision)
            )
            (corpus / QUAL_FEATURE / name).parent.mkdir(parents=True, exist_ok=True)
            (corpus / QUAL_FEATURE / name).write_text(
                text.replace("- [ ] T001 ", "- [x] T001 ")
            )
        self.command("git", "add", ".", cwd=corpus)
        self.command(
            "git", "commit", "-qm", "Plan the reader-facing editorial", cwd=corpus
        )
        self.publish_origin(corpus, origin)
        self.answer(
            "itree",
            ["next", QUAL, "--json"],
            FIXTURES / "allocate-writing/itree-next.json",
        )
        checkout = self.worker(QUAL)
        template = json.loads(
            (FIXTURES / "allocate-writing/writing-state.json").read_text()
        )
        for run in json.loads(
            (FIXTURES / "allocate-writing/writing-runs.json").read_text()
        ):
            state = {
                **template,
                "run_id": run["run_id"],
                "inputs": {"work_unit": run["work_unit"]},
            }
            directory = checkout / ".specify/workflows/runs" / run["run_id"]
            directory.mkdir(parents=True)
            (directory / "state.json").write_text(json.dumps(state))
        return checkout, template

    def test_an_artifact_range_task_continues_with_the_writing_run_of_its_first_uncovered_artifact(
        self,
    ):
        checkout, _ = self.qual()
        plan = checkout / QUAL_FEATURE / "plan.md"
        original = plan.read_text()
        for workflow in ("writing", "source-transfer", "mathematical-monograph"):
            with self.subTest(workflow=workflow):
                self.cycle = self.home / f"cycle-{workflow}"
                self.cycle.mkdir()
                self.snapshot = self.cycle / "openmath-lanes.json"
                if workflow != "writing":
                    plan.write_text(
                        original.replace("`writing` workflow", f"`{workflow}` workflow")
                    )
                    self.command("git", "add", plan, cwd=checkout)
                    self.command(
                        "git",
                        "commit",
                        "-qm",
                        f"Select {workflow} for remaining artifacts",
                        cwd=checkout,
                    )
                    self.command("git", "push", "-q", "origin", "main", cwd=checkout)
                self.publish(QUAL, checkout)
                self.allocate()
                self.assertEqual(
                    self.allocations()[QUAL]["state"], "ready", self.allocations()
                )
                line = self.allocate(QUAL, "--holder", "chat-a").stdout
                self.assertEqual(
                    line,
                    PREFIX.format(".")
                    + shlex.join(
                        [
                            "speckit-flow",
                            "start",
                            "--workflow",
                            workflow,
                            "--holder",
                            "chat-a",
                            f"{QUAL_FEATURE}:T002:{FIRST_UNCOVERED}",
                        ]
                    )
                    + "\n",
                )

    def test_the_exhausted_writing_run_of_the_next_artifact_is_superseded(self):
        checkout, template = self.qual()
        state = {
            **template,
            "run_id": EXHAUSTED,
            "status": "failed",
            "current_step_id": "writing-not-complete-failure",
            "inputs": {"work_unit": f"{QUAL_FEATURE}:T002:{FIRST_UNCOVERED}"},
        }
        directory = checkout / ".specify/workflows/runs" / EXHAUSTED
        directory.mkdir(parents=True)
        (directory / "state.json").write_text(json.dumps(state))
        self.publish(QUAL, checkout)
        self.allocate()
        line = self.allocate(QUAL, "--holder", "chat-a").stdout
        self.assertEqual(
            line,
            PREFIX.format(".")
            + shlex.join(
                [
                    "speckit-flow",
                    "start",
                    "--workflow",
                    "writing",
                    "--supersede",
                    EXHAUSTED,
                    "--holder",
                    "chat-a",
                    f"{QUAL_FEATURE}:T002:{FIRST_UNCOVERED}",
                ]
            )
            + "\n",
        )


if __name__ == "__main__":
    unittest.main()
