#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
root=$PWD
scratch=$(mktemp -d)
trap 'trash "$scratch"' EXIT
out=${WORKFLOW_TLA_DIR:-$scratch/tla}
mkdir -p "$out"
out=$(cd "$out" && pwd)
lean=${LEAN_BIN:-lean}
parser=${SPECIFY_PYTHON:-$(head -1 "$(command -v specify)" | cut -c3-)}
"$parser" - "$scratch/owners.json" > "$scratch/source.json" <<'PY'
import ast
import json
import re
import sys
from pathlib import Path
from specify_cli.workflows.engine import WorkflowDefinition, validate_workflow

def constants(path, name):
    tree = ast.parse(Path(path).read_text())
    value, = [ast.literal_eval(n.value) for n in tree.body if isinstance(n, ast.Assign)
              and any(isinstance(t, ast.Name) and t.id == name for t in n.targets)]
    return value

def gates(rows):
    for step in rows:
        if step["type"] == "gate":
            yield step["id"]
        for key in ("steps", "then", "else"):
            yield from gates(step.get(key, ()))

owners = constants("../../../scripts/speckit-flow", "IMPLEMENTATION_WORKFLOWS")
routes = constants("../openmath-cycle.py", "RESEARCH_GATES")
tla = Path("../openmath-cycle/Orchestrator.tla").read_text()
source = re.search(r"(?ms)^ResearchGates\s*==\s*\{(.*?)\}", tla)
if not source or set(re.findall(r'<<"([\w-]+)", "([\w-]+)">>', source[1])) != routes:
    raise SystemExit("TLA research routes differ from the native scheduler")
Path(sys.argv[1]).write_text(json.dumps(sorted(owners)))
definitions = []
for path in sorted(Path("..").glob("*.yml")):
    d = WorkflowDefinition.from_yaml(path)
    errors = validate_workflow(d)
    if errors or d.id != path.stem:
        raise SystemExit(f"{path}: {errors or 'workflow ID differs from filename'}")
    definitions.append({"workflow": {"id": d.id}, "inputs": d.inputs, "steps": d.steps})
available = {(d["workflow"]["id"], gate) for d in definitions for gate in gates(d["steps"])}
if not routes or routes - available:
    raise SystemExit(f"Invalid research gates: {routes - available}")
print(json.dumps(definitions))
PY
cp ./*.lean "$scratch/"
cd "$scratch"
export LEAN_PATH="$scratch"
for module in Guards Machine Load Progress Control Joins Obligations; do
    "$lean" -DwarningAsError=true -o "$module.olean" "$module.lean"
done
"$lean" -DwarningAsError=true --run Emit.lean "$out" owners.json <source.json
"$lean" -DwarningAsError=true "$out/NativeWorkflows.lean"
cp "$root"/../allocator/{Allocator,AllocatorProof}.tla .
"${TLAPM:-tlapm}" --nofp AllocatorProof.tla
jar="$HOME/.cache/tla2tools/tla2tools-1.7.4.jar"
echo "936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88  $jar" | sha256sum -c --quiet
cd "$out"
for cfg in W_*_Local.cfg; do
    module=${cfg%_Local.cfg}
    java -Xmx512m -XX:+UseParallelGC -cp "$jar" tlc2.TLC -workers 1 -fp 0 -seed 0 \
        -metadir "$scratch/$module" -config "$cfg" "$module.tla"
done
