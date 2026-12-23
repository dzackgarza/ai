# Contract: repository cycle, migration and OpenMath reconciliation

## Selector

Every general wake runs from the initialized owner checkout, for `ai`:

```sh
cd /home/dzack/ai
speckit-flow assign dzackgarza/ai
```

The selector retains its current `command`, `base_sha`, feature/tasks/run and `skipped` contract. No new scheduler field or `speckit-flow list` call is used. A non-null investigation/planning/commissioned-implementation command is executed unchanged except for a permitted holder binding.

No local plan plus no valid commission selects the stable investigation start/next route. A valid commission selects its actual planning/implementation route before enforcement verification. Required planning receives independent planning review before implementation. The workflow owns commit/push and the tested-SHA receipt; the investigation later resumes `verify-enforcement`.

## General service and timer

New surfaces are exactly:

- `dotfiles/systemd/repository-issue-cycle.service`;
- `dotfiles/systemd/repository-issue-cycle.timer`;
- `scripts/repository-issue-cycle-reap`.

The timer is hourly with `Persistent=false`. The service is a one-shot from `/home/dzack/ai`. One `flock -n` at `/home/dzack/.local/state/repository-issue-orchestrator/cycle.lock` covers reaping, selector intake and optional root creation. A busy lock skips that wake. Standard output/error append to `cycle.log` beside the lock.

An admitted root uses:

```sh
opencode run --agent orchestrator \
  --model openmathos/moonshotai/kimi-k3.1-pro \
  --archived --title "Repository issue cycle: OWNER/REPO" \
  "Advance the exact native assignment returned by speckit-flow assign for OWNER/REPO. Work and run CLI commands from the initialized owner checkout. Read AGENTS.md in full before acting."
```

There is no fresh timestamped native outer run. Empty intake creates no session or native run and returns no successful `empty`. Owner pauses and valid in-bound active work create no competing writer. Actionable skipped inventory earns an exact existing recovery/prerequisite/dependency action. An admitted cycle must record concrete intake, work, recovery or prerequisite progress before it can finish with retained pauses/active work.

## Ordered migration

Only `ses_d87057280ffeX3NysMA50wKsMM` and `ses_d86ada621ffeaIEjkiTTj5JilP` are old general roots. Migration does not match titles or other sessions.

1. Interrupt current turns and remove their unfinished owned automations to stop new dispatch.
2. Inventory exact `parentID`, holder/run/occurrence, automation and checkout lineage. Consume completed returns into their owning native runs.
3. Allow valid in-flight work to finish, or transfer it through guarded `next --holder`/`resume` with the same run, occurrence, checkout, source, acceptance, evidence, review ownership and operation contract.
4. Preserve unowned root-side edits as investigation input and preserve attended, unrelated and valid active sessions.
5. Only after every old root is inactive/archived, every unfinished owned automation is gone, and every inventoried worker is delivered or held by a live replacement, stop the unattended tmux drivers and enable the general timer.

Migration evidence stays in the existing coordination and native runs. No migration tracker is created.

## OpenMath preflight and reconciliation

The existing OpenMath wake performs `scripts/openmath-lanes` plus `speckit-flow allocate` before root/native-cycle creation. Transient intake evidence is not a new tracker. Genuinely empty inventory creates no OpenCode session or timestamped native cycle. The existing one OpenMath driver remains the only driver.

In `openmath-orchestrator.yml`, review pending/failed, idle/review-issued author, failed engine, stalled, stuck, exhausted, retired, blocked, no-index/tree-error states route to existing native recovery, review, investigation, successor/decomposition/planning, index/tree repair or prerequisite owners. A cycle with no concrete reconciliation cannot finish as `none_due` or renamed success. Genuine pauses and valid active writers remain distinct.

### Stuck-lane selected-chat recovery

`stuck` remains the native repeated-same-step failed-resume state, distinct from `stalled` and `blocked`. After the existing busy-writer guard and before paused/failed direct dispatch, `lane_need()` returns the existing `recover` decision for every nonbusy stuck lane. An idle existing holder is reused. Every other presence uses `pick="idle"` so the existing assignment selects an available idle chat under the unchanged capacity, quota, ordering, writer-conflict and chat-availability rules. Selection emits no `next`, `resume`, direct `say`, duplicate task or generic allocation fallback. Unknown states retain the terminal `SystemExit`.

`inspect-holds` copies the selected chat from `plan.decisions[run].chat` into the hold's `holder`; it does not replace that selected chat with the captured lane's historical holder. It records whether the selected chat differs from the captured holder. `compose` and `check-dispatch` therefore form the provider target and target reference from the selected chat, including when the captured holder is null. `dispatch` adds `--holder SELECTED_CHAT` to the native `speckit-flow next RUN_ID` command only when that reassignment is needed; an unchanged idle holder keeps the existing command and handover count. The native run, occurrence, source, acceptance and single driver remain unchanged.

`Orchestrator.tla` mirrors the selector: `Decide` returns `recover` for nonbusy `stuck`, while `Pick` chooses `holder` only when presence is idle and otherwise permits ordinary idle-chat assignment through `Free` and `Assign`. `Decision.cfg`, `OldDecision.cfg`, and `HoldDecision.cfg` include `stuck` in `States`; every other model constant and established model-check outcome stays unchanged.

The unchanged regression `just test-file scripts/tests/test_openmath_orchestrator.py OpenMathOrchestratorTest.test_a_stuck_lane_gets_recovery_instead_of_crashing_selection` runs once after implementation with the 60-second public-recipe bound and places `b7ce3208` in `plan.recover`. Its complete output, exit status and elapsed time are retained at `/dev/shm/opencode-orchestrator/aef8dfd4-stuck-recovery-green.log`. The earlier unfixed evidence remains `/dev/shm/opencode-orchestrator/6afca4ad-stuck-red.log`.

The new regression `just test-file scripts/tests/test_openmath_orchestrator.py OpenMathOrchestratorTest.test_a_holderless_stuck_lane_recovers_through_the_selected_idle_chat` runs red before implementation and green once afterward under the same bound, with logs at `/dev/shm/opencode-orchestrator/aef8dfd4-holderless-red.log` and `/dev/shm/opencode-orchestrator/aef8dfd4-holderless-green.log`. It covers both repository-busy controls. Each has a holderless fresh stuck lane, an available idle chat and no selection-time `next`, `resume` or direct `say`. In the production-shaped busy case it continues through `inspect-holds`, the recovery questionnaire, compose, check-dispatch and dispatch: the hold and provider target name the selected chat exactly, `check-dispatch` resolves that chat's provider reference, and the native next command binds that selected chat. The actual run is `b7ce3208` in checkout `.workers/50` at `git-push-plan-repair`, with an empty captured block and update `2026-12-19T06:15:20+00:00`.

The native model-check boundary retains exactly `Decision=0`, `OldDecision=12`, `HoldDecision=0`, `Orchestrator=0`, `FixedPriority=13`, `PerCheckout=12`, and `Prerequisite=0` under `just check-orchestrator-model`. Native task and milestone hooks own that check and broader acceptance; implementers do not invoke them. The coordinator resumes the current frozen cycle only after this run's verified publication, using the live helper and without editing the frozen run or its state.

The 80%-used `low_disk` worker admission branch is removed without replacement. Ordinary writing at 40 GiB free proceeds. Actual operation non-fit or failed environment operation goes to the Orchestrator's existing environment/disk-repair owner while independent work continues. `coordinate-workstream.yml` consumes actual fit/failure evidence rather than `low_disk`; existing disk-maintenance contracts remain intact.

## Credential dependency

Run `3ca1955b` alone owns the native service-spawn environment-source interface and its production acceptance. `OPENMATH_OS_API_KEY` remains only in `~/.envrc`. The unchanged public `just test-opencode-service-credentials` regression and the unchanged OpenMath production unit are run by/after that owner. This feature neither adds a key export/store nor claims authenticated production recovery before that interface lands.
