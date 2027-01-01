#!/usr/bin/env bash
set -euo pipefail
action="$1"
results="$RUNNER_TEMP/units/results.json"
arguments=("$@")
if [ "$action" = land ]; then
  arguments=(land --gate 'just check-workflow-definitions' "${@:2}")
fi
for attempt in 1 2 3 4 5; do
  git fetch --quiet origin main
  git reset --quiet --hard FETCH_HEAD
  base="$(git rev-parse HEAD)"
  (cd spec-kit/workflows/formal && env -u GH_TOKEN -u PUSH_TOKEN lake build flow >&2)
  env -u GH_TOKEN -u PUSH_TOKEN SPECKIT_FLOW_BIN="$PWD/spec-kit/workflows/formal/.lake/build/bin/flow" python3 "$RUNNER_TEMP/open_units_check.py" "${arguments[@]}" > "$results"
  if [ "$action" = check ] || [ "$(git rev-parse HEAD)" = "$base" ]; then exit 0; fi
  trusted="$RUNNER_TEMP/trusted-$attempt"
  mkdir "$trusted"
  for file in units-confirm.sh open_units_check.py; do
    gh api "repos/$GITHUB_REPOSITORY/contents/scripts/$file?ref=$GITHUB_SHA" \
      -H 'Accept: application/vnd.github.raw' > "$trusted/$file"
  done
  bash "$trusted/units-confirm.sh" "$PWD" "$base" "$trusted/clone"
  if git -C "$trusted/clone" push origin HEAD:refs/heads/main; then
    jq 'map_values(if .status == "passed" then .status = "landed" else . end)' "$results" > "$results.new"
    mv "$results.new" "$results"
    gh workflow run workflow-proofs.yml --repo "$GITHUB_REPOSITORY" --ref main
    exit 0
  fi
  echo "Main moved or refused the push; attempt $attempt tests again on the new main."
done
why="The tests passed, but main moved or refused the push $attempt times, so nothing landed."
jq --arg why "$why" 'map_values(if .status == "passed" then .status = "unlanded" | .output = $why else . end)' \
  "$results" > "$results.new"
mv "$results.new" "$results"
echo "::error::$why"
exit 1
