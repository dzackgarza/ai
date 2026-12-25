This is the analysis of a specification, a plan and a task list together,
before the first task is implemented.

- Does each requirement of the standard and of the specification have a task
  that builds it and an acceptance check that fails while it is missing? Name
  the requirement that has none, and the task that no requirement asks for.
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
