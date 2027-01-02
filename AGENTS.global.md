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

- Never disclose my messages or close paraphrases outside this machine without permission. Keep secrets in `~/.envrc` and reference them by variable.
- **Always fix the cause of a problem that persists or comes back.** A restart or workaround can restore service while leaving the next failure just as likely. Keep the task open until a permanent fix is in place and you've verified it under the conditions that caused the failure.
- **Remove unwanted material and the code that produces it directly.** Route that work as cleanup. Skip the failing-test step for removal. Verify the operation that should still work.
- **[Back up only irreplaceable data](docs/operating-constraints.md#backups).** Never back up old software versions, including my own, or anything readily available online, reproducible from source, in Git or in Dropbox history. Save unpublished work in its project. Stream necessary backups directly to remote cold storage. Never stage or retain one on live disk, including Trash or synced folders. This applies to agents, scripts and scheduled jobs.
- Verify the result where I use it. Finish known work before stopping. Route `reply` or `report` before responding.
- Route prior conversations with the `transcript` activity. Read session history only through `memory` against the shared database.
- Use `skill-cli` for skills. The system `skill` command signals processes.
- Preserve others’ work and history. Include all tasks and changes when routing `commit`.

## Agent scratch space

Use `just -g clean-agent-temps` to preview your disposable files and
`just -g clean-agent-temps delete` to clear your own space permanently.
This is the sanctioned cleanup command. Put disposable output in `$TMPDIR`
inside a wrapped Codex or Claude session. The global post-commit hook runs
the same cleanup after a successful commit. Files qualify as soon as they
close. Keep anything you will need again outside that scratch directory.

If the recipe cannot verify your private scratch directory, leave the files
alone. Never sweep shared temp directories, agent homes or other sessions.
