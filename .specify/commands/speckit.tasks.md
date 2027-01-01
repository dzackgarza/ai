---
description: "Use when an approved Spec Kit design needs a dependency-ordered plan with explicit acceptance evidence and budgets."
handoffs:
  - label: Analyze For Consistency
    agent: speckit.analyze
    prompt: Run a project analysis for consistency
    send: true
  - label: Implement Project
    agent: speckit.implement
    prompt: Start the implementation in phases
    send: true
---

Read the skill returned by `skill-cli get speckit-tasks` and follow it for the
current native gate. Use the structured records named by the skill.

$ARGUMENTS
