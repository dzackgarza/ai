import Author

namespace OpenMath.Definitions.WorkflowDesign

def workflow : Workflow := {
  id := "workflow-design",
  name := "Design and improve a recurring workflow",
  version := "1.7.0",
  description := "Ground a workflow intervention in recorded cases and check delivery against its agreed scope.",
  promises := [
    {
      says := "The last evaluation accepted the design, and it took place after the last diagnosis and the last change.",
      about := ["plan", "implement", "evaluate"],
      claim := .every (.chose "evaluate" "complete") [
        .since "evaluate" "diagnose",
        .since "evaluate" "implement",
        .since "evaluate" "bind"]
    }
  ],
  inputs := [
    .required "work_unit",
    .optional "supersedes",
    .optional "resume_context" "work.md",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "frame_result",
    .optional "observe_result",
    .optional "diagnose_result",
    .optional "plan_result",
    .optional "implement_result",
    .optional "bind_result",
    .optional "evaluate_result"
  ],
  steps := honestly [
    .gate "frame" {
      verdict := "frame_result",
      first := "framed",
      conduct := {
        outcomes := [.claim "framed"],
        writes := ["request.md"] },
      brief := .text ("What recurring decision is yours to improve? A failed invocation and a supervisor that repeatedly leaves failures unattended have different owners. Preserve the operational assignment and its driver. Use the coordinator constitution and procedure-enforcement. Identify the actual caller and its authority.\n" ++
          "\n" ++
          "Record the original request, starting revision and corrections privately in request.md. For a cited discussion, use reading-transcripts on the actual user turns and surrounding exchange. Record locators, verified decisions and any missing source. Treat a summary as a lead.\n" ++
          "\n" ++
          "Recover the feature's spec.md, research.md and plan.md. For new work establish the scope, governing sources, owners and acceptance in spec.md. Compare the full objective with the proposed intervention. A sandbox repair alone cannot cover fleet utilization. Identify what finishes this attempt. Limit work to intake and primary evidence.")
    },
    .loop "design" (condition! "{{ (steps.plan.output.choice == 'change' and steps.implement.output.choice == 'replan') or steps.evaluate.output.choice == 'revise' }}") 3 [
      .shell "authority" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" design authority \"$RUN\""
      },
      .gate "observe" {
        verdict := "observe_result",
        first := "recorded",
        conduct := {
          outcomes := [.shown "recorded" "observations"],
          uses := ["state.json", "commit-message.txt"] },
        brief := .text ("Trace a stalled assignment in the frozen workflow.yml and state.json from its last useful result to the first decision permitting drift. Compare a success and a failed remedy where available. For new work, state the predicted recurrence. Compare the actual caller's prompt and mandate below with its decision.\n" ++
            "\n" ++
            "Record the evidence in research.md under stable finding IDs; stage it and write commit-message.txt in this run's directory, and the workflow commits and pushes it. Preserve prior attempts, dated sources, original acceptance, contrary evidence and unknowns. Compare similar work across versions including supervision and failed attempts. A receipt establishes delivery. Find the result used by the original consumer.\n" ++
            "\n" ++
            "{{ steps.authority.output.data.principles }}")
      },
      .shell "git-commit-observe" {
        json := true,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "git-commit-observe")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
      },
      .shell "git-push-observe" {
        json := true,
        timeout := some 3600,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "git-push-observe")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
      },
      .shell "observations" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}"),
          ("DOCUMENT", "research.md")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" design document \"$RUN\" \"$DOCUMENT\""
      },
      .gate "diagnose" {
        verdict := "diagnose_result",
        first := "compared",
        conduct := { outcomes := [.shown "compared" "objective"] },
        brief := .text ("Identify the first decision that could have changed the outcome. Compare rival explanations against the recorded cases. For example, task order can prevent allocation even after disk recovery. Check the next operation of each independent assignment. Trace failed recovery through its actual owner and identify who can arrange a different remedy. Inspect the implicated workflow decisions only.\n" ++
            "\n" ++
            "{{ steps.authority.output.data.recovery }}\n" ++
            "\n" ++
            "{{ steps.observations.output.data.content }}")
      },
      .shell "git-commit-diagnose" {
        json := true,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "git-commit-diagnose")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
      },
      .shell "git-push-diagnose" {
        json := true,
        timeout := some 3600,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "git-push-diagnose")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
      },
      .shell "objective" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}"),
          ("DOCUMENT", "spec.md")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" design document \"$RUN\" \"$DOCUMENT\""
      },
      .gate "plan" {
        verdict := "plan_result",
        first := "change",
        alternatives := ["reuse"],
        conduct := {
          outcomes := [.noted "change" "proposal" ["work.md"],
            .noted "reuse" "proposal" ["work.md"]],
          writes := ["work.md"],
          uses := ["request.md", "commit-message.txt"] },
        brief := .text ("Reconcile the objective below with request.md and later corrections. Compare changing the workflow with reuse and simplification. A requirement to message every idle author would violate an owner pause. Preserve permissions and identify independent work.\n" ++
            "\n" ++
            "Write plan.md against the findings in {{ steps.observations.output.data.path }} before implementation; stage it and write commit-message.txt in this run's directory, and the workflow commits and pushes it. Identify the failure, governing decision, intended result, possible regression, cost limit and observation that could reverse the choice. Distinguish required delivery checks from later comparisons. Name who recovers the original operation.\n" ++
            "\n" ++
            "Record 'Finding: ID' per finding in work.md. Bind the actual decision with 'Workflow: NAME' and 'Decision: STEP_ID' on separate lines. Use the shared workflow and the specific gate, guard or branch to change or reuse. For a new decision give its intended ID. Only choose reuse when the existing decision already suffices.\n" ++
            "\n" ++
            "{{ steps.authority.output.data.questions }}\n" ++
            "\n" ++
            "Answer these in plan.md for each step that it adds or changes. For the bound decision also record in work.md, on separate lines, 'Shortcut: SENTENCE' with what the hurried agent does instead, 'Refused by: STEP_ID' with the program step that refuses it, 'Not done: RESULT' with the result of that decision by which the agent says so, and 'Standard: SENTENCE' with the known mechanism that the design uses, or with those you looked at and what each lacks. A mechanism that is made up for one workflow repeats mistakes that the known one removed. Write none for a check or a result that does not exist. The installed definition is compared with both names, so a planned name has to exist after delivery.\n" ++
            "\n" ++
            "{{ steps.objective.output.data.content }}\n" ++
            "\n" ++
            "Private intake\n" ++
            "{{ steps.authority.output.data.request }}")
      },
      .shell "git-commit-plan" {
        json := true,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "git-commit-plan")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
      },
      .shell "git-push-plan" {
        json := true,
        timeout := some 3600,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "git-push-plan")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
      },
      .shell "proposal" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}"),
          ("DOCUMENT", "plan.md"),
          ("RESEARCH", "{{ steps.observations.output.data.path }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" design proposal \"$RUN\" \"$DOCUMENT\" \"$RESEARCH\""
      },
      .branch "change-procedure" (condition! "{{ steps.plan.output.choice == 'change' }}") [
        .shell "guard-commission-implement" {
          json := true,
          timeout := some 120,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "guard-commission-implement")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage guard-commission"
        },
        .gate "implement" {
          verdict := "implement_result",
          first := "delivered",
          alternatives := ["replan"],
          guarded := true,
          conduct := { outcomes := [.claim "delivered", .setback "replan"] },
          brief := .text ("Change {{ steps.proposal.output.data.name }} at {{ steps.proposal.output.data.decision }}. The decision at planning is shown below.\n" ++
              "\n" ++
              "{{ steps.proposal.output.data.before }}\n" ++
              "\n" ++
              "Supply the lesson in the prompt at the moment of choice. Enforce observable conditions with a native guard. A delivery to author A cannot discharge a failed check for author B. Bind the affected assignment and inspect every exit, retry, wait and failed remedy. Keep the original acceptance and worker authority. Use the planner for decomposition and the shared owner for a common prerequisite. For separate implementation work use its owning workflow.\n" ++
              "\n" ++
              "Author every shared workflow in spec-kit/workflows/formal/Definitions/*.lean. Run just generate-workflows, include the generated YAML and manifest with the source, then run just check-workflow-proofs.\n" ++
              "\n" ++
              "Check the caller and recorded case using the native engine. Stop when the permitted action is clear. More replay cannot tell whether recovery got faster. Deliver the definition and entry point. Choose replan if the premise or target changed.\n" ++
              "\n" ++
              "{{ steps.proposal.output.data.content }}\n" ++
              "\n" ++
              "{{ steps.authority.output.data.validation }}")
        }
      ] [],
      .branch "ready-for-use" (condition! "{{ steps.plan.output.choice == 'reuse' or steps.implement.output.choice == 'delivered' }}") [
        .gate "bind" {
          verdict := "bind_result",
          first := "bound",
          guarded := true,
          conduct := { outcomes := [.shown "bound" "installed"] },
          brief := .text ("Locate the actual caller of {{ steps.proposal.output.data.name }} at {{ steps.proposal.output.data.decision }}. Record its installed revision, the version in any frozen runs and the case checked. Preserve in-flight assignments. Name the next ordinary opportunity to observe a regression.\n" ++
              "\n" ++
              "{{ steps.proposal.output.data.content }}")
        },
        .shell "installed" {
          json := true,
          env := [
            ("RUN", "{{ context.run_id }}"),
            ("NAME", "{{ steps.proposal.output.data.name }}"),
            ("DECISION", "{{ steps.proposal.output.data.decision }}"),
            ("DIGEST", "{{ steps.proposal.output.data.digest }}"),
            ("ROUTE", "{{ steps.plan.output.choice }}"),
            ("REFUSED_BY", "{{ steps.proposal.output.data.refused_by }}"),
            ("NOT_DONE", "{{ steps.proposal.output.data.not_done }}")
          ],
          run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" design installed \"$NAME\" \"$DECISION\" \"$DIGEST\" \"$ROUTE\" \"$REFUSED_BY\" \"$NOT_DONE\""
        },
        .gate "evaluate" {
          verdict := "evaluate_result",
          first := "complete",
          alternatives := ["revise"],
          guarded := true,
          conduct := {
            judges := some { of := ["implement"] },
            outcomes := [.approved "complete", .setback "revise"],
            uses := ["request.md", "commit-message.txt"] },
          brief := .text ("Inspect the installed decision for {{ steps.proposal.output.data.findings }}. What will the next agent actually see or be required to do?\n" ++
              "\n" ++
              "The plan expects this shortcut: {{ steps.proposal.output.data.shortcut }} Refused by: {{ steps.proposal.output.data.refused_by }}. Not done: {{ steps.proposal.output.data.not_done }}. Standard mechanism: {{ steps.proposal.output.data.standard }} Choose revise when the step still accepts the shortcut, when none stands where the plan could supply a check or a result, or when the design makes up what a known mechanism already does.\n" ++
              "\n" ++
              "{{ steps.installed.output.data.after }}\n" ++
              "\n" ++
              "Compare the delivered change or justified reuse with the plan, recorded case and latest request.md. Check the consequences of corrections at the affected caller. Record the result in {{ steps.observations.output.data.path }} with its evidence, risks and next comparison; stage it and write commit-message.txt in this run's directory, and the workflow commits and pushes it. Choose revise for a concrete omission. Choose complete when the agreed delivery and required checks are satisfied. A delivered design can close while a broken build still needs recovery at its own owner.\n" ++
              "\n" ++
              "Report the requested result and material limits only. Use delivery records for design status. Future comparisons belong to ordinary management. A regression can warrant a new intervention without reopening the historical delivery.\n" ++
              "\n" ++
              "{{ steps.proposal.output.data.content }}\n" ++
              "\n" ++
              "{{ steps.objective.output.data.content }}")
        },
        .shell "git-commit-evaluate" {
          json := true,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-commit-evaluate")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
        },
        .shell "git-push-evaluate" {
          json := true,
          timeout := some 3600,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-push-evaluate")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
        },
        .shell "comparison" {
          json := true,
          env := [
            ("RUN", "{{ context.run_id }}"),
            ("DOCUMENT", "research.md")
          ],
          run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" design document \"$RUN\" \"$DOCUMENT\""
        }
      ] []
    ],
    .branch "incomplete-delivery" (condition! "{{ (steps.plan.output.choice == 'change' and steps.implement.output.choice == 'replan') or steps.evaluate.output.choice == 'revise' }}") [
      .halt "incomplete-delivery-failure"
        "Three passes ended without a design that its own evaluation accepted. The run is not complete; a successor run takes the work up from research.md and plan.md"
        false true
    ] []
  ]
}

end OpenMath.Definitions.WorkflowDesign
