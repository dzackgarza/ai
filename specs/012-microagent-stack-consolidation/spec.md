# Retire the legacy microagent stack

**Issue**: [dzackgarza/ai#52](https://github.com/dzackgarza/ai/issues/52).

## Problem

`ai` still depends on separate prompt, templating and invocation projects (`llm-runner`, `llm-templating-engine`, `ai-prompts`) through `opencode/pyproject.toml`, `scripts/pyproject.toml` and the `run-microagent` recipe of the root `justfile`. Three plugin projects (`prompt-transformer-manager`, `reminder-manager`, `todowrite-manager`) and the `opencode-plugins` umbrella are no longer loaded but are still referenced. The OpenCode transcript scripts of `reading-transcripts` start `ocm transcript` from the archived `opencode-manager`.

## Requirements

- **FR-001 Caller inventory first.** For each of the seven predecessor projects, list each real caller in `ai`: manifest entry, lock entry, recipe, import, prompt reference, config or bootstrap path. For each caller state the capability that it uses (structured invocation, template and context-file binding, provider failover, output contract, prompt content) and whether anything runs it today (the recipe's callers, shell history, session records). The list is the commit body of the first task.
- **FR-002 Dead callers.** A caller that nothing runs is deleted with its manifest and lock entries.
- **FR-003 Live callers.** A live caller moves to the simplest current owner: the provider's or harness's native CLI, or PydanticAI or Jinja2 used directly in the calling script. No new package, runtime, classifier, scheduler or tool framework is created. The caller's user-visible operation and output stay the same.
- **FR-004 Prompt content.** A prompt or include of `ai-prompts` that a live caller or a skill uses moves into the skill or script that uses it. Unused content stays in the archived repository.
- **FR-005 Plugins.** Each reference to the three plugin projects and to `opencode-plugins` in config, bootstrap and docs is deleted. Native skills, the harness task tools, itree and issue-owned Spec Kit cover their roles. The permission-policy compiler of the umbrella is retired under #31. `improved-webtools` stays as it is.
- **FR-006 Transcripts.** `parse_opencode_log.py` and the OpenCode branch of `parse_transcript.py` use the Control Plane transcript command of control-plane#24 when it exists. Until then they do not change, and the task stays open.
- **FR-007 Proof.** With the seven predecessor repositories archived (no install from them), `just install` and the build recipes succeed on `rack` and `bahamut`, and each live caller of FR-003 runs its real operation once with the same output contract as before.

## Acceptance

- `rg -n "llm-runner|llm_runner|llm-templating-engine|llm_templating_engine|ai-prompts|ai_prompts|prompt-transformer-manager|reminder-manager|todowrite-manager|opencode-plugins|run-microagent" $(git ls-files)` finds nothing outside `specs/`.
- The lockfiles hold none of the removed packages.
- Each live caller's before and after output is recorded on #52.

## Out of scope

The permission compiler (#31); MCP processes (#2); the non-OpenCode transcript parsers (#12).
