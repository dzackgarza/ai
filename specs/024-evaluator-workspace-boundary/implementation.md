# Working on an assigned change

This draft describes one candidate for the public interface. Only a
revision that T002 selects after the baseline and publishes with
independent approval may accompany an assignment.

## Entry and submission

Use the native Spec Kit assignment to obtain the task, intended
behavior, public interfaces, editable source and this contract. The host
checks identity, session, approved revisions and allowed paths at entry,
retry, resume and handoff. An incompatible session, a missing or changed
contract or an unapproved revision stops the assignment.

Work in the fresh source directory with the supplied editing tools.
The host permits reads and edits only within the assigned view. It
refuses links out of that view and changes outside the permitted paths.
The directory has no repository history, remotes or inherited credentials.
Only the host can access the full repository and run history. A process,
mount, tool or delegated session cannot extend the assignment.

Submit the edited paths by advancing the bound task. The host takes the
changes against the assigned base. It refuses a stale base, an unbound
submission or an attempt to supply a command. Only the authorized host
runs the work and publishes a successful result.

## Result and recovery

The host returns the task state, exit status, pass and fail counts and
resource stops. A case can have a stable opaque identifier and a public
description of the intended behavior. Compiler and type errors, lint
identifiers and traceback frames for editable files can identify the
source location. A mixed diagnostic retains only the permitted parts.
There are no private paths, frames, source lines, identities, comparison
values or unrestricted logs in the response.

If further work is needed, correct the submitted source and advance the
same assignment again. Only the authorized transition permits a retry.
A preparation failure leaves the result unproved. A refusal preserves
the work and grants no additional permission. Report a suspected defect
in the requirements or acceptance through the workflow. Its independent
owner receives the complete record. Recovery retains the original goal,
permitted operations and valid evidence.
