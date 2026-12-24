from __future__ import annotations

from pathlib import Path
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator

from lean_statement import LeanName, StatementArtifacts

Commit = Annotated[str, Field(pattern=r"^[0-9a-f]{40}$")]
RunId = Annotated[str, Field(pattern=r"^[a-f0-9-]+$")]
Branch = Annotated[str, Field(pattern=r"^refs/heads/.+$")]
TaskIds = Annotated[str, Field(pattern=r"^T[0-9]+(?:,T[0-9]+)*$")]
Domain = Literal[
    "mathematical-research", "lean-formalization", "mathematical-computation",
    "qual-corpus", "lattice-records", "research-contract",
]


class Contract(BaseModel):
    model_config = ConfigDict(strict=True, extra="forbid")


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


class PublicationContract(Contract):
    kind: Literal["git", "independent"]
    ref: Branch


class ProofBinding(StatementArtifacts):
    statement_run: RunId
    solution_module: LeanName
    binding: MathAssignment
    publication: PublicationContract


class CheckedProofResult(Contract):
    exit_code: Literal[0]
    source_revision: Commit


class PublicationResult(Contract):
    verified: Literal[True]
    project: Path
    revision: Commit
    ref: Branch
    remote_revision: Commit
