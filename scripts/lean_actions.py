from __future__ import annotations

import subprocess
import sys
from pathlib import Path
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, JsonValue, field_validator

from lean_statement import LeanName, StatementArtifacts

Commit = Annotated[str, Field(pattern=r"^[0-9a-f]{40}$")]
RunId = Annotated[str, Field(pattern=r"^[a-f0-9-]+$")]
Branch = Annotated[str, Field(pattern=r"^refs/heads/.+$")]
TaskIds = Annotated[str, Field(pattern=r"^T[0-9]+(?:,T[0-9]+)*$")]
Domain = Literal[
    "mathematical-research", "lean-formalization", "mathematical-computation",
    "qual-corpus", "lattice-records", "research-contract",
]
Outcome = Literal["proved", "refuted"]


class Contract(BaseModel):
    model_config = ConfigDict(strict=True, extra="forbid")


class NativeStep(BaseModel):
    model_config = ConfigDict(strict=True, extra="ignore")
    type: str
    status: str
    output: JsonValue


class NativeRun(BaseModel):
    model_config = ConfigDict(strict=True, extra="ignore")
    run_id: RunId
    workflow_id: str
    status: str
    inputs: dict[str, str]
    step_results: dict[str, NativeStep]


class ShellOutput(Contract):
    exit_code: int
    stdout: str
    stderr: str
    data: JsonValue


class GateChoice(BaseModel):
    model_config = ConfigDict(strict=True, extra="ignore")
    choice: Outcome


class MathAssignment(Contract):
    work_unit: Annotated[str, Field(min_length=1)]
    feature_directory: Annotated[str, Field(min_length=1)]
    task_ids: TaskIds
    plan_revision: Commit
    domain: Domain
    plan_authority: Annotated[str, Field(min_length=1)]
    allocation: Annotated[str, Field(min_length=1)]

    @field_validator("task_ids")
    @classmethod
    def distinct_tasks(cls, value: str) -> str:
        ids = value.split(",")
        if len(ids) != len(set(ids)):
            raise ValueError("Assigned task IDs must be distinct.")
        return value

    @field_validator("feature_directory")
    @classmethod
    def relative_feature(cls, value: str) -> str:
        path = Path(value)
        if path.is_absolute() or ".." in path.parts or not path.parts or path.as_posix() != value:
            raise ValueError("Use the actual repository-relative feature directory.")
        return value


class ProofAssignment(Contract):
    solution_module: LeanName
    budget: Annotated[str, Field(pattern=r"^([1-9]|1[0-9]|20)$")]


class StatementDefinition(MathAssignment):
    lean_project: Path
    statement_module: LeanName
    proposition: LeanName


class StatementBinding(Contract):
    project: Path
    statement_module: LeanName
    proposition: LeanName
    binding: MathAssignment


class PublicationContract(Contract):
    kind: Literal["git", "independent"]
    ref: Branch


class ProofBinding(StatementArtifacts):
    statement_run: RunId
    solution_module: LeanName
    binding: MathAssignment
    publication: PublicationContract


class PreparedReview(Contract):
    directory: Path
    request_sha256: Annotated[str, Field(pattern=r"^[0-9a-f]{64}$")]


class AcceptedStatementReview(BaseModel):
    model_config = ConfigDict(strict=True, extra="ignore")
    verdict: Literal["accepted"]
    publication: PublicationContract


class StatementReviewRecord(BaseModel):
    model_config = ConfigDict(strict=True, extra="ignore")
    run_id: RunId
    phase: Literal["statement"]
    files: dict[str, Annotated[str, Field(pattern=r"^[0-9a-f]{64}$")]]
    statement: StatementArtifacts

    @field_validator("files")
    @classmethod
    def local_artifacts(cls, value: dict[str, str]) -> dict[str, str]:
        if any(Path(name).name != name for name in value):
            raise ValueError("Reviewed artifacts must remain in the existing review directory.")
        return value


class ReviewedStatement(Contract):
    statement: StatementArtifacts
    publication: PublicationContract


class ReadyResult(Contract):
    ready: bool
    reason: str


class ComparatorInputs(Contract):
    project: Path
    config: Path
    challenge_export: Path
    outcome: Outcome
    solution_module: LeanName
    solution_export: Path
    export_targets: list[LeanName]


class ProofExport(ComparatorInputs):
    source_revision: Commit


class FormalChild(Contract):
    basis: Literal["formal"]
    proposition: LeanName


class CitedChild(Contract):
    basis: Literal["citation"]
    proposition: LeanName
    source: Annotated[str, Field(min_length=1)]
    locator: Annotated[str, Field(min_length=1)]
    quote: Annotated[str, Field(min_length=1)]


class CertifiedChild(Contract):
    basis: Literal["certificate"]
    proposition: LeanName
    command: Annotated[list[str], Field(min_length=1)]
    sha256: Annotated[str, Field(pattern=r"^[0-9a-f]{64}$")]


class Decomposition(Contract):
    reduction: LeanName
    children: Annotated[
        list[Annotated[FormalChild | CitedChild | CertifiedChild, Field(discriminator="basis")]],
        Field(min_length=1),
    ]


class CheckedReduction(Contract):
    checked: bool
    source_revision: Commit
    children: list[LeanName]
    axioms: list[str]


PERMITTED_AXIOMS = {"propext", "Quot.sound", "Classical.choice"}


def check_reduction(project: Path, solution_module: str, proposition: str, decomposition: Decomposition, directory: Path, revision: str) -> CheckedReduction:
    children = [child.proposition for child in decomposition.children]
    source = directory / "ReductionCheck.lean"
    source.write_text(
        f"import {solution_module}\n\n"
        f"theorem SpeckitReductionCheck.reduction : {' → '.join([*children, proposition])} :=\n  @{decomposition.reduction}\n\n"
        "#print axioms SpeckitReductionCheck.reduction\n"
    )
    log = directory / "reduction-check.log"
    with log.open("w") as output:
        completed = subprocess.run(["lake", "env", "lean", str(source.resolve())], cwd=project, stdout=output, stderr=subprocess.STDOUT)
    report = log.read_text()
    sys.stderr.write(report)
    listed = report.partition("depends on axioms: [")[2].partition("]")[0]
    axioms = [name.strip() for name in listed.split(",") if name.strip()]
    reported = "depends on axioms: [" in report or "does not depend on any axioms" in report
    return CheckedReduction(
        checked=completed.returncode == 0 and reported and set(axioms) <= PERMITTED_AXIOMS,
        source_revision=revision, children=children, axioms=axioms,
    )


class CheckedProofResult(Contract):
    exit_code: Literal[0]
    source_revision: Commit


class PublicationResult(Contract):
    verified: Literal[True]
    project: Path
    revision: Commit
    ref: Branch
    remote_revision: Commit


def compare_proof(proof: ProofExport, report_path: Path) -> CheckedProofResult:
    log = report_path.with_suffix(".log")
    with log.open("w") as output:
        completed = subprocess.run(
            ["lake", "comparator", "--config", str(proof.config),
             "--challenge-from-export", str(proof.challenge_export),
             "--solution-from-export", str(proof.solution_export), "--paranoid"],
            cwd=proof.project, stdout=output, stderr=subprocess.STDOUT,
        )
    sys.stderr.write(log.read_text())
    if completed.returncode:
        raise SystemExit(completed.returncode)
    result = CheckedProofResult(
        exit_code=0, source_revision=proof.source_revision,
    )
    report_path.write_text(result.model_dump_json() + "\n")
    return result
