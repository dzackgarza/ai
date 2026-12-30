# Plan for workflow invariants

**Spec**: [spec.md](spec.md) | **Tasks**: [tasks.md](tasks.md) | **Owner**: [issue 158](https://github.com/dzackgarza/ai/issues/158)

## Human outcomes

The owner needs evidence that the workflows choose work from the right facts,
recover safely, and expose missing invariants for independent correction.
The current task list covers an initial set of proofs, repairs and reviews.
It does not close every open entry in the invariant register.

| Milestone | Units | Hours | What the owner can inspect |
| --- | --- | ---: | --- |
| v1.1 | T001–T008 | 22 | One grounded decision per observed lane, a ready task when work remains, safe release of stale ownership, and an independent review of the planner |
| v1.2 | T009–T020 | 25 | Incidents and research routes act on the current record, with no false progress from unread work or unsupported conclusions |
| v1.3 | T021–T032 | 24 | Failed or stalled work has a safe next step, and unauthorized publication or environment drift is refused with a reason |
| v1.4 | T033–T043 | 33 | An independent function-level review of request intake through unit publication and work selection |
| v1.5 | T044–T050 | 21 | An independent review of research, proof, task-list and record contracts |
| v1.6 | T051–T060 | 30 | An independent review of orchestration, coordination and machine maintenance |
| v1.7 | T062–T064 | 14 | A changed workflow definition reaches main only after a filed review of exactly that text, and a program observes that a driven session started and ended |

The seven outcomes total 169 hours. Each is below the 48-hour milestone limit.
Every unit keeps its recorded budget, order, prerequisite, acceptance and
completion state. The reviews are valuable when they identify a missing
invariant as well as when they confirm coverage. A review row must name the
source function and its disposition. It cannot claim that a missing invariant
has been proved or a breach repaired.
Already checked units retain their recorded delivery evidence. A revised
heading does not create a new implementation result or require a separate
push of those historical commits.

The cleaner, watcher and unread-run cases in v1.2 affect whether a later
decision is based on an actual completed attempt. They belong with the
incident and research cases that use that evidence. The failed-build,
session-release, scope and commit cases in v1.3 affect the next safe action
after an attempt stops. The three review milestones cover distinct owners of
the workflow: one assigned unit, research and proof contracts, and the
orchestrator with its host maintenance. Their tables let the owner commission
the missing proof or repair at the right source.

## Inspection and delivery

The inspection steps and `just check-invariants` acceptance for each outcome
are in [tasks.md](tasks.md). The check confirms the formal register and its
selected cases. The owner can also read the concrete behavior and review
tables named there. Completion of a task or availability of a push check does
not define a milestone. Work remains within its outcome until the named
behavior or complete review table is available for inspection.

The task order in the existing list is retained. A task that finds a new
missing invariant records it in the governing register and its review table.
Later proof or repair work is planned against that finding. It is not silently
counted as complete by the review milestone.
