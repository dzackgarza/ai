---
name: frontier-simplify-review
description: >-
  Use when reviewing a change on the local machine: in a development loop, before a commit, or as
  the reviewer of a Spec Kit contribution audit. Reviews the change against the frontier-simplify
  criteria. Not a bug review.
metadata:
  author: MongLong0214 <MongLong0214@users.noreply.github.com>
---

# Frontier-simplify review

Review a change for the process and weight that it adds beyond the request. Read
`frontier-simplify` first. This skill applies its criteria to a diff.

This is not a bug review. A local agent does no bug review, in development or in review.

## Who reports a defect

| The defect is reported by | It belongs to |
|---|---|
| a deterministic tool: a compiler, a type checker, a linter | this review |
| a model that read the code: you, the author, a subagent | CI and remote auditing agents. They report it as a GitHub issue. Triage is done on the issue. |

**Defect rule.** A defect finding quotes the command of the deterministic tool and the lines of
its output that report the defect. Without that output there is no defect finding. Do not put the
suspicion into the review under another name: a note, a risk, a question, a follow-up.

| Candidate | In this review |
|---|---|
| `mypy src/` prints `error: Argument 1 to "load" has incompatible type "str"; expected "Path"` | Finding: the command and that line. |
| `ruff check` prints `F401 'os' imported but unused` | Finding: the command and that line. |
| "On the path where retries are exhausted, the report is uploaded without redaction." | No finding. |
| "The parser fails on an empty file." | No finding. |
| "This loop is quadratic for a large input." | No finding. |
| "The comparison of the token is not constant-time." | No finding. |

The last four are what a model finds when it searches code for bugs: edge cases, imagined
failures, performance, hardening, security.

## What to review

Read the request, then the diff. For each thing that the change adds, use this table.

| The change adds | It is a finding when | Tag |
|---|---|---|
| a document or a record beside the requested artifact | the request did not ask for it | `ceremony` |
| numbers, targets, phases, gates or sign-off | the request did not give them | `ceremony` |
| length | the artifact is past about five times the length of the request | `ceremony` |
| tooling that authorizes, validates or tracks work | it does not do the requested work | `machinery` |
| a frozen count, inventory or tally | unrelated work changes it | `pin` |
| a check or a test | it can fail while the software is correct | `metatest` |
| a rule | only its own machinery can satisfy it | `circular` |

The "Never cut these" list of `frontier-simplify` holds here. A test that exercises real behavior
is not a finding. A thing that the request asked for is not a finding.

## Finding format

One line for each finding: the tag, the path and lines, what the request asked for, the correction.
The correction of most findings is deletion.

```text
metatest: tests/test_docs_index.py:1-40. Asserts that docs/ holds 14 files; the request was a
retry flag. Delete the file.
```

## Follow-up review

A later review of the same change is a follow-up.

1. Take the findings of the earlier reviews.
2. Mark each finding closed or open against the current diff.
3. Review the diff of the correction with the table above.

Do not review unchanged code again.
