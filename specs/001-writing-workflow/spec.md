# Feature Specification: Writing workflow

**Feature Directory**: `specs/001-writing-workflow`

**Created**: 2026-12-02

**Status**: Draft

**Input**: The owner requires a shared Spec Kit workflow for writing work. Its
stages require the agent to read the writing skills. The existing shared
workflow is built for code and has no stage for a source text.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Transfer a source text (Priority: P1)

An agent receives an assignment that takes an existing text as its input: a
copy-edit, an edit, a rewrite, a migration, or a synthesis. The agent starts the
writing workflow. The workflow stops the agent at a stage that names the writing
skills to read, then at a stage that makes it read the source in full, and only
then lets it write. Before delivery the destination is compared with the source
and reviewed by a reader who did not write it.

**Why this priority**: This is the case that lost the owner's work. A migration
ran under a workflow with no stage for the source, and the destination replaced
the author's definitions with the standard ones.

**Independent Test**: Start a run with the writing workflow, select the transfer
route, and advance stage by stage. The order of the stages and the permitted
results are the observable behaviour.

**Acceptance Scenarios**:

1. **Given** a new work unit, **When** the agent starts the writing workflow,
   **Then** the first stage asks for the route and offers draft, transfer and
   review.
2. **Given** the transfer route, **When** the agent advances, **Then** the next
   stage requires the skills to be read, the stage after it requires the source
   to be read, and the writing stage comes after both.
3. **Given** a written destination, **When** the comparison with the source
   finds a gap, **Then** the workflow returns to the writing stage.
4. **Given** a converged comparison, **When** the independent reader returns
   findings, **Then** the workflow returns to the writing stage and a later
   review is a new occurrence.
5. **Given** an aligned review, **When** delivery is recorded, **Then** the run
   is complete.

---

### User Story 2 - Draft new prose (Priority: P2)

An agent receives an assignment to write new prose with no source text. The
workflow requires the skills to be read and goes to the writing stage with no
source stage.

**Why this priority**: New prose is the second most common writing assignment
and needs the same skills and the same independent reader.

**Independent Test**: Start a run, select the draft route, and check that the
stage after the skills stage is the writing stage.

**Acceptance Scenarios**:

1. **Given** the draft route, **When** the skills stage is recorded, **Then**
   the next stage is the writing stage.

---

### User Story 3 - Review a text (Priority: P3)

An agent receives an assignment to review a text and nothing else. The workflow
requires the skills to be read and the text and its source to be read. Its
writing stage produces findings. Its instructions do not permit an edit of the
text.

**Why this priority**: A review that edits the text exceeds its authorization.

**Independent Test**: Start a run, select the review route, and read the stage
instructions that the workflow returns.

**Acceptance Scenarios**:

1. **Given** the review route, **When** the skills stage is recorded, **Then**
   the next stage is the source stage.
2. **Given** the review route, **When** the writing stage is reached, **Then**
   its instruction says that the text is not edited.

---

### User Story 4 - One command for both workflows (Priority: P1)

An agent uses the same command for the writing workflow and for the existing
workflow. It names the workflow when it starts a run. Every later command works
from the run identifier.

**Why this priority**: Without it the writing workflow cannot be started.

**Independent Test**: Start one run of each workflow under the same work-unit
identity and check that they are two runs, that each is listed with its
workflow, and that a blocker can be recorded and resolved on the writing run.

**Acceptance Scenarios**:

1. **Given** a run of the existing workflow for a work unit, **When** the agent
   starts the writing workflow for the same work unit, **Then** a second run
   starts and the first run is not returned.
2. **Given** a run of the writing workflow, **When** the agent starts the
   writing workflow again for the same work unit, **Then** the same run is
   returned.
3. **Given** runs of both workflows, **When** the agent lists runs, **Then**
   each run is listed with the workflow that it belongs to.
4. **Given** a start command with no workflow named, **When** it runs, **Then**
   it starts the existing workflow.
5. **Given** a start command that names a workflow that does not exist,
   **When** it runs, **Then** it fails and starts no run.

### Edge Cases

- A stage result that the current stage does not permit is refused.
- A result submitted for an earlier occurrence of a stage is refused.
- A blocked writing stage does not advance until the blocker is resolved.
- A review of a text that has no source: the source stage is recorded after the
  text under review is read.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: A second shared workflow, with the identifier `writing`, MUST
  exist beside the existing shared workflow and MUST be available in every
  repository without a copy in that repository.
- **FR-002**: The first stage MUST select one of three routes: `draft` (new
  prose with no source text), `transfer` (a copy-edit, edit, rewrite, migration
  or synthesis of an existing text) and `review` (inspection only).
- **FR-003**: A skills stage MUST come before every other stage after the first
  one. Its instruction MUST name the skills to read in full: the `writing`
  router and the specialist that it selects for the kind of prose;
  `source-fidelity` when a source text exists; `mathematical-writing-policy` and
  the repository's writing conventions when the text is mathematical;
  `research-writing` and its revision or synthesis skill when the text is a
  scholarly manuscript.
- **FR-004**: On the transfer and review routes, a source stage MUST come before
  the writing stage. On the transfer route its instruction MUST require the
  source to be read in full, the operation to be named, the statement of what
  the source does that the standard treatment does not, and the list of the
  units of the source.
- **FR-005**: After the route-specific stages, the workflow MUST repeat four
  stages until all three checks pass: write, compare, independent review,
  deliver. A finding at comparison, review or delivery MUST return the run to
  the writing stage.
- **FR-006**: The comparison stage MUST require the destination to be compared
  with the source unit by unit and the text to be checked against the policies
  of the skills that were read.
- **FR-007**: The independent review stage MUST require a fresh reader who did
  not write the text, who reads the same skills and the source, and whose
  returned verdict the coordinating agent records without change.
  On the review route, the fresh reader checks each finding of the review
  against the text and against the rule that the finding cites.
- **FR-008**: The delivery stage MUST require a report of every unit of the
  source that was not kept and MUST require that the source stays in place.
- **FR-009**: On the review route, the stage instructions MUST state that the
  text under review is not edited.
- **FR-010**: The start command MUST accept the workflow identifier. The other
  commands MUST work on a run of either workflow. A run MUST be matched to a
  work unit only inside its own workflow.
- **FR-011**: The blocker commands MUST work on a writing run as they do on a
  run of the existing workflow.
- **FR-012**: The global instruction file and the workflow runbook MUST say
  which assignments use the writing workflow and how to start it.

### Key Entities

- **Workflow definition**: a named graph of stages. Two exist after this
  feature.
- **Run**: one execution of one workflow definition for one work unit.
- **Route**: the kind of writing assignment that the first stage selects.
- **Source**: the existing text that a transfer or a review takes as its input.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: On the transfer route, no sequence of permitted results reaches
  the writing stage before the skills stage and the source stage are recorded.
- **SC-002**: On every route, no sequence of permitted results completes a run
  without a recorded independent review that returned `aligned` after the last
  writing stage.
- **SC-003**: An agent starts a writing run with one command and one added
  argument.
- **SC-004**: The existing workflow's exercise keeps every assertion and passes
  after the change to the shared command.

## Assumptions

- An assignment uses the writing workflow when its deliverable is prose for a
  reader: a paper, a chapter, notes, a documentation page, a report, or a
  review of one of these. Code, tests, configuration, tooling and computation
  use the existing workflow. So does an edit of `AGENTS`, prompt, skill,
  directive or policy text: the global instruction file assigns it to the
  source route of the existing workflow. An assignment with a
  deliverable of each kind runs each part under its own workflow.
- A start command that names no workflow starts the existing workflow, so every
  documented invocation keeps its meaning.
- The writing workflow has no specification, plan or task stages. The source
  text and the assignment are the specification of a piece of writing.
- The skills own the rules. A stage instruction names a skill and the act that
  it requires; it does not restate the skill.
