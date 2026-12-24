import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]
FLOW = REPOSITORY / "spec-kit/workflows/formal/.lake/build/bin/flow"
SESSION = "ses_d87057280ffeX3NysMA50wKsMM"
UNSETTLED = {"kind": "predicate-unsettled", "reason": "different-claim-or-owner"}
CONFLICTING = {"kind": "predicate-unsettled", "reason": "conflicting"}


def investigation(operation, *paths, cwd=None):
    return subprocess.run(
        [str(FLOW), "investigation", operation, *map(str, paths)],
        cwd=cwd, capture_output=True, text=True, timeout=60,
    )


def children(count):
    return [
        {"locator": f"outcome session {SESSION} child {index}", "unprocessed": True}
        for index in range(count)
    ]


def effective(agent, action, resolved, matched="*", denials=()):
    return {
        "agent": agent,
        "action": action,
        "resolved": resolved,
        "matched_action": matched,
        "later_matching_denials": list(denials),
    }


def configuration(
    question_resolved="allow",
    question_denials=(),
    edit_resolved="allow",
    edit_denials=(),
    general_resolved="deny",
):
    return {
        "locator": "opencode debug agents effective permissions",
        "orchestrator_question": effective(
            "orchestrator", "question", question_resolved, denials=question_denials
        ),
        "orchestrator_edit": effective(
            "orchestrator", "edit", edit_resolved, denials=edit_denials
        ),
        "general_question": effective(
            "general", "question", general_resolved, matched="question"
        ),
    }


def incident(action="question", incident_id="dzackgarza/ai#141-f1", child_count=6):
    results = children(child_count)
    return {
        "incident": incident_id,
        "invocation": {
            "record_type": "session_part",
            "session_id": SESSION,
            "action": action,
            "locator": f"session_part {action} invocation in {SESSION}",
        },
        "outcome": {
            "record_type": "session_v2",
            "unattended": True,
            "modal": True,
            "completed_children": results,
        },
        "completed_child_results": results,
    }


def permission(action):
    return {"kind": "permission_admitted_action", "agent": "orchestrator", "action": action}


def harness_owner():
    return {"kind": "harness-permission", "path": "opencode/agents/orchestrator.md"}


def commission(admission, checkout, workflow="owner-sdd"):
    return {
        "issue": "dzackgarza/ai#141",
        "assignment": {"issue": "dzackgarza/ai#141"},
        "admission": admission,
        "conclusion": admission["conclusion"],
        "owner": admission["owner"],
        "evidence": admission["evidence"],
        "repository": "dzackgarza/ai",
        "checkout": str(checkout),
        "repair_workflow": workflow,
        "route": {"workflow": "owner-sdd", "work_unit": "dzackgarza/ai#141"},
        "delivery": {"kind": "existing-workflow-delivery", "workflow": workflow},
        "original_operation": {
            "operation": ["opencode", "debug", "agents"],
            "expected_evidence": ["effective permissions for orchestrator"],
        },
    }


def observe(evidence, settings, claim, owner):
    with tempfile.TemporaryDirectory() as directory:
        run = Path(directory)
        for name, record in (
            ("incident", evidence), ("configuration", settings), ("claim", claim), ("owner", owner),
        ):
            (run / f"{name}.json").write_text(json.dumps(record))
        result = investigation("observe", run)
        if result.returncode:
            raise AssertionError(result.stderr)
        return json.loads(result.stdout)


def sealing(order, decision, assessment=None):
    with tempfile.TemporaryDirectory() as directory:
        run = Path(directory)
        (run / "commission-input.json").write_text(json.dumps(order))
        (run / "observation.json").write_text(json.dumps(decision))
        if assessment is not None:
            (run / "assessment.json").write_text(json.dumps(assessment))
        result = investigation("seal", run)
        sealed = json.loads((run / "commission.json").read_text()) if result.returncode == 0 else None
        return result, sealed


def seal(order, decision, assessment=None):
    result, sealed = sealing(order, decision, assessment)
    if sealed is None:
        raise AssertionError(result.stderr)
    return sealed


class SystemicInvestigationTest(unittest.TestCase):
    def test_existing_delivery_verifies_remote_default_ancestry(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            remote, checkout = root / "remote", root / "checkout"
            subprocess.run(["git", "init", "-q", "-b", "develop", remote], check=True)
            git = ["git", "-C", remote, "-c", "core.hooksPath=.git/hooks",
                   "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid"]
            subprocess.run([*git, "commit", "-qm", "tested", "--allow-empty"], check=True)
            tested = subprocess.check_output([*git, "rev-parse", "HEAD"], text=True).strip()
            subprocess.run([*git, "branch", "main"], check=True)
            subprocess.run([*git, "commit", "-qm", "later", "--allow-empty"], check=True)
            tip = subprocess.check_output([*git, "rev-parse", "HEAD"], text=True).strip()
            subprocess.run(["git", "clone", "-q", "-b", "main", remote, checkout], check=True)
            decision = observe(incident(), configuration(), permission("question"), harness_owner())
            existing = commission(decision, checkout)
            native = {**existing, "delivery": {"kind": "native-main", "remote": "origin"}}
            local = ["git", "-C", checkout, "config"]
            subprocess.run(
                [*local, "remote.origin.pushurl", "git@github.com:dzackgarza/fixture.git"], check=True
            )

            def verify(route, revision):
                enrolled = str(route is native).lower()
                subprocess.run([*local, "speckit.nativeGit", enrolled], check=True)
                other = existing if route is native else native
                refused, _ = sealing(other, decision)
                self.assertNotEqual(refused.returncode, 0)
                self.assertIn("names a delivery that its checkout does not admit", refused.stderr)
                (root / "commission.json").write_text(json.dumps(seal(route, decision)))
                (root / "delivery.json").write_text(json.dumps({
                    "tested_sha": revision, "published_sha": revision,
                    "consumer_evidence": ["consumer"], "original_operation_evidence": ["operation"],
                }))
                return investigation("verify", root, cwd=root)

            result = verify(existing, tested)
            self.assertEqual(result.returncode, 0, result.stderr)
            receipt = json.loads(result.stdout)
            self.assertEqual(receipt["fetched_ref"], "refs/heads/develop")
            self.assertEqual(receipt["fetched_revision"], tip)
            self.assertEqual(receipt["tested_sha"], tested)
            self.assertIs(receipt["tested_sha_is_ancestor"], True)
            main = verify(native, tested)
            self.assertEqual(main.returncode, 0, main.stderr)
            native_receipt = json.loads(main.stdout)
            self.assertEqual(native_receipt["fetched_ref"], "refs/heads/main")
            self.assertEqual(native_receipt["fetched_revision"], tested)
            subprocess.run([*git, "switch", "-q", "main"], check=True)
            refused = verify(existing, tip)
            self.assertNotEqual(refused.returncode, 0)
            self.assertIn("not on the fetched", refused.stderr)

    def test_delivery_verifies_the_commissioned_checkout(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            caller, owner = root / "caller", root / "owner"
            for repo in (caller, owner):
                subprocess.run(["git", "init", "-q", "-b", "main", repo], check=True)
                subprocess.run(
                    ["git", "-C", repo, "config", "core.hooksPath", ".git/hooks"], check=True
                )
                subprocess.run(
                    ["git", "-C", repo, "-c", "user.name=Fixture",
                     "-c", "user.email=fixture@example.invalid", "commit",
                     "-q", "--allow-empty", "-m", repo.name],
                    check=True,
                )
                subprocess.run(
                    ["git", "-C", repo, "remote", "add", "origin", repo], check=True
                )
            sha = subprocess.check_output(
                ["git", "-C", owner, "rev-parse", "HEAD"], text=True
            ).strip()
            decision = observe(incident(), configuration(), permission("question"), harness_owner())
            (caller / "commission.json").write_text(
                json.dumps(seal(commission(decision, owner), decision))
            )
            (caller / "delivery.json").write_text(json.dumps({
                "tested_sha": sha, "published_sha": sha,
                "consumer_evidence": ["caller"], "original_operation_evidence": ["owner"],
            }))
            result = investigation("verify", caller, cwd=caller)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(json.loads(result.stdout)["fetched_revision"], sha)

    def test_f1_and_f2_mechanical_admission(self):
        claim = permission("question")
        owner = harness_owner()
        evidence = incident()
        decision = observe(evidence, configuration(), claim, owner)
        self.assertEqual(decision["kind"], "f1-modal-question-permission")
        self.assertEqual(decision["conclusion"], claim)
        self.assertEqual(decision["owner"], owner)
        self.assertEqual(
            decision["evidence"],
            [
                evidence["invocation"]["locator"],
                "opencode debug agents effective permissions",
                *(child["locator"] for child in evidence["completed_child_results"]),
            ],
        )
        denied = observe(
            evidence,
            configuration(
                question_denials=({"action": "question", "resource": "*", "effect": "deny"},)
            ),
            claim,
            owner,
        )
        self.assertEqual(denied, CONFLICTING)
        short = observe(incident(child_count=5), configuration(), claim, owner)
        self.assertEqual(short, CONFLICTING)
        general_allowed = observe(evidence, configuration(general_resolved="allow"), claim, owner)
        self.assertEqual(general_allowed, CONFLICTING)

        edit_claim = permission("edit")
        edit_evidence = incident(
            action="edit", incident_id="dzackgarza/ai#141-f2", child_count=2
        )
        edit_decision = observe(edit_evidence, configuration(), edit_claim, owner)
        self.assertEqual(edit_decision["kind"], "f2-direct-edit-permission")
        self.assertEqual(edit_decision["conclusion"], edit_claim)
        self.assertEqual(edit_decision["owner"], owner)
        out_of_scope = observe(
            incident(action="edit", incident_id="dzackgarza/ai#999-f2", child_count=2),
            configuration(),
            edit_claim,
            owner,
        )
        self.assertEqual(out_of_scope, {"kind": "predicate-unsettled", "reason": "unrecognized"})
        edit_denied = observe(
            edit_evidence,
            configuration(
                edit_denials=({"action": "edit", "resource": "*", "effect": "deny"},)
            ),
            edit_claim,
            owner,
        )
        self.assertEqual(edit_denied, CONFLICTING)

    def test_false_decisive_label_requires_adverse_independent_assessment(self):
        claim = {
            "kind": "narrative",
            "premise": "Worker returns were absent, decisively",
            "conclusion": "Absent Worker returns caused the modal stall with decisive confidence",
        }
        owner = {"kind": "worker-capacity", "locator": "unprocessed completed child returns"}
        self.assertEqual(observe(incident(), configuration(), claim, owner), UNSETTLED)
        self.assertEqual(
            observe(incident(), configuration(), permission("question"), owner), UNSETTLED
        )
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            run = "a1b2c3"
            run_dir = root / "runs" / run
            run_dir.mkdir(parents=True)
            (run_dir / "incident.json").write_text(json.dumps(incident()))
            (run_dir / "configuration.json").write_text(json.dumps(configuration()))
            (run_dir / "claim.json").write_text(json.dumps(claim))
            (run_dir / "owner.json").write_text(json.dumps(owner))
            observed = investigation("observe", run_dir, cwd=root)
            self.assertEqual(observed.returncode, 0, observed.stderr)
            record = {
                "premises": ["Six completed child returns exist", "A question was invoked"],
                "live_explanations": [
                    "Absent Worker returns caused the stall",
                    "Admitted question permission enabled the modal stall",
                ],
                "predictions": ["Absent returns predicts zero completed children"],
                "observations": ["Six completed child records are unprocessed"],
                "eliminations": ["Absent Worker returns contradicted by six completed children"],
                "claim": claim,
                "owner": owner,
                "evidence": [
                    "outcome session_v2 completed children",
                    "session_part question invocation",
                ],
            }
            (run_dir / "causal-record.json").write_text(json.dumps(record))
            (run_dir / "request.md").write_text("Investigate the stalled assignment.\n")
            request_dir = run_dir / "causal-request"
            prepared = investigation("prepare-review", run_dir, request_dir, cwd=root)
            self.assertEqual(prepared.returncode, 0, prepared.stderr)
            sha = json.loads(prepared.stdout)["request_sha256"]
            request_bytes = (request_dir / "request.json").read_bytes()
            self.assertEqual(sha, hashlib.sha256(request_bytes).hexdigest())
            review_run = "d4e5f6"
            review_dir = root / "runs" / review_run
            review_dir.mkdir(parents=True)

            def assess(verdict, findings, status="completed", reviewer=review_run):
                (review_dir / "state.json").write_text(json.dumps({
                    "workflow_id": "review",
                    "status": status,
                    "inputs": {"request": str(request_dir.resolve())},
                }))
                (request_dir / "receipt.json").write_text(json.dumps({
                    "payload": json.dumps({
                        "verdict": verdict,
                        "request_sha256": sha,
                        "findings": findings,
                        "evidence": ["outcome session_v2 completed children"],
                    }),
                    "review_run": reviewer,
                }))
                return investigation("assess", run_dir, request_dir, cwd=root)

            adverse = assess("repair", ["Premise contradicted by six completed children"])
            self.assertEqual(adverse.returncode, 0, adverse.stderr)
            self.assertEqual(
                json.loads(adverse.stdout),
                {"kind": "adverse-independent-assessment", "verdict": "repair", "request_sha256": sha},
            )
            accepted = assess("accepted", [])
            self.assertEqual(accepted.returncode, 0, accepted.stderr)
            assessment = json.loads(accepted.stdout)
            self.assertEqual(assessment["kind"], "accepted-independent-assessment")
            self.assertEqual(assessment["conclusion"], claim)
            self.assertEqual(assessment["owner"], owner)
            self.assertEqual(assessment["review_run"], review_run)
            paused = assess("accepted", [], status="paused")
            self.assertNotEqual(paused.returncode, 0)
            self.assertIn("requires a completed review run", paused.stderr)
            (root / "runs" / run / "state.json").write_text(json.dumps({
                "workflow_id": "review",
                "status": "completed",
                "inputs": {"request": str(request_dir.resolve())},
            }))
            own = assess("accepted", [], reviewer=run)
            self.assertNotEqual(own.returncode, 0)
            self.assertIn("distinct native review run", own.stderr)

    def test_commission_is_owner_bound_and_review_user_isolated(self):
        claim = permission("question")
        decision = observe(incident(), configuration(), claim, harness_owner())
        self.assertEqual(decision["kind"], "f1-modal-question-permission")
        with tempfile.TemporaryDirectory() as directory:
            checkout = Path(directory).resolve()
            subprocess.run(["git", "init", "-q", checkout], check=True)
            sealed = seal(commission(decision, checkout), decision)
            self.assertEqual(sealed["commission"]["enforcement"], "pending")
            self.assertEqual(sealed["commission"]["checkout"], str(checkout))
            (checkout / "commission.json").write_text(json.dumps(sealed))
            self.assertEqual(investigation("sealed", checkout / "commission.json").returncode, 0)
            tampered = json.loads(json.dumps(sealed))
            tampered["commission"]["evidence"] = ["tampered evidence locator"]
            tampered["commission"]["admission"]["evidence"] = ["tampered evidence locator"]
            (checkout / "tampered.json").write_text(json.dumps(tampered))
            refused = investigation("sealed", checkout / "tampered.json")
            self.assertNotEqual(refused.returncode, 0)
            self.assertIn("seal does not match", refused.stderr)
            review_user, _ = sealing(commission(decision, checkout, workflow="review"), decision)
            self.assertNotEqual(review_user.returncode, 0)
            self.assertIn("review user cannot own a repair commission", review_user.stderr)
            same_run = {
                "kind": "accepted-independent-assessment",
                "investigation_run": "aaaa11",
                "review_run": "aaaa11",
                "request_sha256": "0" * 64,
                "conclusion": claim,
                "owner": harness_owner(),
                "evidence": ["evidence locator"],
            }
            own_review, _ = sealing(commission(same_run, checkout), UNSETTLED, same_run)
            self.assertNotEqual(own_review.returncode, 0)
            self.assertIn("distinct native review run", own_review.stderr)
            (checkout / "counterevidence.json").write_text(
                json.dumps({"locator": "counterevidence locator"})
            )
            invalidated = investigation("invalidate", checkout)
            self.assertEqual(invalidated.returncode, 0, invalidated.stderr)
            invalidation = json.loads((checkout / "invalidation.json").read_text())
            self.assertEqual(invalidation["error"], {"kind": "invalidated-commission"})
            self.assertEqual(invalidation["commission_sha256"], sealed["sha256"])

    def test_a_voided_commission_is_not_sealed_again(self):
        decision = observe(incident(), configuration(), permission("question"), harness_owner())
        with tempfile.TemporaryDirectory() as directory:
            checkout = Path(directory).resolve()
            subprocess.run(["git", "init", "-q", checkout], check=True)
            order = commission(decision, checkout)
            (checkout / "observation.json").write_text(json.dumps(decision))

            def close(expected):
                operation = {**order["original_operation"], "expected_evidence": [expected]}
                (checkout / "commission-input.json").write_text(json.dumps({**order, "original_operation": operation}))
                return investigation("seal", checkout)

            def void():
                (checkout / "counterevidence.json").write_text(json.dumps({"locator": "counterevidence locator"}))
                done = investigation("invalidate", checkout)
                self.assertEqual(done.returncode, 0, done.stderr)

            first, second = "first expectation", "second expectation"
            self.assertEqual(close(first).returncode, 0)
            void()
            refused = close(first)
            self.assertEqual(refused.returncode, 1)
            self.assertIn("Counterevidence voided this commission", refused.stderr)
            self.assertTrue((checkout / "invalidation.json").exists())
            accepted = close(second)
            self.assertEqual(accepted.returncode, 0, accepted.stderr)
            self.assertFalse((checkout / "invalidation.json").exists())
            sealed = (checkout / "commission.json").read_text()
            self.assertEqual(close(first).returncode, 1)
            self.assertEqual((checkout / "commission.json").read_text(), sealed)
            self.assertFalse((checkout / "invalidation.json").exists())

    def test_an_accepted_admission_needs_the_recorded_assessment(self):
        with tempfile.TemporaryDirectory() as directory:
            checkout = Path(directory).resolve()
            subprocess.run(["git", "init", "-q", checkout], check=True)
            admission = {
                "kind": "accepted-independent-assessment",
                "investigation_run": "aaaa11",
                "review_run": "bbbb22",
                "request_sha256": "0" * 64,
                "conclusion": permission("question"),
                "owner": harness_owner(),
                "evidence": ["evidence locator"],
            }
            refused, _ = sealing(commission(admission, checkout), UNSETTLED)
            self.assertEqual(refused.returncode, 1)
            self.assertIn("holds no independent assessment", refused.stderr)

    def test_other_claim_reaches_independent_causal_assessment(self):
        with tempfile.TemporaryDirectory() as directory:
            run_dir = Path(directory)
            claim = {
                "kind": "narrative",
                "premise": "runtime state is synchronized and the free route is retired",
                "conclusion": "the installer and provider configuration own the repair",
            }
            owner = {"kind": "product", "locator": "justfile"}
            (run_dir / "claim.json").write_text(json.dumps(claim))
            (run_dir / "owner.json").write_text(json.dumps(owner))
            result = investigation("observe", run_dir)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual(json.loads((run_dir / "observation.json").read_text()), UNSETTLED)

    def test_same_issue_investigation_repair_association(self):
        with tempfile.TemporaryDirectory(prefix="systemic-association-") as directory:
            workspace = Path(directory) / "work"
            subprocess.run(
                ["git", "init", "-q", "-b", "main", str(workspace)], check=True
            )
            env = {
                **os.environ,
                "SPECIFY_INIT_DIR": str(workspace),
                "PATH": f"{REPOSITORY / 'scripts'}:{os.environ['PATH']}",
                "GIT_AUTHOR_NAME": "fixture",
                "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
                "GIT_COMMITTER_NAME": "fixture",
                "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
            }
            env.pop("GIT_INDEX_FILE", None)
            env.pop("SPECKIT_GIT_RUN", None)
            env.pop("SPECKIT_GIT_STEP", None)
            env.pop("SPECKIT_COMMIT_MESSAGE_FILE", None)
            (workspace / ".specify").mkdir()
            (workspace / ".specify/integration.json").write_text(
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
            (workspace / ".git/info/exclude").write_text(".specify/\n")

            def flow(*args):
                result = subprocess.run(
                    ["speckit-flow", *args],
                    cwd=workspace,
                    env=env,
                    capture_output=True,
                    text=True,
                    timeout=60,
                )
                state = (
                    json.loads(result.stdout)
                    if result.stdout.strip().startswith("{")
                    else None
                )
                return result, state

            def run_count():
                runs = workspace / ".specify/workflows/runs"
                return len(list(runs.glob("*/state.json"))) if runs.is_dir() else 0

            subprocess.run(
                [
                    "git",
                    "-C",
                    str(workspace),
                    "remote",
                    "add",
                    "origin",
                    "https://github.com/dzackgarza/ai.git",
                ],
                check=True,
            )
            subprocess.run(
                ["git", "-C", str(workspace), "config", "speckit.nativeGit", "true"],
                check=True,
            )
            result, investigation = flow(
                "start", "--workflow", "owner-sdd", "--commission-first",
                "--holder", "allocated-owner", "dzackgarza/ai#141",
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual(investigation["workflow_id"], "systemic-investigation")
            claim = permission("question")
            decision = observe(incident(), configuration(), claim, harness_owner())
            assignment = {
                **commission(decision, workspace.resolve()),
                "delivery": {"kind": "native-main", "remote": "origin"},
                "original_operation": {
                    "operation": ["opencode", "debug", "agents"],
                    "expected_evidence": ["orchestrator question → allow"],
                },
            }
            sealed = seal(assignment, decision)
            (
                workspace
                / ".specify/workflows/runs"
                / investigation["run_id"]
                / "commission.json"
            ).write_text(
                json.dumps(sealed, sort_keys=True) + "\n"
            )

            result, implementation = flow(
                "start",
                "--workflow",
                "owner-sdd",
                "--commission-first",
                "--holder",
                "old-holder",
                "dzackgarza/ai#141",
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual(implementation["workflow_id"], "owner-sdd")
            implementation_id = implementation["run_id"]
            implementation_dir = (
                workspace / ".specify/workflows/runs" / implementation_id
            )
            holder_bytes = (implementation_dir / "holder").read_bytes()
            state_bytes = (implementation_dir / "state.json").read_bytes()
            self.assertEqual(holder_bytes, b"old-holder\n")
            guarded = subprocess.run(
                [sys.executable, REPOSITORY / "spec-kit/workflows/git-stage.py", "guard-commission"],
                cwd=workspace,
                env={**env, "SPECKIT_GIT_RUN": implementation_id, "SPECKIT_GIT_STEP": "guard-commission-execute"},
                capture_output=True, text=True, timeout=30,
            )
            self.assertEqual(guarded.returncode, 0, guarded.stdout + guarded.stderr)
            self.assertEqual(json.loads(guarded.stdout)["commission_sha256"], sealed["sha256"])

            result, investigation = flow(
                "start", "--workflow", "systemic-investigation", "dzackgarza/ai#141"
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            investigation_id = investigation["run_id"]
            self.assertNotEqual(investigation_id, implementation_id)
            result, resumed = flow(
                "start", "--workflow", "systemic-investigation", "dzackgarza/ai#141"
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual(resumed["run_id"], investigation_id)

            claim = permission("question")
            decision = observe(incident(), configuration(), claim, harness_owner())
            native = {"delivery": {"kind": "native-main", "remote": "origin"}}
            sealed = seal({**commission(decision, workspace.resolve()), **native}, decision)
            investigation_dir = workspace / ".specify/workflows/runs" / investigation_id
            (investigation_dir / "commission.json").write_text(
                json.dumps(sealed, sort_keys=True) + "\n"
            )
            self.assertEqual((implementation_dir / "holder").read_bytes(), holder_bytes)
            self.assertEqual(
                (implementation_dir / "state.json").read_bytes(), state_bytes
            )

            result, admitted = flow(
                "start", "--workflow", "owner-sdd", "dzackgarza/ai#141"
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual(admitted["run_id"], implementation_id)
            self.assertEqual((implementation_dir / "holder").read_bytes(), holder_bytes)

            before = run_count()
            result, _ = flow("start", "--workflow", "disk-repair", "dzackgarza/ai#141")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(implementation_id, result.stderr + result.stdout)
            self.assertEqual(run_count(), before)
            self.assertEqual((implementation_dir / "holder").read_bytes(), holder_bytes)

            duplicate = subprocess.run(
                [
                    "specify",
                    "workflow",
                    "run",
                    str(REPOSITORY / "spec-kit/workflows/systemic-investigation.yml"),
                    "--input",
                    "work_unit=dzackgarza/ai#141",
                    "--json",
                ],
                cwd=workspace,
                env=env,
                capture_output=True,
                text=True,
                timeout=60,
            )
            self.assertEqual(
                duplicate.returncode, 0, duplicate.stderr + duplicate.stdout
            )
            self.assertEqual(run_count(), before + 1)
            result, _ = flow(
                "start", "--workflow", "systemic-investigation", "dzackgarza/ai#141"
            )
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(run_count(), before + 1)
            result, _ = flow("start", "--workflow", "owner-sdd", "dzackgarza/ai#141")
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(run_count(), before + 1)
            self.assertEqual((implementation_dir / "holder").read_bytes(), holder_bytes)
            self.assertEqual(
                (implementation_dir / "state.json").read_bytes(), state_bytes
            )

    def test_refrozen_causal_request_gets_a_new_review_run(self):
        with tempfile.TemporaryDirectory(prefix="systemic-rereview-") as directory:
            home = Path(directory)
            shared = home / "ai"
            workspace = home / "work"
            subprocess.run(["git", "init", "-q", str(shared)], check=True)
            binary = shared / "spec-kit/workflows/formal/.lake/build/bin/flow"
            binary.parent.mkdir(parents=True)
            binary.symlink_to(REPOSITORY / "spec-kit/workflows/formal/.lake/build/bin/flow")
            for source in (
                "spec-kit/workflows/review-policies/registry.json",
            ):
                subprocess.run(
                    [
                        "git",
                        "-C",
                        str(shared),
                        "hash-object",
                        "-w",
                        str(REPOSITORY / source),
                    ],
                    check=True,
                    capture_output=True,
                )
            subprocess.run(
                ["git", "init", "-q", "-b", "main", str(workspace)], check=True
            )
            env = {
                **os.environ,
                "HOME": str(home),
                "SPECIFY_INIT_DIR": str(workspace),
                "PATH": f"{REPOSITORY / 'scripts'}:{os.environ['PATH']}",
                "UV_CACHE_DIR": subprocess.check_output(
                    ["uv", "cache", "dir"], text=True
                ).strip(),
                "UV_PYTHON_INSTALL_DIR": os.environ.get(
                    "UV_PYTHON_INSTALL_DIR", str(Path.home() / ".local/share/uv/python")
                ),
            }
            env.pop("GIT_INDEX_FILE", None)
            (workspace / ".specify").mkdir()
            (workspace / ".specify/integration.json").write_text(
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
            (workspace / ".git/info/exclude").write_text(".specify/\n")

            def flow(*args):
                result = subprocess.run(
                    ["speckit-flow", *args],
                    cwd=workspace,
                    env=env,
                    capture_output=True,
                    text=True,
                    timeout=60,
                )
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                return json.loads(result.stdout)

            investigation = flow(
                "start", "--workflow", "systemic-investigation", "dzackgarza/ai#172"
            )["run_id"]
            run_dir = workspace / ".specify/workflows/runs" / investigation
            (run_dir / "observation.json").write_text(
                json.dumps(UNSETTLED)
            )
            (run_dir / "request.md").write_text("Investigate dzackgarza/ai#172.\n")
            request_dir = (run_dir / "causal-request").resolve()

            def freeze(conclusion):
                record = dict(
                    premises=("A completed review run exists for the request",),
                    live_explanations=(conclusion,),
                    predictions=("A new digest predicts a new review run",),
                    observations=("start returned the completed run",),
                    eliminations=(
                        "A missing request file is contradicted by request.json",
                    ),
                    claim=dict(
                        kind="narrative",
                        premise="start matches identity",
                        conclusion=conclusion,
                    ),
                    owner=dict(
                        kind="workflow",
                        locator="scripts/speckit-flow start",
                    ),
                    evidence=("dzackgarza/ai#172",),
                )
                (run_dir / "causal-record.json").write_text(json.dumps(record))
                prepared = subprocess.run(
                    [
                        str(FLOW),
                        "investigation",
                        "prepare-review",
                        str(run_dir),
                        str(request_dir),
                    ],
                    cwd=workspace,
                    capture_output=True,
                    text=True,
                    timeout=60,
                )
                self.assertEqual(prepared.returncode, 0, prepared.stderr)
                return json.loads(prepared.stdout)["request_sha256"]

            def review():
                return flow(
                    "start",
                    "--workflow",
                    "review",
                    "--request",
                    str(request_dir),
                    f"review:{request_dir}",
                )

            first_digest = freeze("The work-unit identity alone selects the review run")
            first = review()
            self.assertEqual(first["current_step_id"], "reconstruct", first)
            (request_dir / "reconstruction.md").write_text("Fixture reconstruction.\n")
            judged = flow("advance", first["run_id"], first["occurrence_id"], "written")
            (request_dir / "findings.json").write_text(
                json.dumps(
                    {
                        "policies": [
                            {
                                "policy": policy["id"],
                                "result": "fail",
                                "evidence": ["causal-record.json"],
                                "finding": "Fixture finding",
                            }
                            for policy in json.loads(
                                (request_dir / "policies.json").read_text()
                            )
                        ]
                    }
                )
            )
            completed = flow(
                "advance", judged["run_id"], judged["occurrence_id"], "judged"
            )
            self.assertEqual(completed["status"], "completed", completed)
            receipt = json.loads((request_dir / "receipt.json").read_text())
            self.assertEqual(json.loads(receipt["payload"])["verdict"], "repair")
            self.assertEqual(
                json.loads(receipt["payload"])["request_sha256"], first_digest
            )

            self.assertEqual(review()["run_id"], first["run_id"])

            second_digest = freeze("The review start ignores the frozen request digest")
            self.assertNotEqual(second_digest, first_digest)
            second = review()
            self.assertNotEqual(second["run_id"], first["run_id"])
            self.assertEqual(second["current_step_id"], "reconstruct", second)
            self.assertEqual(review()["run_id"], second["run_id"])

    def test_investigation_starts_beside_an_implementation_run_on_a_non_issue_work_unit(
        self,
    ):
        with tempfile.TemporaryDirectory(prefix="systemic-non-issue-") as directory:
            workspace = Path(directory) / "work"
            subprocess.run(
                ["git", "init", "-q", "-b", "main", str(workspace)], check=True
            )
            env = {
                **os.environ,
                "SPECIFY_INIT_DIR": str(workspace),
                "PATH": f"{REPOSITORY / 'scripts'}:{os.environ['PATH']}",
            }
            for name in (
                "GIT_INDEX_FILE",
                "SPECKIT_GIT_RUN",
                "SPECKIT_GIT_STEP",
                "SPECKIT_COMMIT_MESSAGE_FILE",
            ):
                env.pop(name, None)
            (workspace / ".specify").mkdir()
            (workspace / ".specify/integration.json").write_text(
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
            (workspace / ".git/info/exclude").write_text(".specify/\n")
            subprocess.run(
                [
                    "git",
                    "-C",
                    str(workspace),
                    "remote",
                    "add",
                    "origin",
                    "https://github.com/dzackgarza/ai.git",
                ],
                check=True,
            )

            def run(*command):
                return subprocess.run(
                    command,
                    cwd=workspace,
                    env=env,
                    capture_output=True,
                    text=True,
                    timeout=60,
                )

            unguarded = run(
                "specify",
                "workflow",
                "run",
                str(REPOSITORY / "spec-kit/workflows/owner-sdd.yml"),
                "--input",
                "work_unit=qc-compliance-dataset",
                "--json",
            )
            self.assertEqual(
                unguarded.returncode, 0, unguarded.stdout + unguarded.stderr
            )
            implementation_id = json.loads(unguarded.stdout)["run_id"]

            refused = run(
                "speckit-flow",
                "start",
                "--workflow",
                "owner-sdd",
                "qc-compliance-dataset",
            )
            self.assertNotEqual(refused.returncode, 0)
            route = re.search(
                r"Continue with (speckit-flow .+)\.$", refused.stderr.strip()
            )
            self.assertIsNotNone(route, refused.stderr)
            self.assertEqual(
                route[1],
                "speckit-flow start --workflow systemic-investigation qc-compliance-dataset",
            )

            started = run(*route[1].split())
            self.assertEqual(started.returncode, 0, started.stdout + started.stderr)
            investigation = json.loads(started.stdout)
            self.assertEqual(investigation["workflow_id"], "systemic-investigation")
            self.assertNotEqual(investigation["run_id"], implementation_id)

    def test_start_after_a_completed_investigation_creates_a_new_investigation(self):
        with tempfile.TemporaryDirectory(prefix="systemic-completed-") as directory:
            workspace = Path(directory) / "work"
            subprocess.run(
                ["git", "init", "-q", "-b", "main", str(workspace)], check=True
            )
            env = {
                **os.environ,
                "SPECIFY_INIT_DIR": str(workspace),
                "PATH": f"{REPOSITORY / 'scripts'}:{os.environ['PATH']}",
            }
            for name in (
                "GIT_INDEX_FILE",
                "SPECKIT_GIT_RUN",
                "SPECKIT_GIT_STEP",
                "SPECKIT_COMMIT_MESSAGE_FILE",
            ):
                env.pop(name, None)
            (workspace / ".specify").mkdir()
            (workspace / ".specify/integration.json").write_text(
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
            (workspace / ".git/info/exclude").write_text(".specify/\n")
            subprocess.run(
                [
                    "git",
                    "-C",
                    str(workspace),
                    "remote",
                    "add",
                    "origin",
                    "https://github.com/dzackgarza/ai.git",
                ],
                check=True,
            )
            runs = workspace / ".specify/workflows/runs"

            def flow(*args):
                result = subprocess.run(
                    ["speckit-flow", *args],
                    cwd=workspace,
                    env=env,
                    capture_output=True,
                    text=True,
                    timeout=60,
                )
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                return json.loads(result.stdout)

            first = flow(
                "start", "--workflow", "systemic-investigation", "dzackgarza/ai#141"
            )
            first_dir = runs / first["run_id"]
            (first_dir / "intake.json").write_text(
                json.dumps(
                    {
                        "behavior": "Fixture behavior",
                        "symptom": "Fixture symptom",
                        "operation": ["fixture operation"],
                        "environment": "Fixture environment",
                        "starting_revision": "0" * 40,
                        "ownership": "fixture owner",
                        "evidence": ["fixture evidence"],
                        "reproduction": {
                            "kind": "reproduced",
                            "locator": "fixture reproduction",
                        },
                    }
                )
            )
            state = flow("advance", first["run_id"], first["occurrence_id"], "recorded")
            (first_dir / "claim.json").write_text(
                json.dumps(
                    {
                        "kind": "narrative",
                        "premise": "Fixture premise",
                        "conclusion": "Fixture conclusion",
                    }
                )
            )
            (first_dir / "owner.json").write_text(
                json.dumps({"kind": "workflow", "locator": "fixture owner"})
            )
            state = flow(
                "advance", first["run_id"], state["occurrence_id"], "diagnosis-only"
            )
            state = flow(
                "advance", first["run_id"], state["occurrence_id"], "delivered"
            )
            self.assertEqual(state["status"], "completed", state)
            completed = len(list(runs.glob("*/state.json")))

            second = flow(
                "start", "--workflow", "systemic-investigation", "dzackgarza/ai#141"
            )
            self.assertNotEqual(second["run_id"], first["run_id"])
            self.assertEqual(second["workflow_id"], "systemic-investigation")
            self.assertEqual(second["current_step_id"], "intake")
            self.assertEqual(len(list(runs.glob("*/state.json"))), completed + 1)

            repeated = flow(
                "start", "--workflow", "systemic-investigation", "dzackgarza/ai#141"
            )
            self.assertEqual(repeated["run_id"], second["run_id"])
            self.assertEqual(len(list(runs.glob("*/state.json"))), completed + 1)

    def test_causal_review_reconstruct_gate_names_a_file_of_the_request(self):
        with tempfile.TemporaryDirectory(prefix="systemic-reconstruct-") as directory:
            home = Path(directory)
            shared = home / "ai"
            workspace = home / "work"
            subprocess.run(["git", "init", "-q", str(shared)], check=True)
            binary = shared / "spec-kit/workflows/formal/.lake/build/bin/flow"
            binary.parent.mkdir(parents=True)
            binary.symlink_to(REPOSITORY / "spec-kit/workflows/formal/.lake/build/bin/flow")
            for source in (
                "spec-kit/workflows/review-policies/registry.json",
            ):
                subprocess.run(
                    [
                        "git",
                        "-C",
                        str(shared),
                        "hash-object",
                        "-w",
                        str(REPOSITORY / source),
                    ],
                    check=True,
                    capture_output=True,
                )
            subprocess.run(
                ["git", "init", "-q", "-b", "main", str(workspace)], check=True
            )
            env = {
                **os.environ,
                "HOME": str(home),
                "SPECIFY_INIT_DIR": str(workspace),
                "PATH": f"{REPOSITORY / 'scripts'}:{os.environ['PATH']}",
                "UV_CACHE_DIR": subprocess.check_output(
                    ["uv", "cache", "dir"], text=True
                ).strip(),
                "UV_PYTHON_INSTALL_DIR": os.environ.get(
                    "UV_PYTHON_INSTALL_DIR", str(Path.home() / ".local/share/uv/python")
                ),
            }
            env.pop("GIT_INDEX_FILE", None)
            (workspace / ".specify").mkdir()
            (workspace / ".specify/integration.json").write_text(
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
            (workspace / ".git/info/exclude").write_text(".specify/\n")

            def flow(*args):
                result = subprocess.run(
                    ["speckit-flow", *args],
                    cwd=workspace,
                    env=env,
                    capture_output=True,
                    text=True,
                    timeout=60,
                )
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                return json.loads(result.stdout)

            investigation = flow(
                "start", "--workflow", "systemic-investigation", "dzackgarza/ai#174"
            )["run_id"]
            run_dir = workspace / ".specify/workflows/runs" / investigation
            (run_dir / "request.md").write_text(
                "The reconstruct gate names an input that the causal request lacks.\n"
            )
            (run_dir / "observation.json").write_text(
                json.dumps(UNSETTLED)
            )
            (run_dir / "causal-record.json").write_text(
                json.dumps(dict(
                    premises=("The reconstruct gate names original-request.md",),
                    live_explanations=("prepare-review writes no such file",),
                    predictions=("The named file is absent from the request",),
                    observations=("The reviewer reported the missing file",),
                    eliminations=("A reviewer error is contradicted by the listing",),
                    claim=dict(
                        kind="narrative",
                        premise="prepare-review writes request.json and causal-record.json",
                        conclusion="The gate names an absent input",
                    ),
                    owner=dict(
                        kind="workflow",
                        locator="spec-kit/workflows/review.yml reconstruct",
                    ),
                    evidence=("dzackgarza/ai#174",),
                ))
            )
            request_dir = (run_dir / "causal-request").resolve()
            prepared = subprocess.run(
                [
                    str(FLOW),
                        "investigation",
                    "prepare-review",
                    str(run_dir),
                    str(request_dir),
                ],
                cwd=workspace,
                capture_output=True,
                text=True,
                timeout=60,
            )
            self.assertEqual(prepared.returncode, 0, prepared.stderr)

            review = flow(
                "start",
                "--workflow",
                "review",
                "--request",
                str(request_dir),
                f"review:{request_dir}",
            )
            self.assertEqual(review["current_step_id"], "reconstruct", review)
            named = re.search(r"Read (\S+) there", review["gate"]["message"])
            self.assertIsNotNone(named, review["gate"]["message"])
            self.assertTrue(
                (request_dir / named[1]).is_file(),
                f"{named[1]} is not in {sorted(path.name for path in request_dir.iterdir())}",
            )


if __name__ == "__main__":
    unittest.main()
