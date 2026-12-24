"""Offline boundary cases. No provider, workflow driver, orchestrator or worker calls."""
import itertools
import hashlib
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

FLOW = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"


def decide(name, payload):
    done = subprocess.run(
        [str(FLOW), "decide", name], input=json.dumps(payload) + "\n", capture_output=True, text=True, check=True,
    )
    result = json.loads(done.stdout)
    if "error" in result:
        raise ValueError(result["error"])
    return result["ok"]

POPEN = subprocess.Popen


def only_decisions(command, *args, **kwargs):
    if command[0] != str(FLOW):
        raise AssertionError("external invocation")
    return POPEN(command, *args, **kwargs)


PROJECT = "org/one"
OTHER = "org/two"
FEATURE = "specs/001-example"
HEAD = FEATURE + ":T001"


def chat(name, session):
    return {"chat": session, "state": "idle", "queued": [],
            "ref": {"team": "org", "project": name, "session": session}}


def lane(name, run, task="T001", **changes):
    return {
        "repository": name, "key": run, "run_id": run, "state": "paused", "checkout": ".",
        "feature": FEATURE, "tasks": task, "work_unit": FEATURE + ":" + task,
        "step": "execute-task", "workflow": "research-task", "holder": "a",
        "presence": "idle", "queued": [], "block": "", "updated": "2026-12-18T08:00:00+00:00",
        **changes,
    }


def fleet(*names):
    observed = {
        "limited": False, "agents": [], "lanes": [], "repositories": {},
        "maintenance": {"resume": None, "candidates": []},
    }
    for name in names:
        run = name.split("/")[-1]
        issue = f"https://github.com/{name}/issues/1"
        observed["repositories"][name] = {
            "allocation": "not_ready", "issue": issue, "held": True, "reason": "held",
            "started": False, "busy": False, "indexed": True,
            "chats": [chat(name, "a"), chat(name, "b")],
            "head": {"feature": FEATURE, "task": "T001", "issue": issue,
                     "run_ids": [run], "artifact": ""},
        }
        observed["lanes"].extend([lane(name, run), lane(name, run + "later", "T002", holder="b")])
    return observed


def blocked(run="one", owner="planning"):
    return {run + ":" + k: {"value": v, "evidence": "native state"} for k, v in
            {"pause": False, "resolved": False, "owner": owner, "operation": "repair binding"}.items()}


def authorized(head, subject, busy, queued, limited, prior_action):
    return decide("authorized", {
        "head": head, "subject": subject, "busy": busy, "queued": queued,
        "limited": limited, "priorAction": prior_action})


def can_resume(assigned, own_input, external, unresolved):
    return decide("can-resume", {
        "assigned": assigned, "ownInput": own_input, "external": external, "unresolved": unresolved})


def confirmed_receipt(need, status, output):
    return decide("confirmed-receipt", {"need": need, "status": status, "output": output})


def recovery_matches(need, item, approved, chat):
    return decide("recovery-matches", {"need": need, "item": item, "approved": approved, "chat": chat})


def recorded(name, run):
    return json.loads(subprocess.check_output(
        [str(FLOW), "orchestrator", name, str(run)], text=True))


def operations(observed, answers=None):
    decisions = decide("ordered-decisions", {
        "observed": observed, "answers": answers or {}, "attempts": {}, "run": "test"})
    for decision in decisions.values():
        if decision["kind"] == "wait":
            assert not set(decision) & {"chat", "command", "line", "work", "fresh", "pick"}
        assert "@CHAT@" not in decision.get("command", "")
    return decisions


def active(decisions):
    return {key for key, item in decisions.items() if item["kind"] != "wait"}


class PolicyTest(unittest.TestCase):
    def setUp(self):
        self.enterContext(patch("subprocess.Popen", side_effect=only_decisions))

    def test_only_head_despite_order_holder_checkout_and_repetition(self):
        for state, reverse, same in itertools.product(
            ("paused", "running", "stuck", "stalled", "failed", "review_issued"), (False, True), (False, True)
        ):
            observed = fleet(PROJECT, OTHER)
            first, later = observed["lanes"][:2]
            first["state"] = state
            later.update(checkout="elsewhere", holder="a" if same else "b", state="blocked")
            if reverse:
                observed["lanes"].reverse()
            self.assertEqual(decide("active-questions", observed), [])
            for _ in range(3):
                result = operations(observed)
                self.assertEqual(active(result), {"one", "two"})
                self.assertEqual(result["onelater"]["wait"]["kind"], "order")
                self.assertNotIn("||", result["one"].get("command", ""))

    def test_every_repo_receives_its_action_even_with_many_active_sessions(self):
        projects = [f"org/p{i}" for i in range(60)]
        observed = fleet(*projects)
        observed["agents"] = [name.split("/")[1] + "/a" for name in projects]
        self.assertEqual(active(operations(observed)), {name.split("/")[1] for name in projects})
        observed["agents"][0] = "another/b"
        self.assertEqual(active(operations(observed)), {name.split("/")[1] for name in projects})
        observed["limited"] = True
        self.assertFalse(active(operations(observed)))

    def test_busy_queued_pause_and_reservation_never_promote_a_peer(self):
        for guard in ("busy", "queued", "pause", "started"):
            observed = fleet(PROJECT, OTHER)
            repo = observed["repositories"][PROJECT]
            observed["lanes"][0]["state"] = "blocked"
            args = {}
            if guard == "pause":
                args = {"one:pause": {"value": True, "evidence": "owner"}}
            elif guard == "queued":
                repo["chats"][1]["queued"] = ["user message"]
            else:
                repo[guard] = True
            result = operations(observed, args)
            self.assertEqual({key for key in active(result) if result[key]["kind"] != "work"}, {"two"})
            self.assertNotIn("onelater", active(result))

    def test_unique_subordinate_even_if_parent_id_sorts_last(self):
        observed = fleet(PROJECT)
        ids = observed["repositories"][PROJECT]["head"]["run_ids"]
        observed["lanes"].append(lane(PROJECT, "child", parent_run_id="one", holder="b"))
        ids.insert(0, "child")
        self.assertEqual(active(operations(observed)), {"child"})
        for field, value in [("parent_run_id", "child"), ("parent_run_id", "missing"),
                             ("parent_run_id", ""), ("tasks", "T002"), ("feature", "other")]:
            child = observed["lanes"][-1]
            old, child[field] = child[field], value
            result = operations(observed)
            self.assertEqual(active(result), {"repository:" + PROJECT})
            self.assertEqual(result["repository:" + PROJECT]["kind"], "work")
            child[field] = old

    def test_no_second_task_even_as_a_prerequisite_and_no_repair_recursion(self):
        observed = fleet(PROJECT, OTHER)
        observed["lanes"][0]["state"] = "blocked"
        observed["lanes"][1]["state"] = "blocked"
        identity = "prerequisite:planning:" + HEAD
        key = PROJECT + ":" + identity
        answers = blocked()
        initial = operations(observed, answers)
        self.assertEqual(active(initial), {key, "two"})
        self.assertIn(identity, initial[key]["command"])
        self.assertNotIn("T002", initial[key]["command"])
        self.assertNotIn("onelater:owner", [q["id"] for q in decide("active-questions", observed)])
        observed["limited"] = True
        denied = operations(observed, answers)
        self.assertIn("wait", denied["one"]["wait"]["evidence"])
        self.assertFalse(active(denied))
        observed["limited"] = False
        helper = lane(PROJECT, "helper", workflow="systemic-investigation", work_unit=identity,
                      feature=None, tasks="", holder="b")
        observed["lanes"].append(helper)
        self.assertEqual(operations(observed, answers)[key]["kind"], "work")
        helper["holder"] = "a"
        self.assertEqual(active(operations(observed, answers)), {"helper", "two"})
        helper["state"] = "blocked"
        escalated = operations(observed, answers | blocked("helper", "environment"))
        self.assertEqual(active(escalated), {key, "two"})
        self.assertEqual(escalated[key]["kind"], "work")
        self.assertNotIn("prerequisite:environment:prerequisite:", str(escalated))

    def test_assignment_and_source_recovery_are_distinct_from_external_dependencies(self):
        observed = fleet(PROJECT)
        observed["lanes"][0]["state"] = "blocked"
        decision = operations(observed, blocked(owner="assigned-researcher"))["one"]
        self.assertEqual(decision["kind"], "recover")
        self.assertEqual(decision["research_operation"], "repair binding")
        for flags in itertools.product((False, True), repeat=4):
            self.assertEqual(can_resume(*flags), flags == (True, True, False, False))

    def test_ready_head_and_maintenance_cannot_both_use_the_repository(self):
        observed = fleet(PROJECT)
        repo = observed["repositories"][PROJECT]
        repo.update(allocation="ready", held=False, action={"kind": "research-task", "task": "T001"})
        repo["head"]["run_ids"] = []
        observed["lanes"].pop(0)
        observed["maintenance"]["candidates"] = [{"target": "one/b", "line": "maintenance"}]
        selected = operations(observed)
        self.assertEqual(active(selected), {"repository:" + PROJECT})
        self.assertEqual(selected["repository:" + PROJECT]["kind"], "start")
        repo["action"]["task"] = "T002"
        self.assertEqual(operations(observed)["repository:" + PROJECT]["kind"], "work")

    def test_preflight_rechecks_epoch_occupancy_and_exact_provider_ref(self):
        observed = fleet(PROJECT)
        decision = operations(observed)["one"]
        rows = [{"ref": decision["ref"], "repository": {"repository": PROJECT},
                 "active_swarms": [], "live": True, "state": "Idle", "queue": []}]
        native = {".": [row.copy() for row in observed["lanes"]]}
        def enabled():
            return decide("effect-enabled", {
                "need": decision, "observed": observed, "fleet": rows, "native": native,
                "limited": False, "expected": "one"})
        self.assertTrue(enabled())
        for field in ("work_unit", "step", "updated", "holder", "state", "block", "workflow", "run_id"):
            current = native["."][0]
            old, current[field] = current[field], "changed"
            self.assertFalse(enabled(), field)
            current[field] = old
        for field, value in (("active_swarms", ["child"]), ("state", "Busy"), ("queue", ["msg"]),
                             ("ref", {**decision["ref"], "team": "foreign"})):
            old, rows[0][field] = rows[0][field], value
            self.assertFalse(enabled(), field)
            rows[0][field] = old

    def test_confirmed_delivery_needs_exact_ref_exit_message_and_outcome(self):
        decision = operations(fleet(PROJECT))["one"]
        receipt = {"chat": decision["ref"], "outcome": "delivered", "message_id": "m"}
        self.assertEqual(confirmed_receipt(decision, "0", json.dumps(receipt)), receipt)
        for status, bad in [("3", receipt), ("1", receipt), ("0", []), ("0", {}),
                            ("0", {**receipt, "message_id": "  "}), ("0", {**receipt, "outcome": "queued"}),
                            *[("0", {**receipt, "chat": {**decision["ref"], field: "other"}})
                              for field in decision["ref"]]]:
            self.assertIsNone(confirmed_receipt(decision, status, json.dumps(bad)))
        self.assertIsNone(confirmed_receipt(decision, "0", "{"))
        self.assertIsNone(confirmed_receipt({**decision, "kind": "wait"}, "0", json.dumps(receipt)))
        activation = {**decision, "kind": "new", "sessions": ["a", "b"]}
        self.assertIsNone(confirmed_receipt(activation, "0", json.dumps(receipt)))
        fresh = {**receipt, "chat": {**receipt["chat"], "session": "new"}}
        self.assertEqual(confirmed_receipt(activation, "0", json.dumps(fresh)), fresh)

    def test_history_credits_confirmed_attempts_only(self):
        decision = {**operations(fleet(PROJECT))["one"], "attempt": 1}
        with tempfile.TemporaryDirectory() as scratch:
            root = Path(scratch)
            prior = root / "prior"
            (prior / "receipts").mkdir(parents=True)
            (prior / "plan.json").write_text(json.dumps({"decisions": {"one": decision}}))
            base = str(prior / "receipts" / "one.json")
            for status, outcome in (("3", "skipped"), ("0", "queued"), ("0", "delivered")):
                Path(base + ".exit").write_text(status)
                Path(base + ".out").write_text(json.dumps({"chat": decision["ref"],
                                                            "outcome": outcome, "message_id": "m"}))
                self.assertEqual(bool(recorded("attempts", root / "next")), outcome == "delivered")

    def test_unconfirmed_command_requires_same_cycle_exact_reconciliation(self):
        observed = fleet(PROJECT, OTHER)
        need = {**operations(observed)["one"], "kind": "send", "command": "authorized command"}
        with tempfile.TemporaryDirectory() as scratch:
            root = Path(scratch)
            prior = root / "previous"
            (prior / "receipts").mkdir(parents=True)
            (prior / "plan.json").write_text(json.dumps({"decisions": {"one": need}}))
            base = str(prior / "receipts" / "one.json")
            Path(base + ".exit").write_text("0")
            Path(base + ".out").write_text(json.dumps({"outcome": "queued", "message_id": "original"}))
            observed["pending_receipts"] = recorded("pending", root / "current")
            result = operations(observed)
            repair = result["repository:" + PROJECT]
            self.assertEqual(repair["kind"], "work")
            self.assertEqual(result["two"]["kind"], "recover")
            self.assertEqual(result["one"]["work_unit"], HEAD)
            self.assertEqual(result["one"]["holder"], "a")
            ticket = repair["pending"]
            self.assertFalse(decide("reconciled", {"pending": ticket, "result": {"outcome": "done", "evidence": "note"}}))
            provider = {**ticket, "outcome": "delivered", "chat": need["ref"]}
            for field in ("key", "cycle", "repository", "message_id", "chat", "command_sha256"):
                result = {"outcome": "done", "evidence": "log", "provider_result": {**provider, field: "other"}}
                self.assertFalse(decide("reconciled", {"pending": ticket, "result": result}))
            resolved = {"outcome": "done", "evidence": "log", "provider_result": provider}
            self.assertTrue(decide("reconciled", {"pending": ticket, "result": resolved}))
            host = root / "host"
            host.mkdir()
            (host / "plan.json").write_text(json.dumps({"decisions": {"repair": repair}}))
            (host / "work.json").write_text(json.dumps({"repair": resolved}))
            self.assertTrue(recorded("pending", root / "next"))
            logs = [{"id": "original", "kind": "user", "seq": 1, "text": "request"},
                    {"id": "original", "kind": "delivered", "seq": 2}]
            def logged(ticket, rows):
                return decide("confirmed-log", {
                    "ticket": ticket, "result": resolved, "rows": rows,
                    "digest": hashlib.sha256(b"request").hexdigest(),
                })
            self.assertTrue(logged(ticket, logs))
            self.assertFalse(logged(ticket, logs[:1]))
            self.assertFalse(logged({**ticket, "payload_sha256": "stale"}, logs))
            (host / "verified-deliveries.json").write_text(json.dumps({"repair": resolved}))
            self.assertFalse(recorded("pending", root / "next"))

    def test_queued_work_gets_reconciliation_without_replacement_or_withdrawal(self):
        observed = fleet(PROJECT, OTHER)
        observed["repositories"][PROJECT]["chats"][0]["queued"] = ["m"]
        result = operations(observed)
        self.assertEqual(active(result), {"repository:" + PROJECT, "two"})
        self.assertEqual(result["repository:" + PROJECT]["kind"], "work")
        self.assertFalse(any(row.get("withdraw") or row.get("command") for row in result.values()))

    def test_independent_reviewer_requires_a_registered_identity(self):
        observed = fleet(PROJECT)
        lane_ = observed["lanes"][0]
        lane_.update(state="review_pending", request="reviews/abc")
        reviewer = next(q for q in decide("active-questions", observed) if q["id"] == "one:reviewer")
        self.assertEqual(reviewer["options"], ["b", "new"])
        self.assertEqual(operations(observed, {"one:reviewer": {"value": "a"}})["one"]["kind"], "work")
        self.assertIn("--holder b", operations(observed, {"one:reviewer": {"value": "b"}})["one"]["command"])
        new = {"one:reviewer": {"value": "new"}, "one:model": {"value": "model"}}
        self.assertNotIn("speckit-flow", operations(observed, new)["one"]["command"])
        observed["repositories"][PROJECT]["chats"][0]["ref"] = None
        self.assertEqual(operations(observed, new)["one"]["kind"], "work")

    def test_recovery_cannot_change_the_original_subject_or_actor(self):
        observed = fleet(PROJECT)
        item = observed["lanes"][0]
        decision = operations(observed)["one"]
        approved = {"rows": {"one": item.copy()}, "target_refs": {"one": decision["ref"]}}
        self.assertTrue(recovery_matches(decision, item, approved, "one/a"))
        for field in ("repository", "holder", "work_unit", "step", "checkout", "updated"):
            edited = {**item, field: "substitute"}
            self.assertFalse(recovery_matches(decision, edited, {**approved, "rows": {"one": edited}}, "one/a"))
        self.assertFalse(recovery_matches(decision, item, approved, "one/b"))

    def test_only_the_current_subject_and_recovery_are_rendered(self):
        item = lane(PROJECT, "one", prior={"last_sent": "obsolete command"})
        body = decide("recovery-body", {"item": item, "row": {
            "action": "current operation", "source": "source", "consumer": "consumer", "corrections": []}})
        self.assertIn(HEAD, body)
        self.assertNotIn("obsolete command", body)
        self.assertEqual(body.count("# Current action"), 1)


if __name__ == "__main__":
    unittest.main()
