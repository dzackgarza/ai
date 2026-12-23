"""Print the itree reading of task documents and of one issue tree, as JSON.

Argument: a JSON file with "sources" (name to task-document text) and an optional "tree"
(the output of itree tree --json). Output: "documents" (name to the parsed task records, or
to the parse failure) and "tree" (each issue with its URL, state and itree classification).
"""

import json
import re
import sys
from pathlib import Path

from itree.models import QualifiedTaskRef, TaskPrerequisite, TreeNode
from itree.tasks import TaskWireFailure, parse_task_document
from itree.validate import is_grouping_issue

type Reading = dict[str, str | bool | list[dict[str, str | int | list | dict | None]]]
type Issue = dict[str, str | bool | None | list[Issue]]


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


if __name__ == "__main__":
    data = json.loads(Path(sys.argv[1]).read_text())
    print(json.dumps({
        "documents": {name: document(source) for name, source in data["sources"].items()},
        "tree": issue(TreeNode.model_validate(data["tree"])) if "tree" in data else None,
    }))
