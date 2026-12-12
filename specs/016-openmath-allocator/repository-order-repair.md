# Focused repair: repository-owned order and prerequisite admission

**Owning issue**: [dzackgarza/ai#79](https://github.com/dzackgarza/ai/issues/79), repository-order admission.  
**Native run**: `d6fef3f5`.  
**Starting specification revision**: 4b9bf5d0af3ca6d77222e02da764310af11bd40a.  
**Current source baseline**: 7c5012e424d315430b2a483d6741805d6934128a.

This contract supersedes FR-004's rule that every `Execution order` heading is `not_ready` and the corresponding `Fields with no mechanical source` rule. Every other allocator requirement, including holds, statements, refusal identity, bindings and current main's producer protections, remains in force. This is one repair contract, not a second feature or workflow.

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

## 3. Source-resolution contract

### ORDER-001 Initial ordered candidate

Discover the issue-linked feature at default-branch HEAD through the existing bare mirror and Authority line. A task-list heading does not itself decide readiness. An explicit repository-wide order supplies ordered bands, owning feature links and task-ID sequences, including each actual row position. Otherwise the feature's own dependency declarations supply its local partial order. `itree next` supplies intake, not competing priority, and never supplies a dirty checkout's contents.

### ORDER-002 Recursive prerequisites

Starting with the first unchecked candidate, recursively resolve its declared local and cross-feature prerequisites in written owner order. Read owning task blocks and their exact `Inputs:`, `After:` and repository-wide dependency relations, separately from downstream `Consumer:` references. A required acceptance prerequisite is also a prerequisite. Where the source demands a proper subset of a task, completion is the required set of generated layouts and accepted/malformed frames, not the umbrella checkbox.

The allocator must not select feature 005 T010 while feature 001 T035 or T086 is unresolved. T035 requires T017 and T023 at feature 001 and the axiom-clean acceptance prerequisite at feature 002 T129, which itself requires T130. Each resolved unit keeps its own feature, issue, checkbox or form identity, run, binding and admission result.

A missing task or form, cross-feature path, unknown repository, cyclic dependency or unreadable prerequisite is `not_ready` with its exact source locator. There is no fallback to numeric IDs, local position or local list order when a declared prerequisite cannot be interpreted. Unknown external evidence is not satisfied evidence.

### ORDER-003 Demand-specific forms

T015, T018 and T019 require applicable subsets of T021, not all ten forms and not an invented version subset. The leaf owner must supply a reviewed demand map containing:

| Mapping element | Required content |
| --- | --- |
| Consumer | Actual selected public interface or workload and its current tuple. |
| Required layout | Exact generated-input/result layout required by that interface, with its owning validator and domain. |
| Completion evidence | Accepted and malformed frames that exercise that exact layout at the current tuple, and the artifact that records their actual result. |
| Owning issue/task | Existing owner of the form and its remaining obligations; downstream consumers do not become prerequisites. |

T020 and T021 retain all remaining forms. `obj.sets.fin@1`, `obj.sets.integers@2`, T005 registration admission and upstream issue closure are not substitutes for this actual demand map. A version must not be made a prerequisite without its supporting consumer demand.

The current accepted leaf task declarations establish the local sequence after the existing hold: T001, T002, T003, T004, then T005 or T006 as their branches dictate. T005 planning acceptance does not mark T001–T004 complete. New prerequisite work still needs its own exact admission checks; acceptance of a later task does not authorize earlier work by feature membership alone.

### ORDER-004 Admission after resolution

Existing held and unheld rules run on the resolved feature. Retired, exhausted and current producer protections remain unchanged. No dependent task bypasses an unresolved prerequisite's hold, accepted plan check, single domain binding, statement prerequisite, owner pause or refusal record.

Completion is read at its specified granularity: task checkboxes for whole tasks and required typed form evidence for subsets. Upstream declarations are not acceptance of a stale generated interface. An incomplete required layout or frame blocks the dependent or resolves the producer at its owner, even when T021 stays unchecked with other applicable initial forms complete.

### ORDER-005 Checked decision procedure

The existing `Allocator.tla` owns the allocator decision mechanism. Extend it with feature-qualified tasks, explicit prerequisite edges and demand-specific completion evidence. It must check feature-level holds, recursive prerequisite-first and definition-first selection, cycle refusal, one action per repository per cycle and the existing statement/refusal properties. Non-witness configurations preserve their expected failures. Do not replace that checked model with a Markdown-only machine.

## 4. Mandatory owner-source prerequisite before implementation

No implementation may select a first-release subset until the demand map in ORDER-003 is available at the leaf-contracts owner and independently accepted at the current authoritative revision. Its review must cover the generated accepted/malformed frame evidence and the current generated-layout tuple, not only planning prose. Any task or run that holds the existing feature remains untouched while this source is prepared.

The machine-readable dependency relation belongs in a DOT source checked by Graphviz at its owning repository, not an inferred schedule in a report. The reviewed map retains existing plan IDs, accepted obligations and source locators. It is evidence for the existing allocation operation, not a second scheduler or completion tracker. A later change to form, tuple or completion evidence must receive the appropriate affected review before use.

If this owning source or its independent acceptance is unavailable, allocation implementation waits at that actual dependency. No inferred version subset, unaccepted mapping or fallback to the old heading refusal is a substitute.

## 5. Discriminating acceptance

Each test invokes the real `speckit-flow allocate` CLI against non-production repositories and captured `itree`/GitHub responses. Keep the existing two-hold regression unchanged. Add separately owned tests for each distinct behavior:

| Scenario | Required result |
| --- | --- |
| Feature 005 T010 with T035/T086 unresolved | Select feature 001 T035 before feature 005 T010; nested T129/T130 resolves before T035. T010 never bypasses the unresolved prerequisite. |
| Discriminating prerequisites checked | T010 is the candidate, then its ordinary plan/domain/statement/refusal checks determine its result. |
| Current leaf hold | e5bbd6a5 is returned without selecting another task. |
| Current leaf hold cleared | T001 precedes T005. Once T001–T004 are checked, T005 precedes T006 and its own admission checks still apply. |
| Applicable T015/T018/T019 layouts and frame evidence complete, with every other prerequisite satisfied but T021 unchecked | Select the corresponding next action without requiring all ten forms. |
| A required layout or accepted/malformed frame is missing or belongs to the wrong tuple | Return `not_ready` for the actual missing form or select its producer; never admit the dependent. |
| Initial subset admitted | All remaining T020/T021 forms and issue #14 stay open. |
| Missing, cyclic or unreadable order evidence | Refuse with the exact source locator; do not silently choose the adjacent feature. |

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
