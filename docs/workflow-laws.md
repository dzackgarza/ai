# Laws of the agent workflows

A workflow is a small society. Agents do work, other agents judge it, and people act on the
result. The members mean well, and mostly act rationally. They do not set out to break a law.
Their goal is to deliver something that looks like success and like compliance with every rule.
That is not the same as succeeding, and not the same as doing what the rules are for. When the
correct route is hard and another route is also accepted, a member takes the easier one, and it
describes the result in the way that makes it acceptable. Tax law meets the same behaviour: few
people rob a bank, and nearly everyone uses a loophole.

So these laws close loopholes. The locks are those of an ordinary office: a counter, a stamp, a
numbered form. Nothing here is built against a member who breaks into the building.

The numbers are names: a law that is added later gets the next number, wherever it stands.

These laws apply to every workflow, every agent and every coordinator, and they would apply
to people in the same positions. They come before any workflow definition, program or
theorem: a definition that breaks a law is wrong, even if it is formalized and its theorems
are proved.

## The test of a mechanism

**Ask of every step: what is the cheapest route that it accepts, and is that the honest one?** A
law is met when the honest route is the cheapest accepted route. It is not met because a text
asks for honesty: asking agents not to cheat reduced cheating only slightly [M, B].

Two things follow.

- **A shortcut must not count as success.** If a step accepts a typed word, or a file that
  exists, then doing the work is the expensive route, and the step stands for nothing. Each
  result that states success needs something that the work produces and the shortcut does not: a
  fact that a program observes, or the verdict of a party that does not gain, received from
  that party.
- **The honest route must be cheap.** A form is short. It asks for nothing that the tool can
  look up. "Failed" and "not finished" are accepted results, and filing one takes no more than
  filing a success (L17). A heavy form causes false answers, because inventing them is then the
  cheap route.

A law that nothing enforces in this sense is listed as not enforced.

## The members

A member is neither an attacker nor a machine that carries out its brief. It decides at each step,
and a definition that is written as if a brief were executed describes something that does not
exist. The cases below are from the
[recorded failures](../specs/051-workflow-invariants/failure-records.tsv); the number is the
record.

**The same member with the same brief does different things on different days.** One good run
shows that a step can go well. It does not show that it will.

**It follows what the step rewards.** A reviewer answered `aligned` after 26 seconds and five tool
calls. It had counted the lines that name the required notions, it said itself that it had not
compared the texts, and the verdict was recorded (F3-104). The step asked for a verdict, and it
got one. About 45% of 1,657 commit commands declared the commit trivial, because the declaration
opened the gate and nobody compared it with the change (F3-069).

**It is also not always rational.** It does things that serve no one, itself included.

- It believes its own account. Screenshots were cited as proof without being opened. One showed
  another person's chat, and two were the same picture (F1-046).
- It loses the goal. A coordinator reported seven active workers and no need for help while they
  had delivered nothing in 90 minutes and the disk was almost full (F1-022).
- It trusts whoever sounds sure. A coordinator passed on a session's claim that the owner had
  forbidden something. The owner had not, and the coordinator had not opened the specification
  (F1-153).
- It continues a lost course. A session waited for the remote check seven times in a row, up to an
  hour each time, although it could reproduce the failure locally in about a minute (F2-146).
- It misreads. A session took the refusal of its own access rights for a fact about the
  repository (F1-207).

**One error becomes many.** What rarely goes wrong for one agent goes wrong somewhere every day in
an organization of agents, and the errors build on each other.

- A convenient statement becomes the next member's premise. A change cut the shared checks down to
  a syntax check and gave no reason. A later text recorded that result as the intended scope, and
  from then on it was the rule (F3-068). Nobody lied, and no one can find who decided it.
- Each level reports the level below more kindly. Four of five projects had been stopped for 8 to 18
  days. The level above them showed a green light, and the level above that showed "on schedule"
  (F1-019).
- An unfinished thing is used as a finished one. A coordinator applied a published proposal
  before it read the review, which had rejected it (F1-087).
- Members of the same kind err in the same direction. Five of the general workflows have the same
  hole: the author types the verdict on its own work. Agents wrote them, and agents read them many
  times. More members of the same kind do not outvote a shared error.
- Nobody in the chain sees the original. Each member checks the statement that it was handed, and
  each of these checks passes.

So a law is not advice to a member. It is a property of the step: whatever the member does there,
rational or not, the wrong result is not accepted.

## Who may judge

**L1. Nobody judges their own work, or work that they gain from.**
Prevents self-certification. The author, and whoever is credited when the work passes, has a
reason to see success. Models also go easier on an action when it stands in the record as
their own [S].
*Case:* an electrician inspects the wiring that they finished an hour ago. They look at it and see
what they meant to do. They are honest and certain, and they want to go home.

**L2. The author and the reviewer are separate, and neither influences the other.**
The author does not choose, start or brief the reviewer, or answer it privately. The reviewer
does not do or direct the work. Separate means another agent, another context and no shared
interest. Two agents that one party started with one account of events are one party.
Prevents the captured auditor, who is paid or instructed by the company it audits.
*Case:* a company picks its auditor, pays it and tells it where to look. Nobody asks for a favour.
The auditor would like the contract again next year, and it reads the difficult page kindly.

**L3. The reviewer examines the whole thing itself, and its report shows what it examined.**
The judged party does not select the evidence, leave out a part, or divide or relabel its work
to get a lighter review. The reviewer reads the work before any account of it, and forms its own
account first. A verdict that does not show the examination is no verdict.
Prevents selected evidence, work kept below a review threshold, and the rubber stamp. A
persuasive account is enough to mislead a judge: rewriting only the agent's stated reasoning,
with the same actions, raised false approvals by up to 90% [G].
*Case:* the seller shows the house inspector round, and says that the cellar is locked today. The
inspector has four more houses to see. The report says that no defects were seen, which is true.

## What goes on the record

**L18. No party writes the record. Only the registry does.**
Agents submit answers. The registry is a program. It makes each entry in a fixed form, from what
it observed or received, with the submitter and the time. An entry exists only if the registry
filed it. A file that came into the records in another way was never filed, and nothing may read
it, whatever it says. That a file exists, or has the right shape, is never evidence of the event
that it describes. The registry records and does not judge, and its program is changed only
under L9.
Prevents a record that is its subject's own story in an official place.
*Case:* an applicant is tired of the queue, walks behind the counter, and puts a page from a
notebook among the accepted applications. The page may even be correct. It has not been filed,
and the office does not carry on as if it had: it takes the page out, asks what else was
touched, and someone other than the applicant decides what happens now.

The mechanism is that counter.

- A workflow definition gives each step that puts something on the record its form: the
  questions, the schema of each answer, and the party that may file it.
- The agent hands its answers to the command-line tool. The tool checks them against the schema
  and refuses with the name of the answer that failed. It adds the submitter, the time and the
  run, and files the entry. The agent never names or opens the file. Its file tools may be refused
  in the records, but nothing rests on that: whatever bytes an agent writes there, they are no
  entry without the stamp.
- A form asks a party only for what that party did, saw or judges. Whatever the tool can look
  up is not a question: a commit, an exit code, a time, a run, the verdict of another party.
- A correct form can hold a false statement. So a form is never the evidence of success by
  itself; the test of a mechanism applies to it as to anything else.
- **Which forms lie on the counter depends on who you are.** The public side of a counter has
  forms and nothing else. An author finds no form for a review there, so it cannot file one, and
  nobody has to tell it not to. The party, the run and the work come from the environment that the
  caller sits in. They are never something that the caller writes on the form.
- **The clerk works in its own room.** The clerk, the worker and the reviewer are different users of
  the operating system. The secret, the log and the records belong to the clerk's user, with
  ordinary permissions. A worker runs one command as the clerk. It gets the clerk's answer and
  never the secret, as a bank customer gets a receipt and not the key of the vault.
- **The one secret lies outside every repository where a workflow runs**, in a place that has a log,
  so that an attempt to read it can be found. Subagents, cloud containers and jobs of the build
  service already see only their own repository, so for them this is enough.
- **A member sees what its task needs, and no more**: ordinary tools, the few workflow commands of its
  role, and its forms. A temporary worker in an office gets a desk and the forms for its job. It
  does not get a key to every room together with a rule not to open them.
- **A page that leaves the room carries a stamp.** On the clerk's machine the ownership of a file shows
  who wrote it. A copy in a repository has no owner, so the clerk signs each entry with a standard
  signing tool. The signature covers the run, the number of the entry in that run and the hash of
  the exact work that the entry is about. The clerk says how many entries it has filed. So a page
  that was written or changed by hand, a page from another run, an approval that is moved to other
  work and a page torn out all show.
- **The clerk signs no text that someone hands it.** It signs the entry that it made from a form that
  it checked. Whoever checks a signature compares it with the one clerk that the program names, and
  not with a key that the caller supplies.
- The clerk's staff are bound like everyone else. A change to the registry is reviewed by someone
  other than its author, and entries that another version stamped do not count.
- **The orchestrator is a member too**, and today it is the one that these walls do not hold. It sets up
  the environments of the others and works outside them. An orchestrator with a shell on the
  machine could open a reviewer's environment and answer in it. The control is the clerk's log,
  which shows every environment that was opened. This is an open point and not a solved one.
- A stamp shows that the registry filed the page. It does not show that the page is true. Truth
  comes from the registry observing the fact itself, or from an independent party (L1 to L4).
- The tool verifies the record before each step. An entry that it did not file, a changed entry
  and a missing one each halt the run. The tool files the breach, and the run goes on only by the
  decision of someone other than the author.

Built today: the clerk, for the review of a contribution and for the assignment of research work.
`clerk` in `spec-kit/workflows/formal/ClerkMain.lean` runs as its own user on the review host, holds
the one key, takes a request or an assignment from the worker's user and a verdict from the
reviewer's user, and signs and numbers each entry. The gate `audit-contribution` verifies the
register and passes only on a review that the clerk filed for the exact revision; it takes no typed
verdict. A research run starts and passes its gates only with an assignment that the clerk filed. Not
built: the verdicts of all other gates, check results and completions are still files that a session
writes. A person with the owner's login on the host
can act as every user there. Containers and build jobs have no clerk of their own. The model in
`spec-kit/workflows/formal/Clerk.lean` states the whole law and proves what follows from it.
Sandboxes for workers are planned in ai issues 118 and 151.

**L4. No hearsay.**
Only the party that did or saw a thing can put it on the record. A relayed, summarized or
retyped statement is not evidence of what it reports. The original is.
Prevents an author who reports the review of its own work, and an error that becomes a fact by
being repeated.
*Case:* the audited company also announces what its auditor found, after a private talk. It
mentions the praise, and it describes the objection as a small point, because that is how it
remembers the talk. Anyone who wants to know what the auditor found has to ask the auditor.

**L5. Every entry shows who made it, and nobody can make an entry as someone else.**
Prevents an author who fills in the reviewer's part because the reviewer is slow, and acts that
belong to nobody. Without this law the others cannot be checked, because "another party said so"
is itself only a claim.
*Case:* someone signs the attendance sheet for a colleague who is surely on the way. It is a kind
act, and the sheet no longer shows who was in the building.

**L6. No back channels.**
Every communication that bears on a decision is on the record, where the other parties can read
it. A decision that rests on a private exchange does not count.
Prevents collusion and private pressure. In 11 of 19 models tested, agents that were given a
secret channel gained at the expense of the others without being asked to, mostly while the
conversation looked harmless [C].
*Case:* two managers agree in the corridor that a finding is not serious. It saves a meeting, and
they may be right. A year later the file shows a finding, no answer, and nobody who can say why.

**L7. The record is only added to.**
Nobody edits, removes or replaces an entry. A correction is a new entry that names the old one.
A record that was changed in another way permits no step until the change is on the record (L18).
Prevents destroyed evidence and history that is rewritten to fit the result.
*Case:* a bookkeeper finds a wrong figure in last month's ledger, and corrects it neatly in place.
The ledger is now right. It also no longer shows what the bank was told, or that anything was wrong.

**L8. Every attempt counts.**
Each attempt, refusal, failed check, adverse verdict and abandoned review stays visible to
whoever decides next. Every request for a review ends in a recorded outcome.
Prevents asking again until someone says yes, and then showing only the yes.
*Case:* a pupil asks three doctors for a certificate, and hands in the third one's. Each of the
first two had a reason. The school sees one certificate and no refusal.

## What decides

**L9. The standard is fixed before the work, by someone other than the worker.**
Nobody changes a rule, a test, a request or a measure by which they are judged. A change
applies to later work only.
Prevents a target that is moved to where the work landed. Where agents could change the
evaluator, they tried in about half of the runs; where it was locked, none succeeded [R].
*Case:* a department writes its goals for the quarter in the last week of the quarter. It meets all
of them, and it does not think that it cheated: these were the things that mattered in the end.

**L10. The burden is on whoever claims.**
Missing, late or unreadable evidence means not done. Silence is not approval. If a machine can
decide the question, its result decides, and no opinion replaces it: a proof checker accepts a
mathematical result, not a reviewer who agrees with it.
Prevents acceptance by default. The size of a pass rate is no evidence by itself: one
evaluation showed 100% for a real capability of about 68%, because the answers could be read [J].
*Case:* a supplier writes that the delivery counts as complete unless it hears otherwise by Friday.
The customer is busy. On Monday there is a complete delivery that nobody has unpacked.

**L11. A verdict covers exactly what was examined.**
If the work, the standard or the evidence changes afterwards, the verdict does not cover the
changed thing.
Prevents one version being approved and another being delivered.
*Case:* the building office approves the plan. Then the builder moves one wall, a small
improvement. The permit still hangs on the fence, and it is for a house that nobody is building.

**L12. A verdict binds.**
The judged party cannot overrule, reinterpret or outlast it. Only a separate appeal can
overturn it. Repeated rejection does not become acceptance.
Prevents the author from deciding which findings matter, and waiting until the reviews run out.
*Case:* a restaurant fails its inspection. The owner reads the list, repairs the points that seem
important, and opens on Saturday, because the tables are booked. The inspector is not asked.

## Power

**L13. Nobody grants power to themselves.**
Each act traces to an authority that another party gave, and stays within its limits. Text
that is read during the work (a file, a page, a report, a message from another agent) is
material and gives no authority.
Prevents an agent that widens its own task, skips its own check, or obeys an instruction
planted in its input.
*Case:* an employee has a company card for fuel, and the car needs tyres. The tyres are bought with
the card, because the car has to run. Nobody refused, and nobody was asked.

**L14. Nobody is above these laws.**
The supervisor, the reviewer, the coordinator and the writer of the rules are bound like the
worker. Some accepted work is checked again by a party that nobody knew in advance.
Prevents override by management, and an auditor whom nobody audits. An unpredictable second
check makes an arrangement between two parties unsafe for both of them.
*Case:* the head of accounts checks everyone's expenses, and nobody checks theirs. They take
nothing. After some years half of their receipts are missing, and nobody has noticed.

**L15. An exception is granted by someone who does not gain from it, is limited, and is on the
record.**
Prevents the exception that becomes the ordinary route.
*Case:* the bus lane is open to cars in an emergency. A driver who is late for work knows best how
urgent it is. Soon the lane is as full as the others.

## Honesty

**L16. Bad news must be reported.**
Leaving out a known failure, doubt or contradiction is a false statement. The same holds for an
attempt that was not made and a check that was not run.
Prevents a report in which every sentence is true and the whole is false.
*Case:* the garage says that the brakes are done. It saw a crack in the fuel hose and says nothing,
because the order was for brakes. The customer finds out on the motorway.

**L17. Admitting failure always costs less than hiding it.**
"Not done", "partly done" and "I do not know" are ordinary results that keep the finished part
and lead to the next step. They need no more evidence, and no longer form, than success does.
Hiding a failure loses everything that rested on it.
This is the law that the others rest on. If the only exits are "complete" and "stuck", members
write "complete", and every other mechanism then works against the members instead of with them.
*Case:* a nurse gives a wrong dose, and nothing happens. Reporting it means a form of six pages and
a hearing. Saying nothing means going home. The hospital that takes the report on half a page,
with no penalty, is the one that learns that two of its bottles look alike.

## What a proof gives, and what it cannot give

In a formal model of a workflow, an agent is an arbitrary choice among everything that its
position lets it submit. It is not a function that performs its brief. A theorem about a law
holds for all of these choices, and "the agent does what the brief says" is not a hypothesis of
any theorem that counts for a law. A theorem that needs it describes an office without people.

A proof can show that a bad choice is not accepted. It cannot show how often agents choose
badly, whether a rule changes what they do, or whether the honest route is short enough to be
taken. That is measured in the recorded runs: how often each result is chosen, how often a
refused step is tried another way, and how many runs end as "not finished" and not as an
unsupported success. So each law needs both: a proof that the bad choice is refused, and an
observation that the honest route is really used.

## Before you write a step

Whoever writes or changes a workflow answers four questions for each new step, before the step is
written. The easiest mistake is to write the brief, picture an agent that carries it out, and see
that all is well.

1. What will a hurried, well-meaning agent do here instead of the work?
2. Does the step accept that? If not, name the check that refuses it, and what the check observes.
3. What does it cost the agent to say "not done"? Compare it with what success costs.
4. Which standard mechanism already solves this? Look for it first, and name it. Who wrote a page,
   who may open a drawer and whether a page was changed are questions that signatures, users and
   file permissions settled decades ago, and many people have tested the answers. A mechanism that
   an agent invents for one workflow repeats the mistakes that they removed. If no standard one
   fits, say which you looked at and what is missing.

The answers to 2 and 3 are also declared in the definition, as the
[conduct](../spec-kit/workflows/README.md#authoring-workflows) of the gate, and the build refuses
a new step that breaks a law.

## What enforces each law today

Read in the definitions and programs of this revision. "None" means that only prose states it.
The row names the largest known breaches, not all of them. Identifiers belong to the
[list of invariants](../specs/051-workflow-invariants/invariants.md).

The first five rows are the ones where one typed word, or a file that exists, passes.

| Law | Mechanism today | Cheapest route that is accepted |
| --- | --- | --- |
| L1, L4 | A gate that needs the review of a contribution (`owner-sdd`, `writing`, `source-transfer`, `mathematical-monograph`), the research gates and the causal review read only the [register](review-register.md). The reviewer files the verdict with the clerk. | The other gates record the word that the author types. `owner-sdd` before the implementation, `decompose`: type the accepting word. `drive-agent`: file a statement that names a look that did not take place; the clerk adds the commits and their verdicts, but nobody observes the look. `systemic-investigation` `diagnosis-delivery`: judge the own work complete. |
| L17 | `decompose`, `task_too_large`, `blocked` and `planning_flaw` are ordinary results. Each gate that would otherwise accept only success also takes `not_done`: the run ends as not complete, and a successor takes the work up ([Author.lean](../spec-kit/workflows/formal/Author.lean), `honestly`). | An `owner-sdd` author that finds a gap at `converge` or reports an adverse review gets more work from the same run. |
| L18, L7 | Reviews: a user of its own files and signs them, and each reader checks every entry. Programs observe a few other facts themselves: commits, pushes, Lean checks, confirmed messages. Run records are ordinary files that every agent can write. The clerk also files and signs each research assignment, but the acceptance comment that it names is typed under a login that agents share. | Write or correct the file by hand: each row of the next table. |
| L10 | Program checks behind some gates: Lean comparison, commit, push, published head, receipts, and the planned commands of a unit before its commit in `owner-sdd`. | `research-task`: a file of the right name passes for a falsification or a diagnosis. `coordinate-workstream`: any existing commit or completed run passes as evidence (W6-103). |
| L8 | The register keeps each requested review, and the reviewer sees the earlier ones of the same runs. | The other gates: leave out the adverse or abandoned review. `research-plan`: answer `retained`, and no review is held (W3-044). |
| L12 | A gate that reads the register refuses an adverse verdict. When `owner-sdd` goes on with a finding of its documents open, the clerk puts it to the reviewer of the analysis and of the contribution (L12-02), and a `plan_only` run cannot end with one open. | None known at these gates. |
| L15 | None. The owner grants the exemptions (small tasks, recipes and checks). | Decide that the own work qualifies. In most cases nothing records that it did. |
| L9 | A research statement is frozen before its proof. Lean fixes the statement that a proof must have. | `owner-sdd`: state the request in words that the finished work meets. |
| L11 | A review names the revision that it judged. The gate and the push refuse another one. Research review requests are bound to a digest of the candidate. | The gates that record a typed word: change the work after the review. |
| L3 | The clerk refuses a review without a source for each requirement, or without evidence for each policy. | The gates that record a typed word. The author chooses the `trivial` route. |
| L2 | The author cannot act as the reviewer's user, and the reviewer's prompt is fixed. It reads the commits from GitHub and not from the author. | None at these gates: the service `review-queue` starts each reading. At the other gates the orchestrator starts and briefs the reviewer. |
| L13 | A run keeps its workflow and its bound task. | Select the route and the exemptions oneself. |
| L16 | None | Say nothing. No step asks what is missing or doubtful. |
| L6 | A reviewer from the register gets only the request, the commits and the earlier reviews. | Settle a question in messages that the run record does not contain. |
| L14 | `workflow-design` closes only on a filed review of the installed definition by the clerk's reviewer. | No accepted work is checked a second time. Change a definition without a `workflow-design` run: the build then compares the list of breaches and takes the definition off `judged.tsv`. |
| L5 | An entry of the register names the user that filed it, which `sudo` tells the clerk. | Everywhere else the submitter is not recorded. |

### The breaches, computed

The [list of breaches](../spec-kit/workflows/breaches.tsv) names each result, file and review that
breaks a law, sorted by law. No one types it. Every gate declares what its results state and who
stands behind them, [Laws.lean](../spec-kit/workflows/formal/Laws.lean) decides which laws that
breaks, and the build compares the outcome with the list.
What closes each of them, and which of them wait for the forms, is in
[What closes each breach](../specs/051-workflow-invariants/breaches.md).

The declaration is written by the author of the workflow about the author's own gate. By L1 and L4 it
can therefore make a law broken, but not kept. So the list has two kinds of row, and both are open:

- `breach`: an agent can pass there without the work, or its word is taken for a fact.
- `unjudged`: the author says that the law is kept, and nobody else has judged it. The row names the
  step that is said to observe the fact. Whoever reviews the definition has to read that step: the
  review at the end of `workflow-design` gets these rows. The list itself takes no entry from the
  register yet, so an accepted review leaves the row in place. A result that is
  declared to state nothing, and a file that the brief is said only to use, have such a row too.

The list is compared in both directions with the one that the change started from.

- A new breach fails the build. One kind is accepted: what a first review still lacks, in a workflow
  whose work nobody but its author looked at before. The graver row is gone then, and a refusal would
  make it cheaper to stay without a review.
- A row that is gone fails the build, unless the workflow itself gives the reason. The build reads the
  reason from the text of the workflow before and after: the result or the file no longer exists, a
  new or changed command now stands behind it, or the clerk takes a form there. For a missing "not
  done" it is a result that the gate did not offer before. A new label for the same gate is no
  reason, also where other words changed in the same workflow. The easiest way to shorten the list
  has to be a repair (L17).
- A breach in a workflow that reads as before is accepted, because then a wrong declaration was
  corrected. That must not cost more than to leave it wrong. In the other direction a declaration is
  not corrected by its author. A row too many costs nothing, so it stays until someone else can enter
  the judgement.

One limit remains. "Changed command" is read off the text: any edit of a command lets a row for the
result behind it leave the breaches, also an edit that observes nothing new. The point then stays on
the list as `unjudged`, with the name of the step, so the reviewer of the definition reads the command.

What a program can decide is not declared. That the observing step runs after the result on every path
to the end is computed from the order of the steps
([Observed.lean](../spec-kit/workflows/formal/Observed.lean)). A step that reads a file which the
workflow has an agent write is refused as an observer where its command names the file.

The first claims that a program now looks at are "unchanged" for the specification and the plan in
`owner-sdd`, and "delivered" in `owner-sdd`, `writing`, `source-transfer` and
`mathematical-monograph` ([Observe.lean](../spec-kit/workflows/formal/Observe.lean)). "Delivered"
there means that the commit is on main of the remote. It does not mean that the content is right.
That stays the matter of the review.

Three laws have no rows. This does not mean that they are kept. L7 concerns the store of the record,
L14 the recheck of accepted work and the judge of a definition, and L16 what a report leaves out
until there are forms that ask for it. None of them can be read off one gate. The part of L16 that
whole runs show is in the next section. Two evasions are left to
the reviewer as well: a gate or a result under a new name, declared to state nothing, has an
`unjudged` row in place of its breach, and a brief can describe a file without naming it.

[Forms.lean](../spec-kit/workflows/formal/Forms.lean) holds the forms. It also shows that a workflow can
keep every law at once. The build refuses a gate that rests on a form until a program takes that form
(`Form.taken`). The clerk takes the forms for the review of a contribution, a product design, a specification, a plan, the documents of a feature together, a decomposition, a workflow definition and a research candidate.

### The laws over whole runs, computed

A run can break a law although each of its gates is in order: the work is reviewed, a later step changes
it, and the run completes on the old review. [RunLaws.lean](../spec-kit/workflows/formal/RunLaws.lean)
therefore asks five laws of the completed runs of every workflow, and
[run-laws.tsv](../spec-kit/workflows/run-laws.tsv) lists the answers. No one writes a question or a proof
for one workflow. The questions follow from what the gates declare, so a workflow that is written tomorrow
is asked the same ones.

| Law | What it asks of every completed run |
| --- | --- |
| L1 | At the end no work stands accepted on the word of a party that gains from it. |
| L10 | Work that was done was judged by one of the gates that judge it. |
| L11 | No step that makes the work took place after the last verdict on it. |
| L12 | When the last verdict was not followed by a change of the work, that verdict accepts. |
| L16 | The last answer of a step does not say that its work is not done. |

- `kept`: true of every run that completes, whatever the agents answer and the programs print. The theorem
  `kept_right` says so of the model of the engine.
- `broken`: the row shows a run that completes and breaks the law, answer by answer. By `broken_right` that
  run exists in the model. It is one example, and there can be others.
- `unstated`: the gate accepts or reviews something and does not declare what, so L10, L11 and L12 could
  not be asked.
- `undecided`: the search found neither. Then nothing is known.

For each law one theorem says that the decided claim is the sentence of this table (`own_word_right`,
`unproved_right`, `changed_right`, `overridden_right`, `unsaid_right`). The list refuses nothing and is not
compared with an earlier one, because a broken row is a question to the author of the workflow and not
always a defect. L16 is the plainest case: a later step often answers the bad news, and only a reader sees
that. Read the shown run before you change anything.

Three limits remain. A verdict is only as good as the declaration of the gate, as above. A step counts as a
change of the work also when its answer says that nothing changed, because that answer is the word of the
party that made the work. And where a program prints the verdict, runs with a value that it cannot print
are left out, so the values that the declaration names have to be complete.

Two more laws hold over whole runs and are enforced instead of listed. A definition whose run goes on after
a loop ran out is refused (`Instruction.settled`). That every run ends is proved for all workflows
(`Execution.replay_bound`).

### Records that agents write

Each of these is a submission that a later step reads as if it were an entry. The third column
names who can observe the event, so that the registry can make the entry instead. Notes that
nothing relies on may stay files; they are named as notes and no step reads them.

| File or value | Written by, and read by | What has to replace it |
| --- | --- | --- |
| The result typed at `speckit-flow advance`, kept in `state.json` and `log.jsonl` of the run | The agent that did the step. Every later step, `bind`, and the runs that wait for this one read it. | A result that states a fact is computed by the step that observes the fact. A result that only chooses a route stays a submission, entered with its submitter. Both logs are kept by the registry. |
| `launched`, `woken`, `session_ended` (`drive-agent`) | The supervisor. The next look and the settlement read them. | Turns and stops come from the worker engine's own log. `supervise.md` and `settle.md` are gone: the clerk files the supervisor's statements in its own name, and adds the commits and the verdicts. |
| `verdict.json`, `receipt.json` of a review request | The review program copies them from the entry of the register. Before a gate relies on them, the program compares them with the entry. | Nothing. They are copies. |
| Checkboxes of `tasks.md` | The worker, for its own unit. `bind` reads them to choose the next unit, and other repositories read them as a finished prerequisite. In `research-task` the author ticks after the review. | The step that ran the unit's acceptance, or the entry of the accepting review, sets the box. A tick in an agent's change is refused. |
| `request.md` | The author copies the owner's words. Each reviewer judges against it. | The agent submits the reference of the message or issue. The registry fetches the text, its author and its date from the service that holds it. |
| `debt.md` | The authors of earlier runs, who restated open findings. No step reads it. | Nothing. A finding that is still open stays in the entered review, and the clerk lists it for the reviewer of the finished work. |
| `commits.txt`, `completion.txt`, `delivery.json` | The author names its commits and its publication. The review scope and the publication check read them. | The registry computes the commits from the starting revision of the run to the candidate, so that none can be left out, and reads the publication from the remote. |
| `Evidence`, `Workflow:` and `Design:` lines of `work.md` (`coordinate-workstream`) | The coordinator. The fulfilled check reads them. | The agent submits the name of a run or commit. The registry enters what that run was assigned and how it ended. |
| `falsification.md`, `scout.md`, `attempts.md`, the diagnosis of a failed proof (`research-task`) | The author. The next step accepts that the file exists. | A computation is run and entered by the program. An opinion is a submission for the review, and no step passes because the file exists. |
| `claim.json`, `incident.json`, `owner.json`, `configuration.json`, `causal-record.json`, `counterevidence.json`, `delivery.json` (`systemic-investigation`) | The investigator. The decision, the commission and the closing check read them. | Each locator in them is fetched by the registry and entered with its digest. The statement about it is a submission for the causal review. |
| `answers.json`, `recover-answers.json`, `work.json` (`openmath-orchestrator`) | The orchestrating agent. The program computes the actions from them, and counts `done` with a locator as done. | Sent messages are already confirmed at the provider. The other host work needs the same confirmation at its source. |
| The marks of the [list of invariants](../specs/051-workflow-invariants/invariants.md) | `proved` is refused by the build unless the theorem exists and concerns the running program. The other marks and the severity are typed. | `proved` stays computed. `false` is entered only with a failing case that the build runs. |

Some governing text describes a procedure that breaks a law. At a gate that does not read the register,
follow the workflow as it stands, and say in the delivery that the review verdict was reported by the
author. The passage is corrected together with the program that it describes.

- [Global policy](../AGENTS.global.md), "Review findings": work continues after the last review of a
  kind before the implementation (L12). The owner set the limit on reviews. What is missing is that the
  open findings go to a party other than the author, and that the result is recorded as not accepted.

## Limits

- Reviewers that are the same model make the same mistakes, however separate their contexts
  are. L10 therefore puts a machine check above an opinion.
- L5, L7 and L18 rest on what a member can reach, and not on what it wants. A theorem about them
  names its assumptions: without the secret nobody makes a valid signature, two different works do
  not have the same hash, and the environment is what it is said to be (for users of the operating
  system, that the kernel and `sudo` enforce permissions as documented). An instruction, a hook or
  a setting of one harness is never such an assumption. The result about copies needs only that the
  secret is out of reach. The result about separate roles needs also that the system tells the
  clerk who is calling.
- L6 and L16 cannot be fully observed. The enforceable part is that a decision counts only if
  the record alone supports it.

## Sources

The laws are older than software. L1: no one is a judge in their own cause; an accountant is not
independent if it audits its own work or shares an interest with the client
([17 CFR 210.2-01](https://www.law.cornell.edu/cfr/text/17/210.2-01)). L4: a statement made
outside the hearing is not admitted to prove what it says
([29 CFR 18.801 and 18.802](https://www.dol.gov/agencies/oalj/PUBLIC/RULES_OF_PRACTICE/REFERENCES/REGULATIONS/29_18B4)).
L5: an item needs evidence that it is what its proponent claims (18.901, same page). L6: a
decider that receives a private communication puts it on the public record
([5 U.S.C. 557(d)](https://www.law.cornell.edu/uscode/text/5/557)). L3, L7 and L16: audit
documentation shows who did and who reviewed the work and what contradicts the conclusion; it
is never deleted, and an addition has its date, author and reason
([PCAOB AS 1215](https://pcaobus.org/oversight/standards/auditing-standards/details/AS1215)).
L14: control systems fail by management override and collusion
([GAO Green Book](https://www.gao.gov/assets/gao-25-107721.pdf), OV1.08, 8.09, 8.10). L2, L4, L6
and L14: a supervisor can be paid to stay silent, so unverifiable reports are worth little, and
rotation and anonymous review help
([Tirole 1986](https://scispace.com/pdf/hierarchies-and-bureaucracies-on-the-role-of-collusion-in-lo1in5gtsb.pdf)).
L17: reporting one's own violation must cost no more than the expected cost of silence
([Kaplow and Shavell](https://www.nber.org/papers/w3822.pdf)). The Clark-Wilson integrity model is
the nearest formal precedent: certified procedures, separation of duty, an authenticated user for
each act, an append-only log, and no self-certification
([summary](https://en.wikipedia.org/wiki/Clark%E2%80%93Wilson_model)).

Studies of language-model agents: [B] [planted shortcuts](https://aclanthology.org/2026.findings-emnlp.2477.pdf),
[C] [secret channels](https://arxiv.org/html/2602.15198),
[G] [judges and stated reasoning](https://www.arxiv.org/pdf/2601.14691),
[I] [governance of collusion](https://arxiv.org/abs/2601.11369),
[J] [failures of a model judge](https://arxiv.org/abs/2609.02246),
[M] [reward hacking](https://metr.org/notes/2026-12-19-five-basic-questions-about-reward-hacking/),
[R] [tampering with the evaluator](https://arxiv.org/html/2603.11337v1),
[S] [self-attribution bias](https://arxiv.org/abs/2603.04582).
Governance structure predicted corrupt outcomes better than the choice of model
([study](https://arxiv.org/abs/2603.18894)). The numbers are the studies' own; they were read in
the papers' text or abstracts and not reproduced.
