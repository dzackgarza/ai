from __future__ import annotations

import json
import os
import subprocess
import tempfile
from pathlib import Path

COMMAND = Path(__file__).resolve().parents[2] / "scripts/speckit-flow"


def run_workflow_test() -> None:
    with tempfile.TemporaryDirectory(prefix="owner-sdd-test-") as temp:
        root = Path(temp)
        subprocess.run(["git", "init", "-q", str(root)], check=True, timeout=30)
        spec = root / ".specify"
        spec.mkdir()
        (spec / "integration.json").write_text(
            json.dumps(
                {
                    "version": "1.4.4",
                    "integration_state_schema": 1,
                    "installed_integrations": ["claude"],
                    "integration_settings": {
                        "claude": {"script": "sh", "invoke_separator": "-"}
                    },
                    "integration": "claude",
                    "default_integration": "claude",
                }
            )
        )
        env = {**os.environ, "SPECIFY_INIT_DIR": str(root)}

        def invoke(
            *args: str,
            succeeds: bool = True,
            error: str = "Stale or invalid stage occurrence",
        ) -> dict:
            proc = subprocess.run(
                [str(COMMAND), *args],
                cwd=root,
                env=env,
                text=True,
                capture_output=True,
                check=False,
                timeout=30,
            )
            assert (proc.returncode == 0) == succeeds, (
                args,
                proc.returncode,
                proc.stdout,
                proc.stderr,
            )
            if not succeeds:
                assert error in proc.stderr, proc.stderr
                return {}
            data = json.loads(proc.stdout)
            print(data.get("status"), data.get("occurrence_id"), flush=True)
            return data

        audit_run = invoke("start", "fixture contribution policy")
        audit_id = audit_run["run_id"]
        for verdict in ("source", "executed", "converged"):
            audit_run = invoke("advance", audit_id, audit_run["occurrence_id"], verdict)
        assert audit_run["gate"]["step_id"] == "audit-contribution", audit_run
        first_audit = audit_run["occurrence_id"]
        audit_run = invoke("advance", audit_id, first_audit, "tasks_appended")
        assert audit_run["gate"]["step_id"].split(":")[-2] == "execute", audit_run
        for verdict in ("executed", "converged"):
            audit_run = invoke("advance", audit_id, audit_run["occurrence_id"], verdict)
        assert "audit-contribution" in audit_run["gate"]["step_id"].split(":"), (
            audit_run
        )
        invoke("advance", audit_id, first_audit, "aligned", succeeds=False)
        audit_run = invoke("advance", audit_id, audit_run["occurrence_id"], "aligned")
        assert audit_run["gate"]["step_id"] == "deliver", audit_run
        audit_run = invoke("advance", audit_id, audit_run["occurrence_id"], "delivered")
        assert audit_run["status"] == "completed", audit_run

        state = invoke("start", "https://github.com/fixture/project/issues/12")
        run_id = state["run_id"]
        assert state["gate"]["step_id"] == "intake", state
        assert state["execution_state"] == "ready"
        assert invoke("start", "fixture/project#12")["run_id"] == run_id
        assert invoke("next", run_id)["occurrence_id"] == state["occurrence_id"]

        def occurrence(stage: str) -> str:
            assert state["status"] == "paused", state
            gate = state["gate"]
            assert gate["step_id"] == stage or stage in gate["step_id"].split(":"), (
                stage,
                state,
            )
            assert "fixture" in gate["message"], state
            return state["occurrence_id"]

        def advance(stage: str, result: str) -> str:
            nonlocal state
            previous = occurrence(stage)
            state = invoke("advance", run_id, previous, result)
            return previous

        for stage, result in (
            ("intake", "feature"),
            ("specify", "specified"),
            ("plan", "planned"),
            ("checklist", "checked"),
            ("tasks", "tasked"),
        ):
            advance(stage, result)
        advance("analyze", "repair")
        first_repair = advance("repair-artifacts", "repaired")
        advance("analyze", "repair")
        assert first_repair != occurrence("repair-artifacts")
        invoke("advance", run_id, first_repair, "repaired", succeeds=False)
        advance("repair-artifacts", "repaired")
        advance("analyze", "consistent")
        first_implementation = advance("execute", "executed")
        advance("converge", "tasks_appended")
        current = occurrence("execute")
        assert first_implementation != current
        invoke("advance", run_id, first_implementation, "implemented", succeeds=False)
        state = invoke("next", run_id)
        assert occurrence("execute") == current
        advance("execute", "executed")
        advance("converge", "tasks_appended")
        advance("execute", "executed")
        advance("converge", "converged")
        advance("audit-contribution", "aligned")
        first_delivery = advance("deliver", "tasks_appended")
        advance("execute", "executed")
        advance("converge", "converged")
        advance("audit-contribution", "aligned")
        assert first_delivery != occurrence("deliver")
        invoke("advance", run_id, first_delivery, "delivered", succeeds=False)
        advance("deliver", "tasks_appended")
        advance("execute", "executed")
        advance("converge", "converged")
        advance("audit-contribution", "tasks_appended")
        advance("execute", "executed")
        advance("converge", "converged")
        advance("audit-contribution", "aligned")
        advance("deliver", "delivered")
        assert state["status"] == "completed", state
        assert "gate" not in state
        assert invoke("start", "fixture/project#12")["run_id"] == run_id
        state = invoke("start", "fixture existing feature")
        run_id = state["run_id"]
        advance("intake", "analyze")
        occurrence("analyze")
        advance("analyze", "consistent")
        advance("execute", "executed")
        advance("converge", "converged")
        advance("audit-contribution", "aligned")
        advance("deliver", "delivered")
        assert state["status"] == "completed", state

        def new_case(name: str, route: str) -> None:
            nonlocal state, run_id
            state = invoke("start", f"fixture {name}")
            run_id = state["run_id"]
            advance("intake", route)

        new_case("bug issue", "bug")
        repro = occurrence("reproduce")
        invoke(
            "advance", run_id, repro, "executed", succeeds=False, error="Invalid result"
        )
        state = invoke(
            "block", run_id, repro, "dependency", "fixture unavailable test service"
        )
        assert state["execution_state"] == "blocked_dependency", state
        assert state["occurrence_id"] == repro, state
        assert (
            invoke("start", "fixture bug issue")["execution_state"]
            == "blocked_dependency"
        )
        assert (
            invoke("next", run_id)["block"]["reason"]
            == "fixture unavailable test service"
        )
        invoke(
            "advance",
            run_id,
            repro,
            "red_committed",
            succeeds=False,
            error="This stage is blocked",
        )
        state = invoke("unblock", run_id, repro, "fixture service restored")
        assert state["execution_state"] == "ready"
        assert state["occurrence_id"] == repro
        advance("reproduce", "red_committed")
        advance("plan-repair", "planned")
        advance("execute", "executed")
        advance("converge", "tasks_appended")
        advance("execute", "executed")
        advance("converge", "converged")
        advance("audit-contribution", "aligned")
        advance("deliver", "delivered")
        assert state["status"] == "completed", state

        for route, first in (
            ("revise", "revise-spec"),
            ("plan", "plan"),
            ("checklist", "checklist"),
            ("tasks", "tasks"),
            ("research", "frame-research"),
            ("source", "execute"),
            ("diagnose", "execute"),
        ):
            new_case(route, route)
            occurrence(first)
        diagnose = occurrence("execute")
        state = invoke(
            "block", run_id, diagnose, "owner", "fixture indispensable authorization"
        )
        assert state["execution_state"] == "blocked_owner"
        assert state["occurrence_id"] == diagnose
        state = invoke("unblock", run_id, diagnose, "fixture owner decision supplied")
        assert state["execution_state"] == "ready"
        advance("execute", "executed")
        advance("converge", "converged")
        advance("audit-contribution", "aligned")
        advance("deliver", "delivered")
        assert state["status"] == "completed"
        runs = invoke("list")["runs"]
        assert any(
            r["work_unit"] == "fixture/project#12"
            and r["execution_state"] == "completed"
            for r in runs
        )
        assert any(
            r["work_unit"] == "fixture source" and r["execution_state"] == "ready"
            for r in runs
        )


if __name__ == "__main__":
    run_workflow_test()
