import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import native_operations as no
from pydantic import ValidationError


def command(seconds=60):
    return no.NativeCommand(
        argv=("speckit-flow", "advance"),
        expected_result=no.EvidenceLocator("expected stage result"),
        result_log=no.EvidenceLocator("advance result log"),
        bound=no.ProcessBound(seconds=seconds, source="focused-default"),
    )


def occurrence():
    contract = no.InitialImplementationContract(
        orientation=no.Orientation(
            receipt=no.EvidenceLocator("orientation receipt"),
            layout_inspected=True,
            governing_documents_read=True,
            markdown_paths_scanned=True,
            unfamiliar_files_opened=True,
            relevant_documents_read=True,
        ),
        owner_surface=no.RepositoryPath("scripts"),
        assigned_paths=(no.RepositoryPath("scripts/speckit-flow"),),
        advance=command(),
    )
    return no.NativeOccurrence(
        run=no.RunId("abc123"),
        occurrence=no.OccurrenceId("execute"),
        holder=no.SessionId("ses_holder000000001"),
        parent=no.SessionId("ses_parent000000001"),
        checkout=no.CheckoutPath(Path("/tmp/systemic-fixture")),
        operation=contract,
        recovery=no.NextRoute(run=no.RunId("abc123")),
    )


def turn(state="running", writes=1, repeated=False, result=None):
    return no.TurnObservation(
        state=state,
        orientation_complete=True,
        owner_surface_inspected=True,
        scoped_writes_used=writes,
        advance_attempted=False,
        repeated_or_unrelated_activity=repeated,
        result=result,
    )


class NativeOperationTypeTest(unittest.TestCase):
    def test_strict_models_reject_illegal_states(self):
        with self.assertRaises(ValidationError):
            no.ProcessBound(seconds=0, source="focused-default")
        with self.assertRaises(ValidationError):
            no.NativeDeliveryReceipt(
                run=no.RunId("abc123"),
                occurrence=no.OccurrenceId("execute"),
                tasks=(no.TaskId("T001"),),
                tested_sha=no.GitRevision("a" * 40),
                published_sha=no.GitRevision("b" * 40),
            )
        with self.assertRaises(ValidationError):
            no.LegacyMigrationInventory(
                roots=(no.SessionId("ses_d87057280ffeX3NysMA50wKsMM"),),
                old_roots_inactive_and_archived=True,
                returns_consumed_or_replacements_live=True,
                unfinished_owned_automations=0,
                attended_unrelated_active_work_preserved=True,
                source_preserved=True,
            )
        with self.assertRaises(ValidationError):
            no.ActualJob(
                session_id=no.SessionId("ses_holder000000001"),
                run=no.RunId("abc123"),
                occurrence=no.OccurrenceId("execute"),
                kind="native",
                status="running",
                operation=command(),
                elapsed_seconds=-1,
            )
        with self.assertRaises(ValidationError):
            no.AdmittedInventory(route="start")
        with self.assertRaises(ValidationError):
            no.NativeOccurrence(
                run=no.RunId("abc123"),
                occurrence=no.OccurrenceId("execute"),
                holder=no.SessionId("ses_holder000000001"),
                parent=no.SessionId("ses_parent000000001"),
                checkout=no.CheckoutPath(Path("/tmp/systemic-fixture")),
                operation="initial-implementation",
                recovery=no.NextRoute(run=no.RunId("abc123")),
            )

        claim = no.PermissionAdmittedAction(agent="orchestrator", action="question")
        admission = no.F1MechanicalMatch(
            conclusion=claim,
            owner=no.HarnessPermissionOwner(),
            evidence=(no.EvidenceLocator("evidence locator"),),
        )

        def build(workflow="owner-sdd", admitted=None, enforcement="pending"):
            return no.RepairCommission(
                issue=no.IssueId.parse("dzackgarza/ai#141"),
                assignment=no.Assignment(issue=no.IssueId.parse("dzackgarza/ai#141")),
                admission=admitted if admitted is not None else admission,
                conclusion=claim,
                owner=no.HarnessPermissionOwner(),
                evidence=(no.EvidenceLocator("evidence locator"),),
                repository=no.RepositorySlug("dzackgarza/ai"),
                checkout=no.CheckoutPath(Path("/tmp/systemic-fixture")),
                repair_workflow=no.WorkflowId(workflow),
                route=no.StartRoute(
                    workflow=no.WorkflowId("owner-sdd"),
                    work_unit=no.StableWorkUnitId("dzackgarza/ai#141"),
                ),
                delivery=no.NativeMainDelivery(remote="origin"),
                original_operation=no.OriginalOperation(
                    operation=("opencode", "debug", "agents"),
                    expected_evidence=(no.EvidenceLocator("effective permissions"),),
                ),
                enforcement=enforcement,
            )

        with self.assertRaises(ValidationError):
            build(workflow="review")
        with self.assertRaises(ValidationError):
            build(enforcement="verified")
        same_run = no.AcceptedCausalAssessment(
            investigation_run=no.RunId("aaaa11"),
            review_run=no.RunId("aaaa11"),
            request_sha256=no.Sha256("0" * 64),
            conclusion=claim,
            owner=no.HarnessPermissionOwner(),
            evidence=(no.EvidenceLocator("evidence locator"),),
        )
        with self.assertRaises(ValidationError):
            build(admitted=same_run)
        self.assertEqual(build().enforcement, "pending")

        current = occurrence()
        unknown = no.evaluate_initial_implementation(
            no.OperationObservation(occurrence=None, turn=turn())
        )
        self.assertEqual(
            unknown,
            no.PreserveUnknownOwner(
                ownership_gap=no.EvidenceLocator(
                    "parent, holder, native occurrence or operation contract is unknown"
                )
            ),
        )
        exhausted = no.evaluate_initial_implementation(
            no.OperationObservation(
                occurrence=current, turn=turn(state="running", repeated=True)
            )
        )
        self.assertEqual(
            exhausted,
            no.ReclaimExhausted(recovery=current.recovery, interrupt_live_turn=True),
        )
        silent = no.evaluate_initial_implementation(
            no.OperationObservation(
                occurrence=current, turn=turn(state="ended", writes=1)
            )
        )
        self.assertEqual(
            silent,
            no.ReclaimExhausted(recovery=current.recovery, interrupt_live_turn=False),
        )
        in_bound = no.evaluate_initial_implementation(
            no.OperationObservation(
                occurrence=current,
                turn=turn(),
                actual_job=no.ActualJob(
                    session_id=current.holder,
                    run=current.run,
                    occurrence=current.occurrence,
                    kind="native",
                    status="running",
                    operation=current.operation.advance,
                    elapsed_seconds=10,
                ),
            )
        )
        self.assertEqual(in_bound, no.PreserveInBound())
        declared = no.evaluate_initial_implementation(
            no.OperationObservation(
                occurrence=current,
                turn=turn(result=no.EvidenceLocator("advance result log")),
            )
        )
        self.assertEqual(declared, no.PreserveDeclaredResult())
        ready = no.evaluate_migration(
            no.LegacyMigrationInventory(
                roots=(
                    no.SessionId("ses_d87057280ffeX3NysMA50wKsMM"),
                    no.SessionId("ses_d86ada621ffeaIEjkiTTj5JilP"),
                ),
                old_roots_inactive_and_archived=True,
                returns_consumed_or_replacements_live=True,
                unfinished_owned_automations=0,
                attended_unrelated_active_work_preserved=True,
                source_preserved=True,
            )
        )
        self.assertEqual(ready, no.EnableGeneralTimer())

    def test_commission_admits_before_verify_enforcement(self):
        claim = no.PermissionAdmittedAction(agent="orchestrator", action="question")
        commission = no.RepairCommission(
            issue=no.IssueId.parse("dzackgarza/ai#141"),
            assignment=no.Assignment(
                issue=no.IssueId.parse("dzackgarza/ai#141"),
                feature=no.FeatureDirectory("specs/001-fixture"),
                tasks=(no.TaskId("T001"),),
            ),
            admission=no.F1MechanicalMatch(
                conclusion=claim,
                owner=no.HarnessPermissionOwner(),
                evidence=(no.EvidenceLocator("evidence locator"),),
            ),
            conclusion=claim,
            owner=no.HarnessPermissionOwner(),
            evidence=(no.EvidenceLocator("evidence locator"),),
            repository=no.RepositorySlug("dzackgarza/ai"),
            checkout=no.CheckoutPath(Path("/tmp/systemic-fixture")),
            repair_workflow=no.WorkflowId("owner-sdd"),
            route=no.StartRoute(
                workflow=no.WorkflowId("owner-sdd"),
                work_unit=no.StableWorkUnitId("dzackgarza/ai#141"),
                feature=no.FeatureDirectory("specs/001-fixture"),
                tasks=(no.TaskId("T001"),),
            ),
            delivery=no.NativeMainDelivery(remote="origin"),
            original_operation=no.OriginalOperation(
                operation=("opencode", "debug", "agents"),
                expected_evidence=(no.EvidenceLocator("effective permissions"),),
            ),
        )
        self.assertEqual(commission.enforcement, "pending")
        admitted = no.validate_commission_binding(
            commission,
            issue="dzackgarza/ai#141",
            repair_workflow="owner-sdd",
            checkout=Path("/tmp/systemic-fixture"),
            feature="specs/001-fixture",
            tasks=("T001",),
            route_work_unit="dzackgarza/ai#141",
            expected_delivery_kind="native-main",
        )
        self.assertEqual(admitted, commission)
        for changes in (
            {"issue": "dzackgarza/ai#142"},
            {"repair_workflow": "writing"},
            {"checkout": Path("/tmp/systemic-other")},
            {"feature": "specs/002-other"},
            {"tasks": ("T002",)},
            {"route_work_unit": "dzackgarza/ai#999"},
            {"expected_delivery_kind": "existing-workflow-delivery"},
        ):
            arguments = {
                "issue": "dzackgarza/ai#141",
                "repair_workflow": "owner-sdd",
                "checkout": Path("/tmp/systemic-fixture"),
                "feature": "specs/001-fixture",
                "tasks": ("T001",),
                "route_work_unit": "dzackgarza/ai#141",
                "expected_delivery_kind": "native-main",
            }
            arguments.update(changes)
            with self.assertRaises(ValueError):
                no.validate_commission_binding(commission, **arguments)

    def test_initial_contract_is_required_and_reaches_worker(self):
        import tempfile

        def build(**changes):
            arguments = {
                "work_type": "owner-sdd",
                "run": "abc123",
                "occurrence": "delivery-loop/0/task-loop/0/execute",
                "holder": "ses_holder000000001",
                "checkout": Path("/tmp/systemic-fixture"),
                "orientation_receipt": "orientation receipt",
                "owner_surface": "scripts",
                "assigned_paths": ("scripts/speckit-flow",),
                "advance": command(),
                "commission_sha256": "a" * 64,
                "recovery_run": "abc123",
            }
            arguments.update(changes)
            return no.build_initial_operation_contract(**arguments)

        for changes in (
            {"owner_surface": None},
            {"owner_surface": ""},
            {"assigned_paths": ()},
            {"assigned_paths": None},
            {"holder": ""},
            {"occurrence": ""},
            {"checkout": Path("relative-checkout")},
            {"owner_surface": "elsewhere"},
        ):
            with self.assertRaises(ValueError):
                build(**changes)
        contract = build()
        self.assertEqual(contract.kind, "initial-implementation")
        self.assertEqual(contract.orientation.layout_inspected, True)
        self.assertEqual(contract.advance.argv, ("speckit-flow", "advance"))
        digest = no.operation_contract_sha256(contract)
        self.assertEqual(len(digest.root), 64)
        with tempfile.TemporaryDirectory() as directory:
            locator = Path(directory) / "operation-contract.json"
            persisted = no.persist_operation_contract(locator, contract)
            self.assertEqual(persisted, digest)
            loaded = no.load_operation_contract(locator)
            self.assertEqual(loaded.contract, contract)
            self.assertEqual(loaded.sha256, digest)
            receipt = no.DelegationReceipt(
                run=contract.run,
                occurrence=contract.occurrence,
                holder=no.SessionId("ses_holder000000001"),
                operation_contract=no.EvidenceLocator(str(locator)),
            )
            self.assertEqual(
                no.load_operation_contract(
                    Path(receipt.operation_contract.root)
                ).sha256,
                digest,
            )
            locator.write_text(locator.read_text().replace(digest.root, "b" * 64))
            with self.assertRaises(ValueError):
                no.load_operation_contract(locator)
        corrective = no.build_corrective_operation_contract(
            work_type="owner-sdd",
            run="abc123",
            occurrence="delivery-loop/0/task-loop/0/execute",
            holder="ses_holder000000001",
            checkout=Path("/tmp/systemic-fixture"),
            owner_surface="scripts",
            assigned_paths=("scripts/speckit-flow",),
            advance_or_resume=command(),
            commission_sha256="a" * 64,
            recovery=no.ResumeRoute(run=no.RunId("abc123")),
            prior_failure="retained hook failure log",
        )
        self.assertEqual(corrective.kind, "corrective-implementation")
        self.assertEqual(corrective.prior_failure.root, "retained hook failure log")

    def persisted_contract(self):
        contract = no.build_initial_operation_contract(
            work_type="owner-sdd",
            run="abc123",
            occurrence="execute",
            holder="ses_holder000000001",
            checkout=Path("/tmp/systemic-fixture"),
            orientation_receipt="orientation receipt",
            owner_surface="scripts",
            assigned_paths=("scripts/speckit-flow",),
            advance=command(),
            commission_sha256="a" * 64,
            recovery_run="abc123",
        )
        return no.PersistedOperationContract(
            contract=contract, sha256=no.operation_contract_sha256(contract)
        )

    def test_finished_idle_and_inbound_are_distinct_outcomes(self):
        persisted = self.persisted_contract()
        contract = persisted.contract
        holder = no.SessionId(contract.holder.root)
        parent = no.SessionId("ses_parent000000001")

        def observe(turn_value, attempted=None, job=None, elapsed=None):
            return no.evaluate_persisted_initial_implementation(
                no.PersistedOperationObservation(
                    persisted=persisted,
                    holder=holder,
                    parent=parent,
                    turn=turn_value,
                    attempted=attempted,
                    job=job,
                    elapsed_seconds=elapsed,
                )
            )

        finished = observe(
            turn(state="ended", result=no.EvidenceLocator("advance result log"))
        )
        idle = observe(turn(state="idle"))
        attempted = no.AttemptedNativeOperation(
            session_id=holder,
            run=contract.run,
            occurrence=contract.occurrence,
            operation=contract.advance,
        )
        running_job = no.NativeJobRecord(
            id="job_advance1",
            sessionID=holder,
            kind="shell",
            status="running",
            time=no.NativeJobTime(started=1000),
        )
        inbound = observe(
            turn(state="running"), attempted=attempted, job=running_job, elapsed=10
        )
        expired = observe(
            turn(state="running"), attempted=attempted, job=running_job, elapsed=60
        )
        self.assertEqual(finished, no.PreserveDeclaredResult())
        self.assertEqual(
            idle,
            no.ReclaimExhausted(recovery=contract.recovery, interrupt_live_turn=False),
        )
        self.assertEqual(inbound, no.PreserveInBound())
        self.assertEqual(
            expired,
            no.ReclaimExhausted(recovery=contract.recovery, interrupt_live_turn=True),
        )
        self.assertEqual(len({finished.kind, idle.kind, inbound.kind}), 3)

    def test_same_bound_wrong_operation_is_not_preserved(self):
        persisted = self.persisted_contract()
        contract = persisted.contract
        holder = no.SessionId(contract.holder.root)
        parent = no.SessionId("ses_parent000000001")
        turn_value = no.TurnObservation(
            state="running",
            orientation_complete=True,
            owner_surface_inspected=True,
            scoped_writes_used=1,
            advance_attempted=True,
            repeated_or_unrelated_activity=False,
        )
        running_job = no.NativeJobRecord(
            id="job_advance1",
            sessionID=holder,
            kind="shell",
            status="running",
            time=no.NativeJobTime(started=1000),
        )
        wrong_operations = (
            no.NativeCommand(
                argv=("speckit-flow", "advance", "wrong-option"),
                expected_result=contract.advance.expected_result,
                result_log=contract.advance.result_log,
                bound=contract.advance.bound,
            ),
            no.NativeCommand(
                argv=contract.advance.argv,
                expected_result=no.EvidenceLocator("different expected result"),
                result_log=contract.advance.result_log,
                bound=contract.advance.bound,
            ),
            no.NativeCommand(
                argv=contract.advance.argv,
                expected_result=contract.advance.expected_result,
                result_log=no.EvidenceLocator("different result log"),
                bound=contract.advance.bound,
            ),
        )
        for operation in wrong_operations:
            decision = no.evaluate_persisted_initial_implementation(
                no.PersistedOperationObservation(
                    persisted=persisted,
                    holder=holder,
                    parent=parent,
                    turn=turn_value,
                    attempted=no.AttemptedNativeOperation(
                        session_id=holder,
                        run=contract.run,
                        occurrence=contract.occurrence,
                        operation=operation,
                    ),
                    job=running_job,
                    elapsed_seconds=10,
                )
            )
            self.assertEqual(
                decision,
                no.ReclaimExhausted(
                    recovery=contract.recovery, interrupt_live_turn=True
                ),
            )
        for run, occurrence_id in (
            (no.RunId("def456"), contract.occurrence),
            (contract.run, no.OccurrenceId("other-occurrence")),
        ):
            decision = no.evaluate_persisted_initial_implementation(
                no.PersistedOperationObservation(
                    persisted=persisted,
                    holder=holder,
                    parent=parent,
                    turn=turn_value,
                    attempted=no.AttemptedNativeOperation(
                        session_id=holder,
                        run=run,
                        occurrence=occurrence_id,
                        operation=contract.advance,
                    ),
                    job=running_job,
                    elapsed_seconds=10,
                )
            )
            self.assertEqual(
                decision,
                no.ReclaimExhausted(
                    recovery=contract.recovery, interrupt_live_turn=True
                ),
            )
        exact = no.evaluate_persisted_initial_implementation(
            no.PersistedOperationObservation(
                persisted=persisted,
                holder=holder,
                parent=parent,
                turn=turn_value,
                attempted=no.AttemptedNativeOperation(
                    session_id=holder,
                    run=contract.run,
                    occurrence=contract.occurrence,
                    operation=contract.advance,
                ),
                job=running_job,
                elapsed_seconds=10,
            )
        )
        self.assertEqual(exact, no.PreserveInBound())


if __name__ == "__main__":
    unittest.main()
