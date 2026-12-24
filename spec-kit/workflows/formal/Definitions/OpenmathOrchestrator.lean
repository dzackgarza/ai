import Author

namespace OpenMath.Definitions.OpenmathOrchestrator

def workflow : Workflow := {
  id := "openmath-orchestrator",
  name := "OpenMath orchestration cycle",
  version := "7.1.0",
  description := "Collect each lane's plain fields, ask the agent the typed questions that need its reading, compute every lane's and every held run's action deterministically and take all actions of the cycle together.",
  required := [
    ("", ["collect", "select-lane", "inspect-holds", "cycle-action-evidence"]),
    ("lane-actions", ["act", "check-actions"]),
    ("stalled-assignments", ["compose", "check-dispatch", "dispatch", "check-returns"]),
    ("host-operations", ["host-work", "check-host-work"])
  ],
  inputs := [
    .required "work_unit",
    .optional "supersedes",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "recover_result",
    .optional "answer_result",
    .optional "act_result",
    .optional "host_result"
  ],
  steps := [
    .shell "agents" {
      json := true,
      run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator stop"
    },
    .shell "collect" {
      json := true,
      timeout := some 900,
      env := [
        ("RUN", "{{ context.run_id }}")
      ],
      run := "set -eu\n" ++
        "run=\".specify/workflows/runs/$RUN\"\n" ++
        "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator snapshot \"$run\"\n" ++
        "openmath-status meter > \"$run/meter.json\"\n" ++
        "openmath-status vm agents --json > \"$run/agents.json\"\n" ++
        "openmath-status vm resources --json > \"$run/resources.json\"\n" ++
        "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator collect \"$run\""
    },
    .branch "questionnaire" (condition! "{{ steps.collect.output.data.ask == 'yes' }}") [
      .gate "answer" {
        verdict := "answer_result",
        first := "answered",
        conduct := {
          outcomes := [.either "answered" "check-answers" ["answers.json"]],
          writes := ["answers.json"],
          uses := ["questions.json"] },
        brief := .text ("Read the complete questions.json for this run. The list below groups questions by the first word of subject when several groups exist. You choose no action: the select-lane step computes every lane's action, the daily disk pass and its chat from these answers and the plain fields of the snapshot. Read the lane's block, run directory, owning issue and the holder's chat as each question needs, with `openmath-status log` and `openmath-status files get` for the worker side, and the disk measurement in the snapshot for the disk pass. Do not send anything.\n" ++
            "\n" ++
            "Give each group to a local `general` reader in parallel. Supply this gate's evidence requirements and the exact path `.specify/workflows/runs/{{ context.run_id }}/questions.json`. Each reader filters by the first word of subject, reads the primary evidence, and writes only its own `answers.d/GROUP.json` beside the questions file. Use the group name with slashes replaced by underscores. Include the daily group when listed. Never delegate gate decisions, dispatch, worker edits or research tasks.\n" ++
            "\n" ++
            "Each file maps applicable question IDs to `{\"value\": VALUE, \"evidence\": \"LOCATOR\"}`. Use booleans for bool, listed options for enum and nonempty strings for locator and text. Cite a file and line, issue comment URL or chat turn. Omit inapplicable answers. Check the evidence. The native step validates all groups together and writes answers.json. On error have the responsible reader correct only its file, then run `speckit-flow resume {{ context.run_id }}`. Never reuse another cycle's answers.\n" ++
            "\n" ++
            "{{ steps.collect.output.data.questionnaire }}\n" ++
            "\n" ++
            "answered: answers.d covers every applicable question exactly once.")
      },
      .shell "check-answers" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator answers \".specify/workflows/runs/$RUN\""
      }
    ] [],
    .shell "select-lane" {
      json := true,
      env := [
        ("RUN", "{{ context.run_id }}")
      ],
      run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator decide \".specify/workflows/runs/$RUN\""
    },
    .branch "lane-actions" (condition! "{{ steps.select-lane.output.data.has_commands == 'yes' }}") [
      .gate "act" {
        verdict := "act_result",
        first := "acted",
        conduct := {
          outcomes := [.shown "acted" "check-actions"],
          uses := ["work.json"] },
        brief := .text ("The select-lane step computed these actions from the snapshot and your answers. Run `bash .specify/workflows/runs/{{ context.run_id }}/actions.sh` once. It runs each command below in order, skips a command whose earlier run succeeded, and records each output and exit status under receipts/ in this cycle's run directory. Exit status 3 of `openmath-status say --if-idle` means the chat became busy before delivery; that lane waits for the next cycle. Compose no message and send nothing else.\n" ++
            "\n" ++
            "{{ steps.select-lane.output.data.listing }}\n" ++
            "\n" ++
            "acted: actions.sh has recorded the command receipts. Advance immediately so held runs can continue. The host-work gate owns all work.json entries.")
      },
      .shell "check-actions" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator command-receipts \".specify/workflows/runs/$RUN\""
      }
    ] [],
    .shell "inspect-holds" {
      json := true,
      env := [
        ("CYCLE", "{{ context.run_id }}")
      ],
      run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator inspect-holds \"$CYCLE\""
    },
    .branch "stalled-assignments" (condition! "{{ steps.inspect-holds.output.data.due == 'yes' }}") [
      .shell "ask-holds" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator holds \".specify/workflows/runs/$RUN\""
      },
      .branch "recover-questions" (condition! "{{ steps.ask-holds.output.data.ask == 'yes' }}") [
        .gate "recover" {
          verdict := "recover_result",
          first := "answered",
          conduct := {
            outcomes := [.either "answered" "compose" ["recover-answers.json"]],
            writes := ["recover-answers.json"],
            uses := ["recover-questions.json", "state.json", "recovery.md"] },
          brief := .text ("Read the complete recover-questions.json for the held runs in inspect-holds of this cycle's state.json. The list below groups questions by the first word of subject when several groups exist. You choose no send and no wait: the compose step computes each run's remedy, wait and recovery.md from your answers and the hold's plain fields, check-dispatch checks them, and dispatch sends them. Read without sending messages or writing to any worker.\n" ++
              "\n" ++
              "Read the exact holder's latest return, its native occurrence and source with `openmath-status log` and `openmath-status files get`. Use the actual issue and approved task order. A delivery receipt establishes transport only: inspect-holds gives since_delivery, and unchanged means the native run did not move after the last delivery. An idle chat's last tool call without its result leaves that operation unresolved; inspect the original output path, run and job. A status read or repeated plan is a status-only return; acknowledgement, dispatch and swarm labels establish nothing. A changed source that compiled still needs its export, independent review and publication.\n" ++
              "\n" ++
              "If research_operation is present, distinguish the holder's own unfinished assignment from a missing input. Check the live source and assignment again. Classify a concrete change or check by its result, and a report without either as status-only. A difficult proof within the assignment does not require a new source authority. Name the next consumer of the last checked result and the library result or source argument to reuse. Respect the boundary between defining a statement and proving it.\n" ++
              "\n" ++
              "For the next source, name the exact first source and declaration, the next consuming declaration after a partial result, or for a wrong premise the owning issue correction, the primary source locator and the distinction to test in the actual target. For a missing definition name the fully qualified declaration with its module, source, Lean type and consuming expression. Missing definitions go to the statement planner, faulty premises to the source authority, tools to the installation owner and unused review receipts to their original consumer. Never clear a worker block. A completed download alone does not establish a usable toolchain. For a blocked maintenance run, only the shared environment owner's provider check, printed for this run and provider UID, establishes the prerequisite; host checks and inventory do not.\n" ++
              "\n" ++
              "Give each group to a local `general` reader in parallel. Supply this gate's evidence requirements and the exact path `.specify/workflows/runs/{{ context.run_id }}/recover-questions.json`. Each reader filters by the first word of subject, reads the primary evidence, and writes only its own `recover-answers.d/GROUP.json` beside the questions file. Use the group name with slashes replaced by underscores. Include the daily group when listed. Never delegate gate decisions, dispatch, worker edits or research tasks.\n" ++
              "\n" ++
              "Each file maps applicable question IDs to `{\"value\": VALUE, \"evidence\": \"LOCATOR\"}`. Use booleans for bool, listed options for enum and nonempty strings for locator and text. Cite a file and line, issue comment URL or chat turn. Omit inapplicable answers. Check the evidence. The native step validates all groups together and writes recover-answers.json. On error have the responsible reader correct only its file, then run `speckit-flow resume {{ context.run_id }}`. Never reuse another cycle's answers.\n" ++
              "\n" ++
              "{{ steps.ask-holds.output.data.questionnaire }}\n" ++
              "\n" ++
              "answered: recover-answers.d covers every applicable question exactly once.")
        }
      ] [],
      .shell "compose" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator compose \".specify/workflows/runs/$RUN\""
      },
      .shell "check-dispatch" {
        json := true,
        env := [
          ("CYCLE", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator check-dispatch \"$CYCLE\""
      },
      .shell "dispatch" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator dispatch \".specify/workflows/runs/$RUN\""
      },
      .shell "check-returns" {
        json := true,
        env := [
          ("CYCLE", "{{ context.run_id }}"),
          ("DECISION", "{{ steps.dispatch.output.data.decision }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator check-returns \"$CYCLE\" \"$DECISION\""
      }
    ] [],
    .branch "host-operations" (condition! "{{ steps.select-lane.output.data.has_work == 'yes' }}") [
      .gate "host-work" {
        verdict := "host_result",
        first := "recorded",
        conduct := {
          outcomes := [.either "recorded" "check-host-work" ["work.json"]],
          writes := ["work.json"] },
        brief := .text ("The native dispatch steps are finished. Perform the following host operations under their existing authority. Give independent items to local `general` subagents in parallel. Check the named operation at its source. For GitHub evidence use the allowed `gh issue view` with comments or a bounded local reader. Never delegate dispatch, unblocking or research work.\n" ++
            "\n" ++
            "{{ steps.select-lane.output.data.tasks }}\n" ++
            "\n" ++
            "One local writer saves `.specify/workflows/runs/{{ context.run_id }}/work.json` keyed by item ID. Each value is {\"outcome\": \"done\" or \"obstacle\", \"evidence\": \"LOCATOR\"}. When a command receipt is unresolved, include the exact provider_result requested for that cycle, key, command and chat. A missing or ambiguous result is an obstacle. An unavailable capability is an obstacle. Retain any valid results already written for this run.\n" ++
            "\n" ++
            "recorded: every listed operation has a result and evidence.")
      },
      .shell "check-host-work" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" orchestrator receipts \".specify/workflows/runs/$RUN\""
      }
    ] [],
    .shell "cycle-action-evidence" {
      json := true,
      env := [
        ("CYCLE", "{{ context.run_id }}")
      ],
      run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" account-cycle \".specify/workflows/runs/$CYCLE\""
    }
  ]
}

end OpenMath.Definitions.OpenmathOrchestrator
