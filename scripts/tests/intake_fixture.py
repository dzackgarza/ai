import json
import subprocess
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


FLOW = Path(__file__).resolve().parents[2] / "scripts/speckit-flow"
REQUEST = (
    "Put my two reading lists into one tool. I want to see what I have not read yet and mark a paper as read. "
    "The old export to BibTeX is not needed any more."
)
DESIGN = [
    {"inventory": {"entries": [
        {"capability": "The user can see the papers of one list", "place": "list view", "level": "one list",
         "state": "working"},
        {"capability": "The user can mark a paper as read", "place": "list view", "level": "one paper",
         "state": "working"},
        {"capability": "The user can export a list to BibTeX", "place": "export command", "level": "one list",
         "state": "working"}]}},
    {"aim": {"quote": "Put my two reading lists into one tool", "entries": [1]}},
    {"situations": {"rows": [
        {"who": "the owner", "situation": "a new paper appeared in a feed", "wants": "to keep it for later"},
        {"who": "the owner", "situation": "an hour is free", "wants": "to choose what to read"},
        {"who": "the owner", "situation": "a paper is finished", "wants": "to stop seeing it as open"}]}},
    {"requirements": {"lines": [
        {"line": "The user can see the papers of both lists together", "quote": "two reading lists into one tool"},
        {"line": "The user can see which papers are unread", "quote": "see what I have not read yet"},
        {"line": "The user can mark a paper as read", "inventory": 2}]}},
    {"dropped": {"items": [{"item": 1, "line": 1}, {"item": 3, "quote": "export to BibTeX is not needed"}]}},
    {"systems": {"rows": [
        {"item": 1, "system": "the reference manager", "read": "its collection list",
         "adds": "one list in place of two"},
        {"item": 2, "system": "the reference manager", "read": "its tag list", "adds": "nothing"},
        {"item": 3, "system": "the reference manager", "read": "its tag list", "adds": "nothing"}]}},
    {"product": {"paragraph": "One list of the papers to read.", "model": "Papers, each read or unread.",
                 "places": [{"item": 1, "place": "the list"}, {"item": 2, "place": "the list"},
                            {"item": 3, "place": "a paper"}],
                 "excludes": ["a reference manager"], "failure": ["a paper stands in it twice"]}},
    {"precedent": {"rows": [{"known": "an inbox", "expects": "that a handled item leaves the list"}]}},
    {"models": {"rows": [
        {"name": "one list", "model": "All papers in one list.", "weak": [], "cost": "none"},
        {"name": "two lists side by side", "model": "Each list keeps its place.", "weak": [1],
         "cost": "the user compares by eye"}]}},
    {"walkthrough": {"walks": [
        {"situation": 1, "items": ["a paper on lattices"], "steps": ["add the paper"], "friction": "none"},
        {"situation": 2, "items": ["the unread papers"], "steps": ["open the list"], "friction": "none"},
        {"situation": 3, "items": ["a finished paper"], "steps": ["mark it as read"], "friction": "none"}]}},
    {"premortem": {"reasons": [
        {"reason": "The list is not where the papers arrive.", "answer": "open"},
        {"reason": "Marking takes too many steps.", "answer": "one step in the list"},
        {"reason": "The two lists drift apart again.", "answer": "the product reads both"}]}},
    {"assumptions": {"rows": []}},
    {"decision": {"model": 1, "reason": "It serves each line.", "accepts": []}},
]


def design_product(workspace, run):
    """Answer the questions of the product design as the author of a run does. False when it has answers."""
    folder = Path(workspace) / ".specify/workflows/runs" / run
    if (folder / "product.json").exists():
        return False
    if not (folder / "request.md").exists():
        (folder / "request.md").write_text(REQUEST + "\n")
    (folder / "product.json").write_text(json.dumps(DESIGN))
    subprocess.run([str(FLOW), "product", "show", run], cwd=workspace, check=True, capture_output=True, text=True)
    return True


def observe_route(workspace, arguments):
    if len(arguments) < 4 or arguments[0] != "advance":
        return
    run = Path(workspace) / ".specify/workflows/runs" / arguments[1]
    state = json.loads((run / "state.json").read_text())
    if state["workflow_id"] != "owner-sdd":
        return
    if arguments[3] in ROUTES and state["current_step_id"] == "intake":
        (run / "intake.json").write_text(json.dumps(observations(arguments[3])))
    if arguments[3] in ("framed", "proposed"):
        design_product(workspace, arguments[1])
