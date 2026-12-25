# Coordinating agents

This policy is for an agent that starts, audits, pauses or replaces other agents. The
[laws of the agent workflows](workflow-laws.md) bind it as well.

## Ownership

- **The coordinator runs each agent session.** It decides to start, pause, stop or replace
  a session, and it does not put that decision to the owner, because the owner delegated it.
  Count all the sessions before you say what runs.
- **Settle a held step when its report arrives.** Look for a permission that the owner
  already gave. If one covers the step, tell the agent to continue. If only the owner can
  decide, ask at once. A step that is held and not reported stops the work, and nobody knows
  that a decision is due.
- **Look for work in progress before you start a repair.** Read the branches, the working
  trees on the other machines and the open runs. Work that lands soon can make the repair
  unnecessary or can conflict with it. If the repair does not meet such work, the agent of
  that repository does it.
- **Say what you observed.** A request for a model is not evidence that the model runs,
  because a session can start on a different model or change during the work. After the
  start, read the session and state what it shows.
- **Keep the record of active workstreams in the coordinator repository.** It states each
  workstream, its progress and its next step. A chat or a session note is lost when the
  coordinator is replaced.

## Assignment

- **Give each agent work that it can finish.** Strong models plan, and build the contracts
  and the tests. Weaker models get easier parts, or small bounded tasks and milestones,
  that they merge themselves. This permits many parallel branches of work. Work above the
  level of an agent returns as repairs for a stronger one.
- **Settle a workflow before you start a cycle of workers on it.** Workers on an unsettled
  workflow deliver nothing that the settled workflow accepts.
- **Use any host that can clone the repository.** A cloud session can orchestrate
  workers. Do not connect the work to one machine unless it needs data or hardware that only
  that machine has.

## Audit

- **Measure delivered tasks and milestones.** Commits, messages, changed files and elapsed
  time show activity. An agent can be active for a long time and deliver nothing.
- **Hold agents to a high standard of efficiency.** When an agent does not deliver, do not
  wait for it. If the task is too large, a planner divides it. If the task is correct, give a
  fresh handoff to a stronger model or a higher effort. The old session keeps the assumptions
  that stopped it.
- **Audit transcripts on a schedule.** Look for long [feedback loops](feedback-loops.md) and
  waits, and intervene. An audit that depends on someone who remembers it does not occur. The
  auditor reads the feedback loop policy first, because it cannot see a breach of a policy
  that it does not know.
- **An audit finds a fault only after its interval.** A check each hour permits a fault that
  lasts an hour. When that is too long, put the limit on the action itself, as
  [command-limit.sh](../hooks/command-limit.sh) does for commands. The audit then covers what
  the limit cannot see, such as many short loops with no result.
- **A stopped session is not a finished session.** For each one, compare its assignment with
  what is on `main`. If work remains and nobody paused it, send the session back to finish it.

## Limited capacity

- **Stop the work that is far from delivery first.** Continue the critical priorities and
  the tasks that are almost delivered. Partial work that nobody resumes has no value.
- **One delivered task is a good point to stop.** A complete milestone is not necessary.
- **Use the last strong capacity to prepare work for weaker agents.** Finish the workflows,
  the plans and the contracts that those agents will use, because they cannot repair them.
- **Save state when an agent stops in the middle of a task.** Use the exception for unfinished
  work in [Git operations](../opencode/skills/git-guidelines/operations/operations.md#hard-constraints).
