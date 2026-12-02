from __future__ import annotations

import re
import subprocess

from flow_project import project

REQUIRED_SKILLS = {
    "writing",
    "source-fidelity",
    "mathematical-writing-policy",
    "research-writing",
}
CITED_POLICIES = {
    "read-source": {"SOURCE001", "SOURCE003", "SOURCE011"},
    "compare": {"SOURCE011"},
    "independent-review": {"SOURCE014", "SOURCE015"},
    "deliver": {"SOURCE012", "SOURCE013"},
}


def run_workflow_test() -> None:
    with project("writing-flow-test-") as invoke:
        state = invoke(
            "start",
            "--workflow",
            "writing",
            "https://github.com/fixture/project/issues/12",
        )
        run_id = state["run_id"]
        transfer_run = run_id
        assert state["gate"]["step_id"] == "intake", state
        assert state["gate"]["options"] == ["draft", "transfer", "review", "reject"]
        assert state["execution_state"] == "ready"
        assert (
            invoke("start", "--workflow", "writing", "fixture/project#12")["run_id"]
            == transfer_run
        )
        code_run = invoke("start", "fixture/project#12")
        assert code_run["run_id"] != transfer_run, code_run
        invoke(
            "start",
            "--workflow",
            "absent",
            "fixture/project#12",
            succeeds=False,
            error="invalid choice",
        )
        assert {r["run_id"]: r["workflow_id"] for r in invoke("list")["runs"]} == {
            transfer_run: "writing",
            code_run["run_id"]: "owner-sdd",
        }

        def occurrence(stage: str) -> str:
            assert state["status"] == "paused", state
            gate = state["gate"]
            assert gate["step_id"] == stage or stage in gate["step_id"].split(":"), (
                stage,
                state,
            )
            cited = set(re.findall(r"SOURCE\d{3}", gate["message"]))
            assert CITED_POLICIES.get(stage, set()) <= cited, state
            return state["occurrence_id"]

        def advance(stage: str, result: str) -> str:
            nonlocal state
            previous = occurrence(stage)
            state = invoke("advance", run_id, previous, result)
            return previous

        def new_case(name: str, route: str) -> None:
            nonlocal state, run_id
            state = invoke("start", "--workflow", "writing", f"fixture {name}")
            run_id = state["run_id"]
            advance("intake", route)

        def finish() -> None:
            advance("write", "written")
            advance("compare", "converged")
            advance("independent-review", "aligned")
            advance("deliver", "delivered")
            assert state["status"] == "completed", state

        advance("intake", "transfer")
        skills_stage = occurrence("read-skills")
        named = set(re.findall(r"skill-cli get ([\w/-]+)", state["gate"]["message"]))
        assert REQUIRED_SKILLS <= named, named
        for skill in sorted(named):
            subprocess.run(
                ["skill-cli", "get", skill],
                check=True,
                capture_output=True,
                timeout=30,
            )
        invoke(
            "advance",
            run_id,
            skills_stage,
            "written",
            succeeds=False,
            error="Invalid result",
        )
        advance("read-skills", "skills_read")
        advance("read-source", "source_read")
        first_write = advance("write", "written")
        advance("compare", "tasks_appended")
        assert first_write != occurrence("write")
        invoke("advance", run_id, first_write, "written", succeeds=False)
        advance("write", "written")
        advance("compare", "converged")
        first_review = advance("independent-review", "tasks_appended")
        advance("write", "written")
        advance("compare", "converged")
        assert first_review != occurrence("independent-review")
        invoke("advance", run_id, first_review, "aligned", succeeds=False)
        advance("independent-review", "aligned")
        first_delivery = advance("deliver", "tasks_appended")
        advance("write", "written")
        advance("compare", "converged")
        advance("independent-review", "aligned")
        assert first_delivery != occurrence("deliver")
        advance("deliver", "delivered")
        assert state["status"] == "completed", state
        assert "gate" not in state

        new_case("draft", "draft")
        advance("read-skills", "skills_read")
        draft_write = occurrence("write")
        state = invoke(
            "block", run_id, draft_write, "owner", "fixture indispensable decision"
        )
        assert state["execution_state"] == "blocked_owner", state
        assert state["occurrence_id"] == draft_write, state
        invoke(
            "advance",
            run_id,
            draft_write,
            "written",
            succeeds=False,
            error="This stage is blocked",
        )
        state = invoke("unblock", run_id, draft_write, "fixture decision supplied")
        assert state["execution_state"] == "ready", state
        assert occurrence("write") == draft_write
        finish()

        new_case("review", "review")
        advance("read-skills", "skills_read")
        advance("read-source", "source_read")
        occurrence("write")
        assert (
            "On the review route, do not edit the text under review"
            in state["gate"]["message"]
        ), state
        finish()


if __name__ == "__main__":
    run_workflow_test()
