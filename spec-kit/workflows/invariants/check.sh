#!/usr/bin/env bash
# Build the goals and proofs, then check that each entry marked proved cites a proof about the
# running program. With identifiers, build and check these entries only.
set -euo pipefail
cd "$(dirname "$0")"
repo=$(cd ../../.. && pwd)
if (($# == 0)); then
    lake build >&2
    lake env lean CoverageTests.lean
else
    targets=(Goals Coverage)
    for id in "$@"; do
        for kind in Invariants Cases; do
            [[ ! -f "$kind/${id//-/_}.lean" ]] || targets+=("$kind.${id//-/_}")
        done
    done
    lake build "${targets[@]}" workflows/Flow workflows/Assurance >&2
fi
exec lake env lean --run Check.lean "$repo" "$@"
