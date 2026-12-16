# Focused repair: non-held allocation refusal remediation

**Owning issues**: [dzackgarza/ai#79](https://github.com/dzackgarza/ai/issues/79) and [dzackgarza/ai#108](https://github.com/dzackgarza/ai/issues/108)  
**Native run**: `df2ed006`  
**Starting source revision**: `4235af68e45c0e2a5461a139ff0199fc1a722fbc`  
**Accepted design**: `design-review-2.md`, verdict `accepted`; review 1 D-01 corrected

## 1. Defect and unchanged reproduction

At the starting revision, `openmath-orchestrator.yml` 5.12.1 recognizes open-lane states and ready allocations, but has no selection or owning action when `allocations.json` records `not_ready` for a known issue with no open/held allocation entries. Existing lane remediation and the once-per-cycle allocation contract remain correct and are not rewritten.

The captured production case at `e0563242` is lean-categories #30: the Execution order refusal has no `held_by`, while an unrelated stalled `b5b62390` lane and real idle chats remain in the snapshot. The reduced checked-in copies are `scripts/tests/fixtures/openmath-not-ready/{allocations.json,openmath-lanes.json}`. Missing or empty `held_by` both mean no held entries; a nonempty list takes the existing held-lane path instead.

The original red remains authoritative:

```sh
timeout --signal=TERM --kill-after=5s 60s just test-openmath-orchestrator OpenMathOrchestratorTest.test_not_ready_without_a_hold_routes_to_one_systemic_investigation
```

`/dev/shm/opencode-orchestrator/not-ready-remediation-red.log` records one test, native rejection of `not_ready` as an invalid select-lane result, exit 1 and 38 seconds elapsed. Native red checkpoint `9a95f1a3d440bd0385aee2b4aa2fff75ec9b42af` is committed and pushed. No second unfixed run occurred. The regression is expanded below only to preserve the independently accepted holder and repeated-cycle requirements; the missing-route assertion and fixture are unchanged.

## 2. Selected repair

Add `not_ready` to the existing cycle's select-lane choices and one `route-allocation-refusal` action to its existing switch. After ordinary lane reconciliation, this selection applies only when the entry names an issue, has no `held_by` entries, capacity is free and the project has an idle chat. A full meter/agent ceiling starts no investigation. Existing active writers, `held_by` entries and other lane actions keep their current precedence and behavior.

The action sends one command line to that chat, using its native holder binding and the canonical issue already in the allocation:

```sh
git -C ~/ai pull -q --ff-only && cd ~/repo && speckit-flow start --workflow systemic-investigation --holder CHAT OWNER/REPO#N && printf '%s\n' 'Allocation refusal from CYCLE: REASON. Record this refusal and the ordinary allocation stage as intake evidence; the next ordinary cycle re-evaluates after repair.'
```

The cycle substitutes the actual run ID, chat, canonical issue and reason. It does not infer a cause, repair, feature, task or candidate checkout from the reason. The existing registered systemic-investigation graph supplies causal intake, independent assessment when needed, exact owner commission and later verification. No planning-repair graph is needed because this suitable graph exists.

`route-allocation-refusal` records `sent` only after that delivery. Register it in the existing `cycle-action-evidence` expected-action map. The repository entry is acted on once in that cycle and allocation is not recomputed there.

Afterward, a busy investigation holder is an `active_writer`: record the pause and send no second dispatch. An idle holder uses the existing `author_idle` action and its ordinary `speckit-flow next RUN_ID --holder CHAT` at the current occurrence. A repeated direct start still returns the same run, but it is not a repeated-dispatch protocol. The next ordinary allocation after repair remains the only re-evaluation mechanism.

The existing `stalled` control is selected before the new route in the regression to show that unrelated held work is preserved.

## 3. Acceptance

Use the unchanged exact selector above once after the root fix, under the same outer 60-second process bound, and retain full stdout/stderr/exit/elapsed at `/dev/shm/opencode-orchestrator/not-ready-remediation-green.log`.

The regression must prove all of these through the real native cycle and native run interfaces:

1. The captured non-held refusal reaches `route-allocation-refusal`; the old graph rejects the same `not_ready` result.
2. The action template includes `--holder CHAT`, the canonical lean-categories #30 identity, the exact refusal intake instruction and the next-cycle allocation rule.
3. Two direct native starts have one run ID, and the public lane index binds the receiving chat as that run's holder.
4. A busy holder produces `record-pause-active` with no second dispatch. An idle holder produces `resume-author` and a native `next` result for the same run and `intake` occurrence, not a new investigation or holder.
5. `stalled` remains selectable before the refusal, one `sent` is enough for `cycle-action-evidence`, and the cycle can then complete with `settled`.

Update the existing filtered-state option and action expectations to include the same new route. Do not change any other expected state or guard.

## 4. Scope and delivery

Only `spec-kit/workflows/openmath-orchestrator.yml`, `scripts/tests/test_openmath_orchestrator.py`, the captured fixture files and this focused repair contract are in scope. Do not edit `scripts/speckit-flow`, the allocator model, allocator candidate/order repair, production timer/driver, OpenMath chats, production allocation runs or other remediation owners (`e5fe10a6`, `1d5a0b29`, `1012aa27`, `d6fef3f5`).

Run no broad suite or model check during editing. Native Git stages own commits, pushes, their declared checks and final `just install`; ordinary CI remains the broader compatibility boundary. Independent specification and contribution reviews remain mandatory.

Nonholding design debt D-02 is retained in the run's `debt.md`: a plain `start` can return a completed investigation with no pending occurrence. This accepted-debt case is not silently counted as delivered behavior. The ordinary open-investigation and holder-preservation route above is the bounded accepted correction.
