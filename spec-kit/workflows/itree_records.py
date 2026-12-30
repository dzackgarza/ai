"""Print the itree reading of canonical plan.json documents and of one issue tree, as JSON."""

import json
import re
import subprocess
import sys
from pathlib import Path

from itree.cli import GithubApi, build_dag, get_repo_root
from itree.models import QualifiedTaskRef, TaskPrerequisite, TreeNode
from itree.readiness import ready_work_units
from itree.tasks import PlanValidationError, parse_plan_json
from itree.validate import is_grouping_issue

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "structured/src"))
from speckit_structured.checkout import imported_completions, original_checklist
from speckit_structured.convert import END_MARKER, START_MARKER, convert_itree_tasks_md
from speckit_structured.plan import parse_plan_json as validated_plan
from speckit_structured.render import render_tasks_markdown

type Reading = dict[str, str | bool | list[dict[str, str | int | list | dict | None]]]
type Issue = dict[str, str | bool | None | list[Issue]]
type Assignment = dict[str, str | list[int] | dict | None]


def reference(ref: TaskPrerequisite) -> dict[str, str | None]:
    issue = ref.issue_ref.slug.lower() if isinstance(ref, QualifiedTaskRef) else None
    text = f"{ref.issue_ref.slug}:{ref.task_id}" if isinstance(ref, QualifiedTaskRef) else ref.task_id
    return {"task": ref.task_id, "issue": issue, "text": text}


def document(source: str, completed: set[str] | None = None) -> Reading:
    plan = parse_plan_json(source)
    return {
        "wrapped": True,
        "schema_version": plan.schema_version,
        "feature": plan.feature,
        "issue": plan.issue.slug.lower() if plan.issue is not None else None,
        "tasks": [
            {
                "id": task.id,
                "order": index,
                "state": "complete" if completed and task.id in completed else "open",
                "prerequisites": [reference(ref) for ref in task.prerequisites],
                "requirements": list(task.requirements),
                "description": task.description,
                "acceptance": task.acceptance,
                "expected_evidence": task.expected_evidence,
            }
            for index, task in enumerate(plan.tasks)
        ],
    }


def checkpoint(name: str, source: str | dict) -> Reading:
    """Read planning data and completion at one revision, including historical parents."""
    feature = Path(name).parent.name
    if isinstance(source, dict):
        plan = validated_plan(source["plan"])
        if plan.feature != feature:
            raise PlanValidationError(f"{name}: plan belongs to {plan.feature}")
        completed = set(source["completed"])
        states = {tid: {"status": "completed"} for tid in completed}
        if '    evidence = {"resolved":' in source["source"]:
            root = Path(".")
            match Path(name).parts:
                case (repo, "specs", _, "tasks.md"):
                    if not re.fullmatch(r"[\w.-]+", repo) or repo == ".." or not (Path(repo) / ".git").exists():
                        raise PlanValidationError(f"{name}: missing owning checkout")
                    root = Path(repo)

            def git(*args: str) -> str:
                """Read imported receipts from Git, never from the generated view."""
                return subprocess.check_output(["git", *args], cwd=root, text=True, errors="surrogateescape")

            original = original_checklist(git, f"specs/{feature}", "HEAD")
            if original:
                prior = imported_completions(plan, original[2])
                states.update({tid: prior[tid] for tid in completed & prior.keys()})
        expected = render_tasks_markdown(plan, states)
        if expected.rstrip("\n") != source["source"].rstrip("\n"):
            raise PlanValidationError(f"{name}: view does not match plan.json")
        return document(source["plan"], completed)
    if source.lstrip().startswith("{"):
        return document(source)
    if "<!-- GENERATED FROM plan.json" in source:
        raise PlanValidationError(f"{name}: generated view requires its plan.json")
    if START_MARKER not in source and END_MARKER not in source:
        return {"wrapped": False, "tasks": []}
    if (source.count(START_MARKER) != 1 or source.count(END_MARKER) != 1
            or source.index(START_MARKER) > source.index(END_MARKER)):
        raise PlanValidationError(f"{name}: invalid task document markers")
    try:
        data, states = convert_itree_tasks_md(source, feature or "base")
        return document(json.dumps(data), {tid for tid, row in states.items() if row["status"] == "completed"})
    except ValueError as error:
        raise PlanValidationError(f"{name}: {error}") from error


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
        "documents": {name: checkpoint(name, source) for name, source in data["sources"].items()},
        "tree": issue(TreeNode.model_validate(data["tree"])) if "tree" in data else None,
        "assignment": assignment(data["assignment"]) if "assignment" in data else None,
    }))
