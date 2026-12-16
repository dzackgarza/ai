# Focused repair: non-held allocation refusal remediation

**Owning issues**: [dzackgarza/ai#79](https://github.com/dzackgarza/ai/issues/79) and [dzackgarza/ai#108](https://github.com/dzackgarza/ai/issues/108)  
**Native run**: `df2ed006`  
**Starting source revision**: `4235af68e45c0e2a5461a139ff0199fc1a722fbc`  
**Design reviews**: D-01 corrected by review 2; D-03/D-04 assigned for in-place correction by `review-not-converged.md` after final review 3

## 1. Defect and unchanged reproduction

At the starting revision, `openmath-orchestrator.yml` 5.12.1 recognizes open-lane states and ready allocations, but has no selection or owning action when `allocations.json` records `not_ready` for a known issue with no open/held allocation entries. Existing lane remediation and once-per-cycle allocation remain.

Captured production cycle `e0563242` supplies lean-categories #30 and leaf-contracts #1: each has an Execution order refusal with no `held_by`, while unrelated stalled work and idle chats remain in their snapshots. The checked-in reductions are `scripts/tests/fixtures/openmath-not-ready/{allocations,openmath-lanes,leaf-allocations,leaf-openmath-lanes}.json`. Missing or empty `held_by` both mean no held entries; a nonempty list takes the existing held-lane path.

The original red remains authoritative:

```sh
timeout --signal=TERM --kill-after=5s 60s just test-openmath-orchestrator OpenMathOrchestratorTest.test_not_ready_without_a_hold_routes_to_one_systemic_investigation
```

`/dev/shm/opencode-orchestrator/not-ready-remediation-red.log` records one test, native rejection of `not_ready`, exit 1 and 38 seconds elapsed. Native red checkpoint `9a95f1a3d440bd0385aee2b4aa2fff75ec9b42af` is pushed. No second unfixed run occurred. The regression is expanded only to preserve the reviewed holder, exact-evidence and completion requirements; the missing-route assertion and captured fixtures are unchanged.

## 2. Ordinary non-held route

Add `not_ready` to select-lane and one `route-allocation-refusal` action to its switch. After ordinary lane reconciliation, this selection applies only when the entry names an issue, has no `held_by` entries, capacity is free and the project has an idle chat. A full meter/agent ceiling starts no new work. Existing writers, holds and other lane actions keep precedence.

The stable remediation assignment is `ISSUE:not-ready-allocation-remediation`, not an unrelated canonical investigation. Begin through native owner-sdd admission with the project chat as holder:

```sh
speckit-flow start --workflow owner-sdd --holder CHAT ISSUE:not-ready-allocation-remediation
```

Admission returns an actual pending repair or its concrete repair-commission `start`/`next`. Follow that returned route with the same chat. This is one native operation flow at the existing project-chat boundary; `openmath-status say` is not used as if it returned the native JSON occurrence. The cycle and regression inspect the actual native result instead.

For an ordinary pending result, append:

```sh
printf '%s\n' 'Allocation refusal from 'CYCLE': 'REASON'. Record this refusal and the ordinary allocation stage as intake evidence; the next ordinary cycle re-evaluates after repair.'
```

`CYCLE` and `REASON` are independently shell-quoted standalone words under spec 016 FR-006. They stay outside the single-quoted static text, so apostrophes cannot change the command or evidence. The caller supplies no cause, candidate, feature, task or checkout from the reason. The existing registered systemic-investigation supplies the repair commission when owner-sdd admission requires it. No planning-repair graph is needed.

`route-allocation-refusal` records `sent` only for a real pending intake/next occurrence, never merely because a command returned `execution_state=completed`. Register it in `cycle-action-evidence`. The repository entry is acted on once and allocation is not recomputed in that cycle.

A busy investigation holder is `active_writer`: record it and send no second dispatch. An idle holder uses `author_idle` and ordinary `speckit-flow next RUN_ID --holder CHAT` at the current occurrence. Repeating the admission returns the same current repair or repair-commission occurrence, not another run or holder. The next ordinary allocation after repair is the only re-evaluation.

## 3. Completed-result branches

A completed native result is not `sent`. Inspect `execution_state` and then the known run's `step_results` to select the authorization-specific route.

### Diagnosis-only completion

`step_results["diagnosis-delivery"]["status"] == "completed"` means the supported diagnosis and owner were delivered without repair or product modification. Select `dependency_wait`: record the retained owner and original refusal through `record-pause-dependency`. Start no owner-sdd repair and do not reinterpret the diagnosis as repair authorization. The retained `diagnosis.json` remains unmodified. Future work needs the actual retained owner or new authority, not an automatic derived investigation.

### Verified-repair completion

`step_results["check-delivery"]["status"] == "completed"` means a delivered repair exists. If the same refusal persists, that is genuine new counterevidence against the retained `delivery.json`, not another generic diagnosis. Start a new bounded defect assignment through owner-sdd:

```sh
speckit-flow start --workflow owner-sdd --holder CHAT ISSUE:not-ready-allocation-remediation:CLOSED_RUN_ID
```

Follow its actual native admission to a pending repair-commission `intake`. Do not use unsupported `--supersede`. The identity is deterministic for the closed result and contains no cycle timestamp. Repeating that admission follows the same pending repair occurrence instead of manufacturing another run. `sent` is allowed only after this new pending occurrence, never for the closed result itself.

### Exact intake evidence at every completed branch

Carry the complete original cycle/refusal and the selected retained locator into the actual receiving intake with the same safe quoting mechanism:

```sh
printf '%s\n' 'Retained completion evidence: 'EVIDENCE'. The original cycle and reason remain the original allocation record.'
```

`EVIDENCE` is the independently shell-quoted path of `diagnosis.json` or `delivery.json`. The original `CYCLE`/`REASON` intake text from section 2 is retained unchanged. This binds the actual source record and refusal rather than only embedding a run ID in an assignment.

## 4. Acceptance

Use the unchanged exact selector once after the root fix, under the same outer 60-second process bound, and retain full stdout/stderr/exit/elapsed at `/dev/shm/opencode-orchestrator/not-ready-remediation-green.log`.

One case that walks all three cycles and both completed investigations runs 62 commands, nearly all of them `speckit-flow`, and does not fit the 60-second bound (152 s measured on 2026-12-16). The requirements below are therefore split across five cases of `OpenMathOrchestratorTest`, and each case runs under its own outer 60-second bound with the same `timeout --signal=TERM --kill-after=5s 60s just test-openmath-orchestrator` form:

- `test_not_ready_without_a_hold_routes_to_one_systemic_investigation` (the exact selector above): items 1, 2 and 4, and the repeated admission and lane binding of item 3.
- `test_not_ready_busy_investigation_holder_gets_no_second_dispatch`: the busy holder of item 3.
- `test_not_ready_idle_investigation_holder_resumes_at_intake`: the idle holder of item 3.
- `test_not_ready_after_diagnosis_only_records_the_dependency_wait`: item 5.
- `test_not_ready_after_a_verified_repair_starts_the_next_owner_run`: item 6.

The regression must prove these through the real cycle, native graph, shell and lane interfaces:

1. The captured non-held refusal reaches `route-allocation-refusal`; the old graph rejects it. The ordinary action begins with owner-sdd, uses `--holder CHAT`, the stable remediation assignment, exact cycle/refusal intake text and next-cycle allocation.
2. Rendered intake commands execute through real `bash` with the complete captured cycle/refusal and `planner doesn't accept this order`. Both stdout strings exactly preserve the intended content.
3. Repeating admission keeps one run ID and the public lane index binds the receiving chat. A busy holder gives `record-pause-active` with no second dispatch; an idle holder gives `resume-author` and native `next` at the same `intake`.
4. `stalled` remains selectable before the refusal, one `sent` is valid cycle-action evidence, and `settled` can then complete.
5. In a later cycle after actual diagnosis-only completion, `dependency_wait` records the retained diagnosis owner and exact evidence. No repair run or derived repair identity is created. That no-repair authorization is unchanged.
6. In a later cycle after actual mechanically admitted/commissioned/git-verified repair, `execution_state=completed` is not sent. Owner-sdd admission produces a different pending repair-commission `intake` for the deterministic counterevidence assignment, and repetition follows that same intake. `delivery.json` and the original cycle/refusal are carried exactly.

Update the existing filtered-state option and action expectations only for the new route. No other expected state or guard changes.

## 5. Scope and delivery

Only `spec-kit/workflows/openmath-orchestrator.yml`, `scripts/tests/test_openmath_orchestrator.py`, the captured fixture files and this contract are in scope. Do not edit `scripts/speckit-flow`, the allocator model, allocator candidate/order repair, production timer/driver, OpenMath chats, production allocation runs or other remediation owners (`e5fe10a6`, `1d5a0b29`, `1012aa27`, `d6fef3f5`).

Run no broad suite or model check during editing. Native Git stages own commits, pushes, declared checks and final `just install`; ordinary CI is the broader compatibility boundary. Independent specification and contribution reviews remain mandatory.

Final design review 3 returned `redesign` and specification review 2 returned `repair`. No additional design review is allowed. Their in-place owners are recorded in `review-not-converged.md`; S-03–S-05 are not deferred as debt or silently accepted. The accepted ordinary holder behavior and the accepted S-02 shell-quoting correction are unchanged.
