# Focused repair: non-held allocation refusal remediation

**Owning issues**: [dzackgarza/ai#79](https://github.com/dzackgarza/ai/issues/79) and [dzackgarza/ai#108](https://github.com/dzackgarza/ai/issues/108)  
**Native run**: `df2ed006`  
**Starting source revision**: `4235af68e45c0e2a5461a139ff0199fc1a722fbc`  
**Design reviews**: D-01 corrected by review 2; D-03/D-04 assigned for in-place correction by `review-not-converged.md` after final review 3

## 1. Defect and unchanged reproduction

At the starting revision, `openmath-orchestrator.yml` 5.12.1 recognizes open-lane states and ready allocations, but has no selection or owning action when `allocations.json` records `not_ready` for a known issue with no open/held allocation entries. Existing lane remediation and the once-per-cycle allocation contract remain.

Captured production cycle `e0563242` supplies lean-categories #30: the Execution order refusal has no `held_by`, while an unrelated stalled `b5b62390` lane and real idle chats remain. The reduced checked-in copies are `scripts/tests/fixtures/openmath-not-ready/{allocations.json,openmath-lanes.json}`. Missing or empty `held_by` both mean no held entries; a nonempty list takes the existing held-lane path.

The original red remains authoritative:

```sh
timeout --signal=TERM --kill-after=5s 60s just test-openmath-orchestrator OpenMathOrchestratorTest.test_not_ready_without_a_hold_routes_to_one_systemic_investigation
```

`/dev/shm/opencode-orchestrator/not-ready-remediation-red.log` records one test, native rejection of `not_ready`, exit 1 and 38 seconds elapsed. Native red checkpoint `9a95f1a3d440bd0385aee2b4aa2fff75ec9b42af` is pushed. No second unfixed run occurred. The regression is expanded only to preserve the reviewed holder, exact-evidence and completion requirements; the missing-route assertion and captured fixture are unchanged.

## 2. Ordinary non-held route

Add `not_ready` to the existing select-lane choices and one `route-allocation-refusal` action to its switch. After ordinary lane reconciliation, this selection applies only when the entry names an issue, has no `held_by` entries, capacity is free and the project has an idle chat. A full meter/agent ceiling starts no new work. Existing active writers, `held_by` entries and other lane actions keep precedence.

For the ordinary open result, the action runs the existing investigation with holder binding and captures its actual JSON result:

```sh
result="$(speckit-flow start --workflow systemic-investigation --holder CHAT OWNER/REPO#N)"
state="$(jq -r .execution_state <<<"$result")"
```

A pending result has an actual occurrence and returns the start to the caller. The action appends this exact intake text:

```sh
printf '%s\n' 'Allocation refusal from 'CYCLE': 'REASON'. Record this refusal and the ordinary allocation stage as intake evidence; the next ordinary cycle re-evaluates after repair.'
```

`CYCLE` and `REASON` are independently shell-quoted standalone words under spec 016 FR-006. They are outside single-quoted static text, so apostrophes cannot break the command or alter the refusal. The caller supplies no cause, candidate, feature, task or checkout from the reason. The existing registered systemic-investigation supplies causal intake, owner commission and later verification. No planning-repair graph is needed.

`route-allocation-refusal` records `sent` only for a real pending intake/next occurrence, never because a successful command returned `execution_state=completed`. Register it in `cycle-action-evidence`. The repository entry is acted on once and allocation is not recomputed in that cycle.

A busy investigation holder is `active_writer`: record it and send no second dispatch. An idle holder uses `author_idle` and ordinary `speckit-flow next RUN_ID --holder CHAT` at the current occurrence. Repeating direct start still returns the same run but is not a repeated-dispatch protocol. The next ordinary allocation after repair is the only re-evaluation.

## 3. Completed-result route

A completed result has no pending occurrence and is not `sent`. The cycle distinguishes the actual completed types and issues a new bounded repair assignment, `ISSUE:not-ready-allocation-remediation:CLOSED_RUN_ID`, rather than repeating a plain completed start:

```sh
speckit-flow start --workflow owner-sdd --holder CHAT ASSIGNMENT
```

Native admission either returns that assignment's actual pending intake or supplies the concrete `start`/`next` of the investigation that must commission it. The cycle follows that returned route with the same holder and requires a pending occurrence. It does not use `--supersede`, which native code rejects for systemic-investigation.

Completion type supplies the evidence and prevents generic repeated intake:

- `diagnosis-delivery=delivered` retains `diagnosis.json` and no prior repair. The owner-sdd bug assignment seeks the first authorized repair-commission intake. It does not repeat a diagnosis-only outcome or infer a failed repair.
- `check-delivery=completed` retains `delivery.json`. A persistent matching refusal is new counterevidence against that delivered repair, so the new bug assignment owns that regression rather than repeating the old diagnosis.

The identity is deterministic for the closed result and contains no cycle timestamp. Repeating the same native route returns the same current repair or repair-commission occurrence instead of another run. A later ordinary allocation after actual repair receives the same existing guards and can become ready only through them.

## 4. Acceptance

Use the unchanged exact selector once after the root fix, under the same outer 60-second process bound, and retain full stdout/stderr/exit/elapsed at `/dev/shm/opencode-orchestrator/not-ready-remediation-green.log`.

The regression must prove through real native cycle, graph, shell and lane interfaces:

1. The captured non-held refusal reaches `route-allocation-refusal`; the old graph rejects it. The command contains `--holder CHAT`, canonical lean-categories #30, exact cycle/refusal intake text and the next-cycle allocation rule.
2. The rendered intake command is executed by `bash` with the complete captured cycle/refusal and again with `planner doesn't accept this order`. Both stdout strings exactly preserve the intended text.
3. Two direct native starts have one run ID and the public lane index binds the receiving chat. A busy holder gives `record-pause-active` with no second dispatch; an idle holder gives `resume-author` and native `next` at the same `intake`, not another run or holder.
4. `stalled` remains selectable before the refusal, one `sent` is valid cycle-action evidence, and `settled` can then complete.
5. A real diagnosis-only run is advanced through its ordinary graph to `execution_state=completed`. A real mechanically admitted/commissioned/verified repair is separately advanced to that state. Neither completed result is counted as action. For each type, native owner-sdd admission supplies the actual repair or repair-commission route, producing a different pending `intake` with the same holder and identical reuse on repetition. The diagnosis record and delivery record remain distinct.

Update the existing filtered-state option and action expectations only for the new route. No other expected state or guard changes.

## 5. Scope and delivery

Only `spec-kit/workflows/openmath-orchestrator.yml`, `scripts/tests/test_openmath_orchestrator.py`, the captured fixture files and this contract are in scope. Do not edit `scripts/speckit-flow`, the allocator model, allocator candidate/order repair, production timer/driver, OpenMath chats, production allocation runs or other remediation owners (`e5fe10a6`, `1d5a0b29`, `1012aa27`, `d6fef3f5`).

Run no broad suite or model check during editing. Native Git stages own commits, pushes, their declared checks and final `just install`; ordinary CI remains the broader compatibility boundary. Independent specification and contribution reviews remain mandatory.

Final design review 3 returned `redesign` with D-03 and D-04. No fourth design review is allowed. Their in-place owners and corrected behavior are recorded in `review-not-converged.md`; they are not deferred as debt or silently accepted. Independent review 2's accepted ordinary open-run and holder behavior remains unchanged.
