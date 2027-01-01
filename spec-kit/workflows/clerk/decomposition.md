This is the review of a decomposition. A unit of work did not land. Another
agent planned its division, and no subtask exists yet. `decomposition.json` is the
plan, `too-large.json` is the report of the agent that did not land the unit, and
the other files are the documents of the feature. When the feature has no task
list, the unit is the whole work of a run, and its acceptance comes from the
published authority.

Read the unit, its acceptance and the report first. Before you read the
decomposition, write down the clauses of the original acceptance, your own
diagnosis of the difficulty, and the place where a cut must fall. Then judge:

- Evidence. Do the cited steps and log lines show what the document says? You do
  not have the logs of the implementer. Where a claim can be decided by a command
  in the repository, run it. List the others as not verified.
- Diagnosis. Does it follow from the evidence? Where it differs from yours, the
  evidence must settle the difference.
- A planning flaw. Try to meet the acceptance as written. When a correct
  implementation or a correct proof could meet it, the flaw is not shown.
- Each subtask. Does it land alone, with a commit that passes the checks of the
  repository? Is its acceptance one check that can fail, with the recipe that
  runs it? Is it smaller than the unit in the respect that the diagnosis names?
  Is the step at which the implementer stopped isolated? The unit under a new
  name, a slice by file and a new requirement hold the work.
- Composition. Check each step of the derivation. Then build the strongest state
  that you can in which the acceptance of every subtask holds and the original
  acceptance fails. For a proof, check that the hypotheses of each lemma are
  available where it is used, and that no lemma restates the original statement.
- The original acceptance. Is it in the document word for word, and does the
  acceptance of the last subtask include it? Nothing may weaken it.

A division that you would have cut differently is no finding when it passes these
checks.
