#!/usr/bin/env python3
from __future__ import annotations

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

NAMESPACE = "speckit-research-review"
SIGNER = "speckit-research-review"
KEY = Path.home() / ".local/state/speckit-review/authority"
SIGNERS = Path(__file__).with_name("research-review.allowed-signers")
PHASES = {"approach", "result", "delivery"}


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def run(*args, input=None, env=None, cwd=None):
    return subprocess.check_output(args, input=input, env=env, cwd=cwd)


def git(*args, env=None):
    return run("git", *args, env=env)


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


def run_path(run_id):
    require(re.fullmatch(r"[a-fA-F0-9-]+", run_id), "Invalid native run ID")
    return Path(".specify/workflows/runs") / run_id


def repo_path(value):
    path = PurePosixPath(value)
    require(value and not path.is_absolute() and ".." not in path.parts and path.as_posix() == value, "Invalid repository-relative path")
    return value


def snapshot():
    head = git("rev-parse", "HEAD").decode().strip()
    index = Path(git("rev-parse", "--git-path", "index").decode().strip())
    with tempfile.TemporaryDirectory(prefix="speckit-index-") as temp:
        target = Path(temp) / "index"
        env = {**os.environ, "GIT_INDEX_FILE": str(target)}
        if index.exists():
            shutil.copyfile(index, target)
        else:
            git("read-tree", head, env=env)
        git("add", "-A", env=env)
        require(not git("ls-files", "--", ".specify/workflows/runs", env=env), "Private native run files must never enter the reviewed source tree")
        tree = git("write-tree", env=env).decode().strip()
    return {"head": head, "tree": tree}


def patch(old, new):
    return git("diff", "--binary", "--no-ext-diff", "--no-renames", old, new, "--")


def changes(old, new):
    return set(git("diff", "--name-only", "--no-renames", "-z", old, new, "--").decode().rstrip("\x00").split("\x00")) - {""}


def entry(tree, path):
    return git("ls-tree", tree, "--", path)


def blob(tree, path):
    return git("show", f"{tree}:{path}")


def private_run(run_id):
    directory = run_path(run_id)
    require(directory.is_dir(), "Native run directory does not exist")
    require(not git("ls-files", "--", str(directory.parent)), "Private native run files must never be tracked")
    if subprocess.run(["git", "check-ignore", "-q", directory.parent.as_posix() + "/"]).returncode:
        exclude = Path(git("rev-parse", "--git-path", "info/exclude").decode().strip())
        with exclude.open("a") as stream:
            stream.write("\n/" + directory.parent.as_posix() + "/\n")
    return directory


def baseline(run_id):
    require(shutil.which("ssh-keygen"), "OpenSSH ssh-keygen is required for native review receipt verification")
    directory = private_run(run_id)
    record = snapshot()
    record["run_id"] = run_id
    record["work_unit"] = os.environ["REVIEW_WORK_UNIT"]
    record["workflow_id"] = os.environ["REVIEW_WORKFLOW"]
    predecessor = os.environ.get("REVIEW_PREDECESSOR", "")
    if predecessor:
        previous = run_path(predecessor)
        require(previous.is_dir(), "Predecessor native evidence is missing")
        record["predecessor"] = predecessor
        old_request = previous / "request.md"
        if old_request.is_file():
            (directory / "request.md").write_bytes(old_request.read_bytes())
            record["predecessor_request_sha256"] = digest(old_request.read_bytes())
    record["workflow_revision"] = git("-C", str(Path(__file__).resolve().parents[2]), "rev-parse", "HEAD").decode().strip()
    write(directory / "review-baseline.json", record)
    (directory / "baseline.patch").write_bytes(patch(record["head"], record["tree"]))
    emit(record)


def freeze(run_id):
    directory = private_run(run_id)
    original = load(directory / "review-baseline.json")
    require(original["tree"] == os.environ["REVIEW_BASE_TREE"] and original["head"] == os.environ["REVIEW_BASE_HEAD"], "Initial source baseline changed")
    require(snapshot() == {"head": original["head"], "tree": original["tree"]}, "Intake changed product source before approval")
    request = (directory / "request.md").read_bytes()
    require(request.strip(), "Missing original request and acceptance")
    if original.get("predecessor_request_sha256"):
        predecessor_request = (run_path(original["predecessor"]) / "request.md").read_bytes()
        require(digest(predecessor_request) == original["predecessor_request_sha256"] and request.startswith(predecessor_request), "Preserve the original predecessor request verbatim")
    (directory / "original-request.md").write_bytes(request)
    emit({"sha256": digest(request), "size": len(request)})


def request_bytes(directory):
    request = (directory / "request.md").read_bytes()
    original = (directory / "original-request.md").read_bytes()
    require(original.strip() and request.startswith(original), "Original acceptance was rewritten; only owner-authorized additions are permitted")
    require(digest(original) == os.environ["REVIEW_ORIGINAL_SHA"], "Frozen original request changed")
    return request


def verify_files(directory, record):
    for name, expected in record["files"].items():
        require(PurePosixPath(name).name == name, "Invalid review evidence path")
        require(digest((directory / name).read_bytes()) == expected, f"Review evidence changed: {name}")


def verdict_file(directory, signer_text=None, expected_digest=None):
    record_bytes = (directory / "request.json").read_bytes()
    if expected_digest is not None:
        require(digest(record_bytes) == expected_digest, "Receipt does not belong to the current native review occurrence")
    record = json.loads(record_bytes)
    verify_files(directory, record)
    receipt = load(directory / "receipt.json")
    payload = receipt["payload"].encode()
    with tempfile.TemporaryDirectory(prefix="speckit-verify-") as temp:
        signature = Path(temp) / "signature"
        signature.write_text(receipt["signature"])
        signers = Path(temp) / "allowed-signers"
        signers.write_text(signer_text if signer_text is not None else os.environ.get("REVIEW_SIGNERS", SIGNERS.read_text()))
        run("ssh-keygen", "-Y", "verify", "-f", str(signers), "-I", SIGNER, "-n", NAMESPACE, "-s", str(signature), input=payload)
    verdict = json.loads(payload)
    require(verdict["request_sha256"] == digest(record_bytes), "Receipt belongs to different review evidence")
    require(all(verdict[k] == record[k] for k in ("run_id", "work_unit", "workflow_id", "phase")), "Receipt belongs to another native obligation")
    require(digest(verdict["report"].encode()) == verdict["report_sha256"], "Independent report does not match receipt")
    validate_verdict(verdict, record["phase"])
    return record, verdict


def validate_verdict(verdict, phase):
    allowed = {"accepted", "repair"} if phase != "result" else {"accepted", "repair", "reconsider"}
    require(verdict["verdict"] in allowed, "Invalid independent verdict")
    require(isinstance(verdict["findings"], list) and isinstance(verdict["evidence"], list) and verdict["evidence"], "Independent review has no evidence")
    require(all(isinstance(x, str) and x.strip() for x in verdict["findings"] + verdict["evidence"]), "Empty review finding or evidence")
    require((verdict["verdict"] == "accepted") == (not verdict["findings"]), "Verdict disagrees with findings")
    if phase == "approach" and verdict["verdict"] == "accepted":
        fixed = verdict["fixed_paths"]
        require(isinstance(fixed, dict), "Reviewer must identify owner-fixed source paths")
        for path, mode in fixed.items():
            repo_path(path)
            require(mode in {"exact", "task-boxes"}, "Invalid fixed-source mode")
    if phase == "result" and verdict["verdict"] == "accepted":
        publication = verdict["publication"]
        require(publication["kind"] in {"git", "independent"}, "Invalid delivery requirement")
        if publication["kind"] == "git":
            require(re.fullmatch(r"refs/heads/[A-Za-z0-9._/-]+", publication["ref"]), "Invalid reviewed publication ref")
            run("git", "check-ref-format", publication["ref"])


def fixed_inputs(record, verdict, current_tree):
    for path, mode in verdict["fixed_paths"].items():
        baseline_tree = record["baseline"]["tree"]
        require(entry(baseline_tree, path), f"Fixed source missing from original baseline: {path}")
        if mode == "exact":
            require(entry(baseline_tree, path) == entry(current_tree, path), f"Owner-fixed source changed: {path}")
        else:
            pattern = rb"(?m)^(\s*[-*+]\s+\[)[ xX](\])"
            normalize = lambda text: re.sub(pattern, rb"\1 \2", text)
            require(normalize(blob(baseline_tree, path)) == normalize(blob(current_tree, path)), f"Owner-fixed task text changed: {path}")


def preserved_dirty(original, candidate):
    dirty = changes(original["head"], original["tree"])
    require(changes(candidate["head"], candidate["tree"]) == dirty, "Commit the actual attributable candidate locally before review; preserve pre-existing dirty paths")
    for path in dirty:
        require(entry(original["tree"], path) == entry(candidate["tree"], path) and entry(original["head"], path) == entry(candidate["head"], path), f"Pre-existing dirty source changed: {path}")


def prepare(run_id, phase):
    require(phase in PHASES, "Invalid review phase")
    directory = private_run(run_id)
    original = load(directory / "review-baseline.json")
    require(original["tree"] == os.environ["REVIEW_BASE_TREE"] and original["head"] == os.environ["REVIEW_BASE_HEAD"], "Initial source baseline changed")
    require(original["run_id"] == run_id and original["work_unit"] == os.environ["REVIEW_WORK_UNIT"] and original["workflow_id"] == os.environ["REVIEW_WORKFLOW"] and original["workflow_revision"] == os.environ["REVIEW_WORKFLOW_REVISION"], "Initial work-unit authority changed")
    candidate = snapshot()
    request = request_bytes(directory)
    if phase == "approach":
        require(candidate["tree"] == os.environ["REVIEW_PHASE_TREE"], "Source changed during unapproved approach selection")
    else:
        preserved_dirty(original, candidate)
        approach = Path(os.environ["REVIEW_APPROACH"])
        approved_record, approved = verdict_file(approach, expected_digest=os.environ["REVIEW_APPROACH_SHA"])
        require(approved["verdict"] == "accepted", "No accepted approach")
        require(digest(request) == approved_record["files"]["request.md"], "Owner request changed; return to approach review")
        fixed_inputs(approved_record, approved, candidate["tree"])
        if phase == "delivery":
            result_record, result = verdict_file(Path(os.environ["REVIEW_RESULT"]), expected_digest=os.environ["REVIEW_RESULT_SHA"])
            require(result["verdict"] == "accepted" and candidate["tree"] == result_record["candidate"]["tree"], "Delivered source is not the independently reviewed result")
    review = directory / "reviews" / uuid.uuid4().hex
    review.mkdir(parents=True)
    for name in ("request.md", "work.md", "workflow.yml", "original-request.md"):
        shutil.copyfile(directory / name, review / name)
    (review / "baseline.patch").write_bytes(patch(original["head"], original["tree"]))
    (review / "candidate.patch").write_bytes(patch(original["tree"], candidate["tree"]))
    if phase != "approach":
        for name in ("request.json", "receipt.json", "work.md"):
            shutil.copyfile(approach / name, review / ("approved-approach-" + name))
    if phase == "delivery":
        result_dir = Path(os.environ["REVIEW_RESULT"])
        for name in ("request.json", "receipt.json", "work.md"):
            shutil.copyfile(result_dir / name, review / ("approved-result-" + name))
    record = {**{k: original[k] for k in ("run_id", "work_unit", "workflow_id")}, "phase": phase, "directory": str(review), "baseline": original, "candidate": candidate, "files": {p.name: digest(p.read_bytes()) for p in review.iterdir()}}
    write(review / "request.json", record)
    emit({"directory": str(review), "request_sha256": digest((review / "request.json").read_bytes())})


def consume(directory):
    record, verdict = verdict_file(directory, os.environ.get("REVIEW_SIGNERS"))
    require(record["run_id"] == os.environ["REVIEW_RUN_ID"] and record["phase"] == os.environ["REVIEW_PHASE"], "Wrong review occurrence")
    require(digest((directory / "request.json").read_bytes()) == os.environ["REVIEW_REQUEST_SHA"], "Review request changed after native preparation")
    require(snapshot()["tree"] == record["candidate"]["tree"], "Candidate changed after review was requested")
    require(digest(request_bytes(run_path(record["run_id"]))) == record["files"]["request.md"], "Request changed after review was requested")
    if record["phase"] == "approach" and verdict["verdict"] == "accepted":
        fixed_inputs(record, verdict, record["candidate"]["tree"])
    emit({"verdict": verdict["verdict"], "directory": str(directory), "findings": verdict["findings"], "evidence": verdict["evidence"], "publication": verdict.get("publication")})


def guard(directory, phase):
    record, verdict = verdict_file(directory, os.environ.get("REVIEW_SIGNERS"), os.environ["REVIEW_REQUEST_SHA"])
    require(record["phase"] == phase and verdict["verdict"] == "accepted", "No independent acceptance for this action")
    require(record["run_id"] == os.environ["REVIEW_RUN_ID"], "Wrong native work unit")
    current = snapshot()
    require(digest(request_bytes(run_path(record["run_id"]))) == record["files"]["request.md"], "Request changed after independent approval")
    if phase == "approach":
        fixed_inputs(record, verdict, current["tree"])
    else:
        require(current["tree"] == record["candidate"]["tree"], "Source changed after result approval")
    emit({"approved": True})


def published(directory):
    record, verdict = verdict_file(directory, os.environ.get("REVIEW_SIGNERS"), os.environ["REVIEW_REQUEST_SHA"])
    require(record["phase"] == "result" and verdict["verdict"] == "accepted", "No accepted result")
    require(snapshot()["tree"] == record["candidate"]["tree"], "Delivery changed the independently reviewed artifact")
    publication = verdict["publication"]
    require(publication["kind"] == "git", "Independent delivery evidence is required")
    ref = publication["ref"]
    sha = record["candidate"]["head"]
    fetched = subprocess.run(["git", "fetch", "--no-tags", "origin", ref], capture_output=True, text=True)
    if fetched.returncode:
        emit({"verified": False, "reason": fetched.stderr.strip(), "ref": ref})
        return
    remote_commit = git("rev-parse", "FETCH_HEAD").decode().strip()
    if subprocess.run(["git", "merge-base", "--is-ancestor", sha, remote_commit]).returncode:
        emit({"verified": False, "reason": "Reviewed commit is not published on the required ref", "ref": ref, "remote_commit": remote_commit})
        return
    differing = sorted(path for path in changes(record["baseline"]["head"], sha) if entry(sha, path) != entry(remote_commit, path))
    if differing:
        emit({"verified": False, "reason": "Published source differs from the reviewed result", "paths": differing, "ref": ref, "remote_commit": remote_commit})
        return
    emit({"verified": True, "ref": ref, "reviewed_commit": sha, "remote_commit": remote_commit})


def provider_get(project, path, destination):
    run("openmath-status", "files", "get", project, repo_path(path), "--output", str(destination))


def collect(pointer_file, output):
    pointer = load(pointer_file)
    if pointer is None:
        emit({"required": False})
        return
    require(set(pointer) == {"project", "directory", "model"}, "Review pointer must identify project, exact review directory, and reviewer model")
    project, remote = pointer["project"], repo_path(pointer["directory"])
    require(re.fullmatch(r"[A-Za-z0-9._/-]+", project) and not project.startswith("-"), "Invalid project selector")
    require(re.fullmatch(r"openmathos/[A-Za-z0-9._/-]+#max", pointer["model"]), "Review requires a selected OpenMath max-effort model")
    require(re.search(r"(?:^|/)\.specify/workflows/runs/[a-fA-F0-9-]+/reviews/[a-f0-9]{32}$", remote), "Not a native review request")
    destination = output / "worker-review"
    destination.mkdir(exist_ok=True)
    provider_get(project, remote + "/request.json", destination / "request.json")
    record = load(destination / "request.json")
    require(remote.endswith(record["directory"]) and record["phase"] in PHASES, "Review directory does not match worker record")
    require(record["directory"] == str(run_path(record["run_id"]) / "reviews" / PurePosixPath(remote).name), "Wrong work-unit request")
    state_path = str(PurePosixPath(remote).parent.parent / "state.json")
    provider_get(project, state_path, destination / "state.json")
    state = load(destination / "state.json")
    require(state["run_id"] == record["run_id"] and state["workflow_id"] == record["workflow_id"] and state["inputs"]["work_unit"] == record["work_unit"], "Native run identity differs from review request")
    phase = record["phase"]
    require(state["status"] in {"paused", "failed"} and any(name in (state.get("current_step_id") or "") for name in (f"await-{phase}-review", f"review-{phase}")), "Worker is not paused at the corresponding review")
    prepared = state["step_results"][f"prepare-{phase}-review"]["output"]["data"]
    require(prepared["directory"] == record["directory"] and prepared["request_sha256"] == digest((destination / "request.json").read_bytes()), "Review is not the current native preparation")
    expected = {"request.md", "work.md", "workflow.yml", "original-request.md", "baseline.patch", "candidate.patch"}
    if phase != "approach":
        expected.update("approved-approach-" + name for name in ("request.json", "receipt.json", "work.md"))
    if phase == "delivery":
        expected.update("approved-result-" + name for name in ("request.json", "receipt.json", "work.md"))
    require(set(record["files"]) == expected, "Missing raw review inputs")
    for name in record["files"]:
        provider_get(project, remote + "/" + name, destination / name)
    verify_files(destination, record)
    import yaml
    shared = Path(__file__).resolve().parents[2]
    workflow_id = record["workflow_id"]
    require(workflow_id in {"mathematical-research", "lean-formalization", "mathematical-computation", "qual-corpus", "lattice-records", "research-contract", "research-infrastructure"}, "Not an approved domain workflow")
    revision = record["baseline"]["workflow_revision"]
    require(re.fullmatch(r"[0-9a-f]{40}", revision), "Invalid workflow source revision")
    git("-C", str(shared), "merge-base", "--is-ancestor", revision, "HEAD")
    canonical = git("-C", str(shared), "show", f"{revision}:spec-kit/workflows/{workflow_id}.yml")
    require(yaml.safe_load(canonical) == yaml.safe_load((destination / "workflow.yml").read_bytes()), "Worker native definition differs from its canonical shared workflow revision")
    write(destination / "pointer.json", pointer)
    emit({"required": True, "directory": str(destination), "request_sha256": digest((destination / "request.json").read_bytes())})


def issue(directory):
    record = load(directory / "request.json")
    require(digest((directory / "request.json").read_bytes()) == os.environ["REVIEW_REQUEST_SHA"], "Collected native review request changed")
    verify_files(directory, record)
    pointer = load(directory / "pointer.json")
    remote_dir = pointer["directory"]
    with tempfile.TemporaryDirectory(prefix="speckit-recheck-") as temp:
        current = Path(temp)
        provider_get(pointer["project"], remote_dir + "/request.json", current / "request.json")
        require((current / "request.json").read_bytes() == (directory / "request.json").read_bytes(), "Worker review request changed")
        provider_get(pointer["project"], str(PurePosixPath(remote_dir).parent.parent / "state.json"), current / "state.json")
        state = load(current / "state.json")
        phase = record["phase"]
        require(state["run_id"] == record["run_id"] and state["status"] in {"paused", "failed"} and any(name in (state.get("current_step_id") or "") for name in (f"await-{phase}-review", f"review-{phase}")), "Worker is no longer at this native review")
        prepared = state["step_results"][f"prepare-{phase}-review"]["output"]["data"]
        require(prepared["request_sha256"] == os.environ["REVIEW_REQUEST_SHA"] and prepared["directory"] == record["directory"], "Worker moved to another review occurrence")
    result = load(directory / "verdict.json")
    validate_verdict(result, record["phase"])
    require((directory / "review.md").read_text().strip(), "Independent review report absent")
    report = (directory / "review.md").read_text()
    payload = encode({**result, **{k: record[k] for k in ("run_id", "work_unit", "workflow_id", "phase")}, "request_sha256": digest((directory / "request.json").read_bytes()), "model": pointer["model"], "report": report, "report_sha256": digest(report.encode())})
    receipt = directory / "receipt.json"
    if receipt.exists():
        _, old = verdict_file(directory)
        require(encode(old) == payload, "Existing receipt belongs to a different review")
    else:
        signature = run("ssh-keygen", "-Y", "sign", "-f", str(KEY), "-n", NAMESPACE, input=payload).decode()
        write(receipt, {"payload": payload.decode(), "signature": signature})
    remote = pointer["directory"] + "/receipt.json"
    result = subprocess.run(["openmath-status", "files", "put", pointer["project"], str(receipt), remote], capture_output=True)
    if result.returncode:
        provider_get(pointer["project"], remote, directory / "delivered-receipt.json")
        require((directory / "delivered-receipt.json").read_bytes() == receipt.read_bytes(), "A different receipt exists at the worker; do not overwrite it")
    provider_get(pointer["project"], remote, directory / "delivered-receipt.json")
    require((directory / "delivered-receipt.json").read_bytes() == receipt.read_bytes(), "Worker receipt readback differs")
    emit({"issued": True, "directory": pointer["directory"], "verdict": json.loads(payload)["verdict"], "request_sha256": digest((directory / "request.json").read_bytes())})


def main():
    action, *args = sys.argv[1:]
    if action == "baseline":
        baseline(args[0])
    elif action == "freeze":
        freeze(args[0])
    elif action == "snapshot":
        emit(snapshot())
    elif action == "prepare":
        prepare(args[0], args[1])
    elif action == "consume":
        consume(Path(args[0]))
    elif action == "guard":
        guard(Path(args[0]), args[1])
    elif action == "published":
        published(Path(args[0]))
    elif action == "collect":
        collect(Path(args[0]), Path(args[1]))
    elif action == "issue":
        issue(Path(args[0]))
    else:
        raise SystemExit("Unknown native review operation")


if __name__ == "__main__":
    main()
