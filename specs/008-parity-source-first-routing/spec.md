# Parity requests reach the source-first guidance

**Issue**: [dzackgarza/ai#22](https://github.com/dzackgarza/ai/issues/22), section "Current contract".

## Problem

`known-solution-first` and the dependency rule of `AGENTS.global.md` ("A dependency justifies itself") already require reuse. A request for parity or interoperation that names no tool, format or standard matches no row of the Skills table and no trigger in the skill description. The agent then designs a custom engine and never reads the skill.

## Solution

One new row in the Skills table, one changed skill description, and one new section in `opencode/skills/known-solution-first/SKILL.md`. No new skill, gate, checklist or approval step.

## Requirements

- **FR-001** The Skills table of `AGENTS.global.md` has a new row directly after the row keyed on `"standard"`, `"idiomatic"`, `"best practice"`:
  `| prompt asks for "parity", "interop", "compatibility", a "port", or a "drop-in replacement", or asks to match, import, or support what another tool, format, protocol, standard, or library does | known-solution-first: name what owns the behaviour and survey it before custom design |`
- **FR-002** The `description` of the skill is: `Use when an external project owns an error, tool, library, API, or diagnostic, or the user asks for parity, interop, a standard, or prior art.`
- **FR-003** The skill has a section `## When the Request Asks for Parity or Interop`, directly after `## When the User Invokes a Standard`. The section states:
  1. The first question: which existing standard, file format, protocol, library or tool owns this behaviour? The repository cannot answer it. The agent searches outside the repository in the order of the skill's "Knowledge Source Hierarchy".
  2. The survey: the owner of the behaviour, each alternative that the request names, each dependency of the product that already gives the behaviour, each mature alternative that the search finds. Each entry has a source and what it gives and does not give.
  3. The preference: direct support of the existing format or protocol, delegation to the existing tool, reuse of a library, or adaptation of a mature implementation. These four need no approval and have no order.
  4. A custom implementation needs the survey, a sourced reason for each surveyed alternative that names the required user-visible behaviour that it does not give, and the condition of the dependency rule (a mature reference cited in the specification, or the owner's approval). A rejection of one proposed tool does not complete the survey.
  5. The parity target is the behaviour that the user sees, written as user stories. An output that only a setting or a data structure of the old implementation produces is not a requirement. Plans and tests use the user stories. A test that pins such an output is replaced or removed through `test-guidelines` (linked, not copied).
- **FR-004** The section refers to the existing survey rule ("When the User Invokes a Standard") and to the dependency rule. It does not restate them.
- **FR-005** The section holds two calibration examples, each with the request, the wrong result, the correct disposition and the lesson, in neutral words with no transcript quotation:
  - **QuickTeX definition files.** Request: feature parity with a Vim plugin that expands keywords from user-written definition files. Wrong: a one-way converter to another format and a plan for a new expansion engine; the conversion merged the prose and math dictionaries and lost entries. Correct: direct support of the plugin's definition files, with the editor component's snippet engine for expansion. Lesson: support the existing workflow; the lost prose/math split was user-visible behaviour.
  - **fzf.** Request: replace two fuzzy-match libraries with one. Wrong: the replacement stopped because a test expected an empty result that only a threshold setting of the old library produced. Correct: reuse the one library for both search modes and replace that test with a user-story test. Lesson: an output of an old setting is not parity.

## Acceptance

- A reader applies the Skills table to "Add snippet expansion; users must be able to import the snippet files that they already have" and reaches `known-solution-first`. "Fix the off-by-one in the pagination" does not match the new row.
- The dependency rule and the two existing `known-solution-first` rows are unchanged.
- The word "parity" occurs in `AGENTS.global.md` only in the new row.

## Evidence for the examples

The original records are recovered, in `dzackgarza/agent-transcripts` at `dd2143484e79f4ca268a51ddba8c80222a8b1c7a`:

- QuickTeX: `hosts/racknerd-dd7c4e1/claude/projects/-home-dzack-pandoc-preview-greenfield2/469e51e5-3393-4fae-b600-9c8fa72f5877.jsonl.zst`, records from 2026-06-16T23:05Z to 2026-06-17T15:20Z. Result in `dzackgarza/pandoc-preview` at `4df79ece`: `src-tauri/resources/snippets/quicktex_dict.vim`, `tests/proof/p81-quicktex-native.spec.ts`. Format of the definition files: `https://github.com/brennier/quicktex`, README, "Configuration".
- fzf: `hosts/bahamut/claude/projects/-home-dzack-gitclones-zotero-gui/7f770ddd-6c53-493a-adb9-259f882e9f31.jsonl.zst`, records on 2026-06-21 from 17:12Z to 20:48Z. Result in `dzackgarza/zotero-gui` at `63e50926`: `package.json:36` lists `fzf` and no `fuse.js`.

The gap at `08f283a8`: the request "add snippet expansion; users must be able to import the snippet files that they already have" names no tool, so the row at `AGENTS.global.md:251` does not match, and it has none of the words of the row at line 265. The words "parity" and "interop" do not occur in the skill.

## Out of scope

Changes to `plan`, `speckit-plan` or `test-guidelines`; issues #12, #21, #51.
