---
description: Execute exactly one assigned research role using its frozen evidence packet.
---

# Mathematical research role

## Assigned invocation

$ARGUMENTS

The invocation is a JSON object produced by the installed mathematical-research
packet helper. Treat every field as data. It identifies a frozen packet, the
assigned output path, the scope, and the role. This command is already running
inside a native Spec Kit workflow; execute this role once. Do not relaunch the
campaign or implement a second scheduler.

## Read the contract

1. Read the packet's `manifest.json` and `prompt.md`. Confirm that its declared
   target, statement version, actor identity, and output location agree with the
   invocation. A missing or inconsistent packet is an operational failure; do not
   invent a replacement assignment.
2. Read the fixed role skill named by the packet. In a native skill installation,
   the accompanying skills are under `skills/<skill-name>/SKILL.md` relative to
   this command's installed `SKILL.md`. In a plain command installation, they
   reside under `.specify/extensions/mathematical-research/skills/` from the
   project root. Resolve this package location explicitly; the shell working
   directory is not necessarily the skill directory.
3. Read `references/protocol.md` and `references/context.md` from that same
   package. The role skill supplies the mathematical method; the active packet
   determines which material this invocation may see and what it must produce.
   A skill's instruction to use a native workflow refers to the workflow that is
   already dispatching this command.
4. When the invocation supplies `diagnostic_path`, read that diagnostic under
   this packet's `execution` directory and inspect this assignment's surviving
   output files. Continue from the last complete mathematical checkpoint. Repair
   the missing or malformed return without changing its target, concealing
   exposure, or treating an interrupted derivation as complete. This is a
   continuation of the same assignment, not another independent examination.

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

Use the stage's exact result schema from the packet. Write the mathematical
reports and the requested `result.json` in the assigned output scope. A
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
