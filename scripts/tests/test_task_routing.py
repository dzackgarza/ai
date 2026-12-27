import json
import subprocess
import unittest
from pathlib import Path

import test_owner_sdd_gate_options as gate_options
from intake_fixture import observations


REPOSITORY = Path(__file__).resolve().parents[2]
FORMAL = REPOSITORY / "spec-kit/workflows/formal"


def task(bucket, operation, **fields):
    return {"bucket": bucket, "operation": operation, **fields}


class TaskRoutingTest(unittest.TestCase):
    def test_guidance_follows_the_assignment_and_the_current_operation(self):
        mount = {"first": task("mountAndSyncStorage", "operate")}
        build = {"first": task("integrateComponents", "implement")}
        large = {**build, "size": "l"}
        known = {**large, "specification": "detailed"}
        mixed = {**large, **mount, "rest": [build["first"]], "specification": "absent"}
        statement = {"first": task("stateAndProveResult", "implement")}
        audio = {"first": task("evaluateSoundQuality", "verify")}
        question = {"first": task("integrateComponents", "explain")}
        run = {"first": task("resumeAndFinishWork", "recover", run="1234abcd")}

        def guide(assignment, *at, yes=(), no=(), **fields):
            facts = {"yes": ["namedByRequest", *yes], "no": [
                "privateMessage", "includedScriptedRoute", "separatelyBilled", *no,
            ]}
            if at:
                facts["at"] = at
            else:
                facts["yes"].append("ownerDecided")
                facts["no"].extend(["exampleMarker", "continuationMarker", "planConflictsWithHigherRule"])
            return {"assignment": assignment, **facts, **fields}

        cases = {
            "topics": {},
            "systems": {"family": "systems"},
            "scope": {"assignment": mount},
            "mount": guide(mount),
            "question": guide(question),
            "estimate": guide(build),
            "small": guide({**build, "size": "xs"}),
            "spec": guide(large),
            "plan": guide(known),
            "stale": guide({**known, "plan": "stale"}),
            "mixed": guide(mixed),
            "checkpoint": guide(mixed, "commit"),
            "run": guide(run),
            "statement": guide(statement),
            "prove": guide({**statement, "approvedStatement": True}),
            "workflow": guide({
                "first": task("turnFindingsIntoRules", "implement", target="editWorkflow"),
            }, activities=["agentText", "workflow", "transcript"]),
            "audio": guide(audio, "recording", no=["nativeListeningSucceeded", "shortClipTried"]),
            "unheard": guide(audio, "recording", no=["nativeListeningSucceeded"], yes=["shortClipTried"]),
            "edit": guide(mount, "edit", yes=["jsonOrYaml"]),
            "paid": {"assignment": build, "yes": ["separatelyBilled"], "no": ["includedScriptedRoute"]},
        }
        result = subprocess.run(
            ["lake", "env", "lean", "-s65536", "--run", "../OperatingPolicy.lean", "route"],
            cwd=FORMAL, input=json.dumps([{"guide": case} for case in cases.values()]),
            text=True, capture_output=True, timeout=50,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        replies = dict(zip(cases, map(json.loads, result.stdout.splitlines()), strict=True))

        def ready(key):
            return replies[key]["ready"]

        def destination(key):
            return ready(key)["destinations"][0]

        with self.subTest("discovery before dispatch"):
            self.assertIn("systems", replies["topics"]["observe"]["families"])
            buckets = replies["systems"]["observe"]["buckets"]
            self.assertIn("mountAndSyncStorage", buckets)
            self.assertNotIn("integrateComponents", buckets)
            self.assertIn("namedByRequest", replies["scope"]["observe"]["facts"])
        with self.subTest("only the relevant instructions reach a bounded task"):
            for key in ("mount", "small", "question"):
                self.assertEqual(destination(key)["route"], "direct")
                self.assertNotIn("speckit-flow", json.dumps(ready(key)))
                self.assertNotIn("reading-transcripts", ready(key)["skills"])
            self.assertNotIn("git-guidelines", ready("question")["skills"])
        with self.subTest("new evidence changes the next question"):
            for key, field in (("estimate", "estimate"), ("spec", "specification"),
                               ("plan", "plan"), ("statement", "approvedStatement")):
                self.assertEqual(set(replies[key]), {"observe"})
                missing = replies[key]["observe"]["assignment"]
                self.assertEqual(list(missing), [field])
                self.assertTrue(missing[field]["question"])
                self.assertTrue(missing[field]["inputs"])
            self.assertEqual(destination("stale")["intake"], "plan")
            self.assertIn("speckit-flow", destination("stale")["instruction"])
            self.assertEqual(destination("prove")["route"], "research-task")
            self.assertIn("mathematics", ready("prove")["skills"])
        with self.subTest("preserve the whole assignment at delivery"):
            self.assertEqual([d["intake"] for d in ready("mixed")["destinations"]], [None, "feature"])
            self.assertEqual(ready("mixed")["checkpoint"], "workflowCheckpoint")
            self.assertEqual(ready("run")["runs"], ["speckit-flow next 1234abcd"])
            self.assertFalse(ready("run")["destinations"])
            for key, rule, action in (("checkpoint", "checks", "advanceWorkflow"),
                                      ("paid", "cost", "exclude"), ("unheard", "audio", "withholdListeningVerdict")):
                self.assertEqual(set(replies[key]), {"restricted"})
                self.assertEqual(replies[key]["restricted"][rule]["action"], action)
                self.assertTrue(replies[key]["restricted"][rule]["instruction"])
        with self.subTest("guidance follows the operation"):
            skills = ready("workflow")["skills"]
            self.assertEqual(skills.count("procedure-enforcement"), 1)
            self.assertIn("reading-transcripts", skills)
            self.assertIn("writing-for-agent-audiences", skills)
            self.assertIn("config-file-editing", ready("edit")["skills"])
            self.assertNotIn("destinations", ready("edit"))
            self.assertEqual(ready("edit")["actions"]["editing"]["action"], "editWithStructuredTool")
            self.assertEqual(ready("audio")["actions"]["audio"]["action"], "listenToShortClip")
            self.assertNotIn("audio", ready("edit")["actions"])

    def test_first_decision_and_checkpoint_cover_the_whole_assignment(self):
        mount = task("mountAndSyncStorage", "operate")
        cleanup = task("cleanUpFilesAndReclaimSpace", "operate")
        hook = task("maintainRepositoryHygiene", "repair", target="editCheck")
        restore = task("buildWidget", "repair")
        integration = task("integrateComponents", "implement")
        small = [{"kind": "implementation", "additions": 30, "deletions": 8}]
        local = {"taskTokens": 6000, "contextTokens": 32000}
        multiple = {"taskTokens": 32001, "contextTokens": 32000}
        change = {"first": integration, "changes": small, "specification": "absent"}
        large = {**change, "estimate": multiple}
        cases = {
            "link a checkout": ({"first": mount}, "direct", None),
            "rotate logs and retire artifacts": ({"first": cleanup, "rest": [hook]}, "direct", None),
            "restore an established layout": (
                {"first": restore, "boundedOwnerDirectiveNeedsNoSpec": True, "estimate": local},
                "direct", None,
            ),
            "prepare the development environment": ({"first": integration, "mode": "preparation"}, "direct", None),
            "a small complete edit": ({**change, "estimate": local}, "direct", None),
            "design the shared storage service": (
                {**large, "first": task("mountAndSyncStorage", "plan")}, "owner-sdd", "feature",
            ),
            "plan a cross-repository integration": (
                {**change, "first": task("integrateComponents", "plan")}, "owner-sdd", "feature",
            ),
            "a small patch in a multi-context change": (large, "owner-sdd", "feature"),
            "a partial contract": ({**large, "specification": "partial"}, "owner-sdd", "revise"),
            "estimated review overhead": (
                {**large, "disproportionateWorkflowCost": True}, "owner-sdd", "feature",
            ),
            "a continuing delivery": (
                {**change, "continuing": True, "estimate": local}, "owner-sdd", "feature",
            ),
            "a material decision remains open": (
                {**change, "ambiguity": "high", "estimate": local}, "owner-sdd", "feature",
            ),
            "a bounded change with explicit scope risk": (
                {**change, "boundedOwnerDirectiveNeedsNoSpec": True, "drift": "high"}, "owner-sdd", "feature",
            ),
            "a large translation": (
                {**large, "first": task("translateTechnicalMaterial", "implement")}, "source-transfer", None,
            ),
        }
        queries = [{"assignment": a} for a, _, _ in cases.values()]
        queries.extend([
            {"assignment": change},
            {"assignment": {**large, "specification": "detailed"}},
            {"assignment": {**large, "first": cleanup, "rest": [integration]}},
            {"assignment": {**change, "first": {**integration, "run": "1234abcd"}}},
            {"context": {
                "first": "commit", "assignment": large, "yes": ["namedByRequest", "nonobviousRule"],
                "no": ["privateMessage", "separatelyBilled", "includedScriptedRoute", "destructiveGit",
                       "editBlocksUpdate", "hookRewrote", "policyIdsMissing"],
            }},
            {"estimate": {
                "assignment": change, "size": "l", "complexity": "low", "drift": "low", "ambiguity": "low",
                "direct": {"source": "integration", "unit": "component", "count": 2, "lower": 3000, "upper": 5500},
                "contextTokens": 32000,
            }},
        ])
        result = subprocess.run(
            ["lake", "env", "lean", "-s65536", "--run", "../OperatingPolicy.lean", "route"],
            cwd=FORMAL, input=json.dumps(queries), text=True, capture_output=True, timeout=50,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        replies = [json.loads(line) for line in result.stdout.splitlines()]
        self.assertEqual(len(replies), len(queries))
        for (label, (_, route, intake)), reply in zip(cases.items(), replies):
            with self.subTest(label):
                ready = reply["ready"]
                self.assertEqual(ready["checkpoint"], "directWithHooks" if route == "direct" else "workflowCheckpoint")
                self.assertEqual([(d["route"], d["intake"]) for d in ready["destinations"]], [(route, intake)])
        estimate, plan, mixed, resumed, commit, sized = replies[len(cases):]
        with self.subTest("a diff does not estimate the work"):
            self.assertEqual(estimate.get("observe", {}).get("fields"), ["estimate"])
        with self.subTest("a spec does not establish a plan"):
            self.assertEqual(plan.get("observe", {}).get("fields"), ["plan"])
        with self.subTest("mixed delivery"):
            self.assertEqual([t["route"] for t in mixed["tasks"]], ["direct", "owner-sdd"])
            self.assertEqual(mixed["ready"]["checkpoint"], "workflowCheckpoint")
        with self.subTest("a recorded run"):
            self.assertEqual(resumed["ready"], {
                "checkpoint": "workflowCheckpoint", "destinations": [], "runs": ["1234abcd"],
            })
        with self.subTest("commit ownership"):
            self.assertEqual(commit, {"restricted": {"checks": "advanceWorkflow"}})
        for end in ("lower", "upper"):
            with self.subTest("multiple subsystems", end=end):
                self.assertEqual(sized["workflow"][end]["ready"]["checkpoint"], "workflowCheckpoint")

    def test_planning_intake_cannot_authorize_implementation(self):
        fixture = gate_options.OwnerWorkflowGateTest()
        self.addCleanup(fixture.doCleanups)
        fixture.setUp()
        identity = "prepare a fixture plan"
        fixture.commission(identity, "owner-sdd")
        result, state = fixture.flow("start", identity)
        self.assertEqual(result.returncode, 0, result.stderr)
        run = state["run_id"]
        record = fixture.workspace / ".specify/workflows/runs" / run / "intake.json"

        def advance(route):
            return subprocess.run(
                [REPOSITORY / "scripts/speckit-flow", "advance", run, state["occurrence_id"], route],
                cwd=fixture.workspace, capture_output=True, text=True, timeout=30,
            )

        record.write_text(json.dumps({
            **observations("source"), "authorization": "planning", "specification": "missing", "plan": "stale",
        }))
        self.assertIn("select feature, not tasks", advance("tasks").stderr)
        record.write_text(json.dumps({**observations("source"), "authorization": "planning", "plan": "stale"}))
        self.assertIn("select plan, not tasks", advance("tasks").stderr)
        record.write_text(json.dumps({**observations("feature"), "authorization": "planning"}))
        feature = advance("feature")
        self.assertEqual(feature.returncode, 0, feature.stderr)
        gate = json.loads(feature.stdout)
        self.assertEqual(gate["current_step_id"], "authorization")
        authorize = ("advance", run, gate["occurrence_id"])
        refused, _ = fixture.flow(*authorize, "implement")
        self.assertNotEqual(refused.returncode, 0)
        self.assertIn("plan_only", refused.stderr)
        accepted, _ = fixture.flow(*authorize, "plan_only")
        self.assertEqual(accepted.returncode, 0, accepted.stderr)


if __name__ == "__main__":
    unittest.main()
