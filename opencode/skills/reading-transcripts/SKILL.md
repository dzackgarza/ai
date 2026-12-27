---
name: reading-transcripts
description: "Use when locating, reading or comparing agent sessions and tool results in the shared memory database."
context: fork
model: sonnet
---
# Reading transcripts

Use the shared PostgreSQL database through `memory`. The coordinator owns
[coverage and verification](https://github.com/dzackgarza/coordinator/blob/main/specs/010-shared-memory-database/spec.md).

1. For coverage claims, compare `memory status` with the sessions in scope.
   Check actual origins with `memory sql 'SELECT DISTINCT origin, harness FROM session'`.
   The coordinator specification describes intended coverage. The `underived`
   view mixes files and individual rows. Check the relevant source locators
   before attributing a search miss to an absent session.
2. Locate a passage with `memory search 'phrase' --kind session --since YYYY-MM-DD`.
   Use `--host` and `--harness` only for a requested restriction or to isolate a hit.
   For session hits, `--since` starts at midnight UTC and uses the session
   start when the message time is missing. The hit ID is `SESSION:MESSAGE`.
   `memory show 42:10 --count 20` reads forward from message 10 in session 42.
   Start earlier to see the request. Message numbers start at 1.
3. For counts or a time interval, use `memory sql` with a read-only query.
   Search returns at most 20 hits. Join `message.session_id` to `session.id`,
   filter `message.time` with explicit time zone and bounds, and keep
   `session.origin`, `session.harness`, `session.id` and `message.n`.
   Check null times in SQL. The CLI displays a missing time as the Unix epoch.
   State how you treated missing times and repeated records.
4. Check the original command, result and later retry. A Claude user turn can contain
   tool output. Distinguish it from human input. Verify delegated work in the worker
   session. Searchable Codex messages can omit tool results. Check the
   [stored events](#stored-events) for the request, action and result.

Cite session and message identifiers with short diagnostic excerpts. Keep private
prompts private. State the limits of the inspected records when evidence is missing.

## Stored events

`memory export-meta SESSION` identifies the file that `memory export SESSION --to -`
streams. Always specify the destination. The default writes to the original path.
One session can link to several files. An export can select a worker file or
a fork and omit events from the parent. List the sources before counting events
or concluding that an event is absent. Substitute the numeric session ID.

```sh
memory sql "SELECT f.path, v.id, v.blob_id, b.size
FROM session_source s JOIN source_version v ON v.id=s.version_id
JOIN source_file f ON f.id=v.file_id JOIN blob b ON b.id=v.blob_id
WHERE s.session_id=$session ORDER BY f.path, v.id"
```

For a specific file, set `blob` to its `blob_id` and pipe the decoded bytes
to the event reader. Check the byte count against `size`.

```sh
memory sql "SELECT encode(data,'hex') FROM blob_chunk WHERE blob_id=$blob ORDER BY seq" |
  tail -n +2 | xxd -r -p | zstd -dc
```

Keep file boundaries when pairing requests and replies. Forks can repeat
the parent history. Use event IDs, times and content to count each shared
event once. Record malformed lines and resume at the next record.

## Stop hooks

Start with all attempted stops in the interval. Searching for errors misses
successful executions that made the wrong decision. Compare each reply with
the request, the work record and any action that only the owner could take.
Check both replies that drew feedback and replies that ended without it.

Check Claude's `stop_hook_summary` and the stored Codex events. Codex can
record feedback as a user-role message beginning with `<hook_prompt`.
Check its run ID for a Stop event. Separate these messages from human input.
Reconcile these events with indexed messages by session and timestamp.
A `hookPrompt` item can represent the same event. Count each decision once.
Separate interrupted turns from completed turns.
A phrase match alone cannot establish delivery
of feedback. Check the next tool results and final reply for the same turn.
If a rewrite drops an outstanding obligation, check what actually settled it.

Group recurring errors by mechanism across independent turns. Separate
execution errors, false positives, missed violations and ineffective feedback.
Keep isolated incidents out of conclusions about recurring failures.
