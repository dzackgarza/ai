#!/usr/bin/env python3
# /// script
# requires-python = ">=3.14"
# dependencies = ["pydantic>=2,<3", "pyyaml>=6"]
# ///
from __future__ import annotations

import base64
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import uuid
from pathlib import Path, PurePosixPath
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from lean_statement import StatementArtifacts

NAMESPACE = "speckit-research-review"
SIGNER = "speckit-research-review"
KEY = Path.home() / ".local/state/speckit-review/authority"
PHASES = {"design", "spec", "plan", "statement", "result", "delivery"}
MATHEMATICAL_DOMAINS = {
    "mathematical-research", "lean-formalization", "mathematical-computation",
    "qual-corpus", "lattice-records", "research-contract",
}
SHA = re.compile(r"[0-9a-f]{40}")
TASK = re.compile(rb"(?m)^([ \t]*- \[)([ xX])(\] (T[0-9]+)(?=[ \t\r\n]|$))")


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def run(*args, input=None):
    return subprocess.check_output(args, input=input)


def git(*args):
    return run("git", *args)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def encode(value):
    return (json.dumps(value, sort_keys=True, ensure_ascii=False) + "\n").encode()


def load(path):
    return json.loads(path.read_bytes())


def write(path, value):
    path.write_bytes(encode(value))


def emit(value):
    sys.stdout.buffer.write(encode(value))


def repo_path(value):
    p = PurePosixPath(value)
    require(value and not p.is_absolute() and ".." not in p.parts and p.as_posix() == value, "Expected repository-relative path")
    return value


def run_path(run_id):
    require(re.fullmatch(r"[a-f0-9-]+", run_id), "Invalid native run ID")
    return Path(".specify/workflows/runs") / run_id


def private_run(run_id):
    p = run_path(run_id)
    require(p.is_dir(), "Native run directory missing")
    require(not git("ls-files", "--", str(p.parent)), "Native run evidence must not be tracked")
    if subprocess.run(["git", "check-ignore", "-q", str(p / "request.md")]).returncode:
        exclude = Path(git("rev-parse", "--git-path", "info/exclude").decode().strip())
        with exclude.open("a") as f:
            f.write("\n/" + p.parent.as_posix() + "/\n")
    return p


def commit(value):
    require(SHA.fullmatch(value), "Expected exact Git commit SHA")
    git("cat-file", "-e", value + "^{commit}")
    return value


def head():
    return git("rev-parse", "HEAD").decode().strip()


def blob(revision, path):
    return git("show", f"{revision}:{path}")


def entry(revision, path):
    return git("ls-tree", revision, "--", path).decode()


def task_states(text):
    states = {}
    for match in TASK.finditer(text):
        name = match[4].decode()
        require(name not in states, f"Duplicate task identity {name}")
        states[name] = match[2] != b" "
    return states


def normalize_tasks(text, ids=None):
    normalized = TASK.sub(lambda m: m[1] + b" " + m[3], text)
    if ids is None:
        return normalized
    matches = list(TASK.finditer(normalized))
    blocks = {}
    for i, m in enumerate(matches):
        if m[4].decode() in ids:
            end = matches[i + 1].start() if i + 1 < len(matches) else len(normalized)
            block = normalized[m.start():end]
            heading = re.search(rb"(?m)^#{1,6} ", block)
            blocks[m[4].decode()] = block[:heading.start() if heading else len(block)].strip()
    return blocks


def verified_payload(receipt):
    payload = receipt["payload"].encode()
    with tempfile.TemporaryDirectory(prefix="native-review-") as temp:
        signers = Path(temp) / "signers"
        signature = Path(temp) / "signature"
        signers.write_text(os.environ.get("REVIEW_SIGNERS") or (Path.home() / "ai/spec-kit/workflows/research-review.allowed-signers").read_text())
        signature.write_text(receipt["signature"])
        run("ssh-keygen", "-Y", "verify", "-f", str(signers), "-I", SIGNER, "-n", NAMESPACE, "-s", str(signature), input=payload)
    return json.loads(payload)


def authorize(repository, role, work_unit, feature, domain, authority, tasks="", plan=""):
    require(re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository), "Expected the actual GitHub owner/repository")
    require(role in {"task", "planner"} and authority.strip(), "Actual assignment and approval locator required")
    b = {"repository": repository.lower(), "role": role, "work_unit": work_unit, "feature": repo_path(feature), "domain": domain, "authority": authority}
    if role == "task" or domain in MATHEMATICAL_DOMAINS:
        ids = tasks.split(",")
        require(ids and len(ids) == len(set(ids)) and all(re.fullmatch(r"T[0-9]+", t) for t in ids), "Invalid assigned task identities")
        require(SHA.fullmatch(plan), "Invalid assigned planning revision")
        if role == "task":
            require(work_unit == feature + ":" + tasks, "Invalid assigned task identity")
        b.update(tasks=ids, plan_revision=plan)
    else:
        require(not tasks and not plan, "A planning assignment is not an execution assignment")
    payload = encode({"kind": "allocation", "binding": b})
    signature = run("ssh-keygen", "-Y", "sign", "-f", str(KEY), "-n", NAMESPACE, input=payload).decode()
    print(base64.urlsafe_b64encode(encode({"payload": payload.decode(), "signature": signature})).decode())


def binding():
    origin = git("config", "--get", "remote.origin.url").decode().strip()
    repository = re.fullmatch(r"(?:https://github\.com/|ssh://git@github\.com/|git@github\.com:)([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+?)(?:\.git)?/?", origin)
    require(repository, "Expected actual GitHub origin")
    b = {
        "repository": repository[1].lower(),
        "work_unit": os.environ["REVIEW_WORK_UNIT"],
        "role": os.environ["REVIEW_ROLE"],
        "feature": repo_path(os.environ["REVIEW_FEATURE"]),
        "domain": os.environ["REVIEW_DOMAIN"],
        "authority": os.environ["REVIEW_AUTHORITY"],
    }
    require(b["role"] in {"planner", "task"} and b["authority"].strip(), "Unknown assigned role or absent authority")
    if b["role"] == "task" or b["domain"] in MATHEMATICAL_DOMAINS:
        ids = os.environ["REVIEW_TASKS"].split(",")
        require(ids and len(ids) == len(set(ids)) and all(re.fullmatch(r"T[0-9]+", t) for t in ids), "Invalid assigned task identities")
        b.update(tasks=ids, plan_revision=commit(os.environ["REVIEW_PLAN"]))
        if b["role"] == "task":
            require(b["work_unit"] == b["feature"] + ":" + ",".join(ids), "Task identity differs from native binding")
    allocation = verified_payload(json.loads(base64.urlsafe_b64decode(os.environ["REVIEW_ALLOCATION"])))
    require(allocation == {"kind": "allocation", "binding": b}, "Allocation does not authorize this repository, role, task and plan")
    return b


def plan_check(b, revision=None, completed=False):
    feature, plan = b["feature"], b["plan_revision"]
    path = feature + "/tasks.md"
    require(subprocess.run(["git", "merge-base", "--is-ancestor", plan, head()]).returncode == 0, "Approved plan is not in this checkout")
    for name in ("spec.md", "plan.md"):
        blob(plan, feature + "/" + name)
    original = blob(plan, path)
    states = task_states(original)
    if not all(t in states and not states[t] for t in b["tasks"]):
        return "Assigned tasks are not open in the approved planning revision"
    current = blob(revision, path) if revision else Path(path).read_bytes()
    if normalize_tasks(original) != normalize_tasks(current):
        return "Task text or execution order changed; obtain actual planning correction or refreshed approval"
    plan_paths = [f":(top,literal){feature}", ".specify/memory/constitution.md", "AGENTS.md", f":(exclude,top,literal){path}"]
    cmd = ["git", "diff", "--quiet", plan]
    if revision:
        cmd.append(revision)
    if subprocess.run([*cmd, "--", *plan_paths]).returncode:
        return "Governing feature artifacts changed; obtain actual planning correction or refreshed approval"
    if not revision and git("ls-files", "--others", "--exclude-standard", "--", *plan_paths):
        return "Untracked planning artifact changes require the planning owner"
    now = task_states(current)
    if any(now.get(t) != completed for t in b["tasks"]):
        return "Assigned task checkbox is not in the required state"
    return ""


def capture(run_id):
    p = private_run(run_id)
    b = binding()
    predecessor = os.environ.get("REVIEW_PREDECESSOR", "")
    request = p / "request.md"
    if predecessor and not request.exists():
        old = run_path(predecessor) / "request.md"
        if old.is_file():
            shutil.copyfile(old, request)
            if b["role"] == "planner":
                shutil.copyfile(old, p / "original-request.md")
    if b["role"] == "planner" and not request.exists():
        request.write_text("Assigned planning authority: " + b["authority"] + "\n")
    if b["role"] == "task" and not (p / "original-request.md").exists():
        with request.open("a") as f:
            f.write("\nAssigned native task authority\n" + encode(b).decode())
            f.write("Starting commit: " + head() + "\n")
        shutil.copyfile(request, p / "original-request.md")
    emit({"head": head(), "binding": b,
          "original_sha256": digest((p / "original-request.md").read_bytes()) if b["role"] == "task" else None,
          "workflow_revision": run("git", "-C", str(Path.home() / "ai"), "rev-parse", "HEAD").decode().strip()})


def freeze(run_id):
    p = private_run(run_id)
    request = (p / "request.md").read_bytes()
    require(request.strip(), "Original assignment is missing")
    original = p / "original-request.md"
    if original.exists():
        require(request.startswith(original.read_bytes()), "Original assignment was rewritten")
    else:
        original.write_bytes(request)
    emit({"sha256": digest(original.read_bytes())})


def check_plan():
    reason = plan_check(binding())
    emit({"ready": not reason, "reason": reason})


def scoped_candidate(p):
    commits_file = p / "commits.txt"
    require(commits_file.is_file(), "Record attributable commits in commits.txt (empty only for evidence-only work or a result verified at another owner)")
    commits = [commit(line.strip()) for line in commits_file.read_text().splitlines() if line.strip()]
    require(len(commits) == len(set(commits)), "Duplicate candidate commit")
    paths = {}
    patches = []
    previous = None
    for revision in commits:
        require(subprocess.run(["git", "merge-base", "--is-ancestor", revision, head()]).returncode == 0, "Candidate commit is absent from current history")
        if previous:
            require(subprocess.run(["git", "merge-base", "--is-ancestor", previous, revision]).returncode == 0, "List attributable commits in history order")
        require(len(git("rev-list", "--parents", "-n", "1", revision).split()) == 2, "List the attributable non-merge commits, not an integration merge")
        for raw in git("diff-tree", "--no-commit-id", "--no-renames", "--name-only", "-z", "-r", revision).split(b"\0"):
            if raw:
                path = repo_path(raw.decode())
                paths[path] = entry(revision, path)
        patches.append(git("show", "--format=fuller", "--binary", "--no-ext-diff", "--no-renames", revision))
        previous = revision
    candidate = {"commits": commits, "paths": paths}
    require_current(candidate)
    return candidate, b"\n".join(patches)


def require_current(candidate):
    for path, expected in candidate["paths"].items():
        require(entry(head(), path) == expected, f"Reviewed path changed: {path}")
        require(not git("status", "--porcelain", "--untracked-files=all", "--", path), f"Reviewed path is dirty: {path}")


def statement_files(statement: StatementArtifacts) -> dict[str, Path]:
    files = {
        "statement.ndjson": statement.statement_export,
        "statement-check.log": statement.statement_check,
        "statement-source.lean": statement.statement_source,
        "proposition.txt": statement.proposition_print,
    }
    project_inputs = statement.project_inputs
    require(set(project_inputs) <= {"lakefile.toml", "lakefile.lean", "lake-manifest.json", "lean-toolchain"}, "Unexpected native project input")
    files.update(project_inputs)
    for outcome, module, challenge in (
        ("proved", "ChallengeProved", statement.outcomes.proved),
        ("refuted", "ChallengeRefuted", statement.outcomes.refuted),
    ):
        require(challenge.challenge_module == module, "Unexpected native challenge module")
        files.update({
            module + ".lean": challenge.challenge_source,
            outcome + ".ndjson": challenge.challenge_export,
            outcome + ".json": challenge.config,
        })
    return files


def review_files(p, record):
    if record["phase"] == "statement":
        from lean_statement import StatementArtifacts

        statement = StatementArtifacts.model_validate_json(encode(record["statement"]))
        for name, path in statement_files(statement).items():
            require(path.name == name and name in record["files"], "Statement artifact differs from its reviewed input")
    for name, sha in record["files"].items():
        require(PurePosixPath(name).name == name, "Invalid review evidence filename")
        require(digest((p / name).read_bytes()) == sha, "Review evidence changed: " + name)


def verdict_file(p, expected_sha):
    raw = (p / "request.json").read_bytes()
    require(digest(raw) == expected_sha, "Review receipt is not for this native occurrence")
    record = json.loads(raw)
    review_files(p, record)
    receipt = load(p / "receipt.json")
    verdict = verified_payload(receipt)
    require(verdict["request_sha256"] == expected_sha, "Receipt refers to different evidence")
    validate_verdict(verdict, record["phase"], record["binding"]["domain"])
    return record, verdict


def validate_verdict(v, phase, domain=""):
    allowed = {"accepted", "repair"}
    if phase == "spec":
        allowed.add("redesign")
    if phase == "plan":
        allowed.update({"repair_spec", "repair_design"})
    if phase == "result":
        allowed.add("plan_defect")
    if phase == "delivery" and domain not in MATHEMATICAL_DOMAINS:
        allowed.update({"repair_result", "plan_defect"})
    require(v.get("verdict") in allowed, "Invalid independent verdict")
    require(isinstance(v.get("findings"), list) and isinstance(v.get("evidence"), list) and v["evidence"], "Independent verdict lacks evidence")
    require(all(isinstance(x, str) and x.strip() for x in v["findings"] + v["evidence"]), "Empty finding or evidence")
    require((v["verdict"] == "accepted") == (not v["findings"]), "Verdict and findings disagree")
    if v["verdict"] == "accepted" and phase in {"plan", "statement", "result"}:
        pub = v["publication"]
        require(pub["kind"] in ({"git"} if phase == "plan" else {"git", "independent"}), "Invalid publication contract")
        require(pub["ref"].startswith("refs/heads/"), "Publication must name its actual branch")
        git("check-ref-format", pub["ref"])


def mathematical_result(run_id, final=False):
    from lean_actions import CheckedProofResult, ProofBinding, PublicationResult
    from lean_statement import StatementArtifacts

    p = private_run(run_id)
    b = binding()
    require(b["role"] == "task" and b["domain"] in MATHEMATICAL_DOMAINS, "Expected an assigned mathematical proof task")
    state = load(p / "state.json")
    steps = state["step_results"]
    proof = ProofBinding.model_validate_json(encode(steps["bind-lean-proof"]["output"]["data"]))
    require(proof.binding.work_unit == b["work_unit"] and proof.binding.feature_directory == b["feature"]
            and proof.binding.task_ids.split(",") == b["tasks"] and proof.binding.plan_revision == b["plan_revision"]
            and proof.binding.domain == b["domain"] and proof.binding.plan_authority == b["authority"],
            "Native proof belongs to a different assigned obligation")
    require(steps["check-published-lean-result"]["status"] == "completed", "Native published proof check is incomplete")
    checked = CheckedProofResult.model_validate_json(encode(steps["check-published-lean-result"]["output"]["data"]))
    publication_step = "verify-completion-proof" if final else "verify-proof-publication"
    require(steps[publication_step]["status"] == "completed", "Native proof publication is incomplete")
    published = PublicationResult.model_validate_json(encode(steps[publication_step]["output"]["data"]))
    require(published.verified and published.project == proof.project and published.revision == checked.source_revision,
            "Published source differs from the checked native proof")
    require(CheckedProofResult.model_validate_json((p / "published-proof-check.json").read_bytes()) == checked,
            "Native proof report changed after checking")
    producer = load(run_path(proof.statement_run) / "state.json")
    require(producer["status"] == "completed", "Statement workflow is incomplete")
    pointer = producer["step_results"]["prepare-statement-review"]["output"]["data"]
    prior = Path(pointer["directory"])
    statement, accepted = verdict_file(prior, pointer["request_sha256"])
    require(accepted["verdict"] == "accepted" and statement["phase"] == "statement",
            "Statement workflow has no accepted source-fidelity review")
    require(all(statement["binding"][key] == b[key] for key in ("repository", "feature", "domain", "tasks", "plan_revision")),
            "Statement workflow belongs to a different assigned obligation")
    require(proof.model_dump(mode="json", include=set(StatementArtifacts.model_fields)) == statement["statement"],
            "Proof input differs from the completed statement workflow")
    require(proof.publication.model_dump(mode="json") == accepted["publication"], "Required delivery changed after statement acceptance")
    return proof, checked, prior


def prepare(run_id, phase):
    require(phase in PHASES, "Unknown review phase")
    p = private_run(run_id)
    b = binding()
    request = (p / "request.md").read_bytes()
    original = (p / "original-request.md").read_bytes()
    require(request.startswith(original) and digest(original) == os.environ["REVIEW_ORIGINAL_SHA"], "Original request changed")
    if "tasks" in b:
        require(not plan_check(b), "Plan changed; return to its planning owner")
    require((p / "work.md").read_text().strip(), "Record actual task and acceptance evidence before review")
    candidate, patch = scoped_candidate(p)
    if b["role"] == "task":
        feature = b["feature"] + "/"
        require(not any(path.startswith(feature) or path in {".specify/memory/constitution.md", "AGENTS.md"} for path in candidate["paths"]), "Task candidate modified its governing planning artifacts")
    review = p / "reviews" / uuid.uuid4().hex
    review.mkdir(parents=True)
    for name in ("request.md", "original-request.md", "work.md", "workflow.yml"):
        shutil.copyfile(p / name, review / name)
    (review / "candidate.patch").write_bytes(patch)
    statement = None
    if phase == "statement":
        from lean_statement import StatementArtifacts

        require(b["role"] == "planner" and b["domain"] in MATHEMATICAL_DOMAINS, "Only mathematical statement work produces a statement review")
        state = load(p / "state.json")
        checked = state["step_results"]["check-lean-statement"]
        require(checked["status"] == "completed", "Native statement check is incomplete")
        statement = StatementArtifacts.model_validate_json(encode(checked["output"]["data"]))
        destination = review.resolve()
        for name, path in statement_files(statement).items():
            shutil.copyfile(path, destination / name)
        statement.statement_export = destination / "statement.ndjson"
        statement.statement_check = destination / "statement-check.log"
        statement.statement_source = destination / "statement-source.lean"
        statement.proposition_print = destination / "proposition.txt"
        statement.project_inputs = {name: destination / name for name in statement.project_inputs}
        for outcome, challenge in (("proved", statement.outcomes.proved), ("refuted", statement.outcomes.refuted)):
            challenge.challenge_source = destination / (challenge.challenge_module + ".lean")
            challenge.challenge_export = destination / (outcome + ".ndjson")
            challenge.config = destination / (outcome + ".json")
    if phase == "delivery":
        if b["domain"] in MATHEMATICAL_DOMAINS:
            proof, checked, prior = mathematical_result(run_id)
            require(proof.publication.kind == "independent", "No separate delivery review is required for this assignment")
            shutil.copyfile(p / "solution.ndjson", review / "native-proof.ndjson")
            shutil.copyfile(p / "published-proof-check.json", review / "native-proof-check.json")
            shutil.copyfile(p / "published-proof-check.log", review / "native-proof-check.log")
            shutil.copyfile(prior / "request.json", review / "accepted-statement.json")
            shutil.copyfile(prior / "receipt.json", review / "accepted-statement-receipt.json")
        else:
            prior = Path(os.environ["REVIEW_RESULT_DIR"])
            prior_record, result = verdict_file(prior, os.environ["REVIEW_RESULT_SHA"])
            require(result["verdict"] == "accepted" and prior_record["binding"] == b, "No accepted result for this task")
            require(candidate == prior_record["candidate"], "Delivery changed the reviewed result")
            shutil.copyfile(prior / "request.json", review / "accepted-result.json")
            shutil.copyfile(prior / "receipt.json", review / "accepted-result-receipt.json")
    record = {
        "run_id": run_id, "phase": phase, "binding": b,
        "workflow_id": "research-plan" if b["role"] == "planner" else "research-task",
        "workflow_revision": os.environ["REVIEW_WORKFLOW_REVISION"],
        "directory": str(review), "candidate": candidate,
        "files": {f.name: digest(f.read_bytes()) for f in review.iterdir()},
    }
    if statement is not None:
        record["statement"] = statement.model_dump(mode="json")
    write(review / "request.json", record)
    emit({"directory": str(review), "request_sha256": digest((review / "request.json").read_bytes())})


def consume(directory):
    p = Path(directory)
    record, verdict = verdict_file(p, os.environ["REVIEW_REQUEST_SHA"])
    require(record["run_id"] == os.environ["REVIEW_RUN_ID"] and record["phase"] == os.environ["REVIEW_PHASE"] and record["binding"] == binding(), "Review belongs to a different assigned obligation")
    if record["phase"] == "statement":
        require(not plan_check(record["binding"]), "The statement assignment changed after its source-fidelity review")
    if record["binding"]["role"] == "task" and plan_check(record["binding"]):
        require(record["binding"]["domain"] not in MATHEMATICAL_DOMAINS, "Mathematical task assignment changed; proof execution cannot return to planning")
        emit({"verdict": "plan_defect", "findings": ["Governing plan or task state changed since review"]})
        return
    if digest((run_path(record["run_id"]) / "request.md").read_bytes()) != record["files"]["request.md"]:
        emit({"verdict": "repair", "findings": ["Original authority was updated; obtain affected review"]})
        return
    try:
        require_current(record["candidate"])
    except SystemExit as exc:
        emit({"verdict": "repair_result" if record["phase"] == "delivery" and record["binding"]["domain"] not in MATHEMATICAL_DOMAINS else "repair", "findings": [str(exc)]})
        return
    emit(verdict)


def remote_result(record, verdict):
    ref = verdict["publication"]["ref"]
    remote = git("ls-remote", "--exit-code", "origin", ref).decode().split()[0]
    git("fetch", "--no-tags", "origin", ref)
    commit(remote)
    for revision in record["candidate"]["commits"]:
        require(subprocess.run(["git", "merge-base", "--is-ancestor", revision, remote]).returncode == 0, "Reviewed commit is not published at required owner")
    for path, expected in record["candidate"]["paths"].items():
        require(entry(remote, path) == expected, "Published reviewed path changed: " + path)
    return remote


def published(directory):
    record, verdict = verdict_file(Path(directory), os.environ["REVIEW_REQUEST_SHA"])
    require(verdict["verdict"] == "accepted" and record["run_id"] == os.environ["REVIEW_RUN_ID"] and record["binding"] == binding(), "No independently accepted result for this native assignment")
    if digest((run_path(record["run_id"]) / "request.md").read_bytes()) != record["files"]["request.md"]:
        emit({"verified": False, "repair_result": True, "reason": "Original authority changed after review"})
        return
    if record["binding"]["role"] == "task" and plan_check(record["binding"]):
        emit({"verified": False, "plan_defect": True, "reason": "Plan changed after review"})
        return
    try:
        require_current(record["candidate"])
    except SystemExit as exc:
        emit({"verified": False, "repair_result": True, "reason": str(exc)})
        return
    try:
        remote = remote_result(record, verdict)
    except (subprocess.CalledProcessError, SystemExit) as exc:
        emit({"verified": False, "reason": str(exc)})
        return
    emit({"verified": True, "remote_revision": remote, "repair_result": False, "plan_defect": False})


def complete(directory):
    record, verdict = verdict_file(Path(directory), os.environ["REVIEW_REQUEST_SHA"])
    require(verdict["verdict"] == "accepted" and record["binding"]["role"] == "task" and record["run_id"] == os.environ["REVIEW_RUN_ID"] and record["binding"] == binding(), "No accepted result for this assigned task")
    require(digest((run_path(record["run_id"]) / "request.md").read_bytes()) == record["files"]["request.md"], "Authority changed after review")
    b = record["binding"]
    if verdict["publication"]["kind"] == "independent":
        delivery, disposition = verdict_file(Path(os.environ["REVIEW_DELIVERY_DIR"]), os.environ["REVIEW_DELIVERY_SHA"])
        require(disposition["verdict"] == "accepted" and delivery["phase"] == "delivery" and delivery["run_id"] == record["run_id"] and delivery["binding"] == b and delivery["candidate"] == record["candidate"], "Required external delivery is not independently accepted")
        require(delivery["files"]["accepted-result.json"] == digest((Path(directory) / "request.json").read_bytes()), "External delivery reviewed a different result")
        require(delivery["files"]["request.md"] == record["files"]["request.md"], "External delivery reviewed different authority")
    emit(check_completion(record["run_id"], b, record["candidate"], verdict["publication"]))


def check_completion(run_id, b, candidate, publication):
    path = b["feature"] + "/tasks.md"
    completion = commit((run_path(run_id) / "completion.txt").read_text().strip())
    require(git("diff", "--name-only", completion + "^", completion, "--").decode().splitlines() == [path], "Completion commit must change only the owning task checklist")
    before = blob(completion + "^", path)
    ids = set(b["tasks"])
    require(all(task_states(before).get(t) is False for t in ids), "Completion did not start with assigned open tasks")
    after = blob(completion, path)
    after_states = task_states(after)
    require(normalize_tasks(before) == normalize_tasks(after) and all(after_states.get(t) is True for t in ids) and all(after_states.get(t) == checked for t, checked in task_states(before).items() if t not in ids), "Completion changed more than the assigned checkboxes")
    remote = remote_result({"candidate": candidate}, {"publication": publication})
    require(subprocess.run(["git", "merge-base", "--is-ancestor", completion, remote]).returncode == 0, "Task completion is not published")
    require(not plan_check(b, remote, completed=True), "Published task authority or completion is incorrect")
    return {"verified": True, "remote_revision": remote, "completion": completion}


def complete_mathematical(run_id):
    p = private_run(run_id)
    b = binding()
    proof, checked, prior = mathematical_result(run_id, final=True)
    original = (p / "original-request.md").read_bytes()
    require(digest(original) == os.environ["REVIEW_ORIGINAL_SHA"] and (p / "request.md").read_bytes().startswith(original),
            "Original mathematical assignment changed")
    candidate, _ = scoped_candidate(p)
    feature = b["feature"] + "/"
    require(not any(path.startswith(feature) or path in {".specify/memory/constitution.md", "AGENTS.md"} for path in candidate["paths"]),
            "Mathematical task candidate modified its governing planning artifacts")
    if proof.publication.kind == "independent":
        state = load(p / "state.json")
        pointer = state["step_results"]["prepare-mathematical-delivery-review"]["output"]["data"]
        delivery, verdict = verdict_file(Path(pointer["directory"]), pointer["request_sha256"])
        require(verdict["verdict"] == "accepted" and delivery["phase"] == "delivery" and delivery["run_id"] == run_id
                and delivery["binding"] == b and delivery["candidate"] == candidate,
                "Required mathematical delivery is not independently accepted")
        for delivered_name, actual in {
            "native-proof.ndjson": p / "solution.ndjson",
            "native-proof-check.json": p / "published-proof-check.json",
            "native-proof-check.log": p / "published-proof-check.log",
            "accepted-statement.json": prior / "request.json",
            "accepted-statement-receipt.json": prior / "receipt.json",
            "request.md": p / "request.md",
        }.items():
            require(delivery["files"][delivered_name] == digest(actual.read_bytes()),
                    "Required delivery reviewed different mathematical evidence: " + delivered_name)
    emit(check_completion(run_id, b, candidate, proof.publication.model_dump(mode="json")))


def provider_get(project, path, destination):
    run("openmath-status", "files", "get", project, repo_path(path), "--output", str(destination))


def check_remote_occurrence(pointer, record, sha, destination):
    remote = pointer["directory"]
    provider_get(pointer["project"], str(PurePosixPath(remote).parent.parent / "state.json"), destination / "state.json")
    state = load(destination / "state.json")
    phase = record["phase"]
    inputs, b = state["inputs"], record["binding"]
    native_phase = "mathematical-delivery" if phase == "delivery" and b["domain"] in MATHEMATICAL_DOMAINS else phase
    require(inputs["plan_authority"] == b["authority"], "Review authority changed")
    allocation = verified_payload(json.loads(base64.urlsafe_b64decode(inputs["allocation"])))
    require(allocation == {"kind": "allocation", "binding": b}, "Review is not for the allocated task")
    require(state["run_id"] == record["run_id"] and state["workflow_id"] == record["workflow_id"] and inputs["work_unit"] == b["work_unit"] and inputs["feature_directory"] == b["feature"] and inputs["domain"] == b["domain"], "Wrong native review run")
    if "tasks" in b:
        require(inputs["task_ids"].split(",") == b["tasks"] and inputs["plan_revision"] == b["plan_revision"] and inputs["plan_authority"] == b["authority"], "Review task authority changed")
    require(state["status"] in {"paused", "failed"} and any(label in state.get("current_step_id", "") for label in (f"await-{native_phase}-review", f"review-{native_phase}")), "Worker is not awaiting this independent review")
    prepared = state["step_results"][f"prepare-{native_phase}-review"]["output"]["data"]
    require(prepared["directory"] == record["directory"] and prepared["request_sha256"] == sha, "Not the current native review occurrence")


def collect(project, remote, destination):
    repo_path(remote)
    require(re.search(r"(?:^|/)\.specify/workflows/runs/[a-f0-9-]+/reviews/[a-f0-9]{32}$", remote), "Not a native review directory")
    p = Path(destination)
    p.mkdir(parents=True, exist_ok=True)
    provider_get(project, remote + "/request.json", p / "request.json")
    record = load(p / "request.json")
    sha = digest((p / "request.json").read_bytes())
    pointer = {"project": project, "directory": remote}
    require(remote.endswith(record["directory"]), "Review directory identity differs")
    check_remote_occurrence(pointer, record, sha, p)
    expected = {"request.md", "original-request.md", "work.md", "workflow.yml", "candidate.patch"}
    if record["phase"] == "delivery":
        if record["binding"]["domain"] in MATHEMATICAL_DOMAINS:
            expected.update({"native-proof.ndjson", "native-proof-check.json", "native-proof-check.log", "accepted-statement.json", "accepted-statement-receipt.json"})
        else:
            expected.update({"accepted-result.json", "accepted-result-receipt.json"})
    if record["phase"] == "statement":
        from lean_statement import StatementArtifacts

        expected.update(statement_files(StatementArtifacts.model_validate_json(encode(record["statement"]))))
    require(set(record["files"]) == expected, "Unexpected review inputs")
    for name in expected:
        provider_get(project, remote + "/" + name, p / name)
    review_files(p, record)
    import yaml
    revision = record["workflow_revision"]
    require(SHA.fullmatch(revision), "Invalid workflow source revision")
    shared = str(Path.home() / "ai")
    run("git", "-C", shared, "merge-base", "--is-ancestor", revision, "HEAD")
    canonical = run("git", "-C", shared, "show", f"{revision}:spec-kit/workflows/{record['workflow_id']}.yml")
    require(yaml.safe_load(canonical) == yaml.safe_load((p / "workflow.yml").read_bytes()), "Native definition differs from canonical workflow")
    write(p / "pointer.json", pointer)
    emit({"directory": str(p), "request_sha256": sha})


def issue(directory):
    p = Path(directory)
    record = load(p / "request.json")
    sha = digest((p / "request.json").read_bytes())
    pointer = load(p / "pointer.json")
    review_files(p, record)
    reviewer = load(p / "reviewer.json")
    require(reviewer.get("reviewer") and reviewer.get("author") and reviewer["reviewer"] != reviewer["author"] and reviewer.get("returned_report") and reviewer.get("model"), "Actual distinct reviewer, author and returned report locators required")
    verdict = load(p / "verdict.json")
    validate_verdict(verdict, record["phase"], record["binding"]["domain"])
    report = (p / "review.md").read_text()
    require(report.strip(), "Missing actual independent report")
    with tempfile.TemporaryDirectory(prefix="native-review-check-") as temp:
        current = Path(temp)
        provider_get(pointer["project"], pointer["directory"] + "/request.json", current / "request.json")
        require((current / "request.json").read_bytes() == (p / "request.json").read_bytes(), "Worker review request changed")
        check_remote_occurrence(pointer, record, sha, current)
    payload = encode({**verdict, "request_sha256": sha, "reviewer": reviewer, "report": report})
    receipt = p / "receipt.json"
    if receipt.exists():
        require(load(receipt)["payload"] == payload.decode(), "A different verdict already owns this occurrence")
    else:
        signature = run("ssh-keygen", "-Y", "sign", "-f", str(KEY), "-n", NAMESPACE, input=payload).decode()
        write(receipt, {"payload": payload.decode(), "signature": signature})
    remote = pointer["directory"] + "/receipt.json"
    result = subprocess.run(["openmath-status", "files", "put", pointer["project"], str(receipt), remote], capture_output=True)
    if result.returncode:
        provider_get(pointer["project"], remote, p / "delivered-receipt.json")
        require((p / "delivered-receipt.json").read_bytes() == receipt.read_bytes(), "Different or missing receipt at worker")
    provider_get(pointer["project"], remote, p / "delivered-receipt.json")
    require((p / "delivered-receipt.json").read_bytes() == receipt.read_bytes(), "Receipt readback differs")
    emit({"issued": True, "verdict": verdict["verdict"], "request_sha256": sha})


def main():
    action, *args = sys.argv[1:]
    actions = {
        "authorize": authorize, "capture": capture, "freeze": freeze, "check-plan": check_plan,
        "prepare": prepare, "consume": consume, "published": published,
        "complete": complete, "collect": collect, "issue": issue,
        "complete-mathematical": complete_mathematical,
    }
    require(action in actions, "Unknown native review operation")
    actions[action](*args)


if __name__ == "__main__":
    main()
