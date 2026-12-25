# The register of reviews and assignments

A gate that needs an independent review reads the verdict from one register. The
assignments of research work are in the same register. No
agent writes in it. The clerk writes in it: a program with its own user on the
review host, and the only holder of the signing key. An agent hands in a form,
as an applicant does at the counter of an office. The clerk checks the form,
reads the facts itself, files the entry and signs it.

This exists because an agent that is asked whether its own work was accepted
tends to say yes. With the register, the shortest way to an accepted review is
to have the work reviewed.

## The users

| User | Can | Cannot |
| --- | --- | --- |
| `clerk` | Read the key in its home. Write the register in `/var/lib/clerk`. | Log in. |
| `agent-worker` | Read the register. Run `clerk request` and `clerk assign` as the clerk, not `clerk supervise`: a worker does not supervise itself. | Read the clerk's home, write the register, file a review, start a reviewer. |
| `agent-reviewer` | Read the register. Run `clerk review` as the clerk, and `review-chat NUMBER` as the reader. | Read the clerk's home or the login of the models, write the register, file a request or an assignment. |
| the reader | Hold the login of the service that runs the models. | Choose what the models are asked: `review-chat` takes it from the register. |

The users, one file in `/etc/sudoers.d` and the programs in `/usr/local` are
made and removed by `scripts/review-host` in the coordinator repository. The
clerk learns who calls it from `sudo`, never from the form. `sudo` logs every
call, so its log shows who filed what and when.

An agent is held by these permissions only when it runs as `agent-worker` or
`agent-reviewer`. A login with unrestricted `sudo` can become every user. Do not
run agents under such a login.

## What is filed

Each file in `/var/lib/clerk/entries` is one entry with its number, the digest
of the entry before it, the user that filed it and the time. The clerk signs each
entry with GnuPG. The public key is fixed in
[RegisterDesk.lean](../spec-kit/workflows/formal/RegisterDesk.lean). No option,
environment variable or file selects another key or register.

- A **request** names the repository, the runs, the revision and what is judged.
  The clerk reads the commits from GitHub. The same subject is filed once, so an
  adverse review is not removed by a second request.
- A **review** names a request and holds the reviewer's answer. The clerk computes
  the outcome from the answer. A request takes two reviews by two models, because each
  finds what the other misses. A model that the commits credit as a writer is refused.
  The two work one after the other, because all chats of the service share one machine: the
  second starts after the first has ended, and its script removes the folder of the first. The
  entry holds the hours of each, and the clerk refuses reviews whose hours overlap. Files that a
  reviewer or another agent leaves elsewhere on that machine stay readable.
  One adverse review refuses the work. The review of a later request must show in the
  files that each holding finding of the earlier reviews of the unit is settled, so asking again
  without a correction does not help.
- A requirement that the reviewer cannot see, such as the result of a hosted run, does not
  refuse the work. The entry lists it under `unverified` with who checks it, and
  `speckit-flow review` prints that list.
- An **assignment** names the repository, the feature, the tasks, the plan revision and
  the acceptance of the plan. The clerk checks on GitHub that the tasks are open at that
  revision and that the acceptance names it, and records who wrote the acceptance, when,
  and its digest. The same assignment is filed once.
- A **statement of a supervisor** belongs to a `drive-agent` run: where the session starts, each look at
  the worker, and the end. The supervisor states what it read, found, did, and did not read. The clerk
  reads the worker's branch from GitHub and adds its revision, the commits since the last entry, and
  whether the history was rewritten. At the end it lists every commit of the session with the verdict of its
  newest request, or `not reviewed`. The supervisor cannot state a verdict. Commits
  of others on the same branch are listed too.
- A review that did not finish is filed with the reason. The request stays open.

Before it reads a verdict, the program checks the order of all entries and the
signature of the last. An entry that was written by hand, changed, copied,
removed or signed with another key stops every gate until the clerk's copy is
restored. This is a breach: report it at the owning issue, and do not repair the
register.

## Ask for a review

```sh
speckit-flow review RUN_ID                                    # a contribution, or the documents of a feature at their gate
speckit-flow start --workflow review --request DIR review:DIR # a frozen research request
```

Both file the request. A user that may start the reviewer also starts it and
waits for the review. For `agent-worker` the command prints the number of the
request, and the orchestrator starts the reviewer:

```sh
sudo -n -u agent-reviewer /usr/local/bin/review-request NUMBER
```

Then repeat the first command. It reads the filed review.

The reviewer gets the request, the commits as GitHub has them, the published
issue, the base revision with its rules, and each earlier review of the same
kind of the same runs. For a design, a specification, a plan, a
decomposition or the analysis of a feature's documents it gets the text of the documents as they are
in the checkout, and the commits that the run has published so far. For a workflow definition it gets
the text before and after the change, the rows that the build computes for it and the questions that a
step has to answer. The author of these documents is not named in them, so the clerk cannot
tell when a reviewer is the model that wrote them. The reviewer
gets no message from the author. The clerk and the reviewer read GitHub without
a credential, so the repository must be public and the commits pushed.

`review-request` calls `/usr/local/bin/review-chat NUMBER` as the reader. This is a program of
root that takes the number and nothing else. It sends the filed request, with the prompt from
`/usr/local/lib/clerk`, to two models of a fixed list in a project of their own, and prints their
answers. It checks at the service that each chat was sent exactly this text and was answered by
exactly this model. The login stays with the reader: neither the reviewer nor the output has it.
A second call for the same request reads the same chats. When a chat ends without an answer in the
form of the prompt, the review is filed as not finished and the next call asks that model again.

## File what a supervisor saw

At `ground`, `look` and `settle` of a `drive-agent` run:

```sh
speckit-flow file RUN_ID < answer.json
```

The brief of the gate names the fields. The gate opens when the register has the statement for this
pass of the gate, so each look needs its own. `settled` also needs an accepted review of every commit of the
session. Without it, or without a clerk on the machine, the answer is `not_done`, which needs no statement.

## Assign research work

`speckit-flow allocate` and `flow review authorize` file the assignment and print the
entry with its signature as one token. The run carries the token, and each gate of
the run checks it with the fixed public key. So a run on another machine can check its
assignment without the register.

## Other machines

A machine without the register cannot pass a gate that needs a review. Its agent
can still say that work remains or that it is blocked, which needs no review.
Push the branch and continue the run on the review host.
