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
"$parser" - > "$scratch/source.json" <<'PY'
import json
from pathlib import Path
from specify_cli.workflows.engine import WorkflowDefinition, validate_workflow
definitions = []
for path in sorted(Path("..").glob("*.yml")):
    d = WorkflowDefinition.from_yaml(path)
    errors = validate_workflow(d)
    if errors or d.id != path.stem:
        raise SystemExit(f"{path}: {errors or 'workflow ID differs from filename'}")
    definitions.append({"workflow": {"id": d.id}, "inputs": d.inputs, "steps": d.steps})
print(json.dumps(definitions))
PY
cp ./*.lean "$scratch/"
cd "$scratch"
export LEAN_PATH="$scratch"
for module in Guards Machine Load Progress Control Obligations; do
    "$lean" -DwarningAsError=true -o "$module.olean" "$module.lean"
done
"$lean" -DwarningAsError=true --run Emit.lean "$out" <source.json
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
