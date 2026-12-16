# Specification Quality Checklist: Systemic issue investigation and native issue admission

**Purpose**: Validate specification completeness and quality before proceeding to planning
**Created**: 2026-12-15
**Feature**: [spec.md](../spec.md)

## Content Quality

- [x] No implementation details beyond the command, file, API, graph, permission, and native-delivery contracts that the request names
- [x] Focused on user value and business needs
- [x] Written for the Coordinator, Orchestrator, Workers, independent reviewers, and native implementation owners that use these contracts
- [x] All mandatory sections completed

## Requirement Completeness

- [x] No [NEEDS CLARIFICATION] markers remain
- [x] Requirements are testable and unambiguous
- [x] Success criteria are measurable
- [x] Success criteria are technology-agnostic except for observable native command, file, API, and Git outcomes explicitly required by the request
- [x] All acceptance scenarios are defined
- [x] Edge cases are identified
- [x] Scope is clearly bounded
- [x] Dependencies and assumptions identified
- [x] FR-033 and SC-009 specify linked `supersedes`-history composition and complete final-HEAD content/mode readback, followed in the same invocation by scoped registration and return before full bootstrap (`spec.md:345-349,379-381`); the approved T009 acceptance covers accepted-new first-install parent creation through `read_target()` with noncreating planning/stability checks and no manual precreation (`tasks.md:99-100`; `plan.md:367,370,375`; `plan-review-2.md:53-63,77-91`)

## Feature Readiness

- [x] All functional requirements have clear acceptance criteria
- [x] User scenarios cover primary flows
- [x] Feature meets measurable outcomes defined in Success Criteria
- [x] No implementation details leak into specification beyond the named contracts

## Autonomous Clarify Taxonomy

- [x] Core user goals, explicit scope, success criteria, and role differentiation are resolved
- [x] Entities, attributes, relationships, identity, uniqueness, and native lifecycle are resolved, including commission planning/implementation routes, typed causal-predicate results, independent causal verdicts, and finite orientation/initial operation contracts
- [x] Critical journeys, empty states, active states, and error states are resolved, including no-plan reviewed delivery, direct delegation bypass, falsely labelled contradicted causation, compliant orientation, and continued-activity plus silent idle no-advance recovery
- [x] Accessibility/localization is named out of scope for source-grounded CLI-only interfaces; plain diagnostic content is specified
- [x] Existing native/API/service observability and failure evidence are specified without a second telemetry store, including independent verdicts and complete unfiltered advance/hook results
- [x] Authorization, privacy, direct permission denial, pre-mutation holder guards, the typed causal predicate, independent assessment whenever it cannot settle a case, holderless inspection, unknown ownership, and credential protection are resolved
- [x] Applicable owner/repository/review compliance constraints are resolved; no new regulatory domain is invented
- [x] External services, native versions, failure responses, and the credential dependency are resolved without invented timeouts or retries
- [x] Existing JSON/YAML/native receipt formats and Git/native protocol assumptions are resolved without a compatibility shim, including actual planning routes and tested-SHA receipts
- [x] Negative scenarios, concurrency, direct bypass state preservation, counterevidence, falsely decisive-labelled contradictions, initial no-advance activity and silence, compliant orientation, unknown ownership, exclusive writers, and conflicting evidence are resolved
- [x] Technical constraints, defaults, tradeoffs, independent planning review, finite orientation/initial bounds, and rejected alternatives are resolved
- [x] Canonical terminology and unsuccessful terminal labels are consistent; machine-decidable admission is a typed predicate result rather than an author label, recovery signals are not post-exhaustion prerequisites, and empty inventory has no successful `empty` route
- [x] Acceptance criteria and observable definition-of-done indicators are complete for D-02–D-06 and S-01–S-07
- [x] No placeholders, TODOs, vague qualities, or unresolved decisions remain

## Holding Finding Closure

- [x] D-02: FR-007–FR-014 and SC-002 specify one working timer/selector/planning-review/delegation/native-main route from no local plan through tested-SHA inclusion and original-operation verification, with no Core2 or non-draft-PR prerequisite
- [x] D-03: FR-001–FR-007 and SC-001 require supported causal isolation, the exact typed F1 or F2 predicates or fresh independent assessment whenever neither can settle a case, and matching owner commission before holder delegation and every later implementation boundary, including `research-task:scout` as the first delegated authoring gate producing the run-local `scout.md` record consumed by later steps, with decompose, review, research-plan, and hourly outside the FR-006 guard, while preserving diagnosis-only outcomes, historical runs, independent reviewers, and post-repair verification order
- [x] D-04: FR-020–FR-025 and SC-004 define required repository orientation, the finite initial implementation contract and other work-type/declared-operation bounds, continued-activity and silent idle exhaustion, activity non-immunity, in-bound preservation, unknown-owner preservation, live-turn-only interruption, and guarded same-occurrence recovery without an additional stalled/handover prerequisite
- [x] D-05: FR-011–FR-012, FR-026–FR-027, and SC-003/SC-008 distinguish actionable filtered work, genuine empty inventory, owner pauses, and valid active work without renaming `none_due`; empty inventory admits no cycle/session/run and returns no successful `empty`
- [x] D-06: FR-015–FR-019 and SC-005/SC-006 stop, drain or transfer, and archive both named unattended roots before timer enablement without discarding attended, unrelated, or active work
- [x] S-01: FR-002, FR-007, FR-009, Story 2, and SC-002 make investigation conditional on no valid commission, return the actual native planning/implementation route after commission, require independent planning review before implementation delegation, and prove the tested SHA on `origin/main` before original-operation verification
- [x] S-02: FR-006, Story 1, and SC-001 guard holder-bearing start/next before holder/handed mutation or assignment output and failed-implementation resume before interruption recording, execution, or result output; they preserve holderless inspection and test the direct frozen-run bypass with exact investigation command and unchanged native state
- [x] S-03: FR-001–FR-003, Story 1, and SC-001/SC-010 preserve the valid typed F1 or F2 short paths, require fresh pre-commission independent assessment for every predicate-unsettled inference, reject contradicted populated conclusions/symptom owners, and leave post-repair verification later
- [x] S-04: FR-021–FR-023, Story 4, and SC-004 define finite orientation followed by the inspect/write/advance/retain contract before implementation delegation, reclaim an initial no-first-advance turn despite messages/job flags without repeated-handover/stalled evidence, bound hook recovery, retain native two-approach decomposition, and preserve valid in-bound work
- [x] S-05: FR-001–FR-003, Story 1, and SC-001 define `D(E, C, K, O)` over typed raw incident/tool evidence, effective configuration, canonical machine-readable premise/conclusion, and proposed owner; exclude author `decisive` labels and confidence text; pass only the exact F1 conclusion `permission_admitted_action("orchestrator", "question")` and `opencode/agents/orchestrator.md` owner, or the exact F2 conclusion `permission_admitted_action("orchestrator", "edit")` and the same owner; require independent assessment whenever neither predicate can settle a case; and reject the falsely labelled contradiction before commission or delegation while retaining F1 original-consumer verification
- [x] S-06: FR-021–FR-022, Story 4, and SC-004 begin the finite contract with AGENTS global's required layout inspection, full named governing reads when present, Markdown scanning including hidden/deeper paths, unfamiliar-file opening, and relevant-document reads, with extent set by repository contents; protect the compliant orientation-to-write/advance positive control and classify only genuinely unrelated or repeated later activity as adversarial
- [x] S-07: FR-021–FR-025, Story 4, and SC-004 treat ended/idle after orientation, inspection, and one write with unattempted advance, no result/blocker, and no valid in-bound operation as exhaustion even with total silence; remove only owned unfinished automations, interrupt only with live-turn evidence and never for an ended turn, preserve source/native records, recover the same occurrence through guarded next/resume, and preserve unknown-owner and valid in-bound controls

## Original Commission and Later Owner Direction

- [x] Native `systemic-investigation.yml` and its root-cause/owner/verification obligations are specified
- [x] Effective non-blocking Orchestrator permissions and strict Coordinator/Orchestrator/Worker responsibilities are specified
- [x] Fresh stateless non-OpenMath cycles and the native runaway-worker reaper are specified
- [x] Fail-fast native-main start/bind preflight and delivery-linked reclamation are specified
- [x] The concrete Worker write/advance/feedback loop keeps environment recovery with the Orchestrator
- [x] Every admitted cycle requires concrete intake/work/recovery/prerequisite/dependency remediation rather than dispatch-nothing success
- [x] Durable credential sourcing remains solely with native run `3ca1955b`, with one `~/.envrc` key and no premature production claim
- [x] The 80% worker burden is removed through concrete operation fit/failure evidence, continued independent work, and retained existing disk-maintenance ownership
- [x] F1–F5 and credential before/after evaluation is required through actual consumers, with measured outcomes separated from hypotheses
- [x] Broader ai#141 historical, reusable-deduction, replay, comparative-effectiveness, and duplicate-removal obligations remain open and are not falsely marked complete

## Notes

- The request names native commands, APIs, service units, permissions, graph steps, and Git destinations. Their exact forms are the required contract, not incidental implementation choices.
- All 52 validation boxes passed after the autonomous full-taxonomy repair review and contradiction checks over only the affected behaviors. No interactive clarification markers exist.
- Investigation precedes repair. Causal admission uses the exact typed F1 or F2 predicates without author labels or confidence text, or fresh independent assessment whenever neither predicate can settle the inference. A falsely `decisive`-labelled contradiction cannot commission or delegate. Repair verification follows repair and is not a pre-commission condition.
- The initial implementation contract protects required repository-content-dependent orientation and the compliant orientation-to-write/advance control. Continued genuinely unrelated or repeated activity and silent ended/idle no-advance turns both exhaust it; only owned unfinished automations are deleted, only live turns are interrupted, and guarded recovery resumes the same occurrence with source and native records intact.
- `command: null` alone never means empty inventory. The selector's skip reasons and current native recovery evidence determine whether a wake earns a session. Genuinely empty inventory admits no cycle/session/run and returns no successful `empty`.
- A valid commission authorizes repair without declaring the original broader issue complete. Only its complete original acceptance can close ai#141.
