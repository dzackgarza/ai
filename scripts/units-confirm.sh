#!/usr/bin/env bash
# Usage: units-confirm.sh WORKSPACE BASE CLONE
# Take the commits that a landing made in WORKSPACE on top of BASE into CLONE, a new clone, and compare them
# there with the reviewed commits. The caller pushes from CLONE.
#
# The tests in WORKSPACE ran what agents wrote, which could change its files, its Git configuration and its
# commits. A new clone takes only the commits, and `confirm` reads each of them.
set -euo pipefail
workspace="$1" base="$2" clone="$3"
here="$(cd "$(dirname "$0")" && pwd)"
git init --quiet "$clone"
cd "$clone"
git config core.hooksPath /dev/null
# After a fetch Git can tidy the clone in the background. That rewrites the list of shallow commits, and a
# later fetch that has read the old list then stops with an error.
git config maintenance.auto false
git remote add origin "https://x-access-token:$PUSH_TOKEN@github.com/$GITHUB_REPOSITORY.git"
git fetch --quiet --depth 1 origin "$base:refs/remotes/origin/main"
git fetch --quiet --depth 2 origin '+refs/heads/unit/*:refs/remotes/origin/unit/*'
git fetch --quiet --depth 1 origin '+refs/heads/unit-records:refs/remotes/origin/unit-records'
git fetch --quiet --update-shallow "$workspace" HEAD
git checkout --quiet --detach FETCH_HEAD
python3 "$here/open_units_check.py" confirm --base "$base"
