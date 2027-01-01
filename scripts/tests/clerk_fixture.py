"""A register, a clerk and a reviewer for one test, with a key of its own.

The program under test is `flow-fixture`: the same modules as `flow`, with the register and the key
of the directory in CLERK_FIXTURE. The published program has no such choice. `just test-file` builds it.
"""

import base64
import json
import os
import re
import subprocess
from pathlib import Path

FORMAL = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal"
BINARY = FORMAL / ".lake/build/bin/flow-fixture"

REVIEWER = """#!/usr/bin/env python3
import json, pathlib, subprocess, sys
place = pathlib.Path(__file__).parent
number = int(sys.argv[1])
entry = json.loads((place / f"register/entries/{number:06}.json").read_text())
wanted = json.loads((place / "answer.json").read_text())
form = {"request": number}
if wanted.get("unfinished"):
    form["unfinished"] = wanted["unfinished"]
else:
    form["reviewer"] = {"transcript": "0" * 64, "prompt": "0" * 64}
    form["answer"] = wanted.get("answer") or {"policies": [
        {"policy": name, "result": "fail", "evidence": ["Local fixture source"], "finding": "Fixture correction"}
        if name == wanted.get("failed") else
        {"policy": name, "result": "pass", "evidence": ["Local fixture source"]}
        for name in entry["subject"]["policies"]]}
    if wanted.get("publication"):
        form["answer"]["publication"] = wanted["publication"]
for model in ["fixture/one", "fixture/two"]:
    if "reviewer" in form:
        hour = 1 if model == "fixture/one" else 2
        form["reviewer"] |= {"model": model, "started": f"2026-01-01T0{hour}:00:00Z", "ended": f"2026-01-01T0{hour}:01:00Z"}
    done = subprocess.run([BINARY, "fixture", "reviewer", "review"], input=json.dumps(form), text=True)
    if done.returncode or "unfinished" in form:
        sys.exit(done.returncode)
"""


ATTENDANT = """#!/usr/bin/env python3
import pathlib, sys
sys.path.insert(0, HERE)
import clerk_fixture, intake_fixture
if sys.argv[2:] == ["design"]:
    intake_fixture.design_product(pathlib.Path.cwd(), sys.argv[1])
else:
    clerk_fixture.prepare(pathlib.Path(__file__).parent, pathlib.Path.cwd(), sys.argv[1])
"""


def attend(place):
    """Let the steps that read a filed review again file it first, for a run that a test starts with typed results."""
    attendant = Path(place) / "attendant"
    attendant.write_text(ATTENDANT.replace("HERE", repr(str(Path(__file__).parent))))
    attendant.chmod(0o755)


def definitions(place):
    """The workflow definitions beside a program that reads the register of the test, and the environment for both."""
    source = FORMAL.parent
    place = Path(place)
    (place / "definitions/formal/.lake/build/bin").mkdir(parents=True)
    (place / "bin").mkdir()
    for path in source.iterdir():
        if path.suffix == ".yml":
            (place / "definitions" / path.name).write_bytes(path.read_bytes())
        elif path != FORMAL:
            (place / "definitions" / path.name).symlink_to(path)
    for path in FORMAL.iterdir():
        if path.name != ".lake":
            (place / "definitions/formal" / path.name).symlink_to(path)
    (place / "definitions/formal/.lake/build/bin/flow").symlink_to(BINARY)
    program = place / "bin/speckit-flow"
    program.write_text(f'#!/bin/sh\nSPECKIT_DEFINITIONS="{place}/definitions" exec "{BINARY}" speckit "$@"\n')
    program.chmod(0o755)
    return place / "definitions", place / "bin"


def establish(place):
    """Make the register under `place` and return the environment that selects it, with an index of runs of its own.
    Without one, each workflow command of a test reads the shared index of the owner's hosts."""
    place = Path(place)
    for name in ("register/entries", "register/files", "home/.gnupg", "github/dzackgarza"):
        (place / name).mkdir(parents=True)
    keyring = place / "home/.gnupg"
    keyring.chmod(0o700)
    gpg = ["gpg", "--homedir", str(keyring), "--batch", "--quiet"]
    subprocess.run(
        [*gpg, "--passphrase", "", "--quick-gen-key", "Fixture clerk", "ed25519", "sign", "never"],
        check=True,
        capture_output=True,
    )
    exported = subprocess.run([*gpg, "--armor", "--export"], check=True, capture_output=True, text=True)
    (place / "key.asc").write_text(exported.stdout)
    reviewer = place / "reviewer"
    reviewer.write_text(REVIEWER.replace("BINARY", repr(str(BINARY))))
    reviewer.chmod(0o755)
    return {"CLERK_FIXTURE": str(place), "SPECKIT_DB": f"sqlite:///{place}/index.db"}


def answer(place, **wanted):
    (Path(place) / "answer.json").write_text(json.dumps(wanted))


def publish(place, address, body):
    """Give the GitHub of the test an issue comment with `body` at `address`."""
    repository, _, comment = address.removeprefix("https://github.com/").partition("/issues/")
    number, _, reply = comment.partition("#issuecomment-")
    path = Path(place) / f"api/repos/{repository}/issues" / (f"comments/{reply}" if reply else number)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps({"html_url": address, "body": body, "user": {"login": "owner"},
        "updated_at": "2026-01-01T00:00:00Z"}))


def published(place, workspace):
    """Give the GitHub of the test the present commit of the workspace as the default branch of its repository."""
    remote = subprocess.run(["git", "remote", "get-url", "--push", "origin"], cwd=workspace, check=True,
        capture_output=True, text=True).stdout.strip()
    bare = Path(place) / "github" / re.search(r"([\w.-]+/[\w.-]+?)(?:\.git)?$", remote)[1]
    if not bare.exists():
        subprocess.run(["git", "init", "-q", "--bare", "--initial-branch=main", str(bare)], check=True)
    subprocess.run(["git", "push", "-q", "--force", "--no-verify", str(bare), "HEAD:refs/heads/main"], cwd=workspace, check=True)


DESIGN = "# Design\n\nThe fixture has one reader.\n"


def prepare(place, workspace, run, verdict="aligned", text=None):
    """Publish the workspace and set the answer of the reviewer on the documents of a run. A text replaces the design."""
    published(place, workspace)
    path = Path(workspace) / ".specify/workflows/runs" / run / "product-design.md"
    divided = path.with_name("decomposition.md").is_file()
    if text is None and not path.is_file() and (Path(place) / "attendant").is_file():
        text = DESIGN
    if text is not None and not divided:
        path.write_text(text)
    status = "met" if verdict == "aligned" else "unmet"
    read = "decomposition.md" if divided else "product-design.md" if path.is_file() else "spec.md"
    requirement = {"requirement": "One reader", "source": "issue", "status": status, "path": read}
    answer(place, answer={"verdict": verdict, "findings": [], "requirements": [requirement]})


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
    return json.loads(json.loads(base64.urlsafe_b64decode(token))["entry"])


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
    return [json.loads(path.read_text()) for path in sorted((Path(place) / "register/entries").glob("*.json"))]
