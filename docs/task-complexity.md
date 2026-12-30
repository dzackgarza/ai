# How work changes a task's score

A small change can take a difficult path. Keep the [initial rubric](operating-constraints.md#task-estimates)
and add evidence to `observed` as the task unfolds. The [Lean calculation](../spec-kit/workflows/formal/TaskEstimation.lean)
returns the current score and retains the initial score under `revision`.
A dependency first discovered during verification counts toward the task's
complexity. So does work spent recovering from an agent's own mistakes.

## Budgeting long tasks

Measure each named Spec Kit task from its successful start command to
the push of the commit that checks that task on the target branch.
A later task has its own ID and cost. Keep a refused start as a separate
delay, and keep a restart of the same task on its original clock.
If the task has not landed, report the time observed so far as a lower
bound. Missing usage stays unknown.

`estimate.reviewedWorkflows` gives the [Spec Kit sample](#spec-kit-start-to-landing).
The inputs were reconstructed from the assigned work. T033 and T034 reuse
a prepared parser with fixed fixtures. T032 introduces the shared parser,
T003 changes the clock across stages and the two analysis tasks reconcile
several sources. The first pair has the moderate profile. The latter four
have the high profile. The ratings were reconstructed after execution.

| Band | Named tasks | Landed | Sample median start to push |
| --- | ---: | ---: | ---: |
| Moderate | 2 | 2 | 1h07m25.770s |
| High | 4 | 2 | ≥3h02m19.276s |

The CLI rounds the endpoints outward to whole seconds. These are sample
statistics. They cannot establish the probability of a stall or the cost
of the next task. The fitted estimate has `usableAsBudget: false`.
Keep short operations out of the workflow calibration.

## Score to cost

From `spec-kit/workflows/formal`, use `predict` for a new task or `score` for a
score you already have. These two requests give the same estimate.

```sh
jq -n '[
  {predict:{profile:"multiStepCoordination", factors:{
    coupling:"moderate", difficulty:"moderate", ambiguity:"low",
    drift:"low", verificationBurden:"moderate"}}},
  {score:47}
]' | lake --quiet exe policy route | jq '{points, estimate}'
```

This constructed example adds an optional JSON field to a CLI's reader and
writer. A round-trip test and an old fixture check compatibility. Coupling,
difficulty and verification are moderate. Ambiguity and drift are low.
That gives 41 + round(19 × 3/10) = **47**. The full `rubric` command
returns the same estimate. Updating the rubric gives a revised whole-task
estimate. Subtracting consumed work would require a separate model of
remaining effort.

For a Spec Kit implementation task, a score of 47 gives **4,046 seconds**
and **46,473,864 raw tokens** at the pooled rate. Two moderate tasks
supply the elapsed-time fit. A separate set of 244 timed turns supplies
the rates. The reader example illustrates scoring. The available data
do not tell us the cost of that specific edit.

| Score | Seconds to push | Input | Output | Total | Landed / observed |
| --- | ---: | ---: | ---: | ---: | ---: |
| 41–60 | 4,046 | 46,382,902 | 90,962 | 46,473,864 | 2 / 2 |
| 61–80 | 12,151 | 139,300,646 | 273,184 | 139,573,830 | 2 / 4 |

These provisional completion estimates use the band of the predicted
score alone. All six units share one Work thread. Other bands have no
Spec Kit completion fit. For critical assignments, read the separate
[observed budget](#critical-assignment-budgets) below.

For each band and metric, choose the prediction p that minimizes

```text
sum over landed tasks of |p − measured cost|
+ sum over open tasks of max(0, observed lower bound − p).
```

Omit missing measurements. Take the midpoint when the minimizing
interval is bounded, rounding half units up. With only lower bounds,
the interval extends to infinity and the fitter returns no point.
The first term measures absolute error. The second term measures only
the shortfall already observed. This choice can underestimate eventual
costs. It imposes no distribution on unfinished work.

`estimate.elapsedSeconds` measures wall time from start to push.
`estimate.visibleOutputTokens` estimates [filtered run-tagged text](#measuring-transcript-tokens).
For this metric, a landed observation covers only that text through the
push. The Work export lacks provider counters. A model-specific projection
uses a separate [throughput sample](#model-throughput).
`estimate.reviewedWorkflows` reports the separate bounds on the sample
median. The fitted point can differ from the lower endpoint.
`estimate.reviewedSample` describes short operations excluded from this fit.

The retired recorded-work proxy used the [observed groups below](#what-the-recorded-tasks-showed).
At 47, the fraction between 20 and 50 was 27/30. Rounding
797 + (3,214 − 797) × 27/30 gave 2,972 output tokens. Interpolating
between 38 and 168 gave 155 seconds. Its maximum was 643 seconds.

The 55 observations lack a verified completion boundary for every task.
The calculation based on keyword weights and automatically grouped turns
was withdrawn. Its reported errors measured differences from recorded
turn costs even when the task remained open. Those differences cannot
validate task completion forecasts.

### Critical assignment budgets

`estimate.observedBudget` gives the smallest nondecreasing allowance
that covers recorded lead time, input and output independently for the
[long assignments](#long-running-categorical-work) scored at or below
the requested score. For each of the three resources, take the maximum
of the observed amounts in that set. An empty set yields null. The time
column rounds up to seconds. Total is the sum of the two token allowances.
The greatest total seen in a single assignment is reported separately.

| Score | Seconds | Input | Output | Total allowance |
| --- | ---: | ---: | ---: | ---: |
| 92–95 | 21,168 | 424,113,610 | 914,007 | 425,027,617 |
| 96–99 | 114,398 | 1,103,239,512 | 4,013,341 | 1,107,252,853 |
| 100 | 165,509 | 1,103,239,512 | 5,040,582 | 1,108,280,094 |

```sh
echo '{"score":100}' | lake --quiet exe policy route | jq '.estimate.observedBudget'
```

Run this from `spec-kit/workflows/formal`. The same allowance appears
under `predict` and `rubric`. Choosing a model leaves these measured
amounts unchanged. The completion fields remain unidentified. A task
may exceed these amounts, or finish much sooner. The sample was selected
for expensive work and supplies no population quantile or stall probability.

The [Lean fitter](../spec-kit/workflows/calibration/Report.lean) uses
the critical profile for broad assignments across shared foundations.
Ratings below follow coupling, difficulty, ambiguity, drift and verification
in order, with 0 low, 1 moderate and 2 high. These are retrospective scope
judgments. The historic F score applies only to a nested workstream.

| Scope | Ratings | Score | Reason |
| --- | --- | ---: | --- |
| Affine and polyhedral stubs | 21111 | 92 | Six phases share category interfaces. The scope ends at declarations. |
| Sets and monoidal structures | 22102 | 94 | One construction plan spans compiler and mathematical owners with semantic checks. |
| M3 and the separate pinned source port | 22112 | 96 | Both require new reasoning and costly checks across owners. Written requirements constrain choices across several handoffs. |
| Framework remediation | 22212 | 98 | Cross-owner remediation also leaves the replacement design open. |
| Preamble and Lean CAS V1 | 22222 | 100 | Programme-wide integration with competing objectives and open ownership decisions. |

Hold out research and Sage Categories together because they share work.
Hold out the source port and Lean CAS separately. Five of seven assignments
retain support. The source port exceeds the remaining allowance by at
least 93,229,894 ms and 682,225,236 total tokens. Lean CAS exceeds it by
51,111,423 ms and 1,027,241 output tokens. The other three show no
shortfall yet. Removing the research group leaves no examples at or
below 92 or 94. These checks measure shortfalls only.

### Model throughput

The model is an optional input to the resource estimate. It leaves the
complexity score and the duration fit unchanged. From
`spec-kit/workflows/formal`, compare all measured models or select one.

```sh
jq -n '[
  {score:74},
  {score:{points:74, model:"gpt-6.3-astra"}},
  {predict:{profile:"crossModuleAmbiguousCostlyCheck", model:"gpt-6.3-astra",
    factors:{coupling:"high", difficulty:"moderate", ambiguity:"moderate",
      drift:"moderate", verificationBurden:"high"}}}
]' | lake --quiet exe policy route | jq '{points, estimate}'
```

`predict`, `rubric` and the object form of `score` accept the same model
name. Read `estimate.inputTokens`, `estimate.outputTokens` and
`estimate.totalTokens` together. Input counts every token processed
on every request, including repeated context. Output includes reasoning
and tool calls. Each token contributes once to the total for that request.

With only a score, the estimator pools observed counts and durations
across models. A named model selects only its own rates. An unknown
model or unsupported duration returns null token projections.
`estimate.modelEstimates` lists the available scenarios. The example
route does not identify the worker that ran a historical task.

```text
input  = round(sum(input tokens)  × fitted ms / sum(duration in ms))
output = round(sum(output tokens) × fitted ms / sum(duration in ms))
total  = input + output
```

For example, at 74 points the `gpt-6.3-astra` projection for 12,150,563 ms
is **143,721,779 input + 277,252 output = 143,999,031 total tokens**.
Its longest sampled turn lasted 6,038,626 ms, so this extrapolates.
`inputTokensPerSecond`, `outputTokensPerSecond` and `totalTokensPerSecond`
name the rates explicitly. `tokensPerSecond` now reports the raw total.
Use `outputTokensPerSecond` for the previous output-only metric.

The multiplication uses full precision. The displayed rate has three
decimal places. Each turn contributes its final cumulative output once.
This effective wall-clock rate includes tool calls and waits. Multiplying
it by start-to-push time assumes one worker with the same fraction of
time spent generating. Pauses, concurrent workers and different tool
loads can break that assumption. Keep input, cache reads and the
run-tagged visible output separate. Never add these projections to the
visible output estimate.

The [frozen sample](../scripts/task_estimation/rates.json) contains 244
timed turns from 62 sessions. Seven turns exceeded one hour. A turn
ending supplies a rate observation only. It cannot establish task
completion. `extrapolated` marks projections longer than the longest
observed turn for that model.

To refresh the source records on the memory host, run
`bash scripts/task_estimation/export_rates.sh` from the repository root.
It prints a JSON array for `scripts/task_estimation/rates.json` after
selecting unique turn IDs with a single model, positive duration and
nondecreasing cumulative counts. The sample uses the latest 20 local
Codex sessions per origin in the December snapshot between 100,000
and 30,000,000 source bytes, plus seven local receipt sessions.
The Lean calibration computes rates and holds out whole sessions.
Each calibration row includes the recorded input, output and total.
Lean rejects rows whose totals disagree. For each quantity, divide the
sum of absolute session deviations by the measured sum of that quantity.
The table lists these three percentages in input, output, total order.
Single-session rates lack this check.

| Model | Turns | Sessions | Input/s | Output/s | Total/s | Held-out deviations |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| All models pooled | 244 | 62 | 11,464.543 | 22.483 | 11,487.026 | 19.4%, 23.0%, 19.3% |
| gpt-5.3-codex-spark | 4 | 1 | 3,923.361 | 21.717 | 3,945.078 | — |
| gpt-5.5 | 2 | 1 | 5,499.520 | 9.873 | 5,509.394 | — |
| gpt-5.6-sol | 2 | 1 | 8,111.517 | 33.837 | 8,145.353 | — |
| gpt-6-astra | 8 | 2 | 5,622.402 | 15.944 | 5,638.347 | 22.6%, 37.2%, 22.4% |
| gpt-6-sol | 8 | 4 | 8,175.667 | 32.797 | 8,208.465 | 23.4%, 13.1%, 23.3% |
| gpt-6.1-sol | 2 | 1 | 9,739.514 | 19.119 | 9,758.633 | — |
| gpt-6.3-astra | 218 | 53 | 11,828.405 | 22.818 | 11,851.223 | 16.1%, 22.0%, 16.1% |

The held-out comparison uses the actual duration of each timed session
segment. It evaluates the rate alone. It does not measure the combined
error from forecasting both time and output for a new task.

### Context and cumulative usage

For a specified duration, run the following from `spec-kit/workflows/formal`.

```sh
echo '{"usage":{"model":"gpt-6.3-astra","seconds":28800}}' | lake --quiet exe policy route
```

This gives **340,658,061 input**, **657,160 output** and
**341,315,221 total tokens**. The fields are `projectedInputTokens`,
`projectedOutputTokens` and `projectedTotalTokens`. Repeated input
counts each time it is processed. Reasoning tokens already count toward
output. Changing the cache hit rate alone leaves all three estimates
unchanged, as proved by `OutputRate.cache_invariant`.

The two Songsterr sessions below were outside the 30 MB sampling window
and did not train these rates. Both used `gpt-6.3-astra` with a reported
258,400-token context window. These cumulative counters cover the stored
usage events on December 28, 2026, in UTC.

| Memory session | First start to last counter | Compactions | Input | Output | Total |
| --- | --- | ---: | ---: | ---: | ---: |
| 10344 | 04:43:20–13:46:19 | 4 | 132,518,398 | 289,604 | 132,808,002 |
| 10381 | 10:17:35–15:03:37 | 11 | 158,983,591 | 344,855 | 159,328,446 |
| Combined | Overlapping | 15 | 291,501,989 | 634,459 | 292,136,448 |

The first session includes 11 turns, idle gaps and planning. Ten timed
turns, including an interruption, account for 4h51m24s. One turn lacks
an end marker. The second session is one open turn. For its observed
17,162 seconds the model projects 202,999,085 input, 391,603 output
and 203,390,688 total tokens. The total projection is 27.7% above
the count at that point. This compares equal intervals. The counters
remain lower bounds on eventual usage. Neither session establishes the
final cost of one completed task.

To refresh these totals, run `bash scripts/task_estimation/session_usage.sh 10344 10381`.
The script checks the last counter for each turn against the final thread
counter and skips a partial trailing record during ingestion. Compactions
discard or summarize parts of the live context. Multiplying their count
by the context window cannot recover generated tokens.

### Completion evidence

The [reviewed units](../scripts/task_estimation/evidence.json) include
seven narrow requests with a checkable external result. Completion here
means that the requested operation succeeded according to a tool receipt.
It implies neither user approval of the surrounding project nor semantic
review of work already committed. For example, pushing a commit establishes
publication only. Each rating below was reconstructed from the request.
No contemporaneous 47-point intake prediction with a matching receipt
was found. The 47-point calls in sessions 10334 and 10346 were examples.

| Memory session and user message | Verified result | Reconstructed points | Recorded seconds | Generated tokens |
| --- | --- | ---: | ---: | ---: |
| 471/36 | Remote main advanced to c6c7388 | 0 | 8.607 | unknown |
| 608/31 | Main published at 96704bd238 and clean | 0 | 20.867 | 239 |
| 671/2 | User plugin installed | 21 | 28.599 | 439 |
| 490/2 | Installed CLI returned version 1.3.3 | 21 | 358.504 | 4,199 |
| 694/2 | Spec Kit installed in user skills after a blocked attempt | 25 | 168.101 | 3,214 |
| 553/6 | Both worktrees committed and clean | 45 | 53.330 | 1,709 |
| 579/11 | Local, hosted and remote main matched at 8fd8ad9843 | 47 | 66.391 | 1,251 |

For 579, coordinating three locations gives high coupling. Checking the
separate refs gives moderate verification burden. The other three factors
are low. The task starts at the synchronization request and ends at
delivery of the result. The cost of developing its contents is outside
this request. The difference from the proxy is 88.609 seconds and 1,721
generated tokens. That is a retrospective comparison on one task.

Each Codex part spans the recorded turn through delivery, including tool
waits. Sum nonoverlapping parts and exclude gaps. Take the final cumulative
usage snapshot once per turn. In 694 the two durations were 107.706 and
60.395 seconds and the outputs were 2,031 and 1,183 tokens. Never use
a turn ending as proof of completion. A receipt and complete attribution
are required separately for each metric. Exclude shared or unrelated
intervals. Keep incomplete measurements as lower bounds and missing
counters as unknown.

For a prediction p and an exact cost t, the absolute error is |p − t|.
For a lower bound b report only max(0, b − p), the minimum known
shortfall. Zero means the observation has yet to disprove p. For a
sample median, minimize and maximize over the possible final values.
An unknown nonnegative cost can range from zero to infinity. A censored
cost can range from its bound to infinity. A missing upper endpoint
precludes a finite upper estimate.

### Reproduce the calibration check

Run the [Lake script](../spec-kit/workflows/calibration/lakefile.lean)
from the calibration package. The [Lean report](../spec-kit/workflows/calibration/Report.lean)
reads the frozen evidence, fits each band, checks the policy and holds
out each task and each specification in turn.

```sh
cd spec-kit/workflows/calibration
lake run calibrate
```

After changing workflow evidence, long assignments or reconstructed features,
run `lake run calibrate --fit` to regenerate the fitted parameters in
`../formal/TaskEstimation.lean`. Run `lake run calibrate` to verify it
and `(cd ../formal && lake build policy)` to rebuild the CLI. On a fresh
checkout, `lake exe cache get` downloads the pinned Mathlib artifacts.
The policy itself requires neither Mathlib nor a ledger at prediction time.

`fit_optimal` proves that every returned fit minimizes the specified
loss over all nonnegative integer predictions. This is an optimization
guarantee. Forecast accuracy needs independent data.

| Held-out task | Prediction in seconds | Absolute error on landed task | Shortfall observed on open task |
| --- | ---: | ---: | ---: |
| 089 T032 | 13,503.992 | 4,316.658 | — |
| 050 T003 | 12,292.705 | 142.142 | — |
| 089 T033 | 3,307.669 | 1,476.201 | — |
| 089 T034 | 4,783.870 | 1,476.201 | — |
| 025 T001 | 10,939.277 | — | 3,918.143 |
| 024 T001 | 12,150.563 | — | 0 |

Holding out the whole specification removes both moderate tasks together,
leaving no estimate for either. The four high-band fits remain unchanged
under this stricter split. Holding out the single Work thread leaves no
training data in any band.

### Short operations and the legacy proxy

The [Lean proofs](../spec-kit/workflows/calibration/Calibration.lean)
cover distinct effort IDs, accumulation across attempts, missing usage,
and median bounds for every completion consistent with the observations.
`point2_sound` proves the identified median, keeping half units until
display. `point2_all_censored` rules out a point estimate when all costs
lack a finite upper bound. The report holds out entire sessions and
compares only exact observations with identified medians. It reports
violations of lower bounds separately.

The [scoring proofs](../spec-kit/workflows/formal/TaskEstimation.lean)
connect numeric scores, feature predictions and intake rubrics for all
valid inputs. Ratings follow the five factors in table order, coded 0, 1
or 2. To check the source records on the memory host, run
`python3 scripts/task_estimation/extract.py`. Receipt indices start at
zero with the start event of the last turn. The meaning and scope of
each receipt still require inspection.

| Band | Sample median seconds | Sample median generated tokens |
| --- | ---: | ---: |
| Trivial | 14.737 | unidentified |
| Small | 168.101 | 3,214 |
| Moderate | 59.8605 | 1,480 |
| High | at least 2,986 | unknown |
| Critical | unknown | unknown |

The small band has higher measured costs than the moderate band. The
following comparisons use the same rows for each pair of estimates.
The legacy proxy is fixed. Each fitted median excludes the entire session
under test. The original proxy's training set may overlap this sample.

| Metric | Matched tasks | Mean absolute difference from proxy | Mean absolute error of held-out band median |
| --- | ---: | ---: | ---: |
| Recorded seconds through delivery | 7 | 95.116 | 81.564 |
| Generated tokens | 5 | 1,719.4 | 1,490.2 |

The missing count on 471 rules out an exact token comparison for that
task. It also leaves 608 without a token estimate when held out.
The Freebuff time bound and partial T033 interval contribute to neither
error. No estimate for an unfinished task earns credit for exceeding
its lower bound.

Changing the five within-band weights cannot change these medians.
The theorem `factors_preserve_band` shows that even changing every rating
leaves the assigned band unchanged for a fixed profile. The report groups
only by band. Difficulty and drift never vary
among the seven tasks. There is no independent complexity label for
learning their effects. The intake rubric retains equal weights.
The sample
mixes models, is selected for observable outcomes and lacks frozen intake
ratings. These figures describe this sample only. They cannot establish
factor weights or a general monotone cost function. Searches across 831
local and 1,337 rack workflow state files found no matching intake points
or five-factor records. The two hosts may share runs.

### A long task in Freebuff

The old time curve reached 643 seconds at 100 points. Two Freebuff
turns on one Sage stub unit took **2,986 seconds (49m46s)** before full
verification. Either turn alone exceeded the old maximum. Changing
the five factor weights cannot correct this scale error.

On December 28, 2026, the shared database received 21 Freebuff chats
from the laptop and nine from rack, indexed under harness `freebuff`.
All 30 exports matched the original `chat-messages.json` bytes. The
Sage example is shared memory record 10390. On rack, the source is
`~/.config/manicode/projects/sage-stubs/chats/2026-12-10T15-12-15.293Z/`.
In `chat-messages.json`, zero-based entries 6 and 9 confirm the durations
and limited checks captured in OpenCode session 2910. Entry 12 records
another 46m33s on a related typing conflict involving Parent.Hom and a
third file. The worker stopped before landing. Keep this separate from
the first two turns because the repair covers additional scope.

| Evidence in shared memory | What it establishes |
| --- | --- |
| 2910:12 and 49 | The original task list paired mutually recursive Element and Parent in one commit. T002 and T003 formed one acceptance unit. |
| 2910:8 and 10 | The 23m35s Element turn left the nominal class hierarchy and inherited members unresolved. The worker ran a limited file check. |
| 2910:25, 68, 71 and 74 | A second turn revised Element, reconciled Parent and ran both file checks in 26m11s. The worker reported replacing 19 protocol bases. The prompt finished at 12:17:28 UTC on December 11. |
| 1048:29–30, subsequent review | The review reported 15 strict mypy errors in Element and four in Parent against a zero baseline. Time to acceptance remains unknown. |

The 126.3K (96%) display at 2910:74 measures context occupancy. The
adjacent `log.jsonl` contains five usage reports, all for summarization.
The one at 16:55:12 UTC on December 10 matches 2910:10 and records
124,297 input tokens, 123,520 cached input tokens and 1,940 output
tokens. These counters cover a single summary. The full cost of the
worker's unit remains unknown.

This query returns six captures of the first result and 28 of the second.
In this case the repeated screens show the same work and end state.
Check their contents before deduplicating. Equal durations alone do not
identify a turn.

```sh
memory sql "$(cat <<'SQL'
WITH captures AS (
  SELECT m.n, r.row->>'data' AS payload
  FROM session s
  JOIN message m ON m.session_id = s.id
  JOIN session_source x ON x.session_id = s.id AND x.tbl = 'session_part'
    AND split_part(x.pk, chr(31), 1) = m.native_key
  JOIN source_row r ON (r.host, r.db_path, r.tbl, r.pk) = (s.host, x.db_path, x.tbl, x.pk)
  WHERE s.id = 2910 AND s.origin = 'rack' AND s.harness = 'opencode'
    AND NOT r.deleted
), panes AS (
  SELECT n, payload::jsonb #>> '{state,content,0,text}' AS screen
  FROM captures WHERE payload::jsonb->>'name' = 'shell'
)
SELECT duration[1] AS minutes, duration[2] AS seconds, min(n), max(n), count(*)
FROM panes
CROSS JOIN LATERAL regexp_matches(screen, '• ([0-9]+)m ([0-9]+)s •', 'g') duration
WHERE screen LIKE '%DeepSeek V4.1 Flash Efficient%'
GROUP BY 1, 2 ORDER BY 3
SQL
)"
```

### A durable Work session

Shared memory record 10351 is durable Codex Work thread
`6b311734-97c8-83ea-8775-c37d7507808c`. The original local rollout scan
missed the cloud thread. Chat on Steroids workstream
`cas-dsl-v1-receipt-lookup` has the same tool event as index 1310 of
the export. The Work collector uses the signed-in Chromium tab to
paginate active and archived threads, turns and items. A tool log alone
covers only part of that conversation.

The December 28, 2026 refresh contained 11,903 items and 232 indexed
messages. The first turn spanned 13,236.894 seconds. The second ran
from 04:37:31.069 UTC through 12:14:13.019 UTC and was still in progress.
Together the spans total **11h17m18.844s**, excluding the overnight gap.
They include tool waits, parallel activity and several objectives.
They cannot establish active effort per objective.

### Spec Kit start to landing

The [six named tasks](../scripts/task_estimation/workflow_evidence.json)
come from the same Work session. The endpoint is the native
`git-push-execute` timestamp for the task's own commit. Each linked
commit is on main, checks the named task and has matching `Spec-Kit-Run`,
`Spec-Kit-Step: git-commit-execute` and `Spec-Kit-Tasks` trailers.
Times are UTC on December 28. The measurements include waits and can
overlap. Never add these rows to get total active effort.

| Task | Start | Push or last observed open state | Elapsed | Spec Kit unit |
| --- | --- | --- | ---: | --- |
| 089 T032 reader | 04:59:57 | 07:33:04 | 2h33m07s | [8489d6a](https://github.com/dzackgarza/lean-cas-dsl-leaves/commit/8489d6aca597f18cf34a5f123c23629d0ef58871) |
| 050 T003 clock | 05:47:41 | 09:10:12 | 3h22m31s | [78d40a4](https://github.com/dzackgarza/ai/commit/78d40a487308b0fcd8c64aeeff6fa13c62a5267c) |
| 089 T033 isolation | 09:26:44 | 10:46:28 | 1h19m44s | [7c43326](https://github.com/dzackgarza/lean-cas-dsl-leaves/commit/7c43326a01f51299c10e6f8373bfde37bddca3de) |
| 089 T034 checks | 11:04:17 | 11:59:25 | 55m08s | [33a3d49](https://github.com/dzackgarza/lean-cas-dsl-leaves/commit/33a3d499fdc3c9f45cced4a4f53859e16e1f50c7) |
| [025 T001](https://github.com/dzackgarza/ai/issues/102) | 08:00:02 | 12:07:40 | ≥4h07m37s | Unchecked, same assignment after restart |
| [024 T001](https://github.com/dzackgarza/ai/issues/119) | 09:20:01 | 12:02:09 | ≥2h42m07s | Unchecked |

Every row exceeds the largest elapsed-time proxy. Even at 100 points,
the shortest unit (T034) exceeds it by 2,664.669 seconds. In
`TaskEstimation.lean`, `minimum_miss` proves that the observed duration
minus the 643-second ceiling, floored at zero, bounds the shortfall
from below for **every** score and every possible later finish.
`minimum_miss_attained` proves this bound is sharp given only the
observation. Changing the intake weights alone cannot fix that curve.

The first refused starts for T032 and T003 were on December 27
(events 304 and 1109). Those calendar delays include the overnight
gap and are excluded. For T033, the 75.577 seconds from binding through
commit measure only part of the 4,783.870 seconds from start to push.

The export lacks task-linked generation, uncached input and cache-read
counters. The 4,522, 9,592 and 2,860 token limits are budgets. Never
substitute them for usage. Run `python3 scripts/task_estimation/workflows.py`
on the memory host to reproduce the elapsed observations. The script uses
the recorded unit rows and push events.

### Measuring transcript tokens

The [token report](../scripts/task_estimation/visible_usage.json) covers
11,968 Work items through December 28 at 12:17:16 UTC. On the memory host,
run `uv run --script scripts/task_estimation/visible_usage.py` to tokenize
the current export. Compare snapshot hashes before comparing counts.

The script uses `o200k_base` on each visible text field once. It counts
assistant prose, unwrapped shell commands, normalized tool calls and file
diffs as visible output. It counts incoming text and tool results separately.
It skips mirrored message fields, structured copies of tool results and
metadata. The full count includes encoded files relayed between machines.
The second count removes strings of 256 or more consecutive Base64-like
characters, then tokenizes again. This heuristic can also remove long
identifiers or retain shorter chunks.

| Entire thread | With transfers | Long strings removed |
| --- | ---: | ---: |
| Visible output | 5,777,232 | 1,640,611 |
| Received text | 8,889,292 | 4,752,812 |
| Total | 14,666,524 | 6,393,423 |

The partial task counts below include only items whose outgoing fields
identify a single tracked assignment by run ID during its time window.
The script also counts the corresponding results. Many commands omit
the ID. Some commands work on more than one task. The report retains
the whole concurrent window separately. Do not add overlapping windows.

| Task | Tagged total including transfers | Filtered visible output | Filtered results |
| --- | ---: | ---: | ---: |
| 089 T032 | 712,382 | 78,524 | 80,063 |
| 050 T003 | 925,110 | 82,288 | 92,166 |
| 089 T033 | 432,481 | 34,311 | 23,381 |
| 089 T034 | 421,896 | 34,287 | 12,930 |
| 025 T001, open | 1,150,030 | 98,717 | 53,065 |
| 024 T001, open | 462,069 | 42,968 | 17,092 |

These counts measure visible material. The export omits hidden reasoning
and per-request context, including cache reads. Command rendering and
programmatic transfers may inflate visible output. The calibration report
keeps this proxy separate from provider counters and exact token errors.

The laptop's ten-minute `memory-work.timer` found 64 threads, 30 with
items and 34 empty. The collector retained complete snapshots locally.
SSH to rack timed out during automatic transfer. A manual encrypted
transfer appended the verified suffix to session 10351. The export and
local snapshot matched at 55,439,548 bytes with SHA-256
`c519129848a8a696545443304d838b2b899df677571c001cbe484bf8412c12cf`.
Check the timer's import result separately from its fetch result. Later
snapshots may still be queued. Use `memory show 10351 --count 20` for
messages and `memory export 10351 --to -` for the full record.

### Implications for the estimator

Rate the dependencies that must change together and the verification
required at intake. For example, the paired stubs require cross-file
reconciliation, a shared nominal hierarchy and strict checking. A
retrospective high profile with ratings 2,1,1,0,2 scores 72. The retired
proxy gave 377 seconds. The 2,986 seconds already recorded exceed this
by at least 2,609 seconds. The new Spec Kit estimate covers a different
clock. The Freebuff observation supplies no time to push.

Keep discovered conflicts, failed checks and repeated attempts in the
measured cost. Freeze the intake ratings separately. To evaluate the
fitted curve on new projects, hold out entire independent sessions with
intake scores and attributable measurements.
The dedicated `history` and `backtest` commands measure individual
attempts. They cannot provide task completion errors.

## What to count

Follow one outcome from the first request through the last attempt at the
same acceptance condition. Include retries across turns, sessions and
handoffs. Stop at a new objective. Record an unresolved outcome as such.
A terminal message alone says nothing about acceptance.

Give the observation a `source` and a `finding`. Describe the unmet condition,
what changed and what evidence established it. Use one cumulative observation
per assessment. Keep missing assessments absent. A reviewed attempt with
no additional work has a source and finding and can omit all other fields.

| Observation | Evidence to record | Effect |
| --- | --- | --- |
| `discovery` | `extraStep` for a material new obligation, `interaction` when constraints must be resolved together, `expensiveFailure` for a newly established failure with major consequences | At least moderate, high or critical respectively |
| `redirects` | Attempts that answered the wrong question, changed the deliverable or used a substitute for the acceptance test | One raises drift to moderate. Two or more raise it to high. |
| `failedValidations` | Distinct proposed results that failed the required check | One raises verification burden to moderate. Two or more raise it to high. |
| `loop` | The agent returned to the same failed state without improving the result or testing a new explanation | High drift even when the replies use different words |
| `comparisons` | Measured work against a sourced upper estimate for the same outcome | Above the estimate gives moderate burden. At least twice the estimate gives high burden. |

Count a redirect once when several messages correct the same attempt.
A clarification can resolve a genuine open choice. A failing reproduction
can establish the defect. Repeated tool calls can poll a slow job. None of
these by itself establishes drift, a rejected result or a loop. An automated
reminder can expose a real loop when successive replies keep repeating the
same mistake.

Each comparison takes a `measure`, `reference`, positive `upper` for the
whole attempt and nonempty `samples`. Supply increments, or one total.
Lean sums the increments and reports their count and maximum. For
[feedback loops](feedback-loops.md), use `feedbackSeconds` from submitting
a result to receiving actionable evidence. Count overlapping waits once.
Use `elapsedSeconds` for attributable task time and `inputTokens`,
`outputTokens` or `totalTokens` for the corresponding raw counts.
`generatedTokens` remains available for older output comparisons.
Keep the same accounting convention on both sides of each comparison.

The largest time or token overrun raises difficulty. Feedback overruns
raise verification burden. A delayed check that forces rework raises the
band to high even if each signal alone is moderate. The rule takes the
maximum on each factor and the higher of the initial and observed bands.
Rescoring the same evidence has no cumulative effect. The assignment takes
the higher complexity and drift ratings. Structural size and downstream
exposure retain their own evidence.

These thresholds are policy choices. Two attempts distinguish an isolated
miss from a recurrence. Twice the budget means the excess itself costs
another full budget. The observations below test how well the resulting
groups separate work. They do not establish optimal thresholds.

## Reproduce the decision

Run from `spec-kit/workflows/formal`. This example has a nine-line diff,
a large cumulative token bill and a small working set. The extra constraints
change the score from 27 to 69 and the software route from direct to
`owner-sdd`. Size stays XS and both working set bounds fit.

```sh
jq -n '
  {rubric:{profile:"localCheapMistakes",scope:"focusedEdit",
     rationale:"One button with a direct clipboard check.",
     exposure:"checkableReuseFailsFast",childDrift:[],
     factors:{coupling:"moderate",difficulty:"moderate",ambiguity:"low",
       drift:"low",verificationBurden:"moderate"}},
   assignment:{first:{bucket:"integrateComponents",operation:"repair"},
     changes:[{kind:"implementation",additions:8,deletions:1}],specification:"absent"},
   direct:{source:"Example runs",unit:"attempt",count:1,lower:1100000,upper:2000000},
   workingSet:{source:"Example trace",unit:"task",count:1,lower:28000,upper:60000},
   contextTokens:100000}
  | [{estimate:.},{estimate:(.rubric.observed = {
       source:"Browser check and build log",
       finding:"Clipboard permissions and desktop packaging both affect the check.",
       discovery:"interaction",failedValidations:1,
       comparisons:[{measure:"feedbackSeconds",reference:"Earlier build range",
         upper:100,samples:[40,61]}]})}]' |
lake env lean -s65536 --run ../OperatingPolicy.lean route |
jq '{points:.rubric.points, size:.rubric.size, spansContexts,
     route:.workflow.lower.tasks[0].route}'
```

## Long-running categorical work

The [shared-memory measurements](../scripts/task_estimation/long_tasks.json)
preserve the lead and worker counts, turn boundaries, and branch evidence.
These are lower bounds on whole assignments. They can show how far a
budget has already been exceeded. They cannot measure final prediction error.

| Assignment | Lead time | Raw input | Output | Total |
| --- | ---: | ---: | ---: | ---: |
| Lean CAS kernel V1 | 45h 58m | 1,048,899,578 | 5,040,582 | 1,053,940,160 |
| Sage indefinite pinned source port and extensions | 31h 47m | 1,103,239,512 | 4,013,341 | 1,107,252,853 |
| Research integral-affine and polyhedral category stubs | 5h 53m | 424,113,610 | 914,007 | 425,027,617 |
| Research preamble implementation | 1h 33m | 104,694,999 | 435,420 | 105,130,419 |
| Sage Categories M3 | 4h 59m | 147,781,338 | 718,594 | 148,499,932 |
| Sage Categories framework remediation | 1h 53m | 108,990,165 | 389,077 | 109,379,242 |
| Sage Categories sets and monoidal structures | 1h 56m | 37,538,087 | 121,817 | 37,659,904 |

Lead time sums recorded turn durations, including tool waits. Parallel
workers contribute tokens without adding their hours to the lead clock.
For example, session 476 had a gap of 7h 44m between turns. Session 601
includes a turn spanning 32 minutes with only 402 seconds of recorded
duration. The table uses the duration in both cases.

Research commit `ca8ecad8ba` rated framework workstream F at 100 before
execution under that repository's rubric. The first two turns of worker
493 spent 54 minutes and 23,643,807 tokens on F, including the relative
tensor construction that landed in Sage Categories at `e59ab4f`.
The handoff at `a09fcac85c` leaves general realization open. This cost
is included in the preamble row. The historical score belongs to F as a
whole. Neither the tensor change nor the whole graph inherits that score.

## What the recorded tasks showed

An exploratory review of 80 short initial requests in Codex sessions
from August through December 2026 assigned intake ratings retrospectively.
Of the 56 rated trivial or small, 23 took multiple turns on the same
objective. Their median within-task ratio of total tokens to first-turn
tokens was 3.02. Fourteen of the 56 exceeded one million cumulative tokens
with no single input above 100,000. Repeated cache reads explain why
cumulative tokens can make a poor estimate of context demand.

Fifty-five had enough evidence to assess. One long interval had uncertain
attribution. The table uses the observed obligations, corrections, failed
checks and loops alone. No time or token comparison entered these scores.

| Result | Tasks | Single turn | Median recorded seconds | Median output tokens |
| --- | ---: | ---: | ---: | ---: |
| Remained trivial or small | 28 | 28 | 38 | 797 |
| Rose to moderate | 9 | 1 | 168 | 3,214 |
| Rose to high | 18 | 4 | 358 | 6,343 |

Time sums recorded turn durations including tool waits and excludes gaps
between turns. One task that stayed small still took 850 seconds and
13,397 output tokens. Its record showed a successful end-to-end check
without a clear reversal. The score alone misses that cost. Keep the
measured totals and compare them with a sourced budget where available.

A second calculation used SQL message timestamps alone.
For the 51 tasks with complete request and reply pairs the same groups
had medians of 37.5, 167 and 315.5 seconds. The review was retrospective
and the sample was selected. These proportions do not estimate the
frequency of escalation in all tasks.

### The same request can require different work

A separate SQL comparison covered 56 OpenCode runs on December 12–16, 2026,
with the same initial request, provider, model and first four recorded
workflow decisions. Tool receipts tied the branch to the correct run.
Waiting on a prerequisite took a median 589 seconds and 8,378 output
tokens in 23 runs. Delivering a recovery across owners took 963 seconds
and 14,109 output tokens in 33. The delivery receipt establishes the
extra work. Whether the downstream task succeeded needs its own check.

Using only earlier days to compute medians, grouping the 40 later runs by
their eventual branch reduced mean absolute error from 4,746 to 3,540
output tokens and from 307 to 255 seconds. The branch was recorded about
20 seconds before the end. This is a retrospective comparison. At intake,
the previous days' frequency of recovery scored 0.278 on the Brier scale.
A constant probability of one half scored 0.250. Keep the observed range
and group frequencies visible when the next branch is uncertain.

Run the [read-only SQL query](task-complexity.sql) from
`spec-kit/workflows/formal`. It matches the recurring request inside
the database, checks the per-response usage against the session totals
and returns just the day, session identifier, output count, milliseconds
and recovery result. The two paths in the query account for the workflow
splitting preparation from dispatch during the observation window.

```sh
memory sql "$(cat ../../../docs/task-complexity.sql)" |
jq -Rn '
  {model:"openmathos/moonshotai/kimi-k3.1-pro",harness:"opencode",
   family:"recurring capacity and recovery check"} as $cohort |
  {profile:"multiStepCoordination",scope:"coordinatedProcedure",
   rationale:"Reconcile capacity with available work.",
   exposure:"judgmentWithPartialChecks",childDrift:[]} as $rubric |
  [inputs | split("\t") | select(.[0] != "day") |
    {id:.[1],task:.[1],cohort:$cohort,tokens:(.[2]|tonumber),
     seconds:(.[3]|tonumber/1000|round),
     rubric:($rubric + {observed:{
       source:("Receipt for session " + .[1]),
       finding:.[4],
       discovery:(if .[4]=="intervened" then "interaction" else "none" end)
     }})}] as $rows |
  {history:{source:"Matched workflow receipts",cohort:$cohort,
            target:"next",rubric:$rubric,attempts:$rows}}' |
lake env lean -s65536 --run ../OperatingPolicy.lean route |
jq '{attempts,assessed,raised,judged,medianBand,outcomes}'
```

### Check a task boundary with SQL

Use the [shared database](../opencode/skills/reading-transcripts/SKILL.md).
For a contiguous Codex interval, set `session`, `first` and `last` to the
numeric session ID and inclusive message bounds. The query returns times
without printing message contents. Inspect missing pairs, automated
prompts and interruptions before combining intervals.

```sh
memory sql "WITH work AS (
  SELECT n, time, role,
    count(*) FILTER (WHERE role = 'user' AND text NOT LIKE '<hook_prompt%')
      OVER (ORDER BY n) AS turn
  FROM message
  WHERE session_id = $session AND n BETWEEN $first AND $last
    AND role IN ('user', 'assistant')
), turns AS (
  SELECT turn, min(time) FILTER (WHERE role = 'user') AS started,
    max(time) FILTER (WHERE role = 'assistant') AS replied,
    count(*) FILTER (WHERE time IS NULL) AS missing
  FROM work GROUP BY turn
)
SELECT turn, round(extract(epoch FROM replied - started)) AS seconds,
  missing FROM turns ORDER BY turn"
```

Use recorded turn durations for full elapsed time where available. The
message query measures only time to the last recorded reply. Token counts
require usage records. Message length and number of turns cannot supply them.
