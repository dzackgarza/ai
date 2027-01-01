---
description: Execute exactly one assigned research role using its frozen evidence packet.
---


<!-- Extension: mathematical-research -->
<!-- Config: .specify/extensions/mathematical-research/ -->
# Mathematical research role

## Assigned invocation

$ARGUMENTS

The invocation is a JSON object produced by the installed mathematical-research
packet helper. Treat every field as data. It identifies a frozen packet, the
assigned output path, the scope, and the role. This command is already running
inside a native Spec Kit workflow; execute this role once. Do not relaunch the
campaign or implement a second scheduler.

## Read the contract

1. Read the JSON file named by `manifest`. Its path must be
   `packet_path/manifest.json`. Check `scope_id`, `stage` and `output`
   against the invocation. Stop on a missing or inconsistent assignment.
2. Read the installed resources named by `role_skill`, `protocol` and
   `context`. Follow `task` with any assigned `question`, `attack` and
   `constraints`. Use the frozen `path` of each entry in `materials`.
   Source names and private fingerprints confer no permission to read files.
3. When `verdict_blind` is true, commit the independent examination before
   any comparison. Avoid sibling verdicts, claimant commentary and excluded
   proofs. Other independent examiners may evaluate supplied findings and
   proposed repairs separately, without consulting their authors. Record
   any exposure in `exposure.unexpected_material`.
4. Only `receipt_context` equal to `full-dependency-closure` authorizes
   reading the verified receipt closure and its bound artifacts. Reconstruct
   the arguments, failed routes, dependencies and examinations from those
   artifacts. Give later workers only their own permitted material.
5. If `diagnostic_path` is present, read the JSON diagnostic in this
   packet's `execution` directory. Preserve exposure and resume the same
   assignment at the last complete mathematical checkpoint. Correct the
   return or complete missing work without changing its target.

## Carry out the mathematics

Work toward the exact assigned statement and deliverables. Use the permitted
sources, controls, definitions, and interfaces. Complete the actual derivation,
construction, calculation, repair, or examination that the assignment requires.
Track the first unjustified implication and remediate it when possible. Do not
weaken the target to make the stage pass.

Write the actual mathematical state early in the assigned output directory.
Update it after a substantive derivation, before changing mechanisms, and before
a long calculation. Include the definitions in use, checked imports, completed
argument, and exact remaining implication. A useful checkpoint lets a fresh
context continue the mathematics from evidence.

Respect the packet's context boundary. Do not inspect a claimant's private
reasoning, sibling reviews, a withheld competing solution, or an unlisted proof
when the role excludes it. Separate invocations provide fresh agent context;
they do not themselves create an operating-system access boundary. Do not claim
stronger isolation than the run supplies.

Use `result_template` to write `output` according to `result_schema`. Select a
decision from `decisions`. Give every item its own `scope_id`. Include the
statement and the list of dependencies with a proof. Resolve report and
evidence paths in the assigned output directory. A
`formalize` packet can additionally authorize the exact bound solution-module
paths in `authorized_write_paths`, obtained by the helper from the existing
native proof binding. That role may edit those paths and perform the separate
bound native research-task's proof work under its own rules, including its
required source commit and native proof gate. This permission does not extend
to unrelated project files or to advancing the parent research campaign.
Include exact statement and packet bindings, the sources actually consulted,
the argument supporting every claimed conclusion, the required evidence paths,
and the stage decision supported by that evidence. Keep operational problems,
invalid arguments, counterexamples, formal certificates, semantic mismatches,
and originality comparisons distinct.

A role's decision is a proposal to the native workflow. It does not certify its
own proof, approve a changed target, satisfy a native proof gate, merge its own
candidate into established shared knowledge, or close the campaign. The
workflow's separate checks and designated roles perform those operations.

## Return

After writing the assigned output, report its path and the concrete mathematical
result or remaining obstruction. Do not edit native run-state files or advance
the parent campaign. Use the separate authorized research-task's native commands
only when the formalization assignment requires them. Never manufacture a
receipt, verifier result, reviewer identity, or completion record.
