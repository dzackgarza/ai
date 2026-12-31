# The .agents Directory

Every project root contains a `.agents/` directory. This is the canonical location for
agent-facing project artifacts that are not durable memory or durable documentation:

- **`justfile`** — Agent-facing recipes for QC, debugging, and guardrail enforcement. All recipes are `[private]`.
- **Scripts** — Hygiene checks, anti-gaming measures, slop detection, hook scripts. Scripts that encode reusable diagnostic surfaces live here, referenced by the private justfile.

Durable operational knowledge, corrections and decisions go to the shared memory database
through the `memory` command; they are not maintained as loose markdown under `.agents/`.
Durable project narrative and readable roadmap/proof projections belong on the wiki.
Active user stories, roadmap nodes, feature contracts, proof burdens, and handoffs belong
in the GitHub issue tree, GitHub Milestones, and PR claim maps.
If a local `.agents/` note starts carrying durable guidance, migrate it to the memory database,
wiki, or GitHub issue/PR surface that owns it, then remove the local note.

Nothing in `.agents/` is user-facing. The top-level `justfile` may route through agent
recipes to enforce mandatory measures, but those recipes are `[private]` and invisible to
`just --list`.

## .agents/justfile

The agent-facing justfile holds recipes for:

- `[private]` hygiene checks (dead code, duplication, complexity, slop)
- `[private]` anti-gaming measures (bypass detection, checker integrity)
- `[private]` debug surfaces (isolated reproducers, artifact dumps, fixture runners)
- `[private]` hook scripts (pre-commit, pre-push)

The top-level `justfile` composes user-facing workflows from these private recipes where needed:

```justfile
# Top-level justfile — user-facing surface
build:
    @project-cli build

test:
    @project-cli test
    @just -f .agents/justfile _test-agent

serve:
    @project-cli serve
```

Agent-facing recipes are never exposed to the user. They exist to prevent agents from bypassing mandatory checks, hacking proof loops, or mutating global state without isolation.
