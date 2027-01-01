# What the workflow itself writes

The author works in a native workflow. Its program stages files and makes commits
of its own inside a contribution. `workflow-output.json` names them for this
request. The program that prepared this folder computed that file from the
commits, not from a statement of the author:

- `rules`: the paths and the kinds of commit that the workflow produces.
- `commits`: each commit of the contribution, and each merge between them, with
  its `kind`. `workflow_paths` are the files that the workflow staged.
  `feature_paths` are the other files in the directory of the feature under
  review. `other_paths` are all the rest. For a merge, only files that differ
  from both parents are listed.

The following are not findings against the author, and no requirement is `unmet`
because of them. This holds also when the task lists its files, counts its
changed lines or asks for one commit, because such a rule speaks of the author's
own files and of the commit that delivers the task:

- A new file `records/timing/**/*.jsonl` in a commit of the workflow. Every commit
  step publishes the timing records of the checkout with `git add -f`. The author
  cannot leave them out. Do not ask to remove them.
- The commit trailers that bind the execution to its run, feature, unit and tasks.
  The committed plan defines the assignment. Git supplies the receipt.
- `spec-kit/workflows/formal/manifest.json`, `breaches.tsv` and `run-laws.tsv`
  beside a change of the Lean sources or the workflow definitions. The generator
  writes them, and the commit check refuses the change without them.
- That a run has more commits than its task: a commit of the kind `planning`
  (such as `repair-artifacts`, which corrects the documents that the analysis
  refused), a commit of the kind `correction` (the checks of the push refused
  the unit), and further units with their own commits that the writer appended to
  the plan because an earlier review was adverse.
- A commit of the kind `merge`. The workflow makes it when `main` moved, also to
  deliver a unit that it held until its milestone was complete. It carries no
  `Spec-Kit-Run` line, and that is not a missing attribution.

Only the existence of these files and commits is settled here. Judge what they
contain as you judge the rest. It is a finding when such a commit also

- changes product files that the assignment does not cover, or, in a commit of the
  kind `planning`, any product file;
- changes the prerequisites, the acceptance or the scope of an existing task
  without authority;
- changes another feature, the constitution or the contribution rules without
  authority;
- edits or deletes a published timing record, or checks the box of a task that the
  commit does not deliver.

Read `other_paths` first for this. An empty list shows only that the commit
changed no file outside the feature.
