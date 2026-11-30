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
        subprocess.run(["git", "init", "-q", str(root)], check=True)
        spec = root / ".specify"
        spec.mkdir()
        (spec / "integration.json").write_text(json.dumps({
            "version": "1.4.4",
            "integration_state_schema": 1,
            "installed_integrations": ["claude"],
            "integration_settings": {"claude": {"script": "sh", "invoke_separator": "-"}},
            "integration": "claude",
            "default_integration": "claude",
        }))
        env = {**os.environ, "SPECIFY_INIT_DIR": str(root)}

        def invoke(*args: str, succeeds: bool = True) -> dict:
            proc = subprocess.run([str(COMMAND), *args], cwd=root, env=env,
                                  text=True, capture_output=True, check=False)
            assert (proc.returncode == 0) == succeeds, (args, proc.returncode, proc.stdout, proc.stderr)
            if not succeeds:
                assert "Stale or invalid stage occurrence" in proc.stderr, proc.stderr
                return {}
            data = json.loads(proc.stdout)
            print(data.get("status"), data.get("occurrence_id"), flush=True)
            return data

        state = invoke("start", "fixture issue")
        run_id = state["run_id"]
        assert state["gate"]["step_id"] == "intake", state

        def occurrence(stage: str) -> str:
            assert state["status"] == "paused", state
            gate = state["gate"]
            assert gate["step_id"] == stage or stage in gate["step_id"].split(":"), (stage, state)
            assert "fixture" in gate["message"], state
            return state["occurrence_id"]

        def advance(stage: str, result: str) -> str:
            nonlocal state
            previous = occurrence(stage)
            state = invoke("advance", run_id, previous, result)
            return previous

        for stage, result in (
            ("specify", "specified"),
            ("clarify", "clarified"),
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
        first_implementation = advance("implement", "implemented")
        advance("converge", "tasks_appended")
        current = occurrence("implement")
        assert first_implementation != current
        invoke("advance", run_id, first_implementation, "implemented", succeeds=False)
        state = invoke("next", run_id)
        assert occurrence("implement") == current
        advance("implement", "implemented")
        advance("converge", "tasks_appended")
        advance("implement", "implemented")
        advance("converge", "converged")
        first_delivery = advance("deliver", "tasks_appended")
        advance("implement", "implemented")
        advance("converge", "converged")
        assert first_delivery != occurrence("deliver")
        invoke("advance", run_id, first_delivery, "delivered", succeeds=False)
        advance("deliver", "delivered")
        assert state["status"] == "completed", state
        assert "gate" not in state
        state = invoke("start", "fixture existing feature", "--entry", "existing")
        run_id = state["run_id"]
        occurrence("analyze")
        advance("analyze", "consistent")
        advance("implement", "implemented")
        advance("converge", "converged")
        advance("deliver", "delivered")
        assert state["status"] == "completed", state


if __name__ == "__main__":
    run_workflow_test()
