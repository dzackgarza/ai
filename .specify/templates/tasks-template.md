---

description: "Task list template for feature implementation"
---

# Tasks: [FEATURE NAME]

**Input**: Design documents from `/specs/[###-feature-name]/`

**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/

**Tests**: The examples below include test tasks. Tests are OPTIONAL - only include them if explicitly requested in the feature specification.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- **Single project**: `src/`, `tests/` at repository root
- **Web app**: `backend/src/`, `frontend/src/`
- **Mobile**: `api/src/`, `ios/src/` or `android/src/`
- Paths shown below assume single project - adjust based on plan.md structure

<!--
  ============================================================================
  IMPORTANT: The tasks below are SAMPLE TASKS for illustration purposes only.

  The /speckit.tasks command MUST replace these with actual tasks based on:
  - User stories from spec.md (with their priorities P1, P2, P3...)
  - Feature requirements from plan.md
  - Entities from data-model.md
  - Endpoints from contracts/

  Tasks MUST be organized by user story so each story can be:
  - Implemented independently
  - Tested independently
  - Delivered as an MVP increment

  DO NOT keep these sample tasks in the generated tasks.md file.
  ============================================================================
-->

## Phase 1: Setup for the first story

**Before coding** verify the plan identifies actual source types, module
responsibilities and owners. Settle missing decisions in the plan.

- [ ] T001 Connect the minimum project structure to the existing tools needed for [story]

---

## Phase 2: Shared prerequisites

Include only what the first usable journey requires. Reuse existing facilities.

- [ ] T002 Establish [module boundary] for [real source] using the approved type model
- [ ] T003 Connect [source] to the screen and navigation skeleton for [story] if the work includes a UI

**Checkpoint**: The first story can use current data. Build the normal path
next and fix any observed blockers as part of that slice.

---

## Phase 3: User Story 1 - [Title] (Priority: P1) 🎯 MVP

**Goal**: [Brief description of what this story delivers]

**Independent Test**: [How to verify this story works on its own]

### Tests for User Story 1 (OPTIONAL - only if tests requested) ⚠️

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T004 [P] [US1] Contract test for [endpoint] in tests/contract/test_[name].py
- [ ] T005 [P] [US1] Integration test for [user journey] in tests/integration/test_[name].py

### Implementation for User Story 1

- [ ] T006 [P] [US1] Create [Entity1] model in src/models/[entity1].py
- [ ] T007 [P] [US1] Create [Entity2] model in src/models/[entity2].py
- [ ] T008 [US1] Implement [Service] in src/services/[service].py (depends on T006, T007)
- [ ] T009 [US1] Implement [endpoint/feature] in src/[location]/[file].py
- [ ] T010 [US1] Resolve [observed blocker] on [current input]
- [ ] T011 [US1] Verify [outcome] through [normal path] with current data

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - [Title] (Priority: P2)

**Goal**: [Brief description of what this story delivers]

**Independent Test**: [How to verify this story works on its own]

### Tests for User Story 2 (OPTIONAL - only if tests requested) ⚠️

- [ ] T012 [P] [US2] Contract test for [endpoint] in tests/contract/test_[name].py
- [ ] T013 [P] [US2] Integration test for [user journey] in tests/integration/test_[name].py

### Implementation for User Story 2

- [ ] T014 [P] [US2] Create [Entity] model in src/models/[entity].py
- [ ] T015 [US2] Implement [Service] in src/services/[service].py
- [ ] T016 [US2] Implement [endpoint/feature] in src/[location]/[file].py
- [ ] T017 [US2] Integrate with User Story 1 components (if needed)

**Checkpoint**: At this point, User Stories 1 AND 2 should both work independently

---

## Phase 5: User Story 3 - [Title] (Priority: P3)

**Goal**: [Brief description of what this story delivers]

**Independent Test**: [How to verify this story works on its own]

### Tests for User Story 3 (OPTIONAL - only if tests requested) ⚠️

- [ ] T018 [P] [US3] Contract test for [endpoint] in tests/contract/test_[name].py
- [ ] T019 [P] [US3] Integration test for [user journey] in tests/integration/test_[name].py

### Implementation for User Story 3

- [ ] T020 [P] [US3] Create [Entity] model in src/models/[entity].py
- [ ] T021 [US3] Implement [Service] in src/services/[service].py
- [ ] T022 [US3] Implement [endpoint/feature] in src/[location]/[file].py

**Checkpoint**: All user stories should now be independently functional

---

[Add more user story phases as needed, following the same pattern]

---

## Phase N: Remaining work

- [ ] TXXX [Justified tuning or rare case, with evidence and source for any target]
- [ ] TXXX Run quickstart.md validation

Omit unused paths without a demonstrated impact or mandate. Remove any
unsupported default, threshold or test inherited from a template.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)** follows the approved source model and ownership decisions
- **Shared prerequisites (Phase 2)** supply only the capabilities needed by the first journey
- **User Stories (Phase 3+)** follow real dependencies and priority
  - User stories can then proceed in parallel (if staffed)
  - Or sequentially in priority order (P1 → P2 → P3)
- **Remaining work (Final Phase)**: Depends on all desired user stories being complete

### User Story Dependencies

- **User Story 1 (P1)**: Can start after shared prerequisites (Phase 2) - No dependencies on other stories
- **User Story 2 (P2)**: Can start after shared prerequisites (Phase 2) - May integrate with US1 but should be independently testable
- **User Story 3 (P3)**: Can start after shared prerequisites (Phase 2) - May integrate with US1/US2 but should be independently testable

### Within Each User Story

- Tests (if included) MUST be written and FAIL before implementation
- Models before services
- Services before endpoints
- Core implementation before integration
- Story complete before moving to next priority

### Parallel Opportunities

- All Setup tasks marked [P] can run in parallel
- All shared prerequisite tasks marked [P] can run in parallel (within Phase 2)
- After shared prerequisites land, parallelize only stories with no remaining dependencies
- All tests for a user story marked [P] can run in parallel
- Models within a story marked [P] can run in parallel
- Different user stories can be worked on in parallel by different team members

---

## Parallel Example: User Story 1

```bash
# Launch all tests for User Story 1 together (if tests requested):
Task: "Contract test for [endpoint] in tests/contract/test_[name].py"
Task: "Integration test for [user journey] in tests/integration/test_[name].py"

# Launch all models for User Story 1 together:
Task: "Create [Entity1] model in src/models/[entity1].py"
Task: "Create [Entity2] model in src/models/[entity2].py"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete the shared prerequisites for the first story
3. Complete Phase 3: User Story 1
4. **STOP and VALIDATE**: Test User Story 1 independently
5. Deploy/demo if ready

### Incremental Delivery

1. Connect the first story to real inputs
2. Add User Story 1 → Test independently → Deploy/Demo (MVP!)
3. Add User Story 2 → Test independently → Deploy/Demo
4. Add User Story 3 → Test independently → Deploy/Demo
5. Each story adds value without breaking previous stories

### Parallel Team Strategy

With multiple developers:

1. Establish the minimal architecture and interface together
2. Split independent stories after shared prerequisites land.
   - Developer A: User Story 1
   - Developer B: User Story 2
   - Developer C: User Story 3
3. Stories complete and integrate independently

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit after each task or logical group
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
