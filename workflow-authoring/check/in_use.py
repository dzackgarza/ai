#!/usr/bin/env python3
"""Compare an export with a workflow file of this repository that is in use, before the one replaces the other.

usage: in_use.py EXPORT FILE      EXPORT is a directory that `workflow export` wrote, FILE a file in spec-kit/workflows

Every run in EXPORT/runs.json is played through both files in the real engine, with a stand-in for the program `flow`
that the files call. The two have to ask the same questions in the same order, call `flow` with the same arguments and
the same variables, fail with the same message and end the same way. Steps with the same name have to agree in their
options, input, time limit and kind of output. What only one of the files has is listed, and so are different questions.

The exit code is 0 if the two do the same, 1 if they differ, and 2 if the engine could not be run.
"""
import concurrent.futures, copy, json, os, pathlib, sys, tempfile
import spec_kit
from spec_kit import every_step, recorded, yaml

FLOW = "formal/.lake/build/bin/flow"
VARIABLES = ("SPECKIT_GIT_RUN", "SPECKIT_GIT_STEP", "GUARANTEES")
STAND_IN = f"""#!{sys.executable}
import json, os, sys
with open(os.environ["WORKFLOW_ANSWERS"], "a") as log:
    print(json.dumps([sys.argv[1:], {{k: os.environ.get(k) for k in {VARIABLES}}}]), file=log)
print("{{}}")
"""
LEAVES = ("gate", "shell", "prompt")


def leaves(document):
    return {s["id"]: s for s in every_step(document["steps"]) if s["type"] in LEAVES and "__" not in s["id"]}


def does(document, run, shared, folder):
    (folder / FLOW).parent.mkdir(parents=True)
    (folder / FLOW).write_text(STAND_IN)
    (folder / FLOW).chmod(0o755)
    state, extra = spec_kit.play(document, run, folder)
    events = [e for e in recorded(state["execution"]["sequence"], run["silent"], []) if e[0] in shared]
    last = state["step_results"].get(events[-1][0], {}).get("output") or {} if events else {}
    return {"steps": events, "calls": (folder / "answers").read_text().splitlines(), "end": state["status"],
            "message": last.get("stderr"), "asked too often": extra}


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    export = pathlib.Path(sys.argv[1])
    files = [yaml.safe_load(p.read_text()) for p in (export / "workflow.yml", pathlib.Path(sys.argv[2]))]
    expected = json.loads((export / "runs.json").read_text())
    new, old = map(leaves, files)
    shared, wrong = new.keys() & old.keys(), []
    for name, here, there in (("export", new, old), ("file in use", old, new)):
        print(f"only in the {name}: {', '.join(k for k in here if k not in there) or 'nothing'}")
    settings = {"type": None, "options": None, "on_reject": None, "verdict_input": None, "timeout": 300,
                "output_format": None}
    for step in (s for s in new if s in shared):
        for key, default in settings.items():
            a, b = (d[step].get(key, default) for d in (new, old))
            if a != b:
                wrong.append(f"{step}: `{key}` is {a}, and {b} in the file in use")
    for key in ("inputs",):
        a, b = (d[key] for d in files)
        wrong += [f"input {k}: {a.get(k)}, and {b.get(k)} in the file in use" for k in sorted(a.keys() | b.keys())
                  if a.get(k) != b.get(k)]
    maxima = [sorted(s["max_iterations"] for s in every_step(d["steps"]) if s["type"] == "do-while") for d in files]
    if maxima[0] != maxima[1]:
        wrong.append(f"the maxima of the loops are {maxima[0]}, and {maxima[1]} in the file in use")
    words = [s for s in new if s in shared and new[s].get("message") != old[s].get("message")]
    print(f"another question: {', '.join(words) or 'nowhere'}")
    replayed = max(expected["replayed_maxima"].values(), default=None)
    for document in files:
        for step in every_step(document["steps"]):
            if step["type"] == "do-while" and replayed:
                step["max_iterations"] = min(step["max_iterations"], replayed)
    with tempfile.TemporaryDirectory() as folder, concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        jobs = []
        for i, run in enumerate(expected["runs"]):
            run = run | {"asked": [], "silent": expected["silent"], "inputs": expected["inputs"]}
            pair = []
            for which, document in zip(("new", "old"), files):
                place = pathlib.Path(folder) / str(i) / which
                place.mkdir(parents=True)
                pair.append(pool.submit(does, copy.deepcopy(document), run, shared, place))
            jobs.append(pair)
        try:
            for i, (a, b) in enumerate(jobs):
                a, b = a.result(), b.result()
                wrong += [f"run {i + 1}, {key}: {a[key]}\n      in the file in use: {b[key]}" for key in a if a[key] != b[key]]
                calls = calls + len(a["calls"]) if i else len(a["calls"])
        except RuntimeError as e:
            print(e, file=sys.stderr)
            sys.exit(2)
    print(f"{'DIFFERS' if wrong else 'the same'}: {len(jobs)} runs with {calls} calls of `flow`")
    for line in wrong:
        print("  " + line)
    sys.exit(1 if wrong else 0)


main()
