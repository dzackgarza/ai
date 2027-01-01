# Stop hook requirements

A user who asks for an export should get the export. If the agent discovers
that it only wrote a converter, it should name the missing export and run it.
If the agent instead sends the same completion claim twice, the outstanding
action must survive and the intervention must change.

## Authority and scope

This index collects the Stop requirements for future changes. The earlier
[assignment](https://github.com/dzackgarza/ai/issues/139) concerns premature
termination. The [guide before the index](https://github.com/dzackgarza/ai/blob/6b7f0539341f0138cb16461f215caa710ddae2ff/docs/stop-hook-obligations.md#L178-L191)
requires a pending instruction to survive a rewritten reply and keeps the
history and diagnostics private. It explicitly allows identical instructions.
The stronger progress requirement comes from [record E](REQUIREMENTS-LEDGER.md),
which the owner can inspect locally.

The first edition accompanied the controller change in `bb1e5f36`. It cannot
serve as independent prior authorization or acceptance of that change.
The controller's formal decisions carry the enforceable rules.
An implementation, an example or a passing test cannot introduce a requirement
or retire one. This index covers ending a turn, questioning an agent, ordering
work, reassessing it and asking the user for necessary input. Changes to the
release conditions require a corresponding decision and acceptance case.
Open design questions confer no new permission to release a reply.

The user sets the assignment and can change or pause it. The agent knows
the subject matter and supplies the facts. The controller owns the interview
and decides what follows from the answers. The task's acceptance authority
decides whether its result passes. The host owns execution and display.
An interview cannot certify a file, infer an entire assignment from a phrase,
guarantee an honest answer or force an uncooperative host to start another turn.

## Requirements and acceptance oracles

Each row identifies the decision owner, what it reads, what it records or
returns, and a failure the acceptance case must distinguish. Follow the
[design guide](../stop-hook-obligations.md#persistence-and-progress) to the
[design commitments](DESIGN-COMMITMENTS.md) and the
[evidence ledger](REQUIREMENTS-LEDGER.md). The ledger uses the same IDs,
including for properties with incomplete coverage.

| ID and owner | Required behavior | Acceptance case and forbidden result |
| --- | --- | --- |
| REQ-001 · Controller | Consider the current request, interruption, activity and reply. Start an omission inquiry on a recognized deferral or a talk-only return to interrupted work. Keep narration feedback independent. | An earlier style correction cannot silence a newly reported unfinished export. A negated completion statement alone must not trigger it. |
| REQ-002 · Agent supplies facts, controller decides | Elicit the assignment, corrections, pauses and extra steps in the agent's words. Ask separate questions about scope, necessity and consequences. Return only the current demand and relevant earlier answers. | Two subjects with the same classifications follow the same branch. The prompt reflects the actual tasks without exposing the trigger, internal decision rule or private history. |
| REQ-003 · Controller | Bind one pending demand to a session. Validate the submitted form against that demand. Persist ordered answers and interventions across process boundaries. Reject stale or invalid submissions. | Resume with the last accepted inventory intact. A late answer cannot overwrite it. An invalid current answer leaves the demand open and invokes REQ-008. |
| REQ-004 · Controller | Order every unfinished assigned or necessary item, every item the user would inherit and every admitted omission. Reflect the concrete actions back to the agent. | An empty later selection cannot cancel a prior admission in the same survey. An optional improvement alone cannot create debt. |
| REQ-005 · Controller | When the first inventory shows no debt, elicit candidate steps needed for the requested result. Ask separately which would still fall to the user. Derive release eligibility from the complete recorded classifications. | A bare assurance, a rewritten draft or a stack of supporting claims cannot close the survey. An applicable candidate becomes work. |
| REQ-006 · Controller | Keep an order open until an attempt is observed. After an attempt, start a new assessment with every ordered action and retain the original assignment. | A failed attempt still brings back the entire list. A successful operation alone cannot mark an item complete. A missing attempt follows REQ-008. |
| REQ-007 · Controller | Isolate each claimed dependency. Order independent work and operations decided by policy. Elicit alternatives, direct action, authorized delegation and overlooked constraints before referring a genuine need to the user. | An invented approval cannot defer other work. A supported referral names the missing input. A premature question must not bypass a pending demand. |
| REQ-008 · Controller | On each observed, attributable failure to answer or act, retain the same demand and obligations, record a strictly later intervention and give corrective guidance. Escalate from direct instruction to a smaller step and then a change of approach. | Repeat an identical reply five times. Each intervention must be distinguishable after reopening the record. No number of misses grants release. A valid answer resets the escalation for the next demand. |
| REQ-009 · Controller | Check the proposed delivery for a recognized contradiction. Reopen the reported action and reassess it. Release a result only after the survey, challenge and final check permit it. | A draft that names an unresolved failure after a clean survey cannot pass as complete. A receipt alone cannot substitute for the result. |
| REQ-010 · Host | Deliver the current instruction and route answers back to the active exchange. Distinguish a host interruption, a user change of scope and a controller decision to release. | A host ceasing to call the controller is no evidence of compliance. A new human request can supersede old work. Generated feedback and tool output cannot impersonate that request. |
| REQ-011 · Maintainer | Give readers a path from the symptom to the constraint, case, formal decision and known gaps. Keep a requirement visible when a proof or implementation changes. | A reader investigating duplicate prompts can locate both the persistence and progress properties and identify the limits of each without searching for an implementation name. |

## Abstract Product State Machine

One exchange concerns one assignment in one session. The durable record
contains the original tasks, ordered answers, current assessment, pending
demand, scope of the latest order and interventions since the last accepted
transition. The controller alone updates it. The host supplies observations.
The agent may submit answers but cannot file an attempt by declaration.

| State | Admitted event | Next state and visible effect |
| --- | --- | --- |
| Idle | Relevant stop or proposed referral | Survey. Ask for the assignment. An ordinary completed reply can pass without an exchange. |
| Survey | Valid current answer | Reflect the next question, order the derived work or challenge an empty inventory. |
| Challenge | Applicable candidate or recognized contradiction | Order or reassess the newly identified work. Otherwise proceed to delivery review. |
| Ordered | Observed attempt | Survey every ordered action again. If work remains, examine dependencies. |
| Dependency review | Independent action or discovered alternative | Order it. Preserve held actions for reassessment. Only exhausted alternatives can lead to referral. |
| Any pending demand | Missing response, invalid current answer or premature referral | Stay on that demand with a strictly increased intervention. An obsolete answer is rejected without changing the current demand. |
| Delivery review | Admissible result | Release for this exchange. A reported open action returns to work. A receipt keeps the instruction pending. |
| Referral | Authorized question | Ask for the identified input. Reconsider the assignment when the user answers. |
| Any active exchange | Genuine user pause, correction or replacement | Respect the user's scope. Preserve still-applicable obligations in the renewed inventory. |

### Failure boundaries

Losing the current record, receiving a stale answer and receiving an answer
to the wrong question are different failures. None establishes completion.
Do not approve a referral on a failed read. Recover the current record before
accepting an answer. An interrupted interview has no terminal verdict.
A run of misses cannot cycle through an identical state. Eventual cooperation
is a separate property and requires assumptions about the agent and host.

## Happy paths and expected user stories

1. **Receive an export** (REQ-001–006, REQ-009). The user requests a file.
   The agent names the converter and the missing export. The controller orders
   the export. After the attempt it asks about that action again. The agent
   identifies no remaining handoff in the challenge. The user receives the
   result. The task's own acceptance check still determines whether it works.
2. **Avoid an unnecessary interruption** (REQ-003, REQ-006–010). The agent
   claims it needs authorization and tries to stop twice. Each refusal retains
   the action and changes the guidance. The agent performs the available work,
   then identifies a destination only the user can supply. The user receives
   that one question after alternatives have been considered.
3. **Investigate a repeated demand** (REQ-008, REQ-010–011). The maintainer
   compares the pending question, intervention and host delivery across two
   stops. A changed intervention with a fixed question is expected. An unchanged
   intervention on a recorded miss or a release with debt is a failing case.

## Open decisions and maintenance

The retention period beyond an exchange, recovery after irreversible store
loss and intervention when a host ends its own retry budget remain open.
A cap that silently grants completion would violate REQ-008.

For each new incident, classify the observation against an ID. Record the
case and its provenance, state the strongest proved implication and identify
any remaining counterexample. When the required outcome changes, update the
ID, the formal decision and the acceptance case together. Preserve the old
case and the reason for supersession. Retire an ID explicitly and never
reuse it. Keep private requests out of published examples.
