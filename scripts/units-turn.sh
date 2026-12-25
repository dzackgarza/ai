#!/usr/bin/env bash
set -euo pipefail
turn="$(mktemp -d "$RUNNER_TEMP/turn-XXXX")"
gh api "repos/dzackgarza/ai-review-ci/contents/scripts/push_turn.py?ref=6909b6b9a1001db8c8278ddfcebe8122e67645c3" \
  -H 'Accept: application/vnd.github.raw' > "$turn/push_turn.py"
git init --quiet "$turn/clone"
git -C "$turn/clone" config user.name 'github-actions[bot]'
git -C "$turn/clone" config user.email '41898282+github-actions[bot]@users.noreply.github.com'
git -C "$turn/clone" config credential.helper '!f() { echo username=x-access-token; echo "password=$PUSH_TOKEN"; }; f'
git -C "$turn/clone" remote add origin "https://github.com/$GITHUB_REPOSITORY.git"
cd "$turn/clone"
exec python3 "$turn/push_turn.py" run origin env -C "$OLDPWD" "$@"
