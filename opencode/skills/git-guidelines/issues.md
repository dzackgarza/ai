# Issue Management (View, Create, Manage, Triage)

Consolidated from the former `github-issues` skill.

Issue *filing rules and templates* are in the Issue Workflow section of
[[git-guidelines/operations/operations|operations]].
This reference covers the CLI mechanics for viewing, creating, managing, and triaging
issues. Apply the Issue Workflow when creating, triaging, changing, closing or selecting work.

For planning-tree issues — roadmap, phase, feature, story, proof obligation, or
implementation node — load and read `plan/references/externalization.md` before
creating or restructuring anything. The model it defines (single root roadmap issue,
story-shaped nodes at altitude, milestones scoped to subtree roots, proof obligations
in issue bodies) is not reconstructable from the CLI commands below.

## Setup

Derive the repository reference before choosing an invocation route:

```bash
REMOTE_URL=$(git remote get-url origin)
OWNER_REPO=$(echo "$REMOTE_URL" | sed -E 's|.*github\.com[:/]||; s|\.git$||')
OWNER=$(echo "$OWNER_REPO" | cut -d/ -f1)
REPO=$(echo "$OWNER_REPO" | cut -d/ -f2)
```

Before using a `gh` example, require an authenticated `gh` session:

```bash
gh auth status || exit 1
```

Before using a curl example, require its token:

```bash
if [ -z "${GITHUB_TOKEN:-}" ]; then
  printf '%s\n' 'GITHUB_TOKEN must be configured before using the curl examples below.' >&2
  exit 1
fi
```

* * *

## 1. Viewing Issues

**With gh:**
```bash
gh issue list
gh issue list --state open --label "bug"
gh issue list --assignee @me
gh issue list --search "authentication error" --state all
gh issue view 42
```

**Without gh:**
```bash
# List open issues
curl -s -H "Authorization: token $GITHUB_TOKEN" \
  "https://api.github.com/repos/$OWNER/$REPO/issues?state=open&per_page=20" \
  | python3 -c "
import sys, json
for i in json.load(sys.stdin):
    if 'pull_request' not in i:
        labels = ', '.join(l['name'] for l in i['labels'])
        print(f\"#{i['number']:5}  {i['state']:6}  {labels:30}  {i['title']}\")"

# View a specific issue
curl -s -H "Authorization: token $GITHUB_TOKEN" \
  https://api.github.com/repos/$OWNER/$REPO/issues/42 \
  | python3 -c "
import sys, json
i = json.load(sys.stdin)
labels = ', '.join(l['name'] for l in i['labels'])
print(f\"#{i['number']}: {i['title']}\")
print(f\"State: {i['state']}  Labels: {labels}\")
print(f\"\n{i['body']}\")"
```

## 2. Creating Issues

Before choosing a creation command, classify the target repository. If it has an `itree`
root or assigns execution state to `itree`, use the governed route below. If it is not
explicitly non-governed but has no root, initialize or repair its tree before creating
public execution state. Use raw GitHub creation only for a repository explicitly outside
`itree` governance. Follow the current
[initialization and repair route](SKILL.md#filing-issues) for the exact `init`, `doctor`,
`doctor --explain`, and `triage` commands.

### `itree`-governed repositories

Create every work unit beneath an explicit grouping parent:

```bash
uvx --from git+https://github.com/dzackgarza/itree \
  itree new owner/repo "Login redirect ignores ?next= parameter" \
  --under owner/repo#<grouping-issue> \
  --body-file issue.md
gh issue edit <new-issue-number> --repo owner/repo --add-label "bug,backend" --add-assignee "username"
```

Omitting `--under` creates nothing. The command prints the existing work units and valid
grouping targets plus exact placement commands, then exits nonzero. Use that output to
choose a parent; never treat omission as default-root creation.

### Explicitly non-`itree`-governed repositories

**With `gh`:**

```bash
gh issue create \
  --title "Login redirect ignores ?next= parameter" \
  --body "## Description\nAfter logging in, users always land on /dashboard." \
  --label "bug,backend" \
  --assignee "username"
```

**Without `gh`:**

```bash
curl -s -X POST \
  -H "Authorization: token $GITHUB_TOKEN" \
  https://api.github.com/repos/$OWNER/$REPO/issues \
  -d '{
    "title": "Login redirect ignores ?next= parameter",
    "body": "## Description\nAfter logging in, users always land on /dashboard.",
    "labels": ["bug", "backend"],
    "assignees": ["username"]
  }'
```

## 3. Managing Issues

### Add/Remove Labels

```bash
gh issue edit 42 --add-label "priority:high,bug"
gh issue edit 42 --remove-label "needs-triage"
```

**Without gh:**
```bash
curl -s -X POST -H "Authorization: token $GITHUB_TOKEN" \
  https://api.github.com/repos/$OWNER/$REPO/issues/42/labels \
  -d '{"labels": ["priority:high", "bug"]}'

curl -s -X DELETE -H "Authorization: token $GITHUB_TOKEN" \
  https://api.github.com/repos/$OWNER/$REPO/issues/42/labels/needs-triage
```

### Assignment

```bash
gh issue edit 42 --add-assignee username
```

### Parent and Sub-Issues

Use native sub-issues for tree edges when the repository's GitHub surface supports them.
Do not use labels, title numbering, or dependencies to simulate ordinary parent/child
order.

For an `itree`-governed repository, create beneath a grouping parent and route later
placement changes through `itree`:

```bash
uvx --from git+https://github.com/dzackgarza/itree \
  itree new owner/repo "<child story or implementation node>" \
  --under owner/repo#42 \
  --body-file issue.md
gh issue edit <new-issue-number> --repo owner/repo --add-label "<label>"
uvx --from git+https://github.com/dzackgarza/itree itree attach owner/repo#42 owner/repo#43
uvx --from git+https://github.com/dzackgarza/itree itree move owner/repo#43 --under owner/repo#42
uvx --from git+https://github.com/dzackgarza/itree itree detach owner/repo#42 owner/repo#43
```

For an explicitly non-`itree`-governed repository, use the raw GitHub mechanics:

```bash
# Create a new child issue under a parent.
gh issue create --title "<child story or implementation node>" --body-file issue.md --parent 42

# Attach or detach existing issues.
gh issue edit 42 --add-sub-issue 43
gh issue edit 42 --remove-sub-issue 43

gh issue edit 43 --parent 42
gh issue edit 43 --remove-parent
```

### Dependencies

Use dependencies for blockers, not roadmap traversal order.

For an `itree`-governed repository, create the issue under its grouping parent first,
then add the dependency to the returned issue reference:

```bash
uvx --from git+https://github.com/dzackgarza/itree \
  itree new owner/repo "<blocked work>" \
  --under owner/repo#<grouping-issue> \
  --body-file issue.md
gh issue edit <new-issue-number> --repo owner/repo --add-label "<label>"
gh issue edit <new-issue-number> --repo owner/repo --add-blocked-by 41
```

For an explicitly non-`itree`-governed repository, raw creation remains available:

```bash
gh issue create --title "<blocked work>" --body-file issue.md --blocked-by 41
gh issue edit 42 --add-blocked-by 41 --add-blocking 44
gh issue edit 42 --remove-blocked-by 41 --remove-blocking 44
```

### Milestones

Milestones are delivery/progress buckets over issues and PRs. They do not replace the
issue tree.

The governed milestone-and-ledger route is released. Use the canonical
[released milestone-and-ledger route](SKILL.md#released-milestone-and-ledger-route).

The following raw edit changes an existing issue's assignment to an existing GitHub
Milestone. It does not create a milestone or ledger and must not substitute for the released
governed command above:

```bash
gh issue edit 42 --milestone "<milestone>"
```

### Commenting

```bash
gh issue comment 42 --body "Investigated — root cause is in auth middleware."
```

### Closing and Reopening

To retire an issue and preserve its history, explain the disposition in a
comment and run `gh issue close NUMBER` once closure is authorized.

#### Examples of closing and reopening

```bash
gh issue close 42
gh issue close 42 --reason "not planned"
gh issue reopen 42
```

### Linking Issues to PRs

Issues close automatically when a PR merges with these keywords in the body:
```
Closes #42
Fixes #42
Resolves #42
```

## 4. Issue Triage Workflow

1. **List untriaged issues:**
```bash
gh issue list --label "needs-triage" --state open
```

2. Apply [[git-guidelines/operations/operations#validate-the-need-before-retaining-or-assigning-work|the issue validity rule]] to each issue, including issues already labeled or assigned.
3. Categorize, label, prioritize and assign only the outstanding work that survives that check.

## 5. Bulk Operations

```bash
# Close all issues with a specific label
gh issue list --label "wontfix" --json number --jq '.[].number' | \
  xargs -I {} gh issue close {} --reason "not planned"
```

## Quick Reference

| Action | Command | Direct API endpoint |
| --- | --- | --- |
| List issues | `gh issue list` | `GET /repos/{o}/{r}/issues` |
| View issue | `gh issue view N` | `GET /repos/{o}/{r}/issues/N` |
| Create governed work unit | `itree new ... --under ...` | Owned by `itree` |
| Create governed milestone and ledger | [Released milestone-and-ledger route](SKILL.md#released-milestone-and-ledger-route) | Owned by `itree` |
| Create explicitly non-governed issue | `gh issue create ...` | `POST /repos/{o}/{r}/issues` |
| Add labels | `gh issue edit N --add-label ...` | `POST /repos/{o}/{r}/issues/N/labels` |
| Assign | `gh issue edit N --add-assignee ...` | `POST /repos/{o}/{r}/issues/N/assignees` |
| Add sub-issue | `gh issue edit PARENT --add-sub-issue CHILD` | Use GitHub CLI native sub-issue support |
| Add blocker | `gh issue edit N --add-blocked-by BLOCKER` | Use GitHub CLI native dependency support |
| Set milestone | `gh issue edit N --milestone "<milestone>"` | `PATCH /repos/{o}/{r}/issues/N` |
| Comment | `gh issue comment N --body ...` | `POST /repos/{o}/{r}/issues/N/comments` |
| Close | `gh issue close N` | `PATCH /repos/{o}/{r}/issues/N` |
| Search | `gh issue list --search "..."` | `GET /search/issues?q=...` |

## Issue Trees (itree)

To manage the issue tree and discover traversal order programmatically, use the `itree`
tool from `dzackgarza/itree` via `uvx`. Run
`uvx --from git+https://github.com/dzackgarza/itree itree help model` for the full
organization model; a work unit is always a leaf (checklist and proof live in its body,
never in child issues).

- `uvx --from git+https://github.com/dzackgarza/itree itree next OWNER/REPO` to find the next open work unit — the single next task, not a task enclosed within one.
- `uvx --from git+https://github.com/dzackgarza/itree itree doctor OWNER/REPO` to verify the tree structure.
- `uvx --from git+https://github.com/dzackgarza/itree itree new OWNER/REPO "Title" --under OWNER/REPO#PARENT` to file a new work unit under a grouping issue (omit `--under` to be shown where it fits).
- `uvx --from git+https://github.com/dzackgarza/itree itree absorb OWNER/REPO#SOURCE --into OWNER/REPO#UNIT` to merge sub-PR content into a work unit verbatim.
- `uvx --from git+https://github.com/dzackgarza/itree itree attach OWNER/REPO#PARENT OWNER/REPO#CHILD` to attach a child issue.
- `uvx --from git+https://github.com/dzackgarza/itree itree move OWNER/REPO#CHILD --under OWNER/REPO#PARENT` to reparent or reorder.

For roadmap, PRD, feature, proof-bearing, or cross-agent work, do not file a flat issue
unless it is truly atomic. Load `plan/references/externalization.md` through the plan
skill, then create or update the story-shaped issue tree, sub-issue edges, blocker
dependencies, GitHub Milestone scope, and linked PR claim map.
