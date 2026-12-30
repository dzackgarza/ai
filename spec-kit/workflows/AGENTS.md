# Spec Kit workflows — agent rules

## Driving a worker session

A coordinator that drives one engine session of an autonomous worker (for
example a Freebuff session) enters through
`speckit-flow start --workflow drive-agent SESSION_ID`. The
[native workflow source](drive-agent.yml) owns the stages; each pass of its
supervise loop pauses at `await` (what woke the coordinator) and at
`look`, until `await` records that the engine's allowance has ended.
A loop body needs two gates: `advance` clears every other gate's verdict, so
a lone gate in a loop would reuse its verdict on every iteration. Each
look reads the worker's diff, commits and chat against the plan entry and
its primary sources; a watcher's event is a reason to look, not a look.
At `ground`, `look` and `settle` the coordinator files what it saw with
`speckit-flow file RUN_ID`, and [the clerk](../../docs/review-register.md) adds the commits and the
verdict on each. A verdict on the work comes from the reviewer of the worker's own run, because a
coordinator that wants the session to succeed is not independent of it. `settled` needs an accepted
review of every commit; without it the answer is `not_done`.
The coordinator writes every message to the worker itself; no script,
loop or timer sends to a worker. The worker's own repository rules still
govern its commits. Engine mechanics (allowances, hour boundaries) belong to the engine's
engine reference in `~/coordinator/engines.md`.
