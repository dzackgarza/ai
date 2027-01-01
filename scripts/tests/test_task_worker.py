"""Native task binding, an isolated OpenCode client and an offline completion source."""

import json
import os
import sys
import tempfile
import time
import unittest
import unittest.mock
from pathlib import Path

from task_fixture import REPOSITORY, TASKS, TaskFixture, with_milestone

CLERK = REPOSITORY / "spec-kit/workflows/clerk"
sys.path.insert(0, str(CLERK))
import task_worker


class MeterTests(unittest.TestCase):
    def test_host_bounds_provider_requests_and_rejects_overrun(self):
        mock = unittest.mock
        with tempfile.TemporaryDirectory() as tmp, \
                mock.patch.object(task_worker, "call", return_value="fixture-key"), \
                mock.patch.object(task_worker.http.client, "HTTPSConnection") as connect:
            response = connect.return_value.getresponse.return_value
            response.status = 200
            response.read.return_value = b'{"usage":{"completion_tokens":3}}'
            send = task_worker.provider("openmathos/fixture")
            path = Path(tmp) / "meter"
            meter = task_worker.Meter(path, 5)
            for requested, allowed in [(3, 3), (1000, 2)]:
                request = {"messages": [], "n": 7, "stream": True, "max_tokens": requested,
                           "model": "alternate"}
                if allowed == 3:
                    meter.generate(request, send)
                else:
                    with self.assertRaises(ValueError):
                        meter.generate(request, send)
                payload = json.loads(connect.return_value.request.call_args.args[2])
                self.assertEqual(payload, dict(messages=[], max_tokens=allowed, n=1,
                                               stream=False, model="fixture"))
            self.assertTrue(task_worker.Meter(path, 5).stopped.is_set())

    def test_restart_and_ambiguous_response(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "meter"
            task_worker.Meter(path, 10).generate({}, lambda req, cap: {
                "usage": {"completion_tokens": 4, "prompt_tokens": 1000,
                          "completion_tokens_details": {"reasoning_tokens": 3}}})
            second = task_worker.Meter(path, 10)
            self.assertEqual(second.remaining, 6)
            with self.assertRaises(KeyError):
                second.generate({}, lambda req, cap: {})
            with self.assertRaises(ValueError):
                task_worker.Meter(path, 10).generate({}, lambda *_: self.fail("double use"))

    def test_exact_cap(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "meter"
            meter = task_worker.Meter(path, 7)
            meter.generate({}, lambda req, cap: {"usage": {"completion_tokens": cap}})
            self.assertTrue(meter.stopped.is_set())
            self.assertTrue(task_worker.Meter(path, 7).stopped.is_set())

    def test_worker_can_return_scoped_changes(self):
        with tempfile.TemporaryDirectory() as tmp:
            old = Path.cwd()
            os.chdir(tmp)
            try:
                task_worker.git("init", "-q")
                feature = "specs/001-fixture"
                Path(feature).mkdir(parents=True)
                plan = {"tasks": [{"id": "T001", "description": "Write result.txt",
                                   "acceptance": "Read result.txt", "expected_evidence": "ok",
                                   "token_budget": 101}]}
                Path(feature, "plan.json").write_text(json.dumps(plan))
                task_worker.git("add", "specs")
                task_worker.git("-c", "core.hooksPath=/dev/null", "-c", "user.email=test@example.invalid",
                                "-c", "user.name=Test", "-c", "commit.gpgsign=false", "commit", "-qm", "Task")
                base = task_worker.git("rev-parse", "HEAD").decode().strip()
                run = Path("run")
                run.mkdir()
                bound = dict(base_sha=base, feature=feature, paths=["result.txt"], tasks=["T001"],
                             budget={"hours": 1, "token_limits": {"T001": 101}}, workflow_run_id="lease")
                (run / "binding.json").write_text(json.dumps(bound))
                caps = []

                def reply(request, cap):
                    caps.append(cap)
                    self.assertNotIn("token_budget", str(request))
                    message = dict(role="assistant", content="Done")
                    finish = "stop"
                    if "tools" in request and not any(m["role"] == "tool" for m in request["messages"]):
                        args = json.dumps({"command": "echo ok > result.txt; echo stray > other.txt",
                                           "description": "Write the files"})
                        message = dict(role="assistant", content=None, tool_calls=[
                            dict(id="call_one", type="function", function={"name": "bash", "arguments": args})])
                        finish = "tool_calls"
                    return dict(model="fixture", id="chatcmpl-test", usage=dict(completion_tokens=3),
                                choices=[dict(message=message, finish_reason=finish)])

                route = dict(client="opencode", pool="openmath", model="moonshotai/kimi-k3.1-pro")
                with unittest.mock.patch.object(task_worker, "available_routes", return_value=[route]), \
                        unittest.mock.patch.object(task_worker, "provider", return_value=reply):
                    task_worker.execute(run, bound, run / "report", run)
                self.assertEqual(json.loads((run / "report").read_text())["state"], "finished")
                self.assertEqual(Path("result.txt").read_text(), "ok\n")
                self.assertFalse(Path("other.txt").exists())
                self.assertGreaterEqual(len(caps), 2)
                self.assertEqual(caps, [101 - 3 * i for i in range(len(caps))])
            finally:
                os.chdir(old)


class NativeWorkerTest(TaskFixture):
    def setUp(self):
        with unittest.mock.patch.dict(os.environ, {"GIT_CONFIG_GLOBAL": os.devnull}):
            super().setUp()
        self.env["SPECKIT_DB"] = "sqlite:///" + str(self.workspace.parent / "tasks.db")

    def test_exhausted_worker_cannot_advance(self):
        clerk = self.definitions / "clerk"
        clerk.unlink()
        clerk.mkdir()
        (clerk / "task_worker.py").write_text(f"""
import sys
from pathlib import Path
sys.path.insert(0, {str(CLERK)!r})
import task_worker as w
w.available_routes = lambda: w.decision("reviewers", clients=["opencode"],
    providers=[dict(provider="openmath",status="ok", rows=[dict(pct_used=7, is_exhausted=False)])])
def exhaust(body, cap):
    with (Path(__file__).parent / "calls").open("a") as log:
        print(cap, file=log)
    return dict(id="chatcmpl-test", model="fixture", usage=dict(completion_tokens=cap),
                choices=[dict(message=dict(role="assistant", content="Done"), finish_reason="stop")])
w.provider = lambda model: exhaust
print(w.session(sys.argv[1], Path(".specify/workflows/runs") / sys.argv[2]) or "")
""")
        feature = "specs/001-fixture"
        path = self.workspace / feature / "tasks.md"
        path.write_text(with_milestone(TASKS).replace("Budget: 2h", "Budget: 2h\nToken budget: 471", 1))
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", "Declare task")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        run = self.native_run(feature, work_unit=feature + ":T001", intake_result="source",
                              feature_directory=feature, task_ids="T001")
        result, view = self.flow("start", "--feature", feature, "--tasks", "T001", feature + ":T001")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(view["run_id"], run.name)
        self.assertNotIn("token_limits", view["bound_unit"]["budget"])
        budget = json.loads((run / "binding.json").read_text())["budget"]
        self.assertEqual(budget["token_limits"], {"T001": 471})
        until = time.monotonic() + 24
        while time.monotonic() < until and not list(run.glob("worker-*.json")):
            time.sleep(.1)
        report = json.loads(next(run.glob("worker-*.json")).read_text())
        self.assertIn("Read the first file", report["outstanding"], report)
        self.assertEqual((clerk / "calls").read_text(), "471\n")
        result, state = self.flow("next", run.name)
        self.assertEqual(state["worker"], "incomplete")
        self.assertNotIn("token_limits", result.stdout)
        refused, _ = self.flow("advance", run.name, state["occurrence_id"], "task_done")
        self.assertNotEqual(refused.returncode, 0)
        self.assertIn("implementation is incomplete", refused.stderr)
        self.assertEqual((clerk / "calls").read_text(), "471\n")
        self.assertIn("- [ ] T001", path.read_text())
