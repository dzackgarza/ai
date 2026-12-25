This is the review of a plan, before any task is generated from it. The files
are the plan and the documents of its feature.

- Do the units deliver everything that the standard and the specification ask
  for? What is dropped and not assigned to a version?
- Take the units in the order in which they will land. For each one trace its
  callers and acceptance checks to the capabilities that they need, and name the
  existing code in `before/` or the earlier unit that provides each. A missing
  provider, a cycle, or a provider that lands later holds the work.
- Does each declared prerequisite supply something that its consumer uses?
- Has each milestone a deliverable that a person can inspect and that shows the
  purpose of the work?
- Is the planning complete? A task that plans, specifies or decides later holds
  the work.
