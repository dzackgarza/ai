---
description: "Use when a Spec Kit feature needs a new or revised specification, or a research plan must fix its Lean statement."
handoffs:
  - label: Build Technical Plan
    agent: speckit.plan
    prompt: Create a plan for the spec. I am building with...
  - label: Clarify Spec Requirements
    agent: speckit.clarify
    prompt: Clarify specification requirements
    send: true
---

Read the skill returned by `skill-cli get speckit-specify` and follow it for the
current native gate. Use the structured records named by the skill.

$ARGUMENTS
