set -euo pipefail
mkdir authority evidence before after
field() { jq -r "$1" request-entry.json; }
jq .subject request-entry.json > subject.json
jq .facts request-entry.json > facts.json
revision=$(field '.subject.revision // empty')
base=$(field '.facts.base // empty')
if [ "$(field '.subject.policies | length')" = 0 ] || [ "$(field .subject.phase)" = causal ]; then
  [[ $(field .subject.repository) =~ ^dzackgarza/[A-Za-z0-9_-][A-Za-z0-9._-]*$ ]]
  [[ -z $revision || $revision =~ ^[0-9a-f]{40}$ ]]
  candidate() { git --git-dir=../candidate "$@"; }
  git init -q --bare ../candidate
  candidate remote add origin "https://github.com/$(field .subject.repository)"
  candidate fetch -q --filter=blob:none origin "${revision:-HEAD}"
  revision=${revision:-FETCH_HEAD}
  base=${base:-$revision}
  candidate rev-parse --verify "$base^{commit}" > evidence/revision
  candidate archive "$base" | tar -x -C before
  field '.facts.commits[]?' | while read -r commit; do candidate show --format=fuller "$commit"; done > contribution.patch
  if [ "$(field .subject.phase)" = contribution ]; then
    field '.facts.others[]?' | while read -r commit; do
      candidate show --stat --format='commit %H%nrun %(trailers:key=Spec-Kit-Run,valueonly,separator=%x2C)%n%n%B' "$commit"
    done > others.txt
    candidate archive "$revision" | tar -x -C after
  fi
  find before after -type l -delete
  find before after \( -name opencode.json -o -name opencode.jsonc -o -name .opencode -o -name AGENTS.md \
    -o -name CLAUDE.md \) -prune -print0 | while IFS= read -r -d '' config; do mv -T "$config" "$config.candidate"; done
fi
field '.subject.authority[]' | while read -r locator; do
  if [[ $locator =~ ^https://github.com/(dzackgarza/[A-Za-z0-9._-]+/issues/[0-9]+)([^0-9].*)?$ ]]; then
    place=${BASH_REMATCH[1]}
    name=authority/$(printf '%s' "$place" | tr '/' '-').json
    if curl -fsS "https://api.github.com/repos/$place" | jq '{url: .html_url, title, author: .user.login, created_at, updated_at, state, body}' > "$name" &&
      curl -fsS "https://api.github.com/repos/$place/comments?per_page=100" |
        jq '.[] | {url: .html_url, author: .user.login, created_at, updated_at, body}' >> "$name"; then
      continue
    fi
  fi
  printf '%s\n' "$locator" >> authority/not-read.txt
done
