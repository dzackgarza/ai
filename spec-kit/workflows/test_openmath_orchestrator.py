from __future__ import annotations

import json
import os
import subprocess
import tempfile
from pathlib import Path

COMMAND = Path(__file__).resolve().parents[2] / "scripts/speckit-flow"


def invoke(root: Path, env: dict[str, str], *args: str) -> dict:
    result = subprocess.run(
        [str(COMMAND), *args],
        cwd=root,
        env=env,
        text=True,
        capture_output=True,
        check=False,
        timeout=180,
    )
    assert result.returncode == 0, (
        args,
        result.returncode,
        result.stdout,
        result.stderr,
    )
    return json.loads(result.stdout)


def run_openmath_workflow_test() -> None:
    with tempfile.TemporaryDirectory(prefix="openmath-orchestrator-test-") as temp:
        root = Path(temp)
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
        state = invoke(
            root,
            env,
            "start",
            "--workflow",
            "openmath-orchestrator",
            "engine-validation-openmath-proposal",
        )
        run_id = state["run_id"]
        assert state["occurrence_id"] == "ground"
        run = spec / "workflows" / "runs" / run_id
        (run / "sources.md").write_text(
            "# Validation sources\n\n"
            "- `spec-kit/workflows/openmath-orchestrator.yml`: the shared process under test.\n"
            "- `~/coordinator/AGENTS.md`: authoritative usage and cache boundaries.\n"
            "- `openmath-status/AGENTS.md`: the caller/product boundary.\n"
        )
        (run / "cycle.md").write_text(
            "# Native proposal validation\n\n"
            "This disposable invocation proves a proposal receives a fresh issue-cache refresh "
            "and a usable native OpenMath reading before the proposal gate. No worker is selected.\n"
        )
        invoke(root, env, "advance", run_id, "ground", "grounded")
        state = invoke(root, env, "advance", run_id, "cycle-loop/0/assess", "assessed")
        assert state["occurrence_id"] == "cycle-loop/0/proposal-loop/0/propose"
        assert state["status"] == "paused"
        persisted = json.loads((run / "state.json").read_text())
        usage_steps = [
            (step_id, result)
            for step_id, result in persisted["step_results"].items()
            if step_id == "usage" or step_id.startswith("proposal-loop:usage:")
        ]
        assert len(usage_steps) == 1, usage_steps
        usage_id, usage = usage_steps[0]
        assert usage["output"]["exit_code"] == 0
        payload = usage["output"]["data"]
        provider = next(
            row for row in payload["providers"] if row["provider"] == "openmath"
        )
        assert provider["status"] == "ok"
        assert provider["errors"] == []
        assert provider["rows"]
        assert all(row["is_exhausted"] is False for row in provider["rows"])
        assert any(row["available_now"] is True for row in provider["availability"])
        log_names = [
            entry.get("step_id", entry["event"])
            for entry in map(json.loads, (run / "log.jsonl").read_text().splitlines())
        ]
        usage_index = next(
            index
            for index, name in enumerate(log_names)
            if name == "usage" or name.startswith("proposal-loop:usage:")
        )
        assert log_names[usage_index - 1] == "refresh-issues"
        assert log_names[-2:] == ["propose", "workflow_finished"]
        print(
            json.dumps(
                {
                    "validated_step": state["occurrence_id"],
                    "usage_step": usage_id,
                    "captured_at": payload["captured_at"],
                }
            )
        )


if __name__ == "__main__":
    run_openmath_workflow_test()
