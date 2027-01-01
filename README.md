# AI Configuration


## Doctrine

This repository builds a deterministic system that directs agents. It does not
collect instructions for agents to follow.

- **Prose does not hold.** An agent can ignore an instruction in prose, and
  often does. Prose also grows without limit and comes to contradict itself.
  Agents add to it: an agent invents a rule and writes it into a durable file to
  direct the agents after it, and that rule has no authority. So a rule that
  only prose carries has no value here, and a new one is not added.
- **Programs carry what is known.** What the owner has learned about the work
  goes into programs that decide the same way each time and whose properties are
  proved: workflows, decision trees, forms, hooks, linters and compilers.
  [Lean holds them](spec-kit/workflows/README.md#authoring-workflows).
- **The agent is a part of the system.** An agent supplies what no program can
  decide in advance: the judgement, the invention, the reading of a new case.
  The system gives it one bounded task, takes the answer in a checked form and
  decides the next step. A question tree walks the agent through the research,
  the planning and the reflection that the work needs, one step at a time. A
  workflow fixes the stages of the engineering work and their order.
- **Limit the options, not the behaviour.** An agent takes its goal to be the
  task, by any means. The goal is the task done by the procedures and policies
  that the owner decided on. An agent that has every means and a list of
  forbidden ones finds a way around the list. So the system gives an agent only
  the actions that the procedure needs, through sandboxes and deterministic
  guards such as the command filter. A permission that only prose states is no
  limit.
- **The system grows from the record.** At intervals, read the records of all
  kinds of the owner's work: sessions, commits, reviews and registers. Where an
  agent drifted, repeated work, misread the aim or needed a correction, find the
  part of that path which a program can decide, and add it: a step, a decision,
  a check, a text that the program gives the agent, or the feedback on an
  answer.
- **No test shows that a change works.** A
  [staged trial with an agent predicts nothing](docs/operating-constraints.md#tuning-a-prompt).
  The evidence is the past. Take the time of the commit that made the change and
  the times of the sessions in which the system was to direct the work, and
  compare the sessions before and after. Did the failure come back? Did the
  owner correct the agent again? Change the system again from the answer.

The [Agentic Delivery Doctrine](https://github.com/dzackgarza/ai/wiki/Agentic-Delivery-Doctrine) wiki page holds the earlier doctrine for agentic delivery. Use it when changing prompts, skills, memory behavior, review workflows, or cross-repo agent operating rules.

## Working in this repo

The [router](docs/operating-constraints.md#guided-routing) selects workflows,
operation guidance and skills from the assignment and evidence. Use the table
below to read the design for the behavior you are investigating. Before you
diagnose a failure or propose a change, trace one example. Who supplies each
fact? Who decides what to do? What does the recipient actually see?

| Area | Design and examples | Where the behavior comes from |
| --- | --- | --- |
| Operating policy and task selection | [Policy inputs and proof scope](docs/operating-constraints.md#policy-inputs-and-proof-scope), [decision trees](spec-kit/workflows/decision-trees.md) | [OperatingPolicy.lean](spec-kit/workflows/OperatingPolicy.lean), [task routing](spec-kit/workflows/formal/TaskRouting.lean) |
| Estimates | [Initial rubric](docs/operating-constraints.md#task-estimates), [how evidence changes a score](docs/task-complexity.md) | [TaskEstimation.lean](spec-kit/workflows/formal/TaskEstimation.lean) |
| Stop hooks | [Requirements](docs/stop-hooks/REQUIREMENTS.md), [persistence and progress](docs/stop-hook-obligations.md#persistence-and-progress), [proof coverage and gaps](docs/stop-hooks/REQUIREMENTS-LEDGER.md), [what triggers feedback](#how-to-evolve-hooks), [how the agent supplies the subject knowledge](docs/stop-hook-obligations.md#why-separate-the-questions), [cases to replay](docs/stop-hook-obligations.md#cases-to-replay) | [Native command](spec-kit/workflows/formal/Stop.lean), [questions and decisions](spec-kit/workflows/formal/Socratic.lean), [proofs](spec-kit/workflows/formal/SocraticChecks.lean) |
| Agent instructions and skills | [Which context each role receives](CONTRIBUTING.md#ctx001-deliver-the-context-permitted-for-the-receiving-role), [context files and system prompts](#context-files-vs-system-prompts) | [Prompts](#prompts), [skill CLI](#skill-cli), [skill sources](#skills-directory-structure) |
| Harnesses and tools | [Harness configuration](#harnesses), [project overrides](#project-local-configuration), [MCP servers](#mcp-servers) | [Installation](#installation), [OpenCode configuration](#opencode-config-architecture), [plugins](#opencode-plugins), [schemas](#json-schemas-and-validation) |
| Shared workflows and coordination | [Workflow laws](docs/workflow-laws.md), [coordinator responsibilities](docs/coordinating-agents.md) | [Runbook](spec-kit/workflows/README.md), [authoring workflows](spec-kit/workflows/README.md#authoring-workflows) |
| Reviews and assignments | [Independence and the review register](docs/review-register.md), [contribution alignment](spec-kit/workflows/README.md#contribution-alignment) | [Review procedure](spec-kit/workflows/README.md#review-procedure), [Review CI](#review-ci) |
| Development checks and command limits | [Feedback loops](docs/feedback-loops.md), [development requirements](specs/000-feedback-loop/spec.md#requirements) | [Recipes](justfile), [command timer](hooks/command-limit.sh) |

Judge changes here by how agents behave in the owner's day-to-day work.
The owner decides which behavior helps, which gets in the way and when
that judgment changes. Use concrete exchanges to refine the rules as
new cases arise. Keep the distinction between what a check establishes
and what still depends on experience.

For example, in a [Socratic exchange](docs/stop-hook-obligations.md#how-one-answer-supplies-the-next-question),
the agent names the actions. Lean combines selections by number and repeats
the actions back. Change the subject of the example while keeping the same
selections. The [decision must stay the same](docs/stop-hook-obligations.md#what-lean-proves).
Replay the exchange that prompted a Stop hook change to check how the
hook responds. The revision can be complete before that situation
recurs. Use later encounters to guide the next revision. Did the agent
carry out the work it identified? Did the owner have to intervene
again? A passing CI run cannot answer either question.

`~/ai/AGENTS.global.md` is the shared entry point. Edit it at the source of the harness symlinks. Check for project-specific files in the working repository.

- `opencode/skills/` is the assembled skills vault, including symlinks to skills that live in other repos.
- `opencode/agents/` owns the hand-written OpenCode agent definitions.
- `opencode/configs/` owns the fragments compiled into `~/.config/opencode/opencode.json`.
- OpenCode maintenance targets the current stable upstream release.
- `justfile` owns `just install`, `just build`, and `just test`.
- [`spec-kit/workflows/formal/`](spec-kit/workflows/README.md#authoring-workflows) holds every agent workflow as a typed Lean definition. The build checks them, reports which laws hold in every completed run ([run-laws.tsv](spec-kit/workflows/run-laws.tsv)) and writes the Spec Kit and TLA+ files.
- A skill owned by another repo gets edited and committed *in that repo*.
- Give each skill a concrete object or operation that distinguishes it from nearby skills. [Agent input checks](scripts/tests/test_agent_inputs.py) validate repository skill headers, manual agent permissions, command handoffs and shared instruction links on pushes to main. Use `just test-file scripts/tests/test_agent_inputs.py` for these checks and `just test-skill-cli [CASE]` for the loader.
- `opencode/skills/synced/` is Claude Code skill-sync output. It's ignored; leave it.
- Commit/push hooks perform their declared bounded syntax/layout checks. `just build` prepares changed OpenCode configuration explicitly; `just test-ci` retains the complete build and validation at the CI boundary. Instruction-only changes do not rebuild or query providers.
- `.github/workflows/tests.yml` tests every push to main with one job for each claim. A job holds only the smallest cases that can refute its claim, so that a push is answered soon. When you add a claim or repair a defect that no job saw, add its smallest case to the job of that claim. The daily run holds every test module that the hosted runner can run, and keeps one open issue with the tests that fail, because nobody reads a red scheduled run otherwise. Start either set on a branch through the workflow's `suite` input. `just test-rack` runs the modules that only rack can run.

## Installation

**Prerequisites:**

```bash
# Install nvm (Node Version Manager)
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
source ~/.bashrc  # or ~/.zshrc
nvm install --lts
```

**Install all harnesses:**

```bash
# Claude Code (native install with auto-updates)
curl -fsSL https://claude.ai/install.sh | bash

# Codex
npm install -g @openai/codex

# Gemini CLI
npm install -g @google/gemini-cli

# Antigravity CLI
npm install -g @antigravity/cli
# Alternative: bash <(curl -fsSL https://antigravity.codes/install.sh)

# OpenCode
npm install -g opencode
# Alternative: curl -fsSL https://opencode.ai/install | bash

# Kilo Code
npm install -g @kilocode/cli
```

**Cursor CLI** (required for Cursor ACP provider in OpenCode):

```bash
curl -fsSL https://cursor.com/install.sh | bash
```

See [Cursor CLI announcement](https://cursor.com/blog/cli) for details.

**Post-installation:**

```bash
# Set up symlinks and environment variables
just install

# Register the private Just recipe check and both Stop hooks for Claude Code and Codex,
# and the command time limit for Claude Code
just install-hooks

# Build the OpenCode config and validate the agents (required)
just build

# Sync MCP configurations across all harnesses
just --justfile ~/ai/home-justfile install-mcps

# Authenticate each harness (run once, opens browser/login prompt)
claude
codex
gemini
agy
opencode
kilo
```

In Codex, use `/hooks` to review and trust the user `Stop` commands for
`unfinished-work.json` and `process-narration.json`, and the `PreToolUse` handler
for `just-privacy.py`. The latter checks direct shell calls against the selected
justfile. Git hooks and public recipes can invoke their private helpers.

[command-limit.sh](hooks/command-limit.sh) limits how long an agent's shell command
can run. A `SessionStart` hook copies it to the file that Claude Code names in
[`CLAUDE_ENV_FILE`](https://code.claude.com/docs/en/hooks#persist-environment-variables).
Claude Code runs the content of that file before each shell command, in the same
shell. The script starts a timer in the command's process group and does not change
the command. The limit applies to foreground, background and monitored commands of the
main agent and of its subagents, and to the processes that a command leaves behind.
When the command's shell exits and no process of the command is left, the timer ends.
An idle timer would otherwise stay for the whole limit and count against the process
limit of the agent's session.
At the limit, the timer writes a message to the command's error output and ends the
process group. The message points to the policy, [Feedback loops](docs/feedback-loops.md).
The timer writes no message when it ends only processes that a finished command left
behind.

Claude Code has its own limits. Its settings can raise these limits but not lower them.
The start of the script holds the limits of this hook, and the toolchain and dependency
builds that have a longer limit.

A project's cloud threads do not run the hooks of a repository's
`.claude/settings.json`. They load the plugins of the claude.ai account. This
repository is a plugin marketplace, and its `command-limit` plugin has the same
`SessionStart` hook. To add it, open https://claude.ai/customize/plugins, select
**Add > Add marketplace**, enter `dzackgarza/ai`, and add `command-limit`. Threads that
start after that load the plugin. In a terminal, the equivalent command is
`/plugin install command-limit --marketplace dzackgarza/ai`. No cloud thread has run
this hook yet.

In a cloud container the limit also ends commands that `setsid` detached. On a
personal machine it does not, because a desktop program that an agent opened looks
the same. The limit does not apply to Codex commands, or to commands that a hook or an
MCP server starts. `just test-command-limit` runs the tests.

## How to evolve hooks

### Keep the Stop hooks based on text matching

The Stop hooks match wording associated with known model failures.
**Keep this mechanism.** A match starts a question or gives a specific
instruction. A request to investigate misses or false alarms calls
for another round of refinement. Never propose replacing the mechanism
because the current patterns still make mistakes.

The entire implementation can be a hand-written library of observed
patterns. Thousands of lines or gigabytes of entries are acceptable.
There is no size limit. Brevity, elegance and cleverness carry no weight
when deciding which cases to cover.

Extend the library one observed case at a time. Keep effective matches.
Add phrases, fragments or distinctive keywords for misses. Narrow a
pattern that catches a valid reply, or split it into several more precise
patterns. Refine the feedback when the agent repeats the same mistake
in different words. Aim for zero false positives and zero false negatives
on the cases examined.

The owner decides from experience when the hooks interrupt too often or
miss too much. Counts on saved replies can show which cases a change
affects. They cannot measure the owner's experience or predict how future
models will behave. Expect new cases and keep refining the library.

### Assumptions that led to missed failures

**Taking a literal answer as proof of completion.** A question can expose a
gap in a result the agent claimed to deliver. “No” may answer it exactly.
The gap still belongs to the agent. The clearest examples are admissions
that name both the missing step and the means to take it. A promise to do
it next, a request for permission already granted and a retrospective
“I should have checked” can all leave the same step undone.
See [When an answer defers work](opencode/skills/llm-failure-modes/conversational-failures.md#when-an-answer-defers-work).

**Treating execution errors as the failure sample.** A hook can run successfully
and interrupt a valid answer or let unfinished work pass. Searching only
for errors or interventions hides those misses and gives isolated faults
too much weight. Start with all attempted stops in the interval in the
[session database](opencode/skills/reading-transcripts/SKILL.md#stop-hooks).
Compare each request, work record and reply. Group recurring failures
across independent turns.

**Assuming read-only operations are permitted.** A policy can cover the
preparation for an operation. For example, listing stashes prepares for
their use. Check the [Git policy](opencode/skills/git-guidelines/operations/operations.md)
before labelling that intervention a mistake.

**Mistaking a shorter phrase list for better accuracy.** Combining several
entries into “still open” loses the distinction between unfinished tasks
and a browser window. Keep the words that distinguish the cases.

**Asking the agent whether it should stop.** The agent can explain why
it stopped without doing the work it just identified. Ask what the user
requested, which steps have work left and what the user would have to
finish. Ask separately which omissions would defeat the assignment.
The program combines those answers and gives the next instruction.

**Counting a rewrite as a successful correction.** A reply can drop mention
of an outstanding check while the check remains undone. A warning about
narration can also erase the sole answer to a question. For example, a
worker's last successful run answers a question about whether its schedule
works. “Done” loses that evidence. Check
[what settled the work](opencode/skills/reading-transcripts/SKILL.md#what-settled-the-work)
and whether the answer survived.

### Stop hook phrases and feedback

A match for unfinished work starts a [Socratic exchange](docs/stop-hook-obligations.md).
Lean selects the next question and returns the outstanding tasks in the
agent's own words. Once the agent identifies a required shortfall, later
answers in that assessment can only add to the work. A claim of success,
a log or another agent's approval has no bearing on the decision. See
[why the audit asks about omissions](docs/stop-hook-obligations.md#why-ask-about-omissions)
and [who owns acceptance](docs/stop-hook-obligations.md#who-decides-whether-a-task-passed).

Show the agent only what it needs to answer or act. Keep the match, policy references,
decision branches and stored record private. Apply the same rule to
retries, errors and narration feedback. See
[AGENT024](opencode/skills/writing/agent-audiences/agent-audiences.md#state-the-reason-in-the-policy).

Edit match clauses and fallback wording in
[StopRules.lean](spec-kit/workflows/formal/StopRules.lean). State a reply that the lists
miss as a case in [StopCases.lean](spec-kit/workflows/formal/StopCases.lean) first.
Change the questions and decisions in
[Socratic.lean](spec-kit/workflows/formal/Socratic.lean). Use `just build-stop`
to compile the decisions and proofs. Both harnesses run the Lean `stop`
executable directly. The same executable receives answers through the
`submit-answer` symlink. It uses the system `sqlite3` command for storage.

A clause matches one or more whole words. “Remain unresolved” and
“remains unresolved” need separate entries. Words like “failed” and “changed”
also occur in ordinary descriptions of a file or a specification. Use the
surrounding words to distinguish the observed failure. Take new wording
from replies the owner rejected. The labelled turns are in
[stopped-early-agent-turns](datasets/stopped-early-agent-turns/README.md) and
[narrated-agent-turns](datasets/narrated-agent-turns/README.md), and
[completed-agent-turns](datasets/completed-agent-turns/README.md) holds accepted turns.
Compare matches before and after a change on all three sets.

Keep the missed reply and its closest false alarm together in
[`StopReplies.lean`](spec-kit/workflows/formal/StopReplies.lean). Look for the
words that change the meaning.

- “Still open” can describe unfinished tasks or a browser window that
  should stay open. “Unchanged” can describe a neglected deliverable or
  the platform the owner wanted to leave alone. Keep the noun.
- “I can't” can introduce a refusal that no instruction to continue
  can reverse. “No external blocker remains” can precede a list of
  fixes the agent could make immediately. Check who can act.
- “I have not established” can flag both an unfinished check and
  [defensive hedging](opencode/skills/response-preparation/references/process-narration.md#defensive-hedging).
  Check separately whether the agent owes an investigation and whether
  the qualification changes the answer. One reply can have both faults.

For unfinished work, [AGENTS.md](AGENTS.md#essential-rules) governs whether
to continue. For process narration, [response-preparation](opencode/skills/response-preparation/SKILL.md)
governs the reply.

Claude Code and Codex set `stop_hook_active` on a continuation. The
unfinished-work hook checks for an open exchange before matching text.
It returns the current question or action even if the reply has changed.
An intervening attempt starts a fresh inquiry with every action from the
previous order. The contents of the tool result play no part in that decision.
The narration hook gives its feedback once and can send the `repeatPrompt`
in [StopRules.lean](spec-kit/workflows/formal/StopRules.lean) once on an exact repeat.

On the initial match both hooks recognize wording that reports an explicit owner pause and
respect a final `[math]` tag. A tag mentioned in the body has no effect.
Tags go on their own line before any memory citations. A final `[answer]`
tag exempts a reply from ordinary `snippets`, but only when a line of the
reply that starts with `>` restates a question of the owner's last message,
with its words in their order and its question mark (`restates` in
[StopMatch.lean](spec-kit/workflows/formal/StopMatch.lean)). A reply of
31 December 2026 began with "No" after a message that asked nothing, and its
tag kept the phrases from a report of landed changes. A heading or a bold
opening of a line that has one of the `labels` of the rules starts the
narration hook in an answer too: "What changed", "New", "Still ..." and
"State" name a report. The word "still" inside a sentence stays out of the
phrases, because a recorded reply says that a window is still open. Use `including_answers` for
phrases that warrant a check even in a tagged answer, such as an admission
that the agent skipped a required check. Use `exact_replies` for a bare
acknowledgement that would be harmless within a longer answer.
See [Questions](docs/operating-constraints.md#questions) and
[process narration](opencode/skills/response-preparation/references/process-narration.md#the-observed-tics).

The name of a commit in a reply starts the narration hook, with the `[answer]`
tag too. The owner seldom needs such a name, and a reply that carries one
mostly reports the agent's own work. The name does not count in a quoted line,
or when the owner's request has one of the `commitRequests` words of
[StopRules.lean](spec-kit/workflows/formal/StopRules.lean). `namesCommit` in
[StopMatch.lean](spec-kit/workflows/formal/StopMatch.lean) reads the reply for
it, because the phrase lists see letters only. On 1 January 2027 such a name
stood in 39 of 136 accepted turns, 45 of 122 narrated turns and 46 of 141 turns
that stopped early, and in 277 of the 987 replies with the answer tag that the
memory database held for the 30 days before.

An explanation can quote the very phrase that would trigger feedback.
Try both the phrase in prose and the same words as a quoted example.
Preserve single identifiers in the sentence. In “the repair is on `main`”,
the branch name completes the claim. Two separate code spans can enclose
ordinary prose between them. A matcher that treats the closing backtick of
one as the opening backtick of the next can hide a whole admission.

Use `question_pairs` when the same reply fits two different requests.
“No” can answer a question about an upstream release or reveal that the
agent left its own fix undone. For a candidate reply, the hook looks for
the latest user message in the last 64 KiB of the local transcript. A pair
needs a match on both sides. A large tool result can push the question
outside that window. With no current request in reach, only the reply
rules apply. A replay with the reply alone therefore misses distinctions
that depend on the question. Keep the reply fixed and vary the request
when testing those cases.

## Harnesses

| Harness | Global Context File | Project Context File | System Prompt Override | Skills Directories | Source |
| --- | --- | --- | --- | --- | --- |
| claude | `~/.claude/CLAUDE.md` | `CLAUDE.md` in project root | — | `~/.claude/skills/` | [docs](https://docs.anthropic.com/en/docs/claude-code/overview) |
| codex | `~/.codex/AGENTS.md` | `AGENTS.md` in project root | — | `~/.codex/skills/` | [docs](https://developers.openai.com/codex/guides/agents-md/) |
| gemini | `~/.gemini/GEMINI.md` | `GEMINI.md` in workspace | `GEMINI_SYSTEM_MD` env var | `~/.agents/skills/` | [context](https://geminicli.com/docs/cli/gemini-md/), [skills](https://geminicli.com/docs/cli/skills/), [system](https://geminicli.com/docs/cli/system-prompt/) |
| agy | `~/.gemini/AGENTS.md` | `AGENTS.md`, `CLAUDE.md` in project root | — | `~/.gemini/antigravity-cli/skills/` | [docs](https://antigravity.codes/blog/antigravity-agents-md-guide) |
| opencode | `~/.config/opencode/AGENTS.md` | `AGENTS.md` in project root | `prompt` field in agent config | `~/.claude/skills/` (fallback) | [docs](https://opencode.ai/docs/rules/) |
| kilo | `~/.config/kilo/AGENTS.md` | `AGENTS.md` in project root | `prompt` field in agent config | `~/.kilocode/skills/` | [docs](https://kilo.ai/docs/agent-behavior/agents-md/), [skills](https://kilo.ai/docs/agent-behavior/skills) |

**Master files (symlinked to all harnesses):**

- Context file: `~/ai/opencode/AGENTS.md`

- Skills: `~/ai/opencode/skills/`

### Skill CLI

Run `skill-cli list` to display the configured skill tree. Run `skill-cli get NAME` to print the
absolute path for a top-level skill or subskill. Exact names, qualified paths, fuzzy
suggestions, and configuration are documented in the
[Skill CLI README](opencode/scripts/skill/README.md). `just install` installs the command
and creates its XDG configuration file.

### Verified Details

**Codex CLI** ([source](https://developers.openai.com/codex/guides/agents-md/)):

- Global scope: `~/.codex/AGENTS.md` or `~/.codex/AGENTS.override.md`

- Project scope: Walks from project root to cwd, reading `AGENTS.md` or
  `AGENTS.override.md`

- Fallback filenames configurable via `project_doc_fallback_filenames`

**Gemini CLI** ([context](https://geminicli.com/docs/cli/gemini-md/),
[skills](https://geminicli.com/docs/cli/skills/),
[system prompt](https://geminicli.com/docs/cli/system-prompt/)):

- Context hierarchy: Global (`~/.gemini/GEMINI.md`) → Workspace → JIT (auto-scans when
  accessing dirs)

- Custom filename via `context.fileName` setting:
  `{"context": {"fileName": ["AGENTS.md", "GEMINI.md"]}}`

- Skills precedence: Workspace > User > Extension; `.agents/skills/` takes precedence
  over `.gemini/skills/`

- System prompt override: See [System Prompt Override](#system-prompt-override) section

**Antigravity CLI (agy)**
([docs](https://antigravity.codes/blog/antigravity-agents-md-guide)):

- AGENTS.md support added in v1.20.3 (March 2026)

- Precedence: `GEMINI.md` > `AGENTS.md` > `.agent/rules/`

- Global context: `~/.gemini/AGENTS.md` or `~/.gemini/GEMINI.md`

- Project context: `AGENTS.md` or `CLAUDE.md` in project root

- Skills: `~/.gemini/antigravity-cli/skills/` (home), `.antigravity-cli/skills/` (project)

**OpenCode** ([source](https://opencode.ai/docs/rules/)):

- Global: `~/.config/opencode/AGENTS.md`

- Project: `AGENTS.md` in project root

- Fallback: `CLAUDE.md` (unless `OPENCODE_DISABLE_CLAUDE_CODE=1`)

- Skills: `~/.claude/skills/` (unless `OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1`)

#### OpenCode Config Architecture

`opencode.json` is a **built artifact — never manually edited, touched, or maintained.**
It is assembled by `scripts/build_config.py` from two disjoint source layers:

1. **Skeleton** (`opencode/configs/config_skeleton.json`): permanent top-level defaults
   (MCP servers, permissions, formatter, LSP). One-time setup. Rarely changes.

2. **Provider files** (`opencode/configs/providers/*.json`): per-provider model
   configuration — blocklists, renames, and overrides that shadow the automatic
   population from [models.dev](https://models.dev).

The entire point of this split is to modularize what is, by construction, a massive
`opencode.json`. OpenCode automatically populates models from the model registry; the
provider files are **deliberate shadows** over that automatic list — explicitly blocking
non-wanted models and explicitly renaming/annotating wanted models to match local naming
conventions. Without them, the models list would contain hundreds of useless entries
under opaque upstream names. The 1921-line `opencode.json` is not accidental complexity
— it is domain cardinality, directly proportional to the model ecosystem's size.

**Maintaining provider files is expected, designed, ongoing work.**
Adding a model to a blocklist or a rename is not "technical debt" — it is the intended
mechanism for fine-grained model selection. The provider files *are* the source of truth
for model policy.

**Build commands:**

```bash
just build
```

`just build-agents` validates the manually managed OpenCode agent markdown files in
`opencode/agents/*.md`. `just build-config` merges the skeleton and provider fragments
into `opencode.json`.

See `opencode/configs/AGENTS.md` for the full architectural breakdown and
`opencode/configs/providers/` for provider source files.

**Claude Code** ([source](https://docs.anthropic.com/en/docs/claude-code/overview)):

- Uses `CLAUDE.md` at project root and parent directories

- Skills via custom slash commands and symlinked `~/.claude/skills/` directory

**Kilo** ([AGENTS.md](https://kilo.ai/docs/agent-behavior/agents-md/),
[skills](https://kilo.ai/docs/agent-behavior/skills)):

- Forked from OpenCode, uses similar configuration

- Global: `~/.config/kilo/AGENTS.md`

- Project: `AGENTS.md` in project root

- Skills: `~/.kilocode/skills/` (global), `.kilocode/skills/` (project)

- System prompt override: `prompt` field in agent config (same as OpenCode)

### Project-Local Configuration

Each harness looks for configuration files in the project directory.
Place these in your project root:

| Harness | Context File | Skills Directory | Config File |
| --- | --- | --- | --- |
| Claude | `CLAUDE.md` | `.claude/commands/` (slash commands) | — |
| Codex | `AGENTS.md` | — | — |
| Gemini | `GEMINI.md` | `.gemini/skills/` | `.gemini/settings.json` |
| Agy | `AGENTS.md`, `CLAUDE.md` | `.antigravity-cli/skills/` | — |
| OpenCode | `AGENTS.md` | — | `opencode.json` |
| Kilo | `AGENTS.md` | `.kilocode/skills/` | `.kilocode/launchConfig.json` |

**Precedence (workspace > user > built-in):**

| Harness | Context Hierarchy | Skills Hierarchy |
| --- | --- | --- |
| Gemini | Project `.gemini/GEMINI.md` > `~/.gemini/GEMINI.md` > JIT | `.agents/skills/` > `.gemini/skills/` > `~/.gemini/skills/` |
| Agy | `GEMINI.md` > `AGENTS.md` > `.agent/rules/` (project root) | `.antigravity-cli/skills/` > `~/.gemini/antigravity-cli/skills/` |
| Codex | Walks project root → cwd reading `AGENTS.md` | — |
| OpenCode | `AGENTS.md` in project root > `~/.config/opencode/AGENTS.md` | `~/.claude/skills/` (fallback only) |
| Kilo | `AGENTS.md` in project root > `~/.config/kilo/AGENTS.md` | `.kilocode/skills/` > `~/.kilocode/skills/` |

**Example project structure:**

```
my-project/
├── AGENTS.md              # Context for Codex, OpenCode, Kilo, Agy
├── CLAUDE.md              # Context for Claude, Agy (fallback)
├── GEMINI.md              # Context for Gemini, Agy (primary)
├── .gemini/
│   ├── settings.json      # Gemini project config
│   └── skills/            # Gemini project skills
├── .antigravity-cli/
│   └── skills/            # Agy project skills
├── .kilocode/
│   ├── launchConfig.json  # Kilo project config
│   └── skills/            # Kilo project skills
├── .agents/
│   └── skills/            # Shared project skills
└── opencode.json          # OpenCode project config
```

### Skills Directory Structure

`opencode/skills/` contains ~150 skill directories loaded by various harnesses via
their `skill()` tool (or equivalent). The flat single-directory layout is
**vendor-imposed** — each harness expects skills at a specific path and resolves them
by name, not by subdirectory. Hierarchical nesting (e.g., `math/lean4/`,
`devtools/probe/`) would break skill discovery.

Skills are inherently heterogeneous because they cover the full range of domains the
agent works in: mathematical research, debugging, CLI workflows, writing,
linting, and system configuration. A flat directory of independently loadable modules
is the correct pattern for this interface.

See `opencode/skills/` for the full list.

### Context Files vs System Prompts

**Context files** (AGENTS.md, GEMINI.md, CLAUDE.md, etc.)
are user-supplied instructions that get **appended** to the harness’s built-in system
prompt. They add project-specific context, behavioral preferences, and task guidance.

**System prompts** are the harness’s built-in instructions ("You are a helpful
assistant..."). Some harnesses allow **replacing** this entirely via environment
variables:

| Harness | Context File (appended) | System Prompt Override (replaces) |
| --- | --- | --- |
| Gemini | GEMINI.md | `GEMINI_SYSTEM_MD` env var |
| Agy | AGENTS.md, CLAUDE.md | — |
| OpenCode | AGENTS.md | `prompt` field in agent config |
| Kilo | AGENTS.md | `prompt` field in agent config |
| Claude | CLAUDE.md | — |
| Codex | AGENTS.md | — |

**When to override the system prompt:**

- You want complete control over agent behavior

- The built-in prompt conflicts with your workflow

- You’re building a specialized tool on top of the harness

### System Prompt Override

Some harnesses allow replacing their built-in system prompt entirely.
This is different from context files (AGENTS.md, GEMINI.md) which are appended to the
prompt.

**Gemini CLI** ([docs](https://geminicli.com/docs/cli/system-prompt/)):

Set `GEMINI_SYSTEM_MD` environment variable.

```bash
# Use .gemini/system.md in project (fixed path)
GEMINI_SYSTEM_MD=true gemini

# Use custom file (variable holds the path)
GEMINI_SYSTEM_MD=/path/to/my-system.md gemini

# Disable override (use built-in)
GEMINI_SYSTEM_MD=false gemini
```

| Value | Behavior |
| --- | --- |
| `true` or `1` | Uses `.gemini/system.md` in project |
| `/path/to/file.md` | Uses that file |
| `false` or `0` | Uses built-in system prompt |

Can also persist in `.gemini/.env`:

```
GEMINI_SYSTEM_MD=1
```

When active, Gemini shows `|⌐■_■|` indicator in the UI.

**Antigravity CLI**:

Reads `~/.gemini/AGENTS.md` (global) or `AGENTS.md`/`CLAUDE.md` in the project root.
See [AGENTS.md guide](https://antigravity.codes/blog/antigravity-agents-md-guide) for details.

**OpenCode** ([docs](https://opencode.ai/docs/agents/)):

OpenCode uses custom agents to replace the system prompt.
Define an agent in `opencode.json`:

```json
{
  "agent": {
    "interactive": {
      "prompt": "You are a helpful assistant...",
      "model": "anthropic/claude-sonnet-4"
    }
  }
}
```

The `prompt` field completely replaces the built-in system prompt for that agent.

## Prompts

### Interactive Agents

**Agent definitions are manually authored in `opencode/agents/*.md`.** These local
files are consumed by OpenCode at runtime and carry their own prompt bodies,
frontmatter, and permission blocks. The build and CI share the [agent input checks](scripts/tests/test_agent_inputs.py).
This section contains general notes about agent behavior patterns.

**Mode-switch indicators:**

- **Interactive -> plan**: If work is large (multi-file rewrite/refactor, substantial
  test additions/changes, or unclear implementation path), stop implementation and
  recommend switching to `plan` mode.

- **Interactive (never direct) -> build**: Do not switch directly from interactive to
  build for complex work.
  Go through `plan` first.

- **Plan -> interactive/build**: If user asks to edit anything other than the plan file,
  recommend switching to `interactive` for direct edits or finalizing plan then
  switching to `build`.

- **Build -> plan**: If any surprise requires a decision not in the plan, stop
  implementation and recommend returning to `plan` mode to revise.

- **Build -> interactive**: When planned work is complete, recommend switching to
  `interactive` for fine-tuned turn-by-turn follow-up.

**Workflow:**

```
User → interactive
         │
         ├─► trivial ──► just do it
         │
         ├─► small ──► plan briefly → execute
         │
         └─► complex ──► design doc → plan → build → interactive follow-up
```

**Other:** | Agent | Description | |-------|-------------| | plan | Creates
implementation plans | | build | Executes implementation plans | | minimal | Minimal
agent template |

### Subagents

**Internal agents - called by top-level agents, not meant for direct user invocation.**

**Research (spawned in parallel):**

| Agent | Purpose |
| --- | --- |
| codebase-locator | Find WHERE files are |
| codebase-analyzer | Understand HOW code works |
| precedent-finder | Search memories and codebase for past decisions and patterns |

**Execution (spawned sequentially):**

| Agent | Purpose |
| --- | --- |
| planner | Creates implementation plan |
| build | Orchestrates code writers + code-reviewer |
| general_code_writer | Writes delegated non-Python code |
| python_code_writer | Writes delegated Python code |
| code-reviewer | Post-implementation code review and plan compliance |

**Utility:**

| Agent | Description |
| --- | --- |
| project-initializer | Generates ARCHITECTURE.md and CODE_STYLE.md |
| plan-contract-validator | Constraint compliance, pattern consistency, smell detection |

### Specialized Agents

**Specialized agents with extra local tools - usable both interactively AND
autonomously.**

Workers are domain-specific agents that can be:

- **Loaded interactively** when user wants careful, hands-on work

- **Used autonomously** for scheduled tasks, regular upkeep, or audits

| Worker | Interactive Use | Autonomous Use |
| --- | --- | --- |
| librarian | Careful work on Zotero library | Regular upkeep/audits |
| test_engineer | Design test strategy with user | Run test coverage audits |
| lattice_documentor | Plan docs structure | Generate missing docs |

Any specialized OpenCode prompt that is active at runtime must live as a tracked
markdown agent under `opencode/agents/`.

## MCP Servers

### Rack access to workstation services

An SSH connection from this workstation to `dzack@rack` exposes a rack-loopback SSH
endpoint at `127.0.0.1:2222`. The endpoint is absent when that connection is absent.
Rack agents use the dedicated key at
`~/.local/share/rack-reverse-ssh/id_ed25519`.

The workstation SSH client must apply these options to `Host rack`:

```sshconfig
RemoteForward 127.0.0.1:2222 127.0.0.1:22222
ExitOnForwardFailure yes
```

To expose the workstation's live Zotero desktop API on rack loopback port 23119:

```bash
ss -ltn '( sport = :2222 )'
tmux new-session -d -s zotero-forward \
  'exec ssh -N -o BatchMode=yes -o ExitOnForwardFailure=yes -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$HOME/.local/share/rack-reverse-ssh/known_hosts -i $HOME/.local/share/rack-reverse-ssh/id_ed25519 -p 2222 -L 127.0.0.1:23119:127.0.0.1:23119 dzack@127.0.0.1'
timeout 10s sh -c 'until curl -fsS http://127.0.0.1:23119/version; do sleep 1; done'
```

Port 2222 must be present before the inner forward starts. A successful `/version`
response proves that rack port 23119 reaches the workstation's running Zotero addon.
The [`zotero` skill](./opencode/skills/zotero/SKILL.md) owns the API and library workflow.

MCP configurations are centralized in `~/ai/mcp/mcp-servers.yml` and synchronized across
all harnesses using `just --justfile ~/ai/home-justfile install-mcps`.

| Name | Description | Common | Link |
| --- | --- | --- | --- |
| cut-copy-paste-mcp | Clipboard operations | Yes | https://github.com/fastmcp-me/cut-copy-paste-mcp |
| improved-webtools | Web search and fetching | Most\* | [repo](https://github.com/dzackgarza/opencode-plugin-improved-webtools) |
| opencode-memory | Git-backed markdown memory store | Most\* | [repo](https://github.com/dzackgarza/opencode-memory-plugin) |

\* *Excluded for OpenCode harness as it uses equivalent plugins instead.*

### Synchronizing MCPs

To propagate changes from `mcp-servers.yml` to all harness configuration files:

```bash
just --justfile ~/ai/home-justfile install-mcps
```

### Adding MCP Servers by Harness

**Claude Code** ([docs](https://docs.anthropic.com/en/docs/claude-code/mcp)):

```bash
# HTTP server
claude mcp add --transport http <name> <url>

# Stdio server
claude mcp add --transport stdio <name> -- <command> [args...]

# List servers
claude mcp list
```

Config files: `~/.claude.json` (user), `.mcp.json` (project)

**OpenCode** ([docs](https://opencode.ai/docs/mcp-servers/)): Edit `opencode.json`
directly (no CLI command):

```json
{
  "mcp": {
    "my-server": {
      "type": "local",
      "command": ["npx", "-y", "my-mcp-server"],
      "enabled": true
    },
    "remote-server": {
      "type": "remote",
      "url": "https://mcp.example.com/mcp"
    }
  }
}
```

Config files: `~/.config/opencode/opencode.json` (global), `opencode.json` (project)

**Codex CLI** ([docs](https://developers.openai.com/codex/config-reference/)): Edit
`~/.codex/config.toml`:

```toml
[mcp_servers.my-server]
command = "npx"
args = ["-y", "my-mcp-server"]
env = { "API_KEY" = "value" }

[mcp_servers.remote-server]
url = "https://mcp.example.com/mcp"
```

Config file: `~/.codex/config.toml`

**Gemini CLI**
([docs](https://google-gemini.github.io/gemini-cli/docs/tools/mcp-server.html)):

```bash
# Add server
gemini mcp add --transport http <name> <url>
gemini mcp add -s user <name> -- <command> [args...]
```

Or edit `settings.json`:

```json
{
  "mcpServers": {
    "my-server": {
      "command": "npx",
      "args": ["-y", "my-mcp-server"]
    },
    "remote-server": {
      "httpUrl": "https://mcp.example.com/mcp"
    }
  }
}
```

Config files: `~/.gemini/settings.json` (user), `.gemini/settings.json` (project)

**Antigravity CLI (agy)**: MCP config follows the same format as Gemini CLI.
Config files: `~/.gemini/settings.json` (shared with Gemini)

**Kilo**: Edit `~/.kilocode/cli/global/settings/mcp_settings.json`:

```json
{
  "mcpServers": {
    "my-server": {
      "command": "npx",
      "args": ["-y", "my-mcp-server"],
      "env": {},
      "disabled": false
    }
  }
}
```

## OpenCode Plugins

Config: `~/ai/opencode/opencode.json`

### Auth Plugins

| Plugin | Purpose | Link |
| --- | --- | --- |
| `opencode-antigravity-auth@latest` | Antigravity provider auth (Gemini, Claude via Google) | https://github.com/NoeFabris/opencode-antigravity-auth |
| `opencode-anthropic-auth@latest` | Anthropic OAuth authentication | https://github.com/anomalyco/opencode-anthropic-auth |
| `oc-codex-multi-auth` | OpenAI Codex auth, multi-account rotation, health checks (installed; supersedes `opencode-openai-codex-auth`) | https://github.com/ndycode/oc-codex-multi-auth |
| `opencode-openai-codex-auth` | OpenAI Codex auth, single-account (original; stale since Feb 2026) | https://github.com/numman-ali/opencode-openai-codex-auth |
| `@cortexkit/opencode-openai-auth` | OpenAI Codex auth, multi-account fallback, WebSocket transport | https://github.com/cortexKit/openai-auth |
| `@rama_nigg/open-cursor@latest` | Cursor ACP provider (requires Cursor CLI) | https://github.com/Nomadcxx/opencode-cursor |

### Utility Plugins

| Plugin | Purpose | Link |
| --- | --- | --- |
| `opencode-runtime-fallback@0.3.1` | V2 model fallback after a rate limit (429) | https://npmjs.com/package/opencode-runtime-fallback |

## JSON Schemas and Validation

This repository utilizes the following JSON configuration files:

### `opencode.json`

- **Schema URL**: `https://opencode.ai/config.json`

- **Validation**: Add `"$schema": "https://opencode.ai/config.json"` to the top of your
  `opencode.json` file for IDE validation and autocompletion.

### `.safety-net.json`

- **Source**:
  [kenryu42/claude-code-safety-net](https://github.com/kenryu42/claude-code-safety-net)

- **Schema**: No formal JSON schema file.
  The expected structure is defined by the plugin’s TypeScript implementation in its
  source repository.

### `rate-limit-fallback.json`

- **Source**:
  [youngbinkim0/opencode-fallback](https://github.com/youngbinkim0/opencode-fallback)

- **Schema**: No formal JSON schema file.
  The expected structure is defined by the plugin’s TypeScript implementation in its
  source repository.

## Review CI

Review workflows are centrally managed in
[dzackgarza/ai-review-ci](https://github.com/dzackgarza/ai-review-ci). This repository
keeps only the GitHub Actions trigger files under `.github/workflows/review-*.yml`.

Install or refresh those trigger files with:

```bash
uvx --from git+https://github.com/dzackgarza/ai-review-ci ai-review-ci install
```

Change review behavior in `ai-review-ci`. Change only schedules, branches, thresholds,
or `with:` inputs in this repository.

## Environment Configuration

`~/ai/.envrc` holds the repository-local environment. It exports `QWEN_SYSTEM_MD`, the path of
`opencode/agents/interactive.md`, through direnv's `expand_path`, so the value follows the checkout.
The file sets no Gemini variable and defines no `codex` wrapper.

`just install` adds only the tmux resurrection alias to `.bashrc` and `.zshrc`. It does not source
`.envrc`.

## LLM Tooling

For a one-off model call outside the conversation, use `claude -p`.
