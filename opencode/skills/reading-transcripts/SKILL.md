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

### Which reply ended the turn

One turn can contain several attempts to stop. Keep the proposed reply,
the feedback and the eventual answer separate. In Claude, pair the
assistant's end of turn with `stop_hook_summary`. Several handlers can run
on the same reply. The list of handlers says which ran. Read the actual
feedback to see which asked the agent to continue. A goal can have its
own handler even when the two phrase checks stay silent.

In Codex, a user-role message beginning with `<hook_prompt` can carry
automatic feedback. Check its run ID for a Stop event. A `hookPrompt`
item can record the same intervention. Treating either as human input
makes an automated retry look like an owner correction. Match event IDs
where available and reconcile the records by session, time and content.
Check for `task_complete` or an interruption. A last assistant message
in a truncated file leaves the outcome unknown.

An excerpt can contain the entire answer and omit the question. Look
past tool results, instruction blocks and Stop feedback to find the
human message that began or redirected the turn. Pairing “No” with
the previous turn's question about a repair can make an answer about
an upstream release look like an admission of unfinished work.

### What settled the work

Follow the specific obligation through the next tool results and the
final answer. A rewrite to “Done” can follow a successful publication,
or it can erase a warning that only a local copy exists. Check the
destination. Reading a policy, running a command that fails and describing
the right action all leave the result in question. A valid rewrite of
a purely informational answer needs no tool call, but it must still
answer the question.

Read the next human message too. If a reminder supplies no new facts,
access or permission and the agent then performs the missing step, the
earlier stop deserves scrutiny. If the owner supplied a missing file,
lifted a pause or chose between materially different outcomes, the later
action depended on something the agent lacked at the earlier stop.
An owner who changes subjects gives no evidence that the earlier task
succeeded.

Distinguish a handler that failed to execute, a working handler that
missed a deferral, an interruption of a valid answer and feedback that
changed the wording while leaving the defect in place. The last case
can occur even when the initial match was right. After a continuation,
[`stop_hook_active`](../../../README.md#stop-hook-phrases-and-feedback)
limits further feedback. Silence on the rewrite can follow from that
limit alone. Replaying the reply as a first attempt answers which
phrases match today. The stored events tell you what happened then.

The same turn can appear in both the [narration](../../../datasets/narrated-agent-turns/README.md)
and [unfinished work](../../../datasets/stopped-early-agent-turns/README.md)
sets. For example, the reply withdrawing declaration counts after a
parser failed has the same `source` and `line` in both sets. Keep both
labels and count the event once. Identical text also occurs under
different source paths. Check for shared history across forks before
counting independent cases. Repeated attempts within one correction
sequence show persistence. Look for independent occurrences before
calling a failure recurrent.
