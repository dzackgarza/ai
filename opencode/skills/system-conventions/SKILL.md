---
name: system-conventions
description: "Use when choosing a config format, task runner, UI stack, package manager, storage location, secrets handling, or CLI tool."
---
# System Conventions

Environment-wide conventions for this machine and its repos. Follow these by default;
deviate only with explicit user approval.

## Environment

- **Read all READMEs and AGENTS.md files** encountered.

- There are many symlinks on this system; check the file type if you find confusing
  duplication. `~/ai/prompts` is reserved for `local_context` overlays and
  repo-specific guidance.

- The `ai` project (`~/ai`) is a centralized configuration hub for AI agent harnesses
  (Claude Code, Gemini CLI, etc.), using Markdown for prompts and YAML/JSON for config.
  Key directories include AGENTS.md, skills/, and opencode/.

- Review CI is owned by `dzackgarza/ai-review-ci`; consuming repos carry only the
  `.github/workflows/review-{general,slop,pr}.yml` trigger files. Edit schedules,
  thresholds, and `with:` inputs in the consuming repo; edit review behavior upstream.
  Load [[policy-index/SKILL|policy-index]], [[anti-slop/SKILL|anti-slop]], or
  [[reviewing-llm-code/SKILL|reviewing-llm-code]] for behavior changes.

## Secrets and Environment Variables

- Never store or use local secrets or inline them into any shell commands.
  They must be stored in `~/.envrc`, trusted with `direnv allow`, and all projects
  should have a `.envrc` file that either sources `~/.envrc` directly or uses the
  `source_up` directive.

  - Project-local envrc files should be tracked via git, and thus never store true
    secrets, only env vars. If a project truly needs a local secret (rare), it should
    be in a gitignored `.env` file and the envrc file should source it.

- **Never** set env vars inline in shell commands (e.g., `MYSECRET=123 some_command`) —
  these are visible in the process list. Use env files or exports instead.

## Automation and Dependencies

- All project automation routes through `just`: always look for an existing justfile
  and use its recipes, and never run tests, type-checking, builds, publishing, or other
  workflows manually when a recipe exists. Load [[justfile/SKILL|justfile]] when working
  with justfiles or project tasks.

- Dependencies between projects should be routed through GitHub and use `uvx`/`npx -y`
  calls when possible, or explicitly declared as dependencies.
  Load [[tool-provisioning-and-environment-hygiene/SKILL|tool-provisioning-and-environment-hygiene]]
  before provisioning tools or dependencies. Do not tie across file system boundaries
  unless absolutely necessary.

- **Before editing any JSON or YAML file: load [[config-file-editing/SKILL|config-file-editing]].**
  Never raw-edit config files.

## Storage Locations

- Load [[reading-pdfs/SKILL|reading-pdfs]] before PDF extraction or conversion work.

- A PDF to keep goes into the Zotero library ([[zotero/SKILL|zotero]]). A PDF that is only a working file goes under `~/.cache/pdfs`.

## Standard Conventions Map

Problem → canonical system convention.

| Problem | Convention |
|---------|-----------|
| Bespoke config format choice | **TOML.** All bespoke project configs are TOML, parsed with a real TOML parser — never hand-rolled INI/regex parsing, never JSON/YAML for new bespoke configs. Use Python's `tomllib` (read) or `tomli-w`/`tomlkit` (write). |
| Config file location | **XDG-compliant paths.** Configs live under `~/.config/<app>/`, not as sidecar files attached to repos (which are just clutter). |
| Task runner | **justfile** ([[justfile/SKILL|justfile]] skill). Use another runner only where an external constraint requires it. Keep that exception as narrow as possible. |
| Interactive wizards / prompts | **gum.** Any interactive CLI prompt, confirmation, selection, spinner, or wizard — use `gum`. |
| Search / filtering UX | **fzf.** Fuzzy search and interactive filtering of any list. |
| User-facing desktop menus | **dmenu / rofi.** Launchers, quick-select menus, and desktop-issued prompts. |
| Desktop app built from one of the owner's repositories | **Self-updating launcher.** The menu entry runs a launcher in the checkout. The launcher compares a source fingerprint with the last build, rebuilds when they differ, and then starts the app (example: `scripts/desktop/zettlr-pandoc-boot` in Zettlr-pandoc-mathjax). A static installed copy is a defect. Installing or reinstalling is never a manual step, an owner action, or a blocker. |
| Desktop widgets | **ags.** Bars, panels, system tray, and persistent desktop widgets. |
| JS-based projects | **bun.** Runtime and package execution for any JavaScript/TypeScript project. |
| JS dependency management | Install dependencies and run scripts with `pnpm`. |
| Nontrivial CLIs | **Python** ([[writing-scripts-and-cli-interfaces/SKILL|writing-scripts-and-cli-interfaces]] skill). Build command-line tools in Python, not shell, once the task outgrows a one-liner. |
| Memory | The shared memory database on rack. Store a claim, finding or handoff with `memory add`; read with `memory search` and `memory show`. Keep no memory files. |
| Plans | Select the work-unit issue with itree. Use Spec Kit to write its plan and tasks on the issue. |
| System-wide search | **locate** (or `kpsewhich` for TeX), not `rg ~`-style filesystem crawls. Use the right index for the domain. |
| Mathematical calculations | **Prefer symbolic and semantic.** `sage`, `sympy`, GAP, Julia, Macaulay2, Singular — not naive float arithmetic. |
| Web UIs | **Vite + Svelte/React + Tailwind.** Never hand-roll HTML or CSS; use the framework's component and styling system. |
| Desktop UIs | **Tauri** ([[developing-linux-guis/SKILL|developing-linux-guis]] skill). Never Qt, Electron, or other heavy GUI frameworks. |
| Markdown parsing | **Pandoc CLI or package, use the AST.** Always semantic parsing, never regex. Embedded Pandoc + custom filters highly preferable to hand-rolled scraping solutions. |
| LaTeX parsing | **Pandoc AST, plastex.** Semantic parsing, never regex-based extraction. |
| Linters / type-checkers / autoformatters | **Always integrated in upstream QC.** Use locally and then push upstream. Prefer always-on, opinionated autoformatters and always use autofix flags. |
| Autoformatting markdown | **Flowmark fork.** Use the flowmark fork for semantic markdown autoformatting. |
| PDF parsing | **reading-pdfs** ([[reading-pdfs/SKILL|reading-pdfs]] skill). Use Mistral OCR API as primary extraction; MinerU for local structured extraction. Never hand-rolled PDF scraping. |
| Finding papers | **Local Zotero search first** ([[zotero/SKILL|zotero]] skill), which has markdown extractions — cite by BibTeX key. arxiv ([[research-discovery/search/search|arxiv]] skill) second, cite by URL. |
| APIs | **OpenAPI spec.** Always describe APIs with an OpenAPI specification. |
| Compliance, provenance, governance, release-identity machinery | **Minimal mechanism only.** Load [[policy-index/SKILL]] (`POLICY.NO_COMPLIANCE_MAXIMALISM`) before adding any hash, provenance manifest, release-identity chain, certification ledger, or programme-completion record. Calibrate to a single-maintainer personal research tool unless the user explicitly specifies a larger operational model. The diagnostic catalog is [[llm-failure-modes/coding-failures]] (failure mode #25). |
| Greenfield is never greenfield | **Find 3–5 strong, vetted reference implementations first** ([[known-solution-first/SKILL]] skill). Borrow liberally — not as dependencies, but as a way to understand patterns in code that has already solved the problems. Never implement from scratch without first finding prior art. |

## CLI Tool Routing

Use `fd --glob NAME ROOT` to match filenames and `rg PATTERN ROOT` to search text.
Add `--hidden --no-ignore` to include hidden and ignored paths.

### Choosing a tool by task

Prefer tool-routing skills over memorized commands:

- Memory: the `memory` command, described in [[reading-transcripts/SKILL|reading-transcripts]]
- GitHub, `gh`, commits, PRs, issues, deletion: [[git-guidelines/SKILL|git-guidelines]]
- Project automation and command discovery: [[justfile/SKILL|justfile]]
- Local structure and debugging surfaces: [[systematic-debugging/reality-grounded-debugging|reality-grounded-debugging]]
- External docs, Context7, DeepWiki, package/API/compiler/provider errors:
  [[known-solution-first/SKILL|known-solution-first]]
- Semantic narrowing after broad discovery: `probe`
- Structural search and syntax-aware rewrites: `ast-grep`
- Workspace symbols/references/rename when the language server is known-good: `lsp-cli`
- Language-specific semantic rename: `gorename`, `clang-rename`, `ts-morph`, `rope`,
  or OpenRewrite
- Repeatable JavaScript/TypeScript codemods: `jscodeshift`
- JSON/YAML edits: [[config-file-editing/SKILL|config-file-editing]]
- Python scripts, `uv`, missing dependencies, install choices:
  [[tool-provisioning-and-environment-hygiene/SKILL|tool-provisioning-and-environment-hygiene]]
- PDFs: [[reading-pdfs/SKILL|reading-pdfs]]
- Markdown formatting and prose rewrites: [[writing/clarity/clarity|writing-clearly-and-concisely]],
  [[writing/agent-audiences/agent-audiences|writing-for-agent-audiences]], and the project justfile
- Frontend and GUI work: [[design/SKILL|design]], [[responsive-design/SKILL|responsive-design]],
  [[developing-linux-guis/SKILL|developing-linux-guis]]
- Mathematical research tooling: [[mathematics/SKILL|mathematics]] (lattices, sagemath,
  and computation subskills), [[lean4/SKILL|lean4]], [[research-discovery/search/search|arxiv]],
  [[research-discovery/SKILL|research-discovery]]
- Harness-specific waits or wakeups: [[codex/SKILL|codex]] or claude-code,
  as applicable
- Delegated paid-model work: ask before using `gemini`, `codex`, `claude`, `qwen`, or
  `jules`; load the matching delegation skill first

When pushing text through `gh` or shell commands, avoid backticks in user-supplied
message bodies because they trigger shell escaping hazards.

## Long-Running Work

- For long-running commands, use PTYs/sessions and poll them.
  Do not create artificial short timeouts for ordinary engineering work.

- When you kick off a long-running background job — build, test suite, training run,
  batch, remote task, or dispatched agent — and will stop to wait for it, give the user
  an expected-completion ETA before you wait, grounded in the job's own reported
  duration, its historical runtime, or its observed progress rate. Do not go silent and
  leave the user blind to when the job should return. This concrete completion ETA for
  an already-running job is operational status, not a time estimate for proposed work,
  and is the explicit exception to the "never write time estimates" ban.

## Writing and Knowledge Transfer

- Never write or discuss time estimates for work you suggest (sole exception: the
  running-job ETA above). Never insert manual section counters in Markdown. Keep
  canonical facts in one source and route to it instead of restating dynamic metadata.

- After any knowledge-transfer edit, perform an explicit semantic comparison between
  the new destination docs and the old source material. Knowledge transfer includes
  moving instructions into skills, consolidating docs, retiring docs after migration,
  rewriting prompts, or replacing local procedures with global guidance. Check for lost
  endpoints, commands, hostnames, paths, credential models, state machines, evidence
  requirements, examples, warnings, and operational constraints. Any watering-down,
  vague summarization, generic regression-to-the-mean wording, missing concrete
  procedure, or weakened prohibition is a defect. Rectify it immediately before
  deleting, retiring, or relying on the old source.

### Migration Means Everything Arrives

*Principle: one fact, one owner. A migration exists to move ownership, and it is not
finished while two owners exist.*

A migration moves the content of a source into a destination. It is not an opportunity
to curate, and its decision criterion is never quality, activity, or completeness.

- **The criterion is enrichment.** If material enriches what the destination holds, it
  migrates — copied, or synthesized alongside existing material that covers the same
  ground. Nothing else decides.
- **Unfinished is not disposable.** In-progress exploration, a partial program, an
  unresolved disagreement between a paper's count and a computation — these are the
  research. A discrepancy that is not yet explained is a reason to migrate, not a reason
  to drop: it is the finding.
- **Doctrine governs new additions, not migrations.** Rules that constrain what may be
  added to a repository do not license discarding existing material on its way in.
  Testing migrated content against such criteria is a category error, and the reasoning
  that produces it ("dead", "abandoned", "unfinished") should stop the migration and
  raise the question instead.
- **A migration ends with the source gone.** Synthesize the source into durable form in
  the destination — text, figures, code, macros, everything — and then the source ceases
  to exist. Keeping a maintained copy alongside the destination means the migration did
  not happen; there are now two owners of one fact.
- **Scale a migration by its loop body.** Listing the files, batching them, judging each
  batch against the destination, and copying or synthesizing is a simple repeated
  operation. It does not need a fan-out for an import-path change that an AST tool
  performs directly, and it does not need baselines or test runs in the middle of a
  structural move.
