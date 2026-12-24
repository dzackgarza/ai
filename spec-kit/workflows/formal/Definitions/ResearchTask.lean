import Author

namespace OpenMath.Definitions.ResearchTask

def workflow : Workflow := {
  id := "research-task",
  name := "Execute an assigned Spec Kit task round",
  version := "3.0.3",
  description := "A mathematical task settles its fixed proposition within an attempt budget, or ends unsettled with a checked reduction or a diagnosis; other domains execute their assigned task.",
  required := [
    ("mathematical-task-route", ["read-mathematical-task", "bind-lean-proof", "guard-commission-scout", "check-scout", "check-falsification", "solve-mathematical-task", "verify-proof-publication", "complete-mathematical-task", "verify-mathematical-completion"])
  ],
  research := true,
  inputs := [
    .required "work_unit",
    .optional "supersedes",
    .required "feature_directory",
    .choice "domain" ["mathematical-research", "lean-formalization", "mathematical-computation", "qual-corpus", "lattice-records", "research-contract", "research-infrastructure", "software"],
    .optional "block_reason",
    .optional "block_resolution",
    .required "task_ids",
    .required "plan_revision",
    .required "plan_authority",
    .optional "execute_task_result",
    .optional "await_result_review_result",
    .optional "deliver_task_result",
    .optional "await_delivery_review_result",
    .optional "complete_task_result",
    .optional "await_plan_result",
    .required "allocation",
    .optional "statement_run",
    .optional "solution_module",
    .optional "solve_mathematical_task_result",
    .optional "publish_mathematical_proof_result",
    .optional "complete_mathematical_task_result",
    .optional "deliver_mathematical_obligations_result",
    .optional "await_mathematical_delivery_review_result",
    .optional "attempt_budget",
    .optional "scout_result",
    .optional "falsify_result",
    .optional "diagnose_attempt_result",
    .optional "preserve_unsettled_research_result"
  ],
  steps := [
    .branch "mathematical-task-route" (condition! "{{ inputs.domain == 'mathematical-research' or inputs.domain == 'lean-formalization' or inputs.domain == 'mathematical-computation' or inputs.domain == 'qual-corpus' or inputs.domain == 'lattice-records' or inputs.domain == 'research-contract' }}") [
      .shell "capture-mathematical-task" {
        json := true,
        timeout := some 120,
        env := [
          ("REVIEW_RUN_ID", "{{ context.run_id }}"),
          ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
          ("REVIEW_ROLE", "task"),
          ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
          ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
          ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
          ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
          ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
          ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
          ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
          ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
        ],
        run := "set -eu\n" ++
          "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review capture \"$REVIEW_RUN_ID\""
      },
      .shell "read-mathematical-task" {
        json := true,
        timeout := some 120,
        env := [
          ("REVIEW_RUN_ID", "{{ context.run_id }}"),
          ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
          ("REVIEW_ROLE", "task"),
          ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
          ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
          ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
          ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
          ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
          ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
          ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
          ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
        ],
        run := "set -eu\n" ++
          "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review check-plan"
      },
      .shell "bind-lean-proof" {
        requiresRun := ["research-plan"],
        json := true,
        timeout := some 120,
        env := [
          ("NATIVE_RUN_ID", "{{ context.run_id }}")
        ],
        run := "set -eu\n" ++
          "\"$HOME/ai/scripts/speckit-flow\" proof-inputs \"$NATIVE_RUN_ID\""
      },
      .shell "guard-commission-scout" {
        json := true,
        timeout := some 120,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "guard-commission-scout")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage guard-commission"
      },
      .gate "scout" {
        verdict := "scout_result",
        first := "scouted",
        guarded := true,
        conduct := {
          outcomes := [.noted "scouted" "check-scout" ["scout.md"]],
          writes := ["scout.md"] },
        brief := .text ("Before any proof text, search for what exists. Read the statement run's source and definitions. Search the project and its libraries for declarations that state or imply parts of {{ steps.bind-lean-proof.output.data.proposition }} (the project's declaration search and the Lean skill's retrieval tools). Write .specify/workflows/runs/{{ context.run_id }}/scout.md: each reusable declaration with its full name and signature; each candidate route from the source to P, as an ordered list of statements; and for each route the statements that no declaration supplies. Apply the method of the section Proof discovery in opencode/skills/mathematics/research/research.md yourself, also when the statement run already found the definitions. Read the Literature Links procedure in $HOME/ai/spec-kit/workflows/README.md#literature-links. Search the prior source-to-formalization annotations in the mathematical owner, PaperLib and relevant companions by work identifier and exact source locator, and reverse-search promising declarations. Read actual statements and proof routes; record checked usable relationships, with their origins and revisions, in scout.md. Put new reusable correspondences found during scouting in the run-local literature-links.jsonl when they are not already maintained at their owner. scout.md records the sources that you read and the routes that they give.")
      },
      .shell "check-scout" {
        timeout := some 120,
        env := [
          ("NATIVE_RUN_ID", "{{ context.run_id }}")
        ],
        run := "set -eu\n" ++
          "\n" ++
          "test -s \"$PWD/.specify/workflows/runs/$NATIVE_RUN_ID/scout.md\"\n" ++
          "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" research links \"$PWD/.specify/workflows/runs/$NATIVE_RUN_ID\""
      },
      .gate "falsify" {
        verdict := "falsify_result",
        first := "no_counterexample",
        alternatives := ["counterexample"],
        guarded := true,
        conduct := {
          outcomes := [.noted "no_counterexample" "check-falsification" ["falsification.md"],
            .noted "counterexample" "check-falsification" ["falsification.md"] .setback],
          writes := ["falsification.md"],
          uses := ["scout.md"] },
        brief := .text ("Try to refute {{ steps.bind-lean-proof.output.data.proposition }} before you try to prove it: test the smallest cases, the degenerate objects and each hypothesis that a route in scout.md does not use. When scout.md records a compiled term of type P, run no test and write the name of that term. Otherwise write what you tested and what it gave in .specify/workflows/runs/{{ context.run_id }}/falsification.md. counterexample: you hold a concrete object that contradicts P; the first attempt is refuted. no_counterexample: none was found.")
      },
      .shell "check-falsification" {
        timeout := some 120,
        env := [
          ("NATIVE_RUN_ID", "{{ context.run_id }}")
        ],
        run := "set -eu\n" ++
          "\n" ++
          "test -s \"$PWD/.specify/workflows/runs/$NATIVE_RUN_ID/falsification.md\""
      },
      .loop "proof-attempts" (condition! "{{ not ((steps.solve-mathematical-task.output.choice == 'proved' or steps.solve-mathematical-task.output.choice == 'refuted') and steps.check-lean-result.output.data.accepted == true) and not (steps.solve-mathematical-task.output.choice == 'decompose' and steps.check-reduction.output.data.checked == true) and not (steps.solve-mathematical-task.output.choice == 'fail') and steps.count-attempt.output.data.remaining > 0 }}") 20 [
        .gate "solve-mathematical-task" {
          verdict := "solve_mathematical_task_result",
          first := "proved",
          alternatives := ["refuted", "decompose", "fail"],
          guarded := true,
          recovery := true,
          conduct := {
            outcomes := [.shown "proved" "check-lean-result", .shown "refuted" "check-lean-result",
              .shown "decompose" "check-reduction", .setback "fail"],
            writes := ["decomposition.json"],
            uses := ["scout.md"] },
          brief := .text ("Settle the fixed proposition {{ steps.bind-lean-proof.output.data.proposition }} in {{ steps.bind-lean-proof.output.data.project }}. P and its definitions do not change in this run. Work in module {{ steps.bind-lean-proof.output.data.solution_module }} with the Lean tools of the project; build that module locally and use its diagnostics until it compiles. One attempt is one submitted candidate, not one edit. An unfinished proof or a failed elaboration inside your assignment is work at this gate. Continue from the diagnostic using the checked library results and the source argument. Reserve a block for an unavailable external input. Commit the module and its owned dependencies, then choose. proved: theorem result has type {{ steps.bind-lean-proof.output.data.proposition }}. refuted: theorem result has type Not {{ steps.bind-lean-proof.output.data.proposition }}. decompose: the route needs statements that are not proved; write them as Prop declarations, prove a theorem of type C1 → … → Cn → {{ steps.bind-lean-proof.output.data.proposition }} from them, and record it in .specify/workflows/runs/{{ context.run_id }}/decomposition.json with the keys reduction (the theorem's full name) and children (an array; each child has proposition and basis formal, or basis citation with source, locator and quote, or basis certificate with command and sha256). fail: no route in scout.md can settle P; the run ends unsettled. The next steps count the attempt and check the candidate with Lean; a candidate that proves a different or weaker proposition is rejected.")
        },
        .shell "count-attempt" {
          json := true,
          timeout := some 120,
          env := [
            ("NATIVE_RUN_ID", "{{ context.run_id }}")
          ],
          run := "set -eu\n" ++
            "\n" ++
            "\"$HOME/ai/scripts/speckit-flow\" attempt \"$NATIVE_RUN_ID\""
        },
        .branch "check-submitted-proof" (condition! "{{ steps.solve-mathematical-task.output.choice == 'proved' or steps.solve-mathematical-task.output.choice == 'refuted' }}") [
          .shell "check-mathematical-task-authority" {
            json := true,
            timeout := some 120,
            env := [
              ("REVIEW_RUN_ID", "{{ context.run_id }}"),
              ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
              ("REVIEW_ROLE", "task"),
              ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
              ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
              ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
              ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
              ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
              ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
              ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
              ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
            ],
            run := "set -eu\n" ++
              "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review check-plan"
          },
          .shell "prepare-lean-comparator" {
            json := true,
            timeout := some 120,
            env := [
              ("NATIVE_RUN_ID", "{{ context.run_id }}")
            ],
            run := "set -eu\n" ++
              "\"$HOME/ai/scripts/speckit-flow\" proof-config \"$NATIVE_RUN_ID\""
          },
          .shell "check-lean-result" {
            json := true,
            timeout := some 600,
            env := [
              ("NATIVE_RUN_ID", "{{ context.run_id }}")
            ],
            run := "set -eu\n" ++
              "\"$HOME/ai/scripts/speckit-flow\" check-proof \"$NATIVE_RUN_ID\" --attempt --report \"$PWD/.specify/workflows/runs/$NATIVE_RUN_ID/native-proof-check.json\""
          }
        ] [],
        .branch "check-submitted-reduction" (condition! "{{ steps.solve-mathematical-task.output.choice == 'decompose' }}") [
          .shell "check-reduction" {
            json := true,
            timeout := some 600,
            env := [
              ("NATIVE_RUN_ID", "{{ context.run_id }}")
            ],
            run := "set -eu\n" ++
              "\n" ++
              "\"$HOME/ai/scripts/speckit-flow\" check-reduction \"$NATIVE_RUN_ID\""
          }
        ] [],
        .branch "rejected-attempt" (condition! "{{ not ((steps.solve-mathematical-task.output.choice == 'proved' or steps.solve-mathematical-task.output.choice == 'refuted') and steps.check-lean-result.output.data.accepted == true) and not (steps.solve-mathematical-task.output.choice == 'decompose' and steps.check-reduction.output.data.checked == true) and not (steps.solve-mathematical-task.output.choice == 'fail') and steps.count-attempt.output.data.remaining > 0 }}") [
          .gate "diagnose-attempt" {
            verdict := "diagnose_attempt_result",
            first := "missing_lemma",
            alternatives := ["wrong_route", "new_obstruction", "tooling_defect"],
            guarded := true,
            conduct := {
              outcomes := [.noted "missing_lemma" "check-diagnosis" ["attempts.md"] .setback,
                .noted "wrong_route" "check-diagnosis" ["attempts.md"] .setback,
                .noted "new_obstruction" "check-diagnosis" ["attempts.md"] .setback,
                .noted "tooling_defect" "check-diagnosis" ["attempts.md"] .setback],
              writes := ["attempts.md"],
              uses := ["scout.md"] },
            brief := .text ("Lean rejected the candidate. Read the check log in .specify/workflows/runs/{{ context.run_id }} (native-proof-check.log or reduction-check.log). Append to .specify/workflows/runs/{{ context.run_id }}/attempts.md: the attempt number, the first error copied from the log, and one cause. missing_lemma: the route is sound and one named statement is not proved; the next attempt is decompose with that statement as a child, or a proof of that statement. wrong_route: this argument cannot give P; name in attempts.md the different route that the next attempt takes. new_obstruction: return to scouting for this obstruction. Write the mathematical reason of the failure in attempts.md, search the literature and the formalizations for that obstruction by the method of the section Proof discovery in opencode/skills/mathematics/research/research.md, and add each new route to scout.md. Repeat the Literature Links search for the new mathematical obstruction; retain and validate newly established correspondences in the same run-local literature-links.jsonl. The next approach comes from that search and is not limited to the routes that scout.md listed before. The return does not use an attempt. tooling_defect: Lean, lake or the environment failed before it checked the mathematics; record the command and its output, and use speckit-flow block when the defect is outside this repository.")
          },
          .shell "check-diagnosis" {
            timeout := some 120,
            env := [
              ("NATIVE_RUN_ID", "{{ context.run_id }}")
            ],
            run := "set -eu\n" ++
              "\n" ++
              "test -s \"$PWD/.specify/workflows/runs/$NATIVE_RUN_ID/attempts.md\""
          }
        ] []
      ],
      .branch "proof-outcome" (condition! "{{ ((steps.solve-mathematical-task.output.choice == 'proved' or steps.solve-mathematical-task.output.choice == 'refuted') and steps.check-lean-result.output.data.accepted == true) }}") [
        .gate "publish-mathematical-proof" {
          verdict := "publish_mathematical_proof_result",
          first := "submitted",
          guarded := true,
          conduct := { outcomes := [.shown "submitted" "verify-proof-publication"] },
          brief := .text ("The native Lean Comparator has accepted the submitted proof or disproof of the producer's P. Publish that actual Lean source and its owned dependencies at lean-categories on origin/main through the authorized repository contribution path. Preserve P and the exact task assignment. Apply Research preservation in AGENTS.global.md and the runbook Durable context and attributable work. Integrate and publish the substantive mathematical findings from the issue history and proof discovery at their existing source owners. When the originating research owner differs from the Lean owner, preserve the mathematical exposition and exact formal references there. Complete this work before the applicable delivery review, not after it. Apply the Literature Links publication procedure to the accepted proof or refutation and new reusable correspondences from scouting. Publish only checked mathematical relationships, referencing the actual committed declarations; a proof of Not P is a refutation, not a formal proof of the informal P. Do not publish only an acceptance report. The next shell recompiles the committed solution source privately and runs native Comparator again against the same reviewed statement export; publication is verified from actual Git source and remote main reachability.")
        },
        .shell "check-published-lean-result" {
          json := true,
          timeout := some 600,
          env := [
            ("NATIVE_RUN_ID", "{{ context.run_id }}")
          ],
          run := "set -eu\n" ++
            "\"$HOME/ai/scripts/speckit-flow\" check-proof \"$NATIVE_RUN_ID\" --report \"$PWD/.specify/workflows/runs/$NATIVE_RUN_ID/published-proof-check.json\""
        },
        .shell "verify-proof-publication" {
          json := true,
          timeout := some 600,
          env := [
            ("NATIVE_RUN_ID", "{{ context.run_id }}")
          ],
          run := "set -eu\n" ++
            "\"$HOME/ai/scripts/speckit-flow\" proof-publication \"$NATIVE_RUN_ID\""
        },
        .branch "required-mathematical-delivery" (condition! "{{ steps.bind-lean-proof.output.data.publication.kind == 'independent' }}") [
          .loop "mathematical-delivery-loop" (condition! "{{ steps.review-mathematical-delivery.output.data.verdict != 'accepted' }}") 5 [
            .gate "deliver-mathematical-obligations" {
              verdict := "deliver_mathematical_obligations_result",
              first := "submitted",
              guarded := true,
              conduct := {
                outcomes := [.noted "submitted" "prepare-mathematical-delivery-review" ["commits.txt"]],
                writes := ["work.md", "commits.txt"] },
              brief := .text ("Complete the original assignment's remaining reader-facing, editorial, computational, record or external-consumer obligations for {{ inputs.feature_directory }}/{{ inputs.task_ids }}. Use the prescribed writing workflow for reader-facing work and perform the actual authorized publication or consumer action. Preserve the producer's P and the natively accepted proof or disproof. Apply Research preservation in AGENTS.global.md to the actual source contribution before submitting it for delivery review. Review the published mathematics, not just the private record. Record actual delivery evidence in this run's work.md and attributable feature-owner artifact commit SHAs in its existing commits.txt. That file may be empty when all source is at the separately verified Lean owner. Submit the actual delivered result for the existing independent delivery review; repair findings here without returning to statement planning.")
            },
            .shell "prepare-mathematical-delivery-review" {
              json := true,
              timeout := some 120,
              env := [
                ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                ("REVIEW_ROLE", "task"),
                ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
                ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
                ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
                ("REVIEW_ORIGINAL_SHA", "{{ steps.capture-mathematical-task.output.data.original_sha256 }}"),
                ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-mathematical-task.output.data.workflow_revision }}")
              ],
              run := "set -eu\n" ++
                "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review prepare \"$REVIEW_RUN_ID\" delivery"
            },
            .gate "await-mathematical-delivery-review" {
              verdict := "await_mathematical_delivery_review_result",
              first := "received",
              guarded := true,
              conduct := {
                outcomes := [.returned "received" "review-mathematical-delivery"],
                uses := ["policies.json", "reconstruction.md", "findings.json", "verdict.json",
                  "receipt.json"],
                review := some {
                  standard := .reviewer,
                  briefs := .clerk,
                  frozen := some "freeze-request",
                  examined := some "review/check-reconstruction",
                  bound := some "review-mathematical-delivery",
                  recorded := true } },
              brief := .start ("The candidate is frozen at {{ steps.prepare-mathematical-delivery-review.output.data.directory }}. A fresh independent reviewer dispatched under Reviewer invocation in the runbook runs the review in this checkout. Give it this command and nothing else: ") "review" (" --request {{ steps.prepare-mathematical-delivery-review.output.data.directory }} review:{{ steps.prepare-mathematical-delivery-review.output.data.directory }} . Do not state the task, your reasoning or your conclusions to it. Its run writes policies.json, reconstruction.md, findings.json, verdict.json and receipt.json into that directory. Advance received when receipt.json exists. The next step reads the verdict; you do not choose it.")
            },
            .shell "review-mathematical-delivery" {
              json := true,
              timeout := some 120,
              env := [
                ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                ("REVIEW_ROLE", "task"),
                ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
                ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
                ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
                ("REVIEW_ORIGINAL_SHA", "{{ steps.capture-mathematical-task.output.data.original_sha256 }}"),
                ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-mathematical-task.output.data.workflow_revision }}"),
                ("REVIEW_DIRECTORY", "{{ steps.prepare-mathematical-delivery-review.output.data.directory }}"),
                ("REVIEW_REQUEST_SHA", "{{ steps.prepare-mathematical-delivery-review.output.data.request_sha256 }}"),
                ("REVIEW_PHASE", "delivery")
              ],
              run := "set -eu\n" ++
                "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review consume \"$REVIEW_DIRECTORY\""
            }
          ],
          .branch "require-mathematical-delivery" (condition! "{{ steps.review-mathematical-delivery.output.data.verdict != 'accepted' }}") [
            .halt "mathematical-delivery-not-complete" "Required mathematical delivery is not complete" true false
          ] []
        ] [],
        .gate "complete-mathematical-task" {
          verdict := "complete_mathematical_task_result",
          first := "submitted",
          guarded := true,
          conduct := {
            outcomes := [.noted "submitted" "verify-mathematical-completion" ["commits.txt", "completion.txt"]],
            writes := ["commits.txt", "completion.txt"] },
          brief := .text ("The actual statement and native proof or disproof are published and the required delivery is complete. Verify that Research preservation in AGENTS.global.md and the runbook Durable context and attributable work has been satisfied in the published source. Do not mark a task complete while substantive mathematical findings remain solely in issue or run records. Mark exactly the ordered assigned checkboxes {{ inputs.task_ids }} in {{ inputs.feature_directory }}/tasks.md. Preserve all other tasks and governing requirement text. Record attributable feature-owner artifact commits in this run's existing commits.txt, empty when all source is at the separately verified Lean owner. Use the existing checklist-only completion commit and record its exact SHA in this run's completion.txt, then publish that commit to the feature owner's required branch. The following native steps verify the checked Lean source's publication, required delivery receipt, exact checklist transition and actual remote completion.")
        },
        .shell "verify-completion-proof" {
          json := true,
          timeout := some 600,
          env := [
            ("NATIVE_RUN_ID", "{{ context.run_id }}")
          ],
          run := "set -eu\n" ++
            "\"$HOME/ai/scripts/speckit-flow\" proof-publication \"$NATIVE_RUN_ID\""
        },
        .shell "verify-mathematical-completion" {
          json := true,
          timeout := some 600,
          env := [
            ("REVIEW_RUN_ID", "{{ context.run_id }}"),
            ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
            ("REVIEW_ROLE", "task"),
            ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
            ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
            ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
            ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
            ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
            ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
            ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
            ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
            ("REVIEW_ORIGINAL_SHA", "{{ steps.capture-mathematical-task.output.data.original_sha256 }}"),
            ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-mathematical-task.output.data.workflow_revision }}")
          ],
          run := "set -eu\n" ++
            "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review complete-mathematical \"$REVIEW_RUN_ID\""
        }
      ] [
        .gate "preserve-unsettled-research" {
          verdict := "preserve_unsettled_research_result",
          first := "preserved",
          conduct := { outcomes := [.setback "preserved"] },
          brief := .text ("Apply Research preservation in AGENTS.global.md and the runbook Durable context and attributable work. Integrate and publish the established useful mathematics from scouting, exact computations, checked reductions, informative failures and prior issue discussion at its maintained source owners. Retain exact hypotheses, provenance and the open question. No invented result, redundant report, or completion checkbox. If no new useful mathematical content exists, establish that from the existing source and run evidence. The original proposition remains unsettled.")
        },
        .halt "proposition-not-settled-failure" "The proposition is not settled within the attempt budget; the planner decomposes or removes the task" true true (some 120) [("NATIVE_RUN_ID", "{{ context.run_id }}")]
      ]
    ] [
      .shell "capture-baseline" {
        json := true,
        timeout := some 120,
        env := [
          ("REVIEW_RUN_ID", "{{ context.run_id }}"),
          ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
          ("REVIEW_ROLE", "task"),
          ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
          ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
          ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
          ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
          ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
          ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
          ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
          ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
        ],
        run := "set -eu\n" ++
          "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review capture \"$REVIEW_RUN_ID\""
      },
      .shell "freeze-request" {
        json := true,
        timeout := some 120,
        env := [
          ("REVIEW_RUN_ID", "{{ context.run_id }}"),
          ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
          ("REVIEW_ROLE", "task"),
          ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
          ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
          ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
          ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
          ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
          ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
          ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
          ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
        ],
        run := "set -eu\n" ++
          "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review freeze \"$REVIEW_RUN_ID\""
      },
      .loop "execution-loop" (condition! "{{ not ((steps.read-task.output.data.ready == true and steps.execute-task.output.choice == 'submitted' and steps.check-task-authority.output.data.ready == true and steps.review-result.output.data.verdict == 'accepted') and (steps.deliver-task.output.choice == 'submitted' and steps.verify-publication.output.data.verified == true and ((not (steps.review-result.output.data.publication.kind == 'independent')) or (steps.review-result.output.data.publication.kind == 'independent' and steps.review-delivery.output.data.verdict == 'accepted'))) and ((not (steps.review-result.output.data.publication.kind == 'independent') and steps.verify-git-task-completion.output.data.verified == true) or (steps.review-result.output.data.publication.kind == 'independent' and steps.verify-external-task-completion.output.data.verified == true))) }}") 5 [
        .shell "read-task" {
          json := true,
          timeout := some 120,
          env := [
            ("REVIEW_RUN_ID", "{{ context.run_id }}"),
            ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
            ("REVIEW_ROLE", "task"),
            ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
            ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
            ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
            ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
            ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
            ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
            ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
            ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
          ],
          run := "set -eu\n" ++
            "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review check-plan"
        },
        .branch "execute-bound-task" (condition! "{{ steps.read-task.output.data.ready == true }}") [
          .shell "guard-commission-execute-task" {
            json := true,
            timeout := some 120,
            env := [
              ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
              ("SPECKIT_GIT_STEP", "guard-commission-execute-task")
            ],
            run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage guard-commission"
          },
          .gate "execute-task" {
            verdict := "execute_task_result",
            first := "submitted",
            alternatives := ["plan_defect"],
            guarded := true,
            recovery := true,
            conduct := {
              outcomes := [.noted "submitted" "prepare-result-review" ["commits.txt"],
                .setback "plan_defect"],
              writes := ["commits.txt", "work.md"] },
            brief := .text ("Assigned {{ inputs.feature_directory }}/{{ inputs.task_ids }} at approved plan {{ inputs.plan_revision }} ({{ inputs.plan_authority }}). Read the actual governing spec, plan, task text and authority at the approved revision. Execute speckit-implement in fixed-task mode, only these ordered IDs, with applicable mathematical/authoring skills and hooks. The assigned mathematical statement may itself be your deliverable; the plan's target and acceptance remain fixed. Do the actual prescribed work, reuse valid evidence and run the exact focused check. Do not plan, choose other tasks or redefine requirements. If a real planning defect prevents the task, retain evidence and return plan_defect to the separately authorized planner; for an external dependency use native block. Record only attributable commits, in history order, one SHA per line in this native run's commits.txt (empty only for an evidence-only deliverable). Record exact source and check locators in work.md. Commit the actual candidate before requesting review. Preserve unrelated dirty work, earlier accepted evidence and actual checkpoints. Use the bound feature explicitly through SPECIFY_FEATURE_DIRECTORY and SPECIFY_FEATURE_NO_PERSIST=1, following the fixed-task section of speckit-implement, not its general feature-wide outline. At the actual before_implement and before_converge boundaries, apply the global Frontier command ~/ai/spec-kit/extensions/frontier-simplify/commands/speckit.frontier-simplify.audit.md within the assigned task scope, honoring its milestone/stall applicability. Apply the required project hooks. Reuse unchanged hook evidence. A finding that requires changing the plan goes to its planning owner; do not edit planning artifacts or enlarge the task. Where the approved task prescribes one-artifact writing, complete the existing native writing run for that exact artifact before continuing within the assigned task. Reuse its actual independent review and publication evidence. The task round establishes coverage and remaining acceptance; it does not repeat independent review of already accepted unchanged content. The writing assignment cannot alter the fixed parent plan or scope.")
          },
          .branch "check-submitted-task" (condition! "{{ steps.execute-task.output.choice == 'submitted' }}") [
            .shell "check-task-authority" {
              json := true,
              timeout := some 120,
              env := [
                ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                ("REVIEW_ROLE", "task"),
                ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
                ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
                ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
              ],
              run := "set -eu\n" ++
                "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review check-plan"
            },
            .branch "review-fixed-task" (condition! "{{ steps.check-task-authority.output.data.ready == true }}") [
              .shell "prepare-result-review" {
                json := true,
                timeout := some 120,
                env := [
                  ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                  ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                  ("REVIEW_ROLE", "task"),
                  ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                  ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                  ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                  ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                  ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
                  ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
                  ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                  ("REVIEW_ORIGINAL_SHA", "{{ steps.freeze-request.output.data.sha256 }}"),
                  ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-baseline.output.data.workflow_revision }}"),
                  ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                ],
                run := "set -eu\n" ++
                  "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review prepare \"$REVIEW_RUN_ID\" result"
              },
              .gate "await-result-review" {
                verdict := "await_result_review_result",
                first := "received",
                guarded := true,
                conduct := {
                  outcomes := [.returned "received" "review-result"],
                  uses := ["policies.json", "reconstruction.md", "findings.json", "verdict.json",
                    "receipt.json"],
                  review := some {
                    standard := .reviewer,
                    briefs := .clerk,
                    frozen := some "freeze-request",
                    examined := some "review/check-reconstruction",
                    bound := some "review-result",
                    recorded := true } },
                brief := .start ("The candidate is frozen at {{ steps.prepare-result-review.output.data.directory }}. A fresh independent reviewer dispatched under Reviewer invocation in the runbook runs the review in this checkout. Give it this command and nothing else: ") "review" (" --request {{ steps.prepare-result-review.output.data.directory }} review:{{ steps.prepare-result-review.output.data.directory }} . Do not state the task, your reasoning or your conclusions to it. Its run writes policies.json, reconstruction.md, findings.json, verdict.json and receipt.json into that directory. Advance received when receipt.json exists. The next step reads the verdict; you do not choose it.")
              },
              .shell "review-result" {
                json := true,
                timeout := some 120,
                env := [
                  ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                  ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                  ("REVIEW_ROLE", "task"),
                  ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                  ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                  ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                  ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                  ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
                  ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
                  ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                  ("REVIEW_DIRECTORY", "{{ steps.prepare-result-review.output.data.directory }}"),
                  ("REVIEW_REQUEST_SHA", "{{ steps.prepare-result-review.output.data.request_sha256 }}"),
                  ("REVIEW_PHASE", "result"),
                  ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                ],
                run := "set -eu\n" ++
                  "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review consume \"$REVIEW_DIRECTORY\""
              }
            ] []
          ] []
        ] [],
        .branch "deliver-accepted-task" (condition! "{{ (steps.read-task.output.data.ready == true and steps.execute-task.output.choice == 'submitted' and steps.check-task-authority.output.data.ready == true and steps.review-result.output.data.verdict == 'accepted') }}") [
          .loop "delivery-loop" (condition! "{{ not (steps.deliver-task.output.choice == 'submitted' and steps.verify-publication.output.data.verified == true and ((not (steps.review-result.output.data.publication.kind == 'independent')) or (steps.review-result.output.data.publication.kind == 'independent' and steps.review-delivery.output.data.verdict == 'accepted'))) and not (steps.deliver-task.output.choice == 'repair_result' or (steps.deliver-task.output.choice == 'submitted' and (steps.verify-publication.output.data.repair_result == true or (steps.verify-publication.output.data.verified == true and steps.review-result.output.data.publication.kind == 'independent' and steps.review-delivery.output.data.verdict == 'repair_result')))) and not (steps.deliver-task.output.choice == 'submitted' and (steps.verify-publication.output.data.plan_defect == true or (steps.verify-publication.output.data.verified == true and steps.review-result.output.data.publication.kind == 'independent' and steps.review-delivery.output.data.verdict == 'plan_defect'))) }}") 5 [
            .gate "deliver-task" {
              verdict := "deliver_task_result",
              first := "submitted",
              alternatives := ["repair_result"],
              guarded := true,
              conduct := {
                outcomes := [.shown "submitted" "verify-publication", .setback "repair_result"],
                writes := ["work.md"] },
              brief := .text ("Assigned {{ inputs.feature_directory }}/{{ inputs.task_ids }} at approved plan {{ inputs.plan_revision }} ({{ inputs.plan_authority }}). Perform the actual publication/consumer/CI action authorized by the independent result review. Do not mark task checkboxes yet. Preserve the reviewed candidate and actual external evidence in work.md. Return repair_result only if substantive reviewed source must change; repair publication-only failure at this stage without another semantic review.")
            },
            .branch "verify-delivery" (condition! "{{ steps.deliver-task.output.choice == 'submitted' }}") [
              .shell "verify-publication" {
                json := true,
                timeout := some 120,
                env := [
                  ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                  ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                  ("REVIEW_ROLE", "task"),
                  ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                  ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                  ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                  ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                  ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
                  ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
                  ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                  ("REVIEW_DIRECTORY", "{{ steps.prepare-result-review.output.data.directory }}"),
                  ("REVIEW_REQUEST_SHA", "{{ steps.prepare-result-review.output.data.request_sha256 }}"),
                  ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                ],
                run := "set -eu\n" ++
                  "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review published \"$REVIEW_DIRECTORY\""
              },
              .branch "independent-external-delivery" (condition! "{{ (steps.verify-publication.output.data.verified == true and steps.review-result.output.data.publication.kind == 'independent') }}") [
                .shell "prepare-delivery-review" {
                  json := true,
                  timeout := some 120,
                  env := [
                    ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                    ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                    ("REVIEW_ROLE", "task"),
                    ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                    ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                    ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                    ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                    ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
                    ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
                    ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                    ("REVIEW_ORIGINAL_SHA", "{{ steps.freeze-request.output.data.sha256 }}"),
                    ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-baseline.output.data.workflow_revision }}"),
                    ("REVIEW_RESULT_DIR", "{{ steps.prepare-result-review.output.data.directory }}"),
                    ("REVIEW_RESULT_SHA", "{{ steps.prepare-result-review.output.data.request_sha256 }}"),
                    ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                  ],
                  run := "set -eu\n" ++
                    "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review prepare \"$REVIEW_RUN_ID\" delivery"
                },
                .gate "await-delivery-review" {
                  verdict := "await_delivery_review_result",
                  first := "received",
                  guarded := true,
                  conduct := {
                    outcomes := [.returned "received" "review-delivery"],
                    uses := ["policies.json", "reconstruction.md", "findings.json", "verdict.json",
                      "receipt.json"],
                    review := some {
                      standard := .reviewer,
                      briefs := .clerk,
                      frozen := some "freeze-request",
                      examined := some "review/check-reconstruction",
                      bound := some "review-delivery",
                      recorded := true } },
                  brief := .start ("The candidate is frozen at {{ steps.prepare-delivery-review.output.data.directory }}. A fresh independent reviewer dispatched under Reviewer invocation in the runbook runs the review in this checkout. Give it this command and nothing else: ") "review" (" --request {{ steps.prepare-delivery-review.output.data.directory }} review:{{ steps.prepare-delivery-review.output.data.directory }} . Do not state the task, your reasoning or your conclusions to it. Its run writes policies.json, reconstruction.md, findings.json, verdict.json and receipt.json into that directory. Advance received when receipt.json exists. The next step reads the verdict; you do not choose it.")
                },
                .shell "review-delivery" {
                  json := true,
                  timeout := some 120,
                  env := [
                    ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                    ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                    ("REVIEW_ROLE", "task"),
                    ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                    ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                    ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                    ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                    ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
                    ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
                    ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                    ("REVIEW_DIRECTORY", "{{ steps.prepare-delivery-review.output.data.directory }}"),
                    ("REVIEW_REQUEST_SHA", "{{ steps.prepare-delivery-review.output.data.request_sha256 }}"),
                    ("REVIEW_PHASE", "delivery"),
                    ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                  ],
                  run := "set -eu\n" ++
                    "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review consume \"$REVIEW_DIRECTORY\""
                }
              ] []
            ] []
          ],
          .branch "complete-delivered-task" (condition! "{{ (steps.deliver-task.output.choice == 'submitted' and steps.verify-publication.output.data.verified == true and ((not (steps.review-result.output.data.publication.kind == 'independent')) or (steps.review-result.output.data.publication.kind == 'independent' and steps.review-delivery.output.data.verdict == 'accepted'))) }}") [
            .gate "complete-task" {
              verdict := "complete_task_result",
              first := "submitted",
              guarded := true,
              conduct := {
                outcomes := [.noted "submitted" "verify-git-task-completion" ["completion.txt"]],
                writes := ["completion.txt"] },
              brief := .text ("Assigned {{ inputs.feature_directory }}/{{ inputs.task_ids }} at approved plan {{ inputs.plan_revision }} ({{ inputs.plan_authority }}). The result and required delivery have been independently accepted. Mark only the assigned task boxes complete in their actual tasks.md. Commit that exact checkbox-only change, publish to the actual owner and record its commit SHA in this native run's completion.txt. The next native shell checks the exact checkbox transition and actual remote reviewed source. Do not close the original issue unless its complete acceptance is established.")
            },
            .branch "verify-git-completion" (condition! "{{ not (steps.review-result.output.data.publication.kind == 'independent') }}") [
              .shell "verify-git-task-completion" {
                json := true,
                timeout := some 120,
                env := [
                  ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                  ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                  ("REVIEW_ROLE", "task"),
                  ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                  ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                  ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                  ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                  ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
                  ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
                  ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                  ("REVIEW_DIRECTORY", "{{ steps.prepare-result-review.output.data.directory }}"),
                  ("REVIEW_REQUEST_SHA", "{{ steps.prepare-result-review.output.data.request_sha256 }}"),
                  ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                ],
                run := "set -eu\n" ++
                  "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review complete \"$REVIEW_DIRECTORY\""
              }
            ] [],
            .branch "verify-external-completion" (condition! "{{ steps.review-result.output.data.publication.kind == 'independent' }}") [
              .shell "verify-external-task-completion" {
                json := true,
                timeout := some 120,
                env := [
                  ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                  ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                  ("REVIEW_ROLE", "task"),
                  ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                  ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                  ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                  ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                  ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
                  ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
                  ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                  ("REVIEW_DIRECTORY", "{{ steps.prepare-result-review.output.data.directory }}"),
                  ("REVIEW_REQUEST_SHA", "{{ steps.prepare-result-review.output.data.request_sha256 }}"),
                  ("REVIEW_DELIVERY_DIR", "{{ steps.prepare-delivery-review.output.data.directory }}"),
                  ("REVIEW_DELIVERY_SHA", "{{ steps.prepare-delivery-review.output.data.request_sha256 }}"),
                  ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                ],
                run := "set -eu\n" ++
                  "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review complete \"$REVIEW_DIRECTORY\""
              }
            ] []
          ] []
        ] [],
        .branch "return-to-planning" (condition! "{{ ((not (steps.read-task.output.data.ready == true) or (steps.read-task.output.data.ready == true and (steps.execute-task.output.choice == 'plan_defect' or (steps.execute-task.output.choice == 'submitted' and (not (steps.check-task-authority.output.data.ready == true) or (steps.check-task-authority.output.data.ready == true and steps.review-result.output.data.verdict == 'plan_defect')))))) or ((steps.read-task.output.data.ready == true and steps.execute-task.output.choice == 'submitted' and steps.check-task-authority.output.data.ready == true and steps.review-result.output.data.verdict == 'accepted') and (steps.deliver-task.output.choice == 'submitted' and (steps.verify-publication.output.data.plan_defect == true or (steps.verify-publication.output.data.verified == true and steps.review-result.output.data.publication.kind == 'independent' and steps.review-delivery.output.data.verdict == 'plan_defect'))))) }}") [
          .gate "await-plan" {
            verdict := "await_plan_result",
            first := "revised",
            requiresRun := ["research-plan"],
            conduct := { outcomes := [.claim "revised"] },
            brief := .text ("Assigned {{ inputs.feature_directory }}/{{ inputs.task_ids }} at approved plan {{ inputs.plan_revision }} ({{ inputs.plan_authority }}). Retain the exact task, actual source work and planning-defect evidence. The separate authorized planner owns any required correction and independent release. After actual approval of the corrected or refreshed plan advance revised with --plan-revision NEW_SHA --authority APPROVAL_LOCATOR --allocation ALLOCATION. The next native check uses the same assigned task IDs with that revision; no executor replan or task substitution.")
          }
        ] []
      ],
      .branch "task-not-complete" (condition! "{{ not ((steps.read-task.output.data.ready == true and steps.execute-task.output.choice == 'submitted' and steps.check-task-authority.output.data.ready == true and steps.review-result.output.data.verdict == 'accepted') and (steps.deliver-task.output.choice == 'submitted' and steps.verify-publication.output.data.verified == true and ((not (steps.review-result.output.data.publication.kind == 'independent')) or (steps.review-result.output.data.publication.kind == 'independent' and steps.review-delivery.output.data.verdict == 'accepted'))) and ((not (steps.review-result.output.data.publication.kind == 'independent') and steps.verify-git-task-completion.output.data.verified == true) or (steps.review-result.output.data.publication.kind == 'independent' and steps.verify-external-task-completion.output.data.verified == true))) }}") [
        .halt "task-not-complete-failure" "Assigned task is not independently accepted and delivered" true true
      ] []
    ]
  ]
}

end OpenMath.Definitions.ResearchTask
