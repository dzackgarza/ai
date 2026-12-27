---
name: reading-transcripts
description: "Use when locating, reading or comparing agent sessions and tool results in the shared memory database."
context: fork
model: sonnet
---
# Reading transcripts

Use the shared PostgreSQL database through `memory`. The coordinator owns
[coverage and verification](https://github.com/dzackgarza/coordinator/blob/main/specs/010-shared-memory-database/spec.md).
The working directory and the machine running the query do not define the search scope.

1. Run `memory status`. Check the hosts, sources and ingest times against the request.
   A successful ingest records storage. Some stored sources have no searchable session
   or note yet. Inspect the `underived` view before drawing conclusions from a miss.
2. Locate a passage with `memory search 'phrase' --kind session --since YYYY-MM-DD`.
   Use `--host` and `--harness` only for a requested restriction or to isolate a hit.
   Read the surrounding turns with `memory show SESSION:TURN --count 20`.
3. For counts or a time interval, use `memory sql` with a read-only query.
   Search returns at most 20 hits. Join `message.session_id` to `session.id`,
   filter `message.time` with explicit time zone and bounds, and keep
   `session.origin`, `session.harness`, `session.id` and `message.n`.
   State how you treated missing times and repeated records.
4. Check the original command, result and later retry. A Claude user turn can contain
   tool output. Distinguish it from human input. Verify delegated work in the worker
   session. Searchable Codex messages can omit tool results. Check the stored
   source with `memory export-meta SESSION` and pipe `memory export SESSION --to -`
   into a filter for the relevant events. An export without a destination writes
   to the original path.

Cite session and turn identifiers with short diagnostic excerpts. Keep private
prompts private. State the limits of the inspected records when evidence is missing.

## Stop hooks

Start with all attempted stops in the interval. Searching for errors misses
successful executions that made the wrong decision. Compare each reply with
the request, the work record and any action that only the owner could take.
Check both replies that drew feedback and replies that ended without it.

Use Claude's `stop_hook_summary` and Codex's `hookPrompt` items. Count each
decision once, even if the same prompt appears twice. Separate interrupted
turns from completed turns. A phrase match alone cannot establish delivery
of feedback. Check the next tool results and final reply for the same turn.
If a rewrite drops an outstanding obligation, check what actually settled it.

Group recurring errors by mechanism across independent turns. Separate
execution errors, false positives, missed violations and ineffective feedback.
Keep isolated incidents out of conclusions about recurring failures.
