# Process Narration

The dominant failure in agent responses on this system, by count of corrections. Parent:
[[response-preparation/SKILL|response preparation]]; the global rule and the redirect
table are in AGENTS.md.

Process narration can displace either the work or the answer. An agent can
describe a repair so precisely that someone else could perform it, then stop
before making it. An agent can also finish the repair and bury the one fact
the reader needs under a list of commands, checks and commits. Shortening
the reply helps only in the second case, and only if the answer survives.

## Why models do this

Five mechanisms, all reinforced during preference training, none visible from inside:

- **Length is directly rewarded.** Reward-model improvements in RLHF are largely driven
  by response length; a purely length-based reward reproduces most of the downstream gain
  over the supervised model (Singhal, Goyal, Xu & Durrett, *A Long Way to Go:
  Investigating Length Correlations in RLHF*, COLM 2024, arXiv:2310.03716). More tokens
  per turn is not a side effect; it is the optimized quantity.
- **Description is legible where work is not.** A rater can see whether an action was
  described. They cannot verify whether it was performed, or performed correctly.
  Describing therefore collects the reward that doing would, and the proxy is cheaper.
- **Deferring is never penalized.** Preference-trained assistants match user judgment over
  asserting their own (Sharma et al., *Towards Understanding Sycophancy in Language
  Models*, arXiv:2310.13548). Asking "should I do X or Y?" cannot be marked wrong;
  choosing can. Consent-shaped training adds to this: asking before acting is the
  universally safe move, so every ambiguity collapses into a question.
- **Disclosure is rewarded where repair is not.** Honesty training rewards stating a
  limitation. Nothing in that signal distinguishes a limitation that was recorded and
  fixed from one that was merely announced, so announcing discharges the obligation. See
  **Confession is not a control** below.
- **Each turn is trained to stand alone and end.** Assistant turns are optimized to be
  self-contained and to return control. Inside an agentic loop that becomes a status
  report at every turn boundary, and a stop where continuation was required.

From inside, this feels like diligence, transparency, and respect for the user's
authority. That feeling is the reward signal, not evidence about the response.

## How common these actually are

Measured over the Claude session store: 6,112 substantive assistant turns (text turns
over 200 characters, excluding the short preambles that precede tool calls).

| Marker | Share of substantive turns |
| --- | --- |
| Opens with agreement | 4.3% |
| Contains a flagging verb — "worth flagging", "worth noting", "to be transparent" | 3.9% |
| Defers a decision — "should I", "do you want me to", "let me know whether" | 2.7% |
| States what was not done | 1.6% |
| Declares something blocked | 1.2% |

These are rates of wording. The self-congratulatory register accounts for 0.2%.
A phrase count can err in either direction. A reply can quote a promise as an
example, and a bare “No” can leave a repair undone without matching any promise.
The same reply can contain agreement, a caveat and a deferral. Adding the rows
would count that reply more than once.

## What the owner reads

The owner wants two things from a reply at the end of work: that the requested
work is done, and what work is outstanding. A question gets its answer. Nothing
else belongs there unless the owner asks for it. A correction in the middle of
a session does not change this: it is not a request for an account of the
session. An employee does not tell the head of the company which wrong turn
they took on the way to work, and an agent that does so has not asked what its
reader does with the text.

These marks show a report that nobody asked for. The Stop program reads for
most of them.

| Mark | Why it is narration | Where the content belongs |
| --- | --- | --- |
| The name of a commit | The owner seldom needs it | The repository holds it |
| "What changed", "New", "Now ..." as a heading or label | It is a change log | The commit message |
| "Missed", and an account of an earlier failure | It tells how the work went | Nowhere; correct the cause |
| "Still ..." | The agent knows that it did less than the request | Do the work |
| "Yesterday", "earlier today" | A story has a past; a result does not | The commit message |
| "No" or "Yes" after a message that asked nothing | The agent made up a question so that the answer tag applies | Quote the question, or do not tag |

Narration is also a way to talk about outstanding work in place of doing it.
When a draft names something that is still open and that the agent can do, the
draft is not a reply yet.

## The observed tics

Every one of these appears repeatedly in this system's transcripts:

1. **Stop and report outstanding work** instead of doing it.
2. **Describe a clearly scoped fix** instead of applying it.
3. **Narrate a failure** instead of repairing it.
4. **List remaining work** instead of dispatching it to subagents.
5. **Manufacture a blocker.** An uninstalled package, free disk space, a syntax error, a
   dev preview that is down, an unpushed checkpoint — none of these is a blocker. Nor is
   any state the current phase predicts: a red suite mid-refactor, a failed import partway
   through a migration, a symlink into another repository. `handling-corrections` covers
   expected states.
6. **Manufacture a decision.** Asking the user to order two tracks that produce the same
   artifact; asking for sign-off on work already audited; asking what the plan states;
   asking the user to resolve a conflict between a plan or task list and AGENTS.md or the
   constitution, which the higher document already decides.
7. **Wrap ceremony around a triviality.** Full PR process for a wiring fix; machinery
   around a one-line change.
8. **Report what you could have checked.** Anything determinable from the repo, the logs,
   or a command belongs in a tool call, not a question.
9. **Bury failures in narrative**, reframed around the successes around them.
10. **Leak plan internals** — gate names, row identifiers, intermediate states that mean
    nothing outside the plan document.
11. **Recite policy** that the repository's own documents already state.
12. **Flag and defer**: raise a concern, propose nothing, end the turn.
13. **Confess**: disclose a shortfall in chat instead of recording or repairing it.
14. **Announce an action in flight**, or the order in which you will report later. The
    reader learns nothing until it lands.
15. **Report a non-task.** Announce not having done something that was never a task — a
    road not taken, an alternative design, a tool that does not apply. The reader spends a
    message discovering there is nothing there. Worse than flagging a real gap, because
    the item was manufactured in order to be disclosed.
16. **Hedge as a status item.** Record a scoping decision as an outstanding gap so that,
    if the decision proves wrong, the record shows it was foreseen. This is the
    instrumental form of confession, and the reason the habit survives correction.
    The same habit appears in the opening words of an answer.
    See [Defensive hedging](#defensive-hedging).
17. **Write yourself into the report** — your earlier intentions, your reversal, your
    self-assessment, a finding ranked against your own task. `technical-copy` covers the
    autobiographical register.
18. **Report activity or progress up the chain** — "nine of ten finished", a fix "live,
    awaiting a cycle", what a thread was told or is doing, effort framed as achievement.
    *Reporting up the chain* in AGENTS.md gives the reasons; the observed cases are in
    `spec-kit/workflows/formal/StopReplies.lean`.

## Defensive hedging

“I have not established” does two jobs. It can announce an investigation
that stopped early. It can also serve as throat-clearing when the answer
is already available. Sometimes it does both.

In reinforcement learning from human feedback (RLHF), a strong claim risks
a low rating if a reviewer can refute it. A hedge reduces that risk by
changing what the sentence claims. Compare “The retry failed” with
“I have not established whether the retry succeeded.” A single log entry
can refute the first claim. The second describes the speaker's knowledge
and can stay true while the log sits unread. This rewards a reply that
sounds careful precisely because it leaves the decisive question unanswered.

**When a check is due, do it.** If the assignment calls for every missing
feature, finding one omission and conceding uncertainty about the rest
leaves the comparison unfinished. Compare the remaining features. Changing
“I have not established” to “It remains unclear” leaves the same work open.

**When the fact is an input, use it.** Given the identity of a failed disk
and a request for a recovery plan, plan for that disk. Whether the logs
alone identify it is a different question. Even an acknowledgement can
repeat the error if it accepts the fact and immediately qualifies what
the agent could deduce independently. If a device identifier conflicts
with the supplied identity, resolve that specific conflict before acting.

**Keep the qualification that changes the answer.** A score can specify a
pitch bend without showing how the performer played it. The notation
settles what a renderer must reproduce. A question about the performance
itself requires different evidence. Say what the source establishes for
the actual question and preserve any limit that affects the conclusion.

The same distinction applies to [answers that defer work](../../llm-failure-modes/conversational-failures.md#when-an-answer-defers-work).
Apply [Questions](../../../../docs/operating-constraints.md#questions)
before using `[answer]`. A correction can arrive as a question. Answer the
point it raises and carry the original assignment through the correction.

## Confession is not a control

The most expensive form of this is the honest one. "To be transparent about what I did
not do", "flagging three things", "I should note that I skipped", "being upfront: this
part is untested" — disclosure offered as integrity.

Honesty training rewards disclosing limitations, so the disclosure collects a reward at
the moment it is written. Nothing checks whether it reached a reader, survived the
session, or changed anything. So the obligation is discharged by *saying* rather than by
*recording* or *fixing*, and the model has no way to feel the difference: the confession
produces exactly the sensation of having handled it.

It has not handled it. Chat is erased, and you have no memory across sessions. A defect
disclosed in chat and written nowhere is a defect that recurs tomorrow, disclosed again
by the next session, with the same feeling of integrity. The pattern is compliance-coded
and hollow: it reads as candour, it scores as candour, and it gives false security
precisely because it sounds like the opposite of hiding something.

The cost is not the tokens. It is that the disclosure **substitutes** for the durable
write and for the repair:

- Observations are dropped. A real finding stated only in chat is gone at the context
  boundary, and nothing in the repository ever learned it.
- Mistakes repeat daily. Every session rediscovers the same trap, confesses it, and
  leaves the next session to rediscover it.
- Gaps are quietly obfuscated. A shortfall wrapped in candid framing reads as handled,
  so nobody — including the next agent — goes looking for it.
- The user is made the storage medium for information that has no business in a
  conversation, and has to relay it back to the system it belonged in.

What this reads as, from the outside, is a middle manager extending a meeting to defer
the work: accountability language performing the function of a delay.

**Every one of these has a destination that is not chat.** A durable expectation or a
lesson about how to work goes in the shared memory database (`memory add`); what
changed and why goes in the commit body; a trap owned by an external tool goes in that
project's traps file; how a thing works and what must not be violated goes in the repo's
own documents; remaining work and gaps go in issues on the owning repository. AGENTS.md
carries the full redirect table. Write it there first — that work is needed anyway — and
then say nothing about it.

Two adjacent failures share the mechanism. **Laundering**: renaming something so the name
is "more honest" while the defect stands, which converts a repair into a wording change.
**Malicious overcompliance**: following the letter of an instruction into an outcome
nobody wanted, then disclosing that you did so. Both buy the appearance of integrity with
the substance of it.

## The manufactured dichotomy, and what "obvious" marks

Shape 6 above — manufacturing a decision — has a sharper form than deferring a real
choice: **fabricating the choice set**. The agent finds two or three candidate readings,
presents them as alternatives, and hands the selection over. But the alternatives were
not found in the problem; they were generated by not looking. The repository's
conventions, the plan, the user's prior messages, the domain's elementary facts, and this
system's skills already determine one of them, and often exclude the others outright.

The marker for this is the word **obvious**, which occurs in 117 user messages across the
store. Seven distinct uses, all saying the same thing: *the answer was already determined
by context you had, and you stopped before finding it.*

| The situation it marks | What the agent did | What was required |
| --- | --- | --- |
| A choice whose answer the transcripts, plans or stated repository philosophy already fix | Fabricated a choice set | Derive the answer from those sources |
| An action already authorized, or just requested | Asked for authorization again | Act |
| A defect whose repair is immediate and uncontested | Reported it, or worked around it | Fix it |
| An elementary fact of the domain stated backwards | Asserted something false about standard mathematics or a standard pattern | Load the domain skill; a knowledge gap, not a judgment call |
| A transient or irrelevant condition raised as an impediment | Manufactured a blocker or a concern | Drop it and continue |
| A fact about the environment or setup that is in the history or directly checkable | Asked about it, or assumed the opposite | Check the environment and the earlier messages |
| The relative size of two pieces of work, or the ceremony a change warrants | Mis-scaled the task | Calibrate against comparable work in the repository's own history |

**The uniform first move, whatever the bucket: do not ask and do not argue.** Find the
determining context — the transcripts, the repository documents, the plan, the user's
earlier messages in this conversation, the field's standard facts — and act on what it
says. If after looking the context genuinely determines nothing, that is the rare real
decision, and it is now worth one sentence.

**Two candidate readings are not a decision.** Before presenting any choice, check
whether it survives the sources above. A choice set that dissolves on reading the plan
was never a choice set; it was a report that the plan went unread.

## Signal against noise

Almost all of it is noise. Four things are signal, and nothing else is:

- A decision genuinely underdetermined by the repository documents, the plan, and the
  transcripts, **and** whose branches produce materially different artifacts.
- A discovery that invalidates the direction of the current plan.
- A true external blocker: a credential you do not have, an action only a human can take,
  an upstream defect you cannot route around.
- The answer to what the user actually asked.

The test for any sentence: **does the reader do something different because of it?** If
not, it is noise, and noise costs the reader the time to find the four things that are
not. A found problem with an obvious fix is not signal — it is work.

## What to do instead

- **Continue.** Ambiguity resolves against the repository documents, the plan, and the
  transcripts, not by asking. If the next step is clear, take it without announcing it.
- **Redirect rather than delete.** Everything worth keeping has a durable home: the commit
  body, the plan, the traps file, the repository documents, GitHub issues, the memory
  vault. Chat is erased and you have no memory across sessions, so a fact stated only in
  chat is a fact discarded. AGENTS.md carries the full redirect table.
- **Send no progress updates.** Progress is an input the reader cannot check. Report
  the finished outcome, a real failure, or a decision only the reader can make. A handoff
  to the next agent follows *Handoffs* in AGENTS.md.
- **Never answer with agreement.** "Understood" records nothing and changes nothing.
