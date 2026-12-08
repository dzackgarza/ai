---
name: "speckit-specify"
description: "Create or update the feature specification from a natural language feature description."
compatibility: "Requires spec-kit project structure with .specify/ directory"
metadata:
  author: "github-spec-kit"
  source: "templates/commands/specify.md"
---


## User Input

```text
$ARGUMENTS
```

You **MUST** consider the user input before proceeding (if not empty).

## Mathematical specifications

Use this skill for mathematics only in the native `research-plan` statement-definition
workflow. Its output is the literal Lean proposition `P` for the complete assigned
result, with the definitions that give it meaning. The separate `research-task`
proof/disproof workflow consumes that fixed output and cannot invoke this skill.
Types, definitions, quantifiers and maps are requirements; the software rules below
about technology-agnostic documents do not apply. Follow
[[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] for code changes.

- Read the full assigned source, standing hypotheses and referenced definitions.
  Preserve every requested conclusion and case. Associate source locators with actual
  Lean declarations in the existing specification. A prose acceptance criterion,
  arbitrary `Prop` parameter or record containing the desired conclusion is not `P`.
- Discover the available upstream CLI and MCP tools in this workflow. Read their
  actual help or tool schemas and the project's library pins before use. Follow
  Google's pinned [formalize skill](https://github.com/google-deepmind/formal-papers/blob/e40841e338ca701766205118b02a9f4339ceef94/.agents/skills/formalize/SKILL.md)
  and [agent instructions](https://github.com/google-deepmind/formal-papers/blob/e40841e338ca701766205118b02a9f4339ceef94/AGENTS.md)
  for source reading and library reuse. Search the available Mathlib, TauCeti, Cslib
  and PaperLib sources with their existing tools; inspect declaration types and
  definition bodies at the actual dependency revisions. Search summaries do not
  replace source inspection. Implement missing semantic definitions in this workflow.
- Write all owned Lean in `~/gitclones/lean-categories`. State the actual hypotheses,
  quantifier order, universes, domains, codomains, maps and relations. A universal
  property includes existence, uniqueness and compatibility on the actual maps.
  Preserve the source domain and conclusions; do not assume the result or substitute
  a surrogate object. Other repositories refer to the exact formal-owner sources.
- Compile the module containing `P` with its actual definitions and dependencies.
  Inspect its elaborated type and unfolded definitions against the source. `P` must
  elaborate without assuming its own truth; statement compilation does not require
  a proof of `P`. Complete source correspondence and semantic definitions here.
- Supply the exact committed module, declaration and dependency pins defining `P`
  to the native workflow's output binding. Use its actual compiler check before
  submission. The handoff fixes `P` and its semantics for proof/disproof; neither a
  subsequent proof attempt nor a counterexample can reopen this workflow.
- Preserve the original assignment's editorial, consumer and external delivery
  requirements in the existing specification. The proof workflow completes those
  applicable obligations after its mathematical check without changing `P`.

## Pre-Execution Checks

**Check for extension hooks (before specification)**:
- Check if `.specify/extensions.yml` exists in the project root.
- If it exists, read it and look for entries under the `hooks.before_specify` key
- If the YAML cannot be parsed or is invalid, do not skip silently: tell the user that `.specify/extensions.yml` could not be read (include the parser error) and that no hooks were checked, including any mandatory (`optional: false`) hooks registered there, then continue normally
- Filter out hooks where `enabled` is explicitly `false`. Treat hooks without an `enabled` field as enabled by default.
- For each remaining hook, do **not** attempt to interpret or evaluate hook `condition` expressions:
  - If the hook has no `condition` field, or it is null/empty, treat the hook as executable
  - If the hook defines a non-empty `condition`, skip the hook and leave condition evaluation to the HookExecutor implementation
- When constructing command invocations from hook command names, replace dots (`.`) with hyphens (`-`). For example, `speckit.git.commit` → `$speckit-git-commit`.
- For each executable hook, output the following based on its `optional` flag:
  - **Optional hook** (`optional: true`):
    ```
    ## Extension Hooks

    **Optional Pre-Hook**: {extension}
    Command: `/{command}`
    Description: {description}

    Prompt: {prompt}
    To execute: `/{command}`
    ```
  - **Mandatory hook** (`optional: false`):
    ```
    ## Extension Hooks

    **Automatic Pre-Hook**: {extension}
    Executing: `/{command}`
    EXECUTE_COMMAND: {command}

    Wait for the result of the hook command before proceeding to the Outline.
    ```
    After emitting the block above you MUST actually invoke the hook and wait for it to finish before continuing. Run it the same way you would run the command yourself in this agent/session (the invocation may differ from the literal `{command}` id shown above, e.g. a skills-mode agent runs it as `/skill:speckit-...` or `$speckit-...`). Emitting the block alone does not run the hook.
- If no hooks are registered or `.specify/extensions.yml` does not exist, skip silently

## Outline

Use the actual authorized feature description from the triggering assignment,
owning issue and discussion. Do not treat a work-unit identifier or workflow
gate text as the feature description. In an autonomous workflow, resolve
ambiguity using source evidence, contracts, and delegated decisions. Do not
wait for a routine response or invoke the interactive clarification skill.
Decide each remaining question with your best judgement and record the
decision as an assumption with its rationale. An existing spec is
revised in place rather than overwritten.

Given that feature description, do this:

1. **Generate a concise short name** (2-4 words) for the feature:
   - Analyze the feature description and extract the most meaningful keywords
   - Create a 2-4 word short name that captures the essence of the feature
   - Use action-noun format when possible (e.g., "add-user-auth", "fix-payment-bug")
   - Preserve technical terms and acronyms (OAuth2, API, JWT, etc.)
   - Keep it concise but descriptive enough to understand the feature at a glance
   - Examples:
     - "I want to add user authentication" → "user-auth"
     - "Implement OAuth2 integration for the API" → "oauth2-api-integration"
     - "Create a dashboard for analytics" → "analytics-dashboard"
     - "Fix payment processing timeout bug" → "fix-payment-timeout"

2. **Branch creation** (optional, via hook):

   If a `before_specify` hook ran successfully in the Pre-Execution Checks above, it will have created/switched to a git branch and output JSON containing `BRANCH_NAME` and `FEATURE_NUM`. Note these values for reference, but the branch name does **not** dictate the spec directory name.

   If the user explicitly provided `GIT_BRANCH_NAME`, pass it through to the hook so the branch script uses the exact value as the branch name (bypassing all prefix/suffix generation).

3. **Create the spec feature directory**:

   Specs live under the default `specs/` directory unless the user explicitly provides `SPECIFY_FEATURE_DIRECTORY`.

   **Resolution order for `SPECIFY_FEATURE_DIRECTORY`**:
   1. If the user explicitly provided `SPECIFY_FEATURE_DIRECTORY` (e.g., via environment variable, argument, or configuration), use it as-is
   2. Otherwise, auto-generate it under `specs/`:
      - Check `.specify/init-options.json` for `feature_numbering` (preferred) or `branch_numbering` (deprecated, migration only — will be removed in a future release)
      - If `"timestamp"`: prefix is `YYYYMMDD-HHMMSS` (current timestamp)
      - If `"sequential"` or absent: prefix is `NNN` (next available 3-digit number after scanning existing directories in `specs/`)
      - Construct the directory name: `<prefix>-<short-name>` (e.g., `003-user-auth` or `20260319-143022-user-auth`)
      - Set `SPECIFY_FEATURE_DIRECTORY` to `specs/<directory-name>`
      - If `branch_numbering` was used (and `feature_numbering` was absent), emit a one-line warning: "⚠️ `branch_numbering` in init-options.json is deprecated. Rename to `feature_numbering`."

   **Create the directory and spec file**:
   - Run `.specify/scripts/bash/resolve-template.sh spec-template --json` from the repository root and parse `TEMPLATE_CONTENT` as the active `spec-template`. The shared resolver composes project overrides, preset layers, and extension layers over the core template, including `append`, `prepend`, and `wrap` strategies. If it fails, stop and report the resolution error; do not continue with only one contributing template layer.
   - `mkdir -p SPECIFY_FEATURE_DIRECTORY`
   - For a new feature with no specification, write `TEMPLATE_CONTENT` to `SPECIFY_FEATURE_DIRECTORY/spec.md` as the starting point. If the spec already exists, read and revise it in place, preserving compatible requirements, stable identities and evidence. Do not copy a template file from disk instead: when a preset composes `spec-template`, no single file holds the full template.
   - Set `SPEC_FILE` to `SPECIFY_FEATURE_DIRECTORY/spec.md`
   - Persist the resolved path to `.specify/feature.json`:
     ```json
     {
       "feature_directory": "<resolved feature dir>"
     }
     ```
     Write the actual resolved directory path value (for example, `specs/003-user-auth`), not the literal string `SPECIFY_FEATURE_DIRECTORY`.
     This allows downstream commands (`$speckit-plan`, `$speckit-tasks`, etc.) to locate the feature directory without relying on git branch name conventions.

   **IMPORTANT**:
   - You must only create one feature per `$speckit-specify` invocation
   - The spec directory name and the git branch name are independent — they may be the same but that is the user's choice
   - The spec directory and file are always created by this command, never by the hook

4. Use `TEMPLATE_CONTENT` to understand required sections.

5. **IF EXISTS**: Load `.specify/memory/constitution.md` for project principles and governance constraints.

6. Follow this execution flow for software; mathematical work uses the compiled
   statements and source correspondence required above:
    1. Parse user description from arguments
       If empty: ERROR "No feature description provided"
    2. Extract key concepts from description
       Identify: actors, actions, data, constraints
    3. For unclear aspects:
       - Make informed guesses based on context and industry standards
       - Only mark with [NEEDS CLARIFICATION: specific question] if:
         - The choice significantly impacts feature scope or user experience
         - Multiple reasonable interpretations exist with different implications
         - No reasonable default exists
       - **LIMIT: Maximum 3 [NEEDS CLARIFICATION] markers total**
       - Prioritize clarifications by impact: scope > security/privacy > user experience > technical details
    4. Fill User Scenarios & Testing section
       If no clear user flow: ERROR "Cannot determine user scenarios"
    5. Generate Functional Requirements
       Each requirement must be testable
       Use reasonable defaults for unspecified details (document assumptions in Assumptions section)
       State each default as its concrete content. "Industry standard", "standard expectations" and "as X does" state no content
    6. Define Success Criteria
       Create measurable, technology-agnostic outcomes
       State outcomes that a user or a test can observe. Give a number for time, volume or rate only when the request gives that number
       Each criterion must be verifiable without implementation details
    7. Identify Key Entities (if data involved)
    8. Return: SUCCESS (spec ready for planning)

7. Write the specification to SPEC_FILE using the template structure, replacing placeholders with concrete details derived from the feature description (arguments) while preserving section order and headings.

8. **Specification Quality Validation**: For mathematics, complete the native statement checks and source comparison above. The checklist procedure below applies to software:

   a. **Create Spec Quality Checklist**: Generate a checklist file at `SPECIFY_FEATURE_DIRECTORY/checklists/requirements.md` using the checklist template structure:

      ```markdown
      # Specification Quality Checklist: [FEATURE NAME]

      **Purpose**: Validate specification completeness and quality before proceeding to planning
      **Created**: [DATE]
      **Feature**: [Link to spec.md]

      ## Content Quality

      - [ ] No implementation details (languages, frameworks, APIs)
      - [ ] Focused on user value and business needs
      - [ ] Written for non-technical stakeholders
      - [ ] All mandatory sections completed

      ## Requirement Completeness

      - [ ] No [NEEDS CLARIFICATION] markers remain
      - [ ] Requirements are testable and unambiguous
      - [ ] Success criteria are measurable
      - [ ] Success criteria are technology-agnostic (no implementation details)
      - [ ] All acceptance scenarios are defined
      - [ ] Edge cases are identified
      - [ ] Scope is clearly bounded
      - [ ] Dependencies and assumptions identified

      ## Feature Readiness

      - [ ] All functional requirements have clear acceptance criteria
      - [ ] User scenarios cover primary flows
      - [ ] Feature meets measurable outcomes defined in Success Criteria
      - [ ] No implementation details leak into specification

      ## Notes

      - Items marked incomplete require source corrections before planning; no mandatory interactive clarification stage.
      ```

   b. **Run Validation Check**: Review the spec against each checklist item:
      - For each item, determine if it passes or fails
      - Document specific issues found (quote relevant spec sections)

   c. **Handle Validation Results**:

      - **If all items pass**: Mark checklist complete and proceed to the Mandatory Post-Execution Hooks section

      - **If items fail (excluding [NEEDS CLARIFICATION])**:
        1. List the failing items and specific issues
        2. Update the spec to address each issue
        3. Re-run validation and correct the remaining actual deficiencies until the specification satisfies the requirements. Do not accept an iteration cap as completion.

      - **If [NEEDS CLARIFICATION] markers remain**:
        1. Read the owning request, issue, existing contracts, code, and relevant evidence.
        2. Resolve all delegated implementation and design choices, recording the actual rationale and assumptions.
        3. Decide each remaining choice with your best judgement. Replace its marker with the decision and record the decision as an assumption with its rationale.
        4. Revalidate the specification before reporting completion. Only use interactive questions in an explicitly requested interactive clarification session.

   d. **Update Checklist**: After each validation iteration, update the checklist file with current pass/fail status

## Mandatory Post-Execution Hooks

**You MUST complete this section before reporting completion to the user.**

Check if `.specify/extensions.yml` exists in the project root.
- If it does not exist, or no hooks are registered under `hooks.after_specify`, skip to the Completion Report.
- If it exists, read it and look for entries under the `hooks.after_specify` key.
- If the YAML cannot be parsed or is invalid, do not skip silently: tell the user that `.specify/extensions.yml` could not be read (include the parser error) and that no hooks were checked, including any mandatory (`optional: false`) hooks registered there, then continue to the Completion Report.
- Filter out hooks where `enabled` is explicitly `false`. Treat hooks without an `enabled` field as enabled by default.
- For each remaining hook, do **not** attempt to interpret or evaluate hook `condition` expressions:
  - If the hook has no `condition` field, or it is null/empty, treat the hook as executable
  - If the hook defines a non-empty `condition`, skip the hook and leave condition evaluation to the HookExecutor implementation
- When constructing command invocations from hook command names, replace dots (`.`) with hyphens (`-`). For example, `speckit.git.commit` → `$speckit-git-commit`.
- For each executable hook, output the following based on its `optional` flag:
  - **Mandatory hook** (`optional: false`) — **You MUST emit `EXECUTE_COMMAND:` for each mandatory hook**:
    ```
    ## Extension Hooks

    **Automatic Hook**: {extension}
    Executing: `/{command}`
    EXECUTE_COMMAND: {command}
    ```
    After emitting the block above you MUST actually invoke the hook and wait for it to finish before continuing. Run it the same way you would run the command yourself in this agent/session (the invocation may differ from the literal `{command}` id shown above, e.g. a skills-mode agent runs it as `/skill:speckit-...` or `$speckit-...`). Emitting the block alone does not run the hook.
  - **Optional hook** (`optional: true`):
    ```
    ## Extension Hooks

    **Optional Hook**: {extension}
    Command: `/{command}`
    Description: {description}

    Prompt: {prompt}
    To execute: `/{command}`
    ```

## Completion Report

Report completion to the user with:
- `SPECIFY_FEATURE_DIRECTORY` — the feature directory path
- `SPEC_FILE` — the spec file path
- Checklist results summary
- Readiness for the next stage selected by the workflow

**NOTE:** Branch creation is handled by the `before_specify` hook (git extension). Spec directory and file creation are always handled by this core command.

## Quick Guidelines

These software guidelines do not remove mathematical declarations or their semantics
from a mathematical specification.

- Focus on **WHAT** users need and **WHY**.
- Avoid HOW to implement (no tech stack, APIs, code structure).
- What the user sees and does is WHAT. For each story with an interface, state each screen, its elements, their arrangement, and each of its states.
- The specification is complete when an implementer can build and test each user story without a decision that the specification does not state.
- Written for business stakeholders, not developers.
- DO NOT create any checklists that are embedded in the spec. That will be a separate command.

### Section Requirements

- **Mandatory sections**: Must be completed for every feature
- **Optional sections**: Include only when relevant to the feature
- When a section doesn't apply, remove it entirely (don't leave as "N/A")

### For AI Generation

When creating this spec from a user prompt:

1. **Resolve from evidence**: Use the actual request, project contracts, established conventions and relevant sources.
2. **Document assumptions**: Record delegated choices with their rationale, without inventing owner requirements.
3. **Resolve ambiguity autonomously**: Decide each open choice with your best judgement.
4. **Think like a tester**: Every vague requirement should fail the "testable and unambiguous" checklist item
5. **Common areas needing clarification** (only if no reasonable default exists):
   - Feature scope and boundaries (include/exclude specific use cases)
   - User types and permissions (if multiple conflicting interpretations possible)
   - Security/compliance requirements (when legally/financially significant)

**Reasonable defaults** (decide these; do not ask): data retention, error handling of a failure that the user stories reach, authentication method, integration patterns. Write the value that you chose in the specification:

- Wrong: "Data retention: industry standard."
- Right: "The app keeps each export until the user deletes it."

**The long tail** (do not decide these and do not ask): runtime timing limits, timeouts, retries, performance targets, load and scale targets, rate limits, hardening. The specification states one only when the request states it (runbook, Constitution defaults, *Order of development*). A feature whose behaviour has not landed has no runtime timing requirement. The feedback loop of work on the repository has its own specification (runbook, Constitution defaults, *Feedback-loop specification*).

### Success Criteria Guidelines

Success criteria must be:

1. **Observable**: A user or a test can tell that the outcome holds. A metric (time, percentage, count, rate) only when the request gives it
2. **Technology-agnostic**: No mention of frameworks, languages, databases, or tools
3. **User-focused**: Describe outcomes from user/business perspective, not system internals
4. **Verifiable**: Can be tested/validated without knowing implementation details

**Good examples**:

- "A user exports the selected records, and each one appears in the library with its title, its authors and its attached file"
- "After a restart, the user sees the draft that was open"
- "A search for a word in a title lists each record whose title has that word"

**Bad examples** (implementation-focused):

- "React components render efficiently" (framework-specific)
- "Redis cache hit rate above 80%" (technology-specific)

**Bad examples** (invented numbers):

- "95% of searches return results in under 1 second" (the request gave no time)
- "System supports 10,000 concurrent users" (the request gave no load)
- "The send times out after 30 seconds" (the request gave no timeout, and the send does not exist yet)

## Done When

- [ ] Specification written to `SPEC_FILE` and validated by the applicable mathematical or software checks
- [ ] Mathematical work outputs compiled, source-faithful `P` with its semantic definitions and immutable source binding for the separate proof/disproof workflow
- [ ] Extension hooks dispatched or skipped according to the rules in Mandatory Post-Execution Hooks above
- [ ] Completion reported with the feature directory, specification path and applicable check results
