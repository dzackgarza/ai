#!/usr/bin/env bash
set -euo pipefail
jar=${1:?supply tla2tools.jar}
root=${2:?supply a temporary directory}
src=${3:-$(dirname "$0")/../openmath-cycle/OrderedSystem.tla}
mkdir -p "$root"
cp "$src" "$root/OrderedSystem.tla"
cd "$root"
for row in normal:0 skip:12 duplicate:12 ghost:12 unchecked:12 premature:12 suppress:13; do
    IFS=: read -r fault expected <<< "$row"
    printf 'CONSTANT Fault = "%s"\nSPECIFICATION Spec\nINVARIANTS HeadOnly NoEarlyExit' "$fault" > "$fault.cfg"
    if [[ $fault != suppress ]]; then printf ' Nonblocking' >> "$fault.cfg"; fi
    printf '\nPROPERTIES EveryRepository Completes\n' >> "$fault.cfg"
    code=0
    java -Xmx512m -XX:+UseParallelGC -cp "$jar" tlc2.TLC -workers 1 -fp 0 -seed 0 \
        -metadir "$fault" -config "$fault.cfg" OrderedSystem.tla > "$fault.log" 2>&1 || code=$?
    echo "$fault exit $code expected $expected"
    if ((code != expected)); then tail -60 "$fault.log"; exit 1; fi
done
