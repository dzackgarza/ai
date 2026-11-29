---
name: reading-transcripts
description: "Use when reading a previous CLI agent session or transcript log."
context: fork
model: sonnet
---
# reading-transcripts

## Task

Claude Code runs this skill in a forked subagent, so the parsed transcript stays out of
the caller's context. The request is:

$ARGUMENTS

Answer the request and return only the report. The report contains:

- the answer;
- each session identifier you read (path or ID);
- the verbatim transcript lines that support each claim, as short quotes.

Mark a claim that no transcript line supports as "not found in the inspected sessions",
and name the sessions inspected.

## Overview

Provides paths and parsing scripts for reading historical transcript logs from various
CLI agent harnesses.

Intelligent agents can use this information to locate past conversations, list
historical sessions, and extract plain-text transcripts from otherwise dense
JSONL/database formats in order to answer user questions about past work.

## Navigation

- Use this skill for transcript discovery and parsing across supported harnesses.

- Use [[opencode-cli/SKILL|opencode-cli]] for OpenCode manager command forms and repo-local server setup.

- Use `opencode-plugin-development` when transcript evidence is part of plugin proof or
  audit work.

## Quick Reference

| Action | Command |
| --- | --- |
| **1. List ALL sessions** | `python ~/.agents/skills/reading-transcripts/scripts/list_all_sessions.py` |
| **2. Parse any transcript** | `python ~/.agents/skills/reading-transcripts/scripts/parse_transcript.py --harness <harness> <identifier>` |
| **3. List what the user typed (Claude Code)** | `python ~/.agents/skills/reading-transcripts/scripts/claude_user_messages.py [--unclassified] <session.jsonl>` |

For `--harness opencode`, the dispatcher delegates to:

```bash
uvx --from git+https://github.com/dzackgarza/opencode-manager.git \
  ocm transcript <session-id>
```

`--from` is required: without it `uvx` passes `ocm` to the package as a subcommand, and
the call fails with `Unknown command "ocm"`. `ocm` talks to a running OpenCode server
at `OPENCODE_BASE_URL`; with no server at that address it fails with `Connection
refused`. See [[opencode-cli/SKILL|opencode-cli]] for the server setup.

Other harnesses still use the local parser scripts in this skill.

OpenCode transcripts always go through `ocm transcript`. If that surface is
insufficient, file an issue instead of adding `opencode export`, `OPENCODE_BIN`, or a
local fallback parser.

**Example Workflow:**

```bash
# 1. Find the most recent session
python ~/.agents/skills/reading-transcripts/scripts/list_all_sessions.py

# 2. Parse the transcript from the top result (pipe to tail to see the end!)
python ~/.agents/skills/reading-transcripts/scripts/parse_transcript.py --harness claude ~/.claude/projects/my-project/session.jsonl | tail -n 200
```

## The user's own messages

Use this when the task is to learn what the user taught, corrected or expected in a
session: a takeover, an audit of durable records, a "why was this not documented"
question.

In a Claude Code JSONL the `user` role also carries tool results, system reminders,
compaction summaries, subagent hand-backs and scheduled prompts. The parser prints
them all as `[USER]`, with no timestamp. `claude_user_messages.py` prints only the
text the person typed (`origin.kind == "human"`, and the messages sent while a turn
was running), each with its timestamp and its JSONL line number. Read every message
it prints, in order. A terse message ("continue", a one-line objection) takes its
meaning from the assistant text before it: read that text at the printed line number
before you state what the message taught.

Run it once more with `--unclassified` and judge the extra entries by hand. A typed
message can survive only inside an `api-request-blob` event, where no field separates
it from a scheduled prompt.

A lesson found this way is checked against the records an agent reads at the point of
the act (the repository's `AGENTS.md` and trap file, the owning skill, agent memory).
The user's wording is private: record the instruction or fact it carried, in your own
words, with its date.

## Abstracted Parsing

All CLI platforms use entirely different underlying data stores, complex custom JSON
schemas, and varying architectures (e.g. databases vs flat files vs hierarchical
directories).

**NEVER attempt to read raw `.jsonl`, `.json`, or `.db` transcript logs manually.**
Attempting to parse them with `grep`, `cat`, or `jq` is a waste of time, burns context,
and will fail due to nested metadata, telemetry spam, and dense array structures.

You MUST bypass manual processing by feeding the identifier into the unified parser
script:

```bash
python ~/.agents/skills/reading-transcripts/scripts/parse_transcript.py --harness <type> <identifier>
```

Supported harnesses: `claude`, opencode, [[codex/SKILL|codex]], `kilocode`, `gemini`, `agy`, `qwen`, `amp`

The parser script automatically extracts user prompts, assistant text, thinking blocks,
tool calls, and truncated tool results, outputting them in a clean, chronological
format.

## Verifying Subagents

When an agent (especially in OpenCode or Claude Code) launches a subagent, the subagent
runs in its own entirely separate session.
The main agent **only sees the final summary** returned by the subagent.

Because the main agent doesn’t see the subagent’s actual transcript, it will often
confidently hallucinate that the subagent completed all its work perfectly, even if the
subagent failed or skipped steps.

To verify what a subagent actually did:

1. Look at the tool result for the subagent in the main transcript.

2. Find its distinct session ID (e.g. `ses_<uuid>`) or file path (`rollout-*.jsonl`,
   `tasks/<uuid>.output`).

3. Run the parser script specifically on that subagent’s identifier to read its isolated
   workflow.

## Common Mistakes

- **Trusting subagent summaries blindly:** Main agents only receive the final summary
  message of a delegated task and will often confidently assume incomplete work was done
  perfectly. Always track down the subagent’s actual session ID or output file if you
  need to verify its work.

- **Reading from the top (head):** Sessions are long and often continued over days.
  The tasks at the beginning of the file may be completely unrelated to the current
  work. **Always start by piping the output to `tail -n 300`** to understand the most
  recent, relevant context before searching upward.

- **Misunderstanding compaction blocks:** When you see a compaction marker/block in a
  transcript, **it is NOT a placeholder that omits text**. It literally just marks WHEN
  a compaction event HAPPENED. **The IMMEDIATELY NEXT message after the compaction
  marker is ALWAYS the compaction summary** containing all the important information
  from the compacted conversation.
  Never skip past compaction summaries—they contain the preserved context.

* * *

## Compaction Events

**CRITICAL: Compaction does NOT remove or replace any content.
The transcript is VERBATIM.**

**What compaction looks like in transcripts:**

```
[ASSISTANT]
...original conversation continues...

[ASSISTANT]
<compaction>  ← INFORMATIONAL CUE: "A summary follows"

[ASSISTANT]
## Summary of Previous Conversation
- Key decision: We chose approach X because...
- Open issue: Need to verify Y...
- Next step: Implement Z...

[USER]
...conversation continues normally...
```

**The compaction block is NOT a replacement.** It is an **informational cue** that
precedes a compaction summary.
**ALL previous conversation remains in the transcript, verbatim, unchanged.**

**What actually happens:**

| Event | What’s in the transcript |
| --- | --- |
| Before compaction | Full conversation, verbatim |
| Compaction trigger | `<compaction>` marker ADDED (not replaced) |
| Compaction summary | Summary ADDED as next message |
| After compaction | **Everything still there** - original + marker + summary |

**Rule:** The compaction block is just a **marker** indicating “a summary follows.”
**Nothing is omitted, truncated, or replaced.** The summary is **additional context** to
help the agent quickly reference prior decisions, but **all original messages remain
fully intact and readable.**

**Why the summary exists:** The compaction summary helps agents quickly reference key
decisions without re-reading the entire prior conversation.
It is **supplementary**, not a replacement.

**When reading transcripts:** You can safely read the summary for quick context, but
**the full original conversation is always there** if you need details.
Nothing was lost.

* * *

## 🛠️ Developer / Debugging Reference

The wrapper scripts abstract away the locations of the underlying data.
If the scripts break, you should attempt to read these directories to debug the schemas
and fix the python parser scripts before reverting to manual scanning.
These directories serve as the 100% provable source of truth.

| Harness | Storage Architecture | Raw Path |
| --- | --- | --- |
| **Claude Code** | Flat JSONL per project | `~/.claude/projects/<slugified-project-name>/*.jsonl` |
| **Qwen Code** | Flat JSONL per project | `~/.qwen/projects/<slugified-project-name>/chats/*.jsonl` |
| **[[codex/SKILL|Codex]] CLI** | Hierarchical Date JSONL | `~/.codex/sessions/<YYYY>/<MM>/<DD>/rollout-*.jsonl` |
| **Gemini CLI** | Flat JSON Array per project | `~/.gemini/tmp/<project-name>/chats/*.json` |
| **Antigravity CLI (`agy`)** | Conversation database per session | The parser uses the official `agy acp` `session/load` history replay with the conversation ID |
| **Kilocode** | Flat JSON Array per task | `~/.kilocode/cli/global/tasks/<taskId>/api_conversation_history.json` |
| **OpenCode** | SQLite: `~/.local/share/opencode/opencode.db` (tables `session_v2`, `session_message` with `session_id`, `type`, `seq`, `time_created`, JSON `data`) | Delegated via `uvx --from git+https://github.com/dzackgarza/opencode-manager.git ocm transcript <session_id>`. |
| **Amp CLI** | Abstracted Cloud/Local | Hidden *(Exported via CLI `amp threads markdown`)* |
