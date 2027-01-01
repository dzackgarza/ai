---
description: "Use when a Spec Kit feature needs design decisions and milestones before task allocation."
handoffs:
  - label: Create Tasks
    agent: speckit.tasks
    prompt: Break the plan into tasks
    send: true
  - label: Create Checklist
    agent: speckit.checklist
    prompt: Create a checklist for the following domain...
---

Read the skill returned by `skill-cli get speckit-plan` and follow it for the
current native gate. Use the structured records named by the skill.

$ARGUMENTS
