# Invariants of the agent workflows

**Review status: this list has had no independent review.** No second reader has
searched the programs for missing invariants, and no second reader has checked the
marks. Do not read it as complete until that review is recorded here.

The full list is [invariants.tsv](invariants.tsv), one entry in each row. It was
derived from the source at `2a8371d1` and covers the 45 workflow definitions and each
program that they call. This page gives the counts, the entries to repair first, and
the method.

## Counts

<!-- counts -->
| Mark | Reason | Program entries | General entries | Law entries |
| --- | --- | --- | --- | --- |
| proved | A theorem states the whole entry about a function that the running program calls | 151 | 0 | 2 |
| open | false: a counterexample is given | 123 | 0 | 15 |
| open | not-stated: no theorem and no known counterexample | 608 | 40 | 8 |
| open | model only: the theorem is about a definition that no running program evaluates, or it has a hypothesis that the program does not test | 31 | 0 | 9 |
| open | part proved: a theorem about a running function covers only a part of the entry | 27 | 0 | 0 |
| open | assumption: a fact about the world outside the program, for which no check is proved | 75 | 0 | 4 |
| **Total** | | **1015** | **40** | **38** |

Together: 1093 entries, 153 proved, 940 open.

Entries that serve each law. An entry can serve several.

| Law | Entries | Proved | Of the open ones, false |
| --- | --- | --- | --- |
| L1 | 22 | 3 | 5 |
| L2 | 21 | 3 | 6 |
| L3 | 17 | 1 | 2 |
| L4 | 23 | 2 | 3 |
| L5 | 30 | 4 | 7 |
| L6 | 6 | 0 | 2 |
| L7 | 10 | 0 | 0 |
| L8 | 17 | 1 | 1 |
| L9 | 13 | 0 | 2 |
| L10 | 95 | 8 | 16 |
| L11 | 63 | 1 | 8 |
| L12 | 17 | 5 | 2 |
| L13 | 32 | 4 | 3 |
| L14 | 11 | 1 | 2 |
| L15 | 9 | 2 | 1 |
| L16 | 11 | 1 | 1 |
| L17 | 14 | 0 | 3 |
| L18 | 34 | 1 | 6 |
| none: correctness of one program | 769 | 125 | 84 |
<!-- end counts -->

- A **program entry** (`W1-001` to `W7-092`) is a property of one named program or one
  named record. Of these, 88 are the cells of the table "phase of a unit × event"
  for `owner-sdd` (`kind` = `cell`).
- A **general entry** (`C01` to `C40`) is the invariant that rules out one recorded
  failure class, for all programs. Each is open: for each one at least one program that
  runs is not covered by a theorem.

- A **law entry** (`L1-01` to `L18-06`, `kind` = `law`) states a law of
  [the workflows](../../docs/workflow-laws.md) for all of them, or a property of the clerk, the
  forms and the environments that the law needs. Section "The laws" of the
  [specification](spec.md) says how the other entries got their law.

The proved entries are about pure functions: the choice of a successor, the order
of a task graph, the reading of a record. None of them states what a run does to a
repository. No proved entry covers `bind`, `releaseUnit`, the commit step, the push step,
the start of a run, an interruption, or two runs at the same time.

## Entries by program and question

Each program was read with the same questions: what each guard refuses and what is
permitted afterwards (guard), who writes each variable (variable), what a second run does
at the same time (concurrent), what the environment supplies (external), what a claim in a
record shows (evidence), what ends each loop and wait (termination), and whether the writer
and the readers of a record agree on its format (format).

This table counts the first derivation. Later entries, whose ids end in a letter or which the
column `unit` names, are not in it.

| Program area | guard | variable | concurrent | external | evidence | termination | format | entries | proved |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Unit binding, commit and push (`flow stage`, `owner-sdd`) | 94 | 4 | 12 | 38 | 8 | 22 | 8 | 186 | 8 |
| Start, order, allocation and resume (`flow speckit`) | 90 | 20 | 27 | 7 | 12 | 13 | 10 | 179 | 8 |
| Research, proof and review (`flow review`, proof steps) | 22 | 11 | 7 | 15 | 29 | 10 | 11 | 105 | 2 |
| Mathematical research and writing (`flow research`) | 33 | 11 | 5 | 10 | 21 | 16 | 18 | 114 | 3 |
| OpenMath cycle and driver | 23 | 7 | 6 | 9 | 13 | 21 | 8 | 87 | 15 |
| Investigation, coordination, hourly, disk and cleanup workflows | 37 | 10 | 16 | 19 | 27 | 14 | 13 | 136 | 19 |
| Engine fork, generator, hooks and installation | 26 | 9 | 8 | 15 | 16 | 6 | 10 | 90 | 1 |
| Total | 325 | 72 | 81 | 113 | 126 | 102 | 78 | 897 | 56 |

## Ten findings that block runs or lose work

These were found while the list was made. "Run" means that the state was reproduced with
the program in a scratch repository; "read" means that it follows from the source and was
not executed.

1. **An interrupted commit step cannot be repeated** (W1-045, run). If the step
   `git-commit-execute` stops after `git commit` returned and before the engine records it,
   the repeated step refuses its own commit.
2. **Two runs in one checkout block each other's publication** (W1-059, read; W1-058, run).
   After the push of one run was refused, a commit of the other run changes local main, and
   the first run has no permitted way to publish.
3. **The register states that every stopped run has a reachable successor, and this is
   false** (W2-139, W2-047, W2-125, W2-135). The theorem is about a function from recorded
   actions to a state; it does not state that the program accepts the action. A blocked
   failed run and a run without a holder are counterexamples.
4. **The names of steps inside nested loops are read wrongly** (W2-043, W2-044, W2-142,
   functions run). For the engine's identifier `task-loop:execute:5` the reader returns `5`
   where the guard expects `execute`. A guard that selects by step name then does not apply.
5. **A planner's change to a unit that is already bound leaves no permitted action**
   (W1-034, read). Commit, release and bind each refuse, because the binding holds the
   former paths and the task list holds the new ones.
6. **The execute gate can open when no unfinished unit remains, and then no answer
   completes the step** (W1-036, read).
7. **A unit counts as landed while its commits are only on the local main branch** (W1-062,
   read). The push step is recorded as completed when it holds the push back.
8. **Two owners can hold the same unit**, in two worktrees, two clones or on two hosts
   (W2-101, W2-107, W2-113, W2-163, read). The lock and the records are local to one clone.
9. **One failed start stops a unit until a person writes a new acceptance comment**
   (W2-079, W2-010, read).
10. **The set of steps that deliver a unit is a literal list that omits `git-push-execute`**
    (W2-185, read). The order check uses the list in repositories without a native
    destination to recognize the run's own unit. Whether a run reaches the push step while
    its binding still exists is unknown.

## Further open entries with the most serious effect

- **Published work is repeated or a process survives its step.** After a stop of the
  engine, a shell step that already pushed is executed again (W7-005, read). A step that
  passed its time limit leaves its child processes running (W7-007, run with the same call
  form).
- **A review can be recorded or replaced by the side that is reviewed** (W3-019, run;
  W3-020, W3-021, W3-037). A plan can be published without an accepted review (W3-044).
- **Cleanup deletes work.** `home-clean` removes a full clone that holds an unpushed commit
  and a changed file (W6-131, W6-139, run in a sandbox). `reclaim` can remove a worktree
  without the lock of its run (W2-084).
- **One OpenMath message without a confirmed delivery stops its repository without a time
  limit** (W5-041, W5-042).
- **An old `flow` executable runs with new definitions** (W7-038, W7-045, run; W7-044,
  W7-048, W7-049).
- **One invalid return of a research agent stops its campaign**, and no action of the run
  permits a new attempt (W4-042, W4-046).
- **One session with an apostrophe in its record stops the wake of all others** (W6-079,
  parser run, the path to the exit read).

## The failure classes

The classes and their records are in [failure-classes.md](failure-classes.md). The
invariant of each class is the entry with the same identifier in the list.

| Class | Failure | Mark | Open entries of the same kind |
| --- | --- | --- | --- |
| C01 | no permitted next step | open | W1-034, W1-036, W2-139, W4-046, W6-002 |
| C02 | a prescribed action voids an acceptance that later steps need | open | W3-010, W3-011, W4-024, W4-025 |
| C03 | the order check counts the run's own unit | open | W1-022, W2-147 |
| C04 | completion recorded without the effect | open | W1-051, W1-062, W1-076, W6-056, W6-123 |
| C05 | a failed or stale observation decides | open | W5-043, W5-087, W4-021 |
| C06 | a wait that nothing ends | open | W5-041, W5-042, W5-048, W5-083, W6-009 |
| C07 | a holder without a bound | open | W5-073, W6-076, W1-095 |
| C08 | a loop without a decreasing measure | open | W5-044, W7-010, W5-017 |
| C09 | a remedy suppressed by its own stale record | open | W5-006, W6-096 |
| C10 | work and run records do not match one to one | open | W1-022, W2-101, W2-107, W2-113, W2-163 |
| C11 | one failure stops independent work | open | W5-009, W5-087, W6-079 |
| C12 | concurrent runs interfere | open | W1-059, W7-092, W7-060 |
| C13 | a stopped or duplicate controller acts | open | W5-071, W5-067, W7-003 |
| C14 | a stop between an effect and its record | open | W1-045, W1-061, W4-007, W4-017, W7-005 |
| C15 | a record is lost with its checkout or container | open | W2-107, W2-113, W5-001 |
| C16 | evidence bound to a different object | open | W3-015, W4-037, W4-038, W6-068, W6-103 |
| C17 | a role acts outside its boundary | open | W3-019, W3-020, W3-021, W3-037, W4-012, W4-013 |
| C18 | a claim without retained evidence | open | W3-070, W5-007, W6-067 |
| C19 | a guard that some route avoids | open | W3-014, W3-044, W7-058, W7-078 |
| C20 | a rule that only prose states | open | W6-003, W6-004, W6-012, W4-105 |
| C21 | a condition checked after the work it should admit | open | W3-005, W7-071, W2-082 |
| C22 | the host cannot run the step | open | W5-077, W6-132, W7-046 |
| C23 | a fixed limit refuses or stops an operation that fits | open | W7-007, W7-017, W7-076 |
| C24 | cost not bounded by the work | open | W4-115, W4-051 |
| C25 | a written list misses a member | open | W1-090, W2-044, W2-142 |
| C26 | two sides of one interface disagree | open | W1-009, W1-087, W2-141, W5-033, W4-093, W4-094 |
| C27 | the running code is not origin main | open | W7-038, W7-044, W7-045 |
| C28 | a frozen run against a changed program | open | W4-025, W7-030, W2-092 |
| C29 | selection differs from the declared order or starves work | open | W2-082, W2-147, W5-009, W5-013 |
| C30 | a need recorded as a wait instead of a task | open | W2-165, W5-009 |
| C31 | a dependency in another repository that the records cannot state | open | W1-087, W2-141 |
| C32 | installation refuses a valid delivery | open | W7-049, W7-060 |
| C33 | the closure gate reopens a delivered fix | open | W2-084, W6-112 |
| C34 | cleanup frees nothing | open | W6-056, W6-123 |
| C35 | cleanup destroys work or data in use | open | W6-131, W6-139, W6-151, W2-084 |
| C36 | the check suite cannot pass on main | open | W7-036, W7-035 |
| C37 | a regression test that misses the failing case | open | W6-068 |
| C38 | a test reaches production state | open | none identified |
| C39 | a proof about a model that the program does not run | open | W2-139, W2-140, W4-097 |
| C40 | a refusal names the wrong cause or route | open | W1-034, W4-030, W6-023, W6-024, W6-061 |

## Proved entries

Each theorem was read against the text of its entry, and each function in its statement was
looked up in the call closure of the `flow` subcommands. W7-037 is about the generator of the
definitions, which runs when definitions are generated and not when a workflow runs.

- W1-004 (flow investigation seal): For all order, claim, remote: unsealable order remote = none and claim.workflow = text(order.repair_workflow) imply delivered order claim remote = true.
- W1-006 (flow stage requireCommission): For all place, resolved, order, claim: admits = true implies order.repair_workflow = claim.workflow, order.enforcement = "pending", resolved = place.checkout, and delivered order claim place.remote = true.
- W1-014 (flow stage bind|validate-tasks): For all text, found: milestones text = ok found implies for every milestone in found the sum of its units' declared budgets is at most 48 hours.
- W1-026 (flow stage commit at git-commit-write-tasks): If refusal s.checks = none then: the ids after the split are previous[0..start) ++ added ++ previous[start+|replaced|..); every added task is incomplete; every replaced id's acceptance is carried; every added id is in the reviewed decomposition.
- W1-068 (git commit hook: ai-review-ci repo-hooks/pre-commit -> scripts/check_open_run.py -> git-stage.py guard-commit -> flow stage guard-commit): For all path lists: ownPaths false paths = true implies every path starts with `spec-kit/workflows/`.
- W1-082 (flow tasks): For all kind, nodes, edges: sorted kind nodes edges = ok implies no node has a path to itself along edges.
- W1-083 (flow tasks): Every unit in `offered head edges complete units` starts with the task `head`, head is some, and the unit has no incomplete prerequisite.
- W1-085 (flow tasks): publication lists issue task = published implies some list names the issue and has the task's box checked.
- W2-149 (flow speckit advance|next): If guardedStep(workflow, step) is true then stepTail(step) is in the guarded list of the workflow.
- W2-150 (flow speckit advance at execute): If completion(listed, mine, owned) = executed then every task that is in listed and in mine is in owned.
- W2-151 (flow speckit advance --decomposition): If continues(run, result, state) then the decomposition run is completed and its inputs.parent_run is run.
- W2-152 (flow speckit start|advance): If leading(pending, expected) then pending and expected have the same head and pending = expected ++ rest.
- W2-153 (flow speckit start --supersede of a completed prose run / publishLanes): If correctionExact(order, workflow, unit, predecessor) then the unit parses as a feature unit with an artifact.
- W2-154 (flow speckit start --supersede): aborted → supersede; failed ∧ exhaustion → supersede; status ∈ {paused, failed, aborted} → path ∈ {supersede, resume, unblock}.
- W2-155 (flow monitor holds|stall): Nine theorems: a held state is not moving; a hold younger than the limit is not dead; a held, unanswered hold is dead exactly when older than the limit; an answer is a moving remedy lane within the limit; answers expire; dead stays dead; a stopped remedy does not answer; a moving lane is not dead; an unchanged hold over `count` records is reported.
- W2-156 (flow lanes): If snapshot returns ok then fleet is an array and listed is an array.
- W3-023 (flow review review-issue / consume): routed [] routes = accepted; and for a non-empty findings list routed is not accepted unless some policy's on_fail is the string accepted.
- W3-083 (flow research): A path that is a member of the root list is inside; a scope name accepted by scopeChars has length 1..160.
- W4-002 (flow research packet / decision): For all used, limit: remaining(used,limit) = 0 iff available(used,limit) = false.
- W4-010 (flow research context examinations / allowed; flow research check / packet): Every element of blindKinds is an element of openKinds, and subjectKinds.dropLast ends before statement_surface (list facts used by examinations and permitted).
- W4-111 (flow research context route): halted v = true implies v.action = stop or v.action = none.
- W5-004 (flow account-cycle): If Cycle.conclude advanced input = ok record, then Cycle.account input = ok record and (advanced = true or some row of record is a delivered or performed outcome whose evidence does not say moved=false, or a paused outcome of kind owner_pause or pause).
- W5-005 (flow account-cycle): If Cycle.account input = ok record then there are subjects and returns with Cycle.collect input = ok (subjects, returns, record), the decision keys are pairwise distinct, the subjects of the returns are a permutation of the decisions, and every decision has a return whose outcome is one the action allows (send/start/new: delivered or unresolved; recover: delivered or paused; work: performed or obstacle; wait: paused) with non-blank evidence and non-blank owner.
- W5-010 (flow orchestrator stop): A chat is stopped by the step only if its row in the agent list has a truthy `archived`, and every such row's chat is in the stop list.
- W5-021 (flow orchestrator decide): If the list of unreserved monitor findings is non-empty, the plan contains the decision (monitor, monitorNeed findings), and every other decision of the plan is kept.
- W5-023 (flow lanes): The snapshot entry of one project depends only on the readings of that project's own files: if two reading functions agree on the listed files, the entry is the same.
- W5-024 (flow lanes): If any required file of a project failed to read, every required datum of that project is null in the snapshot.
- W5-027 (flow orchestrator snapshot): The snapshot step writes openmath-lanes.json exactly when it is absent and allocations.json exactly when it is absent.
- W5-030 (flow orchestrator decide): Recovery.authorized h s b q l p holds exactly when h is non-empty, s = h, and b, q, l and p are all false.
- W5-036 (flow orchestrator collect): No question is asked about a lane whose holder is busy.
- W5-037 (flow orchestrator answers): If validate questions answers = [], then every question's judgement is empty (applicable questions have an object with exactly value and evidence, a value of the question's type and a non-blank evidence; inapplicable questions are unanswered) and every answer names a question of this cycle.
- W5-045 (flow orchestrator receipts): A provider result reconciles a ticket only if its outcome is done with evidence, its provider_result repeats the ticket's cycle, key, repository and command hash, agrees on the message id when the ticket has one, and is a delivered confirmation for the ticket's chat reference.
- W5-055 (flow orchestrator compose): If the outcome for a hold is prepare or recover, then the hold is settled, not paused, fits, the meter is not limited, it is not already served and not the same as before; a recover of a blocked hold needs the prerequisite available (and a resumable run for research); a recover is never issued when a delivery already exists; an unsettled hold yields uncertain.
- W5-064 (flow driver wake): If meterResult returns ok, the meter has a capture time, and now minus that time is at least 0 and less than the freshness window.
- W5-066 (flow driver drain): If drained returns ok, every listed session is a known member of the census and is quiet (it has an idle time not earlier than its busy time).
- W5-081 (flow orchestrator decide): The owner table has exactly the route names of Collect.routes as keys, in order; every field of a waiting decision's subject is one of the listed identifiers.
- W6-059 (flow investigation observe): A claim that is not a permission_admitted_action never yields a mechanical match.
- W6-062 (flow investigation assess): The review run named in the receipt differs from the investigation run.
- W6-064 (flow investigation seal): An adverse assessment in the run directory prevents sealing.
- W6-083 (flow reap assert-migrated): The decision enable-general-timer is not given when the unowned source edits are not preserved.
- W6-084 (flow reap): An inventory classified as paused is not classified as actionable.
- W6-090 (flow design): The studied feature path starts with specs/.
- W6-098 (flow coordinate outcome): Every key reported stuck has an identical measured entry in the latest and the previous wake; a single wake reports none.
- W6-099 (flow coordinate outcome): idle holds only if both wakes were unfulfilled and every checkable line of the later wake is in the earlier one; a wake with a new line is not idle.
- W6-100 (flow coordinate capacity): A ready allocation that was started is not counted as open.
- W6-101 (flow coordinate uptake): The owner computed for an evidence path is a prefix of the path that ends in .specify/workflows/runs/ID.
- W6-102 (flow coordinate fulfilled): established = true only if work.md has at least one Evidence line and no line has a fault.
- W6-109 (flow hourly bind): A binding is produced only if every bind check holds: repository and target repositories writable, issue OPEN, target PRs OPEN, and for fresh work no existing PR and no open PR that closes the issue.
- W6-110 (flow hourly verify): verified = true only if the PR is open and not a draft, its head and the remote branch equal the receipt's commit, the base is the bound base and it has changed files; a bound existing PR is the one delivered; an existing non-draft PR has a new head.
- W6-111 (flow hourly verify): verified = true only if the checkout exists, its HEAD is the receipt's commit, no tracked change is left, and every listed native run is completed and of an owning workflow.
- W6-113 (flow hourly verify): An accepted URL is exactly the canonical rendering of its repository and number, number non-zero.
- W6-119 (flow disk floor / measure): met u p = not (due u p 0), and any non-zero copy count makes due true.
- W6-120 (flow disk empty): empty acts only on a path whose parent is the trash root and only if neither path nor root is a symlink.
- W6-121 (flow disk compilers): If kept returns none, every project that had a working pinned compiler before has the identical record after.
- W6-155 (Contract.admitted): An admitted commission does not name `review` as its repair workflow.
- W7-037 (flow workflows generate|check|verify): `permitted false changed = none` implies `changed = []`; `drifts found wanted = false` implies `found = some wanted`.

## How the marks were set

- An entry is **proved** only if one theorem, or a set of theorems named in the entry, states
  the whole entry, its subject is a function that a `flow` subcommand calls, and the program
  tests each hypothesis. A theorem that states less leaves the entry open as "part proved";
  the entry names the theorem.
- An entry is **false** if a reachable state contradicts it. The column `evidence` states
  whether the state was executed or read. A counterexample that was only read can be wrong.
- The program entries were derived by reading the source by program area, then merged. The
  column `merged_from` names the entries that an entry replaced. Pairs with a similar
  statement were compared; pairs in different areas can still overlap, mainly between the
  refusals of the Git hooks (W1, W7) and between the refusals of the engine driver (W2, W7).
  The counts are therefore not counts of independent proof obligations.
- Eight entries were removed because they stated no property: W5-003, W6-089, W6-108,
  W6-118, W6-130, W6-138, W6-145 and W6-150.

## Units of work

[tasks.md](tasks.md) holds the units, and `records/units/` holds one record for each. The
column `unit` of the list names the unit of an entry. A record needs no other context than
the files that it names. There are four kinds:

- **proof**: prove a statement that is fixed in `Goals.lean`, about a function that runs.
- **repair**: make a computed example hold for which the present program fails.
- **extraction**: move one decision out of an IO function into a pure function with a given
  signature, so that a theorem can be about it.
- **review**: read one program without its author's list in mind, and report the properties
  that the list does not have.

A record is the whole assignment of an agent that knows nothing else about this repository, so a
fact that the record leaves out costs a complete round: writing, testing and refusing. The first
units showed two such facts. Every record says both:

- **The version of Lean, by the file that pins it.** The writer of T001 had no Lean of the pinned
  version and could not tell a missing program from a wrong proof. The section "Check" names the
  `lean-toolchain` file, the version, and the command that shows which one is installed.
- **A helper is a private theorem or lemma, never a `def`.** The record of T003 introduced a word
  ("keyed") for a property, the writer made it a `private def`, and the check refused the unit. The
  check refuses new definitions because one can shadow a name in the fixed statement. When a hint
  uses an abbreviation, the record therefore gives the formula to write out in each lemma. When a
  proof really needs a new definition, the author of the record puts it into `Goals.lean` or
  `Facts.lean`, where it is reviewed with the statement.

An entry that is a large property has parts: `W5-032a` to `W5-032c` are parts of `W5-032`.
The entry `W5-032` stays open until its own statement is proved from them.

## What is not done

Most open entries have no unit yet. The independent search for missing invariants has one
unit (T008, for `Decide.lean`); the other programs have none yet.
