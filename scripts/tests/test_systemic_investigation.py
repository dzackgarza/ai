import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import native_operations as no
import systemic_investigation as si
from pydantic import ValidationError

REPOSITORY = Path(__file__).resolve().parents[2]
ADAPTER = REPOSITORY / "scripts/systemic_investigation.py"
SESSION = "ses_d87057280ffeX3NysMA50wKsMM"


def children(count):
    return tuple(
        no.CompletedChildResult(
            locator=si.EvidenceLocator(f"outcome session {SESSION} child {index}"),
            unprocessed=True,
        )
        for index in range(count)
    )


def effective(agent, action, resolved, matched="*", denials=()):
    return no.EffectiveAgent(
        agent=agent,
        action=action,
        resolved=resolved,
        matched_action=matched,
        later_matching_denials=denials,
    )


def configuration(
    question_resolved="allow",
    question_denials=(),
    edit_resolved="allow",
    edit_denials=(),
    general_resolved="deny",
):
    return si.EffectiveConfiguration(
        locator=si.EvidenceLocator("opencode debug agents effective permissions"),
        orchestrator_question=effective(
            "orchestrator", "question", question_resolved, denials=question_denials
        ),
        orchestrator_edit=effective(
            "orchestrator", "edit", edit_resolved, denials=edit_denials
        ),
        general_question=effective(
            "general", "question", general_resolved, matched="question"
        ),
    )


def incident(action="question", incident_id="dzackgarza/ai#141-f1", child_count=6):
    results = children(child_count)
    return si.IncidentEvidence(
        incident=no.StableWorkUnitId(incident_id),
        invocation=no.ToolInvocation(
            record_type="session_part",
            session_id=no.SessionId(SESSION),
            action=action,
            locator=si.EvidenceLocator(
                f"session_part {action} invocation in {SESSION}"
            ),
        ),
        outcome=no.ModalOutcome(
            record_type="session_v2",
            unattended=True,
            modal=True,
            completed_children=results,
        ),
        completed_child_results=results,
    )


def harness_owner():
    return si.HarnessPermissionOwner()


def commission(admission, checkout, workflow="owner-sdd"):
    return si.RepairCommission(
        issue=si.IssueId.parse("dzackgarza/ai#141"),
        assignment=no.Assignment(issue=si.IssueId.parse("dzackgarza/ai#141")),
        admission=admission,
        conclusion=admission.conclusion,
        owner=admission.owner,
        evidence=admission.evidence,
        repository=no.RepositorySlug("dzackgarza/ai"),
        checkout=si.CheckoutPath(checkout),
        repair_workflow=si.WorkflowId(workflow),
        route=no.StartRoute(
            workflow=si.WorkflowId("owner-sdd"),
            work_unit=no.StableWorkUnitId("dzackgarza/ai#141"),
        ),
        delivery=si.NativeMainDelivery(remote="origin"),
        original_operation=no.OriginalOperation(
            operation=("opencode", "debug", "agents"),
            expected_evidence=(
                si.EvidenceLocator("effective permissions for orchestrator"),
            ),
        ),
    )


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
            decision = si.observe_permission_admission(
                incident(), configuration(),
                si.PermissionAdmittedAction(agent="orchestrator", action="question"),
                harness_owner(),
            )
            native = commission(decision, checkout)
            existing = native.model_copy(update={
                "delivery": si.ExistingWorkflowDelivery(workflow=native.repair_workflow)
            })

            def verify(route, revision):
                sealed = si.seal_commission(route, decision)
                (root / "commission.json").write_text(sealed.model_dump_json())
                (root / "delivery.json").write_text(json.dumps({
                    "tested_sha": revision, "published_sha": revision,
                    "consumer_evidence": ["consumer"], "original_operation_evidence": ["operation"],
                }))
                return subprocess.run(
                    [sys.executable, ADAPTER, "verify", root], cwd=root,
                    capture_output=True, text=True,
                )

            result = verify(existing, tested)
            self.assertEqual(result.returncode, 0, result.stderr)
            receipt = si.DeliveryVerification.model_validate_json(result.stdout)
            self.assertEqual(receipt.fetched_ref, "refs/heads/develop")
            self.assertEqual(receipt.fetched_revision, si.GitRevision(tip))
            self.assertEqual(receipt.tested_sha, si.GitRevision(tested))
            self.assertTrue(receipt.tested_sha_is_ancestor)
            main = verify(native, tested)
            self.assertEqual(main.returncode, 0, main.stderr)
            native_receipt = si.DeliveryVerification.model_validate_json(main.stdout)
            self.assertEqual(native_receipt.fetched_ref, "refs/heads/main")
            self.assertEqual(native_receipt.fetched_revision, si.GitRevision(tested))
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
            decision = si.observe_permission_admission(
                incident(), configuration(),
                si.PermissionAdmittedAction(agent="orchestrator", action="question"),
                harness_owner(),
            )
            sealed = si.seal_commission(commission(decision, owner), decision)
            (caller / "commission.json").write_text(sealed.model_dump_json())
            (caller / "delivery.json").write_text(json.dumps({
                "tested_sha": sha, "published_sha": sha,
                "consumer_evidence": ["caller"], "original_operation_evidence": ["owner"],
            }))
            result = subprocess.run(
                [sys.executable, ADAPTER, "verify", caller], cwd=caller,
                capture_output=True, text=True,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            verified = si.DeliveryVerification.model_validate_json(result.stdout)
            self.assertEqual(verified.fetched_revision, si.GitRevision(sha))

    def test_f1_and_f2_mechanical_admission(self):
        claim = si.PermissionAdmittedAction(agent="orchestrator", action="question")
        owner = harness_owner()
        evidence = incident()
        decision = si.observe_permission_admission(
            evidence, configuration(), claim, owner
        )
        self.assertIsInstance(decision, si.F1MechanicalMatch)
        self.assertEqual(decision.conclusion, claim)
        self.assertEqual(decision.owner, owner)
        self.assertEqual(
            decision.evidence,
            (
                evidence.invocation.locator,
                si.EvidenceLocator("opencode debug agents effective permissions"),
                *(child.locator for child in evidence.completed_child_results),
            ),
        )
        denied = si.observe_permission_admission(
            evidence,
            configuration(
                question_denials=(
                    no.PermissionRule(action="question", resource="*", effect="deny"),
                )
            ),
            claim,
            owner,
        )
        self.assertEqual(denied, si.PredicateUnsettled(reason="conflicting"))
        short = si.observe_permission_admission(
            incident(child_count=5), configuration(), claim, owner
        )
        self.assertEqual(short, si.PredicateUnsettled(reason="conflicting"))
        general_allowed = si.observe_permission_admission(
            evidence, configuration(general_resolved="allow"), claim, owner
        )
        self.assertEqual(general_allowed, si.PredicateUnsettled(reason="conflicting"))

        edit_claim = si.PermissionAdmittedAction(agent="orchestrator", action="edit")
        edit_evidence = incident(
            action="edit", incident_id="dzackgarza/ai#141-f2", child_count=2
        )
        edit_decision = si.observe_permission_admission(
            edit_evidence, configuration(), edit_claim, owner
        )
        self.assertIsInstance(edit_decision, si.F2MechanicalMatch)
        self.assertEqual(edit_decision.conclusion, edit_claim)
        self.assertEqual(edit_decision.owner, owner)
        out_of_scope = si.observe_permission_admission(
            incident(action="edit", incident_id="dzackgarza/ai#999-f2", child_count=2),
            configuration(),
            edit_claim,
            owner,
        )
        self.assertEqual(out_of_scope, si.PredicateUnsettled(reason="unrecognized"))
        edit_denied = si.observe_permission_admission(
            edit_evidence,
            configuration(
                edit_denials=(
                    no.PermissionRule(action="edit", resource="*", effect="deny"),
                )
            ),
            edit_claim,
            owner,
        )
        self.assertEqual(edit_denied, si.PredicateUnsettled(reason="conflicting"))

    def test_false_decisive_label_requires_adverse_independent_assessment(self):
        claim = no.NarrativeCausalClaim(
            kind="narrative",
            premise="Worker returns were absent, decisively",
            conclusion="Absent Worker returns caused the modal stall with decisive confidence",
        )
        owner = no.OtherStructuralOwner(
            kind="worker-capacity",
            locator=si.EvidenceLocator("unprocessed completed child returns"),
        )
        unsettled = si.observe_permission_admission(
            incident(), configuration(), claim, owner
        )
        self.assertEqual(
            unsettled, si.PredicateUnsettled(reason="different-claim-or-owner")
        )
        canonical = si.PermissionAdmittedAction(agent="orchestrator", action="question")
        wrong_owner = si.observe_permission_admission(
            incident(), configuration(), canonical, owner
        )
        self.assertEqual(
            wrong_owner, si.PredicateUnsettled(reason="different-claim-or-owner")
        )
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            investigation = "a1b2c3"
            run_dir = root / "runs" / investigation
            run_dir.mkdir(parents=True)
            evidence = incident()
            (run_dir / "incident.json").write_text(evidence.model_dump_json())
            (run_dir / "configuration.json").write_text(
                configuration().model_dump_json()
            )
            (run_dir / "claim.json").write_text(claim.model_dump_json())
            (run_dir / "owner.json").write_text(owner.model_dump_json())
            observed = subprocess.run(
                [sys.executable, str(ADAPTER), "observe", str(run_dir)],
                cwd=root,
                capture_output=True,
                text=True,
                timeout=60,
            )
            self.assertEqual(observed.returncode, 0, observed.stderr)
            record = si.CausalRecord(
                premises=(
                    "Six completed child returns exist",
                    "A question was invoked",
                ),
                live_explanations=(
                    "Absent Worker returns caused the stall",
                    "Admitted question permission enabled the modal stall",
                ),
                predictions=("Absent returns predicts zero completed children",),
                observations=("Six completed child records are unprocessed",),
                eliminations=(
                    "Absent Worker returns contradicted by six completed children",
                ),
                claim=claim,
                owner=owner,
                evidence=(
                    si.EvidenceLocator("outcome session_v2 completed children"),
                    si.EvidenceLocator("session_part question invocation"),
                ),
            )
            (run_dir / "causal-record.json").write_text(record.model_dump_json())
            (run_dir / "request.md").write_text("Investigate the stalled assignment.\n")
            request_dir = run_dir / "causal-request"
            prepared = subprocess.run(
                [
                    sys.executable,
                    str(ADAPTER),
                    "prepare-review",
                    str(run_dir),
                    str(request_dir),
                ],
                cwd=root,
                capture_output=True,
                text=True,
                timeout=60,
            )
            self.assertEqual(prepared.returncode, 0, prepared.stderr)
            sha = json.loads(prepared.stdout)["request_sha256"]
            request_bytes = (request_dir / "request.json").read_bytes()
            self.assertEqual(sha, hashlib.sha256(request_bytes).hexdigest())
            self.assertEqual(si.request_file_sha256(request_dir).root, sha)
            review_run = "d4e5f6"
            review_dir = root / "runs" / review_run
            review_dir.mkdir(parents=True)
            (review_dir / "state.json").write_text(
                json.dumps(
                    {
                        "workflow_id": "review",
                        "status": "completed",
                        "inputs": {"request": str(request_dir.resolve())},
                    }
                )
            )
            (request_dir / "receipt.json").write_text(
                json.dumps(
                    {
                        "payload": json.dumps(
                            {
                                "verdict": "repair",
                                "request_sha256": sha,
                                "findings": [
                                    "Premise contradicted by six completed children"
                                ],
                                "evidence": ["outcome session_v2 completed children"],
                            }
                        ),
                        "review_run": review_run,
                    }
                )
            )
            adverse = si.load_review_assessment(
                request_dir, root / "runs", si.RunId(investigation)
            )
            self.assertIsInstance(adverse, si.AdverseCausalAssessment)
            self.assertEqual(adverse.verdict, "repair")
            self.assertEqual(adverse.request_sha256.root, sha)
            with self.assertRaises(ValueError):
                si.resolve_causal_admission(unsettled, adverse)
            with self.assertRaises(ValueError):
                si.resolve_causal_admission(unsettled)
            (request_dir / "receipt.json").write_text(
                json.dumps(
                    {
                        "payload": json.dumps(
                            {
                                "verdict": "accepted",
                                "request_sha256": sha,
                                "findings": [],
                                "evidence": ["outcome session_v2 completed children"],
                            }
                        ),
                        "review_run": review_run,
                    }
                )
            )
            accepted = si.load_review_assessment(
                request_dir, root / "runs", si.RunId(investigation)
            )
            self.assertIsInstance(accepted, si.AcceptedCausalAssessment)
            self.assertEqual(accepted.conclusion, claim)
            self.assertEqual(accepted.owner, owner)
            self.assertEqual(accepted.review_run.root, review_run)
            self.assertEqual(si.resolve_causal_admission(unsettled, accepted), accepted)

    def test_commission_is_owner_bound_and_review_user_isolated(self):
        claim = si.PermissionAdmittedAction(agent="orchestrator", action="question")
        decision = si.observe_permission_admission(
            incident(), configuration(), claim, harness_owner()
        )
        self.assertIsInstance(decision, si.F1MechanicalMatch)
        with tempfile.TemporaryDirectory() as directory:
            checkout = Path(directory).resolve()
            other_checkout = checkout / "elsewhere"
            sealed = si.seal_commission(commission(decision, checkout), decision)
            self.assertEqual(sealed.commission.enforcement, "pending")
            self.assertEqual(
                si.validate_commission_for(
                    sealed,
                    issue=si.IssueId.parse("dzackgarza/ai#141"),
                    repair_workflow=si.WorkflowId("owner-sdd"),
                    checkout=si.CheckoutPath(checkout),
                ),
                sealed.commission,
            )
            with self.assertRaises(ValueError):
                si.validate_commission_for(
                    sealed,
                    issue=si.IssueId.parse("dzackgarza/ai#141"),
                    repair_workflow=si.WorkflowId("writing"),
                    checkout=si.CheckoutPath(checkout),
                )
            with self.assertRaises(ValueError):
                si.validate_commission_for(
                    sealed,
                    issue=si.IssueId.parse("dzackgarza/ai#141"),
                    repair_workflow=si.WorkflowId("owner-sdd"),
                    checkout=si.CheckoutPath(other_checkout),
                )
            with self.assertRaises(ValueError):
                si.validate_commission_for(
                    sealed,
                    issue=si.IssueId.parse("dzackgarza/ai#142"),
                    repair_workflow=si.WorkflowId("owner-sdd"),
                    checkout=si.CheckoutPath(checkout),
                )
            tampered = sealed.model_dump(mode="json")
            tampered["commission"]["evidence"] = ["tampered evidence locator"]
            tampered["commission"]["admission"]["evidence"] = [
                "tampered evidence locator"
            ]
            tampered_sealed = si.SealedCommission.model_validate_json(
                json.dumps(tampered)
            )
            with self.assertRaises(ValueError):
                si.validate_commission_for(
                    tampered_sealed,
                    issue=si.IssueId.parse("dzackgarza/ai#141"),
                    repair_workflow=si.WorkflowId("owner-sdd"),
                    checkout=si.CheckoutPath(checkout),
                )
            with self.assertRaises(ValidationError):
                commission(decision, checkout, workflow="review")
            same_run = si.AcceptedCausalAssessment(
                investigation_run=si.RunId("aaaa11"),
                review_run=si.RunId("aaaa11"),
                request_sha256=si.Sha256("0" * 64),
                conclusion=claim,
                owner=harness_owner(),
                evidence=(si.EvidenceLocator("evidence locator"),),
            )
            with self.assertRaises(ValidationError):
                commission(same_run, checkout)
            with self.assertRaises(ValueError):
                si.validate_completed_review(
                    investigation_run=si.RunId("aaaa11"),
                    review_run=si.RunId("aaaa11"),
                    review_workflow="review",
                    review_status="completed",
                    request_sha256=si.Sha256("0" * 64),
                    expected_sha256=si.Sha256("0" * 64),
                    verdict="accepted",
                    conclusion=claim,
                    owner=harness_owner(),
                    evidence=(si.EvidenceLocator("evidence locator"),),
                )
            with self.assertRaises(ValueError):
                si.validate_completed_review(
                    investigation_run=si.RunId("aaaa11"),
                    review_run=si.RunId("bbbb22"),
                    review_workflow="review",
                    review_status="paused",
                    request_sha256=si.Sha256("0" * 64),
                    expected_sha256=si.Sha256("0" * 64),
                    verdict="accepted",
                    conclusion=claim,
                    owner=harness_owner(),
                    evidence=(si.EvidenceLocator("evidence locator"),),
                )
            invalidation = si.invalidate_commission(
                sealed, si.EvidenceLocator("counterevidence locator")
            )
            self.assertEqual(invalidation.error, si.AdmissionCounterevidence())
            self.assertEqual(invalidation.commission_sha256, sealed.sha256)

    def test_other_claim_reaches_independent_causal_assessment(self):
        with tempfile.TemporaryDirectory() as directory:
            run_dir = Path(directory)
            claim = no.NarrativeCausalClaim(
                kind="narrative",
                premise="runtime state is synchronized and the free route is retired",
                conclusion="the installer and provider configuration own the repair",
            )
            owner = no.OtherStructuralOwner(
                kind="product", locator=si.EvidenceLocator("justfile")
            )
            (run_dir / "claim.json").write_text(claim.model_dump_json())
            (run_dir / "owner.json").write_text(owner.model_dump_json())
            result = subprocess.run(
                [sys.executable, str(ADAPTER), "observe", str(run_dir)],
                capture_output=True,
                text=True,
                timeout=60,
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual(
                json.loads((run_dir / "observation.json").read_text()),
                {"kind": "predicate-unsettled", "reason": "different-claim-or-owner"},
            )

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
            claim = si.PermissionAdmittedAction(agent="orchestrator", action="question")
            decision = si.observe_permission_admission(
                incident(), configuration(), claim, harness_owner()
            )
            assignment = commission(decision, workspace.resolve()).model_copy(
                update={"original_operation": no.OriginalOperation(
                    operation=("opencode", "debug", "agents"),
                    expected_evidence=(si.EvidenceLocator("orchestrator question → allow"),),
                )}
            )
            sealed = si.seal_commission(assignment, decision)
            (
                workspace
                / ".specify/workflows/runs"
                / investigation["run_id"]
                / "commission.json"
            ).write_text(
                json.dumps(sealed.model_dump(mode="json"), sort_keys=True) + "\n"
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
            self.assertEqual(json.loads(guarded.stdout)["commission_sha256"], sealed.sha256.root)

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

            claim = si.PermissionAdmittedAction(agent="orchestrator", action="question")
            decision = si.observe_permission_admission(
                incident(), configuration(), claim, harness_owner()
            )
            sealed = si.seal_commission(
                commission(decision, workspace.resolve()), decision
            )
            investigation_dir = workspace / ".specify/workflows/runs" / investigation_id
            (investigation_dir / "commission.json").write_text(
                json.dumps(sealed.model_dump(mode="json"), sort_keys=True) + "\n"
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
            for source in (
                "spec-kit/workflows/research-review.py",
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
                si.PredicateUnsettled(
                    reason="different-claim-or-owner"
                ).model_dump_json()
            )
            (run_dir / "request.md").write_text("Investigate dzackgarza/ai#172.\n")
            request_dir = (run_dir / "causal-request").resolve()

            def freeze(conclusion):
                record = si.CausalRecord(
                    premises=("A completed review run exists for the request",),
                    live_explanations=(conclusion,),
                    predictions=("A new digest predicts a new review run",),
                    observations=("start returned the completed run",),
                    eliminations=(
                        "A missing request file is contradicted by request.json",
                    ),
                    claim=no.NarrativeCausalClaim(
                        kind="narrative",
                        premise="start matches identity",
                        conclusion=conclusion,
                    ),
                    owner=no.OtherStructuralOwner(
                        kind="workflow",
                        locator=si.EvidenceLocator("scripts/speckit-flow start"),
                    ),
                    evidence=(si.EvidenceLocator("dzackgarza/ai#172"),),
                )
                (run_dir / "causal-record.json").write_text(record.model_dump_json())
                prepared = subprocess.run(
                    [
                        sys.executable,
                        str(ADAPTER),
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
            for source in (
                "spec-kit/workflows/research-review.py",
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
                si.PredicateUnsettled(
                    reason="different-claim-or-owner"
                ).model_dump_json()
            )
            (run_dir / "causal-record.json").write_text(
                si.CausalRecord(
                    premises=("The reconstruct gate names original-request.md",),
                    live_explanations=("prepare-review writes no such file",),
                    predictions=("The named file is absent from the request",),
                    observations=("The reviewer reported the missing file",),
                    eliminations=("A reviewer error is contradicted by the listing",),
                    claim=no.NarrativeCausalClaim(
                        kind="narrative",
                        premise="prepare-review writes request.json and causal-record.json",
                        conclusion="The gate names an absent input",
                    ),
                    owner=no.OtherStructuralOwner(
                        kind="workflow",
                        locator=si.EvidenceLocator(
                            "spec-kit/workflows/review.yml reconstruct"
                        ),
                    ),
                    evidence=(si.EvidenceLocator("dzackgarza/ai#174"),),
                ).model_dump_json()
            )
            request_dir = (run_dir / "causal-request").resolve()
            prepared = subprocess.run(
                [
                    sys.executable,
                    str(ADAPTER),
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
