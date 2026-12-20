import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
NATIVE = ROOT.parent
REPO = NATIVE.parents[1]
FLOW = REPO / "scripts/speckit-flow"
CYCLE = NATIVE / "openmath-cycle.py"
MODEL = NATIVE / "openmath-cycle/Orchestrator.tla"
MANIFEST = ROOT / "manifest.json"
SOURCES = ROOT / "Definitions"
EXTENSIONS = ROOT / "Extensions"
PACKAGE = Path("extensions/mathematical-research/workflows")
VENDOR = REPO / ".specify/workflows/speckit/workflow.yml"


def installations():
    return {p for d in (REPO / "spec-kit" / PACKAGE, REPO / ".specify" / PACKAGE)
            for glob in ("*.yml", "*.yaml") for p in d.glob(glob)} | {
        p for glob in ("*/workflow.yml", "*/workflow.yaml")
        for p in (REPO / ".specify/workflows").glob(glob)}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def fail(message):
    raise SystemExit(message)


def sources():
    paths = [*ROOT.glob("*.lean"), *SOURCES.glob("*.lean"), *EXTENSIONS.glob("*.lean"), ROOT / "lean-toolchain", ROOT / "build.py", ROOT / "check.sh", ROOT / "ordered-model.sh"]
    return {p.relative_to(ROOT).as_posix(): digest(p.read_bytes()) for p in sorted(paths)}


def validate_manifest():
    manifest = json.loads(MANIFEST.read_text())
    if sources() != manifest["sources"]:
        fail("Lean source differs from the verified release. Run just generate-workflows.")
    native = {p.name: digest(p.read_bytes()) for ext in ("*.yml", "*.yaml") for p in NATIVE.glob(ext)}
    if native != manifest["native"]:
        fail("Shared YAML differs from the compiled definitions. Run just generate-workflows.")
    installed = {p.relative_to(REPO).as_posix(): digest(p.read_bytes()) for p in installations()}
    if manifest["installed"] != installed:
        fail("Installed or extension workflow differs from verified catalog.")
    for relative, expected in (manifest["generated"] | manifest["adapters"]).items():
        if digest((REPO / relative).read_bytes()) != expected:
            fail(f"Generated artifact differs in {relative}")
    for relative, expected in manifest["sections"].items():
        p = REPO / relative
        if digest(current_section(p).encode()) != expected:
            fail(f"Generated declarations differ in {relative}")


def compile_sources(scratch, replay):
    mods = sorted(p.stem for p in SOURCES.glob("*.lean"))
    extensions = sorted(p.stem for p in EXTENSIONS.glob("*.lean"))
    if not mods or not extensions or any(not re.fullmatch("[A-Z][A-Za-z0-9]*", name) for name in mods+extensions):
        fail("Expected UpperCamelCase Lean modules in Definitions")
    lean = shutil.which(os.environ.get("LEAN_BIN", "lean"))
    if not lean:
        fail("Set LEAN_BIN to the Lean executable for formal/lean-toolchain")
    (scratch / "lean-toolchain").write_bytes((ROOT / "lean-toolchain").read_bytes())
    import yaml
    out = scratch / "out"
    out.mkdir(exist_ok=True)
    (scratch / "upstream.json").write_text(json.dumps(yaml.safe_load(VENDOR.read_bytes())))
    env = dict(os.environ, LEAN_PATH=os.pathsep.join([str(scratch), str(out)]))
    def run(*flags, **kw):
        subprocess.run([lean, "-DwarningAsError=true", "-s65536", *flags],
                       cwd=scratch, env=env, check=True, **kw)
    for key in sources():
        if not key.endswith(".lean"):
            continue
        p = scratch / key
        p.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / key, p)
    core = ("Guards", "Machine", "Author", "Progress", "Control", "Joins", "Obligations",
            "FlowProof", "Execution", "Management", "Fleet", "Refinement", "Load",
            "Completion", "Evidence", "Ordered", "Supervision", "Recovery", "System", "SystemModel", "Discharge", "Cycle", "Extension", "Expressions", "Replay", "ExtensionChecks", "Fan", "Lower",
            "Upstream")
    linked = ("Handoffs", "Assurance", "Emit")
    if set(core + linked) | {"Regression"} != {p.stem for p in ROOT.glob("*.lean")}:
        fail("Unregistered Lean proof module in formal/")
    for name in (*core, *(f"Definitions/{m}" for m in mods), *(f"Extensions/{m}" for m in extensions), *linked):
        run("-o", name + ".olean", name + ".lean", stdout=sys.stderr)
    script = scratch / "Main.lean"
    args = ",\n".join(f'  ("{m}", OpenMath.Definitions.{m}.workflow)' for m in mods)
    extra = ",\n".join(f'  ("{m}", OpenMath.Extensions.{m}.program)' for m in extensions)
    script.write_text("import Emit\nimport Replay\n" + "".join(f"import Definitions.{m}\n" for m in mods)
                      + "".join(f"import Extensions.{m}\n" for m in extensions)
                      + "\ndef catalog : List (String × OpenMath.Workflow) := [\n" + args + "]\n"
                      + "def extra : List (String × OpenMath.Extension.Program) := [\n" + extra + "]\n"
                      + 'def main (args : List String) : IO Unit := do\n'
                      + '  let vendor ← IO.ofExcept (Lean.Json.parse (← IO.FS.readFile "upstream.json"))\n'
                      + '  let others ← IO.ofExcept (lowerOthers extra vendor)\n'
                      + '  if args.isEmpty then OpenMath.replayMain ((catalog ++ others).map Prod.snd) []\n'
                      + '  else compileWorkflows catalog extra others args.head!\n')
    if replay:
        run("--run", "Main.lean")
        return
    run("--run", "Main.lean", str(out))
    run("-R", "out", "-o", "out/Auxiliary.olean", "out/Auxiliary.lean")
    bridge = scratch / "Agreement.lean"
    bridge.write_text('import Auxiliary\n' + script.read_text().split("def main (args")[0]
                      + 'def main : IO Unit := do\n'
                      + '  let vendor ← IO.ofExcept (Lean.Json.parse (← IO.FS.readFile "upstream.json"))\n'
                      + '  let others ← IO.ofExcept (lowerOthers extra vendor)\n'
                      + '  unless reprStr (others.map Prod.snd) == reprStr Auxiliary.workflows do\n'
                      + '    throw (IO.userError "lowered programs disagree with certificate subjects")\n')
    run("--run", "Agreement.lean")
    run("out/NativeWorkflows.lean")
    for name in [*mods, "UpstreamSpeckit", *("Mr" + m for m in extensions)]:
        run(f"out/Certificate{name}.lean")
    run("--run", "Regression.lean")
    return out


def current_section(path):
    source = path.read_text()
    start, end = {
        FLOW: ("WORKFLOW_DIGESTS =", "WORKFLOWS = {name:"),
        CYCLE: ("RESEARCH =", "MAINTENANCE ="),
        MODEL: ("ResearchGates ==", "ResearchFact(g) =="),
    }[path]
    a = source.index(start)
    b = source.index(end, a + len(start))
    return source[a:b]


def pyset(items):
    if not items:
        return "set()"
    return "{" + ", ".join(json.dumps(x) for x in sorted(items)) + "}"


def sections(rows, native, policy):
    by_id = {w["document"]["workflow"]["id"]: w for w in rows}
    prose = pyset(k for k, w in by_id.items() if w["prose"])
    research = pyset(k for k, w in by_id.items() if w["research"])
    guarded = "".join(f'    "{k}": {pyset(w["guarded"])},\n' for k,w in by_id.items() if w["guarded"])
    exhaust = pyset({x for w in rows for x in w["exhaustion"]})
    routes = [(k, step) for k, w in by_id.items() for step in w["recovery"]]
    digests = {k: digest(native[NATIVE / (k + ".yml")]) for k in by_id}
    table = json.dumps(digests, indent=4, sort_keys=True)
    params = {k: {name: w["document"]["inputs"][name] for name in w["parameters"]}
              for k,w in by_id.items() if w["parameters"]}
    flow = (f"WORKFLOW_DIGESTS = {table}\nWORKFLOW_PARAMETERS = {params!r}\nPROSE_WORKFLOWS = {prose}\n"
            + "GUARDED_STEPS = {\n" + guarded + "}\n" + f"EXHAUSTION_STEPS = {exhaust}\n")
    pairs = "".join(f'    ("{k}", "{step}"),\n' for k,step in routes)
    cycle = f"RESEARCH = {research}\nRESEARCH_GATES = " + ("{\n" + pairs + "}\n" if pairs else "set()\n")
    cycle += "\n\n" + policy.strip() + "\n\n\n"
    tla = "ResearchGates == {" + ",\n                  ".join(f'<<"{k}", "{step}">>' for k,step in routes) + "}\n\n"
    return {FLOW: flow, CYCLE: cycle, MODEL: tla}


def validate_programs(name, steps):
    """The native schema treats scripts as strings. Parse them without execution."""
    for step in steps:
        for branch in ("then", "else", "steps"):
            validate_programs(name, step.get(branch, []))
        if step.get("type") != "shell":
            continue
        src = step["run"]
        label = f"{name}/{step['id']}"
        result = subprocess.run(["bash", "--noprofile", "--norc", "-n"], input=src,
                                env={"PATH": os.environ["PATH"]}, text=True,
                                capture_output=True, timeout=10)
        if result.returncode or result.stderr:
            fail(f"Shell syntax in {label}: {result.stderr}")
        for here in re.finditer(r"""(?m)^.*?\bpython(?:3)?\s+-\s+<<['"]?(\w+)['"]?[ \t]*\n""", src):
            body, marker, tail = src[here.end():].partition("\n" + here[1])
            if not marker or (tail and not tail.startswith("\n")):
                fail(f"Invalid Python heredoc in {label}")
            compile(body + "\n", label, "exec", dont_inherit=True)


def render(row):
    import yaml
    class Native(yaml.SafeDumper):
        pass
    def text(dumper, s):
        return dumper.represent_scalar("tag:yaml.org,2002:str", s, style="|" if "\n" in s else None)
    Native.add_representer(str, text)
    keys = ("schema_version", "workflow", "requires", "inputs", "steps",
            "id", "name", "version", "description", "type", "required", "enum", "default",
            "verdict_input", "message", "options", "on_reject", "condition", "max_iterations",
            "then", "else", "strict", "timeout", "output_format", "env", "run")
    def order(value, parent=""):
        if isinstance(value, list):
            return [order(v) for v in value]
        if isinstance(value, dict):
            names = row["inputOrder"] if parent == "inputs" else sorted(value, key=lambda k: keys.index(k) if k in keys else len(keys))
            return {k: order(value[k], k) for k in names}
        return value
    doc = row["document"]
    validate_programs(doc["workflow"]["id"], doc["steps"])
    output = yaml.dump(order(doc), Dumper=Native, allow_unicode=True, width=110, sort_keys=False)
    if yaml.safe_load(output) != doc:
        fail(f"YAML round trip failed for {doc['workflow']['id']}")
    return output.encode()


def native_validate(out):
    from specify_cli.workflows.engine import WorkflowDefinition, validate_workflow
    docs = [r["document"] for r in json.loads((out / "catalog.json").read_text())]
    docs.extend(json.loads((out / "extension.json").read_text()))
    for doc in docs:
        name = doc["workflow"]["id"]
        d = WorkflowDefinition.from_yaml(out / (name + ".yml"))
        errors = validate_workflow(d)
        if errors or (d.id, d.inputs, d.steps) != (name, doc["inputs"], doc["steps"]):
            fail(f"Native parser disagreement for {name}: {errors}")
    vendor = WorkflowDefinition.from_yaml(VENDOR)
    if vendor.id != "speckit" or validate_workflow(vendor):
        fail("Cannot validate installed upstream workflow")


def generate(out):
    import yaml
    rows = json.loads((out / "catalog.json").read_text())
    native = {NATIVE / (r["document"]["workflow"]["id"] + ".yml"): render(r) for r in rows}
    for path, data in native.items():
        (out / path.name).write_bytes(data)
    installed = {VENDOR: VENDOR.read_bytes()}
    for doc in json.loads((out / "extension.json").read_text()):
        name = doc["workflow"]["id"]
        if not re.fullmatch(r"mr-[a-z][a-z0-9-]*", name):
            fail(f"Invalid extension ID {name}")
        validate_programs(name, doc["steps"])
        rel = PACKAGE / (name[3:] + ".yml")
        source = REPO / "spec-kit" / rel
        data = source.read_bytes() if source.exists() else b""
        if yaml.safe_load(data) != doc:
            data = yaml.safe_dump(doc, allow_unicode=True, width=110, sort_keys=False).encode()
        if yaml.safe_load(data) != doc:
            fail(f"Extension round trip failed for {name}")
        (out / (name + ".yml")).write_bytes(data)
        for target in [source, REPO / ".specify" / rel, REPO / ".specify/workflows" / name / "workflow.yml"]:
            installed[target] = data
    extra = installations() - installed.keys()
    if extra:
        fail("Unregistered workflow installation " + ", ".join(str(x) for x in extra))
    pieces = sections(rows, native, (out / "policy.py").read_text())
    outputs = {
        NATIVE / "ordered_head.py": (out / "ordered_head.py").read_bytes(),
        MODEL.parent / "OrderedSystem.tla": (out / "OrderedSystem.tla").read_bytes(),
        ROOT / "Assurance.md": (out / "Assurance.md").read_bytes(),
    }
    files = {**native, **installed, **outputs}
    for path, s in pieces.items():
        files[path] = path.read_text().replace(current_section(path), s, 1).encode()
    checked = [CYCLE, FLOW, NATIVE / "task_graph.py", NATIVE / "git-stage.py",
               NATIVE / "research-review.py", REPO / "scripts/openmath-cycle-reap", REPO / "scripts/openmath-lanes",
               NATIVE / "allocator/Allocator.tla", NATIVE / "allocator/AllocatorProof.tla"]
    manifest = dict(sources=sources(),
                    adapters={p.relative_to(REPO).as_posix(): digest(files[p] if p in files else p.read_bytes())
                              for p in checked},
                    generated={p.relative_to(REPO).as_posix(): digest(data) for p, data in outputs.items()}, installed={p.relative_to(REPO).as_posix(): digest(data) for p, data in installed.items()},
                    native={p.name: digest(data) for p, data in native.items()},
                    sections={p.relative_to(REPO).as_posix(): digest(s.encode()) for p, s in pieces.items()})
    files[MANIFEST] = (json.dumps(manifest, indent=2, sort_keys=True) + "\n").encode()
    return files


def publish(files, write):
    extra = {p for ext in ("*.yml","*.yaml") for p in NATIVE.glob(ext)} - files.keys()
    if extra:
        fail("Unregistered native definitions: " + ", ".join(sorted(p.name for p in extra)))
    changed = [p for p,b in files.items() if not p.is_file() or p.read_bytes() != b]
    if not write and changed:
        fail("Run just generate-workflows. Drift in " + ", ".join(p.name for p in changed))
    for path in changed:
        path.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
            tmp.write(files[path])
        target = Path(tmp.name)
        target.chmod(path.stat().st_mode & 0o777 if path.exists() else 0o644)
        target.replace(path)
    validate_manifest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=("generate","check","verify","replay"))
    args = parser.parse_args()
    if args.action == "verify":
        validate_manifest()
        return
    with tempfile.TemporaryDirectory() as d:
        scratch = Path(d)
        before = sources()
        out = compile_sources(scratch, args.action == "replay")
        if out is None:
            return
        if sources() != before:
            fail("Workflow source changed during compilation")
        files = generate(out)
        native_validate(out)
        publish(files, args.action == "generate")
        if dest := os.environ.get("WORKFLOW_TLA_DIR"):
            shutil.copytree(out, dest, dirs_exist_ok=True, ignore=shutil.ignore_patterns("*.olean"))


if __name__ == "__main__":
    main()
