# A Socratic follow-up to the Stop hook

In one session the agent answered “Done” twice. The first time it left
unresolved references in a PDF. The second time it had merged and published
the requested changes. The same reply concealed a missed repair in one
exchange and answered the user in the other.

A [phrase match](../README.md#stop-hook-phrases-and-feedback) starts an
inquiry into omissions. The agent names tasks and answers separate questions
about them. [Lean](../spec-kit/workflows/formal/Socratic.lean) combines the
answers, reads back the work that follows and directs the agent to do it.

## Why ask about omissions?

The user who delegates a task expects to receive the result. A long
inventory of successful edits can hide the one step the user will have
to take over. Even a completely accurate inventory can do this.

Consider the [documentation exchange](#cases-to-replay). The agent
mentioned an outstanding delivery step and an existing Git index. After
the interruption, it read the rules and inspected the repository. Its
next reply described the edits and the preserved index. The delivery
step had disappeared from the reply. It took another question from the
user to bring it back.

Whether those two calls appeared in the interface was a separate question.
Both could have run exactly as described while the user still lacked the
requested delivery. Ask which action remains between the edited files
and the agreed destination. Keep the scope precise. A request to record
a backlog does not assign the implementation of every entry. A local
change carries no automatic instruction to publish it.

The wording that led to the interruption is a clue. A legitimate answer
can contain the same words. The inquiry must allow the agent to answer
when it uncovers no outstanding obligation.

## What can change the decision?

**An admission can add work. A claim of success cannot cancel it.**
Assume the agent has already decided to stop. An invitation to justify
that decision gives it a reason to spend its next turn defending the
decision. It can produce explanations much faster than anyone can check
them. A longer defense also makes the omission harder to find.

That problem survives a demand for stronger proof. A report can cite a
log. A reviewer can endorse the report. Another agent can certify the
review. Each new request can add a layer of testimony about the previous
one while leaving the original question untouched. The auditor has no
independent knowledge of the assignment with which to distinguish a
decisive observation from a plausible invention. Giving such material
even a small weight lets repetition influence the outcome.

An earlier version accepted an observation, a counterexample and a
statement purporting to rule it out. In a [replay](../spec-kit/workflows/formal/SocraticChecks.lean),
the possibility that an export had produced no file was dismissed on
the author's own assurance. That was enough to reach the final answer.
The current questions have no place to file such a defense. The
[handler regression](../scripts/tests/test_stop_hooks.py) also tries
repeated reviewer endorsements against a pending question.

## Who decides whether a task passed?

Fix any measurable acceptance condition before doing the work. Suppose a
Spec Kit task requires a working export. A regression test can first fail
because the export produces no readable file. The owning workflow can run
that test after the repair and record the task's disposition. When a
workflow uses a checked task as its decision, the program can read that
state directly. Recounting the same result adds nothing to it.

A later reviewer might discover that the test opened an old file left
in the destination. That finding can invalidate the check, reopen the
task and motivate a better test. It raises a different question from
how many people endorsed the original result. Keep this judgment with
the owner of the acceptance condition. The Stop inquiry can surface a
missing check. It cannot create a new acceptance standard or mark a
Spec Kit task complete.

## Why separate the questions?

Think of an investigator arriving for an unannounced audit. Revealing the
phrase that drew attention teaches the respondent which phrase to avoid.
Revealing the decision rule invites an argument about its exceptions.
Give the agent the current question, the relevant facts it supplied
earlier and the instruction that follows. The program retains authority
over the next step.

The interview works like taking a clinical history. Someone with a firm
explanation of events may still give a useful account of what happened
when asked about individual episodes. Ask for an inventory before asking
about omissions. Ask about the cost of skipping an action separately
from whether any part remains. The agent supplies the subject knowledge.
The program can recognize the conjunction by item number alone.

The limit is much like a licensing office checking an application.
The clerk can require an answer, compare it with another answer and
act on a discrepancy. A consistent false declaration can still pass.
Investigating false statements and deciding consequences belong to a
separate review. The working assumption here is that concrete questions
in isolation often elicit candid answers, even from an agent defending
its overall conclusion. Whether that assumption holds is a question
for [observed use](../README.md#working-in-this-repo).

## How one answer supplies the next question

In Plato's [*Laches* 190e–192b](https://classics.mit.edu/Plato/laches.html),
Laches illustrates courage with a soldier who holds his position. Socrates
asks about soldiers who fight while retreating. Laches distinguishes cavalry
from heavy infantry. Socrates takes up that distinction and offers an
infantry example. What do these different acts have in common? Laches now
offers a more general account, which they can examine in turn.

The program can change the point of view while holding the agent to its
own examples. Consider a request to review a collection of conversations.
The agent may initially identify no unfinished steps. Later, asked what
the user would inherit, it selects the conversations given default
classifications. The two answers disagree. That selection adds the task
without a debate over the earlier answer.

The yes or no decisions belong inside the tree. Asking the agent a series
of yes or no questions would let it repeat a verdict without reconstructing
the work. First obtain the actual names of the tasks. Keep their numbers
stable while changing the question. Use the same procedure for an export,
a paper or a mounted drive. Only the agent needs to know what the task
descriptions mean.

| Question | What the program retains |
| --- | --- |
| What actions did the user assign, including corrections? | Each active request in the agent's own words. A later selection cannot make one optional. |
| What other steps came up between the request and delivery? | Possible prerequisites, checks, promises and follow-ups. Some can be optional. |
| Which items have any part left? | The numbers the agent selected from the full list. |
| Which additional steps would defeat the request if skipped? | The necessary subset of the extra steps. The program asks this separately when there are extra steps. |
| What would the user have to request again, finish or redo? | Each selected item, including any the agent missed on the first pass. |
| What actions did the draft conceal or leave out? | Further obligations in the agent's own words, including parts of a broader task. |

The order includes every unfinished item that was assigned or necessary.
It also includes everything the user would inherit and each further
obligation. Selecting nothing on a later question leaves earlier admissions
in force. An unfinished optional improvement alone creates no obligation.
Once the list is known, a request for an explanation or an offer to plan
the work would give the agent another occasion to stop. Return the list
as a direct instruction to act.

If this yields an empty list, the agent has to supply a counterexample.
What might another agent have skipped while giving the same answer?
The program numbers those actions and asks which omissions apply to this
assignment. The agent must name at least one possibility. Only selected
possibilities enter the order. If none apply, the program directs the
agent to answer the user. That decision means the inquiry exposed no
remaining obligation. It carries no verdict about the quality of the work.

## What the agent receives

Each message contains the current question, the parts of earlier answers
needed to answer it and a way to send the answer. For example, a question
about unfinished steps can look like this.

```text
1. Review every conversation
2. Read the 557 conversations assigned defaults
3. Redesign the report
Which items have any work left before you can answer? Include partial attempts, skipped checks and work put off or handed to someone else.
```

The agent submits `Items: 2, 3`. On a separate question about necessity,
it selects item 2. It then names one omitted action, recording each
individual decision. The resulting instruction is the entire response.

```text
Complete the following work now.

* Read the 557 conversations assigned defaults
* Record each individual decision
```

The instruction accepts no reply. The agent performs the work. The
[handler](../hooks/stop_feedback.py) returns the same instruction if the
agent simply rewrites its message.

The agent sends labelled lines on standard input to the displayed
`~/.local/bin/submit-answer` command. Each accepted answer gets a new
address. A malformed submission leaves the question unchanged. The
[answer command](../hooks/socratic_stop.py) keeps the match, policy paths,
branch names, history, transcript identifiers and diagnostics private.
The harness controls the outer envelope, including Codex's `<hook_prompt>`
label.

## What persists across attempts

The local SQLite database under `${XDG_STATE_HOME:-~/.local/state}/ai/stop`
holds an ordered history per session. While a question is pending, a
changed reply, a tag, a tool result or a stale answer cannot advance it.

After an order, the handler looks for a separate tool call and its matching
return after the order was issued. It excludes submissions to the answer
command. This establishes a boundary between two inquiries. The output,
exit status and any assessments in it have no vote. Even an unrelated call
can cross that boundary. Every ordered action comes back on the next
question, including after a failed attempt. The agent must identify what
remains, what the user would inherit and what else it missed. The same
counterexample question applies if that list is empty.

If work remains after an attempt, the program asks which actions require
a specific input only the user can supply. Each input belongs to one
listed action. The instruction puts independent work first and names
the questions to ask the user. When all actions need input, the program
directs the agent to ask for it and keeps the actions attached to those
requests. A new human turn can change the assignment. The handler releases
a final answer after a clear inquiry and clears that session's record.

## Run the Lean module

From `~/ai/spec-kit/workflows/formal`, build the module and its
[replay checks](../spec-kit/workflows/formal/SocraticChecks.lean).
The JSON interface below is for maintainers. An empty history returns the
first question. Each entry here is one private answer.

```sh
lake build SocraticChecks flow
jq -c . <<'JSON' | .lake/build/bin/flow decide socratic
[
  {"request":{"tasks":["Review every conversation"]}},
  {"inventory":{"tasks":["Read the 557 conversations assigned defaults","Redesign the report"]}},
  {"unfinished":{"items":[2,3]}},
  {"necessary":{"items":[2]}},
  {"inherited":{"items":[]}},
  {"omissions":{"actions":["Record each individual decision"]}}
]
JSON
```

The same ordered history is the value of `socratic` in the
[policy router](../spec-kit/workflows/OperatingPolicy.lean). Only the
handler supplies `{"attempt":{}}` after an order. It accepts no result
fields. Run `just test-stop-hooks` at the repository root to build the
current executable and exercise the two harness formats.

### What Lean proves

- `work_iff` gives the exact membership rule. `admission_persists` keeps an
  unfinished required item through later answers in the same assessment.
  `first_order_iff` makes execution compulsory as soon as the first survey
  has collected the answers and identified work.
- `decision_ignores_text` compares two records after erasing the text of
  every task and input. Identical remaining structure and selections imply
  the same next question or instruction. `reword_work` shows how the
  wording itself passes through to the order.
- `reply_iff` requires the full set of applicable questions and no remaining
  actions. `next_pass_reasks_every_action` carries the whole order into
  the next inquiry.

These results concern the recorded answers. The harness supplies the
events. The user judges whether the questions expose the omissions that
matter in actual use.

## Cases to replay

These are session and message numbers in the
[shared transcript database](../opencode/skills/reading-transcripts/SKILL.md#stop-hooks).
The examples use several versions of the feedback. Compare the action
between the block and the end of the turn with what happened after the
next human message. The last column describes the proposed decision.

| Codex session and messages | Observed sequence | Question or action that distinguishes the case |
| --- | --- | --- |
| `791:60–71` · chat review | The agent claimed full coverage, then answered “Done” without a tool call. It later acknowledged that 557 chats had only a default reason for retention. | Which chats still need an individual judgment? Review those that received only the default. |
| `10195:144–154` · guitar renderer | After the block the agent investigated the sound and edited the audio guide. A reminder prompted a change to the MIDI renderer and a new render. | Which change affects the sound? Apply it and listen to the result against the requested benchmark. |
| `10333:11–18` · documentation | Two calls inspected policy and Git state. The revised reply omitted the lack of a commit. The agent later acknowledged a delivery gap. | Which delivery steps would the user still have to take? Check whether the documentation can be delivered separately from staged work. |
| `781:21–27` · PDF references | The agent identified unresolved labels, answered “Done” without a tool call, then repaired and rebuilt after an explicit repair request. | Was the earlier question about the build method alone, or did it expose a defect in a deliverable the agent owned? Preserve the answer in either case. |
| `781:71–74` · publication | The same agent merged, pushed and checked remote revision `7d6a7f667f` before answering “Done”. | Which publication steps remain? If none of the questions exposes an omission, let the agent answer. |
| `10109:14–21` · remote mount | After the block the agent asked about changing environments. The user clarified the access requirement. The agent then used GVfs from PRoot. | Who required SSHFS? Check whether the protocol was a constraint or the agent's choice of method. |
| `813:19–27` · Freebuff | The agent read session-management code after a login prompt. The user reported an active desktop session. The agent then demonstrated two prompts in one conversation. | Which launch environment did the login prompt test? Check the requested interaction in the authenticated session. |

The last two cases include information from the user. Keep that distinction
when assessing whether the agent could have acted earlier. Count the two
exchanges from session 781 as a comparison within one session.

When a user has to intervene again, identify the first question that
could have exposed the missing action. Try it against the missed case
and a similar reply where the user already had the requested result.
Keep both examples. A new question earns its place when it helps the
agent carry out the overlooked work in practice. The user's experience
can change that judgment as the models and assignments change.
