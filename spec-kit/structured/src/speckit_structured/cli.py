"""CLI entrypoint for canonical structured Spec Kit operations."""

from __future__ import annotations

import argparse
import json
import os
import shlex
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

import psycopg

from . import history, prior, register
from .convert import convert_itree_tasks_md
from .plan import PlanDocument, load_plan, parse_plan_json
from .render import (
    render_graph_dot,
    render_graph_mermaid,
    render_tasks_markdown,
    render_workstreams_markdown,
)
from .store import PostgresWorkflowStore, SqliteWorkflowStore


def _local_rack_socket() -> Path | None:
    runtime = os.environ.get("XDG_RUNTIME_DIR")
    candidates = []
    if runtime:
        candidates.append(Path(runtime) / "memory-db")
    candidates.append(Path(f"/run/user/{os.getuid()}/memory-db"))
    for cand in candidates:
        if os.path.exists(cand / ".s.PGSQL.5432"):
            return cand
    return None


def _open_store(db_url: str | None) -> SqliteWorkflowStore | PostgresWorkflowStore | None:
    resolved = db_url or os.environ.get("SPECKIT_DB")
    if resolved:
        if resolved.startswith("sqlite:///"):
            return SqliteWorkflowStore(Path(resolved.removeprefix("sqlite:///")))
        if resolved.startswith("postgresql://") or resolved.startswith("postgres://") or "dbname=" in resolved:
            return PostgresWorkflowStore(resolved)
        raise SystemExit(f"Unsupported --db URL: {resolved}")
    sock = _local_rack_socket()
    if sock is not None:
        return PostgresWorkflowStore(f"host={sock} dbname=memory")
    return None


RACK_SSH = ("ssh", "-o", "ClearAllForwardings=yes", "rack")


def _forward_ssh(argv: list[str], stdin_data: str | None = None) -> int:
    remote_cmd = " ".join(shlex.quote(part) for part in ["speckit", *argv])
    proc = subprocess.run(
        [*RACK_SSH, remote_cmd],
        input=stdin_data,
        text=True,
        check=False,
    )
    return proc.returncode


def _reads_this_checkout(command: str, repo: str | None) -> bool:
    """Keep Git reads on this host, even for an SSH client of the shared store.

    This checkout may contain commits that have not been pushed.
    """
    return command in {"complete", "load"} or bool(
        command in {"bind", "status", "ready", "task-states", "render"} and repo and history.origin() == repo
    )


def _build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="speckit", description="Structured Spec Kit CLI")
    parser.add_argument("--db", default=None, help="sqlite:///PATH or postgresql://... (defaults to rack PG)")
    sub = parser.add_subparsers(dest="command", required=True)

    p_val = sub.add_parser("validate", help="Validate a speckit.plan.v1 JSON file")
    p_val.add_argument("plan_path")

    p_conv = sub.add_parser("convert", help="Convert legacy itree-task-document:v1 tasks.md to plan.json")
    p_conv.add_argument("tasks_md")
    p_conv.add_argument("--feature", required=True)
    p_conv.add_argument("--workflow", default="owner-sdd")
    p_conv.add_argument("--out", default=None)
    p_conv.add_argument("--states-out", default=None)

    p_load = sub.add_parser("load", help="Index the committed plan and reachable task commits")
    p_load.add_argument("plan_path", help="Path to plan.json, or '-' to read JSON from stdin")
    p_load.add_argument("--repo", required=True)
    p_load.add_argument("--sha", required=True)
    p_load.add_argument("--states", default=None, help="Optional evidence from an older task export")
    p_load.add_argument("--states-json", default=None, help="Optional evidence from an older task export as JSON")

    p_ready = sub.add_parser("ready", help="List ready units as JSON")
    p_ready.add_argument("--repo", default=None)
    p_ready.add_argument("--feature", default=None)
    p_ready.add_argument("--holder", default=None, help="Include units that rest on this holder's own deliveries")

    sub.add_parser("register-sync", help="Index the decisions of the clerk's register by run")

    p_bind = sub.add_parser("bind", help="Acquire transactional lease on a ready unit")
    p_bind.add_argument("repo")
    p_bind.add_argument("feature")
    p_bind.add_argument("unit_id")
    p_bind.add_argument("--holder", required=True)
    p_bind.add_argument("--binding", type=json.loads, help="Native unit binding for cross-host recovery")
    p_bind.add_argument("--ttl", type=int, default=3600)

    p_done = sub.add_parser("complete", help="Verify the unit commit, refresh the index and release its lease")
    p_done.add_argument("run_id")
    p_done.add_argument("--sha", required=True)
    p_done.add_argument("--evidence", default="{}")

    p_rel = sub.add_parser("release", help="Release an active unit lease without completing")
    p_rel.add_argument("run_id")

    p_ver = sub.add_parser("verdict", help="Record a structured review verdict")
    p_ver.add_argument("run_id")
    p_ver.add_argument("--native-repo")
    p_ver.add_argument("--reviewed-commits")
    p_ver.add_argument("--subject-sha", required=True)
    p_ver.add_argument("--model", required=True)
    p_ver.add_argument("--outcome", required=True, choices=["accepted", "rejected", "needs_changes"])
    p_ver.add_argument("--report-ref", default="")
    p_ver.add_argument("--signed-by", default="")

    p_st = sub.add_parser("status", help="Goal-relative feature status summary as JSON")
    p_st.add_argument("--repo", default=None)
    p_st.add_argument("--feature", default=None)

    p_ren = sub.add_parser("render", help="One-way human views (tasks, graph, workstreams)")
    rsub = p_ren.add_subparsers(dest="render_kind", required=True)

    r_tasks = rsub.add_parser("tasks")
    r_tasks.add_argument("plan_path")
    r_tasks.add_argument("--repo", default=None)

    r_graph = rsub.add_parser("graph")
    r_graph.add_argument("plan_path")
    r_graph.add_argument("--format", dest="fmt", choices=["dot", "mermaid"], default="dot")
    r_graph.add_argument("--repo", default=None)

    r_ws = rsub.add_parser("workstreams")
    r_ws.add_argument("--repo", default=None)

    p_states = sub.add_parser("task-states", help="Print task states JSON for a repo/feature")
    p_states.add_argument("repo")
    p_states.add_argument("feature")

    p_next = sub.add_parser("next", help="Inspect unfinished work in the current Git checkout")
    p_next.add_argument("feature", nargs="?", help="specs/FEATURE")
    return parser


def _completed(plan_path: Path, plan: PlanDocument) -> dict[str, dict[str, Any]]:
    from .checkout import completion_states

    root = plan_path.resolve().parent.parent.parent
    return completion_states(root, plan) if (root / ".git").exists() else {}


def _milestone_check(db: str | None, plan_path: Path, plan: PlanDocument, completed: dict[str, Any]) -> str:
    """Compare the plan with the indexed plans of every repository, where this host can read them."""
    store = _open_store(db)
    if store is None:
        return "not checked: this host cannot open the workflow store"
    repo = history.origin(plan_path.resolve().parent) or (plan.issue or "").split("#")[0]
    try:
        cycles = store.milestone_cycles({(repo, plan.feature): plan},
                                        [(repo, plan.feature, tid) for tid in completed],
                                        history.siblings(store, repo, committed=False))
    except psycopg.OperationalError as exc:
        return f"not checked: {exc}"
    if cycles:
        raise SystemExit("; ".join(cycles))
    return "none"


def _print_json(data: Any) -> None:
    print(json.dumps(data, indent=2))


def main(argv: list[str] | None = None) -> int:
    raw_argv = list(sys.argv[1:] if argv is None else argv)
    args = _build_parser().parse_args(raw_argv)

    if args.command == "next":
        from .checkout import next_work

        try:
            _print_json(next_work(args.feature))
        except (ValueError, subprocess.CalledProcessError) as exc:
            raise SystemExit(str(exc)) from exc
        return 0

    if args.command == "validate":
        plan = load_plan(Path(args.plan_path))
        completed = _completed(Path(args.plan_path), plan)
        gaps = [tid for unit in plan.units for tid in prior.unsearched(plan, unit, completed)]
        if gaps:
            raise SystemExit(prior.refusal(plan.feature, gaps))
        cycles = _milestone_check(args.db, Path(args.plan_path), plan, completed)
        _print_json(
            {
                "valid": True,
                "feature": plan.feature,
                "issue": plan.issue,
                "milestones": len(plan.milestones),
                "units": len(plan.units),
                "tasks": len(plan.tasks),
                "milestone_cycles": cycles,
            }
        )
        return 0

    if args.command == "convert":
        source = Path(args.tasks_md).read_text(encoding="utf-8")
        plan_dict, initial_states = convert_itree_tasks_md(
            source, feature=args.feature, workflow=args.workflow
        )
        plan_text = json.dumps(plan_dict, indent=2) + "\n"
        if args.out:
            Path(args.out).write_text(plan_text, encoding="utf-8")
        else:
            print(plan_text, end="")
        if args.states_out:
            Path(args.states_out).write_text(
                json.dumps(initial_states, indent=2) + "\n", encoding="utf-8"
            )
        return 0

    store = _open_store(args.db)
    repo = getattr(args, "repo", None)
    if not repo and args.command in {"ready", "status"}:
        repo = history.origin()
    local = _reads_this_checkout(args.command, repo)
    if local and store is None:
        with tempfile.TemporaryDirectory(prefix="speckit-") as directory:
            sock = f"{directory}/.s.PGSQL.5432"
            command = ["ssh", "-S", "none", "-o", "ExitOnForwardFailure=no", "-o", "BatchMode=yes",
                       "-L", f"{sock}:/run/user/1000/memory-db/.s.PGSQL.5432",
                       "rack", "echo ready && cat >/dev/null"]
            with subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True) as tunnel:
                if tunnel.stdout.readline().strip() != "ready":
                    raise SystemExit("Could not open the workflow database on rack")
                return main(["--db", f"host={directory} dbname=memory", *raw_argv])
    if local and args.command not in {"complete", "load"}:
        try:
            history.refresh(store, repo, getattr(args, "feature", None),
                            reading=args.command in {"ready", "status", "task-states"})
        except ValueError as exc:
            raise SystemExit(str(exc)) from exc

    if args.command == "render":
        if args.render_kind == "workstreams":
            if store is None:
                return _forward_ssh(raw_argv)
            print(render_workstreams_markdown(store.status(repo=args.repo)), end="")
            return 0

        plan = load_plan(Path(args.plan_path))
        states = {} if args.repo else _completed(Path(args.plan_path), plan)
        if args.repo:
            if store is not None:
                states = store.task_states_for(args.repo, plan.feature)
            else:
                proc = subprocess.run(
                    [*RACK_SSH, shlex.join(["speckit", "task-states", args.repo, plan.feature])],
                    capture_output=True,
                    text=True,
                    check=True,
                )
                states = json.loads(proc.stdout)
        if args.render_kind == "tasks":
            print(render_tasks_markdown(plan, states), end="")
        elif args.fmt == "dot":
            print(render_graph_dot(plan, states), end="")
        else:
            print(render_graph_mermaid(plan, states), end="")
        return 0

    if store is None:
        return _forward_ssh(raw_argv)

    if args.command == "load":
        if args.plan_path == "-":
            plan = parse_plan_json(sys.stdin.read())
        else:
            plan = load_plan(Path(args.plan_path))
        init_states = None
        if args.states:
            init_states = json.loads(Path(args.states).read_text(encoding="utf-8"))
        elif args.states_json:
            init_states = json.loads(args.states_json)
        try:
            if history.origin() == args.repo:
                history.recover(store, args.repo, plan.feature)
            store.load_plan(args.repo, args.sha, plan, initial_states=init_states,
                            siblings=history.siblings(store, args.repo, committed=True))
        except ValueError as exc:
            raise SystemExit(str(exc)) from exc
        _print_json({"loaded": True, "repo": args.repo, "feature": plan.feature, "sha": args.sha})
        return 0

    if args.command in {"ready", "bind", "status", "register-sync"} and store.register_directory:
        indexed = store.sync_register(register.load(store.register_directory))
        if args.command == "register-sync":
            _print_json({"register": str(store.register_directory), "indexed": indexed})
            return 0

    if args.command == "ready":
        _print_json(store.ready_units(repo=args.repo, feature=args.feature, holder=args.holder))
        return 0

    if args.command == "bind":
        _print_json(
            store.bind_unit(args.repo, args.feature, args.unit_id, holder=args.holder, ttl_seconds=args.ttl, binding=args.binding)
        )
        return 0

    if args.command == "complete":
        _print_json(store.complete_run(args.run_id, completed_sha=args.sha, evidence=json.loads(args.evidence)))
        return 0

    if args.command == "release":
        _print_json(store.release_run(args.run_id))
        return 0

    if args.command == "verdict":
        if bool(args.native_repo) != bool(args.reviewed_commits):
            raise SystemExit("Supply the native repository and reviewed commits together")
        targets = (store.reviewed_runs(args.native_repo, args.run_id, set(args.reviewed_commits.split(",")))
                   if args.native_repo else [args.run_id])
        indexed = [
            store.record_verdict(
                target,
                subject_sha=args.subject_sha,
                reviewer_model=args.model,
                outcome=args.outcome,
                report_ref=args.report_ref,
                signed_by=args.signed_by,
            )
            for target in targets
        ]
        _print_json(indexed if args.native_repo else indexed[0])
        return 0

    if args.command == "status":
        _print_json(store.status(repo=args.repo, feature=args.feature))
        return 0

    if args.command == "task-states":
        _print_json(store.task_states_for(args.repo, args.feature))
        return 0

    return 2


if __name__ == "__main__":
    raise SystemExit(main())
