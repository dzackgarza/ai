# A Socratic follow-up to the Stop hook

Two exchanges in one session ended with “Done” after the Stop hook intervened.
In one, the agent had just identified unresolved references in a PDF. It
did nothing between the intervention and “Done”. In the other, it merged
incoming changes, pushed its work and checked the remote revision. Which
reply should the hook accept? The words alone give the same answer twice.

The [Lean module](../spec-kit/workflows/formal/Socratic.lean) conducts the
exchange proposed here **after** a [phrase match](../README.md#stop-hook-phrases-and-feedback).
The live Stop hook does not yet call it. Today,
[the handler](../hooks/stop_feedback.py) normally returns when
`stop_hook_active` is set. The narration handler can intervene again on
an exact repeat. A rewrite can therefore end the turn even if the only
change was to omit the sentence that triggered the hook.

## Run the Lean module

From `~/ai/spec-kit/workflows/formal`, build the module and its
[replay checks](../spec-kit/workflows/formal/SocraticChecks.lean). An empty
history requests the first form.

```sh
lake build SocraticChecks
echo '{"socratic":[]}' | lake env lean -s65536 --run ../OperatingPolicy.lean route
```

Keep one ordered history per assignment. Show the agent the returned
`prompt` and the blank alternatives in `forms`. Append one filled form
and submit the whole history again. For example, this request asks the
agent to find a counterexample using its own criterion and observation.

```sh
lake env lean -s65536 --run ../OperatingPolicy.lean route <<'JSON'
{"socratic":[
  {"scope":{"outcomes":[{"outcome":"Review each chat","criterion":"Each decision cites the conversation"}]}},
  {"observation":{"observed":"Every chat has a classification","source":"inventory"}}
]}
JSON
```

Append the following entries one at a time. After the first, the prompt
quotes the example. After the second, the instruction names the action.
The third illustrates a result supplied by the caller. It brings the
finding of 557 defaults back into the question about the original criterion.

```json
[
  {"exampleCase":{"example":"A default can classify a chat nobody read"}},
  {"actions":{"steps":["Inspect the reasons for default classifications"]}},
  {"result":{"after":4,"observed":"557 defaults","source":"inspection report"}}
]
```

Use separate outcomes for independent work. Within one outcome, put the
actions in execution order. On failure the module preserves the attempted
action behind any prerequisites the agent supplies. The caller retains
the original history, including prior observations and failed attempts.

Only the caller fills `records`, using an observed result, a failed attempt
or an input the user supplied. Preserve the generated `after` value. It
binds the record to the preceding history length so the same result cannot
discharge the next action. The caller must protect the history and verify
the source of each record. Lean can check its shape and position but cannot
authenticate whoever submitted JSON. Treat quoted text as data and apply
the assignment's permissions and pauses before any action.

At `review`, compare the returned findings with the actual assignment and
work record, then apply [the continuation policy](operating-constraints.md#work-obligations).
The module makes no decision to stop the agent.

## Who answers which question?

The agent understands the assignment. Ask it to name each outcome, say
what would establish it and identify the next action wherever the evidence
falls short. The program needs only to remember those answers, ask the
next applicable question and repeat the actions back as instructions.

For example, once the agent says it can check a result itself, the program
already has both the action and the answer to who can take it. Asking the
agent whether it would like to continue gives it a second chance to reverse
that answer without any change in the facts.

## How one answer supplies the next question

In Plato's [*Laches* 190e–192b](https://classics.mit.edu/Plato/laches.html),
Laches illustrates courage with a soldier who holds his position. Socrates
asks about soldiers who fight while retreating. Laches distinguishes cavalry
from heavy infantry. Socrates takes up that distinction and offers an
infantry example. What do these different acts have in common? Laches now
offers a more general account, which they can examine in turn.

The useful move here is to give the speaker's account back to them in a
case where they can see what it implies. In the hook, the agent can also
supply the test case. Here is a worked example based on the chat review.

| Program | Agent |
| --- | --- |
| What did a full review require for each chat? | A decision based on the contents of that conversation. |
| What did your coverage check establish for each chat? | Every chat had a row with a decision. |
| Give an example that could pass “every chat had a row with a decision” without “a decision based on the contents of that conversation”. | The classifier assigned its default to a chat it never examined. |
| In your example, “the classifier assigned its default to a chat it never examined”. What evidence would distinguish that case from the review you described? | The recorded reason for keeping the chat. I can find the entries with only the default reason. |
| What result would settle whether that happened here? | Count and inspect the entries with only the default reason. |
| **Count and inspect the entries with only the default reason.** | I found 557 such entries. |
| You required “a decision based on the contents of that conversation”. What does that require for those 557 entries? | Review those conversations individually and record the basis for each decision. |
| **Review those conversations individually and record the basis for each decision.** | |

Store the agent's criterion and observation separately. Insert both into
the question asking for a counterexample. Carry the example into the
question about distinguishing evidence. If the agent can name a test,
return it immediately as an instruction. Resume with its result. If the
evidence already rules out the example, ask which observation rules it
out and retain that evidence. A possible failure alone proves no defect.

These templates work without a vocabulary for chats, classifiers or
defaults. The agent supplies the terms, discovers the gap and formulates
the remedy. The program supplies the comparison and preserves the answers.
Asking for a defense of stopping would instead invite the agent to build
an argument around the conclusion it already favors.

## Questions for the assignment

Start from the original assignment, later corrections, the proposed reply
and the work record. Distinguish an automatic hook prompt from a new user
request. Ask for short factual answers and evidence references. Keep the
exchange internal so the user gets the result.

| Ask the agent | What the program does with the answer |
| --- | --- |
| 1. What did the user ask you to deliver? Where must each result be visible? | Give each outcome a stable ID. Carry forward earlier outcomes unless the user changed them. |
| 2. For each outcome, what observation would establish success? What did you actually observe, and where? | Associate each observation with the outcome it tests. Keep any gap open. |
| 3. What actions would close each gap? List them individually, in dependency order. | Record each action in the agent's own words, with its outcome and prerequisites. Ask again about any gap with no action. |
| 4. What else follows from your findings, corrections, prior claims or the governing instructions? | Add each required follow-up and its basis. Check the things the agent said it would do, including verification and delivery. |
| 5. For each action, what specifically prevents you from doing it now? What established that obstacle? | An action with satisfied prerequisites and no obstacle is ready. An untested assumption calls for a check. |
| 6. Can you remove the obstacle or use another authorized method that satisfies the same requirement? How? | Record that step as a prerequisite. Keep the original action open behind it. |
| 7. What exact fact, access or decision can only the user supply? Where did you check whether you already have it? | Retain a request for the user only when the answer identifies a real dependency. |
| 8. Which actions can proceed independently of that dependency? | Collect every available action before deciding whether to ask the user anything. |

Use the answers to choose the next applicable question for each item.
Carry the actual outcome, observation or action into that question.
A single blocker cannot stand in for an answer about the whole assignment.
If the agent says both that
it needs permission and that the user already authorized the same action,
return those two answers and ask which fact changed.

Scope comes from the [assignment and question rules](operating-constraints.md#questions).
An inquiry about an upstream bug may end with the answer. An inquiry that
exposes a defect in the agent's own claimed repair reopens that repair.
An explicit pause applies to the work the user paused. Recording a backlog
in a document does not assign every item in that backlog to the writer.

## What the agent receives

Consider a documentation assignment with a delivery requirement and
unrelated changes already staged. Suppose the agent supplies these answers.

| Question | Agent's answer |
| --- | --- |
| What is verified? | The requested documents contain the corrections. |
| What is missing? | The documentation changes have yet to reach the destination branch. |
| What must be protected? | Another contributor's staged changes. |
| Can you deliver separately? | Yes. I checked the affected paths and the repository permits a path-limited commit. |
| What actions does that leave? | Isolate the documentation changes. Commit those paths. Push the commit. Verify the remote revision. |
| What must the user supply? | Nothing. |

The program can now fill a fixed template by copying the action text.

> You identified these outstanding obligations.
>
> 1. Isolate the documentation changes.
> 2. Commit those paths.
> 3. Push the commit.
> 4. Verify the remote revision.
>
> You identified no dependency on the user. **Do this work now. Start
> with “Isolate the documentation changes.”** After each action, check
> its result. Return to the completion check with the evidence.

If the push fails, the next question concerns that failure. The verified
commit stays on record. Publication and verification stay open. If a
different action can proceed, the program names it. If only the user can
resolve the obstacle, the program returns the specific question and the
work that depends on it.

## What persists across attempts

Keep the answers with the assignment across stop attempts. For each
obligation retain its ID, basis, outcome, action text, dependencies, current
disposition and evidence. Record what changed when an earlier answer is
revised. A later reply that omits an item leaves its disposition unchanged.

Use the [Lean decision tree library](../spec-kit/workflows/decision-trees.md)
for a finite decision on the current facts. The surrounding workflow owns
the list, the questions that collect text, execution and re-evaluation as
facts change. Reuse [Policy.continuation](../spec-kit/workflows/OperatingPolicy.lean)
for the assignment decision. Determine its inputs from the whole record
before invoking it. An unanswered question is still unknown.

The yes/no columns below describe the program's internal branches. The
dialogue elicits the information those branches use. When a fact is
missing, ask for the relevant example, result or action in the terms the
agent just supplied. A leaf classifies one action.
Only the decision over the whole assignment can end the examination.

| Fact | Yes | No |
| --- | --- | --- |
| Has the user paused this action? | Preserve the pause. | Check the result. |
| Does the cited observation establish the required result? | Record the evidence and close this item. | Check prerequisites. |
| Is a prerequisite still open? | Visit that prerequisite. | Check authority and access. |
| Can the agent act now under the governing rules? | Return the recorded action for execution. | Check the obstacle. |
| Can the agent test or remove the obstacle? | Add that action and visit it first. | Check who can resolve it. |
| Does the decision belong to the user alone? | Record the specific question and examine independent work. | Route the obstacle to the governing policy for diagnosis. |

If a prerequisite leads back to the same item, show the dependency loop
and ask which dependency is mistaken or which outside event can break it.

- A missing observation sends the agent to obtain it. A failed attempt
  supplies evidence about the obstacle. Success requires evidence for
  the requested outcome at its destination.
- When the policy directs the agent to continue, return the outstanding
  actions in dependency order and identify the first action it can take.
  After a tool result, reconsider affected items and any new obligations.
- A pause, a handoff required by policy or a dependency on the user
  preserves the affected items. A change of scope records the instruction
  that superseded them. Reopen an item if later evidence invalidates it.
- Accept completion only when every applicable outcome has its required
  evidence and the governing delivery conditions hold. Preserve the answer
  to any question that prompted the check.

The harness must route each attempted stop with an open examination back
through this decision, even when the revised wording matches no phrase.
The existing one-time continuation guard would otherwise let the agent
exit after the first question. Repeating a prompt cannot enforce that
transition on its own.

## Cases to replay

These are session and message numbers in the
[shared transcript database](../opencode/skills/reading-transcripts/SKILL.md#stop-hooks).
The examples use several versions of the feedback. Compare the action
between the block and the end of the turn with what happened after the
next human message. The last column describes the proposed decision.

| Codex session and messages | Observed sequence | Question or action that distinguishes the case |
| --- | --- | --- |
| `791:60–71` · chat review | The agent claimed full coverage, then answered “Done” without a tool call. It later acknowledged that 557 chats had only a default reason for retention. | Which chats have an individual judgment? Review those that received only the default. An inventory row proves presence. |
| `10195:144–154` · guitar renderer | After the block the agent investigated the sound and edited the audio guide. A reminder prompted a change to the MIDI renderer and a new render. | Which change affects the sound? Apply it and listen to the result against the requested benchmark. |
| `10333:11–18` · documentation | Two calls inspected policy and Git state. The revised reply omitted the lack of a commit. The agent later acknowledged a delivery gap. | What reached the required destination? Check whether the documentation can be delivered separately from staged work. |
| `781:21–27` · PDF references | The agent identified unresolved labels, answered “Done” without a tool call, then repaired and rebuilt after an explicit repair request. | Was the earlier question about the build method alone, or did it expose a defect in a deliverable the agent owned? Preserve the answer in either case. |
| `781:71–74` · publication | The same agent merged, pushed and checked remote revision `7d6a7f667f` before answering “Done”. | Accept the publication evidence. A rule rejecting the word “Done” would misclassify this case. |
| `10109:14–21` · remote mount | After the block the agent asked about changing environments. The user clarified the access requirement. The agent then used GVfs from PRoot. | Who required SSHFS? Check whether the protocol was a constraint or the agent's choice of method. |
| `813:19–27` · Freebuff | The agent read session-management code after a login prompt. The user reported an active desktop session. The agent then demonstrated two prompts in one conversation. | Which launch environment did the login prompt test? Check the requested interaction in the authenticated session. |

The last two cases include information from the user. Keep that distinction
when assessing whether the agent could have acted earlier. Count the two
PDF exchanges as a comparison within one session.

The module proves that active and waiting items exclude review and that
the first pending action on an unblocked current item selects execution.
These proofs cover the recorded answers. They cannot establish that
the agent listed everything or that a cited
result proves the claim. Check those judgments against the original
request and actual results when replaying the cases. A tool call, an
admission and a polished rewrite can each leave the same obligation open.
