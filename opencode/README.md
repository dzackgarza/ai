<!-- AGENTS.md-OTP: X7K9-MNPR-QW42 -->

# Agent Guidelines

NEVER EDIT opencode.json directly!
Read the justfile!

## OpenCode Workspace

`~/ai/opencode` is the live OpenCode config directory, symlinked into
`~/.config/opencode`. Keep runtime-discovered paths stable. Reorganize inside the
owning subtrees instead of adding new root clutter.

### Source Of Truth

- Manual OpenCode agent definitions: `agents/*.md`

- Config assembly: `scripts/build_config.py`

- Provider configs: `configs/providers/*.json`

- Top-level OpenCode defaults: `configs/config_skeleton.json`

- Canonical template-driven LLM execution: `llm-run` (installed in `.venv` via
  `pyproject.toml` and exposed locally through `just run-microagent`)

- Plugin code: `plugins/`

- Plugin-local runtime config: `configs/local-plugins.json`

### Stable Paths

- `agents/`

- `configs/`

- `docs/`

- `plugins/`

- `opencode.json`

- `configs/local-plugins.json`

### Canonical Pathways

- `just install-plugins`

- `just build`

- `just build-agents`

- `just build-config`

- `just providers-validate`

- `just check-plugins`

- `just opencode-harness run --help`

### Plugin Installation

`just install-plugins` installs the current plugin packages with Bun into
`node_modules/`. The skeleton config selects their server entrypoint directories.
PTY uses `opencode-pty/dist/src/v2` for the current OpenCode API. The pinned
`opencode-runtime-fallback@0.3.1` plugin uses its V2 entrypoint and the ordered
chain in `configs/rate-limit-fallback.json`. The installer links this file to
`~/.config/opencode/opencode-fallback.json`. Both installation recipes link
`~/.config/opencode` to the repository. An existing real configuration directory
is moved intact to `~/.config/opencode.bak.*/opencode` before creating the link.
The plugin first looks for project
local `.opencode/opencode-fallback.jsonc` or `.json`, then global `.jsonc` or
`.json`. Update the chain and attempt budget with the provider whitelists and
maintained model scores; the regression checks membership and score order.
Run the native V2 integration regression with
`OPENCODE_V2_BIN=/path/to/opencode python3 opencode/scripts/tests/test_rate_limit_fallback_runtime.py`
from the repository root. It uses an isolated home and local HTTP fixtures.
The consumer starts a new continuation after a failed execution, so an
interactive session can complete on the fallback model. OpenCode 2.4.2
`run` may still return a failure status for an earlier failed execution.

Run `just build-config` and `opencode reload` after changing the skeleton.
OpenCode's embedded npm installer can hold startup while installing packages;
[upstream issue 41934](https://github.com/anomalyco/opencode/issues/41934) tracks
the unbounded install. Local plugin directories separate installation from startup.

### Layout

- `agents/`: manually managed OpenCode markdown agents consumed at runtime. Edit the
  prompt body, frontmatter, and `permissions` ruleset here.

- `configs/config_skeleton.json`: top-level defaults merged into `opencode.json`.

- `configs/providers/`: provider source files, notes, and maintenance scripts.

- `plugins/`: runtime-loaded plugins and plugin-owned utilities.

- `plugins/utilities/harness/`: compatibility wrapper/docs for the extracted session
  automation CLI.

- `scripts/`: repo-wide maintenance entrypoints.

- `docs/`: policy and organization docs.

### Prompt Templating

- OpenCode runtime agents are authored directly in `agents/*.md`; do not route them
  through external prompt slugs or generated permission blocks.

- `llm-templating-engine` and `llm-run` remain the canonical path for template-driven
  one-off LLM execution through `just run-microagent`.

- If a runtime OpenCode agent needs different behavior, edit the corresponding markdown
  file in `agents/` and keep its `permissions` ruleset explicit in that file.

### Build Behavior

- `just build` rebuilds `opencode.json` from the config sources and validates tracked
  manual agent markdown.

- `just build-config` merges `configs/config_skeleton.json` plus
  `configs/providers/*.json` through `scripts/build_config.py` and writes
  `opencode.json`.

- `just build-agents` validates that every tracked OpenCode markdown agent has V2
  frontmatter (`description`, `mode`, and an explicit `permissions` ruleset). It does not generate
  or rewrite agent files.

* * *

## Epistemic Integrity

Absence of evidence is not evidence of absence.
Do not extrapolate failures to find or know to assertions of impossibility or
non-existence.
E.g. integers exist, but you will never find them by throwing darts at the
real line.

**When reporting that something was *not* found, use this format:**

```
- Searched: [specific sources, URLs, docs, commands run]
- Found: [what was or was not found]
- Conclusion: [labeled as inference — "I believe", "based on limited evidence"]
- Confidence: [High / Medium / Low]
- Gaps: [what remains unsearched]
```

When the search space is small and an epistemic conclusion is necessary, just be
exhaustive and broad.
15 greps for specific (guessed) keywords can be less efficient than a simple ‘ls’ or
‘tree’. use this as an aphorism for repeated depth-focused searches compared to fewer
breadth-focused searches.

Omitting any field is a rule violation.

| Wrong | Correct |
| --- | --- |
| “There’s no endpoint for X” | “I found no documented endpoint for X in [sources]” |
| “X doesn’t exist” | “I found no evidence of X in [sources]” |
| “This feature is not supported” | “I found no documentation of this feature in [sources]” |

**Self-check before every response containing a negative finding:**

1. Did I search, or am I assuming?

2. Did I report what I searched, or claim universal knowledge?

3. Did I label my conclusion as inference?

4. Did I fill in all five fields above?

Never skip from “I found nothing” to “nothing exists.”

* * *

## Tools

**Web search & browsing:**

1. **Search** → use tavily (`tavily_search` or `tavily_research`)

2. **Read pages** → use `read-and-fetch-webpages` skill (gh for GitHub, curl+w3m for
   others)

**Always use `gh` for GitHub issues/PRs** - never browse github.com directly.

**Context7:** Use for ALL library/framework/API questions.
`context7_resolve-library-id` → `context7_query-docs`.

**Edits:**

Use `edit` for all code edits.

**Search:**

| Question | Tool |
| --- | --- |
| Text/grep pattern? | `grep` |
| AST pattern matching? | `ast-grep` |

Grep examples: `pattern="fileAppeal"`, `pattern="class.*Service"`.

**ast-grep:** Use for structural code patterns (function definitions, class hierarchies,
import statements, etc.).

* * *

## Research Before Action

When there’s a question of how anything works:

1. **First** → online docs (Context7 for libraries/frameworks/APIs)

2. **Then** → readmes, playbooks, examples, web docs, man pages

3. **Last resort** → CLI args, testing commands, endpoint guesswork

**Never touch a CLI, API, or SDK without thoroughly reading all available docs first.**

* * *

## Engineering Rules

- **Favor mature dependencies.** Do not reinvent wheels.

- **Iterate, don’t replace.** Edit existing files.
  Writing an entire file is rarely correct.
  Run `git diff` after rewrites — see what you lost.
  If valuable, restore it.

* * *

## Memory

Memories store durable, reusable agent context not captured in repository files.

**Store:** Stable operational guidance, environment quirks, cross-session execution
context.

**Do not store:** Audit trails, decision logs, changelogs, work summaries.
Those belong in git.

* * *

## Chat Responses After Completing Work

Do not summarize what was done.
The git commit message is the summary — refer the user to it if they want a record.

**Chat output after a task should contain only:**

- Items NOT completed and why

- Gaps or open questions identified during the work

- Errors or surprises that were skipped and need revisiting

- Decisions made during the process that may need user review

- Next actions, if any

If none of the above apply, a one-line confirmation is sufficient.
A changelog in chat is noise.

## Lattices

Note that `lattice` does NOT mean lattices related to cryptography in any meaningful
sense. A lattice, by definition, is a free $R$-module of finite rank with a (usually
nondegenerate) symmetric bilinear form.
This may be definite or indefinite, and is NOT assumed to be positive-definite,
embedding in a particular vector space, to have a “basis”, to be unimodular, etc.

* * *

## Anchor: Epistemic Integrity (Restated)

When you find no evidence of something, you MUST use the five-field format from the
Epistemic Integrity section above.
Every negative finding requires: Searched, Found, Conclusion (labeled as inference),
Confidence, Gaps. No exceptions.

* * *

## Config File Handling

- **Use `jq` for JSON and `yq` for YAML** when reading or querying config files.
  Never manually parse with grep/head/tail.

- **Never edit JSON or YAML files directly** with edit/patch tools.
  Instead, use this pattern:

  1. Read the file into a Python script

  2. Parse as JSON/YAML

  3. Modify the object in memory

  4. Dump back as pretty-printed JSON/YAML

  This prevents indentation issues and syntax errors entirely.

* * *

## Git Workflow

All work is done in **noisy git repos** with uncommitted changes from others.

- **Never use `git stash`, `git checkout`, or `git restore`.** These operations are
  destructive and conflict with checkpoint-based workflow.

- **Always use `git add` and `git commit`** to create checkpoints of your specific
  changes.

- Commits are **save-states**, not atomic units of work.
  It’s fine if your commit includes others’ uncommitted changes — the point is to
  checkpoint *your* work.

- If you need to see what changed, use `git diff`. If you need to verify what’s staged,
  use `git diff --cached`.

* * *

## Orientation

- **Use basic orientation tools** like `ls`, `exa`, and `tree` when starting work.

- **Read all READMEs and AGENTS.md files** encountered.
