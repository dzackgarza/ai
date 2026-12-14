import json
import re
import subprocess
import sys
from pathlib import Path

import networkx as nx
from itree.models import QualifiedTaskRef, TaskRecord
from itree.tasks import TaskWireFailure, parse_task_document


def check_cycles(graph: nx.DiGraph, kind: str) -> None:
    if not nx.is_directed_acyclic_graph(graph):
        cycle = nx.find_cycle(graph)
        raise ValueError(f"{kind} cycle involving " + ", ".join(node for node, _ in cycle))


def write_graph(graph: nx.DiGraph, path: Path) -> None:
    lines = [f"  {json.dumps(node)};" for node in graph]
    lines.extend(f"  {json.dumps(a)} -> {json.dumps(b)};" for a, b in graph.edges)
    dot = "digraph tasks {\n" + "\n".join(lines) + "\n}\n"
    subprocess.run(["dot", "-Tdot", "-o", path], input=dot, text=True, check=True)
    subprocess.run(["acyclic", "-n", path], check=True)


def validate(target: str | None, documents: dict, output: str) -> dict:
    owners: dict[str, list[str]] = {}
    records: dict[str, TaskRecord] = {}
    groups: dict[str, str] = {}
    tasks = nx.DiGraph()
    units = nx.DiGraph()
    for path, document in documents.items():
        source = document["source"]
        parsed = parse_task_document(source)
        if isinstance(parsed, TaskWireFailure):
            raise ValueError(f"{path} {parsed.task_id or ''} {parsed.reason}: {parsed.detail}")
        if not parsed.wrapped or not parsed.tasks:
            raise ValueError(f"{path} requires itree v1 task records. Return it to planning.")
        title = source.partition("\n")[0]
        issues = re.findall(r"https://github\.com/([\w.-]+/[\w.-]+)/issues/([1-9]\d*)\b", title)
        if len(issues) > 1:
            raise ValueError(f"{path} names multiple owning issues")
        if issues:
            repo, number = issues[0]
            owners.setdefault(f"{repo.lower()}#{number}", []).append(path)
        for task in parsed.tasks:
            records[f"{path}:{task.id}"] = task
        ids = [task for unit in document["units"] for task in unit["tasks"]]
        if ids != [task.id for task in parsed.tasks]:
            raise ValueError(f"{path} unit membership differs from the itree records")
        for unit in document["units"]:
            group = f"{path} unit {unit['unit']} ({', '.join(unit['tasks'])})"
            members = [f"{path}:{task}" for task in unit["tasks"]]
            if len({records[node].state for node in members}) != 1:
                raise ValueError(f"Partially completed {group}")
            for node in members:
                groups[node] = group
    tasks.add_nodes_from(records)
    for node, task in records.items():
        for ref in task.prerequisites:
            provider = node.rsplit(":", 1)[0]
            if isinstance(ref, QualifiedTaskRef):
                issue = ref.issue_ref.slug.lower()
                matches = owners.get(issue, [])
                if len(matches) != 1:
                    raise ValueError(f"{node} requires {issue}:{ref.task_id}, found {len(matches)} local providers {matches}")
                provider = matches[0]
            dependency = f"{provider}:{ref.task_id}"
            if dependency not in records:
                raise ValueError(f"{node} requires missing {dependency}")
            if tasks.has_edge(dependency, node):
                raise ValueError(f"{node} repeats prerequisite {dependency}")
            tasks.add_edge(dependency, node)
            if groups[node] != groups[dependency]:
                units.add_edge(groups[dependency], groups[node])
            elif records[dependency].order >= task.order:
                raise ValueError(f"{dependency} must precede {node} in {groups[node]}")
            if task.state == "complete" and records[dependency].state != "complete":
                raise ValueError(f"Completed {node} requires unfinished {dependency}")
    check_cycles(tasks, "Task")
    check_cycles(units, "Commit unit")
    write_graph(tasks, Path(output))
    ready: dict[str, list[dict]] = {}
    waiting: dict[str, list[str]] = {}
    for path, document in documents.items():
        ready[path] = []
        waiting[path] = []
        for unit in document["units"]:
            members = [f"{path}:{task}" for task in unit["tasks"]]
            if records[members[0]].state == "complete":
                continue
            missing = sorted({dep for node in members for dep in tasks.predecessors(node)
                              if dep not in members and records[dep].state != "complete"})
            if missing:
                waiting[path].append(f"{groups[members[0]]} requires " + ", ".join(missing))
            else:
                ready[path].append(unit)
    by_issue = {}
    for issue, paths in owners.items():
        if len(paths) != 1:
            raise ValueError(f"{issue} has multiple local plans {paths}")
        path = paths[0]
        if ready[path]:
            by_issue[issue] = {"feature": str(Path(path).parent), **ready[path][0]}
    if target is None:
        return {"ready_by_issue": by_issue, "ready": ready,
                "feature_by_issue": {issue: str(Path(paths[0]).parent) for issue, paths in owners.items()}, "waiting": {
            issue: waiting[paths[0]] for issue, paths in owners.items() if issue not in by_issue
        }}
    return {"ready": ready[target], "waiting": waiting[target], "ready_by_issue": by_issue}


if __name__ == "__main__":
    try:
        print(json.dumps(validate(**json.load(sys.stdin))))
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
