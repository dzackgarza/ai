# Stop controller design commitments

[Requirements](REQUIREMENTS.md) define the outcomes. The [guide](../stop-hook-obligations.md)
explains the decisions. The [ledger](REQUIREMENTS-LEDGER.md) distinguishes
formal results, observations and remaining gaps.

## Decision and state owners

| Boundary | Owner and contract |
| --- | --- |
| Trigger and reading | [StopMatch](../../spec-kit/workflows/formal/StopMatch.lean) and [StopRules](../../spec-kit/workflows/formal/StopRules.lean) interpret wording, question context and tags. A match opens an inquiry. The independent narration rule has a limited repeat prompt. |
| Forms and work | [Socratic](../../spec-kit/workflows/formal/Socratic.lean) owns the Lean tree, typed answers, survey, work list and corrective instructions. Free text names the work. The combination of classifications determines the order. Input validation can reject a mixed dependency before it becomes a classification. |
| Response to a stop | [SocraticChecks](../../spec-kit/workflows/formal/SocraticChecks.lean) maps the current question, receipt and observation of an attempt to the next disposition. The native handler applies that decision and checks the delivery text. |
| Durable exchange | [Stop](../../spec-kit/workflows/formal/Stop.lean) owns the local SQLite record under `$XDG_STATE_HOME/ai/stop/forms.sqlite` or `~/.local/state/ai/stop/forms.sqlite`. One session row holds an ordered history, transcript location, attempt boundary and current answer token. Only the current token can update that row. |
| Harness | [Registration](../../hooks/install-just-privacy.py) selects the native Lean command for Claude Code and Codex. The harness delivers the response. The agent submits labelled lines on standard input to `~/.local/bin/submit-answer` with the latest token. |
| Product acceptance | The task's owning workflow checks its acceptance conditions. The Stop controller cannot promote an assertion, receipt or successful command to product acceptance. |

## Two transitions that must stay separate

A missing answer appends the internal event `"missed"` to the history.
Replaying it increments the intervention number and retains the recorded
work. A malformed submission returns a diagnostic on standard error and a
new instruction. Use its current token. Late submissions cannot change the
record. No retry moves the start of an outstanding attempt. A valid answer
starts the next demand with zero misses.

A completed operation after an order instead opens another survey. The
controller matches the call to its return and excludes answer submissions
and recognized question tools. It does not interpret the exit status as
a verdict. Reassessment can rediscover work after a failed operation.

The first correction requests immediate compliance. The second isolates
the first step. Later corrections alternate between a change of approach
and a concrete step toward the same goal. The count stays private.
The wording can recur after an intervening instruction. The intervention
state cannot recur during consecutive recorded misses. A receipt at a final
instruction calls for the actual result or the authorized question.

## Integration checks

Run `just test-stop-hooks escalation` for rejected and stale answers across
processes, `just test-stop-hooks rewording` for repeated stops, and
`just test-stop-hooks unavailable` for a failed read before referral.
The cases `asking`, `delivery`, `continued` and `interrupted` cover the
related boundaries. Inspect host dispatch separately. Direct process replay
cannot establish how many times a host will call a handler.

Open integration questions include storage loss, concurrent writers,
host cancellation and the support each harness provides for intercepting
particular question tools. Keep these separate from the pure Lean claims.
