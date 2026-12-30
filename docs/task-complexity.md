# How work changes a task's score

A small change can take a difficult path. Keep the [initial rubric](operating-constraints.md#task-estimates)
and add evidence to `observed` as the task unfolds. The [Lean calculation](../spec-kit/workflows/formal/TaskEstimation.lean)
returns the current score and retains the initial score under `revision`.
A dependency first discovered during verification counts toward the task's
complexity. So does work spent recovering from an agent's own mistakes.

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

The profile selects the band and the five ratings place the predicted
complexity within it. The example gives 47 points. Both cost functions
take only those points, giving 2,972 output tokens and 155 elapsed seconds.
The full `rubric` query uses the same functions whenever it returns points.
Rescoring gives an estimate for the whole task at the revised score.
It does not subtract work already done.

The [55 assessed Codex tasks](#what-the-recorded-tasks-showed) provide three
pairs of medians. I placed each pair at the midpoint of its reported score
interval, rounding half points down. The resulting anchors are 20, 50 and
70. Each function interpolates linearly between adjacent anchors and rounds
to the nearest integer, with ties up. Below 20 it retains the pooled
median. Above 70 it extends the last slope and marks the result
`extrapolated`. The sample contains no critical group.

These are provisional planning estimates. The groups were assessed after
the work, so their medians describe realized complexity. Accuracy on
predicted intake scores remains unmeasured. Output excludes input and cache
reads. Elapsed time includes tool waits and excludes gaps between turns.
Neither quantity measures peak context demand.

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
Use `elapsedSeconds` for attributable task time, `generatedTokens` for
output, or `uncachedTokens` for input and output after removing cache reads.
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
