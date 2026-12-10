from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import TypeAlias

from jsonschema import Draft202012Validator

Json: TypeAlias = str | int | float | bool | None | list["Json"] | dict[str, "Json"]
Record: TypeAlias = dict[str, Json]
ROOT = Path(__file__).resolve().parents[1]


class ContractError(ValueError):
    pass


class ExposureError(ContractError):
    pass


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ContractError(message)


def record(value: Json, label: str) -> Record:
    require(isinstance(value, dict), f"{label} must be a JSON object")
    return value


def array(value: Json, label: str) -> list[Json]:
    require(isinstance(value, list), f"{label} must be a JSON array")
    return value


def string(value: Json, label: str) -> str:
    require(isinstance(value, str) and bool(value.strip()), f"{label} must be a nonempty string")
    return value


def load(path: Path) -> Record:
    return record(json.loads(path.read_text(encoding="utf-8")), str(path))


def canonical(value: Json) -> bytes:
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def value_digest(value: Json) -> str:
    return hashlib.sha256(canonical(value)).hexdigest()


def save_new(path: Path, value: Json) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="utf-8") as handle:
        json.dump(value, handle, indent=2, ensure_ascii=False)
        handle.write("\n")


def now() -> str:
    return datetime.now(timezone.utc).isoformat()


def validate(value: Json, schema_name: str) -> None:
    schema = load(ROOT / "schemas" / schema_name)
    errors = sorted(Draft202012Validator(schema).iter_errors(value), key=lambda error: str(error.path))
    require(not errors, "; ".join(f"{list(error.path)}: {error.message}" for error in errors))


def within(path: Path, roots: list[Path]) -> bool:
    return any(path == root or root in path.parents for root in roots)


def existing(path_value: Json, base: Path, roots: list[Path]) -> Path:
    value = Path(string(path_value, "artifact path"))
    path = (base / value).resolve() if not value.is_absolute() else value.resolve()
    require(within(path, roots), f"Artifact outside the declared roots: {path}")
    require(path.is_file(), f"Missing artifact: {path}")
    return path


def environment() -> tuple[Path, str, str, Record]:
    campaign = Path(os.environ["MR_CAMPAIGN_DIR"]).resolve()
    scope = os.environ["MR_SCOPE_ID"]
    stage = os.environ["MR_STAGE"]
    require(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,159}", scope) is not None, "Invalid scope ID")
    inputs = record(json.loads(os.environ.get("MR_INPUT_JSON", "{}")), "MR_INPUT_JSON")
    for field, default in [("subject", {}), ("materials", []), ("receipts", [])]:
        inputs.setdefault(field, default)
    return campaign, scope, stage, inputs


def contract_at(campaign: Path) -> tuple[Record, Path, list[Path]]:
    path = campaign / "contract.json"
    contract = load(path)
    validate(contract, "contract.schema.json")
    project = Path(string(contract["project_root"], "project_root")).resolve()
    require(project.is_dir(), f"Missing project: {project}")
    roots = [project, campaign]
    roots.extend(Path(string(value, "source root")).resolve() for value in array(contract["source_roots"], "source_roots"))
    target = record(contract["target"], "target")
    target_path = existing(target["path"], project, roots)
    require(digest(target_path) == target["sha256"], "Target changed. Restore the bound target or create a separately authorized contract; do not weaken this run.")
    return contract, project, roots


def policy_at(stage: str) -> Record:
    policies = load(ROOT / "schemas" / "stages.json")
    require(stage in policies, f"Unknown research stage: {stage}")
    return record(policies[stage], stage)


def allowance(campaign: Path, scope: str, stage: str, bounds: Record) -> Record:
    used = sum(1 for path in (campaign / "packets" / scope).glob(f"{stage}-*/manifest.json") if path.is_file())
    bound = policy_at(stage).get("bound")
    limit = bounds[str(bound)] if bound else 1
    require(isinstance(limit, int), "The stage allowance must be an integer")
    return {"iteration": used + 1, "iteration_limit": limit, "remaining": max(0, limit - used), "available": used < limit}


def receipt_paths(value: Json) -> list[Path]:
    return [Path(string(item, "receipt path")).resolve() for item in array(value, "receipts")]


def subject_fingerprints(subject: Record, base: Path, roots: list[Path]) -> Record:
    result: Record = {}
    for field in ["statement", "proof", "formal_target", "formal_proof", "manuscript", "statement_surface"]:
        if field in subject:
            result[field] = digest(existing(subject[field], base, roots))
    dependencies = array(subject.get("dependencies", []), "subject dependencies")
    result["dependencies"] = value_digest(sorted(digest(existing(path, base, roots)) for path in dependencies))
    return result


def artifact_references(result: Record) -> list[tuple[Record, str]]:
    references: list[tuple[Record, str]] = []
    for field in ["evidence", "materials"]:
        for raw in array(result.get(field, []), field):
            references.append((record(raw, field), "path"))
    subject = record(result.get("subject", {}), "subject")
    for key in ["statement", "proof", "formal_target", "formal_proof", "manuscript", "statement_surface"]:
        if key in subject:
            references.append((subject, key))
    deliverables = record(result.get("deliverables", {}), "deliverables")
    references.extend((deliverables, key) for key in deliverables)
    dispositions = record(result.get("dispositions", {}), "dispositions")
    references.extend((record(disposition, "disposition"), "evidence") for disposition in dispositions.values())
    for raw in array(result.get("items", []), "items"):
        references.extend(artifact_references(record(raw, "item")))
    return references


def result_subjects(result: Record) -> list[Record]:
    subjects = [record(result.get("subject", {}), "subject")]
    for raw in array(result.get("items", []), "items"):
        subjects.extend(result_subjects(record(raw, "item")))
    return subjects


def verify_receipt(path: Path, campaign: Path, active: set[Path] | None = None) -> Record:
    path = path.resolve()
    require(within(path, [campaign / "receipts"]), f"Not a campaign receipt: {path}")
    active = set() if active is None else active
    require(path not in active, "Circular receipt dependency")
    active.add(path)
    receipt = load(path)
    stored = string(receipt["digest"], "receipt digest")
    payload = {key: value for key, value in receipt.items() if key != "digest"}
    require(value_digest(payload) == stored, f"Receipt changed: {path}")
    require(digest(campaign / "contract.json") == receipt["contract_digest"], "Receipt belongs to a different contract version")
    for entry in array(receipt["artifacts"], "receipt artifacts"):
        artifact = record(entry, "artifact")
        artifact_path = Path(string(artifact["path"], "artifact path"))
        require(artifact_path.is_file() and digest(artifact_path) == artifact["sha256"], f"Changed or missing evidence: {artifact_path}")
    for entry in array(receipt["inputs"], "receipt inputs"):
        artifact = record(entry, "input")
        original = Path(string(artifact["source"], "source"))
        require(original.is_file() and digest(original) == artifact["sha256"], f"Stale input: {original}. Reopen only its affected uses.")
    for dependency in receipt_paths(receipt["receipts"]):
        verify_receipt(dependency, campaign, active)
    active.remove(path)
    return receipt


def packet() -> Record:
    campaign, scope, stage, inputs = environment()
    contract, project, roots = contract_at(campaign)
    policy = policy_at(stage)
    bounds = record(contract["bounds"], "bounds")
    budget = allowance(campaign, scope, stage, bounds)
    iteration = budget["iteration"]
    iteration_limit = budget["iteration_limit"]
    require(budget["available"] is True, f"The {stage} iteration exceeds its authorized bound")
    required_role = string(policy["role"], "role")
    if "role" in inputs:
        require(inputs["role"] == required_role, f"Stage {stage} requires {required_role}")
    dependencies = receipt_paths(inputs.get("receipts", []))
    verified = [verify_receipt(path, campaign) for path in dependencies]
    subject = record(inputs.get("subject", {}), "subject")
    formal_binding = inputs.get("formal_binding")
    if formal_binding is not None:
        validate(formal_binding, "proof-binding.schema.json")
    native_bound: Record | None = None
    if stage == "formalize" or (stage == "semantics" and contract["goal"] in ["prove", "settle"]):
        binding = record(formal_binding, "formal_binding")
        native_bound = native_inputs(binding, string(record(contract["target"], "target")["sha256"], "target digest"))
        native_statement = existing(native_bound["statement_source"], project, roots)
        subject["formal_target"] = str(native_statement)
        inputs["subject"] = subject
    subject_hashes = subject_fingerprints(subject, project, roots)
    allowed = set(array(policy["materials"], "permitted material kinds"))
    materials = array(inputs.get("materials", []), "materials")
    if native_bound is not None:
        materials = [*materials, {"path": native_bound["proposition_print"], "kind": "formal_target"}]
    target = record(contract["target"], "target")
    materials = [{"path": target["path"], "kind": "target"}, *materials]
    if "statement" in subject:
        materials.append({"path": subject["statement"], "kind": "statement"})
    if "proof" in subject and "candidate_proof" in allowed:
        materials.append({"path": subject["proof"], "kind": "candidate_proof"})
    for field, kind in [("formal_target", "formal_target"), ("formal_proof", "formal_proof"), ("manuscript", "manuscript"), ("statement_surface", "statement_surface")]:
        if field in subject and kind in allowed:
            materials.append({"path": subject[field], "kind": kind})
    packet_id = uuid.uuid4().hex
    directory = campaign / "packets" / scope / f"{stage}-{packet_id}"
    input_dir = directory / "input"
    output_dir = directory / "output"
    input_dir.mkdir(parents=True)
    output_dir.mkdir()
    entries: list[Json] = []
    seen: set[tuple[str, str]] = set()
    for index, raw in enumerate(materials):
        item = record(raw, "material")
        kind = string(item["kind"], "material kind")
        require(kind in allowed, f"{stage} may not read {kind}; independent context was not prepared")
        source = existing(item["path"], project, roots)
        key = (str(source), kind)
        if key in seen:
            continue
        seen.add(key)
        copy = input_dir / f"{index:03d}-{source.name}"
        shutil.copyfile(source, copy)
        copy.chmod(0o444)
        entries.append({"source": str(source), "path": str(copy), "kind": kind, "sha256": digest(copy)})
    author_jobs = [string(item["job_id"], "job_id") for item in verified if item.get("stage") in ["explore", "repair", "formalize", "write", "simplify", "concept"]]
    declared_author = subject.get("author_job")
    if declared_author:
        author_jobs.append(string(declared_author, "author_job"))
    task = string(policy["prompt"], "stage prompt")
    additional_task = inputs.get("task", "")
    if additional_task and not policy["independent"]:
        task += "\n\nAssigned mathematical question:\n" + string(additional_task, "task")
    attack = inputs.get("attack")
    if attack:
        task += "\n\nAssigned mathematical test:\n" + string(attack, "attack")
    authorized_write_paths: list[Json] = []
    if stage == "formalize":
        bound = record(native_bound, "native formal binding")
        lean_project = Path(string(bound["project"], "bound Lean project")).resolve()
        module = string(bound["solution_module"], "bound solution module")
        require(re.fullmatch(r"[A-Za-z_][A-Za-z0-9_']*(?:\.[A-Za-z_][A-Za-z0-9_']*)*", module) is not None, "Unsupported Lean module path")
        destination = lean_project.joinpath(*module.split(".")).with_suffix(".lean").resolve()
        require(within(destination, [lean_project]), "Native solution module escapes its owning project")
        authorized_write_paths.append(str(destination))
    visible_subject: Record = {"version": value_digest(subject_hashes)} if subject_hashes else {}
    for field, kind in [("statement", "statement"), ("proof", "candidate_proof"), ("formal_target", "formal_target"), ("formal_proof", "formal_proof"), ("manuscript", "manuscript"), ("statement_surface", "statement_surface")]:
        if field in subject and kind in allowed:
            source = existing(subject[field], project, roots)
            visible_subject[field] = next(item["path"] for item in entries if item["source"] == str(source) and item["kind"] == kind)
    manifest: Record = {
        "format": 1, "packet_id": packet_id, "job_id": packet_id, "scope_id": scope,
        "stage": stage, "role": required_role, "native_run_id": os.environ.get("MR_NATIVE_RUN_ID", ""),
        "contract_path": str(campaign / "contract.json"), "contract_digest": digest(campaign / "contract.json"),
        "target_digest": target["sha256"], "created_at": now(), "materials": entries,
        "receipts": [str(path) for path in dependencies], "subject": visible_subject,
        "subject_hashes": subject_hashes,
        "author_jobs": sorted(set(author_jobs)), "independent": policy["independent"],
        "isolation": contract["isolation"], "task": task,
        "bounds": bounds, "iteration": iteration, "iteration_limit": iteration_limit,
        "constraints": {} if policy["independent"] else inputs.get("constraints", {}),
        "authorized_write_paths": authorized_write_paths,
        "formal_binding": formal_binding,
        "native_formal_target_digest": digest(Path(str(native_bound["statement_source"]))) if native_bound is not None else None,
        "input_digest": value_digest(inputs),
        "completion_contract": {key: contract[key] for key in ["campaign_id", "goal", "required_deliverables", "required_examinations"]},
        "receipt_context": policy.get("receipt_context", "integrity-only"),
    }
    manifest_digest = value_digest(manifest)
    manifest["digest"] = manifest_digest
    save_new(directory / "manifest.json", manifest)
    save_new(campaign / "assignments" / f"{packet_id}.json", inputs)
    decisions = array(policy["decisions"], "decisions")
    template: Record = {
        "packet_id": packet_id, "packet_digest": manifest_digest, "job_id": packet_id,
        "target_digest": target["sha256"], "stage": stage, "decision": "",
        "report": "report.md", "evidence": [], "first_unjustified_step": "",
        "dependencies": [], "materials": [], "subject": {}, "items": [],
        "next_action": "", "state": {}, "exposure": {"read_only_packet": True, "unexpected_material": []},
    }
    save_new(directory / "result-template.json", template)
    material_lines = "\n".join(f"- {item['kind']}: `{item['path']}`" for item in entries)
    prompt = (
        f"# {required_role}\n\nRead `{ROOT / 'skills' / required_role / 'SKILL.md'}` and "
        f"`{ROOT / 'references' / 'protocol.md'}`. This is the {stage} step of a running native workflow. "
        "Do not launch, advance, or replace the parent workflow.\n\n"
        f"{task}\n\n## Authorized mathematical context\n\n{material_lines}\n\n"
        f"Write reports and returned artifacts under `{output_dir}`. Additional authorized source writes: {authorized_write_paths}. "
        "No other project writes are authorized by this packet. The formalize role may execute its bound native research-task run under that run's existing rules; never advance this parent campaign. "
        "Preserve the assigned target. Copy the JSON structure in "
        f"`{directory / 'result-template.json'}` to `{output_dir / 'result.json'}` and complete it. "
        f"Allowed decisions: {', '.join(str(value) for value in decisions)}. "
        "Every decision needs the substantive report and its evidence; no vote, confidence, or subprocess exit establishes mathematics. "
        "Paths in report/evidence refer to files in this output directory. Do not include hidden reasoning; provide the mathematical argument.\n\n"
        "Read only the context authorized for this role; material permitted to another role is not permission for this assignment. "
        "Private dependency fingerprints bind the examined version; they do not supply assumptions or authorize reading excluded files. If a needed definition, lemma or argument is absent from the permitted materials, identify the exact missing input. "
        "If prohibited material was exposed, record it in exposure.unexpected_material; the required independent result must be obtained afresh. "
        "The packet limits supplied context; it is not an operating-system security boundary.\n"
    )
    if policy["independent"] and "review" not in allowed:
        prompt += "\nPreserve verdict blindness: obtain no sibling verdict, claimant commentary or excluded proof. Commit this examination before any comparison.\n"
    elif policy["independent"]:
        prompt += "\nYou are a fresh adjudicating examiner. The preserved findings supplied to this role are intentionally visible. Judge their arguments and proposed repairs separately; do not adopt the author's or another examiner's verdict as authority. Do not consult active authors or inherit their private conversation.\n"
    if manifest["receipt_context"] == "full-dependency-closure":
        prompt += "\nThis assignment is explicitly authorized to read the verified receipt dependency closure, each frozen result and its bound artifacts. Reconstruct the available mathematics, exact failed routes, adopted constructions, open dependencies and examinations from that record. A summary cannot substitute for its arguments. Select narrower contexts for subsequent workers; this permission does not propagate to them.\n"
    (directory / "prompt.md").write_text(prompt, encoding="utf-8")
    return {
        "packet_path": str(directory), "result_path": str(output_dir / "result.json"),
        "scope_id": scope, "stage": stage, "packet_digest": manifest_digest,
        "contract_path": str(campaign / "contract.json"),
        "input": inputs, "subject": subject, "materials": inputs.get("materials", []),
        "bounds": bounds, "iteration": iteration, "iteration_limit": iteration_limit,
        "agent_args": {"packet_path": str(directory), "output_path": str(output_dir / "result.json"), "scope_id": scope, "stage": stage, "task": str(directory / "prompt.md")},
    }


def packet_manifest(campaign: Path, directory: Path) -> Record:
    directory = directory.resolve()
    require(within(directory, [campaign / "packets"]), "Packet is outside this campaign")
    manifest = load(directory / "manifest.json")
    payload = {key: value for key, value in manifest.items() if key != "digest"}
    require(value_digest(payload) == manifest["digest"], "Packet manifest changed")
    require(digest(campaign / "contract.json") == manifest["contract_digest"], "Campaign contract changed after dispatch")
    for raw in array(manifest["materials"], "packet materials"):
        item = record(raw, "material")
        path = Path(string(item["path"], "packet artifact"))
        require(path.is_file() and digest(path) == item["sha256"], f"Frozen packet changed: {path}")
    return manifest


def output_record(receipt_path: Path, receipt: Record) -> Record:
    result = load(Path(string(receipt["result_path"], "result_path")))
    report_kinds = {
        "sources": "prior_art", "formulation": "construction", "explore": "candidate_proof",
        "repair": "repair", "formalize": "formal_proof", "semantics": "semantic",
        "write": "manuscript", "simplify": "construction", "concept": "construction", "salvage": "failure",
        "statement_draft": "statement_surface", "statement_reconcile": "statement_surface",
    }
    report_material: Record = {"path": result["report"], "kind": report_kinds.get(str(receipt["stage"]), "review")}
    continuation = record(receipt["assignment"], "assignment").copy()
    if not policy_at(str(receipt["stage"]))["independent"]:
        returned_subject = record(result.get("subject", {}), "subject")
        if any(key in returned_subject for key in ["statement", "proof", "formal_target", "formal_proof", "manuscript", "statement_surface"]):
            continuation["subject"] = returned_subject
        continuation["materials"] = [*array(continuation.get("materials", []), "materials"), *array(result.get("materials", []), "materials"), report_material]
        for field in ["formal_binding", "task", "attack", "constraints"]:
            if field in result:
                continuation[field] = result[field]
    continuation["receipts"] = [str(receipt_path)]
    next_input = continuation.copy()
    next_input["action"] = result.get("next_action", "none")
    items: list[Json] = []
    for raw in array(result.get("items", []), "items"):
        item = record(raw, "item").copy()
        item["receipts"] = list(dict.fromkeys([*array(item.get("receipts", []), "item receipts"), str(receipt_path)]))
        items.append(item)
    return {
        "decision": result["decision"], "packet_path": receipt["packet_path"],
        "result_path": receipt["result_path"], "receipt_path": str(receipt_path),
        "scope_id": receipt["scope_id"], "state": result.get("state", {}),
        "items": items, "next_action": result.get("next_action", ""),
        "subject": result.get("subject", {}), "materials": result.get("materials", []),
        "result": result,
        "report_material": report_material, "continuation_json": json.dumps(continuation, ensure_ascii=False),
        "next_input_json": json.dumps(next_input, ensure_ascii=False),
    }


def check(*, freeze: bool = True) -> Record:
    campaign, scope, stage, inputs = environment()
    contract, project, roots = contract_at(campaign)
    directory = Path(os.environ["MR_PACKET_PATH"]).resolve()
    manifest = packet_manifest(campaign, directory)
    assignment = load(campaign / "assignments" / f"{manifest['packet_id']}.json")
    require(value_digest(assignment) == manifest["input_digest"], "Controller assignment changed after dispatch")
    require(manifest["scope_id"] == scope and manifest["stage"] == stage, "Result is bound to another stage or scope")
    result = load(directory / "output" / "result.json")
    validate(result, "result.schema.json")
    policy = policy_at(stage)
    for field in ["packet_id", "job_id", "target_digest"]:
        require(result[field] == manifest[field], f"Result has the wrong {field}")
    require(result["packet_digest"] == manifest["digest"], "Result belongs to another packet version")
    require(result["stage"] == stage, "Result has the wrong stage")
    require(result["decision"] in array(policy["decisions"], "decisions"), f"Illegal {stage} decision: {result['decision']}")
    exposure = record(result["exposure"], "exposure")
    if policy["independent"]:
        if exposure["read_only_packet"] is not True or array(exposure["unexpected_material"], "unexpected exposure"):
            raise ExposureError("Independent review did not preserve its context boundary; preserve the finding and obtain a fresh independent assignment. A retry cannot erase this exposure.")
        require(result["job_id"] not in array(manifest["author_jobs"], "authors"), "A claimant may not supply its independent review")
    dependencies = receipt_paths(manifest["receipts"])
    dependencies += receipt_paths(result["dependencies"])
    dependencies = list(dict.fromkeys(dependencies))
    for path in dependencies:
        verify_receipt(path, campaign)
    out = directory / "output"
    report = existing(result["report"], out, [out])
    require(report.stat().st_size > 0, "The mathematical report is empty")
    artifacts = [report]
    for raw in array(result["evidence"], "evidence"):
        evidence = record(raw, "evidence")
        existing(evidence["path"], out, [out])
    subject = record(assignment.get("subject", {}), "assigned subject").copy()
    subject.update(record(result.get("subject", {}), "returned subject"))
    subject.pop("version", None)
    if result["decision"] in array(policy.get("statement_required", []), "statement_required"):
        require("statement" in subject, "This disposition requires the exact statement artifact")
    if result["decision"] in array(policy.get("proof_required", []), "proof_required"):
        require("proof" in subject, "This disposition requires the candidate argument artifact")
    if stage == "formalize" and result["decision"] == "candidate":
        require("formal_target" in subject and "formal_proof" in subject, "Formalization requires the exact formal statement and formal proof artifacts")
    if stage in ["statement_draft", "statement_reconcile"] and result["decision"] == "ready":
        require("statement_surface" in subject, "This disposition requires the exact statement surface and its clause correspondence")
    result["subject"] = subject
    references = artifact_references(result)
    for owner, field in references:
        path = existing(owner[field], out, [out, *roots])
        owner[field] = str(path)
        artifacts.append(path)
    for returned_subject in result_subjects(result):
        dependency_paths = [existing(path, out, [out, *roots]) for path in array(returned_subject.get("dependencies", []), "subject dependencies")]
        if dependency_paths:
            returned_subject["dependencies"] = [str(path) for path in dependency_paths]
            artifacts.extend(dependency_paths)
    if "author_job" not in subject and "proof" in subject:
        subject["author_job"] = manifest["job_id"]
    if not freeze:
        return {"valid": True}
    receipt_dir = campaign / "receipts" / string(manifest["packet_id"], "packet_id")
    require(not receipt_dir.exists(), "This packet already has a frozen return; produce a new packet for a new version")
    receipt_dir.mkdir(parents=True)
    mapping: dict[str, str] = {}
    frozen_artifacts: list[Json] = []
    for index, source in enumerate(dict.fromkeys(artifacts)):
        destination = receipt_dir / "artifacts" / f"{index:03d}-{source.name}"
        destination.parent.mkdir(exist_ok=True)
        shutil.copyfile(source, destination)
        destination.chmod(0o444)
        mapping[str(source)] = str(destination)
        frozen_artifacts.append({"path": str(destination), "sha256": digest(destination)})
    for owner, field in references:
        owner[field] = mapping[str(owner[field])]
    for returned_subject in result_subjects(result):
        if "dependencies" in returned_subject:
            returned_subject["dependencies"] = [mapping[str(path)] for path in array(returned_subject["dependencies"], "subject dependencies")]
        returned_subject["version"] = value_digest(subject_fingerprints(returned_subject, project, roots))
    result["report"] = mapping[str(report)]
    result_path = receipt_dir / "result.json"
    save_new(result_path, result)
    frozen_artifacts.append({"path": str(result_path), "sha256": digest(result_path)})
    receipt: Record = {
        "format": 1, "job_id": manifest["job_id"], "scope_id": scope, "stage": stage,
        "packet_path": str(directory), "packet_digest": manifest["digest"],
        "contract_digest": manifest["contract_digest"], "target_digest": manifest["target_digest"],
        "result_path": str(result_path), "artifacts": frozen_artifacts,
        "inputs": manifest["materials"], "receipts": [str(path) for path in dependencies],
        "examined_subject": manifest["subject_hashes"],
        "returned_subject": subject_fingerprints(subject, project, roots),
        "assignment": assignment,
        "created_at": now(), "native_run_id": manifest["native_run_id"],
    }
    receipt["digest"] = value_digest(receipt)
    receipt_path = receipt_dir / "receipt.json"
    save_new(receipt_path, receipt)
    return output_record(receipt_path, receipt)


def inspect_result() -> Record:
    campaign, scope, stage, inputs = environment()
    directory = Path(os.environ["MR_PACKET_PATH"]).resolve()
    require(within(directory, [campaign / "packets"]), "Packet is outside this campaign")
    contract_at(campaign)
    packet_manifest(campaign, directory)
    diagnostic_path = ""
    retryable = True
    try:
        check(freeze=False)
        valid = True
    except (ContractError, OSError, ValueError, KeyError) as error:
        valid = False
        retryable = not isinstance(error, ExposureError)
        diagnostic = directory / "execution" / f"validation-{uuid.uuid4().hex}.txt"
        diagnostic.parent.mkdir(exist_ok=True)
        diagnostic.write_text(f"The returned representation did not satisfy the assigned artifact contract.\n\n{error}\n\nPreserve the target, context restrictions, exposure record and completed mathematical checkpoints. Repair the representation or finish the actual missing work. A formatting correction cannot establish a theorem or erase prohibited exposure.\n", encoding="utf-8")
        diagnostic_path = str(diagnostic)
    return {
        "valid": valid,
        "retryable": retryable,
        "diagnostic_path": diagnostic_path,
        "recovery_args": {"packet_path": str(directory), "output_path": str(directory / "output" / "result.json"), "scope_id": scope, "stage": stage, "task": str(directory / "prompt.md"), "diagnostic_path": diagnostic_path},
    }


def decision() -> Record:
    campaign, scope, stage, inputs = environment()
    contract, project, roots = contract_at(campaign)
    values = json.loads(os.environ.get("MR_RESULT_JSON", "[]"))
    if isinstance(values, dict):
        values = values.get("receipts", [])
    paths = receipt_paths(values)
    portfolio_id = os.environ.get("MR_PORTFOLIO_ID", "")
    portfolio: Record = {}
    if portfolio_id:
        require(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,159}", portfolio_id) is not None, "Invalid exploration wave ID")
        directory = campaign / "portfolios" / portfolio_id
        event = os.environ.get("MR_PORTFOLIO_EVENT", "snapshot")
        require(event in ["start", "returned", "snapshot"], "Unknown exploration publication event")
        if event != "snapshot":
            assignment_id = string(os.environ.get("MR_PORTFOLIO_ASSIGNMENT", ""), "exploration assignment")
            for path in paths:
                verify_receipt(path, campaign)
            require(event != "returned" or bool(paths), "A completed branch must publish its frozen receipt")
            publication: Record = {
                "event": event, "lane": scope, "assignment_id": assignment_id,
                "contract_digest": digest(campaign / "contract.json"), "created_at": now(),
                "receipts": [str(path) for path in paths] if event == "returned" else [],
            }
            if event == "start":
                publication["question"] = string(inputs.get("task", ""), "assigned mathematical question")
                publication["subject"] = inputs.get("subject", {})
            event_id = uuid.uuid4().hex
            pending = directory / "events" / f"{event_id}.pending"
            save_new(pending, publication)
            pending.replace(pending.with_suffix(".json"))
        publications = [load(path) for path in (directory / "events").glob("*.json")]
        publications.sort(key=lambda item: str(item["created_at"]))
        assignments: dict[str, Record] = {}
        for publication in publications:
            require(publication["contract_digest"] == digest(campaign / "contract.json"), "Exploration event belongs to another contract")
            lane = string(publication["lane"], "exploration lane")
            assignment_id = string(publication["assignment_id"], "exploration assignment")
            if publication["event"] == "start":
                assignments[lane] = {
                    "lane": lane, "assignment_id": assignment_id, "status": "running",
                    "question": publication["question"], "subject": publication.get("subject", {}),
                }
            elif publication["event"] == "returned":
                paths.extend(receipt_paths(publication["receipts"]))
                if lane in assignments and assignments[lane]["assignment_id"] == assignment_id:
                    assignments[lane]["status"] = "returned"
        paths = list(dict.fromkeys(paths))
        portfolio = {"portfolio_id": portfolio_id, "assignments": list(assignments.values())}
    results: list[Json] = []
    for path in paths:
        receipt = verify_receipt(path, campaign)
        results.append(output_record(path, receipt))
    output: Record = {"scope_id": scope, "stage": stage, "input": inputs, "receipts": [str(path) for path in paths], "results": results, **allowance(campaign, scope, stage, record(contract["bounds"], "bounds"))}
    if portfolio_id:
        snapshot = campaign / "portfolios" / portfolio_id / "snapshots" / f"{uuid.uuid4().hex}.json"
        save_new(snapshot, {**portfolio, "completed": results, "created_at": now()})
        director_input = inputs.copy()
        director_input["materials"] = [*array(inputs.get("materials", []), "materials"), {"path": str(snapshot), "kind": "construction"}]
        director_input["receipts"] = list(dict.fromkeys([*array(inputs.get("receipts", []), "receipts"), *[str(path) for path in paths]]))
        output.update({"director_input": director_input, "portfolio_snapshot": str(snapshot)})
    return output


def native_inputs(binding: Record, expected_target: str) -> Record:
    validate(binding, "proof-binding.schema.json")
    run_id = string(binding["run_id"], "formal run_id")
    project = Path(string(binding["project_root"], "formal project_root")).resolve()
    require(project.is_dir(), "The formal proof project does not exist")
    command = shutil.which("speckit-flow")
    require(command is not None, "speckit-flow is required for mathematical acceptance")
    inputs_command = [command, "proof-inputs", run_id]
    bound = subprocess.run(inputs_command, cwd=project, env={**os.environ, "SPECIFY_INIT_DIR": str(project)}, capture_output=True, text=True, timeout=120, check=False)
    require(bound.returncode == 0, f"Cannot read the bound native proposition: {bound.stderr}\n{bound.stdout}")
    actual = record(json.loads(bound.stdout), "native proof inputs")
    require(value_digest(actual) == binding["inputs_digest"], "The native formal statement binding changed")
    require(binding["target_digest"] == expected_target, "Formal binding refers to another intended target")
    return actual


def native_proof(binding: Record, campaign: Path, expected_target: str, formal_target_hash: str) -> Record:
    bound = native_inputs(binding, expected_target)
    require(digest(Path(string(bound["statement_source"], "native formal statement"))) == formal_target_hash, "The semantic review did not inspect the actual bound native statement")
    run_id = string(binding["run_id"], "formal run_id")
    project = Path(string(binding["project_root"], "formal project_root")).resolve()
    command = shutil.which("speckit-flow")
    require(command is not None, "speckit-flow is required for mathematical acceptance")
    config_command = [command, "proof-config", run_id]
    configured = subprocess.run(config_command, cwd=project, env={**os.environ, "SPECIFY_INIT_DIR": str(project)}, capture_output=True, text=True, timeout=120, check=False)
    require(configured.returncode == 0, f"Cannot read native proof polarity: {configured.stderr}")
    configuration = record(json.loads(configured.stdout), "native proof configuration")
    require(configuration["outcome"] == binding["outcome"], "Native proof polarity differs from the claimed conclusion")
    verification = campaign / "verification" / uuid.uuid4().hex
    verification.mkdir(parents=True)
    report_path = verification / "native-proof-check.json"
    check_command = [command, "check-proof", run_id, "--report", str(report_path)]
    checked = subprocess.run(check_command, cwd=project, env={**os.environ, "SPECIFY_INIT_DIR": str(project)}, capture_output=True, text=True, timeout=600, check=False)
    (verification / "stdout.txt").write_text(checked.stdout, encoding="utf-8")
    (verification / "stderr.txt").write_text(checked.stderr, encoding="utf-8")
    require(checked.returncode == 0 and report_path.is_file(), f"Native proof comparison failed; retained logs: {verification}")
    result = load(report_path)
    require(result.get("exit_code") == 0 and re.fullmatch(r"[a-f0-9]{40}", str(result.get("source_revision", ""))) is not None, f"Native proof comparison did not return its checked source revision: {report_path}")
    reconfigured = subprocess.run(config_command, cwd=project, env={**os.environ, "SPECIFY_INIT_DIR": str(project)}, capture_output=True, text=True, timeout=120, check=False)
    require(reconfigured.returncode == 0 and record(json.loads(reconfigured.stdout), "native proof configuration") == configuration, "Native proof configuration changed during verification")
    return {"report": str(report_path), "sha256": digest(report_path), "inputs_digest": binding["inputs_digest"], "run_id": run_id, "outcome": configuration["outcome"], "source_revision": result["source_revision"]}


def finish() -> Record:
    campaign, scope, stage, inputs = environment()
    contract, project, roots = contract_at(campaign)
    values = json.loads(os.environ.get("MR_RESULT_JSON", "[]"))
    if isinstance(values, dict):
        values = values.get("receipts", [])
    paths = receipt_paths(values)
    require(bool(paths), "Completion requires frozen evidence")
    roots_receipts = [verify_receipt(path, campaign) for path in paths]
    collected: dict[Path, Record] = {}
    pending = paths.copy()
    while pending:
        path = pending.pop()
        if path in collected:
            continue
        receipt = load(path)
        collected[path] = receipt
        pending.extend(receipt_paths(receipt["receipts"]))
    receipts = list(collected.values())
    results = [load(Path(string(receipt["result_path"], "result path"))) for receipt in receipts]
    closing = [load(Path(string(receipt["result_path"], "result path"))) for receipt in roots_receipts if receipt["stage"] == "close"]
    require(len(closing) == 1, "Completion needs exactly one current close judgment")
    conclusion = closing[0]
    disposition = string(conclusion["decision"], "completion decision")
    goal = string(contract["goal"], "goal")
    if disposition in ["unresolved", "cancelled"]:
        return {"decision": disposition, "resolved": False, "completion_path": "", "target_digest": record(contract["target"], "target")["sha256"], "receipts": [str(path) for path in paths]}
    require(not array(conclusion.get("open_obligations", []), "open obligations"), "The original goal has unresolved obligations")
    require(goal != "prove" or disposition == "proved", "A disproof does not fulfill a prove-only assignment")
    required = array(contract["required_deliverables"], "required deliverables")
    delivered = record(conclusion.get("deliverables", {}), "deliverables")
    for label in required:
        require(str(label) in delivered, f"Missing required deliverable: {label}")
        existing(delivered[str(label)], project, roots)
    closing_subject = record(conclusion.get("subject", {}), "closing subject")
    current = subject_fingerprints(closing_subject, project, roots)
    examined_keys = {
        "review": ["statement", "proof", "dependencies"],
        "controls": ["statement", "proof", "dependencies"],
        "adjudicate": ["statement", "proof", "dependencies"],
        "reconstruct": ["statement", "dependencies"],
        "semantics": ["formal_target", "dependencies"],
        "fresh_read": ["manuscript", "dependencies"],
        "sources": ["statement", "dependencies"],
        "fidelity": ["statement", "proof", "manuscript", "statement_surface", "dependencies"],
        "prose": ["manuscript", "statement_surface", "dependencies", *(key for key in ["proof", "formal_target", "formal_proof"] if key in current)],
        "ownership": ["statement", "manuscript", "statement_surface", "dependencies"],
        "clause_audit": ["statement", "statement_surface", "dependencies"],
    }
    positive = {"review": "survives", "controls": "survives", "adjudicate": "clear", "reconstruct": "proved", "semantics": "matched", "fresh_read": "clear", "sources": "ready", "fidelity": "clear", "prose": "clear", "ownership": "clear", "clause_audit": "clear"}
    current_results: dict[str, list[Record]] = {}
    current_receipts: dict[str, list[Record]] = {}
    for receipt, result in zip(receipts, results):
        examination = str(receipt["stage"])
        favorable = examination in positive and result["decision"] == positive[examination]
        favorable = favorable or (examination == "reconstruct" and disposition == "refuted" and goal == "settle" and result["decision"] == "counterexample")
        if examination not in examined_keys or not favorable:
            continue
        examined = record(receipt.get("examined_subject", {}), "examined subject")
        if all(key in current and examined.get(key) == current[key] for key in examined_keys[examination]):
            current_results.setdefault(examination, []).append(result)
            current_receipts.setdefault(examination, []).append(receipt)
    required_stages = array(contract["required_examinations"], "required examinations")
    for required_stage in required_stages:
        require(bool(current_results.get(str(required_stage))), f"Required favorable examination of the current artifact is absent: {required_stage}")
    addressed = record(conclusion.get("dispositions", {}), "dispositions")
    adverse = {"defect", "counterexample", "inconclusive", "mismatch", "unresolved", "mathematical_gap", "revise"}
    for path, receipt in collected.items():
        result = load(Path(string(receipt["result_path"], "result path")))
        if receipt["stage"] in examined_keys and result["decision"] in adverse:
            require(str(path) in addressed, f"A preserved examination needs an explicit evidence-backed disposition: {path}")
            disposition_record = record(addressed[str(path)], "finding disposition")
            require(disposition_record.get("status") in ["repaired", "objection_rejected", "evidence_for_refutation", "route_not_used"], "Invalid examination disposition")
            string(disposition_record.get("reason"), "mathematical reason")
            existing(disposition_record.get("evidence"), project, roots)
    target_digest = string(record(contract["target"], "target")["sha256"], "target digest")
    if goal in ["prove", "settle"]:
        semantics = current_results.get("semantics", [])
        require(bool(semantics), "The intended and formal statements have no current independent semantic match")
        binding = record(conclusion.get("formal_binding"), "formal_binding")
        require(any(result.get("formal_binding") == binding for result in semantics), "The semantic review concerns a different formal binding")
        require(binding["outcome"] == disposition, "Proof polarity does not match the completion claim")
        verified = native_proof(binding, campaign, target_digest, string(current.get("formal_target"), "formal target hash"))
    else:
        require(disposition == "delivered", "A report assignment completes by delivery of its requested artifact")
        readers = current_receipts.get("fresh_read", [])
        require(bool(readers), "The report needs its independent reader's current result")
        read_hashes = {str(record(item, "reader input")["sha256"]) for receipt in readers for item in array(receipt["inputs"], "reader inputs")}
        for label in required:
            require(digest(existing(delivered[str(label)], project, roots)) in read_hashes, f"The required deliverable lacks a current independent read: {label}")
        verified = {"kind": "requested-artifact-delivery"}
    receipt: Record = {"decision": disposition, "resolved": True, "target_digest": target_digest, "verification": verified, "receipts": [str(path) for path in paths], "created_at": now()}
    path = campaign / "completion" / f"{uuid.uuid4().hex}.json"
    save_new(path, receipt)
    return {**receipt, "completion_path": str(path)}


def main() -> None:
    parser = argparse.ArgumentParser(description="Prepare research contexts and check artifacts at native Spec Kit transitions.")
    parser.add_argument("operation", choices=["packet", "inspect", "check", "decision", "finish"])
    args = parser.parse_args()
    handlers = {"packet": packet, "inspect": inspect_result, "check": check, "decision": decision, "finish": finish}
    try:
        result = handlers[args.operation]()
        print(json.dumps(result, ensure_ascii=False))
    except (ContractError, OSError, ValueError, KeyError, subprocess.TimeoutExpired) as error:
        print(json.dumps({"error": str(error), "operation": args.operation}), file=sys.stderr)
        raise SystemExit(2) from error


if __name__ == "__main__":
    main()
