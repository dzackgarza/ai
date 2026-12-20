# Focused repair: repository-owned order and prerequisite admission

**Owning issue**: [dzackgarza/ai#79](https://github.com/dzackgarza/ai/issues/79), repository-order admission.  
**Native run**: `d6fef3f5`.  
**Starting specification revision**: 4b9bf5d0af3ca6d77222e02da764310af11bd40a.  
**Current source baseline**: 7c5012e424d315430b2a483d6741805d6934128a.

This contract supersedes FR-004's rule that every `Execution order` heading is `not_ready` and the corresponding `Fields with no mechanical source` rule. FR-003 and FR-004 of [spec.md](spec.md) (ai#165) now state the order sources: a linked repository-wide order, the ready set of an itree v1 task document, list order. Where ORDER-001, section 4 or section 5 name another selection for leaf-contracts (T001 after the hold, the demand map before implementation), spec.md governs; ORDER-002 onward remain the open obligations of this contract. Every other allocator requirement, including holds, statements, refusal identity, bindings and current main's producer protections, remains in force. This is one repair contract, not a second feature or workflow.

## 1. Defect and unchanged reproduction

`feature_action` stopped on a heading before reading existing runs. That behavior discards M11's repository-wide order and feature-local prerequisite declarations.

The existing red regression is unchanged and is a required consumer of the repair:

```sh
REPO="$PWD" just test-openmath-allocate AllocateTest.test_owning_order_sources_select_the_existing_feature_holds
```

Its captured results remain authoritative:

| Repository | Required outcome |
| --- | --- |
| lean-categories | `not_ready` for feature 001 T364 under the M11-selected issue #248, naming stalled run b5b62390. Feature 005 T006 is not selected instead. |
| lean-cas-dsl-leaf-contracts | `not_ready` for feature 001, naming the existing stalled planner hold e5bbd6a5. No T005 start is inferred from its planning acceptance. |

No production allocation or holder form runs as part of this repair.

## 2. Reviewed design evidence

Three completed independent product-design reviews stand on record. The earlier incomplete fragments are not completed reviews and do not consume the limit.

| Review | Verdict | Evidence used by this contract |
| --- | --- | --- |
| design-review-1.md | redesign | PD-01 and PD-02 require more than immediate hold reporting. |
| design-review-2.md | redesign | PD-01 is closed by recursive owner-level prerequisite resolution; PD-02 needs demand-specific form completion rather than the T021 checkbox. |
| design-review-3.md | redesign, native `not_converged` | PD-01 remains closed. PD-02 must use actual selected-consumer layouts and required frame evidence; T005 registration admission and a fixed `obj.sets.fin@1`/`obj.sets.integers@2` subset are not evidence of T021 demands or completion. |

`review-not-converged.md` assigns PD-02 to the leaf-contracts owner. It is not an accepted design. No fourth design review is allowed. Specification and contribution reviews remain mandatory at their own boundaries.

The first independent specification review, `spec-review-1.md`, returned `repair` with SR-01 through SR-05 holding. It requires actual consumer-target selection, independently authorized executable producer units, separation of planning review from later completion evidence, prerequisite-ordered handoffs and fully authorized positive allocation results.

The second independent specification review, `spec-review-2.md`, returned `repair` with three holding findings. It requires producer identities and granularity to come from actual accepted owner planning, exact positive admission of a dependent after its required forms complete, and preservation of ordinary feature-local list order.

## 3. Source-resolution contract

### ORDER-001 Initial ordered candidate

Discover the issue-linked feature at default-branch HEAD through the existing bare mirror and Authority line. A task-list heading does not itself decide readiness. An explicit repository-wide order supplies ordered bands, owning feature links and task-ID sequences, including each actual row position. An explicit consumer-specific order in the accepted owner design supplies the local partial order and actual selected target. For leaf, that is the sequence in `plan.md:145-153`: recovery/protocol tasks precede T014 interfaces, T015/T016/T018 initial usable work, and the tested T019 release; remaining T021, T017 and T020 follow. With neither declaration, retain the existing first-unchecked feature-local checklist order and its list-derived prerequisites. Do not replace ordinary list-ordered features with a consumer-target fallback. `itree next` supplies intake, not competing priority, and never supplies a dirty checkout's contents.

### ORDER-002 Recursive prerequisites

For the M11 repository-wide source, start with the first unchecked candidate in the written row and task-ID order. For the leaf partial order, start with the actual selected consumer from the accepted merge-and-release sequence. For every other feature-local list source, retain the existing first-unchecked candidate. T021 before T015 in the checklist is not permission to delay the first finite workload behind all ten forms. There is no artificial dependency between T005 and T006. Recursively resolve the selected target's declared local and cross-feature prerequisites in written owner order. Read owning task blocks and their exact `Inputs:`, `After:` and repository-wide dependency relations, separately from downstream `Consumer:` references. A required acceptance prerequisite is also a prerequisite. Where the source demands a proper subset of a task, completion is the required set of generated layouts and accepted/malformed frames, not the umbrella checkbox.

The allocator must not select feature 005 T010 while feature 001 T035 or T086 is unresolved. T035 requires T017 and T023 at feature 001 and the axiom-clean acceptance prerequisite at feature 002 T129, which itself requires T130. Each resolved unit keeps its own feature, issue, checkbox or form identity, run, binding and admission result.

A missing task or form, cross-feature path, unknown repository, cyclic dependency or unreadable prerequisite is `not_ready` with its exact source locator. There is no fallback to numeric IDs, local position or local list order when a declared prerequisite cannot be interpreted. Unknown external evidence is not satisfied evidence.

### ORDER-003 Demand-specific forms and executable producers

The demand map must associate each applicable initial form with an independently accepted native producer assignment from the reviewed leaf-owner design. That design supplies the assignment's actual task IDs and granularity. A selected form can then trigger its assigned producer without lowering T021 or issue #14 to readiness by declaration. The map does not manufacture a predetermined task split or weaken the complete ten-form acceptance.

T015, T018 and T019 require applicable subsets of T021, not all ten forms and not an invented version subset. The reviewed map binds required FR-025 forms to those independently accepted executable assignments, each with the generated-layout and accepted/malformed-frame obligations established by its owner at the actual tuple. Selecting a required producer does not pretend that every remaining form of T021 is complete. The leaf owner must supply a reviewed demand map containing:

| Mapping element | Required content |
| --- | --- |
| Consumer target and priority | Actual selected consumer from the merge-and-release sequence, not a blanket first-unchecked sweep. Initial finite T014/T015/T016/T018/T019 targets do not unconditionally depend on unrelated T021 forms. |
| Required layout | Exact generated-input/result layout required by that interface, with its owning validator and domain. |
| Completion evidence | Accepted and malformed frames that exercise that exact layout at the current tuple, and the artifact that records their actual result. |
| Owning issue/task | Existing owner of the form and its remaining obligations; downstream consumers do not become prerequisites. |
| Executable producer | The actual independently accepted native producer assignment for this form, with its owner-chosen task IDs and granularity, validators and concrete input/result layout. FR-005/006 selects that whole assignment; it does not replace it with a T021 substitute. T021 and issue #14 retain the entire ten-form acceptance. |

T020 and T021 retain all remaining forms. `obj.sets.fin@1`, `obj.sets.integers@2`, T005 registration admission and upstream issue closure are not substitutes for this actual demand map. A version must not be made a prerequisite without its supporting consumer demand.

The current accepted leaf task declarations establish the local sequence after the existing hold: T001, T002, T003, T004, then T005 or T006 as their branches dictate. T005 planning acceptance does not mark T001–T004 complete. New prerequisite work still needs its own exact admission checks; acceptance of a later task does not authorize earlier work by feature membership alone.

### ORDER-004 Admission and handoff after resolution

Existing held rules run on the resolved feature. Unheld handoffs use that same resolved repository order and prerequisites, not the feature-local checklist index or numerical task ID: M11's T364 precedes T349, and the discriminating handoff returns T364 rather than T349 ahead of its prerequisite. Retired, exhausted and current producer protections remain unchanged. No dependent task or handoff bypasses an unresolved prerequisite's hold, accepted plan check, single domain binding, statement prerequisite, owner pause or refusal record.

A recursively selected task whose owning feature lacks an Authority line is `not_ready` for that exact reason. The lack of feature 002's published Authority line is not silently converted into permission to execute feature 002 units or into an assertion that no valid prerequisite exists.

Completion is read at its specified granularity: task checkboxes for whole tasks and required typed form evidence for subsets. Upstream declarations are not acceptance of a stale generated interface. An incomplete required layout or frame blocks the dependent or resolves the producer at its owner, even when T021 stays unchecked with other applicable initial forms complete.

### ORDER-005 Checked decision procedure

The existing `Allocator.tla` owns the allocator decision mechanism. Extend it with feature-qualified tasks, explicit prerequisite edges, demand-specific producer ownership and consumer-priority data. It checks recursive prerequisite-first and definition-first selection, cycle refusal, required handoff ordering, missing Authority and one action per repository per cycle. It retains ordinary feature-local list-order selection where that remains the owning source and admits a dependent only after its required forms and other prerequisites hold. Existing statement, producer and refusal properties remain guarded. Non-witness configurations preserve their expected failures. Do not replace that checked model with a Markdown-only machine.

## 4. Mandatory owner-source prerequisite before implementation

No implementation may select a first-release subset until the demand map and its independent producer units in ORDER-003 are independently accepted at the current authoritative revision. That review covers mapping, executable ownership, validators and the required accepted/malformed-frame contract; it does not require prior execution of those producers. Existing feature holds remain untouched while planning artifacts are prepared. After implementation, subsequent dependent allocation reads the actual generated layout and accepted/malformed frame results at the current tuple rather than demanding completion before the allocator exists.

The machine-readable dependency relation belongs in a DOT source checked by Graphviz at its owning repository, not an inferred schedule in a report. The reviewed map retains existing plan IDs, accepted obligations and source locators. It is evidence for the existing allocation operation, not a second scheduler or completion tracker. A later change to form, tuple or completion evidence must receive the appropriate affected review before use.

If this owning source or its independent acceptance is unavailable, allocation implementation waits at that actual dependency. No inferred version subset, unaccepted mapping or fallback to the old heading refusal is a substitute.

## 5. Discriminating acceptance

Each test invokes the real `speckit-flow allocate` CLI against non-production repositories and captured `itree`/GitHub responses. Keep the existing two-hold regression unchanged. Add separately owned tests for each distinct behavior:

| Scenario | Required result |
| --- | --- |
| Feature 005 T010 with T035/T086 unresolved | Select feature 001 T035 before feature 005 T010; nested T129/T130 resolves before T035. T010 never bypasses the unresolved prerequisite. |
| Discriminating prerequisites checked | T010 is the candidate, then its ordinary plan/domain/statement/refusal checks determine its result. |
| Current leaf hold | e5bbd6a5 is returned without selecting another task. |
| Ordinary feature-local list order | Preserve the existing selection and admission path for a feature with no repository-wide or explicit consumer-specific order. The accepted Sage fixture selects its expected first unchecked task with its real action and binding, not a consumer-target fallback. |
| Current leaf hold cleared | T001 is selected when unblocked. Once T001–T004 are checked, the actual consumer target chooses T005 or T006 with no invented dependency between them. Each still has its own exact admission checks. |
| Unheld handoff | Return the T364 run before T349 under M11 even though T349 precedes T364 in feature 001's file. Existing genuine holds and exact accepted-revision checks do not weaken. |
| Independently authorized positive allocation | Assert `ready` with the exact owning feature, issue, producer task or run, action kind, checkout and applicable domain/plan binding. Include a producer of a required initial form. Independently accepted owner sources authorize the fixtures; feature 002 cannot supply that missing authority. |
| Applicable T015/T018/T019 layouts and accepted/malformed frame evidence are complete, with every other prerequisite satisfied but T021 unchecked | Assert `ready` for the actual dependent with its exact native feature, issue, task, action, checkout and applicable binding. Do not select a producer of an already complete form. The independent T021 acceptance remains open. |
| A required layout or accepted/malformed frame is missing, or belongs to the wrong tuple | With an independently accepted producer and all of its own guards satisfied, select that actual producer through its normal `start` or `hand` action. When its mapping, authority or another required guard is missing, return that exact `not_ready` for the producer instead. Never admit the dependent. |
| Initial subset admitted | All remaining T020/T021 forms and issue #14 stay open. |
| Missing, cyclic or unreadable order evidence | Refuse with the exact source locator; do not silently choose the adjacent feature. |

Fully authorized positive fixtures assert `ready` with the exact owning feature, issue, task or run, action kind, checkout and plan/domain binding, rather than merely naming a candidate. They include the selected dependent after all of its required forms are complete, the actual independently accepted producer of a required incomplete form, and a `hand` that returns T364 instead of T349 ahead of its prerequisite. Separate cases report concrete `not_ready` for missing Authority at feature 002 and for unmet layout/frame evidence.

Keep tests representative of real consumers and owners. No mock production responses, invented authority, arbitrary version numbers or assertions that a T005 registration is a T021 layout. Use real task checkboxes, captured native runs and actual typed-layout records supplied by the accepted owner artifact.

## 6. Focused verification and machine checks

During editing, use one exact case through `test-openmath-allocate`, within the 60-second process bound, with complete logs including command, selector, exit status and elapsed time. Existing original red evidence remains valid at its unfixed revision. Rerun the unchanged regression once green after the root repair.

After source/model changes, run `just check-allocator-model` once at the native commit milestone. Every other required acceptance remains at its planned boundary; no broader test campaign is manufactured during editing.

## 7. Attribution and native index discipline

Current unrelated staged residue includes allocator tests/specifications, mathematics-writing policies and OpenMath workflows. It is foreign work and is not a base or a commit candidate for this run.

Before each bug-route native Git checkpoint:

1. Record `HEAD` and the foreign staged raw entries.
2. Create a temporary `GIT_INDEX_FILE` from that exact HEAD.
3. Add only this run's attributable paths. Separately owned discriminating test paths do not absorb the foreign test edit.
4. Write `commit-paths.txt`, naming exactly those paths, and the ordinary rationale in `commit-message.txt`.
5. Invoke the existing native stage with that index environment. Do not use raw Git commits, amend, reset, stash or restage the foreign index.
6. Verify that every original raw entry is unchanged and that only the declared paths entered the checkpoint.

If native merging cannot preserve an unrelated staged path, stop at the actual failed native step. Do not bypass hooks or force publication. The production orchestrator, its timer and all individual OpenMath workers remain undisturbed.
