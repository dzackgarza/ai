# Spec Kit workflows — agent rules

## Driving a worker session

A coordinator that drives one engine session of an autonomous worker (for
example a Freebuff session) enters through
`speckit-flow start --workflow drive-agent SESSION_ID`. The
[native workflow source](drive-agent.yml) owns the stages; each pass of its
supervise loop pauses at `await` (what woke the coordinator) and at
`review`, until `await` records that the engine's allowance has ended.
A loop body needs two gates: `advance` clears every other gate's verdict, so
a lone gate in a loop would reuse its verdict on every iteration. Each
review reads the worker's diff, commits and chat against the plan entry and
its primary sources; a watcher's event is a reason to review, not a review.
The coordinator writes every message to the worker itself; no script,
loop or timer sends to a worker. The worker's own repository rules still
govern its commits. Engine mechanics (allowances, hour boundaries) belong to the engine's
engine reference in `~/coordinator/engines.md`.
