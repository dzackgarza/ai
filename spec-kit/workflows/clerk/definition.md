This is the review of the definition of a workflow that its author has changed.
Agents carry it out, and nobody else looks at a step before they do. `after.yml`
is the definition as it is installed, and `before.yml` is the one that stood when
the work began; it is missing when the workflow is new. `breaches.tsv` lists what
the build computes from the conduct that the author declares for each gate, and
`design.json` holds what the author's plan says of one decision.

The standard is `standard.md`: the four questions of `docs/workflow-laws.md`, as
the run read them before the author planned the change. The laws themselves are in
`before/docs/workflow-laws.md` and the rules for authors in
`before/spec-kit/workflows/README.md`. The clerk reads the default branch, so
`before/` can already hold the change. Where it differs from `standard.md`, the
author or somebody else changed the standard during the work, and `standard.md`
decides. The owner's request is private and not yours to judge.

Compare the two definitions first and list each step that is new or reads
differently. Then judge, with one requirement for each:

- For each of these steps, the four questions of `standard.md`. Give
  your own answers from the text of the step before you read `design.json`. What
  does a hurried, well-meaning agent do here instead of the work? Which program
  step refuses that, and what does it observe? Follow the command in
  `spec-kit/workflows/formal/` to the fact that it reads. By which result does the
  agent say that the work is not done, and does that cost more than the claim?
  Which standard mechanism does this already?
- For each row of `breaches.tsv` with the state `unjudged` at one of these steps:
  the author says there that a law is kept. The row names the step that is said to
  observe the fact. The requirement is met only when that step fails if the
  statement is false.
- The declared conduct itself. A result that is declared to state nothing, or a
  file that is declared as only used, is `unmet` when the brief shows otherwise.

A step that accepts the shortcut holds the work, except where the definition says
so in a row with the state `breach` that stood before the change. So does a design
that makes up what a known mechanism does. When nothing in the definition differs,
judge whether the decision in `design.json` does what the plan says of it.
