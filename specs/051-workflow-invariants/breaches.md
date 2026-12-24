# What closes each breach

[breaches.tsv](../../spec-kit/workflows/breaches.tsv) lists each point at which a workflow breaks one of
the [laws](../../docs/workflow-laws.md). The build computes it. This page puts each of its
328 breaches into exactly one group by what closes it, so that a change is aimed at the cause and
nobody writes two repairs for one cause. It was made from the list at `a637be18`. A row that is no longer
in `breaches.tsv` is closed.

A breach is closed when the workflow changed. A new name for a gate or a result, a claim declared as
"states nothing", and a longer brief are no repairs: the agent can do the same as before. The build
refuses a row that vanishes without one of the changes that
[the laws page](../../docs/workflow-laws.md) lists.

Order: group G can start now. Group F needs only a reader. The other groups wait for the clerk's
forms, group A first, because D, E and most of I read what it files.

| Group | Breaches | Waits for the clerk |
| --- | --- | --- |
| A. A review whose verdict the author reports | 93 | is the clerk |
| B. Work that nobody else reviews | 11 | yes |
| C. The author still starts the reviewer | 21 | is the clerk |
| D. The end of another run, reported by the agent | 8 | yes |
| E. An exception or a permission that the one who gains from it takes | 28 | yes |
| F. A program step already looks at it, and the declaration says that none does | 32 | no |
| G. A claim that a program can compute | 32 | no |
| H. A statement that no program observes | 46 | yes |
| I. A file on the record that an agent writes | 57 | with its content |

## A. A review whose verdict the author reports

Closes it: the gate is gone or reads the clerk's register, as `flow review` and the review of a contribution do
now: the program freezes the request and the candidate, the reviewer files the review form from its
own environment, and the gate reads that entry. All rows of the gate then leave together, with the
files that repeat the review. An open finding is listed by the registry from the filed reviews, so
`debt.md` and `review-not-converged.md` go too. For `not_converged` and `continue`, someone other
than the author decides that the work goes on with open findings.
For `drive-agent` the forms `waking`, `visit` and `settlement` are written in
[Forms.lean](../../spec-kit/workflows/formal/Forms.lean). The clerk does not take them yet.

Who: The registry and its forms. The program around the clerk has one owner at a time. Do not start a second version of it.

| Workflow | Gate | Result or file, with its laws |
| --- | --- | --- |
| decompose | review-decomposition | `accepted` (L1 L4 L5 L10); `review` (L2 L3 L6 L8 L9 L11); `review-N.md` (L18) |
| drive-agent | review | `reviewed` (L1 L4 L5 L10); `review` (L2 L3 L6 L8 L9 L11); `supervise.md` (L18) |
| drive-agent | settle | `review` (L2 L3 L6 L8 L9 L11); `settled` (L4 L5 L10); `settle.md` (L18) |
| owner-sdd | review-product-design | `accepted` (L1 L4 L5 L10); `review` (L2 L3 L6 L8 L9 L11); `not_converged` (L5 L10 L12); `design-review-N.md` (L18); `debt.md` (L18); `review-not-converged.md` (L18) |
| owner-sdd | review-specification | `aligned` (L1 L4 L5 L10); `aligned_replan` (L1 L4 L5 L10); `review` (L2 L3 L6 L8 L9 L11); `not_converged` (L5 L10 L12); `spec-review-N.md` (L18); `debt.md` (L18); `review-not-converged.md` (L18) |
| owner-sdd | review-plan | `approve` (L1 L4 L5 L10); `review` (L2 L3 L6 L8 L9 L11) |
| owner-sdd | analyze | `consistent` (L1 L4 L5 L10); `review` (L2 L3 L6 L8 L9 L11); `debt.md` (L18) |
| owner-sdd | analysis-not-converged | `continue` (L5 L10 L12); `debt.md` (L18) |

## B. Work that nobody else reviews

Closes it: the workflow gets a review step on the clerk's form, before the step that ends it as complete.
A second check by the same agent, or a longer brief, closes nothing.

Who: A change of the definition, after the clerk takes the form. One definition is one unit.

| Workflow | Gate | Result or file, with its laws |
| --- | --- | --- |
| coordinate-workstream | (whole workflow) | nobody else reviews the work (L1) |
| disk-repair | (whole workflow) | nobody else reviews the work (L1) |
| hourly-github-implementation | (whole workflow) | nobody else reviews the work (L1) |
| openmath-orchestrator | (whole workflow) | nobody else reviews the work (L1) |
| systemic-investigation | diagnosis-delivery | `delivered` (L1 L5 L10) |
| workflow-design | (whole workflow) | nobody else reviews the work (L1) |
| workflow-design | evaluate | `complete` (L1 L5 L10) |

## C. The author still starts the reviewer

Closes it: these gates read the clerk's entry already. What remains: the author starts the reviewer (L2) and
hands over the request that the reviewer measures against (L9). The clerk starts the reviewer, and the
registry fetches the request from the issue or message that holds it.

Who: The registry and its forms. The program around the clerk has one owner at a time. Do not start a second version of it.

| Workflow | Gate | Result or file, with its laws |
| --- | --- | --- |
| mathematical-monograph | independent-review | `review` (L2 L9) |
| owner-sdd | audit-contribution | `review` (L2 L9) |
| research-plan | await-statement-review | `review` (L2 L9) |
| research-plan | await-design-review | `review` (L2 L9) |
| research-plan | await-spec-review | `review` (L2 L9) |
| research-plan | await-plan-review | `review` (L2 L9) |
| research-task | await-mathematical-delivery-review | `review` (L2) |
| research-task | await-result-review | `review` (L2) |
| research-task | await-delivery-review | `review` (L2) |
| source-transfer | independent-review | `review` (L2 L9) |
| systemic-investigation | await-causal-review | `review` (L2 L9) |
| writing | independent-review | `review` (L2 L9) |

## D. The end of another run, reported by the agent

Closes it: the program reads how the other run ended from that run's own record, by its run id. The agent
only names the run.

Who: A program step for each workflow. The record must be the registry's, so this comes after group A.

| Workflow | Gate | Result or file, with its laws |
| --- | --- | --- |
| decompose | plan-decomposition | `decomposed` (L4 L5 L10) |
| owner-sdd | await-decomposition | `decomposed` (L4 L5 L10) |
| research-task | await-plan | `revised` (L5 L10) |

## E. An exception or a permission that the one who gains from it takes

Closes it: another party decides it, or the program looks up the fact that allows it. For the routes of `intake`
that skip earlier stages, the program looks up whether the entry of the accepted earlier stage exists
for exactly the files on disk. For `retained`, the same: an unchanged file is not enough, because
it says nothing about who accepted it. For `implement`, the program looks up the owner's
authorization at the place that holds it.

Who: Program steps that read the register, so after group A.

| Workflow | Gate | Result or file, with its laws |
| --- | --- | --- |
| owner-sdd | intake | `plan` (L5 L15); `checklist` (L5 L15); `tasks` (L5 L15); `analyze` (L5 L15); `bug` (L5 L15); `research` (L5 L15); `design-source` (L5 L15); `source` (L5 L15); `diagnose` (L5 L15) |
| owner-sdd | authorization | `implement` (L5 L13) |
| research-plan | design | `retained` (L5 L15) |
| research-plan | specify | `retained` (L5 L15) |
| systemic-investigation | isolate-root-cause | `mechanical` (L5 L15); `diagnosis-only` (L5 L15) |

## F. A program step already looks at it, and the declaration says that none does

Closes it: someone other than the author of the definition reads the named step and decides whether it
observes the claim. If it does, the declaration is corrected, and the row becomes `unjudged` or leaves.
If it does not, the step is repaired first. The author of a definition does not make this correction,
because a row too many costs nothing and a wrong correction hides a breach.

Who: The independent review of the definition. No code.

| Workflow | Gate | Result or file, with its laws | Step that looks |
| --- | --- | --- | --- |
| coordinate-workstream | prepare-workflow | `prepared` (L5 L10) | use-workflow |
| coordinate-workstream | recover-capacity | `continue` (L5 L10) | check-uptake |
| coordinate-workstream | verify | `fulfilled` (L5 L10) | check-fulfilled |
| hourly-github-implementation | execute | `submitted` (L5 L10) | verify-publication |
| openmath-orchestrator | answer | `answered` (L5 L10) | check-answers |
| openmath-orchestrator | recover | `answered` (L5 L10) | compose |
| openmath-orchestrator | host-work | `recorded` (L5 L10) | check-host-work |
| research-plan | formalize-statement | `submitted` (L5 L10) | check-lean-statement |
| research-task | complete-mathematical-task | `submitted` (L5 L10) | verify-completion-proof, verify-mathematical-completion |
| research-task | complete-task | `submitted` (L5 L10) | verify-external-task-completion |
| systemic-investigation | intake | `recorded` (L5 L10) | bind-intake |
| systemic-investigation | commission-owner | `sealed` (L5 L10) | seal-commission |
| systemic-investigation | verify-enforcement | `verified` (L5 L10) | check-delivery |
| workflow-design | plan | `change` (L5 L10); `reuse` (L5 L10) | proposal |
| workflow-design | implement | `delivered` (L5 L10) | installed |

## G. A claim that a program can compute

Closes it: a step computes the fact and the agent no longer states it. The second table says how.

Who: Repair units, one for each line of the table. They do not need the clerk's forms.

| Workflow | Gate | Result or file, with its laws |
| --- | --- | --- |
| drive-agent | launch | `launched` (L5 L10) |
| drive-agent | await | `session_ended` (L5 L10) |
| hourly-github-implementation | execute | `delivery.json` (L18) |
| openmath-orchestrator | act | `acted` (L17) |
| owner-sdd | reproduce | `red_verified` (L5 L10); `red_committed` (L5 L10); `already_fixed` (L5 L10) |
| owner-sdd | execute | `executed` (L5 L10) |
| research-plan | design | `submitted` (L5 L10); `commits.txt` (L18) |
| research-plan | specify | `submitted` (L5 L10); `commits.txt` (L18) |
| research-plan | prepare-tasks | `submitted` (L5 L10); `commits.txt` (L18) |
| research-task | deliver-mathematical-obligations | `submitted` (L5 L10); `commits.txt` (L18) |
| research-task | execute-task | `submitted` (L5 L10); `commits.txt` (L18) |
| research-task | complete-mathematical-task | `commits.txt` (L18); `completion.txt` (L18) |
| research-task | complete-task | `completion.txt` (L18) |

| Claim | How the program computes it |
| --- | --- |
| `red_verified`, `red_committed`, `already_fixed` (`owner-sdd`, `reproduce`) | The agent submits the one test command. The program runs it: on the commit before the correction it must fail, and for `already_fixed` it must pass now. This is the comparison that `flow observe accepted` makes for a planned command, so extend that function and do not write a second one. |
| `submitted` with `commits.txt` (`research-plan`, `research-task`) | `flow review capture` records the starting revision. The program lists the commits from there to the candidate and no longer reads the file. Commits of other agents that are already on the remote's main are left out by that fact, and the reviewer sees which ones were left out. The function is `scopedCandidate` in `ResearchReview.lean`, which belongs to the program around the clerk: agree the change with its owner. |
| `completion.txt`, `delivery.json` | The program asks the remote whether the commit is on main, or which pull request has this head. `flow observe delivered` does the first. |
| `executed` (`owner-sdd`) | The program reads whether the list has an open unit left. The ticks count once the step that ran the unit's acceptance sets them. |
| `acted` (`openmath-orchestrator`) | The gate asks the agent to run one generated script. A shell step runs it, and the gate and the brief go. |
| `launched`, `session_ended` (`drive-agent`) | The program reads the worker engine's own log: that a first turn exists, and how the session ended. |

## H. A statement that no program observes

Closes it: the agent submits a form in its own name, and the review of the work reads it as a statement and
not as a fact. No step passes because the statement was made. Where the statement only says
"I have done this step", the gate can also lose the result and keep the file that the next step
checks.

Who: The forms, after group A. Do not write a check that only tests that a file exists.

| Workflow | Gate | Result or file, with its laws |
| --- | --- | --- |
| coordinate-workstream | act | `acted` (L5 L10) |
| disk-repair | attribute | `attributed` (L5 L10) |
| drive-agent | ground | `grounded` (L5 L10) |
| drive-agent | brief | `briefed` (L5 L10) |
| hourly-github-implementation | recover | `ready` (L5 L10) |
| hourly-github-implementation | prepare | `prepared` (L5 L10) |
| hourly-github-implementation | cleanup | `cleaned` (L5 L10) |
| mathematical-monograph | read-skills | `skills_read` (L5 L10) |
| mathematical-monograph | check-monograph | `converged` (L5 L10) |
| owner-sdd | product-ideation | `framed` (L5 L10) |
| owner-sdd | interaction-design | `proposed` (L5 L10) |
| owner-sdd | frame-research | `framed` (L5 L10) |
| owner-sdd | converge | `converged` (L5 L10) |
| research-plan | intake | `grounded` (L5 L10) |
| research-task | scout | `scouted` (L5 L10) |
| research-task | falsify | `no_counterexample` (L5 L10) |
| source-transfer | read-skills | `skills_read` (L5 L10) |
| source-transfer | read-source | `source_read` (L5 L10) |
| source-transfer | compare-source | `converged` (L5 L10) |
| workflow-design | frame | `framed` (L5 L10) |
| writing | read-skills | `skills_read` (L5 L10) |
| writing | read-source | `source_read` (L5 L10) |
| writing | compare | `converged` (L5 L10) |

## I. A file on the record that an agent writes

Closes it: the table [Records that agents write](../../docs/workflow-laws.md#records-that-agents-write) names for
each file what replaces it. The file goes when its last reader reads the entry of the registry or the
computed value. Notes that no step reads may stay files, and the brief then says that they are
notes.

Who: With the group that replaces the content: the forms, or a computation of group G.

| Workflow | Gate | Result or file, with its laws |
| --- | --- | --- |
| coordinate-workstream | ground | `request.md` (L18); `work.md` (L18) |
| coordinate-workstream | prepare-workflow | `work.md` (L18) |
| coordinate-workstream | act | `work.md` (L18) |
| coordinate-workstream | recover-capacity | `work.md` (L18) |
| coordinate-workstream | verify | `work.md` (L18) |
| decompose | plan-decomposition | `decomposition.md` (L18) |
| disk-repair | attribute | `stores.md` (L18) |
| disk-repair | correct | `stores.md` (L18) |
| drive-agent | ground | `request.md` (L18); `drive.md` (L18) |
| drive-agent | brief | `drive.md` (L18) |
| drive-agent | launch | `drive.md` (L18) |
| drive-agent | await | `supervise.md` (L18) |
| hourly-github-implementation | recover | `request.md` (L18); `work.md` (L18) |
| hourly-github-implementation | select | `assignment.json` (L18); `work.md` (L18) |
| hourly-github-implementation | reselect | `work.md` (L18) |
| hourly-github-implementation | prepare | `work.md` (L18) |
| hourly-github-implementation | cleanup | `work.md` (L18) |
| openmath-orchestrator | answer | `answers.json` (L18) |
| openmath-orchestrator | recover | `recover-answers.json` (L18) |
| openmath-orchestrator | host-work | `work.json` (L18) |
| owner-sdd | intake | `request.md` (L18); `intake.json` (L18) |
| owner-sdd | product-ideation | `product-design.md` (L18) |
| owner-sdd | interaction-design | `product-design.md` (L18) |
| owner-sdd | execute | `too-large-TASKS.md` (L18); `too-large-unit.md` (L18) |
| research-plan | formalize-statement | `premises.json` (L18) |
| research-plan | publish-statement | `proof.json` (L18) |
| research-plan | intake | `request.md` (L18) |
| research-plan | design | `work.md` (L18) |
| research-plan | specify | `work.md` (L18) |
| research-plan | prepare-tasks | `work.md` (L18) |
| research-task | scout | `scout.md` (L18) |
| research-task | falsify | `falsification.md` (L18) |
| research-task | solve-mathematical-task | `decomposition.json` (L18) |
| research-task | diagnose-attempt | `attempts.md` (L18) |
| research-task | deliver-mathematical-obligations | `work.md` (L18) |
| research-task | execute-task | `work.md` (L18) |
| research-task | deliver-task | `work.md` (L18) |
| systemic-investigation | intake | `intake.json` (L18); `request.md` (L18) |
| systemic-investigation | isolate-root-cause | `incident.json` (L18); `configuration.json` (L18); `claim.json` (L18); `owner.json` (L18); `causal-record.json` (L18); `diagnosis.json` (L18); `counterevidence.json` (L18) |
| systemic-investigation | commission-owner | `commission-input.json` (L18) |
| systemic-investigation | verify-enforcement | `delivery.json` (L18); `counterevidence.json` (L18) |
| workflow-design | frame | `request.md` (L18) |
| workflow-design | plan | `work.md` (L18) |
