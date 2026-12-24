#!/usr/bin/env bash
set -euo pipefail

procedure=$PWD/ai/spec-kit/workflows
mkdir review
cd review
mkdir authority earlier before after
printf '%s' "$SUBJECT" > subject.json
jq -e '
  (.repository | test("^dzackgarza/[A-Za-z0-9._-]+$"))
  and (.run | test("^[A-Za-z0-9_-]+$"))
  and (.base | test("^[0-9a-f]{40}$"))
  and (.revision | test("^[0-9a-f]{40}$"))
  and (.commits | all(test("^[0-9a-f]{40}$")))
  and (.authority | all(test("^https://github.com/dzackgarza/[A-Za-z0-9._-]+/issues/[0-9]+(#issuecomment-[0-9]+)?$")))
' subject.json > /dev/null
repository=$(jq -r .repository subject.json)
base=$(jq -r .base subject.json)
revision=$(jq -r .revision subject.json)

git init -q --bare ../candidate
git -C ../candidate fetch -q --filter=blob:none "https://github.com/$repository" "$revision" "$base"
git -C ../candidate merge-base --is-ancestor "$base" "$revision"
for commit in $(jq -r '.commits[]' subject.json); do
  git -C ../candidate merge-base --is-ancestor "$commit" "$revision"
  git -C ../candidate show --format=fuller "$commit"
done > contribution.patch
git -C ../candidate archive "$base" | tar -x -C before
git -C ../candidate archive "$revision" | tar -x -C after
find before after -type l -delete
find before after -name opencode.json -o -name opencode.jsonc -o -name .opencode -prune | while read -r config; do
  mv "$config" "$config.candidate"
done

jq -r '.authority[]' subject.json | while read -r locator; do
  issue=${locator%%#*}
  place=${issue#https://github.com/}
  file=authority/$(printf '%s' "$place" | tr / -).json
  gh api "repos/$place" --jq '{url: .html_url, title, author: .user.login, created_at, updated_at, body}' > "$file" ||
    { echo "GitHub does not show $locator to this job." > "$file"; continue; }
  gh api --paginate "repos/$place/comments" --jq '.[] | {url: .html_url, author: .user.login, created_at, updated_at, body}' >> "$file"
done

subject=$(sha256sum < subject.json | cut -d' ' -f1)
gh api --paginate "repos/$GITHUB_REPOSITORY/actions/workflows/independent-review.yml/runs?per_page=100" \
  --jq '.workflow_runs[] | {id, name: .display_title, status, conclusion, created_at, url: .html_url}' > runs.jsonl
jq -c --arg run "review $(jq -r .run subject.json) " --argjson own "$GITHUB_RUN_ID" \
  'select((.name | startswith($run)) and .id != $own)' runs.jsonl > earlier/runs.jsonl
rm runs.jsonl
jq -r .id earlier/runs.jsonl | while read -r id; do
  gh run download "$id" --repo "$GITHUB_REPOSITORY" --name review --dir "earlier/$id" ||
    echo "This attempt left no result." > "earlier/$id.txt"
done

cp "$procedure/README.md" procedure.md
cp "$procedure/independent-review/opencode.json" opencode.json
echo "Collected subject $subject."
