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
| `agent-worker` | Read the register. Run `clerk request` and `clerk assign` as the clerk, not `clerk supervise`: a worker does not supervise itself. | Read the clerk's home, write the register, file a review, start, choose or stop a reviewer. |
| `agent-reviewer` | Run the service `review-queue`, which starts each reading. Read the register. Run `clerk review` as the clerk, and `review-chat NUMBER` as the reader. | Read the clerk's home or the login of the models, write the register, file a request or an assignment. |
| the reader | Hold the client logins and read the usage limits. | Choose what the models are asked. `review-chat` takes it from the register. |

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
  The clerk reads the commits from GitHub. A request names what its reader is given:
  a contribution names the revision that holds its commits, and a request without a
  revision carries its documents as files. The clerk refuses a request with neither,
  and it checks the entry that it files against the form of a request. Request 1176
  was filed before this check for a run without a commit. The queue does not read it,
  and the index counts no commit for it. The same subject is filed once, so an
  adverse review is not removed by a second request. One case is filed again: a
  review that is adverse although its answer names nothing against the work, with
  the verdict `aligned`, no holding finding, no earlier finding called open and no
  unmet requirement. The clerk filed such reviews until 1 January 2027 when an
  answer left out an earlier finding, and the author had nothing to correct.
- A **review** names a request and holds the reviewer's answer. The clerk computes
  the outcome from the answer. A request takes two reviews by two models, because each
  finds what the other misses. A model that the commits credit as a writer is refused.
  The second reviewer starts in a fresh session after the first finishes. The clerk refuses
  reviews whose hours overlap. Neither session receives the other's report.
  One adverse review refuses the work. The review of a later request must show in the
  files that each holding finding of the earlier reviews of the unit is settled, so asking again
  without a correction does not help. A finding is owed until both reviewers of one later
  request answer that it is settled; after that no reviewer answers it again. The reader
  hands the reviewer the owed findings as `earlier-findings.json`. An answer that leaves
  one of them out is not an answer: the reader does not take it and the clerk does not
  file it, and another model reads the request. An answer that calls a finding open is
  filed and is adverse. `owed_until_settled` and `complete_answers_each` in
  [Register.lean](../spec-kit/workflows/formal/Register.lean) state the two rules.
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

Both file the request and wait until the register holds both verdicts, often 10 to 20
minutes. Then they print the review and the run goes on. Nobody starts a reading: the
service `review-queue` on rack reads each filed request by itself. A session of
`agent-worker` needs no driver and no `sudo` for a review.

When a harness stops the command, or it ends after 55 minutes without two verdicts, run it
again. The same work gives the same request number, so it waits for the same reading. A run of
the `review` workflow continues with `speckit-flow resume RUN_ID`.

The queue works on two requests at a time. A reading without an answer, for example
because every reader has used its limit, is repeated after 1 minute, then after 2, 4 and so
on, up to 6 hours. A later request for the same phase, runs and unit replaces an unread one. The
register is the only state of the queue, so a restart of rack loses no request and repeats
no finished review.

```sh
systemctl status review-queue            # on rack: is the queue active
sudo journalctl -u review-queue -n 50    # which readings started and how they ended
```

The reviewer gets the request, the commits as GitHub has them, the published
issue, the base revision with its rules, and each earlier review of the same
kind of the same runs. For a design, a specification, a plan, a
decomposition or the analysis of a feature's documents it gets the text of the documents as they are
in the checkout, and the commits that the run has published so far. For a workflow definition it gets
the text before and after the change, the rows that the build computes for it and the questions that a
step has to answer. The author of these documents is not named in them, so the clerk cannot
tell when a reviewer is the model that wrote them. The reviewer
gets no message from the author. For work with commits, `workflow-output.json` lists the
files and commits that the workflow wrote itself, such as timing records and
`repair-artifacts` commits. The [clerk's text](../spec-kit/workflows/clerk/workflow-output.md)
says that these are no findings, and which changes in them still are. Push the commits before requesting review.
The clerk checks the published history when it files a revision. Its Git
credential helper uses `direnv` to load `GITHUB_TOKEN` from the clerk's
`~/.envrc`. The host installer copies just that token from the reader.
Rerun the installer after rotating it. The reader uses its own login to
fetch source and issues for a filed request, including private repositories.

`review-request` calls the root-owned `/usr/local/bin/review-chat NUMBER` as the reader.
Both are launchers of `/usr/local/lib/clerk/flow`. The programs are `ReviewRequest.lean` and `ReviewChat.lean`.
The number is the only input. The program verifies each filed file against its digest and
prepares the request, evidence and earlier reviews. Each model starts in a fresh,
writable copy inside [Anthropic Sandbox Runtime](https://github.com/anthropics/sandbox-runtime).
It can search the source, change files and run checks there. The GitHub login, the
register and the original evidence stay outside. The copy disappears when the
client exits. The reviewer account receives the reports and their receipts.

The runtime starts outside the source tree. Only the client enters the copy.
The runtime masks subscription credentials inside the sandbox. Codex reads
the identity claims locally, so its mask covers the signature and the full
access and refresh tokens.

Before each launch, [reviewer selection](../spec-kit/workflows/README.md#reviewer-invocation)
uses the reader's `usage-limits` report. It excludes the credited writers and models that have
already answered. A retry reuses a completed answer for the same prompt. If the clients cannot
provide both reports, the reviewer files any complete report and records the interruption.
Repeat the gate command to request the outstanding reading.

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

On `bahamut`, `speckit-flow` sends forms to `rack` over SSH. The clerk and the
reviewer run there. The laptop fetches the public entries into a temporary
directory and checks their chain and signature on each read.

`just install` runs `speckit-flow check-review-host` on the laptop
and rack. Run the same command to check the connection, command permissions
and register without filing a request. The laptop needs noninteractive SSH
access to `rack`. The coordinator's `scripts/review-host` provisions rack.
