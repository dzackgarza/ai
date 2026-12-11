---
name: writing
description: Use when writing or editing prose. Routes by assigned operation, audience and purpose.
---
# Writing

## Policy index

**`WRITE001` — Route by assigned operation, then audience and purpose.** Select
the workflow for the assignment's operation using the
[writing workflow selection](../../../spec-kit/workflows/README.md#writing-workflow).
A requested transformation or synthesis of supplied writing is source transfer,
even when the output is a mathematical monograph. Monograph authoring develops
the subject toward the assigned mathematical aim for the authorized reader and
use. Supplied notes can be reference material when the assignment requests new
development. Consulting references, accumulating evidence, or revising a draft
within an authorized authoring run does not change that assignment's operation.
Select the specialist below for the audience and purpose. Apply shared policies
by their existing IDs.

**`WRITE002` — Preserve policy identity.** Every writing policy must have a stable
alphanumeric ID at its owning rule and an entry in its file's policy index.
References cite that same ID. Keep IDs when sections move; never reuse an ID for
a different rule. New policies must be indexed here and in their owning file.
Keep writing requirements in their owning skills. Workflow stages and runbooks
invoke them by literal policy ID and name the act required at that stage.

**`WRITE003` — Deliver the requested artifact.** Before writing, identify the
artifact kind, format, destination, and shared template, macro and build owners
from the assignment and its corrections. Read and reuse the specified shared
conventions at their owning location. A title or directory name does not determine
the output format.

At delivery, verify the reviewed artifact at the requested destination, in the
requested format and using those conventions. When the destination is a
repository, write the artifact there; a chat response does not deliver it.

| Policy IDs | Owner |
| --- | --- |
| `WRITE001`–`WRITE003` | This router |
| `CITE-10` | [[mathematics/writing/policy/references/citations|Scholarly attribution and priority]] |
| `CLARITY001`–`CLARITY019` | [[writing/clarity/clarity#policy-index|Clarity policy index]] |
| `DOC001`–`DOC056` | [[writing/documentation/documentation#policy-index|Documentation policy index]] |
| `AGENT001`–`AGENT023` | [[writing/agent-audiences/agent-audiences#policy-index|Agent-audience policy index]] |
| `HUMAN001`–`HUMAN030` | [[writing/humanization/humanization#policy-index|Humanization policy index]] |
| `COPY001`–`COPY014` | [[writing/technical-copy/technical-copy#policy-index|Technical-copy policy index]] |
| `SOURCE001`–`SOURCE015` | [[writing/source-fidelity/source-fidelity#policy-index|Source-fidelity policy index]] |

## Routing

For a rewrite, edit, copy-edit, migration or synthesis of existing text, apply
[[writing/source-fidelity/source-fidelity|working from a source]] first. It fixes what the
operation may change, what a correction is, and what the delivery reports. Then
apply the specialist for the kind of prose.

For scholarly prose and reports about research, apply `CITE-10` before
assigning credit for a result, proof, or method.

For lists embedded in prose, apply
[[writing/technical-copy/technical-copy#lists-that-replace-explanation|COPY003: lists that replace explanation]].
Check whether the passage states how its terms relate or merely accumulates them.

For an existing scholarly manuscript, use
[[research-writing/revision/revision|scholarly paper revision]]. For a prose style
pass, use [[llm-failure-modes/scholarly-prose|scholarly prose patterns]] to distinguish
an evidenced editorial defect from a useful rhetorical or technical construction.

- [[writing/source-fidelity/source-fidelity|source fidelity]] — rewrite, edit, copy-edit, migrate, or synthesize an existing text without loss of what its author put there.
- [[writing/documentation/documentation|documentation]] — technical documentation and runbooks.
- [[writing/agent-audiences/agent-audiences|agent audiences]] — prompts, instructions, and skill bodies.
- [[writing/clarity/clarity|clarity]] — concise, readable prose.
- [[writing/humanization/humanization|humanization]] — remove AI mannerisms and restore natural voice.
- [[writing/technical-copy/technical-copy|technical copy]] — copy this system ships or shows: reports, commit bodies, docstrings, README and site text, UI and error strings, and any summary of numbers.
