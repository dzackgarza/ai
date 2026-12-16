#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.14"
# dependencies = ["pydantic>=2"]
# ///
from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path
from typing import ClassVar, Literal, Self

from pydantic import (
    BaseModel,
    ConfigDict,
    Field,
    RootModel,
    model_validator,
)


class Contract(BaseModel):
    model_config = ConfigDict(strict=True, extra="forbid", frozen=True)


class ExternalRecord(BaseModel):
    model_config = ConfigDict(strict=True, extra="ignore", frozen=True)


class Identifier(RootModel[str]):
    model_config = ConfigDict(strict=True, frozen=True)
    pattern: ClassVar[re.Pattern[str]] = re.compile(r".+")

    @model_validator(mode="after")
    def constrained(self) -> Self:
        if not self.pattern.fullmatch(self.root):
            raise ValueError(f"Invalid {type(self).__name__}: {self.root!r}")
        return self


class RepositorySlug(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"[a-z0-9_.-]+/[a-z0-9_.-]+")


class IssueId(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"[a-z0-9_.-]+/[a-z0-9_.-]+#[1-9][0-9]*")

    @classmethod
    def parse(cls, raw: str) -> Self:
        match = re.fullmatch(
            r"(?:https://github\.com/)?([\w.-]+/[\w.-]+)(?:/issues/|#)([0-9]+)/?",
            raw.strip(),
        )
        if match is None:
            raise ValueError(f"Invalid issue identity: {raw!r}")
        return cls(f"{match[1].lower()}#{int(match[2])}")


class StableWorkUnitId(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"[^\s]+")


class SessionId(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"ses_[A-Za-z0-9]+")


class RunId(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"[a-f0-9-]+")


class OccurrenceId(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"[A-Za-z0-9_./:-]+")


class WorkflowId(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"[a-z0-9-]+")


class FeatureDirectory(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"specs/[^/:]+")


class TaskId(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"T[0-9]+[a-z]?")


class GitRevision(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"[0-9a-f]{40}")


class Sha256(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"[0-9a-f]{64}")


class EvidenceLocator(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"\S(?:.*\S)?")


class RepositoryPath(Identifier):
    pattern: ClassVar[re.Pattern[str]] = re.compile(r"(?![.]?\.?\Z)(?!\.\.?(?:/|\Z))[^\s]+")

    @model_validator(mode="after")
    def relative(self) -> Self:
        path = Path(self.root)
        if path.is_absolute() or ".." in path.parts or path.as_posix() != self.root:
            raise ValueError("Use a normalized repository-relative path")
        return self


class CheckoutPath(RootModel[Path]):
    model_config = ConfigDict(strict=True, frozen=True)

    @model_validator(mode="after")
    def absolute(self) -> Self:
        if not self.root.is_absolute() or ".." in self.root.parts:
            raise ValueError("Use a normalized absolute checkout path")
        return self


class Assignment(Contract):
    issue: IssueId
    feature: FeatureDirectory | None = None
    tasks: tuple[TaskId, ...] = ()

    @model_validator(mode="after")
    def ordered_distinct_tasks(self) -> Self:
        if len(self.tasks) != len(set(self.tasks)):
            raise ValueError("Assigned task IDs must be distinct")
        if self.tasks and self.feature is None:
            raise ValueError("Task-scoped assignments need their feature")
        return self


class CompletedChildResult(Contract):
    locator: EvidenceLocator
    unprocessed: Literal[True]


class ToolInvocation(Contract):
    record_type: Literal["session_part"]
    session_id: SessionId
    action: Literal["question", "edit"]
    locator: EvidenceLocator


class ModalOutcome(Contract):
    record_type: Literal["session_v2", "tmux"]
    unattended: Literal[True]
    modal: Literal[True]
    completed_children: tuple[CompletedChildResult, ...]


class PermissionRule(Contract):
    action: str
    resource: Literal["*"]
    effect: Literal["allow", "deny"]


class EffectiveAgent(Contract):
    agent: Literal["orchestrator", "general"]
    action: Literal["question", "edit"]
    resolved: Literal["allow", "deny"]
    matched_action: Literal["*", "question", "edit"]
    later_matching_denials: tuple[PermissionRule, ...]


class EffectiveConfiguration(Contract):
    locator: EvidenceLocator
    orchestrator_question: EffectiveAgent
    orchestrator_edit: EffectiveAgent
    general_question: EffectiveAgent

    @model_validator(mode="after")
    def actual_agents(self) -> Self:
        if self.orchestrator_question.agent != "orchestrator" or self.orchestrator_question.action != "question":
            raise ValueError("The Orchestrator question evidence is mismatched")
        if self.orchestrator_edit.agent != "orchestrator" or self.orchestrator_edit.action != "edit":
            raise ValueError("The Orchestrator edit evidence is mismatched")
        if self.general_question.agent != "general" or self.general_question.action != "question":
            raise ValueError("The built-in general control is mismatched")
        return self


class IncidentEvidence(Contract):
    incident: StableWorkUnitId
    invocation: ToolInvocation
    outcome: ModalOutcome
    completed_child_results: tuple[CompletedChildResult, ...]


class PermissionAdmittedAction(Contract):
    kind: Literal["permission_admitted_action"] = "permission_admitted_action"
    agent: Literal["orchestrator"]
    action: Literal["question", "edit"]


class NarrativeCausalClaim(Contract):
    kind: Literal["narrative"]
    premise: str
    conclusion: str


CausalClaim = PermissionAdmittedAction | NarrativeCausalClaim


class HarnessPermissionOwner(Contract):
    kind: Literal["harness-permission"] = "harness-permission"
    path: Literal["opencode/agents/orchestrator.md"] = "opencode/agents/orchestrator.md"


class OtherStructuralOwner(Contract):
    kind: Literal["runtime-supervision", "native-git", "workflow", "product", "worker-capacity"]
    locator: EvidenceLocator


ProposedOwner = HarnessPermissionOwner | OtherStructuralOwner


class F1MechanicalMatch(Contract):
    kind: Literal["f1-modal-question-permission"] = "f1-modal-question-permission"
    conclusion: PermissionAdmittedAction
    owner: HarnessPermissionOwner
    evidence: tuple[EvidenceLocator, ...]


class F2MechanicalMatch(Contract):
    kind: Literal["f2-direct-edit-permission"] = "f2-direct-edit-permission"
    conclusion: PermissionAdmittedAction
    owner: HarnessPermissionOwner
    evidence: tuple[EvidenceLocator, ...]


class PredicateUnsettled(Contract):
    kind: Literal["predicate-unsettled"] = "predicate-unsettled"
    reason: Literal["missing", "mistyped", "unrecognized", "conflicting", "different-claim-or-owner"]


MechanicalAdmission = F1MechanicalMatch | F2MechanicalMatch
ObservationDecision = MechanicalAdmission | PredicateUnsettled


def observe_permission_admission(
    evidence: IncidentEvidence,
    configuration: EffectiveConfiguration,
    claim: CausalClaim,
    owner: ProposedOwner,
) -> ObservationDecision:
    if not isinstance(claim, PermissionAdmittedAction) or not isinstance(owner, HarnessPermissionOwner):
        return PredicateUnsettled(reason="different-claim-or-owner")
    if not evidence.incident.root.startswith("dzackgarza/ai#141"):
        return PredicateUnsettled(reason="unrecognized")
    if evidence.invocation.session_id.root != "ses_d87057280ffeX3NysMA50wKsMM":
        return PredicateUnsettled(reason="conflicting")
    if evidence.outcome.completed_children != evidence.completed_child_results:
        return PredicateUnsettled(reason="conflicting")
    if evidence.invocation.action != claim.action:
        return PredicateUnsettled(reason="different-claim-or-owner")
    agent = configuration.orchestrator_question if claim.action == "question" else configuration.orchestrator_edit
    if agent.resolved != "allow" or agent.matched_action != "*" or agent.later_matching_denials:
        return PredicateUnsettled(reason="conflicting")
    evidence_locators = (
        evidence.invocation.locator,
        configuration.locator,
        *(child.locator for child in evidence.completed_child_results),
    )
    if claim.action == "question":
        f1_children = evidence.completed_child_results
        if not evidence.outcome.unattended or not evidence.outcome.modal or len(f1_children) != 6 or configuration.general_question.resolved != "deny":
            return PredicateUnsettled(reason="conflicting")
        return F1MechanicalMatch(conclusion=claim, owner=owner, evidence=evidence_locators)
    return F2MechanicalMatch(conclusion=claim, owner=owner, evidence=evidence_locators)


class AcceptedCausalAssessment(Contract):
    kind: Literal["accepted-independent-assessment"] = "accepted-independent-assessment"
    investigation_run: RunId
    review_run: RunId
    review_workflow: Literal["review"] = "review"
    review_status: Literal["completed"] = "completed"
    request_sha256: Sha256
    conclusion: CausalClaim
    owner: ProposedOwner
    evidence: tuple[EvidenceLocator, ...]


class AdverseCausalAssessment(Contract):
    kind: Literal["adverse-independent-assessment"] = "adverse-independent-assessment"
    verdict: Literal["repair"]
    request_sha256: Sha256


CausalAdmission = MechanicalAdmission | AcceptedCausalAssessment


class StartRoute(Contract):
    kind: Literal["start"] = "start"
    workflow: WorkflowId
    work_unit: StableWorkUnitId
    feature: FeatureDirectory | None = None
    tasks: tuple[TaskId, ...] = ()


class NextRoute(Contract):
    kind: Literal["next"] = "next"
    run: RunId


class ResumeRoute(Contract):
    kind: Literal["resume"] = "resume"
    run: RunId


NativeRoute = StartRoute | NextRoute
RecoveryRoute = NextRoute | ResumeRoute


class NativeMainDelivery(Contract):
    kind: Literal["native-main"] = "native-main"
    remote: str
    ref: Literal["refs/heads/main"] = "refs/heads/main"


class ExistingWorkflowDelivery(Contract):
    kind: Literal["existing-workflow-delivery"] = "existing-workflow-delivery"
    workflow: WorkflowId


DeliveryRoute = NativeMainDelivery | ExistingWorkflowDelivery


class OriginalOperation(Contract):
    operation: tuple[str, ...]
    expected_evidence: tuple[EvidenceLocator, ...]


class RepairCommission(Contract):
    issue: IssueId
    assignment: Assignment
    admission: CausalAdmission
    conclusion: CausalClaim
    owner: ProposedOwner
    evidence: tuple[EvidenceLocator, ...]
    repository: RepositorySlug
    checkout: CheckoutPath
    repair_workflow: WorkflowId
    route: NativeRoute
    delivery: DeliveryRoute
    original_operation: OriginalOperation
    red_regression: EvidenceLocator | None = None
    enforcement: Literal["pending"] = "pending"

    @model_validator(mode="after")
    def distinct_independent_reviewer(self) -> Self:
        if isinstance(self.admission, AcceptedCausalAssessment):
            if self.admission.review_run == self.admission.investigation_run:
                raise ValueError("The causal assessor must be a distinct native review run")
        if not self.evidence:
            raise ValueError("A repair commission needs causal evidence")
        if self.conclusion != self.admission.conclusion or self.owner != self.admission.owner:
            raise ValueError("The commission differs from its admitted conclusion or owner")
        if self.evidence != self.admission.evidence:
            raise ValueError("The commission differs from its admitted evidence")
        if self.assignment.issue != self.issue:
            raise ValueError("Commission and assignment identities differ")
        if self.repair_workflow.root == "review":
            raise ValueError("A review user cannot own a repair commission")
        return self


class AdmissionMissingCommission(Contract):
    kind: Literal["missing-commission"] = "missing-commission"


class AdmissionMismatchedCommission(Contract):
    kind: Literal["mismatched-commission"] = "mismatched-commission"


class AdmissionCounterevidence(Contract):
    kind: Literal["invalidated-commission"] = "invalidated-commission"


class AdmissionNativeMainRequired(Contract):
    kind: Literal["native-main-required"] = "native-main-required"


class AdmissionOperationContractRequired(Contract):
    kind: Literal["operation-contract-required"] = "operation-contract-required"


AdmissionError = AdmissionMissingCommission | AdmissionMismatchedCommission | AdmissionCounterevidence | AdmissionNativeMainRequired | AdmissionOperationContractRequired


class NativeStateFingerprint(Contract):
    holder: SessionId | None
    handed: int = Field(ge=0)
    binding_sha256: Sha256 | None
    state_sha256: Sha256
    source_diff_sha256: Sha256


class DelegationRefusal(Contract):
    error: AdmissionError
    investigation: NativeRoute
    unchanged: NativeStateFingerprint


class DelegationReceipt(Contract):
    run: RunId
    occurrence: OccurrenceId
    holder: SessionId
    operation_contract: EvidenceLocator


class Orientation(Contract):
    receipt: EvidenceLocator
    layout_inspected: Literal[True]
    governing_documents_read: Literal[True]
    markdown_paths_scanned: Literal[True]
    unfamiliar_files_opened: Literal[True]
    relevant_documents_read: Literal[True]


class ProcessBound(Contract):
    seconds: int = Field(gt=0)
    source: Literal[
        "focused-default",
        "native-preparation",
        "frozen-graph",
        "accepted-measured-plan",
    ]


class NativeCommand(Contract):
    argv: tuple[str, ...]
    expected_result: EvidenceLocator
    result_log: EvidenceLocator
    bound: ProcessBound

    @model_validator(mode="after")
    def exact_argv(self) -> Self:
        if not self.argv or any(not part.strip() for part in self.argv):
            raise ValueError("The declared advance argv must be exact and complete")
        return self



class InitialImplementationContract(Contract):
    kind: Literal["initial-implementation"] = "initial-implementation"
    orientation: Orientation
    owner_surface: RepositoryPath
    assigned_paths: tuple[RepositoryPath, ...]
    advance: NativeCommand


class CorrectiveImplementationContract(Contract):
    kind: Literal["corrective-implementation"] = "corrective-implementation"
    prior_failure: EvidenceLocator
    owner_surface: RepositoryPath
    assigned_paths: tuple[RepositoryPath, ...]
    advance_or_resume: NativeCommand


class ArtifactOperationContract(Contract):
    kind: Literal["specification", "planning", "prose", "independent-review"]
    required_result: EvidenceLocator
    operations: tuple[NativeCommand, ...]


class NativeOperationContract(Contract):
    kind: Literal[
        "focused-check",
        "native-preparation",
        "build",
        "export",
        "proof",
        "native-shell",
        "mathematical-candidates",
    ]
    command: NativeCommand
    candidate_limit: int | None = Field(default=None, gt=0)


OperationContract = InitialImplementationContract | CorrectiveImplementationContract | ArtifactOperationContract | NativeOperationContract


class NativeOccurrence(Contract):
    run: RunId
    occurrence: OccurrenceId
    holder: SessionId
    parent: SessionId
    checkout: CheckoutPath
    operation: OperationContract
    recovery: RecoveryRoute



class HolderId(Identifier):
    pass

class DelegatedOperationContract(Contract):
    kind: Literal["initial-implementation", "corrective-implementation"] = "initial-implementation"
    work_type: WorkflowId
    run: RunId
    occurrence: OccurrenceId
    holder: HolderId
    checkout: CheckoutPath
    orientation: Orientation
    owner_surface: RepositoryPath
    assigned_paths: tuple[RepositoryPath, ...]
    advance: NativeCommand
    commission_sha256: Sha256
    recovery: RecoveryRoute
    prior_failure: EvidenceLocator | None = None

    @model_validator(mode="after")
    def complete_contract(self) -> Self:
        if not self.assigned_paths:
            raise ValueError("The operation contract needs assigned paths")
        surface = self.owner_surface.root
        covered = False
        for path in self.assigned_paths:
            candidate = path.root[: -len("/**")] if path.root.endswith("/**") else path.root
            candidate = candidate.split("*", 1)[0].rstrip("/")
            if surface == candidate or surface.startswith(candidate + "/") or candidate.startswith(surface + "/"):
                covered = True
        if not covered:
            raise ValueError("The operation contract owner surface must come from its assigned paths")
        if self.kind == "corrective-implementation" and self.prior_failure is None:
            raise ValueError("A corrective contract needs the retained hook failure")
        if self.kind == "initial-implementation" and self.prior_failure is not None:
            raise ValueError("An initial contract cannot claim a prior hook failure")
        return self


class PersistedOperationContract(Contract):
    contract: DelegatedOperationContract
    sha256: Sha256


class TurnObservation(Contract):
    state: Literal["running", "idle", "ended"]
    orientation_complete: bool
    owner_surface_inspected: bool
    scoped_writes_used: int = Field(ge=0)
    advance_attempted: bool
    repeated_or_unrelated_activity: bool
    result: EvidenceLocator | None = None
    blocker: EvidenceLocator | None = None


class ActualJob(Contract):
    session_id: SessionId
    run: RunId
    occurrence: OccurrenceId
    kind: str
    status: Literal["running"]
    operation: NativeCommand
    elapsed_seconds: int = Field(ge=0)


class OperationObservation(Contract):
    occurrence: NativeOccurrence | None
    turn: TurnObservation
    actual_job: ActualJob | None = None


class PreserveDeclaredResult(Contract):
    kind: Literal["preserve-declared-result"] = "preserve-declared-result"


class PreserveInBound(Contract):
    kind: Literal["preserve-in-bound"] = "preserve-in-bound"


class PreserveUnknownOwner(Contract):
    kind: Literal["preserve-unknown-owner"] = "preserve-unknown-owner"
    ownership_gap: EvidenceLocator


class ReclaimExhausted(Contract):
    kind: Literal["reclaim-exhausted"] = "reclaim-exhausted"
    recovery: RecoveryRoute
    interrupt_live_turn: bool
    preserve_source_and_native_evidence: Literal[True] = True


OperationDecision = PreserveDeclaredResult | PreserveInBound | PreserveUnknownOwner | ReclaimExhausted


def evaluate_initial_implementation(
    observation: OperationObservation,
) -> OperationDecision:
    occurrence = observation.occurrence
    if occurrence is None or not isinstance(occurrence.operation, InitialImplementationContract):
        return PreserveUnknownOwner(ownership_gap=EvidenceLocator("parent, holder, native occurrence or operation contract is unknown"))
    turn = observation.turn
    if turn.result is not None or turn.blocker is not None:
        return PreserveDeclaredResult()
    bound = occurrence.operation.advance.bound
    actual_job = observation.actual_job
    if actual_job is not None:
        exact_operation_match = (
            actual_job.session_id == occurrence.holder
            and actual_job.run == occurrence.run
            and actual_job.occurrence == occurrence.occurrence
            and actual_job.operation == occurrence.operation.advance
        )
        if not exact_operation_match:
            return ReclaimExhausted(
                recovery=occurrence.recovery,
                interrupt_live_turn=turn.state == "running",
            )
        if actual_job.elapsed_seconds < bound.seconds:
            return PreserveInBound()
        return ReclaimExhausted(
            recovery=occurrence.recovery,
            interrupt_live_turn=turn.state == "running",
        )
    remaining_advance = turn.orientation_complete and turn.owner_surface_inspected and turn.scoped_writes_used == 1 and not turn.advance_attempted
    if remaining_advance and (turn.repeated_or_unrelated_activity or turn.state in {"idle", "ended"}):
        return ReclaimExhausted(
            recovery=occurrence.recovery,
            interrupt_live_turn=turn.state == "running",
        )
    if turn.scoped_writes_used > 1 or turn.repeated_or_unrelated_activity:
        return ReclaimExhausted(
            recovery=occurrence.recovery,
            interrupt_live_turn=turn.state == "running",
        )
    return PreserveInBound()


class SessionTime(ExternalRecord):
    created: int
    updated: int
    busy: int | None = None
    idle: int | None = None
    archived: int | None = None


class SessionLocation(ExternalRecord):
    directory: str


class SessionRecord(ExternalRecord):
    id: SessionId
    parentID: SessionId | None = None
    title: str | None = None
    agent: str | None = None
    location: SessionLocation | None = None
    time: SessionTime


class ActiveTurn(ExternalRecord):
    type: Literal["running"]


class NativeJobTime(ExternalRecord):
    started: int


class NativeJobRecord(ExternalRecord):
    id: str
    sessionID: SessionId
    childSessionID: SessionId | None = None
    kind: str
    status: str
    time: NativeJobTime


class AutomationRecord(ExternalRecord):
    id: str
    sessionID: SessionId
    status: str


class NativeDeliveryReceipt(Contract):
    run: RunId
    occurrence: OccurrenceId
    tasks: tuple[TaskId, ...]
    tested_sha: GitRevision
    published_sha: GitRevision

    @model_validator(mode="after")
    def tested_revision_is_published_revision(self) -> Self:
        if self.tested_sha != self.published_sha:
            raise ValueError("The native receipt must publish the tested revision")
        return self


class VerifiedMainDelivery(Contract):
    receipt: NativeDeliveryReceipt
    remote: str
    fetched_ref: Literal["refs/heads/main"] = "refs/heads/main"
    fetched_revision: GitRevision
    tested_sha_is_ancestor: Literal[True]


class UnsafeReclamation(Contract):
    kind: Literal["dirty", "open-run", "active", "locked", "unpublished", "unresolved-revision"]
    reason: EvidenceLocator


class ReclaimWorktree(Contract):
    kind: Literal["reclaim-worktree"] = "reclaim-worktree"
    receipt: VerifiedMainDelivery


WorktreeDecision = ReclaimWorktree | UnsafeReclamation


class EmptyInventory(Contract):
    kind: Literal["empty-inventory"] = "empty-inventory"
    create_session: Literal[False] = False
    create_native_run: Literal[False] = False


class PausedInventory(Contract):
    kind: Literal["owner-paused-inventory"] = "owner-paused-inventory"
    create_competing_writer: Literal[False] = False


class ActiveInventory(Contract):
    kind: Literal["active-in-bound-inventory"] = "active-in-bound-inventory"
    create_competing_writer: Literal[False] = False


class AdmittedInventory(Contract):
    kind: Literal["admitted-inventory"] = "admitted-inventory"
    route: NativeRoute


WakeDecision = EmptyInventory | PausedInventory | ActiveInventory | AdmittedInventory


class LegacyMigrationInventory(Contract):
    roots: tuple[SessionId, SessionId]
    old_roots_inactive_and_archived: bool
    returns_consumed_or_replacements_live: bool
    unfinished_owned_automations: int = Field(ge=0)
    attended_unrelated_active_work_preserved: bool
    source_preserved: bool


class EnableGeneralTimer(Contract):
    kind: Literal["enable-general-timer"] = "enable-general-timer"


class PreserveLegacyMigration(Contract):
    kind: Literal["preserve-legacy-migration"] = "preserve-legacy-migration"
    reason: EvidenceLocator


MigrationDecision = EnableGeneralTimer | PreserveLegacyMigration


def evaluate_migration(inventory: LegacyMigrationInventory) -> MigrationDecision:
    exact = {session.root for session in inventory.roots}
    expected = {"ses_d87057280ffeX3NysMA50wKsMM", "ses_d86ada621ffeaIEjkiTTj5JilP"}
    if (
        exact == expected
        and inventory.old_roots_inactive_and_archived
        and inventory.returns_consumed_or_replacements_live
        and inventory.unfinished_owned_automations == 0
        and inventory.attended_unrelated_active_work_preserved
        and inventory.source_preserved
    ):
        return EnableGeneralTimer()
    return PreserveLegacyMigration(reason=EvidenceLocator("migration preconditions are not all established"))


class CredentialDependency(Contract):
    owner_run: RunId
    variable: Literal["OPENMATH_OS_API_KEY"] = "OPENMATH_OS_API_KEY"
    persistent_source: Literal["~/.envrc"] = "~/.envrc"
    upstream_interface_delivered: bool


def operation_contract_sha256(contract: DelegatedOperationContract) -> Sha256:
    data = json.dumps(
        contract.model_dump(mode="json"),
        sort_keys=True,
        separators=(",", ":"),
        ensure_ascii=False,
    ).encode()
    return Sha256(hashlib.sha256(data).hexdigest())


def persist_operation_contract(
    path: Path, contract: DelegatedOperationContract
) -> Sha256:
    digest = operation_contract_sha256(contract)
    persisted = PersistedOperationContract(contract=contract, sha256=digest)
    path.write_text(
        json.dumps(persisted.model_dump(mode="json"), sort_keys=True, indent=2) + "\n",
        encoding="utf-8",
    )
    return digest


def load_operation_contract(path: Path) -> PersistedOperationContract:
    persisted = PersistedOperationContract.model_validate_json(
        path.read_text(encoding="utf-8")
    )
    if operation_contract_sha256(persisted.contract) != persisted.sha256:
        raise ValueError("The persisted operation contract seal does not match")
    return persisted


def _orientation(receipt: EvidenceLocator | str) -> Orientation:
    return Orientation(
        receipt=(
            receipt
            if isinstance(receipt, EvidenceLocator)
            else EvidenceLocator(receipt)
        ),
        layout_inspected=True,
        governing_documents_read=True,
        markdown_paths_scanned=True,
        unfamiliar_files_opened=True,
        relevant_documents_read=True,
    )


def build_initial_operation_contract(
    *,
    work_type: WorkflowId | str,
    run: RunId | str,
    occurrence: OccurrenceId | str,
    holder: HolderId | str,
    checkout: CheckoutPath | Path,
    orientation_receipt: EvidenceLocator | str,
    owner_surface: RepositoryPath | str | None,
    assigned_paths: tuple[RepositoryPath | str, ...] | None,
    advance: NativeCommand,
    commission_sha256: Sha256 | str,
    recovery_run: RunId | str,
) -> DelegatedOperationContract:
    if owner_surface is None or (
        isinstance(owner_surface, str) and not owner_surface.strip()
    ):
        raise ValueError("The operation contract needs one owner surface")
    if not assigned_paths:
        raise ValueError("The operation contract needs assigned paths")
    if not advance.argv:
        raise ValueError("The operation contract needs an exact advance argv")
    return DelegatedOperationContract(
        kind="initial-implementation",
        work_type=(
            work_type if isinstance(work_type, WorkflowId) else WorkflowId(work_type)
        ),
        run=run if isinstance(run, RunId) else RunId(run),
        occurrence=(
            occurrence
            if isinstance(occurrence, OccurrenceId)
            else OccurrenceId(occurrence)
        ),
        holder=holder if isinstance(holder, HolderId) else HolderId(holder),
        checkout=(
            checkout if isinstance(checkout, CheckoutPath) else CheckoutPath(checkout)
        ),
        orientation=_orientation(orientation_receipt),
        owner_surface=(
            owner_surface
            if isinstance(owner_surface, RepositoryPath)
            else RepositoryPath(owner_surface)
        ),
        assigned_paths=tuple(
            path if isinstance(path, RepositoryPath) else RepositoryPath(path)
            for path in assigned_paths
        ),
        advance=advance,
        commission_sha256=(
            commission_sha256
            if isinstance(commission_sha256, Sha256)
            else Sha256(commission_sha256)
        ),
        recovery=NextRoute(
            run=recovery_run if isinstance(recovery_run, RunId) else RunId(recovery_run)
        ),
    )


def build_corrective_operation_contract(
    *,
    work_type: WorkflowId | str,
    run: RunId | str,
    occurrence: OccurrenceId | str,
    holder: HolderId | str,
    checkout: CheckoutPath | Path,
    owner_surface: RepositoryPath | str | None,
    assigned_paths: tuple[RepositoryPath | str, ...] | None,
    advance_or_resume: NativeCommand,
    commission_sha256: Sha256 | str,
    recovery: RecoveryRoute,
    prior_failure: EvidenceLocator | str,
) -> DelegatedOperationContract:
    if owner_surface is None or (
        isinstance(owner_surface, str) and not owner_surface.strip()
    ):
        raise ValueError("The corrective contract needs one owner surface")
    if not assigned_paths:
        raise ValueError("The corrective contract needs assigned paths")
    if not advance_or_resume.argv:
        raise ValueError(
            "The corrective contract needs an exact advance or resume argv"
        )
    return DelegatedOperationContract(
        kind="corrective-implementation",
        work_type=(
            work_type if isinstance(work_type, WorkflowId) else WorkflowId(work_type)
        ),
        run=run if isinstance(run, RunId) else RunId(run),
        occurrence=(
            occurrence
            if isinstance(occurrence, OccurrenceId)
            else OccurrenceId(occurrence)
        ),
        holder=holder if isinstance(holder, HolderId) else HolderId(holder),
        checkout=(
            checkout if isinstance(checkout, CheckoutPath) else CheckoutPath(checkout)
        ),
        orientation=_orientation(
            prior_failure
            if isinstance(prior_failure, EvidenceLocator)
            else EvidenceLocator(prior_failure)
        ),
        owner_surface=(
            owner_surface
            if isinstance(owner_surface, RepositoryPath)
            else RepositoryPath(owner_surface)
        ),
        assigned_paths=tuple(
            path if isinstance(path, RepositoryPath) else RepositoryPath(path)
            for path in assigned_paths
        ),
        advance=advance_or_resume,
        commission_sha256=(
            commission_sha256
            if isinstance(commission_sha256, Sha256)
            else Sha256(commission_sha256)
        ),
        recovery=recovery,
        prior_failure=(
            prior_failure
            if isinstance(prior_failure, EvidenceLocator)
            else EvidenceLocator(prior_failure)
        ),
    )


def validate_commission_binding(
    commission: RepairCommission,
    *,
    issue: IssueId | str,
    repair_workflow: WorkflowId | str,
    checkout: CheckoutPath | Path,
    feature: FeatureDirectory | str | None = None,
    tasks: tuple[TaskId | str, ...] = (),
    route_work_unit: StableWorkUnitId | str | None = None,
    route_run: RunId | str | None = None,
    expected_delivery_kind: Literal["native-main", "existing-workflow-delivery"]
    | None = None,
) -> RepairCommission:
    expected_issue = issue if isinstance(issue, IssueId) else IssueId.parse(issue)
    if commission.issue != expected_issue:
        raise ValueError("The commission binds a different issue")
    expected_workflow = (
        repair_workflow
        if isinstance(repair_workflow, WorkflowId)
        else WorkflowId(repair_workflow)
    )
    if commission.repair_workflow != expected_workflow:
        raise ValueError("The commission binds a different repair workflow")
    expected_checkout = (
        checkout if isinstance(checkout, CheckoutPath) else CheckoutPath(checkout)
    )
    if commission.checkout != expected_checkout:
        raise ValueError("The commission binds a different checkout")
    if commission.enforcement != "pending":
        raise ValueError("The commission enforcement must still be pending")
    if feature is not None:
        expected_feature = (
            feature
            if isinstance(feature, FeatureDirectory)
            else FeatureDirectory(feature)
        )
        if commission.assignment.feature != expected_feature:
            raise ValueError("The commission binds a different feature assignment")
    if tasks:
        expected_tasks = tuple(
            task if isinstance(task, TaskId) else TaskId(task) for task in tasks
        )
        if commission.assignment.tasks != expected_tasks:
            raise ValueError("The commission binds a different task assignment")
    if route_work_unit is not None:
        expected_unit = (
            route_work_unit
            if isinstance(route_work_unit, StableWorkUnitId)
            else StableWorkUnitId(route_work_unit)
        )
        if (
            not isinstance(commission.route, StartRoute)
            or commission.route.work_unit != expected_unit
        ):
            raise ValueError("The commission binds a different start route")
    if route_run is not None:
        expected_run = route_run if isinstance(route_run, RunId) else RunId(route_run)
        if (
            not isinstance(commission.route, NextRoute)
            or commission.route.run != expected_run
        ):
            raise ValueError("The commission binds a different next route")
    if (
        expected_delivery_kind is not None
        and commission.delivery.kind != expected_delivery_kind
    ):
        raise ValueError("The commission binds a different delivery route")
    return commission


class AttemptedNativeOperation(Contract):
    session_id: SessionId
    run: RunId
    occurrence: OccurrenceId
    operation: NativeCommand


class PersistedOperationObservation(Contract):
    persisted: PersistedOperationContract | None = None
    holder: SessionId | None = None
    parent: SessionId | None = None
    turn: TurnObservation
    attempted: AttemptedNativeOperation | None = None
    job: NativeJobRecord | None = None
    elapsed_seconds: int | None = Field(default=None, ge=0)

    @model_validator(mode="after")
    def job_elapsed_pair(self) -> Self:
        if (self.job is None) != (self.elapsed_seconds is None):
            raise ValueError("A job observation needs its elapsed seconds")
        return self


def construct_actual_job(
    observation: PersistedOperationObservation,
) -> ActualJob | None:
    persisted = observation.persisted
    attempted = observation.attempted
    job = observation.job
    elapsed = observation.elapsed_seconds
    if persisted is None or attempted is None or job is None or elapsed is None:
        return None
    if job.status != "running":
        return None
    if attempted.session_id.root != persisted.contract.holder.root:
        return None
    if (
        job.sessionID != attempted.session_id
        and job.childSessionID != attempted.session_id
    ):
        return None
    return ActualJob(
        session_id=attempted.session_id,
        run=attempted.run,
        occurrence=attempted.occurrence,
        kind=job.kind,
        status="running",
        operation=attempted.operation,
        elapsed_seconds=elapsed,
    )


def evaluate_persisted_initial_implementation(
    observation: PersistedOperationObservation,
) -> OperationDecision:
    persisted = observation.persisted
    holder = observation.holder
    parent = observation.parent
    if persisted is None or holder is None or parent is None:
        return PreserveUnknownOwner(
            ownership_gap=EvidenceLocator(
                "parent, holder or persisted operation contract is unknown"
            )
        )
    contract = persisted.contract
    if contract.kind != "initial-implementation":
        return PreserveUnknownOwner(
            ownership_gap=EvidenceLocator(
                "persisted operation contract is not an initial implementation contract"
            )
        )
    if contract.holder.root != holder.root:
        return PreserveUnknownOwner(
            ownership_gap=EvidenceLocator(
                "holder differs from the persisted operation contract"
            )
        )
    if SessionId.pattern.fullmatch(contract.holder.root) is None:
        return PreserveUnknownOwner(
            ownership_gap=EvidenceLocator(
                "holder in the persisted operation contract is not a session"
            )
        )
    occurrence = NativeOccurrence(
        run=contract.run,
        occurrence=contract.occurrence,
        holder=SessionId(contract.holder.root),
        parent=parent,
        checkout=contract.checkout,
        operation=InitialImplementationContract(
            orientation=contract.orientation,
            owner_surface=contract.owner_surface,
            assigned_paths=contract.assigned_paths,
            advance=contract.advance,
        ),
        recovery=contract.recovery,
    )
    return evaluate_initial_implementation(
        OperationObservation(
            occurrence=occurrence,
            turn=observation.turn,
            actual_job=construct_actual_job(observation),
        )
    )
