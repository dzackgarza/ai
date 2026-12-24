#!/usr/bin/env bash
# Install the programs that the checks of this repository call, where they are missing. The units
# workflow and the workspaces of the unit writers run it, so both test with the same versions.
set -euo pipefail
cd "$(dirname "$0")/.."
need() {
    command -v "$1" >/dev/null || uv tool install --quiet "${@:2}"
}
release=$(sed -n 's/^specify_cli_release := "\(.*\)"$/\1/p' justfile)
need just rust-just==1.59.0
need trash trash-cli==0.23.11.10
need specify specify-cli --from "git+https://github.com/dzackgarza/spec-kit.git@${release}"
need ai-review-ci ai-review-ci --from git+https://github.com/dzackgarza/ai-review-ci.git@807f155d8a072771d5dbc29615099f52eb658566
