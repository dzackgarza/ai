#!/usr/bin/env python3
"""Run an exported Spec Kit file in the real engine and compare each run with the workflow's own runs.

usage: spec_kit.py EXPORT...      EXPORT is a directory that `workflow export` wrote

For each run in EXPORT/runs.json this program starts `specify workflow run` on EXPORT/workflow.yml in an empty
project and gives the answers of that run: at the gates as a person, and in place of the programs and agents. Then it
compares the events that Spec Kit recorded, with their results, and how the run ended.

The exit code is 0 if every run is the same, 1 if one differs, and 2 if the engine could not be run.
"""
import concurrent.futures, copy, json, os, pathlib, pty, re, shutil, subprocess, sys, tempfile

try:
    import yaml
except ImportError:  # Spec Kit's own Python has it.
    command = shutil.which("specify")
    first = pathlib.Path(command).read_text().splitlines()[0] if command else ""
    if not first.startswith("#!") or os.environ.get("WORKFLOW_CHECK_PYTHON"):
        print("`specify` is not on the PATH, or its Python has no yaml", file=sys.stderr)
        sys.exit(2)
    os.environ["WORKFLOW_CHECK_PYTHON"] = "1"
    os.execv(first[2:], [first[2:], *sys.argv])

SPECIFY = shutil.which("specify")
# Stands in for every program and agent: each call takes the next answer.
STUB = """#!/bin/sh
answer=$(head -n 1 "$WORKFLOW_ANSWERS")
[ -n "$answer" ] || { echo "asked for one answer more than the run has" >&2; exit 1; }
sed -i 1d "$WORKFLOW_ANSWERS"
printf 'some words before the answer\\n%s\\n\\n' "$answer"
"""
ENDS = {"finished": "completed", "gave up": "failed", "neither": "completed"}


def every_step(steps):
    for step in steps or []:
        yield step
        for key in ("steps", "then", "else"):
            yield from every_step(step.get(key))


def recorded(sequence, silent, out):
    """The events of a run in order, from the tree in which Spec Kit records it."""
    for spec, node in zip(yaml.safe_load(sequence["source"]) or [], sequence["nodes"]):
        result = (node or {}).get("result")
        children = (node or {}).get("children") or []
        if result and not children and "__" not in spec["id"] and result["type"] in ("gate", "shell", "prompt"):
            output = result.get("output") or {}
            data = output.get("data")
            if result["type"] == "gate":
                answer = output.get("choice")
            elif isinstance(data, dict) and "answer" in data:
                answer = data.get("answer")
            else:
                answer = silent.get(spec["id"]) if "exit_code" in output else None
            out.append([spec["id"], answer])
        for child in children:
            # Spec Kit writes the steps of a loop once, with the first round.
            recorded({"source": child.get("source") or children[0]["source"], "nodes": child["nodes"]}, silent, out)
    return out


def play(document, run, folder):
    """Plays one run of a file. Returns what Spec Kit recorded, and whether a person was asked too often."""
    kinds = {s["id"]: s["type"] for s in every_step(document["steps"])}
    people = [e for e in run["events"] if kinds.get(e[0]) == "gate"]
    others = [e[1] for e in run["events"] if kinds.get(e[0]) != "gate" and e[0] in run["asked"]]
    options = {s["id"]: s["options"] for s in every_step(document["steps"]) if s["type"] == "gate"}
    (folder / "project" / ".specify").mkdir(parents=True)
    (folder / "bin").mkdir()
    for name in {"program"} | {s["integration"] for s in every_step(document["steps"]) if s["type"] == "prompt"}:
        (folder / "bin" / name).write_text(STUB)
        (folder / "bin" / name).chmod(0o755)
    (folder / "answers").write_text("".join(a + "\n" for a in others))
    (folder / "workflow.yml").write_text(yaml.safe_dump(document, sort_keys=False, allow_unicode=True))
    env = {k: v for k, v in os.environ.items() if not k.startswith("SPECKIT_")}
    env |= {"SPECKIT_WORKFLOW_RUN_ID": "replay", "WORKFLOW_ANSWERS": str(folder / "answers"),
            "PATH": f"{folder / 'bin'}{os.pathsep}{env['PATH']}", "TERM": "dumb", "COLUMNS": "200"}
    main, side = pty.openpty()
    process = subprocess.Popen([SPECIFY, "workflow", "run", str(folder / "workflow.yml"),
                                *(word for name in run["inputs"] for word in ("--input", f"{name}=some {name}"))],
                               cwd=folder / "project",
                               stdin=side, stdout=side, stderr=side, env=env, start_new_session=True)
    os.close(side)
    screen, asked, extra = "", 0, None
    while True:
        try:
            part = os.read(main, 65536).decode(errors="replace")
        except OSError:  # the other end is closed
            break
        if not part:
            break
        screen += part
        while asked < len(re.findall(r"Choose \[1-\d+\]", screen)):
            if asked == len(people):
                extra = "asks a person one question more than the run has"
                process.kill()
                break
            step, answer = people[asked]
            os.write(main, f"{options[step].index(answer) + 1}\n".encode())
            asked += 1
        if extra:
            break
    process.wait()
    os.close(main)
    state = folder / "project" / ".specify" / "workflows" / "runs" / "replay" / "state.json"
    if not state.exists():
        raise RuntimeError(f"Spec Kit did not start the run:\n{screen}")
    return json.loads(state.read_text()), extra


def compare(document, run, folder):
    """What is wrong with one run of the export, or None."""
    state, extra = play(document, run, folder)
    got = recorded(state["execution"]["sequence"], run["silent"], [])
    if got != run["events"]:
        k = next((i for i, (a, b) in enumerate(zip(got, run["events"])) if a != b), min(len(got), len(run["events"])))
        show = lambda l: " = ".join(map(str, l[k])) if k < len(l) else "the end"
        return f"event {k + 1} is {show(got)}, and in the workflow it is {show(run['events'])}" + (f" ({extra})" if extra else "")
    if state["status"] != ENDS[run["end"]]:
        return f"the run ends as {state['status']}, and in the workflow it {run['end']}"
    return None


def check(export, pool):
    document = yaml.safe_load((export / "workflow.yml").read_text())
    expected = json.loads((export / "runs.json").read_text())
    wrong = []
    maxima = {s["id"]: s.get("max_iterations") for s in every_step(document["steps"]) if s["type"] == "do-while"}
    if maxima != expected["maxima"]:
        wrong.append(f"the maxima are {maxima}, and in the workflow {expected['maxima']}")
    for step in every_step(document["steps"]):
        if step["type"] == "do-while" and step["id"] in expected["replayed_maxima"] and maxima == expected["maxima"]:
            step["max_iterations"] = expected["replayed_maxima"][step["id"]]
        if "PROGRAM" in step.get("env", {}):
            step["env"]["PROGRAM"] = "program"
        if step["type"] == "shell" and step["id"] in expected["silent"] and step["id"] in expected["asked"]:
            step["run"] = "program > /dev/null || exit 1; echo '{}'"
    with tempfile.TemporaryDirectory() as folder:
        folder = pathlib.Path(folder)
        runs = [run | {key: expected[key] for key in ("asked", "silent", "inputs")} for run in expected["runs"]]
        jobs = []
        for i, run in enumerate(runs):
            (folder / str(i)).mkdir()
            jobs.append(pool.submit(compare, copy.deepcopy(document), run, folder / str(i)))
        for i, job in enumerate(jobs):
            if what := job.result():
                wrong.append(f"run {i + 1} ({runs[i]['why']}): {what}")
    print(f"{'DIFFERS' if wrong else 'the same'}  {export.name}: {len(runs)} runs")
    for line in wrong:
        print("  " + line)
    for line in expected["not_replayed"]:
        print("  not replayed: " + line)
    return not wrong


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    if not SPECIFY:
        print("`specify` is not on the PATH", file=sys.stderr)
        sys.exit(2)
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        try:
            same = [check(pathlib.Path(p).resolve(), pool) for p in sys.argv[1:]]
        except RuntimeError as e:
            print(e, file=sys.stderr)
            sys.exit(2)
    sys.exit(0 if all(same) else 1)


if __name__ == "__main__":
    main()
