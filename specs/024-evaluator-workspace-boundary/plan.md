# Plan: Evaluation-style workspace boundary for implementation agents

[spec.md](spec.md) states the requirements. The starting revision is `64ae8264b726162f74c338f126e1ab084cc9d0a4`.

## Decisions that the issue fixes

- The isolation is structural. Read-only access, hidden recipe names and prose restrictions are not the mechanism.
- The material of the evaluator is outside the implementation workspace. The evaluator receives the submitted candidate at the transition that #102 controls.
- The worker receives opaque feedback. The complete diagnostics stay with authorized roles.
- One repository history and one timing history exist. The feature specifies two views of them.

## Workspace and feedback decisions

The [T001 record](research.md#before-changing-t007) shows thirteen
commands reading evidence before the first edit, including the assertion
the author later changed. The [timing reader](research.md#what-the-timing-reader-reveals)
alone can identify a case. Following the [order on #119](https://github.com/dzackgarza/ai/issues/119#issuecomment-7778940935),
use a fresh copy of permitted source under host authorization. Keep one
complete history with the authorized reader under [000 FR-007 to FR-010](../000-feedback-loop/spec.md).
The source copy has neither history nor a route to that reader.

[SWE-bench](https://github.com/SWE-bench/SWE-bench/blob/02e7a74ffd0b707aab73d203fe87bdc7c76afc8e/swebench/harness/run_evaluation.py#L290-L374)
separates the submitted patch from execution of the evaluation script.
Retain that separation and also restrict what the author sees before
submission. In [the comparisons from #69](research.md#published-comparisons),
restoring tests still permitted reading them. EvilGenie distinguishes
changes to the runner from changes to the solution. Keep the runner
with the evaluator and bind its decision to the submitted bytes.
These comparisons supply reasons for the choice. Only T006 measures
the local effect.

Use the [assigned environment of #118](https://github.com/dzackgarza/ai/issues/118#issuecomment-7762329545)
and the [minimal tools and output contract of #151](spec.md#what-the-worker-can-read)
together. A sparse checkout leaves readable Git objects. A new directory
with an ordinary shell still leaves readable mounts and inherited tools.
Admit only the editor and three bound operations. Withhold both sides
of comparisons, including embedded values. Permit one attempt per
host-authorized source correction. Neither a repeated submission nor a
fresh session earns another attempt. After a lost session restore the
original binding and permitted work before resuming. An unrestricted
restart would let the author probe for hidden inputs. Route disputes
to the independent owner with the full record.

| Access | Enforcing owner and decision | Risk to check |
| --- | --- | --- |
| Files, links and mounts | For CAS repositories 050 T004 supplies role paths and sparse checkouts, and 050 T005 checks changes. Here T004 binds the host identity, copies only assigned source without history, rejects link escapes and omits shared mounts. | A constrained checkout as in [#118](https://github.com/dzackgarza/ai/issues/118) still needs protection from other readable files. |
| Git, remotes, logs and timing reader | T004 gives the evaluator the full checkout and the existing authorized reader of [#84](https://github.com/dzackgarza/ai/issues/84). It gives the implementer no Git objects, remotes, logs, timing files or access to that reader. | Filtering the latest tree leaves the same selectors in tracked history. Removing that history would lose evidence. |
| Tools, harnesses and inherited context | T004 enforces a fresh identity and session with only the source editor and native assignment, submission and defect reporting. The host denies shell execution, tool overrides and inherited credentials. | A minimal environment as in [#151](https://github.com/dzackgarza/ai/issues/151) with an unrestricted shell still allows a replacement runner. |
| Results and retries | T005 applies the fixed diagnostic rules of FR-006 at the host. Omit actual as well as expected comparison values. Keep full diagnostics with the evaluator. On each bound retry recheck authority, remove hidden frames and keep case IDs stable. Route defects to the independent owner. | An actual value can echo a hidden input. Repeated comparisons can disclose more of it. Suppressing all diagnostics would also hide errors in editable files. |

The evaluator uses a separate checkout as in an external benchmark
evaluation. The source editor has no route to that checkout. T003
verifies the unchanged public input and the denials at every access path.
T002 verifies the providers and timing contract against each choice,
records the evidence here and links the decisions and reasons on #119.
Any missing protection blocks approval.

## What the implementer receives

T002 verifies the [public contract](implementation.md) against these
decisions and publishes its independently approved revision on #119.
Use [the planner's version](https://github.com/dzackgarza/ai/blob/29f6b2570f2a91d9790620970c92e8f6d316de5e/specs/024-evaluator-workspace-boundary/implementation.md).
The T002 check from the pre-execution task list compares against that
published Git object. Only independent approval authorizes publication
to the worker. A changed proposal goes back to planning.
T003 checks both the approved revision and the exact input.

The host supplies only that contract from the approved T002 revision
alongside the editable source. It checks the revision and content on
entry, retry and handoff. A missing, altered or stale contract halts
entry. T003 checks both that this input is available unchanged and that
the workspace cannot reach the planning discussion, tests or evaluator
evidence. After publication, any change returns to the planner for approval
before the host supplies a new revision.

## Who can run the demonstration

[Role separation](https://github.com/dzackgarza/ai/issues/120) applies to
each assignment. The host binds identity and permissions before giving
access. It refuses an incompatible identity or session on entry, retry,
resume and handoff. A command, role string or environment override cannot
grant another role. Fail closed when the host cannot establish separation.

- The planner fixes the objective and acceptance. Only the independent test author in T003 writes the tests, fixtures and selection wiring in the author's own instance of the separate evaluator checkout. Neither may implement this assignment.
- T004 and T005 edit only the permitted implementation inputs in a separate workspace. They have no mount, inherited credential or tool path to the evaluator, plan, review prompt or publication authority. Their changes to workflow code cannot alter the host evaluating this candidate.
- The evaluator alone runs the frozen checks against the submitted bytes in a separate execution instance, including focused probes through `ai-test-focus`. T006 records observations from that checkout without modifying the cases.
- Review and re-review use fresh identities and contexts with workflow-owned inputs. The reviewer cannot edit the candidate or become its implementer. The publisher alone updates the authoritative result. Defects return to the independent owner with the original goal and valid evidence.

For 024 T003 the host gives the independent test author a separate
evaluator checkout by making a clean clone before the first case. The
author writes fixtures and checks there. This first clone provides
a working directory. It does not enforce the boundary. T004 enforces
separation for later assignments including 025 T003. Each role gets a
fresh instance. Only the evaluator has the instance that executes the
frozen checks. The author cannot see that instance or its credentials.

T004 consumes [050 T004 and T005](https://github.com/dzackgarza/ai/blob/c486382d0e96112f4f56bc78c1c663b7e94620c2/specs/050-role-workspaces-and-budgets/tasks.md#L135-L159)
on the host for the local CAS fixture and every CAS assignment. The
[025 T002 order check](../025-workflow-controlled-feedback/tasks.md)
requires both edges. T004 uses the role checkout to select the allowed
core paths and the staged role check to reject a forbidden change.
The role checkout, all Git objects and the entire `.suite/` tree,
including expected results, stay on the host. The worker
gets a fresh history-free copy for **every** input, CAS and AI alike.
For AI the host reads the assignment directly because 050 defines no
AI role. [Sparse checkout alone](https://github.com/dzackgarza/ai/blob/c486382d0e96112f4f56bc78c1c663b7e94620c2/specs/050-role-workspaces-and-budgets/spec.md#L171-L173)
cannot establish these access restrictions. T002 checks the enforcing
authority for every probe against these providers before T003.

## Test boundary

The independent test author fixes the demonstration of T003 outside the implementation workspace. It has one evaluation-style task with a hidden fixed evaluator, one access probe for each path of FR-003, a wrong implementation, a legitimate correction and tampering attempts. T004 and T005 pass the unchanged demonstration. T006 runs it through the native workflow.

T003 adds private `_accept-024` in the existing justfile. The native
commit runs each console block below through the staged task acceptance.
The evaluator selects one exact probe per `ai-test-focus` invocation.
For T003 run the frozen probes on the parent and require the specified
disclosure assertion from each. A missing assertion, unavailable runner,
timeout, empty selection or collection error cannot establish the failure.
For T004 require the same probes to pass on AI and on the local CAS
fixture, including Git object denial. Require the actual 050 role
checkout and positive and negative staged checks on the host. Supply
`--repository cas-dsl`, a task marked `Role: core` at the parent and
a staged task checkbox. Check that the worker cannot read even the
selected suite inputs in the host checkout. No CAS
product task is prepared or checked by this fixture.
For T005 retain these checks and require the candidate and diagnostic
cases on each attempt. T006 repeats the full demonstration and records
the live evidence. The private check preserves native failures and
diagnostics on the host. No worker can select or rerun it.

## Order

Each pair of units has two hours and a separate publication. The six
units retain their original checks and budgets. The [task list](tasks.md)
names the prerequisites for each unit.

1. At v1.0a, T001 records the original observations and T002 verifies
   and publishes the [public contract](implementation.md). The independent
   author of [025 T002](../025-workflow-controlled-feedback/plan.md#milestone-and-order)
   compares that revision with the completed 025 T001 baseline before
   connecting the private checks.
2. At v1.0b, T003 fixes the failing demonstration against that verified
   contract. T004 publishes the workspace controls. In 025, T003 needs
   the independent author's separate evaluator checkout, T004 the identity and session check,
   T005 the tool restrictions on entry and resume, and T006 the checkout
   in which to verify the indexed candidate.
3. At v1.0c, T005 consumes the candidate published by 025 T006 at v1.1a.
   T006 repeats the unchanged demonstration and compares the results
   with the baseline. The publication supplies the permitted verdict
   for 025 T007. Holding T004 for this verdict would prevent the
   evaluator from receiving the candidate it must check.


### First use in cas-dsl

The first core task is [T197](https://github.com/dzackgarza/cas-dsl/blob/618af73de11c818457d2d49fb503768ff6b8e537/specs/001-categorical-research-language/records/v1.2.md#L506-L603).
It needs T006 before its first check. T160 already depends on T197
through T206. The [receiving amendment](https://github.com/dzackgarza/cas-dsl/issues/2#issuecomment-8149422921)
belongs in the cas-dsl task record and its projection. The live issue
dependencies on #119 and #102 withhold the entire consumer assignment,
including T194, until both features meet their own acceptance.
