---
name: git-operational-policy
description: Use when performing any git or GitHub operation — staging, committing,
  branching, pushing, PRs, code review, issues, auth, repo management, or deleting
  files. Consolidated entry point for all git skills.
---
# Git Guidelines

## Structure

This skill is the consolidated entry point for all git and GitHub operations.
Reference docs within this skill:

- `auth.md` — GitHub authentication (tokens, SSH, gh CLI, API access)
- `pr-workflow.md` — branch, commit, push, CI monitoring, merge lifecycle
- `code-review.md` — performing code reviews on local changes and PRs
- `creating-prs.md` — PR worker guide (contracts, review readiness, feedback handling)
- `reviewing-prs.md` — field guide for reviewing AI-assisted code
- `issues.md` — issue management (view, create, manage, triage)
- `repo-management.md` — clone, create, fork, settings, releases, workflows
- `scripts/extract_unresolved_issues/` — PR review scanning tool (see PR Review Workflow below)

The former separate skills [[git-guidelines/auth/auth|github-auth]], [[git-guidelines/pull-requests/pull-requests|github-pr-workflow]], [[git-guidelines/review/review|github-code-review]],
[[git-guidelines/issues/issues|github-issues]], and [[git-guidelines/repositories/repositories|github-repo-management]] have been consolidated here.
Each old location remains as a redirect stub.

## The Edit Workflow (Mandatory)

**Read → Preserve the starting state → Edit a coherent change → Commit**

1. **Read** the file

2. **Preserve the starting state.** `HEAD` is the checkpoint for clean files.
   Inspect existing dirty changes and their ownership; never commit another worker's
   changes as your checkpoint. Use disjoint paths or an isolated index/worktree when
   necessary. A checkpoint records a coherent change, not every individual file write.

3. **Edit** the file

4. **Commit** every coherent substantive change before switching tasks, reporting
   completion, starting a risky follow-up edit, or leaving work to another session.
   Do not leave real work only in the index or working tree.

Keep meaningful red and green commits separate. Run their focused behavioral proofs;
let Git invoke its cheap hooks once. Do not surround a checkpoint with manual
`test-commit`, `test-push`, builds, installs, or full-suite runs.

## Red Flags — Stop and Checkpoint First

Inspect ownership before editing dirty files. Do not leave a coherent completed change
uncommitted, mix unrelated work into its commit, or create empty per-edit checkpoints.

Each coherent change gets its own checkpoint commit.
Bundling unrelated work is not cleaner history — it is missing provenance.

## Commit Execution Path

Run commits and pushes in a native, unbounded shell. Never route them through bounded
runtime executors (MCP runtime steps, timeout-capped wrappers): a timeout that kills a
commit hook mid-run leaves partial state and manufactures false failures. After one hook
has been killed by a bounded runner, switch permanently to the proven native path for
the rest of the session — do not retry the bounded route and then recover from it again.

## Safe Deletion

Check which paths the owner authorized and whether the files can be recovered.
Route `delete` for those paths under the [file and history constraints](../../../../docs/operating-constraints.md#file-and-history-constraints).

## Destructive Git Operations

Keep work visible in the working tree or in forward commits.
Stashing, hiding or discarding work requires the user's literal request for that operation.

### Recovering an old state

- inspect the old content with read-only commands such as `git show`
- apply forward edits that restore the desired content
- commit the restoration as new history

Do not dump an old git version over a file as a shortcut.
The audit trail must show the original state, the mistaken edit, and the forward-facing
repair.

If a safety policy blocks a destructive operation, stop.
Do not work around the block or pivot to a different state-manipulation command.

## Commit Messages

Commit messages are the canonical record of completed work.
The body is mandatory for any nontrivial change.
Write it for a reader who has the diff but not the context — they can see *what*
changed, so tell them *why*, *how you decided*, and *what to expect*.

### Format

```bash
git commit -m "$(cat <<'EOF'
<type>: <imperative summary under 70 chars>

Why: <problem or need that prompted this change>

Changes:
- <concrete change 1 and its rationale>
- <concrete change 2 and its rationale>

Decisions:
- <tradeoff or alternative considered, and why this path was chosen>

Expected outcome: <what should be different now, how to verify>

Co-Authored-By: <Your Model Name> <noreply@google.com>
EOF
)"
```

### Rules

- **Imperative mood** in summary: “Add X”, “Fix Y”, “Remove Z”

- **Body is mandatory** for multi-file changes, refactors, and any change where
  rationale is not obvious from the diff.

- **Why before what.** The diff shows what changed.
  The message explains why.

- **Decisions section**: capture tradeoffs, rejected alternatives, and constraints that
  shaped the approach.
  A future reader should understand not just what you chose but what you ruled out.

- **Expected outcome**: state the observable result.
  “Tests pass”, “Endpoint returns 200”, “File reduced from 315 to 174 lines.”

- **Always include `Co-Authored-By`.** Use your actual model name and identity.

### Commit Type Prefixes

| Prefix | Use |
| --- | --- |
| `feat` | New capability |
| `fix` | Bug fix |
| `refactor` | Restructure without behavior change |
| `docs` | Documentation only |
| `test` | Test additions or fixes |
| `chore` | Build, tooling, dependency changes |
| `checkpoint` | Pre-edit safety snapshot |

### Red / Green Examples

**Red (insufficient):**

```
refactor: rewrite AGENTS.md
```

**Green (canonical record):**

```
refactor: rewrite AGENTS.md for concision and structural compliance

Why: Post-mortem showed epistemic humility rules were violated despite
38 lines of declarative guidance. Duplication across 3 sections diluted
attention budget. File had grown to 315 lines organically.

Changes:
- Epistemic integrity: declarative "NEVER" rules → mandatory five-field
  output format. The format makes step-skipping a structural violation.
- Attention anchoring: epistemic rules at positions 2 and 8 (start/end).
- Merged Role + Calibration, added task→operation mapping table.
- Removed 5 instances of duplicated content.

Decisions:
- Chose process constraint over reinforced declarative rules because
  the post-mortem proved declarative rules fail even with emphasis.
- Kept tool routing in global file (user preference) rather than
  moving to project-level files.

Expected outcome: 174 lines (down from 315). All semantic content
preserved. Epistemic violations should decrease due to required format.
```

## Staging Discipline

Staging prepares a commit.
It is not itself a checkpoint or audit trail.

```bash
# ✅ Specific files
git add src/opencode_parser/errors.py tests/test_triage.py

# ❌ May include .env, credentials, binaries
git add -A
git add .
```

## Hard Constraints

Updates to `main` and `master` must preserve the published history.

| Rule | Forbidden command |
| --- | --- |
| Never skip hooks, except for a [documentation-only change](../../../../docs/operating-constraints.md#git-delivery) and to save unfinished work (below) | `--no-verify` |
| Never bypass signing | `--no-gpg-sign` |
| Never amend published commits | `--amend` on pushed commits |
| Never use interactive flags | `git rebase -i`, `git add -i` |
| Never `--no-edit` with rebase | not a valid rebase flag |

**Save unfinished work.** When work must stop before its task is complete (a pause, a
usage limit, a handoff), commit it on its own branch with `--no-verify` and push the branch.
The hooks accept a complete task, so they refuse this state, and uncommitted work is lost with
its machine. The commit body states what is done and what comes next. The branch is not a
delivery: the work reaches `main` only when its task is complete and the hooks pass.

## Commit Cadence

**DO** commit proactively.
User requests to commit or push are a lower bound, not permission gates.
If you changed tracked files in a way that advances, preserves, repairs, or tests the
task, commit it.

Commit immediately after:

- a source fix, test, spec row, mapping row, or other substantive artifact is verified;

- a red test is created for a reported bug;

- a green fix makes a committed red test pass;

- a workflow or policy contradiction is corrected;

- a long-running or multi-step task reaches a coherent review point;

- the user asks whether work was committed, asks for a handoff, or asks to stop.

Do not wait for explicit user approval to commit ordinary task progress.
Do not let hours of work accumulate only in the index or working tree.

**Dangling work** is uncommitted work that you find in a repository where you work:
modified, deleted, staged, or untracked files that you did not make.
Stage and commit it before you report completion.
It gets its own commit, apart from your change, with a body that describes it from its
diff.

Example: you add a scaffold to a repository whose working tree holds a provider file
that an earlier session modified. Commit the scaffold. Then commit the provider change
with a body that says what it changes.

**DO NOT** commit:

- read-only investigation;

- secrets or credential material;

- dangling work inside the commit of your own change;

- your own changes that you do not understand well enough to describe in the commit body.

**NEVER** commit files that may contain secrets: `.env`, `credentials.json`, keys.

## Push Cadence

Push after committing when the user asked for pushed work, when the task depends on
GitHub-visible auditability, before claiming completion, and before any handoff after
substantive work.
If push fails, report the exact failure instead of treating a local commit as remotely
auditable.

## Commit Messages vs Memory vs Repo Artifacts

| Information | Where it goes |
| --- | --- |
| What changed, why, tradeoffs, decisions | Commit message body |
| Learned lessons, corrected workflows, calibration | Memory files |
| Current state, outstanding gaps, future work | Repo artifacts (e.g. LEDGER.md) |

Completed work history belongs in commits, never in repo docs.
**See: [[agent-memory/SKILL|agent-memory]]** for the full decision test.

## PR Review Workflow

For nontrivial features: branch + draft PR tracks implementation while work is still
incomplete. Completion is not local implementation; it includes GitHub PR state.

A PR-scoped task is not complete until:

- the branch is pushed and the PR body or claim map is current;
- the PR is no longer draft (`gh pr ready <PR_NUMBER>`);
- returned review and check feedback has been scanned with `extract_unresolved_issues`
  and routed through [[pr-feedback-triage/SKILL|pr-feedback-triage]], or a real blocker has been reported.

Do not write a completion report while any of those remain undone. Report the missing
PR-state step as incomplete required work.

### extract_unresolved_issues: scan all PR feedback first

Before reading any PR comments manually, **scan all feedback surfaces at once** using
the bundled CLI tool. This is the primary entry point for handling PR feedback — it
automatically pulls inline review threads, issue-style comments, and automated check-run
errors in a single command.

```bash
# Summarize all feedback on a PR
uv run --directory ~/ai/opencode/skills/git-guidelines/scripts/extract_unresolved_issues \
    -m extract_unresolved_issues summarize <owner>/<repo>#<N>

# Get only unresolved (actionable) issues
uv run --directory ~/ai/opencode/skills/git-guidelines/scripts/extract_unresolved_issues \
    -m extract_unresolved_issues issues <owner>/<repo>#<N>
```

Usage from anywhere (full path to the module):
```bash
uv run -m extract_unresolved_issues --help
```

This tool pulls:
- Top-level PR comments
- Inline code review threads
- Automated check-run errors

After dispositioning feedback, resolve threads with a required justification:
```bash
uv run --directory ~/ai/opencode/skills/git-guidelines/scripts/extract_unresolved_issues \
    -m extract_unresolved_issues resolve <COMMENT_ID> \
    "Accepted in commit 1234abc. Reason: <why this satisfies the review concern>."
```

**The output is never stale.** CI checks update their results
when new commits land. Open threads stay listed until "Resolve
Conversation" is clicked. Every item requires disposition — there is no such thing as
an already-handled item that still appears.

**All checks, warnings, and notices must be resolved before the PR can be accepted.**
This includes low-severity notices from automated tools.

**Observe the exact CI run with a bounded wait:**
```bash
gh pr checks <N> --repo <owner>/<repo>
gh run view <RUN_ID> --repo <owner>/<repo> --log-failed
```
Preserve the run ID and diagnose the first failure from its retained logs. Give delegated
CI observation a wall-clock bound and a maximum number of status checks; use the host's
existing completion notification/continuation mechanism for a still-running job. Do not
start an unbounded watch, repeatedly rebuild locally, or treat pending CI as success.
Completion still requires all applicable checks and findings to be resolved.

### Returned PR feedback

Returned review feedback is owned by [[pr-feedback-triage/SKILL|pr-feedback-triage]].
Load that skill before using GitHub mechanics; it owns collection, policy-routed disposition, first-principles remediation, thread-local replies, resolution, and convergence.
This leaf supplies only staging, commit, push, authentication, and API mechanics.

### Jules Review Delegation

If the user asks to use Jules for review, load:
- [[reviewing-llm-code/SKILL|reviewing-llm-code]]
- [[anti-slop/SKILL|anti-slop]]
- [[test-guidelines/SKILL|test-guidelines]] if tests/QC/proof surfaces are in scope
- [[pr-feedback-triage/SKILL|pr-feedback-triage]] if existing review comments are being evaluated

## Issue Workflow

### Owned Repo Improvement Loop

For repos owned by this system, observed defects should not remain as chat residue or
private notes.
If an app, tool, plugin, QC gate, or agent workflow has a small observed error,
inefficiency, false green, confusing edge case, or recurring paper cut, do one of these
before handoff:

- fix it in the current coherent work unit and commit the fix;
- file a GitHub issue on the owning repo with evidence and concrete expected behavior;
- if ownership or scope is ambiguous, ask the user where to file it.

Do not file speculative bugs. Do not create issues for vague dissatisfaction without an
observed example. Do not bury observed owned-repo defects only in memory; memory can note
the durable lesson, but the actionable project gap belongs on GitHub.

### Validate the need before retaining or assigning work

Establish the need before filing. Before triaging, changing, closing or taking an
existing issue (including one selected by `itree next`), read its original outcome,
requirements, comments and owner decisions. Separate the intended result from its
motivating evidence, suggested implementation, and later administrative tasks.
Check current source, behavior and delivery evidence against that original result.

- A requested feature, design question or research objective is a need in its own
  right; it need not report a defect. Preserve its actual scope and acceptance.
  A new implementation, corrected research premise or missing reproduction does
  not establish that the objective is obsolete.
- Close as completed only when evidence establishes the entire valid result. Retire
  an issue as not planned when its actual objective was withdrawn, its sole
  motivating premise is refuted, or its target is obsolete and no independent
  outcome remains. For a duplicate, identify the existing owner and establish that
  it covers the same requirements, users, data, scope and acceptance, not just
  related functionality or a common architectural term.
- If some requirements remain, retain them at their owner and remove only the
  obligations actually discharged or invalidated. Do not replace an unanswered
  research question with a documentation correction or discard a product feature
  because another product uses similar concepts.
- If an agent's report alleges a defect and its premise fails, do not keep its
  issue number alive by inventing source archaeology, a replacement investigation
  or process work. Would the established remaining need justify filing an issue
  today? Prior acceptance lists alone are not evidence of a need.

Before closing or reducing scope, cite the original outcome and the evidence
that discharges or invalidates each removed requirement in the correction comment.
When evidence is insufficient to make that disposition, retain the original valid
obligation; do not manufacture a new task to explain the uncertainty.
Use `itree` for governed closure and placement; tree validity is not issue validity.

For research issues, apply the mandatory Research preservation rule in `AGENTS.global.md` at every disposition and handoff. Read the full discussion and integrate its substantive mathematical findings at the maintained source owners before closing, transferring, retiring or handing off the issue. Inspect the actual published source, not merely a closure checklist, commit count, comment, or reference to the discussion. Existing source can be reused when it already contains the mathematics; recover missing content rather than creating a duplicate report. Completion requires the original objective as well as preservation; a failed proof attempt or a transfer cannot discharge an assigned proof. This obligation applies even when the issue predates the templates or omits the requirement.

Coherence is a judgment, not a proxy. An issue is incoherent when its own text does
not hold together as work: claims that contradict each other or the source, a refuted
premise, or meta-discussion of the issue's own process that leads to no result. Age, length, label count or number of goals is not the test. Repair an
incoherent issue in place: its body states the valid need coherently, and the text
that made it incoherent is replaced, since that text actively misleads. Keep every
correct requirement and all its detail. Never shorten an issue or cut it down to a
single objective with a single check for the sake of length: its readers are agents
with large context, and the measure is whether the text is correct and coherent.

An open issue in an archived repository is not irrelevant by default. Triage each one:
forward-port (still relevant: name the successor repository and link its equivalent
issue, or file one there) or obviated (name the repository, issue or design that
replaced it). Archival changes where the work lives, not whether it is needed.

A replacement runner may make a defect of the retired runner moot, but it does
not answer a study of the quality of the reviews that agents produce. A report
whose alleged failure never occurred and which has no other intended outcome
does not warrant a new study just to keep the issue open.

### Filing Issues

**All issues must be labeled immediately upon creation.**

Create the issue under its parent with
`itree new <owner>/<repo> "..." --under <owner>/<repo>#<grouping-issue> --body-file issue.md`,
then add the label with `gh issue edit`. An issue without a parent makes the tree a forest, and
`speckit-flow assign` then refuses the whole repository. Use `gh issue create` only in a repository
without an `itree` ledger ([creating issues](../issues.md)).

For roadmap, feature, PRD, or cross-agent planning issues, first load
`plan/references/externalization.md`. Create story-shaped issue nodes, use native
sub-issues for parent/child tree edges, use dependencies only for blockers, assign the
GitHub Milestone that owns the delivery slice, and avoid turning a wiki page or issue body
into a second live tracker.

**Mandatory Issue Rules:**

1. **Deep description**: Explain exactly what is happening or missing.

2. **Proof**: Include relevant logs, outputs, error traces, or code snippets that PROVE
   the issue exists. Provide as many clear examples as possible.

3. **Concrete Expectations**: Describe new designs, specs, and expected behavior.
   Include TDD-style pseudocode showing what the expected new behavior looks like.
   Do not list “benefits”.

4. **Informative Only**: Use plain, technical language.
   No marketing or selling language.

5. **No Implementation Code**: Do NOT attempt to write the actual code to fix the
   problem in the issue body.
   The person filing the issue does NOT decide HOW to fix it; they provide data to more
   specialized design and triage agents.

6. **No Plans**: Do not include a step-by-step “plan” to fix the issue.
   That is a separate task.
   High-level suggestions for phases are permitted.

7. **No Time Estimates**: NEVER include time estimates.

8. **Environment failures classified by who controls the environment**: Proof of a
   code defect comes from the repository's CI or a host with its declared toolchain,
   on current `main`; rerunning in the failing environment does not separate code from
   environment. A failure that belongs to an environment (a refused network route or
   API, a missing tool, a denied permission, an unavailable credential) is classified
   by who controls that environment's configuration, verified from documentation or
   the environment's own settings:
   - Owner-controlled (agent and worker sandboxes, bubblewrap CLIs, Actions runners and
     workflow or container definitions in the owner's repositories, owner-changeable
     account or environment settings): a defect of that environment, filed on the
     repository that defines it (`ai` for agent infrastructure) with the environment,
     the exact refusal, and the configuration change that fixes it, or fixed directly.
   - Fixed platform policy: an external constraint, recorded once with its workaround,
     never filed as a defect of any repository or as anyone's work.
   - Unverified: control is recorded as unknown; neither class is asserted.
   It is never filed as a defect of the code under test.

**Minimal Issue Template:**

Create a local `.md` file for the body and pass it to `itree new --body-file`:

```markdown
# Description

<Deep description of the problem or feature>

# Evidence

<Logs, outputs, or code proving the issue exists. Clear examples.>

# Expected Behavior

<Concrete expectations. TDD-style pseudocode.>

# Suggested Phases (Optional)

<High-level suggestions for phases, but no detailed implementation plan.>
```

### Available Labels

- `bug`: Observed bugs, failures, or incorrect behavior.

- `enhancement`: Feature requests, improvements, or design ideas.

- `documentation`: Improvements or additions to documentation.

**Mandatory**: If an observed owned-repo defect, inefficiency, false green, or recurring
paper cut cannot be fixed in the current coherent work unit, log it as an issue on the
owning repo.
Do not file speculative concerns; frame observed improvement ideas as `enhancement` when
they are not bugs.

## Common Rationalizations

| Excuse | Reality |
| --- | --- |
| “The edit is tiny, no commit needed” | Commit every coherent substantive change. |
| “Each file needs its own checkpoint” | Preserve provenance for the coherent change; clean `HEAD` already supplies the starting checkpoint. |
| “git add -A is faster” | Faster is not safer. Stage specific files. |
