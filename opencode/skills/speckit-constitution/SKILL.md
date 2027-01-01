---
name: "speckit-constitution"
description: "Use when establishing or amending a repository's governing Spec Kit principles, authorities or version."
compatibility: "Requires the shared Lean speckit command and native workflow."
metadata:
  author: "github-spec-kit"
  source: "spec-kit/workflows/formal/Feature.lean"
---

# Maintain the constitution

Apply [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] as mandatory
constraints. Follow [[speckit-specify/records|Spec Kit records]] for the
current assignment, native gate, data sources, extension hooks and report.

## Governing records

Handle an explicit constitution task in the selected repository. Establish
the governing sources, existing version, ratification date and amendments.
Use the structured record at `.specify/memory/constitution.json`. For a
new constitution use `speckit template constitution-template`. Retain source
ownership and shared defaults. Link to the applicable authorities and
keep their policies at the source.

Give each principle a stable ID, an actionable rule and its authority.
Keep the original ratification date. Record the amendment date and choose
the version change from the actual effect on obligations. Explain additions,
removals and compatibility, and identify affected workflow definitions,
skills and records. Verify the changed record with `speckit constitution`.
Report the version, governing sources, affected consumers and unresolved
ratification decisions. Stop at the constitution boundary.
