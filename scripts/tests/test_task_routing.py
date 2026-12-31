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
        fixture = gate_options.OwnerWorkflowGateTest()
        self.addCleanup(fixture.doCleanups)
        fixture.setUp()
        identity = "recover the assigned gate"
        fixture.commission(identity, "owner-sdd")
        started, initial = fixture.flow("start", identity)
        self.assertEqual(started.returncode, 0, started.stderr)
        run_id = initial["run_id"]
        mount = {"first": task("mountAndSyncStorage", "operate")}
        build = {"first": task("integrateComponents", "implement")}
        large = {**build, "size": "l"}
        known = {**large, "specification": "detailed"}
        mixed = {**large, **mount, "rest": [build["first"]], "specification": "absent"}
        statement = {"first": task("stateAndProveResult", "implement")}
        audio = {"first": task("evaluateSoundQuality", "verify")}
        question = {"first": task("integrateComponents", "explain")}
        run = {"first": task("resumeAndFinishWork", "recover", run=run_id)}
        answer = {
            "asksWhyAgentActed": False, "complaintAfterFailure": False, "assignedByOwner": True,
            "presentedAsComplete": True, "answer": "literal",
        }
        reply = {"yes": ["factObserved", "completeLiteralAnswer"], "no": ["substantiveMath"]}
        progress = {"yes": ["factObserved"], "no": ["completeLiteralAnswer", "substantiveMath"]}
        report = {
            "asked": False, "ownerResearchGoalReached": False, "decidedByAuthority": True,
            "inScope": True, "changesAction": False, "reversible": True,
            "urgent": False, "important": True, "agentCanResolve": True,
        }
        review = {
            "kind": "contribution", "evidence": "current", "rounds": 0,
            "findings": [], "rackAvailable": False,
        }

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
            "focused edit": guide(build, scope="focusedEdit"),
            "wide": guide(build, scope="multipleSubsystems"),
            "growth": guide(build, scope="focusedEdit", observed={
                "source": "integration test", "finding": "A service and its CLI share this interface.",
                "discovery": "interaction",
            }),
            "small": guide({**build, "size": "xs"}),
            "spec": guide(large),
            "plan": guide(known),
            "stale": guide({**known, "plan": "stale"}),
            "mixed": guide(mixed),
            "checkpoint": guide(mixed, "commit"),
            "partial checkpoint": guide(mixed, "commit", part=1),
            "direct commit": guide(
                {**mount, "changes": [{"kind": "documentation", "additions": 4, "deletions": 1}]}, "commit",
                yes=["nonobviousRule"], no=["destructiveGit", "editBlocksUpdate", "hookRewrote", "policyIdsMissing"],
            ),
            "run": guide(run),
            "stale review": guide(run, "review", review=review, yes=["inputsChanged"]),
            "statement": guide(statement),
            "prove": guide({**statement, "approvedStatement": True}),
            "workflow": guide({
                "first": task("turnFindingsIntoRules", "implement", target="editWorkflow"),
            }, activities=["agentText", "workflow", "transcript"]),
            "audio": guide(audio, "recording", no=["nativeListeningSucceeded", "shortClipTried"]),
            "unheard": guide(audio, "recording", no=["nativeListeningSucceeded"], yes=["shortClipTried"]),
            "edit": guide(mount, "edit", yes=["jsonOrYaml"]),
            "command": guide(mount, "command", no=["privilegeRequired"]),
            "dependency": guide(mount, "install", yes=["repoDependency"], no=["privilegeRequired"]),
            "system tool": guide(
                mount, "install", yes=["systemPackageAvailable", "privilegeRequired", "passwordless"],
                no=["repoDependency", "temporaryRunnerAvailable"],
            ),
            "unbound": guide({**known, "plan": "stale"}, "edit", yes=["jsonOrYaml"]),
            "direct part": guide(mixed, "edit", yes=["jsonOrYaml"], part=1),
            "workflow part": guide(mixed, "edit", yes=["jsonOrYaml"], part=2),
            "bound": guide(run, "edit", yes=["jsonOrYaml"]),
            "unfinished plan": guide(
                {**mixed, "first": task("executePlan", "recover")}, "edit", yes=["jsonOrYaml"], part=1,
            ),
            "gather": guide(build, "repository", no=["layoutInspected"]),
            "gather and edit": guide(build, "repository", "edit", yes=["jsonOrYaml"], no=["layoutInspected"]),
            "load": guide(build, "skill", yes=["cliAvailable"], no=["alreadyLoaded"]),
            "project cli": guide(build, "skill", no=["cliAvailable", "alreadyLoaded"]),
            "question draft": guide(question, "reply", **reply),
            "literal": guide(question, "reply", question=answer, **reply),
            "incomplete": guide(question, "reply", question={**answer, "answer": "missing"}, **progress),
            "cause": guide(question, "reply", question={**answer, "asksWhyAgentActed": True}, **progress),
            "corrected": guide(
                question, "reply", question={**answer, "asksWhyAgentActed": True},
                continuation=["verified", "allLanded", "untrackedResolved"], **progress,
            ),
            "open": guide(mount, "reply", continuation=["authorizedStep"], **progress),
            "done": guide(mount, "reply", continuation=["verified", "allLanded", "untrackedResolved"], **progress),
            "diagnosis": guide(mount, "codeDefect", failure={"evidence": "code", "diagnosisOnly": True}),
            "no update": guide(mount, "report", report=report),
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
            self.assertIn("multipleSubsystems", replies["estimate"]["observe"]["scope"]["inputs"])
            self.assertEqual(destination("focused edit")["route"], "direct")
            for label in ("wide", "growth"):
                self.assertEqual(list(replies[label]["observe"]["assignment"]), ["specification"])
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
            self.assertEqual([d["parts"] for d in ready("mixed")["destinations"]], [[1], [2]])
            self.assertEqual(ready("mixed")["checkpoint"], "workflowCheckpoint")
            self.assertEqual(ready("run")["runs"], [f"speckit-flow next {run_id}"])
            self.assertFalse(ready("run")["destinations"])
            program, *args = ready("run")["runs"][0].split()
            self.assertEqual(program, "speckit-flow")
            resumed, state = fixture.flow(*args)
            self.assertEqual(resumed.returncode, 0, resumed.stderr)
            self.assertEqual(state["occurrence_id"], initial["occurrence_id"])
            self.assertEqual(replies["checkpoint"], replies["partial checkpoint"])
            self.assertEqual(ready("direct commit")["actions"]["checks"]["action"], "skipHooksAndCi")
            self.assertEqual(replies["stale review"]["review"]["action"], "obtainEvidence")
            self.assertIn("deliveryEvidence", replies["stale review"]["restricted"])
            for key, rule, action in (("checkpoint", "checks", "advanceWorkflow"),
                                      ("paid", "cost", "exclude"), ("unheard", "audio", "withholdListeningVerdict")):
                self.assertEqual(set(replies[key]), {"restricted"})
                self.assertEqual(replies[key]["restricted"][rule]["action"], action)
                self.assertTrue(replies[key]["restricted"][rule]["instruction"])
        with self.subTest("guidance follows the operation"):
            command = ready("command")
            self.assertEqual(command["actions"]["privilege"]["action"], "runUnprivileged")
            self.assertNotIn("next", command)
            self.assertNotIn("docs/operating-constraints.md#packages-and-privileges", command["read"])
            self.assertEqual(ready("dependency")["actions"]["package"]["action"], "addManagedAndCommitLocks")
            system = ready("system tool")
            self.assertEqual(system["actions"]["package"]["action"], "installSystem")
            self.assertNotIn("uv or bun", " ".join(system.get("next", [])))
            skills = ready("workflow")["skills"]
            self.assertEqual(skills.count("procedure-enforcement"), 1)
            self.assertIn("reading-transcripts", skills)
            self.assertIn("writing-for-agent-audiences", skills)
            self.assertIn("config-file-editing", ready("edit")["skills"])
            self.assertNotIn("destinations", ready("edit"))
            self.assertEqual(ready("edit")["actions"]["editing"]["action"], "editWithStructuredTool")
            self.assertEqual(ready("audio")["actions"]["audio"]["action"], "listenToShortClip")
            self.assertNotIn("audio", ready("edit")["actions"])
        with self.subTest("an edit cannot outrun the assigned workflow"):
            for label, intake in (("unbound", "plan"), ("workflow part", "feature"), ("unfinished plan", "feature")):
                self.assertEqual(set(replies[label]), {"restricted"})
                self.assertEqual(replies[label]["restricted"]["workflow"]["intake"], intake)
            self.assertEqual(ready("direct part")["actions"]["editing"]["action"], "editWithStructuredTool")
            self.assertEqual(ready("bound")["runs"], ready("run")["runs"])
        with self.subTest("gather evidence without authorizing work"):
            self.assertEqual(ready("gather")["actions"]["reading"]["action"], "inspectLayout")
            self.assertNotIn("destinations", ready("gather"))
            self.assertEqual(ready("load")["actions"]["skills"]["action"], "loadSelectedSkill")
            self.assertEqual(ready("project cli")["actions"]["skills"]["action"], "loadProjectSkill")
            self.assertEqual(set(replies["gather and edit"]), {"observe"})
        with self.subTest("follow through on the actual decision"):
            self.assertIn("question", replies["question draft"]["observe"])
            self.assertEqual(ready("literal")["question"]["action"], "answerOnly")
            self.assertEqual(replies["incomplete"]["restricted"]["question"]["action"], "answerAndRepair")
            self.assertEqual(replies["cause"]["restricted"]["question"]["action"], "explainCauseAndRepair")
            self.assertEqual(ready("corrected")["continuation"]["action"], "conclude")
            self.assertEqual(replies["open"]["restricted"]["continuation"]["action"], "continueWork")
            self.assertEqual(ready("done")["continuation"]["action"], "conclude")
            self.assertEqual(replies["diagnosis"]["restricted"]["failure"]["action"], "diagnoseOnly")
            self.assertFalse(replies["no update"]["restricted"]["report"]["send"])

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

    def test_saving_work_in_git_needs_no_request(self):
        mount = {"first": task("mountAndSyncStorage", "operate")}
        unasked = ["namedByRequest", "strictlyRequired", "requiredByRepo", "privateMessage", "separatelyBilled"]
        safe = ["destructiveGit", "editBlocksUpdate", "hookRewrote"]

        def route(*at, yes=(), no=()):
            result = subprocess.run(
                ["lake", "env", "lean", "-s65536", "--run", "../OperatingPolicy.lean", "route"],
                cwd=FORMAL, text=True, capture_output=True, timeout=50,
                input=json.dumps([{"guide": {
                    "assignment": mount, "at": at, "yes": ["includedScriptedRoute", *yes], "no": [*unasked, *no],
                }}]),
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            return json.loads(result.stdout)

        with self.subTest("the push that nobody requested is not left out unasked"):
            self.assertIn("savesWork", route("gitUpdate", no=safe)["observe"]["facts"])
        with self.subTest("a push of work in the checkout proceeds"):
            self.assertIn("ready", route("gitUpdate", yes=["savesWork"], no=safe))
        with self.subTest("an extra operation that nobody requested stays out"):
            self.assertEqual(route("command", no=["savesWork"])["restricted"]["scope"]["action"], "exclude")
        with self.subTest("discarding work still needs the owner's literal request"):
            discard = route("gitUpdate", yes=["savesWork", "destructiveGit"], no=["explicitlyRequested"])
            self.assertEqual(discard["restricted"]["history"]["action"], "preserve")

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
