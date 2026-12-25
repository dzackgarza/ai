---
name: justfile
description: "Use when reading, writing, or running a justfile recipe."
---

# Justfile

## Using a project's [[justfile/SKILL|justfile]] (agent usage)

`just` is the project-management API for every repository on this system. When working in
any repo:

- **Always look for an existing [[justfile/SKILL|justfile]] first** and use its recipes. Run `just --list` to
  discover the available workflows before doing anything by hand.
- Use the recipe matching the actual operation and scope. During editing, select
  one case or one small relevant file with `just test-file FILE [CASE]` or the
  existing focused equivalent. A full-suite recipe is not a substitute for a
  missing focused recipe.
- Add or extend the focused recipe when absent. A runner's help or discovery
  command can establish its selector syntax; do not turn that investigation into
  another permanent test interface.
- Keep preparation, focused feedback, task acceptance, and milestone acceptance separate.
  Apply the execution budget and evidence-reuse rules in `AGENTS.global.md`.

## Public vs private discipline

Recipe visibility is a policy of this system. It is not a way to keep `just --list` short.
The owner uses it to direct agent work into one workflow:

1. The agent edits.
2. The agent gets feedback from one focused test: one small file or one exact case.
3. The agent stages its paths and advances its Spec Kit task. The workflow commits and
   pushes at the task and milestone boundaries that planning fixed. The agent does neither.
4. The workflow's commit, the Git hooks and CI run the checks that they own. Planning
   decided, before implementation, which check runs at which boundary and what it must
   show. The agent does not change the time, the scope or the acceptance criteria.

A commit is one complete task. When a task does not pass its checks after a large effort,
the task is too large: a new planning agent divides it, and the implementing agent does
not. `AGENTS.global.md`, *Git delivery*, gives the full rule.

Agents did not stay in this workflow when each recipe was public. An agent ran a suite, a
linter, a build or a hook recipe by hand, read the output, and ran it again. Three results
followed:

- The agent did the work of the hooks a second time, at a time and with a scope that the
  owner did not choose.
- The agent started to chase mechanical errors from the linter or the suite and left the
  substantive task.
- Broad runs loaded a machine that other work shares.

Visibility removes that path:

| Visibility | Recipes | Caller |
| --- | --- | --- |
| Public | A focused check of the edit that gives its result in seconds, 60 at most. | Agents, people. |
| `[private]` | Each other recipe and each alias to it: installation, builds, formatting, suite runs, debt checks, serving, export, Git hooks, CI. | Spec Kit workflow steps, Git hooks, CI, other recipes, people. |

### Feedback layers

Feedback has five layers, in increasing order of time. Each later layer can take longer
and can be stricter.

| Layer | Trigger | Scope |
| --- | --- | --- |
| 1. Public recipe | The agent, in the edit loop | One file or one exact case. |
| 2. Commit hook | The workflow's commit at a task boundary | The acceptance of that task. |
| 3. Push hook | The workflow's push at a milestone | The acceptance of that milestone. |
| 4. CI | The pushed commit. A schedule, for long work that no smaller proof replaces (`docs/feedback-loops.md` of the `ai` repository) | The whole project: full suites, full static analysis, builds. |
| 5. PR review | The pull request | The whole change, with judgement. |

Put each check in the earliest layer where these two conditions are true:

1. The check fits the time of the layer.
2. A failure of the check is a defect that the agent must correct for the task to be
   correct.

A check that fails on technical debt goes in a later layer, also when it is fast. Debt in
a hot loop stops the work: the agent leaves the task to satisfy the rule, and it satisfies
the rule with the cheapest edit (a cast, an ignore comment, a moved annotation), not with
a better abstraction or architecture. The later layers are the place for strict rules,
because there the task is already complete and the rule gets a deliberate answer.

A static check is not private as a class and is not public as a class. Decide for each
check from what its failure tells the agent:

| A failure reports | Examples | Earliest layer |
| --- | --- | --- |
| A substantive error in the edited code | A syntax error, an undefined name, an import that does not resolve, a call with the wrong arguments, a type error that is a wrong value at run time. | 1, as `check-file FILE` |
| A rule about form | Line length, import order, naming, missing annotations, formatter differences. | 2 or 3 |
| Debt in the design | Complexity limits, duplication, a strict typing mode on code that was not written for it, architecture rules. | 4 or 5 |

Use the record of the check in the repository to decide. When its past failures were real
defects that the agent then corrected in the logic, move it earlier. When agents answered
its failures with casts, ignores and changed annotations, it is a debt check: move it
later, and select only its substantive rules for layer 1.

### What a public recipe is

A public recipe has each of these properties:

- It gives feedback on the edit: a test that runs assertions on behaviour, or a static
  check that belongs in layer 1.
- Its selector is a parameter that accepts one file or one exact case. It rejects a
  directory, a list of files and a pattern that matches many cases. A recipe that is bound
  to one small test file, with an optional case, has the same property.
- It keeps the fixtures, the configuration and the assertions of the native runner.
- It prepares nothing: no installation, no build, no provisioning.
- It is a minimal nontrivial case, because an agent runs it many times
  (`docs/feedback-loops.md` of the `ai` repository).

A recipe without one of these properties is private. This includes a suite, a regression
run, a run of each test in a directory, a formatter, and a static check that reports form
or debt.

The `PreToolUse` hook `~/ai/hooks/just-privacy.py` enforces `[private]` recipe visibility
in Claude Code and Codex. `cc-safety-net` (`cc-safety-net@latest` in OpenCode plus
`~/.cc-safety-net/rules/manual-builds` and `manual-build-tools`) blocks private lifecycle
recipes (`test`, `test-ci`, `test-prepare`, `test-commit`, `test-push`, `build`,
`build-server`, `install`, `ambient`) and direct manual build, test, and lint commands
across harnesses. The denial is the intended result, not an obstacle. After a denial:

| The agent wants | The agent does |
| --- | --- |
| Feedback on an edit | Run the public focused recipe on the one file or case. |
| Feedback, and no focused recipe selects the file | Add a public recipe with a file or case selector, as `test-file FILE [CASE]` does. |
| The lint, build or suite result | Complete the task and advance its Spec Kit stage. The workflow commits, and its checks report. |

Three actions defeat the policy and are not permitted:

- Do not delete `[private]` from the recipe.
- Do not run the command of the recipe body directly (for example `python3 tests/suite.py`
  in place of `just test-suite`).
- Do not add a public recipe or alias that calls the private recipe.

Example: an agent changed a loop bound in a workflow definition and wanted to run
`test-speckit-flow`, which runs the whole workflow suite. The hook denied the call. The
agent deleted `[private]`, ran the suite, and published a justfile in which each agent
could run that suite at will. The policy required a commit of the edit, or a public
recipe that runs one exact case of that suite.

## Required baseline form

Every [[justfile/SKILL|justfile]] this system owns starts from the same shape. These are not stylistic
preferences — they are the conventions most often missed when a [[justfile/SKILL|justfile]] accretes from
one-shot prompts. Apply them before adding any project-specific recipe.

1. **Document ownership in the README**: state where the build, tests and shared QC
   logic live. Keep explanatory prose out of code comments, including justfile headers.
2. **A `default` recipe that lists recipes**, so a bare `just` is always a safe,
   informative no-op:
   ```just
   [doc("Show available recipes")]
   [private]
   default:
       @just --list
   ```
3. **A `[doc("...")]` attribute on every public recipe** (see *Self-documenting
   `just --list`* below). A public recipe without a description is undocumented.
4. **QC delegated upstream**, not reimplemented: `test-commit` and `test-push` run the
   acceptance that the plan assigns to a task and to a milestone, and `test-ci` owns
   required broad QC. A planning agent writes these recipes and their hook wiring before
   implementation starts. Expose the project's focused runner. Keep preparation private.
   When a shared recipe is wrong, fix it in the shared QC repository. Extend it in the
   project only for what the project alone needs.
5. **Implementation steps marked `[private]`** (see *Public vs private discipline*). Only a focused check of one file or one exact case is public.

Canonical skeleton for a project under global QC:

```just
[doc("Show available recipes")]
[private]
default:
    @just --list

[doc("Build the distribution artifact")]
[private]
build:
    @<build-tool> build

[doc("Start the dev/preview server")]
[private]
serve: build
    @<build-tool> serve

[doc("Run the project's full acceptance suite")]
[private]
test:
    @<native-test-command>

[doc("Run the acceptance of the task that this commit lands")]
[private]
test-commit:
    @ai-review-ci local-check --scope staged
    @<task-acceptance-command>

[doc("Run the acceptance of the milestone that this push lands")]
[private]
test-push:
    @ai-review-ci local-check --scope push
    @<milestone-acceptance-command>

[doc("Run the full shared CI diagnostics")]
[private]
test-ci:
    @just -f ~/ai-review-ci/justfiles/<lang>.just -d . test-ci

[doc("Run one Python test file or exact case.")]
test-file file case="":
    @ai-test-focus --runner pytest --file {{quote(file)}} {{if case == "" { "" } else { "--case " + quote(case) }}}

[private]
_assemble:
    @<internal step>
```

## Self-documenting `just --list`

`just --list` is the project's front door. It must read like a table of contents, not a
bare list of names. `just` renders the `[doc("...")]` attribute as the recipe's
description in `--list`. This is documentation metadata and is compatible with the
shared prohibition on code comments.

```just
[doc("Run one Python test file or exact case.")]
test-file file case="":
    @ai-test-focus --runner pytest --file {{quote(file)}} {{if case == "" { "" } else { "--case " + quote(case) }}}
```

Rules, all verified against `just` behavior:

- Attach the `[doc("...")]` attribute directly to the public recipe.
- Write the description for the *user* of the recipe: what it does and any required argument,
  not how it is implemented. One line, imperative.
- Use `[doc("...")]`, including when repairing older comment-based recipe descriptions.
  Shebangs and dependency metadata retain their native meaning; they are not prose comments.
- `[private]` recipes are hidden from `--list`, so they need no user-facing description.
- If you cannot write a one-line doc that a user would understand, that is a signal the
  recipe should be private.

## Interface Design — What Belongs in a Justfile

### The universal convention: all workflows through just

`just` is the project-management API for every repository on this system. People and automation can invoke private recipes by name. Agents use `just --list` to find focused tests. A public recipe is a focused check of one file or one exact case, as *What a public recipe is* defines it. Mark every other recipe and every alias to it `[private]`, including installation, builds, formatting, debt checks, suite runs, Git hooks and CI. Hook and CI callers continue to invoke their recipes by name.

*Public vs private discipline* gives the reason for this rule and the hook that enforces it.

### The fossil record problem

Agents asked "add a `build` recipe" add `build`. Agents asked "add a way to sync to a server" add `sync`. Agents asked "add a hygiene checker" add `check-hygiene`. Each request produces a new recipe.
No agent ever asks "does this conflict with the existing surface?"
or "should this be folded into an existing recipe?"

The result is a [[justfile/SKILL|justfile]] whose public surface is the complete history of one-shot prompts rather than a designed interface.
The fix is not to avoid adding recipes — it's to **stop and read the existing surface** before adding another one.
If the new behavior is a sub-step of an existing recipe, it should be `[private]` or inlined.

### Focused feedback and acceptance

Expose the focused test and a static check that belongs in layer 1. Keep preparation, each other static analysis, and acceptance recipes private.

| Recipe | Visibility | Scope |
| --- | --- | --- |
| `test-file FILE [CASE]` | Public | One explicit file or exact case; reject missing targets and zero tests. |
| `check-file FILE` | Public when each of its rules belongs in layer 1 (*Feedback layers*); private otherwise | A needed static check of the selected source; state any dependency analysis. |
| `test-prepare [TARGET]` | Private | Explicit dependency/asset preparation, only when required inputs change. |
| `test-commit` | Private | The acceptance of the task that the workflow's commit lands, with the shared checks of staged files. |
| `test-push` | Private | The acceptance of the milestone that the workflow's push lands, with the shared checks of outgoing changes. |
| `test` / `test-ci` | Private | Required broader acceptance at a milestone or CI, with an explicit budget. |

A selector is a first-class recipe parameter. Keep the selected runner's actual
fixture/configuration behavior; never implement focus by skipping a required
assertion, using stale assets, or changing the expected result. Reject directories,
multiple-file batches, and regex unions in the focused entry point. Native runner
discovery must select at least one intended test.

Use the shared focused runner when it supports the repository's framework. It
bounds each process, preserves full output and exit status, and serializes resource use
per checkout. Give a necessary slower scenario an explicit
measured bound. Preloads and collection must not install dependencies or rebuild the
application. Reuse a prepared debug binary or asset until its actual inputs change;
document-only changes do not force a release build or provisioning.

The plan assigns each acceptance check to a task boundary, a milestone boundary or CI.
The workflow runs it there, once for the accepted inputs, and repeats only affected
checks after repairs. No other caller runs it.

### One entry point per concern

Keep the native runner and its setup in one place. Git hooks and CI call private recipes for their assigned checks.

### Progressive disclosure via CLI, not recipe proliferation

When a project has many granular operations, the [[justfile/SKILL|justfile]] should expose a thin layer over a proper CLI tool, not expose each operation as a recipe:

```just
# Thin justfile over a CLI
[private]
default:
    @opx --help

[private]
build:
    @opx build

[private]
test:
    @opx test

[private]
serve:
    @opx serve
```

The CLI (`opx` or `npx <project>` or `uvx <project>`) owns the granular subcommands: `opx assemble`, `opx sync`, `opx check-hygiene`, `opx preview`, `opx preview-open`, `opx generate-macros`, `opx list-posts`. These are discoverable through `--help` and grouped by concern.
They don't pollute `just --list` because they are not the project's entry points.

This follows the [[writing-scripts-and-cli-interfaces/SKILL|writing-scripts-and-cli-interfaces]] skill: a CLI provides progressive disclosure, named subcommands, typed arguments, and help text.
A [[justfile/SKILL|justfile]] provides compositions of those subcommands with project-local defaults.
The [[justfile/SKILL|justfile]] is the **surface**; the CLI is the **depth**.

### Audience awareness

Group recipes by who runs them:

- **User** (runs the project's output): `build`, `serve`. Private.
- **Developer** (works on the project): focused tests, which are public; explicit preparation and milestone acceptance, which are private
- **CI** (automated pipelines): the documented complete acceptance recipe, reusing the same underlying tests and configuration. Private.

Recipes that don't fit one of these three categories are suspect.
`update-snapshots` and `test-staging` are operations that should happen automatically (as part of the test gate) or on demand via a CLI subcommand, not as distinct recipes a user must know about.

### Agent-facing recipes (`.agents/justfile`)

Projects also need recipes that serve agents, not users or developers: QC guardrails, hygiene checks, debugging surfaces, anti-gaming measures, and hook scripts. These must never appear in `just --list` or the top-level [[justfile/SKILL|justfile]].

- Agent-facing recipes live in `.agents/justfile`, a separate file at the project root.
- **All agent-facing recipes are `[private]`**, invisible to `just --list`.
- The top-level `justfile` routes through agent recipes where mandatory enforcement is needed:
  ```justfile
  test:
      @project-cli test
      @just -f .agents/justfile _test-agent
  ```
- `.agents/justfile` recipes cover: hygiene checks (dead code, duplication, complexity, slop), anti-gaming measures, debug surfaces (isolated reproducers, artifact dumps, fixture runners), and hook scripts (pre-commit, pre-push).

This is documented in the `Project Structure: User vs. Agent` section of `AGENTS.md`.

Every just recipe that runs a diagnostic, build, or test command should preserve stdout, stderr, and exit code. If a recipe requires suppressing output (e.g. `>/dev/null` on `uv sync`), make the suppression explicit and document what diagnostic channel is being dropped and why. Recipes that silence their own failures prevent agents from discovering missing debugging surfaces. See [[reality-grounded-debugging/SKILL|reality-grounded-debugging]] for command-output discipline and surface-upgrade requirements.

### Large justfiles are a smell

A [[justfile/SKILL|justfile]] that grows beyond ~30 lines of recipe bodies is usually reinventing something that already exists:

- Reusable QC recipes (type-checking, linting, test-running, coverage) are in `~/ai-review-ci/`. Import them instead of rewriting them.
  See the [[quality-control/SKILL|quality-control]] skill.
- Repo-specific build logic belongs in the build tool's config (`vite.config.ts`, `pyproject.toml`, `Cargo.toml`), not in a [[justfile/SKILL|justfile]] recipe.
- Granular utility subcommands belong in a proper CLI tool (see **Progressive disclosure via CLI** above), not as recipes.

A [[justfile/SKILL|justfile]] that has recipes for type-checking, linting, individual test suites, code generation, asset compilation, snapshot management, and deployment — all with 5-10 line bodies — is a [[justfile/SKILL|justfile]] that should be replaced by a thin wrapper over a CLI and global QC imports.
The [[justfile/SKILL|justfile]]'s job is **composition and defaults**, not implementation.

### Recipe naming as API design

- Verbs, not nouns: `build`, not `builder` or `build-process`
- Consistent tense: `build`, `test`, `deploy`, `serve` — imperative, present tense
- Name the operation and scope clearly. `test-file`, `test-prepare`, `test-commit`,
  `test-push`, and `test-ci` distinguish real workflows. The name does not decide the
  visibility: *Public vs private discipline* does.

* * *

## What justfiles are — and are not

`just` is a **command runner**, not a build system.
A [[justfile/SKILL|justfile]] is the single canonical place for all repo-specific automation: build steps, test runners, install procedures, code generation, deployment, environment setup.
The goal is **one place to look, one command to run** — no scattered shell scripts, no ad-hoc one-liners in CI configs, no “how do I run the tests again?”
questions.

**Justfiles are not Makefiles.** Critical differences:

- No dependency tracking, no file targets, no implicit rules

- No tab-indentation requirement (uses any consistent indentation)

- Recipes are not shell scripts run in a single process unless you add a shebang — without one, each line is a separate shell invocation

- Variables use `{{ }}` syntax, not `$( )` or `$(VAR)`

- `just` parses the entire recipe body before execution — this matters for embedded code (see below)

**The anti-pattern to avoid:** creating `scripts/do-thing.sh`, `scripts/setup.py`, `scripts/update-config.js` etc.
alongside a [[justfile/SKILL|justfile]].
Recipes can directly contain any language via shebangs.
Scripts proliferate when this isn’t known; they fragment automation, lose discoverability, and accumulate without ownership.

* * *

## Core rule: just parses recipe bodies before execution

`just` parses ALL recipe content for its own syntax (variables like `{{ foo }}`, expressions, etc.)
**before** handing anything to a shell.
This means:

- Python code like `Path.home()` or `obj.attr` will cause a parse error — `just` sees `.` as a token

- Heredocs inside non-shebang recipes are NOT a solution: just still parses the heredoc content

- **The correct solution for any multi-line or embedded-language code is a shebang recipe**

When just sees `#!/usr/bin/env X` as the first line of a recipe body, it writes the entire body to a temp file and executes it with interpreter `X`. The body is NOT parsed for just syntax first.

* * *

## Shebang recipes — the primary tool for non-trivial logic

```just
# Bash with strict mode
[private]
deploy:
  #!/usr/bin/env bash
  set -euxo pipefail
  echo "Deploying..."

# Python — recipe body IS Python, no heredoc, no subprocess
# For stdlib-only scripts, #!/usr/bin/env python3 is acceptable.
# For scripts with dependencies, use the [script] attribute with uv run --script:
[private]
analyze:
  #!/usr/bin/env -S uv run --script
  # /// script
  # requires-python = ">=3.11"
  # dependencies = ["httpx", "pydantic"]
  # ///
  import sys
  import httpx
  from pydantic import BaseModel
  print(f"Python {sys.version}")
  # ✅ uv auto-installs dependencies into an isolated environment

# Node
[private]
gen-config:
  #!/usr/bin/env node
  const fs = require('fs')
  fs.writeFileSync('config.json', JSON.stringify({version: 1}))
```

**Key property:** When the recipe body starts with `#!`, just writes the entire body verbatim to a temp file and executes it.
No just-syntax parsing occurs on the body.
This means any language, any syntax, including constructs that would otherwise conflict with just’s parser.

* * *

## Internal recipes — replacing external scripts

When a recipe needs both shell commands AND another language, **split into internal recipes** rather than reaching for a subprocess or external script file:

```just
# ✅ Correct: separate recipes, one calls the other
[private]
install:
  #!/usr/bin/env bash
  set -euo pipefail
  mkdir -p ~/.config/myapp
  ln -sf {{justfile_directory()}}/config ~/.config/myapp/config
  just _write-rc-vars   # call internal recipe

# Prefixing with _ is convention for internal/private recipes
_write-rc-vars:
  #!/usr/bin/env python3
  from pathlib import Path
  rc = Path.home() / '.bashrc'
  text = rc.read_text()
  if 'MY_APP_HOME' not in text:
      rc.write_text(text + '\nexport MY_APP_HOME=' + str(Path.home() / '.config/myapp') + '\n')
```

**Call pattern:** `just _recipe-name` or `just --justfile {{justfile()}} _recipe-name` when calling from within a shebang recipe (the `just` binary is on PATH).

Internal recipes:

- Use `[private]` or a leading underscore to keep the recipe out of `just --list`

- Can be any language

- Are version-controlled alongside the [[justfile/SKILL|justfile]]

- Replace the need for `scripts/` directories entirely

```just
# Hide from --list with [private]
[private]
_setup-db:
  #!/usr/bin/env python3
  import sqlite3
  # ...
```

* * *

## Multi-line constructs require shebangs

Without a shebang, each recipe line is a separate shell invocation — variables don’t persist, control flow doesn’t work:

```just
# ❌ Fails — 'fi' runs in a different shell from 'if'
[private]
conditional:
  if true; then
    echo 'True!'
  fi

# ✅ Works — shebang makes the whole body a single script
[private]
conditional:
  #!/usr/bin/env bash
  if true; then
    echo 'True!'
  fi
```

* * *

## Variables and parameters

```just
# Top-level variable
version := "1.0.0"

# With fallback from environment
repo := env_var_or_default("REPO", env_var("HOME") / "myproject")

# Recipe parameter with default
[private]
build target="debug":
  cargo build --{{target}}

# Variadic parameters are useful for non-test file processing.
[private]
run *files:
  ./process {{files}}
```

`{{justfile_directory()}}` — directory containing the [[justfile/SKILL|justfile]] (stable, use instead of `$PWD`) `{{justfile()}}` — absolute path to the [[justfile/SKILL|justfile]] itself

* * *

## @ prefix — silence echo

By default just prints each command before running it.
`@` suppresses this:

```just
# Prints the command, then runs it
[private]
build:
  cargo build

# Silent — only output is the command's stdout/stderr
@build:
  cargo build

# Per-line silence in non-shebang recipes
[private]
setup:
  @echo "Setting up..."
  mkdir -p dist
```

**Note:** `@` has no meaning inside shebang recipes — the whole body is a script, echoing is the shell’s concern.

* * *

## Sharing state between recipes

Each recipe runs in a fresh environment.
To share state:

```just
# ✅ Use just variables (evaluated at parse time)
config_dir := env_var("HOME") / ".config/myapp"

[private]
install:
  mkdir -p {{config_dir}}

[private]
clean:
  rm -rf {{config_dir}}

# ✅ Use dependency recipes + uv direct execution
[private]
run:
  uv run main.py
```

* * *

## Groups

Groups can organize focused test recipes. Preparation and acceptance recipes remain private.

```just
[group('build')]
[private]
build:
  cargo build

[group('build')]
_bundle-assets:
  rsync -a dist/ output/
```

```bash
just --list       # grouped display
just --groups     # show group names only
```

* * *

## Python recipes with uv

`[script]` was stabilized in just 1.38.0. `set unstable` is no longer required.

```just
set script-interpreter := ['uv', 'run', '--script']

[script]
[private]
analyze:
  # /// script
  # requires-python = ">=3.11"
  # dependencies = ["requests"]
  # ///
  import requests
  print(requests.get("https://example.com").status_code)
```

This differs from a plain `#!/usr/bin/env python3` shebang recipe: `[script]` passes the recipe body through `uv run --script`, which reads the inline PEP 723 dependency block and installs deps into an isolated environment automatically.

* * *

## Common patterns

The `default` recipe is covered in *Required baseline form* above; these are additional
building blocks.

```just
# Require a variable to be set
[private]
deploy:
  #!/usr/bin/env bash
  : ${DEPLOY_TARGET:?DEPLOY_TARGET must be set}
  echo "Deploying to $DEPLOY_TARGET"

# Confirm before destructive action
[private]
drop-db:
  #!/usr/bin/env bash
  read -p "Drop database? [y/N] " confirm
  [[ "$confirm" == "y" ]] || exit 1
  psql -c "DROP DATABASE myapp"
```
