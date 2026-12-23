"""Print the itree reading of task documents and of one issue tree, as JSON.

Argument: a JSON file with "sources" (name to task-document text), an optional "tree"
(the output of itree tree --json) and an optional "assignment" (a repository). Output:
"documents" (name to the parsed task records, or to the parse failure), "tree" (each issue
with its URL, state and itree classification) and "assignment" (the repository's slug, its
issue tree, the issues with a pending closing pull request and its first ready work unit).
"""

import json
import re
import sys
from pathlib import Path

from itree.cli import GithubApi, build_dag, get_repo_root
from itree.models import QualifiedTaskRef, TaskPrerequisite, TreeNode
from itree.readiness import ready_work_units
from itree.tasks import TaskWireFailure, parse_task_document
from itree.validate import is_grouping_issue

type Reading = dict[str, str | bool | list[dict[str, str | int | list | dict | None]]]
type Issue = dict[str, str | bool | None | list[Issue]]
type Assignment = dict[str, str | list[int] | dict | None]


def reference(ref: TaskPrerequisite) -> dict[str, str | None]:
    issue = ref.issue_ref.slug.lower() if isinstance(ref, QualifiedTaskRef) else None
    return {"task": ref.task_id, "issue": issue, "text": str(ref)}


def document(source: str) -> Reading:
    parsed = parse_task_document(source)
    if isinstance(parsed, TaskWireFailure):
        return {"failure": f"{parsed.task_id or ''} {parsed.reason}: {parsed.detail}"}
    return {
        "wrapped": parsed.wrapped,
        "tasks": [
            {**task.model_dump(mode="json"), "prerequisites": [reference(ref) for ref in task.prerequisites]}
            for task in parsed.tasks
        ],
    }


def issue(node: TreeNode) -> Issue:
    found = re.fullmatch(r"https://github\.com/([^/]+/[^/]+)/(?:issues|pull)/\d+", node.issue.html_url)
    return {
        "url": node.issue.html_url,
        "repository": found[1] if found else None,
        "live": node.issue.is_open,
        "pull": node.issue.is_pull_request,
        "grouping": is_grouping_issue(node.issue.title),
        "children": [issue(child) for child in node.children],
    }


def assignment(repository: str) -> Assignment:
    repo, root = get_repo_root(repository)
    dag = build_dag(repo)
    tree = dag.materialize_root(root)
    first = next(
        (node for node in ready_work_units(tree, dag) if node.issue.repository_slug.casefold() == repo.slug.casefold()),
        None,
    )
    return {
        "slug": repo.slug,
        "tree": json.loads(tree.model_dump_json()),
        "pending": sorted(GithubApi.from_repo_ref(repo).pending_closing_prs()),
        "first": None if first is None else {"url": first.issue.html_url, "number": first.issue.number},
    }


if __name__ == "__main__":
    data = json.loads(Path(sys.argv[1]).read_text())
    print(json.dumps({
        "documents": {name: document(source) for name, source in data["sources"].items()},
        "tree": issue(TreeNode.model_validate(data["tree"])) if "tree" in data else None,
        "assignment": assignment(data["assignment"]) if "assignment" in data else None,
    }))
