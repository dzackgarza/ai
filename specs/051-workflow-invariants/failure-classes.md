# Recorded workflow failures, by class

Each class has one invariant that rules it out. The invariant is a statement about
the program that runs, `flow`, and the state that it reads: the run directory, the
task list at `HEAD`, local main, remote main, the lease files and the processes.
[spec.md](spec.md) defines the proof statuses.

Sources: the issues of this repository, its specifications and commits, retained
run records, and the issues and debt files of `ai-review-ci`, `cas-dsl`,
`lean-categories` and `lean-cas-dsl-leaf-contracts`, read on 2026-12-24 at
`2a8371d1`. [failure-records.tsv](failure-records.tsv) holds one line for each
record. A record is an event as its source states it; the events were not
reproduced. One event that two sources report has two records in at least eleven
cases. The class of a record is a judgement from its recorded mechanism.

The column "Returned" states the strongest recorded case:

- "after Lean": the class occurred again after a theorem, a register row or a Lean
  port was recorded for the program in question, or that Lean change caused it;
- "after a repair": it occurred again after a commit that was stated as its repair;
- "not established": no source records a return.

40 classes; 20 returned after Lean, 16 after a repair, 4 not established.

| Class | Failure | Records | First | Last | Returned |
| --- | --- | ---: | --- | --- | --- |
| [C01](#c01) | no permitted next step | 108 | 2026-06-10 | 2026-12-24 | after Lean |
| [C04](#c04) | completion recorded without the effect | 54 | 2026-06-09 | 2026-12-24 | after Lean |
| [C06](#c06) | a wait that nothing ends | 40 | 2026-09-23 | 2026-12-24 | after Lean |
| [C22](#c22) | the host cannot run the step | 40 | 2026-11-25 | 2026-12-24 | after Lean |
| [C25](#c25) | a written list misses a member | 30 | 2026-05-18 | 2026-12-24 | after Lean |
| [C11](#c11) | one failure stops independent work | 27 | 2026-12-08 | 2026-12-24 | after Lean |
| [C12](#c12) | concurrent runs interfere | 27 | 2026-06-22 | 2026-12-24 | after Lean |
| [C27](#c27) | the running code is not origin main | 24 | 2026-12-09 | 2026-12-24 | after Lean |
| [C23](#c23) | a fixed limit refuses or stops an operation that fits | 22 | 2026-12-04 | 2026-12-24 | after Lean |
| [C09](#c09) | a remedy suppressed by its own stale record | 19 | 2026-12-09 | 2026-12-24 | after Lean |
| [C36](#c36) | the check suite cannot pass on main | 16 | 2026-12-08 | 2026-12-24 | after Lean |
| [C37](#c37) | a regression test that misses the failing case | 16 | 2026-12 | 2026-12-24 | after Lean |
| [C29](#c29) | selection differs from the declared order or starves work | 15 | 2026-12-10 | 2026-12-24 | after Lean |
| [C28](#c28) | a frozen run against a changed program | 14 | 2026-12-09 | 2026-12-24 | after Lean |
| [C31](#c31) | a dependency in another repository that the records cannot state | 14 | 2026-12 | 2026-12-24 | after Lean |
| [C13](#c13) | a stopped or duplicate controller acts | 13 | 2026-12-10 | 2026-12-24 | after Lean |
| [C34](#c34) | cleanup frees nothing | 13 | 2026-11-27 | 2026-12-24 | after Lean |
| [C03](#c03) | the order check counts the run's own unit | 11 | 2026-12-23 | 2026-12-24 | after Lean |
| [C39](#c39) | a proof about a model that the program does not run | 11 | 2026-12-16 | 2026-12-24 | after Lean |
| [C02](#c02) | a prescribed action voids an acceptance that later steps need | 10 | 2026-12-11 | 2026-12-24 | after Lean |
| [C20](#c20) | a rule that only prose states | 34 | 2026-06-13 | 2026-12-24 | after a repair |
| [C10](#c10) | work and run records do not match one to one | 28 | 2026-06-23 | 2026-12-24 | after a repair |
| [C33](#c33) | the closure gate reopens a delivered fix | 28 | 2026-12-13 | 2026-12-24 | after a repair |
| [C16](#c16) | evidence bound to a different object | 25 | 2026-07-12 | 2026-12-24 | after a repair |
| [C08](#c08) | a loop without a decreasing measure | 22 | 2026-06-07 | 2026-12-24 | after a repair |
| [C05](#c05) | a failed or stale observation decides | 20 | 2026-06-10 | 2026-12-23 | after a repair |
| [C17](#c17) | a role acts outside its boundary | 20 | 2026-12-01 | 2026-12-23 | after a repair |
| [C26](#c26) | two sides of one interface disagree | 18 | 2026-07-02 | 2026-12-24 | after a repair |
| [C30](#c30) | a need recorded as a wait instead of a task | 16 | 2026-06-18 | 2026-12-20 | after a repair |
| [C07](#c07) | a holder without a bound | 15 | 2026-06-23 | 2026-12-23 | after a repair |
| [C32](#c32) | installation refuses a valid delivery | 15 | 2026-12-15 | 2026-12-24 | after a repair |
| [C40](#c40) | a refusal names the wrong cause or route | 14 | 2026-12-10 | 2026-12-24 | after a repair |
| [C21](#c21) | a condition checked after the work it should admit | 12 | 2026-12-04 | 2026-12-24 | after a repair |
| [C19](#c19) | a guard that some route avoids | 11 | 2026-09-29 | 2026-12-24 | after a repair |
| [C24](#c24) | cost not bounded by the work | 7 | 2026-06-23 | 2026-12-23 | after a repair |
| [C35](#c35) | cleanup destroys work or data in use | 3 | 2026-12-23 | 2026-12-24 | after a repair |
| [C18](#c18) | a claim without retained evidence | 18 | 2026-12-02 | 2026-12-24 | not established |
| [C15](#c15) | a record is lost with its checkout or container | 10 | 2026-12-04 | 2026-12-24 | not established |
| [C14](#c14) | a stop between an effect and its record | 4 | 2026-12-09 | 2026-12-23 | not established |
| [C38](#c38) | a test reaches production state | 4 | 2026-12-16 | 2026-12-23 | not established |

<a id="c01"></a>

## C01: no permitted next step

**Invariant.** For every reachable state `(run, plan at HEAD, local main, remote main)` whose run is not `completed`, the set of actions that the program accepts is not empty, and it contains an action that lowers the distance to `completed` or to an admitted successor. Reachable includes every state that a refusal, a planner commit, a commit of another run, a returned review, or a stop between two writes of one step leaves. Each refusal names an action that the same state accepts.

**Record.** 108 records, 2026-06-10 to 2026-12-24. After the first formalization (`a8f1786c`, `ea91b98b`, 2026-12-20): `3cbe9a2a`, `9d75de5d`, `747c4ee8`, `e1abf1a4`, `c122d357` (12-23), #193, #196, #202, #203, #205. After the Lean port of `Stage` (`90b390a7`): `ac2bae33`, `8876e8fa`. After row 102 (`c688e8e5`): #210, filed 31 minutes after the release route `8876e8fa`.

<a id="c04"></a>

## C04: completion recorded without the effect

**Invariant.** A step enters `completed` only if the postcondition of its effect was read after the effect: the commit is in local main, the published commit is in remote main, the message is in the receiver's log, the run directory exists, the free bytes rose. A step without an effect returns a result distinct from `completed` that no later step accepts in its place. A gate with a selected check that gave no result is failed.

**Record.** 54 records, 2026-06-09 to 2026-12-24. After register row 71 (12-20): #178 second case, empty repair checkpoint and no-op push (12-23), #203 `skipped` checkpoints, #208 (12-24). Row 101 was corrected on the day it was added.

<a id="c06"></a>

## C06: a wait that nothing ends

**Invariant.** Every state `waiting(e)` names the event `e`, a live producer of `e`, and a bound. If the producer ends without `e`, or the bound passes, the item returns to dispatch without a message from a person. A `wait` decision has no effect.

**Record.** 40 records, 2026-09-23 to 2026-12-24. `a94a61e9` (12-09), `38ef992a` (12-13), `bc7037d5` (12-19). After rows 34 and 41 (12-20): #199, a lost timer (12-23), and seven runs paused on a run that is failed or was never started.

<a id="c22"></a>

## C22: the host cannot run the step

**Invariant.** Admission of a step on host `h` tests that every program, credential, transport and allowance that the step names is present for the executing account on `h`. Absence gives an installation action or another host, never a started run that then fails.

**Record.** 40 records, 2026-11-25 to 2026-12-24. `13b536bf` (12-10), `a01f0f23` (12-16), `5735f6ab` (12-19). Caused by the port: `f3f2cfdf`, `c06c9077`, `cc33ad39` (12-23, 12-24). Transport: #180, #198, #207.

<a id="c25"></a>

## C25: a written list misses a member

**Invariant.** Every set that a guard tests by name equals the set derived from its source (step graph, commit, tree, enum). The build proves the equality or the guard uses the derived set.

**Record.** 30 records, 2026-05-18 to 2026-12-24. Install list: seven repairs from `523f05dd` (12-16) to `352d826b` (12-20); rows 74 and 115; on 12-24 the list named a deleted file. Other lists: `5cb46f12`, `c0683c3f` (12-23), `d69c655e` (12-24). `deliveringSteps`, the exhaustion steps and the exclusions of `planCheck` are lists of the same form.

<a id="c11"></a>

## C11: one failure stops independent work

**Invariant.** For items `a ≠ b` of one cycle, the decision for `b` does not depend on whether the observation or the action for `a` succeeded. A preflight failure stops only the items that need the failed resource, and its second identical occurrence starts a repair.

**Record.** 27 records, 2026-12-08 to 2026-12-24. `ca8ac3c8`, `8fabea02` (12-09), `9bc590d0`, `0efce1a0`, `acc3ea3d`, `50794e52` (12-19). After rows 87, 89, 90, 91 and 94 (12-20): 182 wakes stopped at one preflight call.

<a id="c12"></a>

## C12: concurrent runs interfere

**Invariant.** For runs `A ≠ B` with bound units in one checkout: `paths(A) ∩ paths(B) = ∅`; the commit of `A` changes exactly `paths(A)`; index, `HEAD` and local main have one writer from staging to publication; a refused publication of `B` leaves `A` able to publish.

**Record.** 27 records, 2026-06-22 to 2026-12-24. `5bef57ca`, `53bbe6d7`, `6e41adee`, `03a31be5` (12-05 to 12-14), then three cases on 12-24.

<a id="c27"></a>

## C27: the running code is not origin main

**Invariant.** Each step records the source revision of the binary that decided it. That revision is an ancestor of remote main, its tree is clean, and its age relative to remote main is within a stated bound. A step whose binary fails one of these tests does not decide.

**Record.** 24 records, 2026-12-09 to 2026-12-24. `70423397`, `e3749f8c`, `d8367600` (12-16, each repairs the one before), `50794e52` (12-19). After the formalization: `de165ab9` (production 52 commits behind, 12-20 to 12-23), `4e7cdd23` (edited guard in a running checkout).

<a id="c23"></a>

## C23: a fixed limit refuses or stops an operation that fits

**Invariant.** A limit on time or space is a function of the measured need of the operation, read from the current program. Its expiry leaves the run in a state that accepts the same action again, and no process of the expired operation is alive.

**Record.** 22 records, 2026-12-04 to 2026-12-24. `baa58c62` (12-04), `c045f03f` (12-09), `0f4fb381` (12-18, push only), then the inventory timeout that failed 182 wakes (12-20 to 12-22), `3aa4afb6` (12-23, install step), #199. Rows 22, 83 and 86 do not state it.

<a id="c09"></a>

## C09: a remedy suppressed by its own stale record

**Invariant.** For a hold `h` and a remedy `m`: `m` suppresses a new remedy or the report of `h` only if `m` has a live holder and `m` advanced within its bound. `blocked`, `failed`, `exhausted`, `paused` and `stopped` never suppress.

**Record.** 19 records, 2026-12-09 to 2026-12-24. `585ed2b9` (12-09), a hold open 12-12 to 12-16, `e014ece4` (12-16). After the theorems of `Monitor.lean` (`83d3236f`, 12-24): `f80ebfe9`, `c688e8e5`, `cb3507d6`, `f7ec689e`, all on the same day.

<a id="c36"></a>

## C36: the check suite cannot pass on main

**Invariant.** For every commit `c` of main: the test command of `c` exits 0 in a clean container that holds only what the repository provisions, and the release record of `c` matches the sources of `c`.

**Record.** 16 records, 2026-12-08 to 2026-12-24. Two allocation cases were red from `ea91b98b` (12-20) until `c315e624` (12-24); a recovery case until `7d7194f9`. The port broke the suite three times (`c0c8e61d`, `9a9d20d4`, `116d837b`). `e9b1b32c` could not install itself until `2a8371d1`.

<a id="c37"></a>

## C37: a regression test that misses the failing case

**Invariant.** The regression of a failure runs the recorded input: the same scope form, step, enrolment and record contents. It fails on the revision before the repair.

**Record.** 16 records, 2026-12 to 2026-12-24. #170 (12-17), #167, #180 (12-18), then #193 (the regression used another scope form than the reported case, 12-23) and #202 (12-24).

<a id="c29"></a>

## C29: selection differs from the declared order or starves work

**Invariant.** The unit that `start` or `allocate` returns is the least element, in the declared order, of the units that are ready, unowned and permitted to the asking agent class. Every such unit is returned after a bounded number of cycles in which a holder is free.

**Record.** 15 records, 2026-12-10 to 2026-12-24. `3f28203b`, `a205c293` (12-10), `bc39a9ea` reversed by `ea91b98b` (12-20). After the port of the allocator (`493a7ffd`): `e9b1b32c` (12-24, frontier unit offered to a weaker agent).

<a id="c28"></a>

## C28: a frozen run against a changed program

**Invariant.** For every unfinished run `r` with frozen definition `d` and every published program revision `p`: each command, path and argument form in `d` is accepted by `p`, `p` reads every record format that `r` holds, and the budgets of `p` apply; otherwise `p` admits a successor of `r` that carries its accepted evidence.

**Record.** 14 records, 2026-12-09 to 2026-12-24. Caused by the port: `f922da47` deleted a script that eight frozen runs call; repair `e7a77a81` (12-23). Runs frozen before `0f4fb381` keep the 300 s budget. Row 62 did not cover it.

<a id="c31"></a>

## C31: a dependency in another repository that the records cannot state

**Invariant.** Readiness of a task with a prerequisite `R#N:T` is a function of the box of `T` on the published main of `R`, for every command that reads readiness (`start`, `allocate`, `bind`, `list`).

**Record.** 14 records, 2026-12 to 2026-12-24. #161 (12-16), #164 (12-17), `05d4145f` (12-18). After the formalization, #203 and two runs on 12-24; `cf78a0c1` covers `bind`; `start` and evidence were not covered.

<a id="c13"></a>

## C13: a stopped or duplicate controller acts

**Invariant.** At each time at most one controller holds the lease of a host and cycle. Every action of a controller tests the lease in the same transaction as its effect. After the lease passes, no descendant process or generated script of the former holder has an effect.

**Record.** 13 records, 2026-12-10 to 2026-12-24. `b7508191` replaced the same day by `16a97ab3` (12-10), `2187bdb3` (12-19), `9a863251` (12-20). After the Lean port of `Driver` (`7b8ba2f9`, theorem `allowed_declared`): `360cd269` (12-24), a second driver replaced the cycle of the first.

<a id="c34"></a>

## C34: cleanup frees nothing

**Invariant.** A cleanup step is accepted only if the free bytes of the filesystem that was short are higher after the step, measured on that filesystem; a pass that frees nothing takes a different action in the next pass.

**Record.** 13 records, 2026-11-27 to 2026-12-24. Eight repairs from 11-27 to 12-08, `4978d528`, `ac6a2ec2` (the repair removed 51 GiB in use), `6f4b2014` (12-16), `3c9aad46` (12-20). After row 25: #200 (12-23).

<a id="c03"></a>

## C03: the order check counts the run's own unit

**Invariant.** For every step from bind to delivery and every scope form (feature, exact tasks, scope from a commission): `order-check(plan, run)` = `order-check(plan with the tasks of the run's bound, landed and returned units unticked, run)`. The step's name does not occur in the decision.

**Record.** 11 records, 2026-12-23 to 2026-12-24. The rule came with the formalization `ea91b98b`. Failures after it: `2410580b`, `0cd4504a` (12-23, 16 minutes apart), #194. After `Stage.preparation_delivers` and row 104 (`c688e8e5`): #194 second case, #204 (three cases).

<a id="c39"></a>

## C39: a proof about a model that the program does not run

**Invariant.** Every theorem that the register cites for a workflow property has as its subject a function in the call closure of the `flow` subcommand that decides the property, and each hypothesis of the theorem is tested by that program before the decision.

**Record.** 11 records, 2026-12-16 to 2026-12-24. Analysis in #158 (12-22): 13 of 325 decisions matched. After the port: acceptance review of 12-24 (#158), theorems about a text (`5918477e`), rows 15 and 62 marked open (`268c847c`).

<a id="c02"></a>

## C02: a prescribed action voids an acceptance that later steps need

**Invariant.** For every accepted record `a` and every action `x` that a definition, a brief or the runbook prescribes while `a` is needed: `valid(a)` before `x` implies `valid(a)` after `x`. A record is voided only by a change of the content that it accepts.

**Record.** 10 records, 2026-12-11 to 2026-12-24. `ca99e713` (12-19: the repair of the day before removed a record that an open run needed). After row 20: ai#209 (12-24), where the debt row that the runbook prescribes voids the approved plan; merge commits and plan-prescribed Git operations on the same day.

<a id="c20"></a>

## C20: a rule that only prose states

**Invariant.** Every rule on which a workflow transition depends is a test of the program at that transition. The value that selects a branch is computed from typed facts; no branch depends on free text of an agent.

**Record.** 34 records, 2026-06-13 to 2026-12-24. `55d14e39`, `057c1afa` (12-17), new cases on 12-18, #206 (12-24): the repair of each was more text.

<a id="c10"></a>

## C10: work and run records do not match one to one

**Invariant.** For each work unit there is at most one unfinished run over all checkouts and hosts. `start` returns run `r` only if `r` is unfinished and its frozen request, commission and task scope equal the request. When the unit lands by another route, `r` is closed with that successor in the same transition.

**Record.** 28 records, 2026-06-23 to 2026-12-24. `013bde04` (12-04), `520b96d0`, `98f35ac2`, `16a97ab3`, `400e47aa`, `43f8a292`, `3e1801c6` (12-18), `ca99e713` (12-19: the repair of the day before broke open runs). #177 came three hours after the repair of #172.

<a id="c33"></a>

## C33: the closure gate reopens a delivered fix

**Invariant.** An issue is closed if and only if each acceptance item has its evidence at a published revision. The gate names each missing item in one answer, and an unchanged issue is not reopened.

**Record.** 28 records, 2026-12-13 to 2026-12-24. 25 reopen events on 23 issues between 12-17 and 12-24. No repair is recorded.

<a id="c16"></a>

## C16: evidence bound to a different object

**Invariant.** A consumer accepts evidence `v` for object `o` only if the digest, repository, unit, run, round and revision in `v` equal those of `o` at the time of the decision.

**Record.** 25 records, 2026-07-12 to 2026-12-24. `9c7eb394` (12-03), `c416907f` (12-07), `e8e36900` (12-14), `493ac13e` (12-18), `feba9430`, `54782cee` (12-20).

<a id="c08"></a>

## C08: a loop without a decreasing measure

**Invariant.** Each loop has a natural number that every pass lowers, kept in the run record and not reset by a verdict or a successor run. A second identical failure with unchanged inputs takes another route. At zero the run enters a named state that carries the open findings.

**Record.** 22 records, 2026-06-07 to 2026-12-24. `0289ed91` (12-04), `9fbbd6c8`, `8f742619`, `d1bd2c74` (12-09), repeated identical commands until 12-18, five runs at or above the review cap on 12-24.

<a id="c05"></a>

## C05: a failed or stale observation decides

**Invariant.** An observation has the values `present(x, t)`, `absent(t)` and `failed`. A decision reads only observations taken after the last change of the object in the same pass, and `failed` is never read as `absent` nor as a verdict on the work.

**Record.** 20 records, 2026-06-10 to 2026-12-23. `2e3f73f3` (12-09), `4978d528` (12-10), `b6772da2` (12-14), `ef1f45b6`, `530714a1` (12-18).

<a id="c17"></a>

## C17: a role acts outside its boundary

**Invariant.** A verdict on work of holder `h` is accepted only from a holder other than `h` that the program assigned, and its record is stored where `h` cannot write. No guard is waived by a value that the guarded holder supplies. A role's packet holds only the material of its role.

**Record.** 20 records, 2026-12-01 to 2026-12-23. `c00ec17f` (12-01), `1795d84b`, `8fc2a520`, `9311003c`, `00bb79e3`, `78603707`, `c2a9eec6`, `14c4eaaa` (12-16).

<a id="c26"></a>

## C26: two sides of one interface disagree

**Invariant.** For each record type with writer `w` and readers `r₁ … rₙ`: every output of `w` is accepted by every `rᵢ` with the same meaning, and every `rᵢ` refuses all other input. Each decision has one function. Each command line in a definition, brief or message is accepted by the command that it names.

**Record.** 18 records, 2026-07-02 to 2026-12-24. `cea62700` (12-09), `47f0afd1` (12-15), `b47af8af` (12-20). After it: `1bb9ec13` (a commission for another repository was admitted) and `0f0b0cb3` (allocate and start disagreed for 13 days), 12-23.

<a id="c30"></a>

## C30: a need recorded as a wait instead of a task

**Invariant.** Every unmet need in a plan, a review verdict or a lane decision is a task with an owner and a route. The plan check refuses a list that states a need in any other form.

**Record.** 16 records, 2026-06-18 to 2026-12-20. #167: text repairs on 12-17 and 12-18, with new cases the day after the first; 29 of 66 lanes waited on a posted comment on 12-19.

<a id="c07"></a>

## C07: a holder without a bound

**Invariant.** Every run, session, lock and wait has an owner that is alive, a bound stated as an outcome, and an expiry that ends the owner and returns the work. Time in which the owner could not act is not counted. A read takes no exclusive lock.

**Record.** 15 records, 2026-06-23 to 2026-12-23. `98b3a454` (12-09), `8218c4fc`, `c4b1c069` (12-16), `86098d32` (12-18), after which the limit stopped working sessions (class C23).

<a id="c32"></a>

## C32: installation refuses a valid delivery

**Invariant.** `install(r)` is accepted whenever the published commit of `r` contains its reviewed changes and the target contains that commit. Untracked files, commits of other runs and receipts of other runs do not occur in the decision.

**Record.** 15 records, 2026-12-15 to 2026-12-24. `f14649dd` (12-15), `1c97523f`, `9b90ca69` (12-17), #188 twice (12-19), `c554bd51`. After the port of the installer, `e9b1b32c` could not be installed (12-24).

<a id="c40"></a>

## C40: a refusal names the wrong cause or route

**Invariant.** A refusal is the value of the function that decides. It holds the failed condition with its operands, and the action that it names is accepted in that state.

**Record.** 14 records, 2026-12-10 to 2026-12-24. #163 (12-17, open), then 12-18, 12-23 and three on 12-24.

<a id="c21"></a>

## C21: a condition checked after the work it should admit

**Invariant.** If step `s` of a run tests condition `p`, and `p` does not depend on the work of the run, then admission tests `p` with the same function before the first write.

**Record.** 12 records, 2026-12-04 to 2026-12-24. `943b1f1c` (12-04), `3e7af5d8`, `3260f11c` (12-09), `00c62e30` (12-16). After the port: `2a8371d1` (12-24).

<a id="c19"></a>

## C19: a guard that some route avoids

**Invariant.** Every route to a guarded effect passes the guard. For commits: each commit of remote main belongs to a recorded run or a declared trivial change, tested where the branch is updated.

**Record.** 11 records, 2026-09-29 to 2026-12-24. `--no-verify` (09-29, 12-02), a checkout without hooks (12-18, ai-review-ci#586).

<a id="c24"></a>

## C24: cost not bounded by the work

**Invariant.** The cost of a cycle is at most a fixed amount plus a constant times the number of items whose state changed. The cost of the least route for a task is bounded by the size of the task.

**Record.** 7 records, 2026-06-23 to 2026-12-23. `0fb0d759` (12-17), a new case on 12-23.

<a id="c35"></a>

## C35: cleanup destroys work or data in use

**Invariant.** A tree is removed only if its commits are in the owned remote, its changed files are published, and no worktree, alternates file, unfinished run or live process refers to it. A purge removes only what the same pass moved.

**Record.** 3 records, 2026-12-23 to 2026-12-24. `4978d528` removed environments in use and `ac6a2ec2` repaired it (12-10, counted in C34); on 12-23 another cleanup removed a repository that open worktrees used.

<a id="c18"></a>

## C18: a claim without retained evidence

**Invariant.** Each failed attempt, verdict and finding keeps its command, inputs, exit status and output in the run record; no later attempt removes them. `progressing` and `fulfilled` are functions of published commits and step transitions only.

**Record.** 18 records, 2026-12-02 to 2026-12-24. 28 of 32 failed step attempts in the run records have no recorded cause. No repair is recorded.

<a id="c15"></a>

## C15: a record is lost with its checkout or container

**Invariant.** Every record that a later step reads is, before the step that wrote it completes, in a store that survives the checkout and the container and that every host able to run the later step can read.

**Record.** 10 records, 2026-12-04 to 2026-12-24. Six repairs from 12-04 to 12-14, each for another record; new cases on 12-23 and 12-24. No case is recorded as the return of an earlier one.

<a id="c14"></a>

## C14: a stop between an effect and its record

**Invariant.** For every step with effect `e` and record `w`, and a stop at any point between them: the next action reads whether `e` happened, and then completes `w` or performs `e`, so that `e` happens once. No state is written before the last guard of the command has accepted.

**Record.** 4 records, 2026-12-09 to 2026-12-23. Four records; no return is recorded.

<a id="c38"></a>

## C38: a test reaches production state

**Invariant.** No process that a test, probe or measurement starts can write a production record, session or remote: their addresses are not in its environment.

**Record.** 4 records, 2026-12-16 to 2026-12-23. Four records; no repair is recorded.
