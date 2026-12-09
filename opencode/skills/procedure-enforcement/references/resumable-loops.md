# Resumable loops and shared checkouts

A coordinator gives the units of one assignment to workers through several
rounds. A stop can fall before a unit's effect, after the effect and before its
report, or in the middle of an edit. A second writer in the same checkout can
break the first writer's check or commit its files. This card gives the three
rules that hold for every such loop. The plan, the run and the lane index that
exist already carry the state; the card adds no ledger and no scheduler.

## Rule 1. The key lands with the effect

Each unit that writes has a stable key. The key lands on the same surface as
the effect, in the same step.

| Loop | Key | Where it lands |
| --- | --- | --- |
| Task list | Task ID | The checkbox, in the same commit as the work |
| PR feedback | The collector's finding ID | A commit trailer `Finding: <ID>`; the reply on the thread |
| Runs of one checkout | Run ID | The pending gate of the run |

`speckit-flow lanes` prints the runs of every checkout below the project, with
the holder and the state of each. It is the read of runs and holders.

## Rule 2. After any stop, observe; do not trust a report

For each unit, walk the first diagram. A report, a handoff or a worker's last
message is not an input. The inputs are the effect surface, the list of live
workers, the unlanded changes in the unit's paths, and the unit's own check.
Half-made work is kept and continued.

![Decision diagram: reconcile a unit after a stop](reconcile.svg)

Source: [reconcile.dot](reconcile.dot).

| Leaf | Situation | Action |
| --- | --- | --- |
| `unknown` | The surface does not answer (GitHub or the host is unreachable) | Do nothing for the unit. A missing answer is not a missing key. |
| `skip` | The key is on the surface | The unit is complete. Start no worker. |
| `leave` | No key, and a worker runs on the unit | Wait for that worker. |
| `start` | No key, no worker, no change in the paths | Start one worker. |
| `land` | No key, no worker, a change exists, the check passes | Land the change with the key. |
| `continue` | No key, no worker, a change exists, the check fails | A fresh worker continues from the change. |

## Rule 3. Before a second writer starts, choose the mode

One writer for a checkout is the default. Walk the second diagram before any
second writer starts.

![Decision diagram: execution mode of several pieces of work](execution-mode.svg)

Source: [execution-mode.dot](execution-mode.dot).

| Leaf | Meaning |
| --- | --- |
| `shared` | The parts run at the same time in one checkout. Their paths and their checks are separate, and no worker changes Git state. The unit's author lands them as one commit. |
| `serialized` | One writer at a time. The next starts after the previous landed or was discarded. |
| `isolated` | The new session works in its own worktree and lands from its own branch. |
| `held` | The new session does not start. It waits until the checkout is free. |

## Incidents

Each incident is a source locator in `~/ai`.

| Failure | Locator | Leaf |
| --- | --- | --- |
| A loop passes the same gate again after the unit landed. The loop re-entered the execute gate with the same verdict and repeated the commit and push steps 315 times before it was stopped. | Run `79cba4e4`, `.specify/workflows/runs/79cba4e4/log.jsonl`; fixed in commit `9fbbd6c` | `skip` |
| A provider quota answer (HTTP 402, then 429) ends a session in the middle of its work. Recovery continues the original session through the ordered chain. | Commits `9e76fefb` (red) and `695253a6` (fix) | `continue` |
| A second writer starts on the task of a first writer. A second linked worktree was admitted for task T001 while the first run of T001 was open. | Commits `53bbe6d7` (red) and `d4698fed` (fix) | `held` |

## Case of each leaf

| Leaf | Case |
| --- | --- |
| `unknown` | The effect surface does not answer when the coordinator reads it. |
| `skip` | Run `79cba4e4`; demonstration 2 of the feature (a stop after the effect and before the report). |
| `leave` | The lane index shows a holder on the run and the state is not `stalled`. |
| `start` | Demonstration 1 (a stop before any effect). |
| `land` | A worker finished the edit and its check passes; only the key is missing. |
| `continue` | Commits `695253a6`; demonstration 3 (a stop with half-made edits). |
| `shared` | Two parts of one unit with separate paths and separate checks, and no Git change by a worker. |
| `serialized` | Demonstration 4 (two writers with one shared check, in a disposable worktree). |
| `isolated` | A new session whose work lands from a branch other than the target branch of the checkout. |
| `held` | Commit `d4698fed`: a second session on the task of an open run, with no common coordinator and no separate branch. |
