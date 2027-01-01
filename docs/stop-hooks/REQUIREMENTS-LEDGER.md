# Stop requirements evidence

This is a trace from source records to obligations and from obligations to evidence. The [requirements](REQUIREMENTS.md) name the outcomes. The [design commitments](DESIGN-COMMITMENTS.md) locate the decisions. This ledger records the strength and limits of each claim. Session and message numbers refer to the shared database. Use `memory show SESSION:MESSAGE --count N` on the owner's machine. Keep conversation text out of the repository.

## Evidence keys

- **A** · 10335:2,11–26. Separate the subject knowledge elicited from the agent from the deterministic decisions over it. Collect structured answers and return their consequences.
- **B** · 10335:45,56,73–81,89–93. Restrict the information visible to the respondent. Assurances cannot decide acceptance. Preserve the rationale and treat live feedback as continuing evidence.
- **C** · 10349:13–39,50–63. Provide a discoverable maintenance path, challenge invented obstacles, investigate repeated receipts, prove the rules and replay real incidents.
- **D** · 20068:1,907,982–1005 and the records cited by StopCases and Stop. Interruption, premature handoff, invented approvals and defects reported after a clean survey.
- **E** · 20109:18–29,40–49,53,61. The first completion report triggered narration. The next triggered an unfinished-work inquiry on a negation. The later question asked about an existing order. Distinguish those events. Messages 46 and 49 supply the explicit progress requirement. C records related symptoms, without establishing that exact earlier formulation.
- **F** · [Issue 139](https://github.com/dzackgarza/ai/issues/139), [design cases](../stop-hook-obligations.md#cases-to-replay) and the [maintenance entry](../../README.md#working-in-this-repo). Compare the behavior at the task boundary with the decision to end a turn.

## Coverage

Each row names the evidence type. A proof covers exactly its stated premises. A replay samples an executable path. An open question stays visible across revisions.

| ID | Source and classification | Evidence for the requirement | Limit or counterexample |
| --- | --- | --- | --- |
| REQ-001 | D, E, F · external contract | `Stop.Cases.completed_hooks` and `Stop.Cases.completed_and_open`, StopCheck.continued and interrupted | Matching covers observed language and event layouts. Novel omissions can escape. |
| REQ-002 | A, B · ownership | DecisionTree.unique_path, `Policy.Socratic.reachable` and decision_ignores_text | Reachability uses Boolean facts. It does not prove that an agent will supply a truthful record. |
| REQ-003 | A, C · requirement | Record.read, Question.form and StopCheck.escalation exercise validation, reflection and stale replies | Replay covers accepted events. A full proof of persistence across process crashes is open. |
| REQ-004 | A, B · requirement | work_iff, admission_persists and no_reply_with_work | Membership and persistence hold within a survey. A task omitted from every answer can remain unknown. |
| REQ-005 | A, B · anti-requirement | reply_iff, reword_question and delivery_iff | The model supplies the classifications. These laws give no subject-level certificate of completion. |
| REQ-006 | A, D · requirement | first_order_iff, reassessment_iff and next_pass_reasks_every_action, StopCheck.refusal | An unrelated completed operation can begin reassessment. It cannot itself discharge the order. |
| REQ-007 | C, D · ownership | independent_work_first, routed_need_is_ordered, owner_requires_challenge and escalation_iff, StopCheck.asking and unavailable | The theorem named escalation concerns referral to the user. It does not address ignored demands. Vocabulary coverage and host interception need separate observation. |
| REQ-008 | C, E · failure behavior | no_skipped_question, retry_preserves_obligations, replay_missed, replay_preserves_demand, ignored_form_stays_blocked and retries_do_not_cycle, StopCheck.rewording and escalation | The former equality case would pass a controller that returned the same instruction indefinitely. The strict increase applies to consecutive misses of a pending demand. It says nothing about arbitrary cycles containing accepted answers. |
| REQ-009 | B, D, E · failure behavior | dispute_is_not_delivered and dispute_orders_the_work, StopCheck.delivery | The first-pass order theorem has explicit premises. Recognition of a contradiction in arbitrary prose remains empirical. |
| REQ-010 | B, C, E · external contract | StopCheck.taskAlone, envelopes, installer and toolOutput, StopTurns and StopReplies | A process returning a block cannot guarantee a further host invocation or prevent display of streamed text. |
| REQ-011 | B, C, E · requirement | Follow the maintenance entry to each ID and its oracle. Check the self-loop witness below. | A passing build alone cannot detect an omitted requirement. Human comparison to the source inventory remains necessary. |

### How to read the evidence

Read each proof name in [Socratic](../../spec-kit/workflows/formal/Socratic.lean),
[SocraticChecks](../../spec-kit/workflows/formal/SocraticChecks.lean) or
[DecisionTree](../../spec-kit/workflows/formal/DecisionTree.lean). The
[observed reply theorems](../../spec-kit/workflows/formal/StopCases.lean)
give concrete instances. Names beginning with `StopCheck` refer to
[executable cases](../../spec-kit/workflows/formal/StopCheck.lean).
The [native command](../../spec-kit/workflows/formal/Stop.lean) applies the decisions.

For REQ-008 the precondition is a recoverable active exchange and a
recorded miss. If the current count is *m*, replaying *n* consecutive
misses gives *m + n* with the same question and ordered work. For positive
*n* this rules out the old self-loop. The execution and referral cases
need separate observations because a new attempt or an authorized question
changes the applicable transition.

## Counterexamples and open obligations

### A proposed referral with an unreadable record

This is a controlled failure, with no claim of a user outage. At
`6b7f0539`, create a fresh isolated state directory, set both
`XDG_STATE_HOME` and `TMPDIR` to it and put the text `invalid` in
`ai/stop/forms.sqlite` there. Send `{"session_id":"bad"}` to the built
`stop hooks/unfinished-work.json --ask`. The process exited successfully
with empty output. The host received no denial even though the controller
could not establish permission to ask. At `bb1e5f36` the same input returned
a denial but told the agent to recover private records. REQ-002 and REQ-007
apply together. The host needs a denial and the agent needs a task it can
perform without that input. The operator owns storage recovery.

### Limits of the decisions and proofs

1. At revision `efd0d09e`, StopCheck.rewording required equality of the whole prompt after an ignored question. Returning the same instruction forever satisfied no_skipped_question. A pending question and a changing intervention are separate requirements.
2. An agent can acknowledge an order, perform an unrelated operation and give internally consistent, false classifications on reassessment. The acceptance owner must still reject an unfinished product. No theorem here establishes semantic honesty, eventual cooperation or convergence of arbitrary sequences of accepted answers.
3. A local Claude Code 2.1.358 run with a scripted responder supplied an initial report of failure and then only completion claims. The host delivered seven numbered corrections and ended the run with an open demand. This is one observation, not a portable retry budget. Host interruption, state-store failure, concurrent writes and retention across a change of human turn need separate trace-level evidence. No end-to-end liveness theorem covers them.
4. Revision `a1fa30ad` considered closing an item from evidence offered by the respondent. B assigns acceptance to the owning workflow. Treat self-certification as a rejected design. The guide's older links and the presence of tests establish historical context only.
