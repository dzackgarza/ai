"""Pure allocator and native-admission regressions. No checkout, Git, worker or scheduler."""
from __future__ import annotations

import itertools
from contextlib import chdir
import json
import runpy
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

SCRIPTS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SCRIPTS))
FLOW = runpy.run_path(str(SCRIPTS / "speckit-flow"))
API = FLOW["readiness"].__globals__
REVIEW = FLOW["research_review"]()
REPOSITORY = "fixture/project"
ISSUE = {"html_url": f"https://github.com/{REPOSITORY}/issues/1", "number": 1}
FEATURE = "specs/001-milestone"
PLAN = "a" * 40
DOMAIN = "research-infrastructure"
ACCEPTED = {
    "html_url": ISSUE["html_url"] + "#issuecomment-1",
    "created_at": "2020-01-01T00:00:00Z",
    "body": f"Reviewed revision: `{PLAN}`\nDomain: `{DOMAIN}`",
}
ORDER = ["T121", "T004a", "T002"]
RUN = subprocess.run


def issue_or_decision(command, *args, **kwargs):
    if command and command[0] == str(sys.modules["flow"].FLOW):
        return RUN(command, *args, **kwargs)
    return subprocess.CompletedProcess([], 0, json.dumps(ISSUE))
TEXT = b"- [ ] T121 First\n- [ ] **T004a** [P] Second\n- [ ] T002 Third\n"


def lane(task, state):
    row = {
        "work_unit": f"{FEATURE}:{task}", "tasks": task, "feature": FEATURE, "run_id": task,
        "workflow": "research-task", "status": "paused", "state": "paused", "updated": "2021-01-01T00:00:00Z",
    }
    if state == "held":
        row["holder"] = "owner"
    if state == "blocked":
        row.update(state="blocked", block="head unresolved")
    if state == "refused":
        row.update(run_id=None, status="refused", state="blocked", block="refused by native receiver",
                   binding=FLOW["start_binding"]("research-task", PLAN, DOMAIN, ACCEPTED["html_url"], None))
    return row


def index(rows):
    return {
        "lanes": {".": rows},
        "bindings": {".": [dict(row, domain=DOMAIN, plan_revision=PLAN)
                            for row in rows if row["status"] != "refused" and row["workflow"] == "research-task"]},
    }


class OrderedAllocatorTest(unittest.TestCase):
    def setUp(self):
        self.enterContext(patch.object(subprocess, "run", side_effect=issue_or_decision))
        self.plan = self.enterContext(patch.object(subprocess, "check_output", return_value="ordinary plan"))
        self.enterContext(patch.dict(API, {
            "issue_head": lambda repository: ISSUE["html_url"],
            "owning_feature": lambda *args: (ISSUE, Path("."), FEATURE, TEXT, ORDER, ORDER[0]),
            "acceptance": lambda *args: ACCEPTED,
            "plan_refusal": lambda *args: "",
        }))

    def select(self, project):
        return FLOW["readiness"](REPOSITORY, project)

    def test_later_lane_states_cannot_change_head_or_its_disposition(self):
        states = ["empty", "unheld", "held", "blocked", "refused"]
        for combination in itertools.product(states, repeat=len(ORDER)):
            rows = [lane(task, state) for task, state in zip(ORDER, combination) if state != "empty"]
            result = self.select(index(rows))
            with self.subTest(combination=combination):
                self.assertEqual(result["head"]["task"], ORDER[0])
                if combination[0] == "empty":
                    self.assertEqual(result["action"]["task"], ORDER[0])
                    self.assertEqual(result["head"]["run_ids"], [])
                elif combination[0] == "unheld":
                    self.assertEqual(result["action"], {"kind": "hand", "run_id": ORDER[0], "checkout": "."})
                else:
                    self.assertEqual(result["state"], "not_ready")
                    self.assertNotIn("action", result)
                    self.assertIn("refused" if combination[0] == "refused" else "held_by", result)
                self.assertFalse(set(ORDER[1:]) & set(result["head"]["run_ids"]))

    def test_subordinate_recovery_cannot_escape_the_owner(self):
        child = dict(lane("", "unheld"), run_id="child", feature="", workflow="review",
                     request=f".specify/workflows/runs/{ORDER[0]}/reviews/packet")
        other = dict(child, run_id="elsewhere", request=f".specify/workflows/runs/{ORDER[1]}/reviews/packet")
        project = index([lane(ORDER[0], "held"), child, lane(ORDER[1], "unheld"), other])
        self.assertEqual(self.select(project)["head"]["run_ids"], [ORDER[0], "child"])
        self.assertEqual(self.select(project)["head"]["parents"], {"child": ORDER[0]})
        project["lanes"]["."].append(dict(child, run_id="conflicting"))
        result = self.select(project)
        self.assertEqual(result["repair"], "planning")
        self.assertNotIn("action", result)
        self.assertEqual(result["head"]["run_ids"], [])

    def test_revision_mismatch_removes_all_recovery_authority(self):
        project = index([lane(ORDER[0], "unheld")])
        project["bindings"]["."][0]["plan_revision"] = "b" * 40
        result = self.select(project)
        self.assertEqual(result["repair"], "planning")
        self.assertEqual(result["head"]["run_ids"], [])
        self.assertNotIn("action", result)

    def test_another_checkout_cannot_supply_the_missing_binding(self):
        project = index([lane(ORDER[0], "unheld")])
        project["bindings"]["other"] = project["bindings"].pop(".")
        result = self.select(project)
        self.assertEqual(result["repair"], "planning")
        self.assertNotIn("action", result)

    def test_revalidation_rejects_changed_head_and_ignores_claim_marker(self):
        with tempfile.TemporaryDirectory() as directory:
            snapshot = Path(directory) / "snapshot.json"
            project = index([])
            snapshot.write_text(json.dumps({REPOSITORY: project}))
            FLOW["save_allocations"](snapshot.parent / "allocations.json", {
                REPOSITORY: dict(self.select(project), started="chat")
            })
            FLOW["allocate_check"](snapshot, REPOSITORY)
            with patch.dict(API, {"owning_feature": lambda *args: (
                ISSUE, Path("."), FEATURE, TEXT.replace(b"[ ] T121", b"[x] T121"), ORDER, ORDER[1]
            )}):
                with self.assertRaisesRegex(SystemExit, "governing order"):
                    FLOW["allocate_check"](snapshot, REPOSITORY)

    def test_predecessors_are_enforced_even_when_no_after_clause_exists(self):
        with patch.dict(API, {"shown": lambda *args: TEXT}):
            for task in ORDER:
                inputs = {"work_unit": f"{FEATURE}:{task}"}
                if task == ORDER[0]:
                    FLOW["require_local_order"]("research-task", inputs)
                else:
                    for step in ("", "execute-task", "resume"):
                        with self.assertRaisesRegex(SystemExit, "first unfinished assignment"):
                            FLOW["require_local_order"]("research-task", inputs, step)
            with self.assertRaisesRegex(SystemExit, "exactly one task"):
                FLOW["require_local_order"]("research-task", {"work_unit": f"{FEATURE}:T121,T004a"})

    def test_repository_order_controls_handoff_and_publication(self):
        source = b"Use the [repository-wide order](../order/list.md)\n- [ ] T001 A\n- [ ] T002 B\n"
        other = "specs/002-child"
        documents = {
            "specs/order/list.md": b"| A | [2](../002-child/tasks.md) | T008 |\n| B | [1](../001-milestone/tasks.md) | T002, T001 |\n",
            f"{other}/tasks.md": b"- [ ] T008 First\n",
        }
        self.assertIn("T008", REVIEW.assignment_error(FEATURE, ["T002"], source, documents.get))
        documents[f"{other}/tasks.md"] = b"- [x] T008 First\n"
        self.assertFalse(REVIEW.assignment_error(FEATURE, ["T002"], source, documents.get))
        self.assertIn("T002", REVIEW.assignment_error(FEATURE, ["T001"], source, documents.get))
        self.assertIn("Checked after", REVIEW.assignment_error(
            FEATURE, ["T001"], source.replace(b"[ ] T001", b"[x] T001"), documents.get, True
        ))
        self.assertFalse(REVIEW.assignment_error(
            FEATURE, ["T002"], source.replace(b"[ ] T002", b"[x] T002"), documents.get, True
        ))
        documents["specs/order/list.md"] = b"| B | [1](../001-milestone/tasks.md) | T002 |\n"
        self.assertIn("omits", REVIEW.assignment_error(FEATURE, ["T002"], source, documents.get))

    def test_prose_must_take_the_first_uncovered_artifact(self):
        self.plan.return_value = "`writing` workflow with public source extensions .md"
        root = dict(lane(ORDER[0], "held"), workflow="writing", work_unit=f"{FEATURE}:T121:a.md")
        later = dict(root, run_id="later", work_unit=f"{FEATURE}:T121:b.md")
        later.pop("holder")
        with patch.dict(API, {"artifact_range": lambda *args: ["a.md", "b.md"]}):
            result = self.select(index([later, root]))
            self.assertEqual(result["head"]["artifact"], "a.md")
            self.assertEqual(result["head"]["run_ids"], [ORDER[0]])
            self.assertNotIn("action", result)
            result = self.select(index([later]))
            self.assertEqual(result["action"]["artifact"], "a.md")
            project = index([later])
            project["bindings"]["."].append(dict(root, status="completed", artifact="a.md"))
            self.assertEqual(self.select(project)["action"]["run_id"], "later")

    def test_reviewed_correction_reopens_only_the_exact_completed_artifact(self):
        evidence = [".specify/workflows/runs/abc/state.json"]
        identity = f"{FEATURE}:T121:a.md"
        commission = {
            "admission": {"kind": "accepted-independent-assessment", "review_status": "completed", "evidence": evidence},
            "route": {"kind": "start", "work_unit": identity, "workflow": "writing"},
            "assignment": {"feature": FEATURE, "tasks": ["T121"]}, "evidence": evidence,
        }
        with patch.dict(API, {"commission_matches": lambda *args, **kwargs: True}):
            self.assertTrue(FLOW["authorizes_correction"](commission, "writing", identity, "abc"))
            self.assertFalse(FLOW["authorizes_correction"](commission, "writing", identity, "def"))
            self.assertFalse(FLOW["authorizes_correction"](commission, "writing", identity + "b", "abc"))
        row = dict(workflow="writing", feature=FEATURE, tasks="T121", run_id="abc", status="completed", artifact="a.md")
        bindings = {".": [dict(row, correction="sealed"), dict(row, run_id="def", artifact="b.md")]}
        artifacts = ["a.md", "b.md", "c.md"]
        def head():
            return FLOW["artifact_head"](artifacts, bindings, FEATURE, "T121")
        self.assertEqual(head()[1]["run_id"], "abc")
        bindings["."].append(dict(row, run_id="ef0", supersedes="abc", status="paused"))
        self.assertEqual(head(), ("a.md", None))
        bindings["."][-1]["status"] = "completed"
        self.assertEqual(head(), ("c.md", None))

    def test_decomposition_both_ends_require_the_same_local_and_committed_unit(self):
        with tempfile.TemporaryDirectory() as folder, chdir(folder):
            directory = Path("run")
            directory.mkdir()
            (directory / "state.json").write_text(json.dumps({"inputs": {"task_ids": "T121"}, "step_results": {}}))
            report = directory / "too-large-T121.md"
            binding = directory / "binding.json"
            source = Path(FEATURE) / "tasks.md"
            source.parent.mkdir(parents=True)
            with patch.dict(API, {"shown": lambda *args: TEXT, "run_directory": lambda _: directory}):
                for path, content in (
                    (binding, json.dumps({"feature": FEATURE, "tasks": ["T121"]}).encode()),
                    (report, b"Unit report"),
                    (source, TEXT),
                ):
                    with self.assertRaises(SystemExit):
                        FLOW["decomposition_unit"]("parent")
                    path.write_bytes(content)
                self.assertEqual(FLOW["decomposition_unit"]("parent"), (FEATURE, "T121"))
                source.write_bytes(TEXT.replace(b"T121", b"T000"))
                with self.assertRaises(SystemExit):
                    FLOW["decomposition_unit"]("parent")

    def test_issue_before_ready_issue_cannot_be_skipped(self):
        earlier = f"https://github.com/{REPOSITORY}/issues/42"
        with patch.dict(API, {"issue_head": lambda repo: earlier}):
            result = self.select(index([]))
            self.assertEqual((result["state"], result["issue"]), ("not_ready", earlier))
            self.assertNotIn("action", result)

    def test_project_failure_cannot_cancel_another_repository(self):
        with patch.dict(API, {"owning_feature": lambda *args: (_ for _ in ()).throw(ValueError("ambiguous root"))}):
            result = self.select(index([]))
            self.assertEqual(result["repair"], "planning")
            self.assertIn("ambiguous root", result["reason"])
        self.assertEqual(self.select(index([]))["state"], "ready")


if __name__ == "__main__":
    unittest.main()
