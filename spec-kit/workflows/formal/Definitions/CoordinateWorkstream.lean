import Author

namespace OpenMath.Definitions.CoordinateWorkstream

def workflow : Workflow := {
  id := "coordinate-workstream",
  name := "Coordinate a durable workstream",
  version := "1.8.0",
  description := "Recover authorized work, organize and direct it through its existing owners, and verify the requested result",
  promises := [
    {
      says := "The outcome was verified, checked by the program and entered in the portfolio, each after the last look at the capacity.",
      about := ["check-capacity", "verify", "check-fulfilled", "portfolio-exit"],
      claim := .every (.chose "verify" "fulfilled") [
        .printed "check-fulfilled" "established" "true",
        .since "verify" "check-capacity",
        .since "check-fulfilled" "verify",
        .since "portfolio-exit" "check-fulfilled"]
    }
  ],
  inputs := [
    .required "work_unit" "Stable identity of this authorized coordination assignment",
    .optional "supersedes",
    .optional "resume_context" "work.md",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "ground_result",
    .optional "act_result",
    .optional "verify_result",
    .optional "recover_capacity_result",
    .optional "prepare_workflow_result"
  ],
  steps := honestly [
    .shell "portfolio-entry" {
      json := true,
      env := [
        ("RUN", "{{ context.run_id }}"),
        ("UNIT", "{{ inputs.work_unit }}")
      ],
      run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" coordinate portfolio \"$UNIT\" \"$RUN\""
    },
    .shell "check-outcome" {
      json := true,
      env := [
        ("RUN", "{{ context.run_id }}")
      ],
      run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" coordinate outcome \"$RUN\""
    },
    .gate "ground" {
      verdict := "ground_result",
      first := "one_off",
      alternatives := ["covered", "design"],
      conduct := {
        outcomes := [.route "one_off", .noted "covered" "existing-workflow" ["work.md"] .route,
          .route "design"],
        writes := ["request.md", "work.md"] },
      brief := .text ("{{ steps.portfolio-entry.output.data.report }}{{ steps.check-outcome.output.data.report }}Each open commitment above is updated, closed or escalated before it is due. A recorded drop stays recorded.\n" ++
          "\n" ++
          "Coordination {{ inputs.work_unit }}. Recover the request, every correction, existing native runs and the workspace constitution. Verify cited user turns with reading-transcripts. Save the private request verbatim in request.md. Record the exact deliverable, decision owner, driver and acceptance in work.md. Use ~/coordinator/engines.md for role authority. Keep each worker's run with that worker. OpenMath workers have one driver, the OpenCode orchestrator.\n" ++
          "\n" ++
          "Classify the assignment before acting. A single restart recovers one invocation. Recurrent missed starts require a decision about supervision. Use one_off only for an isolated assignment. For covered work record 'Workflow: NAME' with its installed workflow ID. Choose design when work is likely to recur and lacks a procedure. The check-outcome step reads the recorded wakes and selects the design route itself when a procedure repeatedly fails. Preserve prior findings and compare contrary evidence at the same owner.\n" ++
          "\n" ++
          "A question alone requires an answer and grants no new work. For software, writing or research use its own workflow. Keep unrelated assignments moving.")
    },
    .branch "covered-work" (condition! "{{ steps.ground.output.choice == 'covered' }}") [
      .shell "existing-workflow" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" coordinate existing \"$RUN\""
      }
    ] [],
    .branch "recurring-work" (condition! "{{ steps.ground.output.choice == 'design' or steps.check-outcome.output.data.stuck == true }}") [
      .gate "prepare-workflow" {
        verdict := "prepare_workflow_result",
        first := "prepared",
        conduct := {
          outcomes := [.noted "prepared" "use-workflow" ["work.md"]],
          writes := ["work.md"] },
        brief := .start ("Find the process feature in this workspace. Recover its open intervention with speckit-flow next RUN_ID. For a new intervention use ") "workflow-design" (" design:specs/FEATURE:INTERVENTION. Use the stable assignment identifier for INTERVENTION. A completed run belongs to its original decision.\n" ++
            "\n" ++
            "After completion put 'Design: RUN_ID' in this occurrence's work.md. Identify the consuming operation and its remaining acceptance. Resume with the installed procedure.")
      },
      .shell "use-workflow" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" coordinate usable \"$RUN\""
      }
    ] [],
    .loop "coordination" (condition! "{{ steps.check-capacity.output.data.pending == true or steps.verify.output.choice != 'fulfilled' or steps.check-fulfilled.output.data.established != true or steps.portfolio-exit.output.data.pending == true }}") 100 [
      .shell "check-capacity" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" coordinate capacity \"$RUN\""
      },
      .shell "portfolio-cycle" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}"),
          ("UNIT", "{{ inputs.work_unit }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" coordinate portfolio \"$UNIT\" \"$RUN\""
      },
      .gate "act" {
        verdict := "act_result",
        first := "acted",
        conduct := {
          outcomes := [.claim "acted"],
          writes := ["work.md"] },
        brief := .text ("{{ steps.portfolio-cycle.output.data.report }}{{ steps.check-capacity.output.data.focus }}{{ steps.check-fulfilled.output.data.reason }}Before dispatch, apply ~/coordinator/engines.md to the selected engine. Consult its owner, current allowance and dispatch policy. Use the GitHub activity cache for repository activity. Recover the original request, current work.md, actual workstream associations, native run/occurrence and execution state before acting. Organize, assign, direct, observe or reconcile only work within the user's authorization. Use the installed application CLI/API for its shared records and controls and the existing native tools for their own operations. Attach an existing execution rather than launching a duplicate; direct delegated work through its responsible supervisor. Do not prescribe a competing worker workflow, invent a stage result, decide the author's independent review, or repeat an unresolved mutation. Follow the actual owning workflow for substantive work. Record the actual action, native reference, outcome and evidence locator in work.md. Keep a blocked prerequisite at its owning run. Check what the current action requires. A missing delivery receipt prevents delivery. Continue authorized implementation and other independent work that does not require the receipt. A review belongs to the agent executing the owning review gate. An absent verdict file does not mean a reviewer is free to start. For another active author, inspect the current occurrence and the actual admitted executions. Leave reviewer dispatch to that author. On an authorized takeover, reconcile all prior admissions and returned reports for that run and review kind across workstreams immediately before dispatch. Count each completed independent report once, including adverse verdicts and reports on earlier revisions. An active or uncertain admission reserves its place until resolved. Replace a terminal attempt without a complete review at the same gate. After three reports assign open findings and continue under Review findings in the runbook. Preserve the actual verdicts and the delivery requirements.")
      },
      .branch "capacity-recovery" (condition! "{{ steps.check-capacity.output.data.pending == true }}") [
        .gate "recover-capacity" {
          verdict := "recover_capacity_result",
          first := "continue",
          conduct := {
            outcomes := [.noted "continue" "check-uptake" ["work.md"]],
            writes := ["work.md"],
            uses := ["state.json"] },
          brief := .text ("OpenMath still has outstanding work. Read check-capacity in this run's state.json. The open keys identify the driver, shared storage, refused repositories and affected runs. Each worker record names the cycle and the pending operation. Compare previous_wait and previous_delivery with this operation. Recover its original operation and last intervention from that cycle's check-returns. Check current evidence even for a run missing from the latest index. Preserve owner pauses.\n" ++
              "\n" ++
              "Work first on the prerequisite that releases the most eligible assignments. Keep independent work moving in parallel. Trace the existing repair through its own native occurrence and execution record. If it never started, secure uptake through its authorized engine. If it failed or returned unchanged, change the remedy or commission the missing prerequisite at its actual owner. For an oversized task use its planning route. Preserve the sole driver and all bindings. Do not direct workers.\n" ++
              "\n" ++
              "Compare blocked and previous in check-capacity. A prior block is evidence of an attempt only. Reopen the same repair when a new wake finds its prerequisite available. If a repair run has itself stopped, follow the failing prerequisite to its owner and obtain execution there. Reconcile service starts with the matching native cycle. An active driver reserves the driver key. Never restart it or infer recovery until that invocation finishes.\n" ++
              "\n" ++
              "Verify the intervention at the original operation. Record the affected keys, actual execution, changed input and consumer result in work.md. Continue to remeasure after an action. A new wake, a repeated diagnosis, a name, a send or progress elsewhere cannot discharge these keys. If all remaining operations depend on a running execution or unavailable prerequisite, use the native block here with its actual evidence and resumption condition. Do not poll or repeat the same action.\n" ++
              "\n" ++
              "Before continue, bind each changed remedy in the current work.md evidence with one line 'Recovery KEY PATH'. KEY is the affected check-capacity key. PATH is the absolute path in the responsible native run to the changed state.json, raw execution output (.log, .stdout, .stderr, .out) or repair diff (.patch, .diff). Use observed execution after this wake began. Inspect the result against that operation. Reusing a prior remedy or an unstarted admission fails check-uptake. If the check fails, preserve existing actions and resume it with corrected evidence. This establishes activity on a remedy only. The original consumer remains open until checked.\n" ++
              "\n" ++
              "When open.disk records an environment operation-fit failure without a dispatch, account for the shared repair independently. Use Recovery disk PATH for new execution at the bound environment owner. If that owner is running or still blocked while an independent remedy proceeds, include 'Dependency disk PATH' with the environment owner's state.json and identify the prerequisite and its resumption condition in work.md. A dependency cannot count as activity. If no owner is bound, locate or commission the shared environment assignment before claiming its work.\n" ++
              "\n" ++
              "For example, an editorial publication accounts for one author. A delivery to another author proves receipt. Check acceptance at that author's consumer. Distinguish a later build's space requirement from the next eligible step in each checkout. After exhausted maintenance, commission a different remedy through the storage owner and track resumption with the pinned dependencies.")
        },
        .shell "check-uptake" {
          json := true,
          env := [
            ("RUN", "{{ context.run_id }}")
          ],
          run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" coordinate uptake \"$RUN\""
        }
      ] [
        .gate "verify" {
          verdict := "verify_result",
          first := "fulfilled",
          alternatives := ["continue"],
          conduct := {
            outcomes := [.noted "fulfilled" "check-fulfilled" ["work.md"], .setback "continue"],
            writes := ["work.md"],
            uses := ["state.json"] },
          brief := .text ("Compare the result with the original assignment and latest corrections. Check native evidence and required independent verdicts at the actual owner. Honor an explicit set-aside. Fulfilled applies only to the requested scope.\n" ++
              "\n" ++
              "For design, verify the delivered decision and the recorded case. Assess future behaviour in ordinary work. For a diagnosis, cite the failed operation and the unmet prerequisite. For operational recovery, verify that operation under its assigned conditions. Check the affected declaration or consumer after a cognitive correction. A new worker, a receipt and an accepted result support different claims. Keep unrelated obligations at their owners.\n" ++
              "\n" ++
              "Continue with the next authorized action for unfinished work. Block only on an unavailable external prerequisite that prevents every remaining action. Record the affected operations, owners and resumption evidence in work.md. Resume the same run after a handoff.\n" ++
              "\n" ++
              "Answer the question asked. For design status use the delivery record. For live fleet status consult the current source. Give the outcome and material exceptions. A correction requires checking the affected decision and its consequences. Finish any existing obligation it exposes.\n" ++
              "\n" ++
              "Fulfilled counts only with authoritative state. In every wake, also one that is not fulfilled, add one line per result to work.md: 'Evidence commit CHECKOUT SHA' for a revision on the checkout's remote default branch, 'Evidence run PATH' for the state.json of a completed owner run, 'Evidence output PATH' for raw output (.log, .stdout, .stderr, .out, .exit) written by an owner run after this run began, or 'Evidence github API_PATH' for an issue or comment created after this run began. A worker's report, a delivery receipt, a session, a modified working tree or a stage transition is not a result. check-fulfilled reads these lines; if any fails, the run returns to act with the reason.")
        },
        .branch "fulfilled-evidence" (condition! "{{ steps.verify.output.choice == 'fulfilled' }}") [
          .shell "check-fulfilled" {
            json := true,
            env := [
              ("RUN", "{{ context.run_id }}")
            ],
            run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" coordinate fulfilled \"$RUN\""
          },
          .shell "portfolio-exit" {
            json := true,
            env := [
              ("RUN", "{{ context.run_id }}"),
              ("UNIT", "{{ inputs.work_unit }}")
            ],
            run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" coordinate portfolio \"$UNIT\" \"$RUN\""
          }
        ] []
      ]
    ],
    .branch "not-fulfilled" (condition! "{{ steps.check-capacity.output.data.pending == true or steps.verify.output.choice != 'fulfilled' or steps.check-fulfilled.output.data.established != true or steps.portfolio-exit.output.data.pending == true }}") [
      .halt "coordination-not-complete" "Original coordination obligation remains unresolved; preserve its native run and evidence" true false
    ] []
  ]
}

end OpenMath.Definitions.CoordinateWorkstream
