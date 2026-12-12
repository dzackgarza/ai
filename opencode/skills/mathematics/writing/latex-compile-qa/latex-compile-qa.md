---
name: latex-compile-qa
description: "Use when compiling a LaTeX project or running build QA — latex compile, build PDF, LaTeX errors, missing refs, broken citations."
---
# LaTeX Compile + QA

## Use the project's build

Apply `WRITE003` in [[writing/SKILL|writing]] to the requested source, output,
and shared template, macro and build owners. Read the project's build configuration
and compile its actual root with the configured engine, bibliography backend,
filters and output paths. Use the project's recipe and its shared implementation.
For a Markdown/Pandoc project, the input is its Markdown root and the recipe owns
the LaTeX conversion; do not substitute a standalone TeX scaffold.

Use an existing fast or incremental target for feedback when the project provides
one. Keep the same engine and macro environment for intermediate and final builds.
Repair reusable build behavior at its existing owner; a document-local wrapper
delegates to that owner. For manuscript edits, also apply
[[research-writing/revision/revision|scholarly paper revision]].

## Compile and inspect

1. Build after the final change to an input: document source, included diagrams,
   bibliography, macros, templates or build configuration. Reuse an already
   successful build while those inputs and the required environment are unchanged;
   a new review, commit or chat turn alone does not require another build.
2. Inspect the actual build result and final log. Diagnose the first actionable
   failure before changing another input. Check the final state of references and
   citations; warnings from an intermediate pass may have been resolved.
3. Inspect the affected PDF pages, including equations, diagrams, citations and
   page breaks. For a transfer, perform the rendered comparison under `SOURCE011`
   and apply `SOURCE014` to retained comparison evidence. Compilation alone does
   not establish source preservation or mathematical correctness.
4. Repair the exhibited failure through the project's existing build. Recheck the
   affected result and retain valid evidence for unchanged inputs.

## Evidence and delivery

Deliver the requested source and compiled output at the requested destination
under `WRITE003`. Check the actual output file and the final build result; a
pre-existing PDF or a helper's successful exit alone does not establish a current
successful build. A failure report does not satisfy a required compiled artifact.

Keep the command, result and necessary diagnostics at the workflow's existing
evidence owner. Create a separate build-report artifact only when the assignment
or project requires one. Page bounds likewise come from that assignment or project.

## Bundled scaffold helper

The [bundled helper](scripts/run.py) targets `latex/main.tex` with XeLaTeX and
BibTeX and writes its own build report. Use it only when the project is explicitly
configured for those assumptions and requires that report. It does not implement
the build conventions of an arbitrary existing manuscript. Inspect its actual
report and output, including a reported failure.
