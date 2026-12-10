# Tasks: pre-filter evaluation

Research route. One commit per task, in `ai-review-ci` beside the skill unless stated.

- [ ] **T001** Write the three development cases from the recovered owner statement, search the remaining slices for independent cases (FR-002, FR-003), and write the case files, the excluded list, the search record and the coverage table (FR-004). Acceptance: each case has an owner-statement locator; each coverage line names its cases or "no grounded case".
- [ ] **T002** (after T001) Post the comment on #14 with the candidates for the uncovered lines. Acceptance: the comment exists; answered findings become cases.
- [ ] **T003** (after #39 T003 lands) Take the pin and build both arms (FR-001). Acceptance: the recorded difference is the section only.
- [ ] **T004** (after T001, T003) Write the run script and the scorer, run each case three times in each arm, and check each transcript for validity (FR-005, FR-006). Acceptance: each case has three valid records in each arm; the scorer gives the same scores on a second run.
- [ ] **T005** (after T004) Write the report and post the summary on #14 (FR-007, FR-009). A justified card change follows FR-008 as a further arm. Acceptance: the report states the conclusion and each uncovered line.
