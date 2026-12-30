import Author
import Forms

namespace OpenMath.Definitions.DriveAgent

def workflow : Workflow := {
  id := "drive-agent",
  name := "Drive an autonomous worker session",
  version := "1.2.6",
  description := "Ground the workspace, brief, launch, supervise with source-grounded reviews, and settle one engine session of a worker agent",
  inputs := [
    .required "work_unit" "Stable identity of this driven session",
    .optional "supersedes",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "ground_result",
    .optional "brief_result",
    .optional "launch_result",
    .optional "await_result",
    .optional "review_result",
    .optional "settle_result"
  ],
  steps := honestly [
    .gate "ground" {
      verdict := "ground_result",
      first := "grounded",
      conduct := {
        outcomes := [.claim "grounded"],
        writes := ["request.md", "drive.md"] },
      brief := .text ("Drive: {{ inputs.work_unit }}. Work from ~/coordinator. Read the coordinator constitution, ~/coordinator/engines.md for the chosen engine and its dispatch policy, the engine's owner document named in its Engines table, and the target repository's AGENTS.md, README, constitution and the plan or issue that owns the assigned work. Record the owner's assignment and every later owner message word for word in .specify/workflows/runs/{{ context.run_id }}/request.md.\n" ++
          "\n" ++
          "Establish the workspace before any worker touches it. Fetch the target repository and compare its branch with its remote; integrate a diverged branch yourself by a forward merge that keeps the newer owner-authored plan and upstream code fixes, then push. List every other active workstream, chat or agent process whose working directory is the same checkout, and every open Spec Kit run there; a second writer on one checkout needs its own worktree. Read the engine's remaining allowance from its own interface (for Freebuff the hours line of its start screen); a pool reading that usage-limits does not report, or reports as 0%, is unknown, not free.\n" ++
          "\n" ++
          "Record in .specify/workflows/runs/{{ context.run_id }}/drive.md: target checkout and revision, engine and model chosen with the coordinator dispatch policy that selects them, remaining allowance, the plan entry or issue the worker starts from, and the other writers found.")
    },
    .gate "brief" {
      verdict := "brief_result",
      first := "briefed",
      conduct := {
        outcomes := [.claim "briefed"],
        writes := ["drive.md"] },
      brief := .text ("Drive: {{ inputs.work_unit }}. For Freebuff Sage stub work, use ~/coordinator/goals/sage-stubs-freebuff.md instead of the general brief below. The worker advances its own implementation run and receives automatic feedback.\n" ++
          "\n" ++
          "For other work, write the worker's goal file under ~/coordinator/goals/ and commit it. The goal states the task and its source of truth, not a method: the repository, the plan or queue the worker takes work from, how it proves each unit (the repository's focused recipes), and that it commits and pushes each finished unit. Name every input the owner has fixed and forbid editing it: an owner-authored spec, plan or task list is fixed input; the worker implements it and does not re-run specification, planning, task generation or analysis over it. The goal is resent after every turn, so it must read correctly mid-task: tell the worker to continue a task in progress. Do not tell the worker to stop to ask or to report.\n" ++
          "\n" ++
          "Return briefed when the committed goal file meets these conditions; record its revision in .specify/workflows/runs/{{ context.run_id }}/drive.md.")
    },
    .gate "launch" {
      verdict := "launch_result",
      first := "launched",
      conduct := {
        outcomes := [.claim "launched"],
        writes := ["drive.md"] },
      brief := .text ("Drive: {{ inputs.work_unit }}. For Freebuff, apply ~/coordinator/engines.md#freebuff-sessions at launch, recovery and the hour boundary. For Sage stub work, start the session with ~/coordinator/stub_worker.py RUN_ID in tmux using the implementation run ID. For other work, start the engine session in the target checkout, following the engine's owner document. You are the driver: you send every message to the worker yourself, written for the chat's current state. No script, loop or timer types into the worker or re-sends a message; engines forbid scripted use and refuse repeated messages. Use tmux through `command tmux`. Stop a process by its PID from ps, never by pkill -f with a pattern that also matches your own shell command.\n" ++
          "\n" ++
          "Send the goal as the first message and confirm from the worker's own screen and chat log that the first turn started on it: the chat names the task, and the worker reads the plan entry it was given or, for Freebuff Sage stub work, starts on the supplied unit. Start the event watcher: it only reports, and never sends to the worker. It reports each finished turn with the worker's last words, each commit, every edit to fixed inputs, the worker idle for 3 minutes, the chat log quiet for 15 minutes, and a review tick at most every 20 minutes. Record pane ids, chat log path and watcher in .specify/workflows/runs/{{ context.run_id }}/drive.md.")
    },
    .loop "supervise-loop" (condition! "{{ steps.await.output.choice != 'session_ended' }}") 100 [
      .gate "await" {
        verdict := "await_result",
        first := "woken",
        alternatives := ["session_ended"],
        conduct := {
          outcomes := [.setback "woken", .claim "session_ended"],
          writes := ["supervise.md"],
          form := some Forms.waking },
        brief := .text ("Drive: {{ inputs.work_unit }}. Wait for the next reason to review: a watcher event (finished turn, commit, edit of fixed input, idle worker, quiet chat log), a review tick at most 20 minutes after the last review, or an owner message. Return woken with that reason recorded in .specify/workflows/runs/{{ context.run_id }}/supervise.md. Return session_ended when the engine reports its allowance exhausted or the owner stops the session; the last review still follows.")
      },
      .gate "review" {
        verdict := "review_result",
        first := "reviewed",
        conduct := {
          judges := some { of := ["launch", "await"] },
          outcomes := [.relayed "reviewed"],
          writes := ["supervise.md"],
          review := some {},
          form := some Forms.visit },
        brief := .text ("Drive: {{ inputs.work_unit }}. Review the worker now, for the reason recorded at await. An event alone is not a review. Read the worker's uncommitted diff and new commits in full, and the chat since the last review. Judge them against the assigned plan entry, the target repository's AGENTS.md and the primary sources the work must follow (for stubs, the library source at the cited lines). Spot-check signatures and claims against those sources yourself. Check that fixed inputs are unchanged. Check throughput: the time since the worker's last commit, and what the worker spent it on (repeated slow checks, re-reading, approaches it then reverses). No commit for 30 minutes of work, or a slow check repeated after each small edit, is drift: correct the method in the same occurrence, leave advancement with the implementer for Freebuff Sage stub work or tell the worker to commit what it has for other work, and put the method rule into the brief.\n" ++
            "\n" ++
            "Act on what you find in the same occurrence. A wrong result, scope drift or edit of fixed input: interrupt the worker, restore the fixed input from the committed revision after saving the worker's diff, and correct the brief or tell the worker in its chat, naming the source line. A stall: read the engine's log for the cause before acting. A worker that stopped before its work is done gets a new message from you that names what remains; never re-send an earlier message. Freebuff keeps one conversation across its metered hours: at \"Your free session ended\" send a message in the same chat; at \"This session was released ... Enter: retry\" press Enter; then confirm the admission.\n" ++
            "\n" ++
            "Record each review in .specify/workflows/runs/{{ context.run_id }}/supervise.md: time, what was read, findings, actions.")
      }
    ],
    .branch "session-still-running" (condition! "{{ steps.await.output.choice != 'session_ended' }}") [
      .halt "session-still-running-failure" "The supervise loop reached its review limit while the engine session continues; the session is not settled" true true
    ] [],
    .gate "settle" {
      verdict := "settle_result",
      first := "settled",
      conduct := {
        judges := some { of := ["launch", "await"] },
        outcomes := [.relayed "settled" .report],
        writes := ["settle.md"],
        review := some {},
        form := some Forms.settlement },
      brief := .text ("Drive: {{ inputs.work_unit }}. The session has ended. Reconcile from evidence: every commit the worker pushed, each checked plan box against its implementation, uncommitted work left in the checkout, the worker's open Spec Kit runs, and allowance used against units delivered. Use Reviewer invocation in the runbook to give a fresh reviewer the runbook's fixed reviewer prompt over the worker's commits of this session, with the plan entry as the request; record its verdict in .specify/workflows/runs/{{ context.run_id }}/settle.md. A finding is either fixed or recorded with the next session's brief; a false checkbox is unchecked by a commit naming the reason.\n" ++
          "\n" ++
          "For Freebuff Sage stub work, hand the unfinished unit and its implementation run back to the implementer. For other work, commit or hand over the uncommitted work as the plan's task in progress; never leave it undecided. Stop the watcher. Remove panes, worktrees and checkouts that no later work needs. Record the next session's starting point in .specify/workflows/runs/{{ context.run_id }}/settle.md.")
    }
  ]
}

end OpenMath.Definitions.DriveAgent
