#!/usr/bin/env bash
set -euo pipefail
workspace="$1" base="$2" clone="$3"
here="$(cd "$(dirname "$0")" && pwd)"
git init --quiet "$clone"
cd "$clone"
git config core.hooksPath /dev/null
git config maintenance.auto false
git remote add origin "https://x-access-token:$PUSH_TOKEN@github.com/$GITHUB_REPOSITORY.git"
git fetch --quiet origin "$base:refs/remotes/origin/main"
git fetch --quiet origin '+refs/heads/unit/*:refs/remotes/origin/unit/*'
git fetch --quiet origin '+refs/heads/unit-records:refs/remotes/origin/unit-records'
git checkout --quiet --detach "$base"
if [[ -f spec-kit/workflows/formal/lakefile.toml ]]; then
    (cd spec-kit/workflows/formal && env -u PUSH_TOKEN -u GH_TOKEN lake build flow)
    export SPECKIT_FLOW_BIN="$clone/spec-kit/workflows/formal/.lake/build/bin/flow"
else
    export SPECKIT_FLOW_BIN="$here/../spec-kit/workflows/formal/.lake/build/bin/flow"
    test -x "$SPECKIT_FLOW_BIN"
fi
git fetch --quiet "$workspace" HEAD
git checkout --quiet --detach FETCH_HEAD
env -u PUSH_TOKEN -u GH_TOKEN python3 "$here/open_units_check.py" confirm --base "$base"
