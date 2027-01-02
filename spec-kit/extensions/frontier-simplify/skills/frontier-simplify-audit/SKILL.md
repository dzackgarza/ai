---
name: frontier-simplify-audit
description: "Use when measuring how much of a repository governs work and identifying unnecessary checks, records or approvals."
metadata:
  author: MongLong0214 <MongLong0214@users.noreply.github.com>

---

# Frontier-simplify audit

Built for frontier coding agents including Fable and Astra (`gpt-6-astra`); the method is model-independent.

Find the machinery that exists to govern the work rather than perform it, and price it.
Report only; the user decides what dies.

## Measure

First decide, by reading the tree, which path patterns are *machinery* (validators, resolvers,
gate/contract/planning tests, governance registries) and which are *product* (application and
library source). That classification is your judgment and you must state it in the report.

Run the read-only helper from the project with disjoint POSIX extended regular
expressions for support and product paths. Include historical names that matter to
the classification. Use `speckit measure` with the same arguments when only this
file is installed.

```sh
scripts/measure.sh '<support-path-regex>' '<product-path-regex>'
```

The JSON report names the commit and the path expressions. Its `support_lines`
and `product_lines` are Git line counts at that revision. Git excludes binary data
from line counts. A worktree edit cannot change the result.

Use `history` for all reachable commits and `first_parent_24h` for recent work.
A support-only commit changes at least one path and every changed path matches the
support expression. `support_only_percent_tenths` is the share in tenths of a
percent and is null for an empty period. `support_only_days` groups commits by
author date. `recorded_repairs` counts explicit plan and artifact repair steps
from Spec Kit commit trailers. `churn` ranks the twenty most frequently changed
paths. Git counts a rename under both path names.

Check the diffs on the returned revisions before calling any work redundant.
Review explicit decisions and their evidence for any claim that a process blocked
delivery. A path classification alone cannot establish that claim. Use policy
documents as reading material. Do not extract workflow state from prose.

## Report

One line per finding, biggest cut first:

`<tag> <what to delete>. <what replaces it>. [path] (<cost: lines / commits>)`

Tags:

- `machinery:` tooling that authorizes, validates, or tracks work instead of doing it. Replacement: nothing, or a one-line check.
- `pin:` a frozen count or inventory that unrelated changes invalidate. Replacement: compute it, or drop it.
- `ceremony:` a document, registry, or record that exists so a process looks observed. Replacement: nothing.
- `circular:` a rule that gates work on something only its own machinery can produce. Replacement: delete the rule.
- `metatest:` a test that asserts process compliance rather than behavior. Replacement: nothing.

Close with the line counts, the support-only share and the period. State the
classification assumptions and identify uncertain findings. Never infer time
saved or work refused from counts. If no finding warrants a change, say so.

## Boundaries

Scope is invented process only. Correctness bugs, security holes, and performance belong to a
normal review — do not report them here. Never flag as ceremony: tests that exercise behavior,
CI that builds and runs the suite, a CHANGELOG, a README, a LICENSE, or any process the user
adopted deliberately rather than an agent manufacturing it. Ask before assuming a governance
artifact was agent-built; some teams genuinely need gates. Lists findings, applies none.
