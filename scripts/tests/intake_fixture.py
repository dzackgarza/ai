import json
from pathlib import Path

CURRENT = {"specification": "current", "plan": "current", "checklist": "current", "tasks": "current"}
ROUTES = {
    "feature": {**CURRENT, "specification": "missing"},
    "revise": {**CURRENT, "specification": "changed"},
    "plan": {**CURRENT, "plan": "stale"},
    "checklist": {**CURRENT, "checklist": "stale"},
    "tasks": {**CURRENT, "tasks": "stale"},
    "analyze": CURRENT,
    "bug": {**CURRENT, "defect": True},
    "research": {**CURRENT, "research": True},
    "design-source": {**CURRENT, "authorization": "design"},
    "source": {**CURRENT, "product_behavior": False},
    "diagnose": {**CURRENT, "authorization": "diagnosis"},
}


def observations(route):
    return {
        "authorization": "implementation", "defect": False, "research": False, "product_behavior": True,
        "evidence": "fixture assignment", **ROUTES[route],
    }


def observe_route(workspace, arguments):
    if len(arguments) < 4 or arguments[0] != "advance" or arguments[3] not in ROUTES:
        return
    run = Path(workspace) / ".specify/workflows/runs" / arguments[1]
    state = json.loads((run / "state.json").read_text())
    if state["workflow_id"] == "owner-sdd" and state["current_step_id"] == "intake":
        (run / "intake.json").write_text(json.dumps(observations(arguments[3])))
