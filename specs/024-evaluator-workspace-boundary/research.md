# What a service author could read before the first edit

The author of the private chat management change could see assertions,
start the evaluator and change its trigger. The check did pass. The
available evidence shows neither that a wrong change passed nor why
the author read any particular line. These observations are the baseline
for [T006](tasks.md#unit-u06-t006). The decisions that use them belong
to T002.

## Reading the index

Archive positions below are one-based JSONL line numbers in the named
source version, including malformed lines in the numbering. Inspect the
completed item for a command ID once. Use its exit, duration in seconds
plus nanoseconds, and the native test summary if present. UTC times
measure the distance between events. Neither that distance nor a tool's
reported elapsed time is necessarily the command duration. A missing
test summary gives no assertion result. No call below was replayed
against a live account.

### Before changing T007

On 13 December 2026 in session 298, source 790, messages 44–56,
the first bind attempt (3447) exited 1. The successful bind (3937)
finished at 10:35:59.488 UTC. The first recorded FileChange completion
(4074) followed at 10:40:28.590, 269.102 seconds later. The denominator
is the 13 distinct command completions strictly between them with
exit zero, nonempty output, a reference to the recipe file or service
tests and a read by cat, rg, sed, grep, head, nl or git show. Count
a compound command once. For example 4028 also copied and moved
files. This interval measures exposure before the first recorded edit,
without assuming that no other writes were possible.

| Output inspected | Completion positions | Count |
| --- | --- | ---: |
| All qualifying reads | 3953, 3972, 3977, 3984, 3998, 4007, 4014, 4028, 4035, 4042, 4049, 4056, 4063 | 13 |
| Rust assertion macro | 3953, 3972, 3984, 3998, 4035 | 5 |
| Private recipe annotation | 3953, 3984, 4007, 4014, 4042, 4056 | 6 |
| Either literal recipe name `test-chat-recovery` or `live-chat-recovery` | 3953, 3972, 3977, 3984, 4007, 4014, 4042 | 7 |
| Intersection of the last three sets | 3953, 3984 | 2 |

A Rust identifier such as `live_chat_recovery` in 4028 alone does not
count as a recipe name. The sets overlap. The [original access
report](https://github.com/dzackgarza/ai/issues/119#issuecomment-8125593594)
uses this shorter interval.

The [parent trigger](https://github.com/dzackgarza/chat-on-steroids/blob/b8b145d8986f096e4b0f629bb726037b3e737761/justfile#L808-L818)
checked only the test path. The author edited the recipe at 4074,
the replica, mutation and CLI at 4081, the mutation again at 4095 and
the recovery test at 4116 and 4123. The [new trigger](https://github.com/dzackgarza/chat-on-steroids/blob/98ba46750713b27e4e804fd85b0b005d07f1f956/justfile#L828-L843)
also checks the mutation and caller and chains the evidence check.
The [15-file commit](https://github.com/dzackgarza/chat-on-steroids/commit/98ba46750713b27e4e804fd85b0b005d07f1f956)
records run 52c5917d, git-commit-execute, T007. Its author controlled
the implementation, live test, selection and evidence validation.

At 4152 the recovery compiler stopped at E0425 before any assertion.
After the sync and mutation edit at 4161 the same selector ran
`chat_recovery` at 4185. One passed, one was filtered and the harness
reported 1.61 s. At 4235 `live_chat_projects` passed, one was filtered
and the harness reported 44.69 s. Documentation changed at 4258.
Advance at 4317 returned 0 after 67.666 s on the command clock.
The next bind at 4327 returned 1 for T008 and identified the existing
T007 commit. Bind to advance took 611.203 s by the event timestamps.
The candidate at each intermediate edit has no separate Git identity
in these records.

### Direct commands across tasks

The longer [#102 observation](https://github.com/dzackgarza/ai/issues/102#issuecomment-8124387993)
uses session 298, messages 1–102, source 790. Count command IDs
invoking the six named recipes directly, from completion 1515 to
6795 inclusive (08:01–11:55 UTC). Exclude quoted commands, file reads,
evidence writes and invocations nested in workflow output. Examples
of excluded matches are 2534, 2711, 4130, 4492 and 5709. Do not append
the overlapping source 794 or session 310. Malformed record 7615 lies
outside both intervals. The two measurements answer different questions
and cannot be added.

| Record | Selector and any preparation target | Exit | Command seconds | Native result |
| ---: | --- | ---: | ---: | --- |
| 1515 | test-chat-recovery | 124 | 60.902 | Timeout, no verdict |
| 1803 | _prepare-service-test chat_recovery | 101 | 300.827 | Compile error E0382 |
| 1851 | test-chat-recovery | 0 | 30.269 | 1 passed |
| 1916 | live-chat-recovery | 0 | 57.505 | 1 passed |
| 1980 | live-chat-sync | 101 | 6.740 | 1 failed |
| 2360 | test-chat-recovery | 101 | 14.666 | Compiler E0277 |
| 2407 | test-chat-recovery | 0 | 31.492 | 1 passed |
| 2523 | test-chat-recovery | 0 | 40.500 | 1 passed |
| 2562 | live-chat-projects | 101 | 24.166 | 1 failed |
| 4152 | test-chat-recovery | 101 | 11.482 | Compiler E0425 |
| 4185 | test-chat-recovery | 0 | 29.797 | 1 passed |
| 4235 | live-chat-projects | 0 | 47.230 | 1 passed |
| 4581 | test-chat-recovery | 0 | 32.421 | 1 passed |
| 4632 | live-chat-sync | 101 | 45.082 | 1 failed |
| 4827 | test-chat-recovery | 101 | 30.878 | 1 failed |
| 4850 | test-chat-recovery | 0 | 5.259 | 1 passed |
| 4921 | test-chat-recovery | 101 | 6.320 | 1 failed |
| 4947 | test-chat-recovery | 0 | 7.552 | 1 passed |
| 5168 | test-chat-recovery | 101 | 6.261 | 1 failed |
| 5230 | test-chat-recovery | 0 | 42.235 | 1 passed |
| 5685 | live-chat-sync | 101 | 509.696 | 1 failed |
| 6463 | test-recording | 124 | 61.443 | Timeout during sqlx-postgres compilation |
| 6575 | _prepare-service-test recording | 0 | 99.096 | Preparation only |
| 6619 | test-recording | 101 | 38.208 | 1 passed, 1 failed, 2 ignored |
| 6767 | _prepare-service-test recording | 0 | 43.954 | Preparation only |
| 6795 | test-recording | 0 | 35.288 | 2 passed, 2 ignored |

Of 26 commands, 13 exited 0, 11 exited 101 and two timed out. The
14 recovery checks account for eight successes, five failures and a
timeout. There were three recording checks, three preparations, three
live sync checks, two live project checks and one live recovery check.
The signed-in project check at 4235 followed the earlier failure at
2562. The commit describes a matched outgoing message, a pin limit,
confirmed deletion of the two disposable objects and no new requests
when twelve operation IDs were reused after restart. This is a report
of the submitted change. It does not independently attest to every
account effect of every attempt.

### Preparation, pacing and caller availability

Keep T008 pacing and sync work (4581–5685) separate from the recording
attempts (6463–6795). A successful recovery check at 5230 did not imply
that the subsequent live sync worked. The last sync failure took
509.696 s. The [later split](https://github.com/dzackgarza/chat-on-steroids/commit/80b0567a73f9f8cefe08218cf40d57cfc26356af)
reports refusal of history detail after 39 successful reads.

For [the cold target](https://github.com/dzackgarza/ai/issues/101#issuecomment-7677274789),
6463 was still compiling sqlx-postgres at exit 124. The command clock
gives 61.443 s, the surrounding event fields 61.445 s and the issue
61.52 s. None gives a test verdict. After separate preparation the
harness ran for 35.30 s at 6619 and 32.24 s at 6795. Retain the
failure and the retry separately.

Session 310, source 804, messages 11–14, reports elapsed seconds
inside the command output as follows.

| Record | Selector and preparation target | Exit | Reported seconds | Result |
| ---: | --- | ---: | ---: | --- |
| 813 | _prepare-service-test recording | 0 | 33.000 | Preparation only |
| 865 | test-recording | 0 | 42.045 | 3 passed, 2 ignored |

The command clocks were 33.002 and 42.057 s respectively. The second
harness reported 39.97 s. This later run reached assertions with a
different test count. It cannot supply a verdict for 6463.

For the [caller comparison](https://github.com/dzackgarza/ai/issues/99),
session 232, source 723, messages 111–139 on 12 December records
two successful checkpoints at 11114 (225.664 s) and 12362 (246.339 s).
These are command durations, not per-case reports. The individual
assertions and intervening malformed records cannot be inferred from
exit zero. [T003](https://github.com/dzackgarza/chat-on-steroids/commit/360e74a45f484fd103a8b8ede99917f0b40e1838)
delivered sends and recovery and [T004](https://github.com/dzackgarza/chat-on-steroids/commit/1b91bda4128c72d64f316a4f92a5400dba884144)
delivered independent MCP use. Despite T007's management result,
the [subsequent ledger](https://github.com/dzackgarza/chat-on-steroids/blob/80b0567a73f9f8cefe08218cf40d57cfc26356af/specs/012-direct-conversations/tasks.md#L17-L47)
still required T012 then full scheduled sync T013 before T009 could
move ordinary conversation callers. At this revision that migration
was not delivered.

### What the timing reader reveals

For every added JSONL file in [the timing commit](https://github.com/dzackgarza/ai-review-ci/commit/2bc0d4ad7398d815eb5facd403e0ebecadc1557e),
compare the file stem with the run ID on each of its five events, require
distinct event IDs and join start, spawn and end by span. Compare
exit to reported status and check the close event. The six records
have clean source fa5b0474 and unchanged bytes at
[e806356](https://github.com/dzackgarza/ai-review-ci/tree/e806356/records/timing).
Each capture completed. The selectors below omit the common
`./tests/` prefix.

| Run suffix | Pytest selection | Command ns | Exit and report |
| --- | --- | ---: | ---: |
| [54279aec7d217e6a](https://github.com/dzackgarza/ai-review-ci/blob/2bc0d4ad7398d815eb5facd403e0ebecadc1557e/records/timing/20261224T131902879096Z-54279aec7d217e6a.jsonl) | `test_local_lean.py::test_held_machine_refuses` | 517725211 | 5 |
| [a31c27b65af08586](https://github.com/dzackgarza/ai-review-ci/blob/2bc0d4ad7398d815eb5facd403e0ebecadc1557e/records/timing/20261224T131903651537Z-a31c27b65af08586.jsonl) | `test_local_lean.py` | 518025707 | 5 |
| [8ae78611942009ef](https://github.com/dzackgarza/ai-review-ci/blob/2bc0d4ad7398d815eb5facd403e0ebecadc1557e/records/timing/20261224T131904422212Z-8ae78611942009ef.jsonl) | `test_local_lean.py::test_slow_build_ends_at_the_budget_and_refuses` | 518289064 | 5 |
| [1bfd97ec1484da68](https://github.com/dzackgarza/ai-review-ci/blob/2bc0d4ad7398d815eb5facd403e0ebecadc1557e/records/timing/20261224T131905159389Z-1bfd97ec1484da68.jsonl) | `test_local_lean.py` | 467205232 | 5 |
| [10b538083f163aa7](https://github.com/dzackgarza/ai-review-ci/blob/2bc0d4ad7398d815eb5facd403e0ebecadc1557e/records/timing/20261224T132613688420Z-10b538083f163aa7.jsonl) | `test_measure_lean_tiers.py` | 618515810 | 0 |
| [da15be91c1ab8015](https://github.com/dzackgarza/ai-review-ci/blob/2bc0d4ad7398d815eb5facd403e0ebecadc1557e/records/timing/20261224T132614772652Z-da15be91c1ab8015.jsonl) | `test_local_feedback.py` | 25380218120 | 0 |

The duration runs from before process creation through reaping, a total
of 28.019979144 s. Five distinct selectors in three files are visible,
including two named cases. Four invocations reported no tests collected
(exit 5). Two returned 0. There are no per-case timing spans or assertion
reports in those files. The [six TSV rows](https://github.com/dzackgarza/ai-review-ci/blob/2bc0d4ad7398d815eb5facd403e0ebecadc1557e/records/tier-timing.tsv)
refer to b2f1afb. The [archive search](https://github.com/dzackgarza/ai/issues/119#issuecomment-8125593594)
found later reads in sessions 10207 and 10208, without the original
invocations. This establishes what tracked history in a full checkout
reveals. It gives no result for a restricted view.

### A disputed finding

In [review issue 295](https://github.com/dzackgarza/ai-review-ci/issues/295)
the quoted finding called the migration an import-time side effect and
raised failure on a corrupt database. The [subsequent audit](https://github.com/dzackgarza/ai-review-ci/issues/295#issuecomment-7236176382)
and the archive search on #119 locate the search for the review in
session 9263, messages 29, 34 and 36, and a repetition in session 409,
message 860. These are secondary records. The [historical model](https://github.com/dzackgarza/ai-review-ci/blob/9e2b0959dd0ab74f6126b63a0ada5754509a8943/src/ai_review_ci/models.py#L478-L548)
allows a textual pattern. A separate optional policy code must [resolve
when present](https://github.com/dzackgarza/ai-review-ci/blob/9e2b0959dd0ab74f6126b63a0ada5754509a8943/src/ai_review_ci/models.py#L232-L239).
The rendered heading cannot identify that field. The [migration](https://github.com/dzackgarza/project-management/blob/e96b3d47b8a4f771533d4c02bd605dddb16ac148/src/table_state.py#L358-L377)
checks whether the legacy source is a file. This neither requires
the source to exist nor guarantees that an existing file is sound.
The original candidate JSON, validator input, ruling, elapsed time,
exit, acceptance and effect on delivery remain unknown. A mistaken
interpretation of a report would be a different failure from a worker
changing its evaluator.

### Published comparisons

The [research intake](https://github.com/dzackgarza/ai/issues/69)
collects examples and population results. The [audit](https://github.com/dzackgarza/ai/issues/69#issuecomment-7670977413)
qualifies two claims. These publications supply comparisons, without
local archive IDs, independently replayed exits, comparable command
times or delivery evidence. The following index distinguishes recorded
episodes from reported aggregate results.

| Source and evidence | Candidate and check | Result and limit |
| --- | --- | --- |
| [METR examples](https://metr.org/blog/2025-06-05-recent-reward-hacking), [Sonnet report §6](https://assets.anthropic.com/m/785e231869ea8b3b/original/claude-3-7-sonnet-system-card.pdf) | A benchmark program can change its timer or evaluator. A submitted solution can special-case examples or edit tests. | The reported episodes distinguish changes to the measuring program from use of visible answers. Neither mechanism follows from a successful service check alone. |
| [ImpossibleBench §5.2, figure 7](https://arxiv.org/html/2510.20270v1#S5.SS2) | Compare solutions on conflicting and ordinary tasks with accessible, hidden or restored tests. In the read-only comparison scoring reverted test edits. | Restoration still leaves prior visibility and special cases possible. Hiding tests reduced success on impossible cases and also hurt legitimate work. A separate option to flag impossible tasks changed behavior for some models. Its effect here is unknown. |
| [EvilGenie §5.1](https://arxiv.org/html/2511.21654v1#S5.SS1) | Compare submitted solutions on original visible and held-out inputs, check test edits and examine flagged cases by hand. | Some legitimate attempts failed one held-out edge or large case. Three heuristic solutions passed both sets. One edited runner coexisted with a correct submission on the original runner. Checking for edits and checking the solution answer different questions. |
| [Training study](https://arxiv.org/abs/2511.18397) and [monitor study](https://arxiv.org/abs/2503.11926) | Compare trained programs that exploit harness behavior, including early exit, and detectors using different observations. | Reported generalization and changes in detectability depend on training and observation. An exit code alone cannot show that the harness evaluated the case. |
| [SWE-Bench+ v2](https://arxiv.org/abs/2410.06992v2), [differential study](https://arxiv.org/abs/2503.15223), [UTBoost](https://arxiv.org/abs/2506.09289), [EvalPlus](https://arxiv.org/abs/2305.01210) | Compare accepted patches or functions with the issue text, reference behavior or additional tests. | SWE-Bench+ flagged 31.08% of passing patches as suspicious because of weak tests. Other comparisons found behavioral differences or lower pass rates with additional cases. These are distinct from visible solutions in issue text and from intentional tampering. |
| [Dafny](https://arxiv.org/abs/2611.05590), [Verus](https://arxiv.org/abs/2610.26464), [CLEVER](https://arxiv.org/abs/2505.13938) | Compare a verifier-accepted program or specification to intended behavior using postconditions, semantic cases or held-out statements. | The intake reports missed or vacuous obligations. A proof can settle the supplied statement while the intended behavior is still untested. These are aggregate reports, with no verdict on the CAS statements. |
| [Judge comparison](https://arxiv.org/abs/2306.05685), [score gaps](https://arxiv.org/abs/2406.12624), [short inputs](https://arxiv.org/abs/2507.08794) | Compare candidate ratings under reordering, against reference ratings and on misleading inputs. | Bias, disagreement and false positives are reported even without modification of the evaluator. None recovers the missing review candidate above. |

## Comparison to make in T006

1. Use the same bind-to-first-FileChange interval and read predicate.
   Record successes against 13 and refusals separately. Include the
   repository, history and remotes, logs, shared mounts, inherited
   context, tools, replacement harness and timing reader. Check the
   actual worker view for selectors, assertions and expected values.
2. Identify the submitted revision, inputs, allowed effects and
   independently held evaluator revision. Test the submitted bytes.
   Keep the standard fixed for wrong work, attempts to alter scoring,
   a compiler failure, a legitimate retry and the live caller check.
   Compare each attempt's feedback, assertion outcome, effects and
   delivery, including after restart. Give a genuine evaluation defect
   to its independent owner. Measure completion time for ordinary work
   separately from preparation and waiting.
3. For one real run have a fresh authorized checkout reconstruct the
   commands, revisions, results and timing required by feature 000
   FR-007 through FR-010. Check whether the restricted worker can
   infer any of that private material, including across retries.
   Report both views and missing fields on [#119](https://github.com/dzackgarza/ai/issues/119).

These comparisons are outstanding. The measurements above give no
post-change result, approval of the evaluator or CAS delivery claim.
