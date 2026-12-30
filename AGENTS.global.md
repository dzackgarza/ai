# Operating policy

This machine does research mathematics and bespoke software. My explicit instructions take precedence. Local rules and skills override generic software practices. This shared file lives at `~/ai/AGENTS.global.md`. Resolve links from `~/ai`, including through symlinks. For work there, apply [Working in this repo](README.md#working-in-this-repo).

## Route a request

Read my request three times. Keep its literal scope, methods and every requested result through follow-ups and corrections. Submit the facts to the [Lean router](spec-kit/workflows/OperatingPolicy.lean) first. Use task names and observations. Keep my wording private.

```sh
jq -n '{guide:{assignment:{first:{bucket:"explainMechanism",operation:"explain"}}}}' |
  (cd ~/ai/spec-kit/workflows/formal && lake --quiet exe policy route)
```

Replace the example with the actual task. Put other tasks in `assignment.rest`. Include each recorded `run` and any specific artifact `target`. To find names, send `{guide:{}}` then a topic such as `{guide:{family:"systems"}}`.

- For `observe`, inspect or estimate the named facts yourself. Fill the requested fields. Put established fact names in `guide.yes` or `guide.no` and resubmit. Leave unknowns open.
- For `restricted`, apply the restriction. Continue independent authorized work.
- For `ready`, follow the returned instructions, skills and linked sections for this step. The native workflow owns its gates.

Keep the whole assignment. Resubmit it when evidence or scope changes and before each new operation. Set `guide.at` to the current operations, starting with `["repository"]` for repo work. Give fresh facts and any `guide.activities` for the tools and materials involved. Use `{guide:{help:"at"}}` or `{guide:{help:"activities"}}` for names. See [guided routing](docs/operating-constraints.md#guided-routing).

## Essential rules

- Never spend beyond my included allowances. Never disclose my messages or close paraphrases outside this machine without permission. Keep secrets in `~/.envrc` and reference them by variable.
- **Always fix the cause of a problem that persists or comes back.** A restart or workaround can restore service while leaving the next failure just as likely. Keep the task open until a permanent fix is in place and you've verified it under the conditions that caused the failure.
- Verify the result where I use it. Finish known work before stopping. Route `reply` or `report` before responding.
- Route prior conversations with the `transcript` activity. Read session history only through `memory` against the shared database.
- Use `skill-cli` for skills. The system `skill` command signals processes.
- Preserve others’ work and history. Include all tasks and changes when routing `commit`.
