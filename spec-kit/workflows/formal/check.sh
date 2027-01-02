#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
root=$PWD
repo=$(cd ../../.. && pwd)
action=${1:-check}
lake build Workflows PolicyCases flow policy stop stop-check flow-check >&2 </dev/null
bun install --cwd "$repo/spec-kit/workflows/clerk" --frozen-lockfile --ignore-scripts >&2 </dev/null
"$PWD/.lake/build/bin/stop-check" "$PWD/.lake/build/bin/stop" >&2
"$PWD/.lake/build/bin/flow-check" "$repo" >&2
flow=$root/.lake/build/bin/flow
if [[ $action == replay ]]; then
    exec "$flow" workflows replay "$repo"
fi
parser=${SPECIFY_PYTHON:-$(head -1 "$(command -v specify)" | cut -c3-)}
scratch=$(mktemp --directory --tmpdir workflow-check.XXXXXXXX)
trap 'rm -r --one-file-system -- "$scratch"' EXIT
export WORKFLOW_TLA_DIR=${WORKFLOW_TLA_DIR:-$scratch/tla}
if [[ $action == generate ]]; then
    "$flow" workflows generate "$repo"
    lake build flow >&2
else
    "$flow" workflows check "$repo"
fi
"$parser" "$repo/scripts/tests/test_native_parser.py"
bash "$root/../invariants/check.sh"
if [[ $action != check ]]; then
    exit 0
fi
cp "$root"/../allocator/{Allocator,AllocatorProof}.tla "$scratch/"
cd "$scratch"
"${TLAPM:-tlapm}" --nofp AllocatorProof.tla 2>&1 | tee proof.log
grep -Eq 'All [1-9][0-9]* obligations proved\.' proof.log
jar="${TLA2TOOLS:-/usr/share/java/tla-toolbox/tla2tools.jar}"
echo "936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88  $jar" | sha256sum -c --quiet
cd "$root"
bash "$root/ordered-model.sh" "$jar" "$scratch/ordered" "$WORKFLOW_TLA_DIR/OrderedSystem.tla"
tests="$root/../../../scripts/tests"
"$parser" "$tests/test_ordered_allocator.py"
"$parser" "$tests/test_openmath_ordered_actions.py"
"$parser" "$tests/test_openmath_cycle_reap.py" WakePolicyTest
"$parser" "$tests/test_cycle_accounting.py"
"$parser" "$tests/test_monitor.py"
cd "$WORKFLOW_TLA_DIR"
for cfg in W_*_Local.cfg; do
    module=${cfg%_Local.cfg}
    java -Xss16m -Xmx512m -XX:+UseParallelGC -cp "$jar" tlc2.TLC -workers 1 -fp 0 -seed 0 \
        -metadir "$scratch/$module" -config "$cfg" "$module.tla"
done
