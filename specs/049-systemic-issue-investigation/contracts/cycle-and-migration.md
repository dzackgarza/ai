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

The 80%-used `low_disk` worker admission branch is removed without replacement. Ordinary writing at 40 GiB free proceeds. Actual operation non-fit or failed environment operation goes to the Orchestrator's existing environment/disk-repair owner while independent work continues. `coordinate-workstream.yml` consumes actual fit/failure evidence rather than `low_disk`; existing disk-maintenance contracts remain intact.

## Credential dependency

Run `3ca1955b` alone owns the native service-spawn environment-source interface and its production acceptance. `OPENMATH_OS_API_KEY` remains only in `~/.envrc`. The unchanged public `just test-opencode-service-credentials` regression and the unchanged OpenMath production unit are run by/after that owner. This feature neither adds a key export/store nor claims authenticated production recovery before that interface lands.
