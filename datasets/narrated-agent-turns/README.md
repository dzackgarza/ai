# Narrated agent turns

Claude Code agent turns that report on the work or on the agent in place of the content the owner needs: the owner's next message calls the turn process narration or asks why the agent reports it. The owner's messages are not stored. The accepted counterpart is [completed-agent-turns](../completed-agent-turns/README.md).

Each line of `turns.jsonl` is one turn: `harness`, the `source` session path in `~/agent-transcripts`, the `line` in that session, and the `agent_turn` text.

The turns are from the Claude Code sessions of `~/agent-transcripts/hosts` as of 2026-12-04. A turn is in the set when the next owner message contains "narrat", "why are you reporting" or "why are you telling me". Codex sessions were not searched.
