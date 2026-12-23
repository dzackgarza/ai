#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.14"
# dependencies = ["pydantic>=2"]
# ///
from __future__ import annotations

import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path
from typing import Literal, Self, assert_never

from commission_digest import commission_digest
from native_operations import (
    AcceptedCausalAssessment,
    AdmissionCounterevidence,
    AdverseCausalAssessment,
    CausalAdmission,
    CausalClaim,
    CheckoutPath,
    Contract,
    EffectiveConfiguration,
    EvidenceLocator,
    ExistingWorkflowDelivery,
    ExternalRecord,
    F1MechanicalMatch,
    F2MechanicalMatch,
    GitRevision,
    HarnessPermissionOwner,
    IncidentEvidence,
    IssueId,
    NativeMainDelivery,
    ObservationDecision,
    PermissionAdmittedAction,
    PredicateUnsettled,
    ProposedOwner,
    RepairCommission,
    RunId,
    Sha256,
    WorkflowId,
    observe_permission_admission,
)
from pydantic import (
    BaseModel,
    Field,
    TypeAdapter,
    ValidationError,
    model_validator,
)


class ReproducedDefect(Contract):
    kind: Literal["reproduced"]
    locator: EvidenceLocator


class DecisiveReasonNoRegression(Contract):
    kind: Literal["decisive-reason-no-regression"]
    reason: str
    locator: EvidenceLocator


Reproduction = ReproducedDefect | DecisiveReasonNoRegression


class IntakeRecord(Contract):
    behavior: str
    symptom: str
    operation: tuple[str, ...]
    environment: str
    starting_revision: GitRevision
    ownership: EvidenceLocator
    evidence: tuple[EvidenceLocator, ...]
    reproduction: Reproduction

    @model_validator(mode="after")
    def complete_intake(self) -> Self:
        if (
            not self.behavior.strip()
            or not self.symptom.strip()
            or not self.operation
            or not self.environment.strip()
            or not self.evidence
        ):
            raise ValueError(
                "Intake needs behavior, symptom, operation, environment and evidence"
            )
        return self


class CausalRecord(Contract):
    premises: tuple[str, ...]
    live_explanations: tuple[str, ...]
    predictions: tuple[str, ...]
    observations: tuple[str, ...]
    eliminations: tuple[str, ...]
    claim: CausalClaim
    owner: ProposedOwner
    evidence: tuple[EvidenceLocator, ...]

    @model_validator(mode="after")
    def complete_record(self) -> Self:
        if (
            not self.premises
            or not self.live_explanations
            or not self.predictions
            or not self.observations
            or not self.eliminations
            or not self.evidence
        ):
            raise ValueError(
                "Predicate-unsettled isolation needs premises, rivals, predictions, observations, eliminations and evidence"
            )
        return self


class SealedCommission(Contract):
    commission: RepairCommission
    sha256: Sha256


class CommissionInvalidation(Contract):
    error: AdmissionCounterevidence
    locator: EvidenceLocator
    commission_sha256: Sha256


class DeliveryRecord(Contract):
    tested_sha: GitRevision
    published_sha: GitRevision
    consumer_evidence: tuple[EvidenceLocator, ...]
    original_operation_evidence: tuple[EvidenceLocator, ...]

    @model_validator(mode="after")
    def tested_revision_is_published_revision(self) -> Self:
        if self.tested_sha != self.published_sha:
            raise ValueError("The delivery record must publish the tested revision")
        if not self.consumer_evidence or not self.original_operation_evidence:
            raise ValueError(
                "Delivery verification needs consumer and original-operation evidence"
            )
        return self


class DeliveryVerification(Contract):
    tested_sha: GitRevision
    published_sha: GitRevision
    remote: str
    fetched_ref: str = Field(pattern=r"^refs/heads/\S+$")
    fetched_revision: GitRevision
    tested_sha_is_ancestor: Literal[True]
    consumer_evidence: tuple[EvidenceLocator, ...]
    original_operation_evidence: tuple[EvidenceLocator, ...]


class CounterevidenceRecord(Contract):
    locator: EvidenceLocator


class CausalRequestBinding(Contract):
    domain: Literal["software"]


class CausalRequestRecord(Contract):
    run_id: RunId
    phase: Literal["causal"]
    binding: CausalRequestBinding
    workflow_id: Literal["systemic-investigation"]
    directory: str
    files: dict[str, Sha256]
    claim: CausalClaim
    owner: ProposedOwner
    evidence: tuple[EvidenceLocator, ...]


class ReviewReceipt(Contract):
    payload: str
    review_run: RunId


class ReviewPayload(Contract):
    verdict: Literal["accepted", "repair"]
    request_sha256: Sha256
    findings: tuple[str, ...] = ()
    evidence: tuple[str, ...] = ()


class ReviewRunInputs(ExternalRecord):
    request: str


class ReviewRunState(ExternalRecord):
    workflow_id: str
    status: str
    inputs: ReviewRunInputs


CausalClaimAdapter: TypeAdapter[CausalClaim] = TypeAdapter(CausalClaim)
ProposedOwnerAdapter: TypeAdapter[ProposedOwner] = TypeAdapter(ProposedOwner)
ObservationDecisionAdapter: TypeAdapter[ObservationDecision] = TypeAdapter(
    ObservationDecision
)
AssessmentAdapter: TypeAdapter[AcceptedCausalAssessment | AdverseCausalAssessment] = (
    TypeAdapter(AcceptedCausalAssessment | AdverseCausalAssessment)
)


def resolve_causal_admission(
    decision: ObservationDecision,
    assessment: AcceptedCausalAssessment | AdverseCausalAssessment | None = None,
) -> CausalAdmission:
    if isinstance(decision, (F1MechanicalMatch, F2MechanicalMatch)):
        return decision
    if assessment is None:
        raise ValueError(
            "Predicate-unsettled causation needs an independent assessment"
        )
    if isinstance(assessment, AdverseCausalAssessment):
        raise ValueError("An adverse causal assessment cannot support a commission")
    return assessment


def causal_request_sha256(data: bytes) -> Sha256:
    return Sha256(hashlib.sha256(data).hexdigest())


def request_file_sha256(directory: Path) -> Sha256:
    return causal_request_sha256((directory / "request.json").read_bytes())


def validate_completed_review(
    *,
    investigation_run: RunId,
    review_run: RunId,
    review_workflow: str,
    review_status: str,
    request_sha256: Sha256,
    expected_sha256: Sha256,
    verdict: Literal["accepted", "repair"],
    conclusion: CausalClaim,
    owner: ProposedOwner,
    evidence: tuple[EvidenceLocator, ...],
) -> AcceptedCausalAssessment | AdverseCausalAssessment:
    if review_run == investigation_run:
        raise ValueError("The causal assessor must be a distinct native review run")
    if review_workflow != "review":
        raise ValueError("Causal assessment must come from the native review workflow")
    if review_status != "completed":
        raise ValueError("Causal assessment requires a completed review run")
    if request_sha256 != expected_sha256:
        raise ValueError("The review receipt binds a different causal request")
    if verdict == "repair":
        return AdverseCausalAssessment(verdict="repair", request_sha256=request_sha256)
    if not evidence:
        raise ValueError("An accepted causal assessment needs evidence locators")
    return AcceptedCausalAssessment(
        investigation_run=investigation_run,
        review_run=review_run,
        request_sha256=request_sha256,
        conclusion=conclusion,
        owner=owner,
        evidence=evidence,
    )


def load_review_assessment(
    request_dir: Path,
    runs_dir: Path,
    investigation_run: RunId,
) -> AcceptedCausalAssessment | AdverseCausalAssessment:
    request = CausalRequestRecord.model_validate_json(
        (request_dir / "request.json").read_text(encoding="utf-8")
    )
    if request.run_id != investigation_run:
        raise ValueError("The causal request belongs to a different investigation run")
    for name, sha in request.files.items():
        if causal_request_sha256((request_dir / name).read_bytes()) != sha:
            raise ValueError(f"Causal request evidence changed: {name}")
    receipt = ReviewReceipt.model_validate_json(
        (request_dir / "receipt.json").read_text(encoding="utf-8")
    )
    state = ReviewRunState.model_validate_json(
        (runs_dir / receipt.review_run.root / "state.json").read_text(encoding="utf-8")
    )
    if Path(state.inputs.request).resolve() != request_dir.resolve():
        raise ValueError("The review run judged a different causal request")
    payload = ReviewPayload.model_validate_json(receipt.payload)
    return validate_completed_review(
        investigation_run=investigation_run,
        review_run=receipt.review_run,
        review_workflow=state.workflow_id,
        review_status=state.status,
        request_sha256=payload.request_sha256,
        expected_sha256=request_file_sha256(request_dir),
        verdict=payload.verdict,
        conclusion=request.claim,
        owner=request.owner,
        evidence=request.evidence,
    )


def canonical_commission_sha256(commission: RepairCommission) -> Sha256:
    return Sha256(commission_digest(commission.model_dump(mode="json")))


def seal_commission(
    commission: RepairCommission,
    decision: ObservationDecision | None = None,
    assessment: AcceptedCausalAssessment | AdverseCausalAssessment | None = None,
) -> SealedCommission:
    if isinstance(assessment, AdverseCausalAssessment):
        raise ValueError("An adverse causal assessment cannot support a commission")
    if isinstance(commission.admission, AcceptedCausalAssessment):
        if assessment is not None and assessment != commission.admission:
            raise ValueError("The commission differs from its independent assessment")
        if isinstance(decision, (F1MechanicalMatch, F2MechanicalMatch)):
            raise ValueError("The commission differs from its observation decision")
    else:
        if assessment is not None:
            raise ValueError("The commission differs from its causal assessment")
        if decision is not None and decision != commission.admission:
            raise ValueError("The commission differs from its observation decision")
    return SealedCommission(
        commission=commission, sha256=canonical_commission_sha256(commission)
    )


def validate_commission_for(
    sealed: SealedCommission,
    *,
    issue: IssueId,
    repair_workflow: WorkflowId,
    checkout: CheckoutPath,
) -> RepairCommission:
    if canonical_commission_sha256(sealed.commission) != sealed.sha256:
        raise ValueError("The commission seal does not match its contents")
    commission = sealed.commission
    if commission.issue != issue:
        raise ValueError("The commission binds a different issue")
    if commission.repair_workflow != repair_workflow:
        raise ValueError("The commission binds a different repair workflow")
    if commission.checkout != checkout:
        raise ValueError("The commission binds a different checkout")
    return commission


def invalidate_commission(
    sealed: SealedCommission, counterevidence: EvidenceLocator
) -> CommissionInvalidation:
    return CommissionInvalidation(
        error=AdmissionCounterevidence(),
        locator=counterevidence,
        commission_sha256=sealed.sha256,
    )


def _read_json(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def _write_json(path: Path, value: BaseModel) -> None:
    path.write_text(
        json.dumps(value.model_dump(mode="json"), sort_keys=True, indent=2) + "\n",
        encoding="utf-8",
    )


def _print_model(value: BaseModel) -> None:
    print(value.model_dump_json())


def observe_command(run_dir: Path) -> None:
    claim = CausalClaimAdapter.validate_json(_read_json(run_dir / "claim.json"))
    owner = ProposedOwnerAdapter.validate_json(_read_json(run_dir / "owner.json"))
    if not isinstance(claim, PermissionAdmittedAction) or not isinstance(
        owner, HarnessPermissionOwner
    ):
        decision = PredicateUnsettled(reason="different-claim-or-owner")
    else:
        evidence = IncidentEvidence.model_validate_json(
            _read_json(run_dir / "incident.json")
        )
        configuration = EffectiveConfiguration.model_validate_json(
            _read_json(run_dir / "configuration.json")
        )
        decision = observe_permission_admission(evidence, configuration, claim, owner)
    _write_json(run_dir / "observation.json", decision)
    _print_model(decision)


def intake_command(run_dir: Path) -> None:
    record = IntakeRecord.model_validate_json(_read_json(run_dir / "intake.json"))
    _print_model(record)


def prepare_review_command(run_dir: Path, request_dir: Path) -> None:
    decision = ObservationDecisionAdapter.validate_json(
        _read_json(run_dir / "observation.json")
    )
    if not isinstance(decision, PredicateUnsettled):
        raise ValueError(
            "Causal review preparation requires a predicate-unsettled decision"
        )
    record = CausalRecord.model_validate_json(
        _read_json(run_dir / "causal-record.json")
    )
    request_dir.mkdir(parents=True, exist_ok=True)
    record_path = request_dir / "causal-record.json"
    record_bytes = (
        json.dumps(record.model_dump(mode="json"), sort_keys=True, indent=2) + "\n"
    ).encode()
    record_path.write_bytes(record_bytes)
    original_bytes = (run_dir / "request.md").read_bytes()
    (request_dir / "original-request.md").write_bytes(original_bytes)
    request = CausalRequestRecord(
        run_id=RunId(run_dir.name),
        phase="causal",
        binding=CausalRequestBinding(domain="software"),
        workflow_id="systemic-investigation",
        directory=str(request_dir.resolve()),
        files={
            "causal-record.json": Sha256(hashlib.sha256(record_bytes).hexdigest()),
            "original-request.md": Sha256(hashlib.sha256(original_bytes).hexdigest()),
        },
        claim=record.claim,
        owner=record.owner,
        evidence=record.evidence,
    )
    _write_json(request_dir / "request.json", request)
    print(
        json.dumps(
            {
                "directory": str(request_dir.resolve()),
                "request_sha256": request_file_sha256(request_dir).root,
            },
            sort_keys=True,
        )
    )


def assess_command(run_dir: Path, request_dir: Path) -> None:
    assessment = load_review_assessment(
        request_dir, run_dir.parent, RunId(run_dir.name)
    )
    _write_json(run_dir / "assessment.json", assessment)
    _print_model(assessment)


def seal_command(run_dir: Path) -> None:
    commission = RepairCommission.model_validate_json(
        _read_json(run_dir / "commission-input.json")
    )
    decision = ObservationDecisionAdapter.validate_json(
        _read_json(run_dir / "observation.json")
    )
    assessment: AcceptedCausalAssessment | AdverseCausalAssessment | None = None
    assessment_path = run_dir / "assessment.json"
    if assessment_path.is_file():
        assessment = AssessmentAdapter.validate_json(_read_json(assessment_path))
    sealed = seal_commission(commission, decision, assessment)
    (run_dir / "invalidation.json").unlink(missing_ok=True)
    _write_json(run_dir / "commission.json", sealed)
    print(json.dumps({"sha256": sealed.sha256.root}, sort_keys=True))


def verify_command(run_dir: Path) -> None:
    record = DeliveryRecord.model_validate_json(_read_json(run_dir / "delivery.json"))
    sealed = SealedCommission.model_validate_json(_read_json(run_dir / "commission.json"))
    if canonical_commission_sha256(sealed.commission) != sealed.sha256:
        raise ValueError("The commission seal does not match its contents")
    delivery = sealed.commission.delivery
    git = ["git", "-C", str(sealed.commission.checkout.root)]
    match delivery:
        case NativeMainDelivery():
            remote, ref = delivery.remote, delivery.ref
            subprocess.run(
                [*git, "fetch", "--", remote, ref],
                check=True,
                capture_output=True,
                text=True,
            )
            fetched = subprocess.check_output(
                [*git, "rev-parse", "FETCH_HEAD"], text=True
            ).strip()
        case ExistingWorkflowDelivery():
            remote = "origin"
            advertisement = subprocess.check_output(
                [*git, "ls-remote", "--symref", "--exit-code", remote, "HEAD"], text=True
            )
            head = re.fullmatch(
                r"ref: (refs/heads/\S+)\tHEAD\n([0-9a-f]{40})\tHEAD\n", advertisement
            )
            if not head:
                raise ValueError("The publication remote must advertise one default branch and tip")
            ref, fetched = head.groups()
        case _:
            assert_never(delivery)
    ancestor = subprocess.run(
        [*git, "merge-base", "--is-ancestor", record.tested_sha.root, fetched]
    )
    if ancestor.returncode == 1:
        raise ValueError(f"The tested revision is not on the fetched {ref} history")
    ancestor.check_returncode()
    verification = DeliveryVerification(
        tested_sha=record.tested_sha,
        published_sha=record.published_sha,
        remote=remote,
        fetched_ref=ref,
        fetched_revision=GitRevision(fetched),
        tested_sha_is_ancestor=True,
        consumer_evidence=record.consumer_evidence,
        original_operation_evidence=record.original_operation_evidence,
    )
    _print_model(verification)


def invalidate_command(run_dir: Path) -> None:
    counterevidence = CounterevidenceRecord.model_validate_json(
        _read_json(run_dir / "counterevidence.json")
    )
    sealed = SealedCommission.model_validate_json(
        _read_json(run_dir / "commission.json")
    )
    invalidation = invalidate_commission(sealed, counterevidence.locator)
    _write_json(run_dir / "invalidation.json", invalidation)
    _print_model(invalidation)


def main(argv: list[str]) -> None:
    if not argv:
        raise SystemExit("A systemic investigation operation is required")
    operation, args = argv[0], argv[1:]
    try:
        match operation:
            case "observe":
                (run_dir,) = args
                observe_command(Path(run_dir))
            case "intake":
                (run_dir,) = args
                intake_command(Path(run_dir))
            case "prepare-review":
                run_arg, request_arg = args
                prepare_review_command(Path(run_arg), Path(request_arg))
            case "assess":
                run_arg, request_arg = args
                assess_command(Path(run_arg), Path(request_arg))
            case "seal":
                (run_dir,) = args
                seal_command(Path(run_dir))
            case "verify":
                (run_dir,) = args
                verify_command(Path(run_dir))
            case "invalidate":
                (run_dir,) = args
                invalidate_command(Path(run_dir))
            case _:
                raise SystemExit(
                    f"Unknown systemic investigation operation: {operation}"
                )
    except (OSError, ValueError, ValidationError) as exc:
        raise SystemExit(f"Systemic investigation {operation} failed: {exc}") from exc


if __name__ == "__main__":
    main(sys.argv[1:])
