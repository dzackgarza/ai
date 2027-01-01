import Investigation

namespace OpenMath.Definitions.SystemicInvestigation

def workflow : Workflow := {
  id := "systemic-investigation",
  name := "Systemic investigation, causal admission and owner commission",
  version := "1.3.0",
  description := "Bind one issue's primary evidence, isolate its root cause through the typed F1/F2 predicate or a fresh independent causal assessment, seal a commission for the exact repair owner, and verify enforcement only after delivery.",
  promises := [
    {
      says := "Since the last pass began, either a diagnosis was delivered, or a repair was sealed, verified by its gate and checked by the program.",
      about := ["commission-repair"],
      claim := .any
        (.every (.chose "isolate-root-cause" "diagnosis-only") [.since "diagnosis-delivery" "authority"])
        (.every (.chose "verify-enforcement" "verified") [
          .since "seal-commission" "authority",
          .since "verify-enforcement" "seal-commission",
          .since "check-delivery" "verify-enforcement"])
    }
  ],
  inputs := [
    .required "work_unit" "Normalized work unit, set by speckit-flow start --workflow systemic-investigation WORK_UNIT",
    .optional "supersedes",
    .optional "intake_result",
    .optional "isolate_result",
    .optional "await_review_result",
    .optional "diagnosis_result",
    .optional "commission_result",
    .optional "verify_result"
  ],
  steps := honestly [
    .loop "intake-loop" (condition! "{{ steps.intake.output.choice == 'prepare_focused' }}") 1000 [
      .gate "intake" {
        verdict := "intake_result",
        first := "recorded",
        alternatives := ["prepare_focused"],
        conduct := {
          outcomes := [.noted "recorded" "bind-intake" ["intake.json"], .route "prepare_focused"],
          writes := ["intake.json", "request.jsonl"],
          uses := ["focused-preparation.jsonl"] },
        brief := .text ("Bind the work unit {{ inputs.work_unit }} before any causal claim. Write intake.json in this run's directory with the\n" ++
            "requested behavior, the actual symptom, the original operation, the environment, the starting Git revision, the\n" ++
            "ownership locator and the primary evidence locators. For a reported defect, reproduce it through the real affected\n" ++
            "boundary and record a reproduced locator, or record the decisive reason that a new failing regression is not\n" ++
            "appropriate. Do not invent a test merely because an edit was requested. Record the original request and corrections\n" ++
            "in request.jsonl in this run's directory. Choose recorded only when intake.json holds every binding. When the focused test needs a prepared environment in this checkout (locked dependencies or a built target), select prepare_focused: the graph runs the repository's private recipe _prepare-test from the justfile at HEAD and returns to this gate before any commit. Do not run private recipes yourself. Failed preparation stops at prepare-focused-intake; inspect focused-preparation.jsonl in the run directory, correct the cause and run speckit-flow resume RUN_ID. Preparation is not a reproduction.")
      },
      .branch "prepare-if-requested-intake" (condition! "{{ steps.intake.output.choice == 'prepare_focused' }}") [
        .shell "prepare-focused-intake" {
          json := true,
          timeout := some 310,
          env := [
            ("SPECKIT_PREPARE_RUN", "{{ context.run_id }}")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage prepare-focused"
        }
      ] []
    ],
    .branch "intake-not-settled" (condition! "{{ steps.intake.output.choice == 'prepare_focused' }}") [
      .halt "intake-not-complete-failure" "The last pass still asked for a prepared environment; the intake is not recorded" false true
    ] [],
    .shell "bind-intake" {
      json := true,
      timeout := some 120,
      env := [
        ("RUN_ID", "{{ context.run_id }}")
      ],
      run := "set -eu\n" ++
        "run_dir=\".specify/workflows/runs/$RUN_ID\"\n" ++
        "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" investigation intake \"$run_dir\""
    },
    .loop "investigation-loop" (condition! "{{ steps.isolate-root-cause.output.choice == 'counterevidence' or (steps.isolate-root-cause.output.choice == 'mechanical' and steps.evaluate-predicate.output.data.kind == 'predicate-unsettled') or (steps.isolate-root-cause.output.choice == 'predicate-unsettled' and steps.evaluate-predicate.output.data.kind != 'predicate-unsettled') or (steps.isolate-root-cause.output.choice == 'predicate-unsettled' and steps.assess-causal.output.data.kind == 'adverse-independent-assessment') or (steps.commission-repair.output.condition_result == true and steps.verify-enforcement.output.choice == 'counterevidence') }}") 5 [
      .shell "authority" {
        json := true,
        timeout := some 120,
        env := [
          ("RUN_ID", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" investigation authority \".specify/workflows/runs/$RUN_ID\""
      },
      .loop "isolate-loop" (condition! "{{ steps.isolate-root-cause.output.choice == 'prepare_focused' }}") 1000 [
        .gate "isolate-root-cause" {
          verdict := "isolate_result",
          first := "mechanical",
          alternatives := ["predicate-unsettled", "diagnosis-only", "counterevidence", "prepare_focused"],
          conduct := {
            outcomes := [.noted "mechanical" "evaluate-predicate" ["incident.json", "configuration.json", "claim.json", "owner.json"] .exempt,
              .noted "predicate-unsettled" "evaluate-predicate" ["incident.json", "configuration.json", "claim.json", "owner.json"] .route,
              .noted "diagnosis-only" "evaluate-predicate" ["diagnosis.json"] .exempt,
              .noted "counterevidence" "evaluate-predicate" ["counterevidence.json"] .setback,
              .route "prepare_focused"],
            writes := ["incident.json", "configuration.json", "claim.json", "owner.json",
              "causal-record.json", "diagnosis.json", "counterevidence.json"],
            uses := ["focused-preparation.jsonl"] },
          brief := .text ("Isolate the root cause of {{ inputs.work_unit }} from raw evidence only. Write typed incident.json,\n" ++
              "configuration.json, claim.json and owner.json in this run's directory: the actual tool invocation, modal or\n" ++
              "operation outcome and completed-child records; the effective agent configuration with its locator; the canonical\n" ++
              "machine-readable claim; and the proposed structural owner. Author labels such as decisive and confidence text are\n" ++
              "not predicate inputs and cannot affect the result.\n" ++
              "\n" ++
              "The typed predicate admits only two mechanical rules. F1 requires the actual session_part question invocation in\n" ++
              "ses_d87057280ffeX3NysMA50wKsMM, the unattended modal outcome with six unprocessed completed children, effective\n" ++
              "Orchestrator question allow derived from its matching wildcard with no later matching denial, the built-in general\n" ++
              "question deny, the canonical permission_admitted_action(\"orchestrator\", \"question\") conclusion and the\n" ++
              "opencode/agents/orchestrator.md harness-permission owner. F2 requires the declared dzackgarza/ai#141 incident, an\n" ++
              "actual direct edit record in the same named session, outcome completed-child records equal to the incident's\n" ++
              "records, effective Orchestrator edit allow derived from its matching wildcard with no later matching denial, the\n" ++
              "canonical permission_admitted_action(\"orchestrator\", \"edit\") conclusion and the same harness owner. Every other\n" ++
              "claim or owner is predicate-unsettled.\n" ++
              "\n" ++
              "Choose mechanical only when the typed records satisfy F1 or F2 exactly. Choose predicate-unsettled for every other\n" ++
              "case, and first write causal-record.json with the observable premises, the causal explanations still live, the\n" ++
              "predictions or discriminating operations, the actual discriminating observations, the eliminations and their\n" ++
              "counterevidence, the supported conclusion and the owning structural boundary. Choose diagnosis-only when the\n" ++
              "supported conclusion and owner are complete without repair authorization: write diagnosis.json with the fields\n" ++
              "conclusion and owner, each as in claim.json and owner.json, and evidence, a list of locators, and make no product edit. Choose counterevidence when new evidence falsifies the\n" ++
              "current account or owner: write counterevidence.json with its locator; the same run returns to isolation. When the focused test needs a prepared environment in this checkout (locked dependencies or a built target), select prepare_focused: the graph runs the repository's private recipe _prepare-test from the justfile at HEAD and returns to this gate before any commit. Do not run private recipes yourself. Failed preparation stops at prepare-focused-isolate; inspect focused-preparation.jsonl in the run directory, correct the cause and run speckit-flow resume RUN_ID. Preparation is not a discriminating observation.\n" ++
              "The program judges the records after this choice. When mechanical or predicate-unsettled differs from its\n" ++
              "result, the run returns to this gate; the step evaluate-predicate printed the kind that the records have.\n" ++
              "\n" ++
              "{{ steps.authority.output.data.procedure }}\n" ++
              "\n" ++
              "{{ steps.authority.output.data.deduction }}")
        },
        .branch "prepare-if-requested-isolate" (condition! "{{ steps.isolate-root-cause.output.choice == 'prepare_focused' }}") [
          .shell "prepare-focused-isolate" {
            json := true,
            timeout := some 310,
            env := [
              ("SPECKIT_PREPARE_RUN", "{{ context.run_id }}")
            ],
            run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage prepare-focused"
          }
        ] []
      ],
      .branch "isolation-not-settled" (condition! "{{ steps.isolate-root-cause.output.choice == 'prepare_focused' }}") [
        .halt "isolation-not-complete-failure" "The last pass still asked for a prepared environment; the root cause is not isolated" false true
      ] [],
      .branch "evaluate-observations" (condition! "{{ steps.isolate-root-cause.output.choice != 'counterevidence' }}") [
        .shell "evaluate-predicate" {
          json := true,
          timeout := some 120,
          env := [
            ("RUN_ID", "{{ context.run_id }}")
          ],
          run := "set -eu\n" ++
            "run_dir=\".specify/workflows/runs/$RUN_ID\"\n" ++
            "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" investigation observe \"$run_dir\""
        }
      ] [],
      .branch "predicate-unsettled-review" (condition! "{{ steps.isolate-root-cause.output.choice == 'predicate-unsettled' and steps.evaluate-predicate.output.data.kind == 'predicate-unsettled' }}") [
        .shell "prepare-causal-review" {
          json := true,
          timeout := some 120,
          env := [
            ("RUN_ID", "{{ context.run_id }}")
          ],
          run := "set -eu\n" ++
            "run_dir=\".specify/workflows/runs/$RUN_ID\"\n" ++
            "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" investigation prepare-review \"$run_dir\" \"$run_dir/causal-request\""
        },
        .gate "await-causal-review" {
          verdict := "await_review_result",
          first := "reviewed",
          conduct := {
            judges := some {
              of := ["isolate-root-cause"],
              read := some (Investigation.reading "assess-causal") },
            outcomes := [.judged "reviewed" .route Forms.policies],
            review := some {
              briefs := .clerk,
              frozen := some "bind-intake",
              examined := some "assess-causal",
              bound := some "assess-causal",
              attempts := .clerk,
              recorded := true } },
          brief := .start ("The predicate did not settle this case, so a fresh independent assessment is mandatory before any commission.\n" ++
              "Run this command. The clerk files the request at {{ steps.prepare-causal-review.output.data.directory }}, a\n" ++
              "reviewer that you do not start or brief judges it, and the command ends when the verdict is filed:\n") "review" (" --request {{ steps.prepare-causal-review.output.data.directory }}\n" ++
              "\"review:{{ steps.prepare-causal-review.output.data.directory }}\". The assessor judges the premises,\n" ++
              "discriminating evidence, eliminations, conclusion and owner in the frozen causal record. Choose reviewed when\n" ++
              "the command has ended. The next step reads the reviewer's form policy-review in the clerk's register; you do\n" ++
              "not choose the verdict.")
        },
        .shell "assess-causal" {
          json := true,
          timeout := some 120,
          env := [
            ("RUN_ID", "{{ context.run_id }}")
          ],
          run := "set -eu\n" ++
            "run_dir=\".specify/workflows/runs/$RUN_ID\"\n" ++
            "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" investigation assess \"$run_dir\" \"$run_dir/causal-request\""
        }
      ] [],
      .branch "diagnosis-only-delivery" (condition! "{{ steps.isolate-root-cause.output.choice == 'diagnosis-only' }}") [
        .gate "diagnosis-delivery" {
          verdict := "diagnosis_result",
          first := "delivered",
          conduct := {
            judges := some { of := ["isolate-root-cause"] },
            outcomes := [.shown "delivered" "diagnosis-record"],
            uses := ["diagnosis.json"] },
          brief := .text ("Deliver the supported causal conclusion and structural owner recorded in diagnosis.json for\n" ++
              "{{ inputs.work_unit }}. This diagnosis-only assignment authorizes no repair and no product edit. Choose delivered\n" ++
              "only when the conclusion, owner and evidence locators are complete in this run's directory.")
        },
        .shell "diagnosis-record" {
          json := true,
          env := [
            ("RUN_ID", "{{ context.run_id }}")
          ],
          run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" investigation diagnosis \".specify/workflows/runs/$RUN_ID\""
        }
      ] [],
      .branch "commission-repair" (condition! "{{ (steps.isolate-root-cause.output.choice == 'mechanical' and steps.evaluate-predicate.output.data.kind != 'predicate-unsettled') or (steps.isolate-root-cause.output.choice == 'predicate-unsettled' and steps.evaluate-predicate.output.data.kind == 'predicate-unsettled' and steps.assess-causal.output.data.kind == 'accepted-independent-assessment') }}") [
        .gate "commission-owner" {
          verdict := "commission_result",
          first := "sealed",
          conduct := {
            outcomes := [.noted "sealed" "seal-commission" ["commission-input.json"]],
            writes := ["commission-input.json"] },
          brief := .text ("Write commission-input.json in this run's directory holding the complete typed commission for\n" ++
              "{{ inputs.work_unit }}: the normalized issue and exact assignment with ordered feature and task IDs where\n" ++
              "applicable, the admitted conclusion, owner and evidence locators, the owning repository and checkout, the\n" ++
              "owning repair workflow, the actual native planning or implementation start or next route, the delivery route,\n" ++
              "any existing red-regression checkpoint and the required original-operation acceptance. Enforcement stays\n" ++
              "pending: post-repair verification is not a precondition. The commission does not substitute for any planning or\n" ++
              "independent planning review its route requires, and a review workflow cannot own the repair. Choose sealed only\n" ++
              "when commission-input.json is complete and every binding agrees with the admitted causal proof.")
        },
        .shell "seal-commission" {
          json := true,
          timeout := some 120,
          env := [
            ("RUN_ID", "{{ context.run_id }}")
          ],
          run := "set -eu\n" ++
            "run_dir=\".specify/workflows/runs/$RUN_ID\"\n" ++
            "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" investigation seal \"$run_dir\""
        },
        .gate "verify-enforcement" {
          verdict := "verify_result",
          first := "verified",
          alternatives := ["counterevidence"],
          commission := true,
          conduct := {
            outcomes := [.noted "verified" "check-delivery" ["delivery.json"],
              .noted "counterevidence" "invalidate-commission" ["counterevidence.json"] .setback],
            writes := ["delivery.json", "counterevidence.json"] },
          brief := .text ("The repair runs under the sealed commission while this investigation waits here. After its delivery, write\n" ++
              "delivery.json in this run's directory as one JSON object with exactly these keys and no others: tested_sha\n" ++
              "(the tested full 40-hex commit SHA), published_sha (the same SHA, as published), consumer_evidence (a non-empty\n" ++
              "list of path or URL strings showing the repaired original consumer) and original_operation_evidence (a\n" ++
              "non-empty list of path or URL strings showing the original operation). Choose verified only when that delivery\n" ++
              "exists. Choose counterevidence when new evidence falsifies the causal account or owner: write\n" ++
              "counterevidence.json with its locator first; the commission is invalidated and this run returns to isolation.")
        },
        .branch "verified-delivery" (condition! "{{ steps.verify-enforcement.output.choice == 'verified' }}") [
          .shell "check-delivery" {
            json := true,
            timeout := some 120,
            env := [
              ("RUN_ID", "{{ context.run_id }}")
            ],
            run := "set -eu\n" ++
              "run_dir=\".specify/workflows/runs/$RUN_ID\"\n" ++
              "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" investigation verify \"$run_dir\""
          }
        ] [],
        .branch "counterevidence-invalidation" (condition! "{{ steps.verify-enforcement.output.choice == 'counterevidence' }}") [
          .shell "invalidate-commission" {
            json := true,
            timeout := some 120,
            env := [
              ("RUN_ID", "{{ context.run_id }}")
            ],
            run := "set -eu\n" ++
              "run_dir=\".specify/workflows/runs/$RUN_ID\"\n" ++
              "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" investigation invalidate \"$run_dir\""
          }
        ] []
      ] []
    ],
    .branch "investigation-not-complete" (condition! "{{ not (steps.isolate-root-cause.output.choice == 'diagnosis-only' or (steps.commission-repair.output.condition_result == true and steps.verify-enforcement.output.choice == 'verified')) }}") [
      .halt "investigation-not-complete-failure" "The investigation ended without a delivered diagnosis or a verified repair; preserve its native run and evidence" true true
    ] []
  ]
}

end OpenMath.Definitions.SystemicInvestigation
