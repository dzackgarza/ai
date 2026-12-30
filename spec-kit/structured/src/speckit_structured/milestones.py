"""Find plans that wait for each other through their milestones.

Accepted work reaches the default branch when its milestone is complete. A prerequisite in
another feature that is still open is therefore met only when every task of its milestone is complete.
"""
from __future__ import annotations

from collections import deque

from .plan import PlanDocument

Owner = tuple[str, str]
Node = tuple[str, str, str]


class MilestoneCycleError(ValueError):
    """Raised when a plan waits for itself through the milestones of other plans."""


def _graph(plans: dict[Owner, PlanDocument], statuses: dict[Node, str]) -> dict[Node, dict[Node, Node]]:
    """Each open task with the open tasks that it waits for, and the prerequisite that names each."""
    owners: dict[tuple[str, str], list[Owner]] = {}
    peers: dict[Node, list[str]] = {}
    for owner, plan in plans.items():
        members: dict[str, list[str]] = {}
        for unit in plan.units:
            members.setdefault(unit.milestone_id, []).extend(unit.task_ids)
        for tasks in members.values():
            peers.update({(*owner, tid): tasks for tid in tasks})
        for task in plan.tasks if plan.issue else ():
            owners.setdefault((plan.issue.lower(), task.id), []).append(owner)
    graph: dict[Node, dict[Node, Node]] = {}
    for owner, plan in plans.items():
        for task in plan.tasks:
            waits: dict[Node, Node] = {}
            for prereq in task.prerequisites:
                if isinstance(prereq, str):
                    waits[(*owner, prereq)] = (*owner, prereq)
                    continue
                found = owners.get((prereq.issue.lower(), prereq.task), [])
                if len(found) != 1:
                    continue
                named = (*found[0], prereq.task)
                if statuses.get(named) == "completed":
                    continue
                group = [prereq.task] if found[0] == owner else peers[named]
                for tid in group:
                    waits.setdefault((*found[0], tid), named)
                waits[named] = named
            node = (*owner, task.id)
            if statuses.get(node) != "completed":
                graph[node] = {to: via for to, via in waits.items() if statuses.get(to) != "completed"}
    return graph


def find_cycle(plans: dict[Owner, PlanDocument], statuses: dict[Node, str], owner: Owner) -> str | None:
    """Describe a shortest milestone cycle through a task of this plan."""
    graph = _graph(plans, statuses)
    best: list[Node] | None = None
    for start in (node for node in graph if node[:2] == owner):
        parents: dict[Node, Node | None] = {start: None}
        queue = deque([start])
        while queue and start not in graph[queue[0]]:
            node = queue.popleft()
            for to in graph[node]:
                if to not in parents:
                    parents[to] = node
                    queue.append(to)
        if queue:
            path, node = [start], queue[0]
            while node is not None:
                path.append(node)
                node = parents[node]
            path.reverse()
            if best is None or len(path) < len(best):
                best = path
    if best is None:
        return None
    milestones = {(*key, tid): unit.milestone_id
                  for key, plan in plans.items() for unit in plan.units for tid in unit.task_ids}

    def name(node: Node) -> str:
        return f"{node[0]}/{node[1]}:{node[2]}"

    words, inside = name(best[0]), 0
    for node, to in zip(best, best[1:]):
        if to[:2] == node[:2]:
            inside += 1
            continue
        if inside:
            words += (" -> ... -> " if inside > 1 else " -> ") + name(node)
        via, inside = graph[node][to], 0
        words += f" -> {name(via)}"
        if via != to:
            words += f" (milestone {milestones[to]} also holds {to[2]}) -> {name(to)}"
    if inside:
        words += (" -> ... -> " if inside > 1 else " -> ") + name(best[-1])
    return (f"Milestone cycle: {words}. A prerequisite in another feature is met when its whole milestone is "
            "complete, so no task of this cycle can finish. Move the waiting tasks to a later milestone")
