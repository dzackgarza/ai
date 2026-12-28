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
