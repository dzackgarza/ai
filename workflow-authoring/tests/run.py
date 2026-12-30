#!/usr/bin/env python3
"""The checks of this package. They take part in no other check of the repository.

usage: run.py [TLA2TOOLS_JAR]      needs `lake` and `specify` on the PATH; without the jar, TLC is not asked

Lean:      a wrong text gets its message (language.lean), and each report is the one worked out by hand (expected.txt).
Spec Kit:  each export runs in the real engine as the workflow does, and a damaged export is caught. Texts reach a
           program and an agent unchanged, an undeclared answer ends the run, and a paused run can be resumed.
In use:    the export of writing and the file that is in use do the same, and a difference is caught.
README:    its example is audited, exported and run as it is written there.
TLC:       each verdict is confirmed, and a damaged module is caught.
"""
import hashlib, json, os, pathlib, re, shutil, subprocess, sys, tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
JAR = pathlib.Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else None
SAYS = {"satisfied": "yes", "NOT satisfied": "NO", "does not apply": "n/a", "not finished": "not finished"}
failed = []


def result(what, ok, detail=""):
    print(f"{'ok    ' if ok else 'FAILED'}  {what}", flush=True)
    if not ok:
        failed.append(what)
        print("        " + detail.strip().replace("\n", "\n        "))


def call(*command, **options):
    p = subprocess.run([str(c) for c in command], text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                       stdin=subprocess.DEVNULL, **{"cwd": ROOT, **options})
    return p.returncode, p.stdout


def lean(out):
    code, text = call("lake", "build", "WorkflowTool", "workflow")
    result("the package builds", code == 0, text)
    if code:
        sys.exit(1)
    code, text = call("lake", "env", "lean", "tests/language.lean")
    result("wrong texts get their messages", code == 0, text)
    rows = [l.split() for l in (ROOT / "tests" / "expected.txt").read_text().splitlines() if l and l[0] != "#"]
    laws, expected = rows[0][1:], {r[0]: dict(zip(rows[0][1:], r[1:])) for r in rows[1:]}
    files = [*sorted((ROOT / "workflows").glob("*.lean")), ROOT / "tests" / "cases.lean"]
    for file in files:
        code, text = call("lake", "exe", "workflow", "export", file, out)
        result(f"{file.name} is exported", code == 0, text)
    reports = {}
    for folder in sorted(out.iterdir()):
        lines = (folder / "report.txt").read_text().splitlines()
        reports[folder.name] = {law: SAYS[words] for line in lines for words in SAYS for law in laws
                                if line.startswith(f"  {words:15} {law} ")}
    for name in sorted(expected | reports):
        got, want = reports.get(name), expected.get(name)
        result(f"the report of {name}", got == want, f"the report says {got}, expected.txt says {want}")
    # a question without an answer is no verdict
    code, text = call("lake", "exe", "workflow", "audit", files[0], "--seconds", "0")
    result("without time, every verdict is \"not finished\"",
           code == 0 and all(f"  not finished    {law} " in text for law in laws) and "satisfied" not in text, text)
    return sorted(out.iterdir())


# Each damage leaves a file that Spec Kit runs without a complaint. (what, export, [(text, instead), ...])
DAMAGES = [
    ("two results are swapped in the condition of a loop", "design_review",
     [("condition: \"{{ not (steps.review.output.choice == 'approve') }}\"\n    steps:",
       "condition: \"{{ not (steps.review.output.choice == 'reject') }}\"\n    steps:")]),
    ("two results are swapped in the condition of a branch", "early_end",
     [("review.output.choice == 'hopeless'", "review.output.choice == 'fine'")]),
    ("the maximum of a loop is dropped", "design_review", [("    max_iterations: 3\n", "")]),
    ("the maximum of a loop is changed", "design_review", [("max_iterations: 3", "max_iterations: 4")]),
    ("one \"and\" becomes \"or\"", "panel", [("== 'pass') and (", "== 'pass') or (")]),
    ("a condition reads another step", "panel_or", [("steps.sec.output", "steps.sp.output")]),
    ("nothing guards the steps after an early finish", "panel_or", [("steps.finish.output.exit_code == 0", "steps.finish.output.exit_code == 7")]),
    ("two steps change places", "panel",
     [("- id: \"sec\"", "- id: \"?\""), ("- id: \"sp\"", "- id: \"sec\""), ("- id: \"?\"", "- id: \"sp\"")]),
    ("giving up no longer ends the run", "early_end", [("echo gave up; exit 1", "echo gave up")]),
    ("the second item of a list is always there", "tasks",
     [("task-2-is-there-one.output.choice == 'yes'", "task-2-is-there-one.output.choice != 'maybe'")]),
]
MODULE_DAMAGES = [
    ("a rejection is written down as an acceptance", "design_review", "accepts |-> {\"approve\"}", "accepts |-> {\"reject\"}"),
]


def damaged(export, file, changes, into):
    copy = into / export.name
    shutil.copytree(export, copy)
    path = copy / file
    text = path.read_text()
    for old, new in changes:
        if old not in text:
            raise SystemExit(f"{export.name}/{file} no longer contains {old!r}: adapt the damage")
        text = text.replace(old, new, 1)
    path.write_text(text)
    return copy


def spec_kit(exports, folder):
    code, text = call(sys.executable, "check/spec_kit.py", *exports)
    result(f"all {len(exports)} exports run in Spec Kit as the workflows do", code == 0, text)
    for i, (what, name, changes) in enumerate(DAMAGES):
        copy = damaged(next(e for e in exports if e.name == name), "workflow.yml", changes, folder / str(i))
        code, text = call(sys.executable, "check/spec_kit.py", copy)
        result(f"caught: {what}", code == 1 and text.startswith("DIFFERS"), text)


def in_use(exports, folder):
    """The workflow for prose, and the file from which it was taken."""
    export, file = next(e for e in exports if e.name == "writing"), ROOT.parent / "spec-kit" / "workflows" / "writing.yml"
    code, text = call(sys.executable, "check/in_use.py", export, file)
    result("the export of writing does what the file in use does", code == 0, text)
    folder.mkdir()
    old, new = "SPECKIT_GIT_STEP: git-push-write", "SPECKIT_GIT_STEP: git-commit-write"
    text = file.read_text()
    if old not in text:
        raise SystemExit(f"{file.name} no longer contains {old!r}: adapt the damage")
    (folder / "writing.yml").write_text(text.replace(old, new))
    code, text = call(sys.executable, "check/in_use.py", export, folder / "writing.yml")
    result("caught: a program is told another step", code == 1 and "calls:" in text, text)


# Written by hand from tests/cases.lean: what the two agents of mixed_team are called with.
CALLS = [
    ["-p", "draft. writer: write report (out dir/it's a {{ report }}.md).\n"
           "Use {{ inputs.name }} and \"quotes\", a \\ backslash, $HOME, `ls`, 'single', # hash: colon, {% x %}, ü 数 😀.\n"
           "A second line, and }} too.", "--model", "some {{ model }}"],
    ["exec", "read. reader: judge report (out dir/it's a {{ report }}.md).\n- yes: {{ steps.draft.output }}\n"
             "End your answer with a line that holds only one of these words: yes, no, unclear"],
]
AGENT = f"""#!{sys.executable}
import hashlib, json, os, sys
with open(os.environ["LOG"], "a") as log:
    print(json.dumps(sys.argv[1:]), file=log)
print("I wonder what to say.\\n" + os.environ["SAYS"] + "\\n")
"""


def engine(exports, folder):
    """Without a stand-in for the programs, and with nobody at the terminal."""
    export = next(e for e in exports if e.name == "mixed_team") / "workflow.yml"
    (folder / "bin").mkdir(parents=True)
    for name in ("claude", "codex"):
        (folder / "bin" / name).write_text(AGENT)
        (folder / "bin" / name).chmod(0o755)
    env = {k: v for k, v in os.environ.items() if not k.startswith("SPECKIT_")}
    env |= {"PATH": f"{folder / 'bin'}{os.pathsep}{env['PATH']}", "LOG": str(folder / "log"),
            "SPECKIT_WORKFLOW_RUN_ID": "one"}
    project = folder / "project"
    (project / ".specify").mkdir(parents=True)
    (project / "out dir").mkdir()
    (project / "out dir" / "it's a {{ report }}.md").write_text("a report\n")
    state = lambda run: json.loads((project / ".specify" / "workflows" / "runs" / run / "state.json").read_text())
    _, text = call("specify", "workflow", "run", export, cwd=project, env=env | {"SAYS": "yes"})
    result("a run without a terminal waits at the first question to a person", state("one")["status"] == "paused", text)
    calls = [json.loads(l) for l in (folder / "log").read_text().splitlines()]
    result("texts reach the agents unchanged", calls == CALLS, json.dumps(calls, indent=1))
    steps = state("one")["step_results"]
    result("a program is run as it is written", steps["tests"]["output"]["data"] == {"answer": "pass"}, text)
    digest = steps["tests__digest"]["output"]["stdout"]
    result("the digest is that of the file", digest.startswith(hashlib.sha256(b"a report\n").hexdigest()), digest)
    _, text = call("specify", "workflow", "resume", "one", "--input", "ask_result=later", cwd=project, env=env)
    result("a paused run goes on with the answer", state("one")["status"] == "completed", text)
    _, text = call("specify", "workflow", "run", export, cwd=project,
                   env=env | {"SAYS": "perhaps", "SPECKIT_WORKFLOW_RUN_ID": "two"})
    result("an answer that is not declared ends the run as failed",
           state("two")["status"] == "failed" and "none of the declared results" in json.dumps(state("two")), text)


def bindings(exports, folder):
    """What the binding of failed_change adds, in the engine. The agent says that it did not finish."""
    export = next(e for e in exports if e.name == "failed_change") / "workflow.yml"
    (folder / "bin").mkdir(parents=True)
    (folder / "bin" / "claude").write_text(AGENT)
    (folder / "bin" / "claude").chmod(0o755)
    env = {k: v for k, v in os.environ.items() if not k.startswith("SPECKIT_")}
    env |= {"PATH": f"{folder / 'bin'}{os.pathsep}{env['PATH']}", "LOG": str(folder / "log"), "SAYS": "not_done",
            "SPECKIT_WORKFLOW_RUN_ID": "one"}
    (folder / ".specify").mkdir()
    state = lambda: json.loads((folder / ".specify" / "workflows" / "runs" / "one" / "state.json").read_text())
    answer = lambda given: call("specify", "workflow", "resume", "one", "--input", given, cwd=folder, env=env)
    _, text = call("specify", "workflow", "run", export, "--input", "request=a $HOME 'request'", "--input", "topic=x",
                   cwd=folder, env=env)
    steps = state()["step_results"]
    result("a step has a program of its own, and its output is kept",
           steps["draft"]["output"]["data"] == {"made": "draft", "in": "one"}, text)
    result("a document that is an input is read as it was given",
           steps["request-is-given"]["output"]["stdout"].strip() == "a $HOME 'request'"
           and "request: a $HOME 'request'\n" in steps["review"]["output"]["message"], text)
    _, text = answer("review_result=reject")
    result("`reject` keeps the question open", state()["status"] == "paused" and state()["current_step_id"] == "review", text)
    _, text = answer("review_result=refuse")
    result("an attempt that did not succeed is an answer", state()["step_results"]["amend"]["output"]["data"]
           == {"answer": "not_done"} and state()["current_step_id"] == "ship", text)
    _, text = answer("ship_result=late")
    result("giving up says why", state()["status"] == "failed" and state()["step_results"]["not-sent"]["output"]["stderr"]
           == "It is 'lost' or \"late\", {{ inputs.name }} $HOME\n", text + json.dumps(state()["step_results"].get("not-sent")))


def readme(folder):
    """The example, block by block, in a directory of its own instead of /tmp."""
    folder.mkdir()
    text = (ROOT / "README.md").read_text().split("## From a file to a finished run")[1].split("\n## ")[0]
    text = text.replace("/tmp/", f"{folder}/").replace("$PWD/out/", f"{folder}/out/")
    blocks = re.findall(r"^```(\w+)\n(.*?)^```", text, re.S | re.M)
    source, says = (next(b for l, b in blocks if l == language) for language in ("lean", "text"))
    (folder / "release_note.lean").write_text(source)
    code, got = call("lake", "exe", "workflow", "export", folder / "release_note.lean", folder / "out")
    result("README: the report of the example", code == 0 and says.strip() in got, got)
    run = next(b for l, b in blocks if "workflow run" in b) + next(b for l, b in blocks if "workflow resume" in b)
    code, got = call("bash", "-ec", run)
    result("README: the example runs to its end", code == 0 and "Status: completed" in got, got)


def tlc(exports, folder):
    code, text = call(sys.executable, "check/tla.py", JAR, *exports)
    result("TLC confirms every verdict", code == 0, text)
    for i, (what, name, old, new) in enumerate(MODULE_DAMAGES):
        copy = damaged(next(e for e in exports if e.name == name), f"tla/{name}.tla", [(old, new)], folder / str(i))
        code, text = call(sys.executable, "check/tla.py", JAR, copy)
        result(f"caught: {what}", code == 1 and "DIFFERS" in text, text)


def main():
    with tempfile.TemporaryDirectory() as folder:
        folder = pathlib.Path(folder)
        exports = lean(folder / "exports")
        spec_kit(exports, folder / "damaged")
        in_use(exports, folder / "in_use")
        engine(exports, folder / "engine")
        bindings(exports, folder / "bindings")
        readme(folder / "readme")
        if JAR:
            tlc(exports, folder / "modules")
    print(f"{len(failed)} failed" if failed else "all as expected")
    sys.exit(1 if failed else 0)


main()
