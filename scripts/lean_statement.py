"""Typed native Lean inputs shared by statement preparation and proof workflows."""
from __future__ import annotations

from pathlib import Path
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, DirectoryPath, Field

__all__ = [
    "ChallengeArtifacts",
    "ComparatorConfiguration",
    "LeanName",
    "NativeToolchain",
    "StatementArtifacts",
    "StatementInput",
    "StatementOutcomes",
]

LeanName = Annotated[str, Field(pattern=r"^[\w']+(?:\.[\w']+)*$")]


class StatementInput(BaseModel):
    model_config = ConfigDict(strict=True, extra="forbid")

    project: DirectoryPath
    statement_module: LeanName
    proposition: LeanName
    output: Path


class NativeToolchain(BaseModel):
    model_config = ConfigDict(strict=True, extra="forbid")

    export_targets: Annotated[list[LeanName], Field(min_length=1)]


class ComparatorConfiguration(BaseModel):
    model_config = ConfigDict(strict=True, extra="forbid")

    challenge_module: LeanName
    solution_module: LeanName
    theorem_names: Annotated[list[LeanName], Field(min_length=1)]
    definition_names: list[LeanName]
    permitted_axioms: list[LeanName]


class ChallengeArtifacts(BaseModel):
    model_config = ConfigDict(strict=True, extra="forbid")

    challenge_module: LeanName
    challenge_source: Path
    challenge_export: Path
    config: Path


class StatementOutcomes(BaseModel):
    model_config = ConfigDict(strict=True, extra="forbid")

    proved: ChallengeArtifacts
    refuted: ChallengeArtifacts


class StatementArtifacts(BaseModel):
    model_config = ConfigDict(strict=True, extra="forbid")

    project: Path
    statement_module: LeanName
    proposition: LeanName
    lake: Literal["lake"]
    lean_version: str
    theorem_name: Literal["result"]
    statement_export: Path
    statement_check: Path
    statement_source: Path
    proposition_print: Path
    project_inputs: dict[str, Path]
    export_targets: Annotated[list[LeanName], Field(min_length=1)]
    outcomes: StatementOutcomes
