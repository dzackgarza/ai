from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import quote


class Rejected(Exception):
    pass


def require(condition: bool, message: str) -> None:
    if not condition:
        raise Rejected(message)


def read(path: Path) -> dict:
    return json.loads(path.read_text())


def github(*args: str):
    result = subprocess.run(["gh", *args], capture_output=True, text=True, check=True, timeout=20)
    return json.loads(result.stdout)


def locator(url: str, kind: str) -> tuple[str, int]:
    match = re.fullmatch(rf"https://github\.com/([\w.-]+/[\w.-]+)/{kind}/([1-9][0-9]*)", url)
    if match is None:
        raise Rejected(f"Expected a canonical GitHub {kind} URL: {url}")
    return match[1], int(match[2])


def issue_view(url: str, fields: str = "url,state") -> dict:
    repo, number = locator(url, "issues")
    return github("issue", "view", str(number), "-R", repo, "--json", fields)


def pr_view(url: str) -> dict:
    repo, number = locator(url, "pull")
    return github("pr", "view", str(number), "-R", repo, "--json",
                  "url,state,isDraft,headRefOid,headRefName,headRepository,baseRefName,changedFiles,closingIssuesReferences,body")


def writable(repo: str) -> None:
    result = github("repo", "view", repo, "--json", "viewerPermission,isArchived")
    require(not result["isArchived"] and result["viewerPermission"] in {"ADMIN", "MAINTAIN", "WRITE"},
            f"Repository {repo} is archived or not writable")


def linked(pr: dict, issue: str) -> bool:
    return any(ref["url"].lower() == issue.lower() for ref in pr["closingIssuesReferences"])


def ownership(assignment: dict) -> None:
    mode, issue = assignment["mode"], assignment["issue"]
    if mode == "fresh":
        require(assignment["existing_pr"] is None, "Fresh work must not take an existing PR")
        return
    state = read(Path.home() / ".local/state/hourly-pr-review/state.json")
    repo, number = locator(issue, "issues")
    entries = [(key, item) for key, item in state.items() if isinstance(item, dict)]
    if mode == "transfer":
        blocked = assignment["blocked_pr"]
        locator(blocked, "pull")
        require(any(item.get("owner") == "implementation" and item.get("repair_issue") == issue
                    and item.get("blocked_pr") == blocked for _, item in entries),
                "No explicit implementation transfer for this issue and blocked PR")
    else:
        require(any(item.get("owner") == "implementation" and
                    (item.get("issue") == issue or (item.get("issue") == number and key.startswith(repo + "#"))
                     or (key == f"{repo}#{number}" and item.get("issue") is None))
                    and (assignment["existing_pr"] is None or item.get("pr_url") == assignment["existing_pr"]
                         or item.get("pr") == locator(assignment["existing_pr"], "pull")[1])
                    for key, item in entries), "No implementation ownership for the existing work")


def bind(directory: Path) -> dict:
    assignment = read(directory / "assignment.json")
    issue, mode, base = (assignment[key] for key in ("issue", "mode", "base"))
    repo, _ = locator(issue, "issues")
    require(mode in {"fresh", "owned", "transfer"}, "Unknown assignment mode")
    require(isinstance(base, str) and bool(base), "Required target branch is missing")
    deferred = directory / "deferred.json"
    require(not deferred.exists() or issue not in read(deferred)["issues"],
            "This issue was deferred in the current run; select another actionable issue")
    writable(repo)
    require(issue_view(issue)["state"] == "OPEN", "Issue is no longer open")
    ownership(assignment)
    existing = assignment["existing_pr"]
    blocked = assignment.get("blocked_pr") if mode == "transfer" else None
    baselines = {}
    for url in dict.fromkeys(url for url in (existing, blocked) if url):
        writable(locator(url, "pull")[0])
        pr = pr_view(url)
        require(pr["state"] == "OPEN", f"PR is not open: {url}")
        baselines[url] = {"head": pr["headRefOid"], "draft": pr["isDraft"], "base": pr["baseRefName"]}
    if mode == "fresh":
        prs = github("pr", "list", "-R", repo, "--state", "open", "--limit", "100", "--json", "url,closingIssuesReferences")
        require(not any(linked(pr, issue) for pr in prs), "An open PR already closes this issue")
    bound = {"issue": issue, "mode": mode, "base": base, "existing_pr": existing,
             "blocked_pr": blocked, "baselines": baselines}
    (directory / "bound.json").write_text(json.dumps(bound, indent=2) + "\n")
    return {"ready": True, **bound}


def verify_pr(bound: dict, receipt: dict) -> dict:
    issue, pr_url, head = bound["issue"], receipt["pr"], receipt["head"]
    require(re.fullmatch(r"[0-9a-f]{40}", head) is not None, "Expected exact tested commit SHA")
    pr_repo, _ = locator(pr_url, "pull")
    pr = pr_view(pr_url)
    require(pr["state"] == "OPEN" and not pr["isDraft"], "Delivery must be an open non-draft PR")
    require(pr["headRefOid"] == head, "Remote PR head differs from the tested commit")
    require(pr["changedFiles"] > 0 and pr["baseRefName"] == bound["base"], "PR has no changes or wrong target branch")
    require(pr["headRepository"]["nameWithOwner"].lower() == pr_repo.lower(), "PR head is not in the owning repository")
    ref = github("api", f"repos/{pr_repo}/git/ref/heads/{quote(pr['headRefName'], safe='/')}")
    require(ref["object"]["sha"] == head, "Remote branch differs from the tested commit")
    baseline = bound["baselines"].get(pr_url)
    if baseline:
        require(head != baseline["head"] or (baseline["draft"] and not pr["isDraft"]),
                "Existing PR has neither a new tested head nor a draft-to-ready transition")
    if bound["mode"] == "transfer" and pr_url == bound["blocked_pr"]:
        require(baseline is not None and head != baseline["head"], "Transferred repair must advance the original PR")
        comments = issue_view(issue, "comments")["comments"]
        require(any(head in comment["body"] and pr_url in comment["body"] for comment in comments),
                "Repair issue does not link the new head and original PR")
    else:
        require(linked(pr, issue), "PR does not close the bound issue")
        if bound["mode"] == "transfer":
            require(bound["blocked_pr"] in pr["body"], "Separate repair PR does not link the blocked PR")
        else:
            require(pr_repo.lower() == locator(issue, "issues")[0].lower(), "PR belongs to a different repository")
    if bound["existing_pr"]:
        require(pr_url == bound["existing_pr"], "Delivery duplicates the bound existing PR")
    return {"pr": pr_url, "head": head, "issue": issue, "branch": pr["headRefName"]}


def verify(directory: Path) -> dict:
    bound, receipt = read(directory / "bound.json"), read(directory / "delivery.json")
    checkout = Path(receipt["checkout"])
    require(checkout.is_absolute() and checkout.is_dir(), "Retain the actual isolated checkout until verification")
    local_head = subprocess.check_output(["git", "-C", str(checkout), "rev-parse", "HEAD"], text=True, timeout=20).strip()
    require(local_head == receipt["head"], "Local checkout does not contain the tested commit")
    require(not subprocess.check_output(["git", "-C", str(checkout), "status", "--porcelain", "-uno"], text=True, timeout=20).strip(),
            "Tracked changes remain outside the published commit")
    require(isinstance(receipt["evidence"], str) and bool(receipt["evidence"].strip()), "Actual acceptance evidence locator is missing")
    runs = receipt["native_runs"]
    require(isinstance(runs, list), "Native run IDs must be a list")
    require(bool(runs) or bool(receipt.get("trivial_reason", "").strip()), "Owning native workflow completion or authorized trivial exception required")
    repo, number = locator(bound["issue"], "issues")
    identity = f"{repo}#{number}"
    for run_id in runs:
        require(re.fullmatch(r"[a-zA-Z0-9-]+", run_id) is not None, "Invalid native run ID")
        state = read(checkout / ".specify/workflows/runs" / run_id / "state.json")
        require(state["status"] == "completed", f"Owning native run {run_id} is not complete")
        kind = state["workflow_id"]
        require(kind in {"owner-sdd", "writing", "source-transfer", "mathematical-monograph", "research-task"}, "Not an implementation-owning native workflow")
        if kind != "research-task":
            require(state["inputs"]["work_unit"] in {identity, bound["issue"]}, "Native run owns a different issue")
    return {"verified": True, **verify_pr(bound, receipt)}


def defer(directory: Path) -> dict:
    issue = read(directory / "bound.json")["issue"]
    path = directory / "deferred.json"
    issues = read(path)["issues"] if path.exists() else []
    require(issue not in issues, "Issue already deferred in this run")
    path.write_text(json.dumps({"issues": [*issues, issue]}, indent=2) + "\n")
    return {"deferred": issue}


def main() -> None:
    operation, run_id = sys.argv[1:]
    directory = Path(".specify/workflows/runs") / run_id
    handlers = {"bind": bind, "verify": verify, "defer": defer}
    try:
        result = handlers[operation](directory)
    except (Rejected, OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        if operation == "defer":
            raise
        result = {"ready" if operation == "bind" else "verified": False,
                  "reason": str(exc)}
    print(json.dumps(result))


if __name__ == "__main__":
    main()
