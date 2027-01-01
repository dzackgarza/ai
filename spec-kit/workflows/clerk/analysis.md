This is the analysis of a specification, a plan and a task list together,
before the first task is implemented.

- Does each requirement of the standard and of the specification have a task
  that builds it and an acceptance check that fails while it is missing? Name
  the requirement that has none, and the task that no requirement asks for.
- Is `run-start.json` among the files? Then the author stated that the
  specification, the plan and the requirements review were current and went past the
  stages that write and review them. The file is that statement and shows
  nothing. You are the first reviewer of these documents in this work, so do
  what the reviews of those stages do: for each requirement of the standard,
  name the place where the specification states it and the place where the plan
  gives a way to it that fits the code in `before/`. A document that is older
  than a change of the standard, of the code or of another document, and that
  this change makes wrong, holds the work.
- Trace tasks back to actual journeys and the evidence for each requirement.
  Check cited figures and their conditions. Hold work that adds a target
  without support or lets speculative polish delay a current blocker.
  On a start at analysis, repeat the plan review of reuse, UI images,
  actual source types, ownership and order.
- Do the documents contradict each other in a term, a number, a type, a scope or
  an order?
- Can each acceptance check fail? Does it name the command that runs it?
- Take the tasks in the order in which the repository will select them. For each
  one trace its callers and its acceptance checks to the capabilities that they
  need, and name the existing code in `before/` or the earlier task that
  provides each. A missing provider, a cycle, or a provider that lands later
  holds the work, also when the prerequisite has its own open task.
- Does each declared prerequisite supply something that its consumer uses?

Doing an open task is no finding. It holds the work only when the task cannot
land before its first use.
