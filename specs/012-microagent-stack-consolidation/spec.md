# Retire the legacy microagent stack

**Issue**: [dzackgarza/ai#52](https://github.com/dzackgarza/ai/issues/52).

## Established facts (`08f283a8`, 2026-12-09)

- All seven predecessor repositories are archived: `llm-runner`, `llm-templating-engine`, `ai-prompts`, `prompt-transformer-manager`, `reminder-manager`, `todowrite-manager`, `opencode-plugins`.
- No tracked file of `ai` imports `llm_runner`, `llm_templating_engine` or `ai_prompts`. The only references are: `opencode/pyproject.toml:9-10,26-27`, `scripts/pyproject.toml:10-11,20-21`, the two lockfiles, the private recipe `run-microagent` (`justfile:372-375`) and three documents.
- Nothing calls `run-microagent`: no recipe, hook, script or skill, and no line of `~/.zsh_history` on `rack` has `llm-run`, `llm-invoke` or `run-microagent`. The documented example (`README.md:768`, `uv run ai-prompts`) cannot run: `ai-prompts` is not a dependency.
- GitHub code search over the owner's repositories finds these names in `ai` only. A search of `/home/dzack` finds no other consumer. `bahamut` was not reached.
- The effective OpenCode plugin list on `rack` is `opencode-pty`, `@hueyexe/opencode-ensemble`, `context-mode`, `opencode-runtime-fallback`, `cc-safety-net`. None of the old plugin suite is loaded.
- `improved-webtools` is not archived, and its MCP server depends on `fastmcp` only.
- The Control Plane transcript command does not exist yet: `control-plane#24` is open with no specification. `opencode-manager`, which the OpenCode transcript scripts start, is archived.
- `ai-prompts` holds 79 prompt files. No caller in `ai` reads them.

So `just install`, `just build-config` and three test recipes resolve two archived Git dependencies that no code uses, and the documents send an agent to a command that nobody runs.

## Solution

Deletion, and one pointer in the documents to the command that the installed harness already has for a one-off model call. No new code.

## Requirements

- **FR-001** Remove `llm-runner` and `llm-templating-engine` from `opencode/pyproject.toml` and `scripts/pyproject.toml` and regenerate both lockfiles with `uv lock`.
- **FR-002** Delete the recipe `run-microagent`.
- **FR-003** Correct the three documents that name `run-microagent`, `llm-run`, `ai-prompts get` or the plugin projects (`README.md`, `opencode/README.md` and the third document that the search of FR-006 finds). Where a document told the agent how to make one model call outside its conversation, it names the harness's own non-interactive command (for example `claude -p`) and nothing else.
- **FR-004** Prompt content: no prompt of `ai-prompts` moves, because no caller reads one. A prompt that a later task needs is copied then into the skill that uses it.
- **FR-005** The OpenCode branch of `parse_transcript.py` and `parse_opencode_log.py` move to the Control Plane transcript command when `control-plane#24` delivers it. Until then they do not change.
- **FR-006** Before the deletion, repeat the caller search on `bahamut`, which the earlier search did not reach. A caller found there is treated by the rule of FR-003: its user-visible operation moves to the harness's command.
- **FR-007** The permission-policy compiler of `opencode-plugins` and its references belong to #31.

## Acceptance

- `rg -n "llm-runner|llm_runner|llm-templating-engine|llm_templating_engine|ai-prompts|ai_prompts|run-microagent" $(git ls-files)` finds nothing outside `specs/`.
- `just install`, `just build-config` and the three test recipes of the `scripts` project succeed on `rack` and on `bahamut` after the change.
- The lockfiles hold neither removed package.

## Out of scope

The permission compiler (#31); MCP processes (#2); the non-OpenCode transcript parsers (#12); `improved-webtools`.
