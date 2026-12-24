# The register of reviews

A gate that needs an independent review reads the verdict from one register. No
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
| `agent-worker` | Read the register. Run `clerk request` as the clerk. | Read the clerk's home, write the register, file a review, start a reviewer. |
| `agent-reviewer` | Read the register. Run `clerk review` as the clerk. | Read the clerk's home, write the register, file a request. |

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
  the outcome from the answer. A request takes one review.
- A review that did not finish is filed with the reason. The request stays open.

Before it reads a verdict, the program checks the order of all entries and the
signature of the last. An entry that was written by hand, changed, copied,
removed or signed with another key stops every gate until the clerk's copy is
restored. This is a breach: report it at the owning issue, and do not repair the
register.

## Ask for a review

```sh
speckit-flow review RUN_ID                                    # a contribution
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
runs. It gets no message from the author. The clerk and the reviewer read GitHub
without a credential, so the repository must be public and the commits pushed.

## Other machines

A machine without the register cannot pass a gate that needs a review. Its agent
can still say that work remains or that it is blocked, which needs no review.
Push the branch and continue the run on the review host.
