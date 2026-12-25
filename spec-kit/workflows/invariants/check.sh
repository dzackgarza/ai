#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
repo=$(cd ../../.. && pwd)
proofs=(workflows/UnitLifeProof workflows/PublishProof workflows/TurnProof)
if (($# == 0)); then
    lake build >&2
    lake build "${proofs[@]}" >&2
    lake env lean CoverageTests.lean
else
    targets=(Goals Coverage)
    for id in "$@"; do
        for kind in Invariants Cases; do
            [[ ! -f "$kind/${id//-/_}.lean" ]] || targets+=("$kind.${id//-/_}")
        done
    done
    lake build "${targets[@]}" "${proofs[@]}" workflows/Flow workflows/Assurance >&2
fi
exec lake env lean --run Check.lean "$repo" "$@"
