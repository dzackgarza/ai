"""A register, a clerk and a reviewer for one test, with a key of its own.

The program under test is `flow-fixture`: the same modules as `flow`, with the register and the key
of the directory in CLERK_FIXTURE. The published program has no such choice.
"""

import json
import os
import subprocess
from pathlib import Path

FORMAL = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal"
BINARY = FORMAL / ".lake/build/bin/flow-fixture"


def fixture(*args, workspace=None, body="", env=None):
    """Call the test executable built with this checkout."""
    command = args if args[0] == "refusal" else ("setup", *args)
    result = subprocess.run(
        [BINARY, *command], cwd=workspace, env=env, input=body, capture_output=True, text=True,
        timeout=120,
    )
    if result.returncode:
        raise AssertionError(result.stderr)
    return json.loads(result.stdout)


def observe_route(workspace, arguments):
    fixture("observe", *arguments, workspace=workspace)


def observations(route):
    return fixture("observation", route)


def attend(place):
    (Path(place) / "attendant").touch()


def definitions(place):
    fixture("definitions", place, FORMAL.parent)
    return Path(place) / "definitions", Path(place) / "bin"


def establish(place):
    return fixture("establish", place)


def answer(place, **wanted):
    fixture("answer", place, body=json.dumps(wanted))


def publish(place, address, body):
    fixture("comment", place, address, body=body)


def published(place, workspace):
    fixture("publish", place, workspace=workspace)


DESIGN = fixture("design")


def prepare(place, workspace, run, verdict="aligned", text=None):
    fixture("prepare", place, run, verdict, workspace=workspace, body=json.dumps(text))


def design(place, workspace, run, env, verdict="aligned", text=DESIGN):
    """Request the review of the documents of a run and return what the command of the author prints. A text replaces
    the design first."""
    prepare(place, workspace, run, verdict, text)
    return flow(place, workspace, env, "review", run)


def flow(place, workspace, env, *arguments):
    return subprocess.run(
        [str(BINARY), "speckit", *arguments], cwd=workspace, env={**env, "CLERK_FIXTURE": str(place)},
        capture_output=True, text=True, timeout=120,
    )


def assignment(token):
    """The entry that an allocation carries."""
    return fixture("assignment", body=token)


def file(place, role, form, body, env=None):
    return subprocess.run(
        [str(BINARY), "fixture", role, form],
        input=body if isinstance(body, str) else json.dumps(body),
        env={**os.environ, **(env or {}), "CLERK_FIXTURE": str(place)},
        capture_output=True,
        text=True,
        timeout=60,
    )


def entries(place):
    return fixture("entries", place)
