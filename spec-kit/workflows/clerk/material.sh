set -euo pipefail
mkdir authority evidence before after
field() { jq -r "$1" request-entry.json; }
jq .subject request-entry.json > subject.json
jq .facts request-entry.json > facts.json
repository=$(field .subject.repository)
revision=$(field '.subject.revision // empty')
base=$(field '.facts.base // empty')
[[ $repository =~ ^dzackgarza/[A-Za-z0-9_-][A-Za-z0-9._-]*$ ]]
[[ -z $revision || $revision =~ ^[0-9a-f]{40}$ ]]

candidate() {
  git --git-dir=../candidate -c 'credential.https://github.com.helper=!/usr/bin/gh auth git-credential' "$@"
}
git init -q --bare ../candidate
candidate remote add origin "https://github.com/$repository"
if [[ -n $base ]]; then
  candidate fetch -q --filter=blob:none origin "${revision:-HEAD}"
else
  candidate fetch -q --depth=1 origin "${revision:-HEAD}"
fi
revision=$(candidate rev-parse --verify 'FETCH_HEAD^{commit}')
base=${base:-$revision}
printf '%s\n' "$base" > evidence/base
printf '%s\n' "$revision" > evidence/revision
candidate archive "$base" | tar -x -C before
field '.facts.commits[]?' | while read -r commit; do candidate show --format=fuller "$commit"; done > contribution.patch
# What the native workflow staged and committed itself. formal/Stage.lean owns these names
# (planningSteps, validatingSteps, timing, mergeCommit), and test_reviewers.py compares them.
rules='{
  "planning_steps": ["specify", "revise-spec", "plan", "plan-repair", "checklist", "tasks", "repair-artifacts",
    "specification-corrections", "analysis-corrections", "write-tasks"],
  "merge_subject": "Merge remote main",
  "timing": "records/timing",
  "generated": ["spec-kit/workflows/formal/manifest.json", "spec-kit/workflows/breaches.tsv",
    "spec-kit/workflows/run-laws.tsv"],
  "kinds": {
    "unit": "delivers the bound tasks and checks their boxes in tasks.md",
    "planning": "a planning step of the workflow, such as repair-artifacts",
    "correction": "the correction of a unit that the checks of the push refused",
    "merge": "the workflow merged the remote main, also to deliver a held unit",
    "other": "a commit of no step named here"
  }
}'
for list in commits others; do
  field ".facts.$list[]?" | while read -r commit; do
    parents=$(candidate show -s --format=%P "$commit")
    if [[ $list == others && $parents != *' '* ]]; then continue; fi
    candidate -c core.quotePath=false show --format= --name-status --no-renames "$commit" |
      jq -R -s --argjson rules "$rules" --slurpfile subject subject.json --arg commit "$commit" --arg parents "$parents" \
        --arg title "$(candidate show -s --format=%s "$commit")" \
        --arg step "$(candidate show -s --format='%(trailers:key=Spec-Kit-Step,valueonly,separator=%x2C)' "$commit")" \
        --arg stated "$(candidate show -s --format='%(trailers:key=Spec-Kit-Feature,valueonly,separator=%x2C)' "$commit")" '
        (if $stated != "" then $stated else ($subject[0].unit // "" | split(":")[0] // "" | split("@")[0] // "") end
          | if startswith("specs/") then rtrimstr("/") else "" end) as $feature
        | ([$step | scan("git-(commit|push)-([a-z-]+)")] | last // ["", ""]) as [$act, $name]
        | (if ($parents | contains(" ")) then (if $title == $rules.merge_subject then "merge" else "other" end)
           elif $name == "" then "other"
           elif $act == "push" then "correction"
           elif $name == "execute" then "unit"
           elif ($rules.planning_steps | index($name)) then "planning"
           else "other" end) as $kind
        | [split("\n")[] | select(. != "") | split("\t") | {status: .[0], path: .[1]}] as $files
        | [$files[] | select(
            ($step != "" and .status == "A" and (.path | startswith($rules.timing + "/") and endswith(".jsonl")))
            or ($kind == "unit" and $feature != "" and .path == $feature + "/tasks.md")
            or (.path as $path | $rules.generated | index($path))) | .path] as $written
        | [$files[].path | select(. as $path | $written | index($path) | not)] as $rest
        | {commit: $commit, kind: $kind, step: $step, workflow_paths: $written,
           feature_paths: [$rest[] | select($feature != "" and startswith($feature + "/"))],
           other_paths: [$rest[] | select($feature == "" or (startswith($feature + "/") | not))]}'
  done
done | jq -s --argjson rules "$rules" '{rules: $rules, commits: .}' > workflow-output.json

if jq -e '.phase == "contribution" or (.policies | length > 0)' subject.json > /dev/null; then
  field '.facts.others[]?' | while read -r commit; do
    candidate show --stat --format='commit %H%nrun %(trailers:key=Spec-Kit-Run,valueonly,separator=%x2C)%n%n%B' "$commit"
  done > others.txt
  if [[ $base == "$revision" ]]; then
    cp -al before/. after/
  else
    candidate archive "$revision" | tar -x -C after
  fi
fi
find before after -type l -delete
find before after \( -name opencode.json -o -name opencode.jsonc -o -name .opencode -o -name AGENTS.md \
  -o -name CLAUDE.md \) -prune -print0 | while IFS= read -r -d '' config; do mv -T "$config" "$config.candidate"; done

field '.subject.authority[]' | while read -r locator; do
  if [[ $locator =~ ^https://github.com/(dzackgarza/[A-Za-z0-9._-]+/issues/[0-9]+)([^0-9].*)?$ ]]; then
    place=${BASH_REMATCH[1]}
    name=authority/$(printf '%s' "$place" | tr '/' '-').json
    if gh api "repos/$place" | jq '{url: .html_url, title, author: .user.login, created_at, updated_at, state, body}' > "$name" &&
      gh api --paginate "repos/$place/comments?per_page=100" |
        jq '.[] | {url: .html_url, author: .user.login, created_at, updated_at, body}' >> "$name"; then
      continue
    fi
  fi
  printf '%s\n' "$locator" >> authority/not-read.txt
done
