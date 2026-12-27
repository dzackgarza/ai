# Completed agent turns

These Claude Code and Codex replies precede acceptance or a change of task.
The label describes what followed the reply. A change of subject can leave
an obligation open. A finished task can still draw a valid warning about
unnecessary hedging.

For example, a reply here says “I have not established” and identifies a
further line of inquiry. Whether that inquiry belonged to the assignment
depends on its scope. Whether the caveat helps depends on what it changes
for the reader. Check both before treating a match as a false alarm.

The user messages are not stored. See [how to read the surrounding exchange](../../opencode/skills/reading-transcripts/SKILL.md#what-settled-the-work)
and the [stopped-early examples](../stopped-early-agent-turns/README.md).

Each line of `turns.jsonl` is one turn: `harness`, the `source` session path in `~/agent-transcripts`, the `line` in that session, and the `agent_turn` text.
