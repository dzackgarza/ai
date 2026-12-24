"""Allocator and native-admission regressions on the Lean program. No worker or scheduler."""
from __future__ import annotations

import itertools
import json
import subprocess
import tempfile
import unittest
from pathlib import Path

FLOW = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"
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
TEXT = "- [ ] T121 First\n- [ ] **T004a** [P] Second\n- [ ] T002 Third\n"
OWNED = {"issue": ISSUE, "feature": FEATURE, "task_list": TEXT, "order": ORDER, "selected": ORDER[0]}
OBSERVED = {
    "next": ISSUE, "head": ISSUE["html_url"], "owned": OWNED, "accepted": ACCEPTED, "refusal": "",
    "plan": "ordinary plan",
}
BINDING = {
    "workflow": "research-task", "plan_revision": PLAN, "domain": DOMAIN, "authority": ACCEPTED["html_url"],
    "supersede": "", "statement_run": "",
}


class Refused(Exception):
    pass


def read(name, payload, cwd=None):
    done = subprocess.run(
        [str(FLOW), "speckit", "read", name], input=json.dumps(payload), capture_output=True, text=True, cwd=cwd,
    )
    if done.returncode:
        raise Refused(done.stderr.strip())
    return json.loads(done.stdout)


def repository(folder, files):
    root = Path(folder)
    git = ["git", "-C", str(root), "-c", "user.name=Fixture", "-c", "user.email=fixture@example.com",
           "-c", "core.hooksPath=/dev/null"]
    subprocess.run([*git, "init", "-q", "-b", "main"], check=True)
    for name, content in files.items():
        (root / name).parent.mkdir(parents=True, exist_ok=True)
        (root / name).write_text(content)
    subprocess.run([*git, "add", "-A"], check=True)
    subprocess.run([*git, "commit", "-qm", "fixture"], check=True)
    return root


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
                   binding=BINDING)
    return row


def index(rows):
    return {
        "lanes": {".": rows},
        "bindings": {".": [dict(row, domain=DOMAIN, plan_revision=PLAN)
                            for row in rows if row["status"] != "refused" and row["workflow"] == "research-task"]},
    }


class OrderedAllocatorTest(unittest.TestCase):
    def select(self, project, **observed):
        return read("readiness", {"repository": REPOSITORY, "project": project, "observed": {**OBSERVED, **observed}})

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

    def test_only_a_unit_that_its_plan_gives_to_a_weaker_agent_starts_in_a_chat(self):
        planned = "## Milestone v1\nRole: formalization. Agent: {milestone}.\n" + TEXT
        for milestone, own, starts in [
            ("weaker", "", True), ("frontier", "", False),
            ("frontier", "  Role: core. Agent: weaker.\n", True), ("weaker", "  Role: core. Agent: frontier.\n", False),
        ]:
            text = planned.format(milestone=milestone).replace("First\n", f"First\n{own}", 1)
            result = self.select(index([]), owned={**OWNED, "task_list": text})
            with self.subTest(milestone=milestone, own=own):
                if starts:
                    self.assertEqual(result["action"]["task"], ORDER[0])
                else:
                    self.assertEqual(result["state"], "not_ready")
                    self.assertEqual(result["agent"], "frontier")
                    self.assertFalse({"action", "repair", "issue", "head"} & set(result), result)

    def test_a_unit_for_open_agents_is_handed_out_while_the_turn_belongs_to_a_frontier_agent(self):
        for name in ("open-standard", "open-high"):
            for head, chosen in (("frontier", ORDER[2]), ("weaker", ORDER[0])):
                text = (f"## Milestone v1\nRole: core. Agent: {head}.\n" + TEXT
                        + f'    description = "Agent: {name}. Proves: the statement."\n')
                with self.subTest(agent=name, head=head):
                    result = self.select(index([]), owned={**OWNED, "task_list": text})
                    self.assertEqual(result["action"]["task"], chosen)
                    if head == "frontier":
                        held = self.select(index([lane(ORDER[2], "held")]), owned={**OWNED, "task_list": text})
                        self.assertEqual(held["state"], "not_ready")
                        self.assertNotIn("action", held)

    def test_a_checked_unit_for_open_agents_leaves_no_hole_in_the_order(self):
        marked = '    description = "Agent: open-high. Proves: the statement."\n'
        text = TEXT.replace("[ ] T002", "[x] T002")
        hole = self.select(index([]), owned={**OWNED, "task_list": text})
        self.assertEqual(hole["state"], "not_ready")
        self.assertIn("Checked after an unfinished task: T002", hole["reason"])
        self.assertEqual(self.select(index([]), owned={**OWNED, "task_list": text + marked})["action"]["task"], ORDER[0])

    def test_a_started_frontier_unit_keeps_its_run(self):
        text = "## Milestone v1\nRole: core. Agent: frontier.\n" + TEXT
        result = self.select(index([lane(ORDER[0], "unheld")]), owned={**OWNED, "task_list": text})
        self.assertEqual(result["action"], {"kind": "hand", "run_id": ORDER[0], "checkout": "."})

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
            (snapshot.parent / "allocations.json").write_text(json.dumps({
                REPOSITORY: dict(self.select(project), started="chat")
            }))
            check = {"snapshot": str(snapshot), "repository": REPOSITORY}
            read("allocate-check", {**check, "observed": OBSERVED})
            changed = dict(OWNED, task_list=TEXT.replace("[ ] T121", "[x] T121"), selected=ORDER[1])
            with self.assertRaisesRegex(Refused, "governing order"):
                read("allocate-check", {**check, "observed": {**OBSERVED, "owned": changed}})

    def test_predecessors_are_enforced_even_when_no_after_clause_exists(self):
        with tempfile.TemporaryDirectory() as folder:
            root = repository(folder, {f"{FEATURE}/tasks.md": TEXT})

            def order(inputs, step=""):
                read("require-local-order", {"workflow": "research-task", "inputs": inputs, "step": step}, root)

            for task in ORDER:
                inputs = {"work_unit": f"{FEATURE}:{task}"}
                if task == ORDER[0]:
                    order(inputs)
                else:
                    for step in ("", "execute-task", "resume"):
                        with self.assertRaisesRegex(Refused, "first unfinished assignment"):
                            order(inputs, step)
            with self.assertRaisesRegex(Refused, "exactly one task"):
                order({"work_unit": f"{FEATURE}:T121,T004a"})

    def test_an_assignment_may_name_units_for_open_agents_out_of_order(self):
        text = TEXT + '    description = "Agent: open-standard. Proves: the statement."\n'

        def error(tasks, current=text, completed=False):
            return read("assignment-error", {
                "feature": FEATURE, "tasks": tasks, "current": current, "documents": {}, "completed": completed,
            })

        for tasks in (["T002"], ["T121"], ["T121", "T002"], ["T002", "T121"]):
            self.assertFalse(error(tasks), tasks)
        self.assertIn("first unfinished assignment", error(["T004a"]))
        self.assertIn("first unfinished assignment", error(["T004a", "T002"]))
        self.assertIn("first unfinished assignment", error(["T002"], TEXT))
        done = text.replace("[ ] T002", "[x] T002")
        self.assertFalse(error(["T002"], done, True))
        self.assertIn("first unfinished assignment", error(["T002"], done))

    def test_debt_and_owned_files_keep_the_approved_plan(self):
        listed = (
            f"### Unit 1: T121\nPaths: src/**, {FEATURE}/contracts/**, {FEATURE}/plan.md, {FEATURE}/records/**\n- [ ] T121 First\n"
            "### Unit 2: T004a\nPaths: other/**\n- [ ] **T004a** [P] Second\n"
            "### Unit 3: T002\nPaths: third/**\n- [ ] T002 Third\n"
        )
        with tempfile.TemporaryDirectory() as folder:
            root = repository(folder, {
                f"{FEATURE}/tasks.md": listed, f"{FEATURE}/spec.md": "Specification\n",
                f"{FEATURE}/plan.md": "Plan\n", f"{FEATURE}/data-model.md": "Model\n",
                f"{FEATURE}/records/first.md": "Record\n",
                f"{FEATURE}/debt.md": "| D1 | First row |\n", "AGENTS.md": "Rules\n",
                ".specify/memory/constitution.md": "Constitution\n",
            })
            git = ["git", "-C", str(root), "-c", "user.name=Fixture", "-c", "user.email=fixture@example.com",
                   "-c", "core.hooksPath=/dev/null"]
            plan = subprocess.run([*git, "rev-parse", "HEAD"], check=True, capture_output=True, text=True).stdout.strip()

            def land(files):
                for name, content in files.items():
                    (root / name).parent.mkdir(parents=True, exist_ok=True)
                    (root / name).write_text(content)
                subprocess.run([*git, "add", "-A"], check=True)
                subprocess.run([*git, "commit", "-qm", "later"], check=True)

            def order():
                read("require-local-order", {
                    "workflow": "research-task", "step": "execute-task",
                    "inputs": {"work_unit": f"{FEATURE}:T121", "plan_revision": plan},
                }, root)

            order()
            land({f"{FEATURE}/debt.md": "| D1 | First row |\n| D2 | Later review |\n",
                  f"{FEATURE}/contracts/first.md": "Contract that T121 writes\n"})
            order()
            for name in (f"{FEATURE}/plan.md", f"{FEATURE}/spec.md", f"{FEATURE}/data-model.md", f"{FEATURE}/records/first.md", "AGENTS.md",
                         ".specify/memory/constitution.md"):
                before = (root / name).read_text()
                land({name: "Changed\n", f"{FEATURE}/debt.md": f"| D3 | Beside {name} |\n"})
                with self.assertRaises(Refused) as refusal:
                    order()
                reason = str(refusal.exception)
                self.assertIn(f"Governing feature artifacts changed: {name}.", reason)
                self.assertNotIn("debt.md", reason)
                self.assertNotIn("contracts/first.md", reason)
                for part in ("plan_defect", "await-plan", "revised", "--plan-revision", "--authority", "--allocation"):
                    self.assertIn(part, reason)
                land({name: before})
            order()

    def test_repository_order_controls_handoff_and_publication(self):
        source = "Use the [repository-wide order](../order/list.md)\n- [ ] T001 A\n- [ ] T002 B\n"
        other = "specs/002-child"
        documents = {
            "specs/order/list.md": "| A | [2](../002-child/tasks.md) | T008 |\n| B | [1](../001-milestone/tasks.md) | T002, T001 |\n",
            f"{other}/tasks.md": "- [ ] T008 First\n",
        }

        def error(tasks, current, completed=False):
            return read("assignment-error", {
                "feature": FEATURE, "tasks": tasks, "current": current, "documents": documents, "completed": completed,
            })

        self.assertIn("T008", error(["T002"], source))
        documents[f"{other}/tasks.md"] = "- [x] T008 First\n"
        self.assertFalse(error(["T002"], source))
        self.assertIn("T002", error(["T001"], source))
        self.assertIn("Checked after", error(["T001"], source.replace("[ ] T001", "[x] T001"), True))
        self.assertFalse(error(["T002"], source.replace("[ ] T002", "[x] T002"), True))
        documents["specs/order/list.md"] = "| B | [1](../001-milestone/tasks.md) | T002 |\n"
        self.assertIn("omits", error(["T002"], source))

    def test_prose_must_take_the_first_uncovered_artifact(self):
        prose = {"plan": "`writing` workflow with public source extensions .md", "artifacts": ["a.md", "b.md"]}
        root = dict(lane(ORDER[0], "held"), workflow="writing", work_unit=f"{FEATURE}:T121:a.md")
        later = dict(root, run_id="later", work_unit=f"{FEATURE}:T121:b.md")
        later.pop("holder")
        result = self.select(index([later, root]), **prose)
        self.assertEqual(result["head"]["artifact"], "a.md")
        self.assertEqual(result["head"]["run_ids"], [ORDER[0]])
        self.assertNotIn("action", result)
        result = self.select(index([later]), **prose)
        self.assertEqual(result["action"]["artifact"], "a.md")
        project = index([later])
        project["bindings"]["."].append(dict(root, status="completed", artifact="a.md"))
        self.assertEqual(self.select(project, **prose)["action"]["run_id"], "later")

    def test_reviewed_correction_reopens_only_the_exact_completed_artifact(self):
        evidence = [".specify/workflows/runs/abc/state.json"]
        identity = f"{FEATURE}:T121:a.md"
        commission = {
            "admission": {"kind": "accepted-independent-assessment", "review_status": "completed", "evidence": evidence},
            "route": {"kind": "start", "work_unit": identity, "workflow": "writing"},
            "assignment": {"feature": FEATURE, "tasks": ["T121"]}, "evidence": evidence,
        }
        def exact(unit, predecessor):
            return read("correction-exact", {
                "commission": commission, "workflow": "writing", "unit": unit, "predecessor": predecessor,
            })

        self.assertTrue(exact(identity, "abc"))
        self.assertFalse(exact(identity, "def"))
        self.assertFalse(exact(identity + "b", "abc"))
        row = dict(workflow="writing", feature=FEATURE, tasks="T121", run_id="abc", status="completed", artifact="a.md")
        bindings = {".": [dict(row, correction="sealed"), dict(row, run_id="def", artifact="b.md")]}
        artifacts = ["a.md", "b.md", "c.md"]
        def head():
            return read("artifact-head", {"artifacts": artifacts, "bindings": bindings, "feature": FEATURE, "task": "T121"})
        self.assertEqual(head()[1]["run_id"], "abc")
        bindings["."].append(dict(row, run_id="ef0", supersedes="abc", status="paused"))
        self.assertEqual(head(), ["a.md", None])
        bindings["."][-1]["status"] = "completed"
        self.assertEqual(head(), ["c.md", None])

    def test_decomposition_both_ends_require_the_same_local_and_committed_unit(self):
        with tempfile.TemporaryDirectory() as folder:
            root = repository(folder, {f"{FEATURE}/tasks.md": TEXT})
            directory = root / ".specify/workflows/runs/parent"
            directory.mkdir(parents=True)
            (directory / "state.json").write_text(json.dumps({"inputs": {"task_ids": "T121"}, "step_results": {}}))
            source = root / FEATURE / "tasks.md"
            source.unlink()

            def unit():
                return read("decomposition-unit", {"parent": "parent"}, root)

            for path, content in (
                (directory / "binding.json", json.dumps({"feature": FEATURE, "tasks": ["T121"]})),
                (directory / "too-large-T121.md", "Unit report"),
                (source, TEXT),
            ):
                with self.assertRaises(Refused):
                    unit()
                path.write_text(content)
            self.assertEqual(unit(), [FEATURE, "T121"])
            source.write_text(TEXT.replace("T121", "T000"))
            with self.assertRaises(Refused):
                unit()

    def test_issue_before_ready_issue_cannot_be_skipped(self):
        earlier = f"https://github.com/{REPOSITORY}/issues/42"
        result = self.select(index([]), head=earlier)
        self.assertEqual((result["state"], result["issue"]), ("not_ready", earlier))
        self.assertNotIn("action", result)

    def test_project_failure_cannot_cancel_another_repository(self):
        result = self.select(index([]), owned_error="ambiguous root")
        self.assertEqual(result["repair"], "planning")
        self.assertIn("ambiguous root", result["reason"])
        self.assertEqual(self.select(index([]))["state"], "ready")


if __name__ == "__main__":
    unittest.main()
