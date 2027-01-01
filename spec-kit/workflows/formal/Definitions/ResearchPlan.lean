import ResearchReview

namespace OpenMath.Definitions.ResearchPlan

def workflow : Workflow := {
  id := "research-plan",
  name := "Plan an authorized research feature",
  version := "3.2.0",
  description := "Mathematical statement and definition work releases an independently reviewed, native-checked and published proposition to a separate proof workflow; other domains retain existing planning.",
  required := [
    ("mathematical-statement-route", ["bind-lean-statement", "formalize-statement", "check-lean-statement", "check-premises", "await-statement-review", "review-statement", "verify-statement-publication", "record-proof-assignment"])
  ],
  research := true,
  promises := [
    {
      says := "On the mathematical route a separate review accepted the last Lean statement, and the program verified the publication that followed.",
      about := ["mathematical-statement-route", "review-statement"],
      claim := .any (.no (.entered "mathematical-statement-route"))
        (.every (.printed "review-statement" "verdict" "accepted") [
          .since "review-statement" "formalize-statement",
          .since "publish-statement" "review-statement",
          .since "verify-statement-publication" "publish-statement"])
    },
    {
      says := "On the other route a separate review accepted the last plan, and the program verified the publication that followed.",
      about := ["mathematical-statement-route", "review-plan", "publish-plan", "verify-plan-publication"],
      claim := .any (.entered "mathematical-statement-route")
        (.every (.printed "review-plan" "verdict" "accepted") [
          .printed "verify-plan-publication" "verified" "true",
          .since "review-plan" "prepare-tasks",
          .since "publish-plan" "review-plan",
          .since "verify-plan-publication" "publish-plan"])
    }
  ],
  inputs := [
    .required "work_unit",
    .optional "supersedes",
    .required "feature_directory",
    .choice "domain" ["mathematical-research", "lean-formalization", "mathematical-computation", "qual-corpus", "lattice-records", "research-contract", "research-infrastructure", "software"],
    .optional "block_reason",
    .optional "block_resolution",
    .optional "intake_result",
    .optional "design_result",
    .optional "await_design_review_result",
    .optional "specify_result",
    .optional "await_spec_review_result",
    .optional "prepare_tasks_result",
    .optional "await_plan_review_result",
    .optional "publish_plan_result",
    .required "plan_authority",
    .required "allocation",
    .optional "task_ids",
    .optional "plan_revision",
    .optional "lean_project",
    .optional "statement_module",
    .optional "proposition",
    .optional "formalize_statement_result",
    .optional "await_statement_review_result",
    .optional "publish_statement_result"
  ],
  steps := honestly [
    .branch "mathematical-statement-route" (condition! "{{ inputs.domain == 'mathematical-research' or inputs.domain == 'lean-formalization' or inputs.domain == 'mathematical-computation' or inputs.domain == 'qual-corpus' or inputs.domain == 'lattice-records' or inputs.domain == 'research-contract' }}") [
      .shell "capture-mathematical-plan" {
        json := true,
        timeout := some 120,
        env := [
          ("REVIEW_RUN_ID", "{{ context.run_id }}"),
          ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
          ("REVIEW_ROLE", "planner"),
          ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
          ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
          ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
          ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
          ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
          ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
          ("REVIEW_PLAN", "{{ inputs.plan_revision }}")
        ],
        run := "set -eu\n" ++
          "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review capture \"$REVIEW_RUN_ID\""
      },
      .shell "bind-lean-statement" {
        json := true,
        timeout := some 120,
        env := [
          ("NATIVE_RUN_ID", "{{ context.run_id }}")
        ],
        run := "set -eu\n" ++
          "\"$HOME/ai/scripts/speckit-flow\" statement-inputs \"$NATIVE_RUN_ID\""
      },
      .loop "statement-fidelity" (condition! "{{ steps.review-statement.output.data.verdict != 'accepted' }}") 5 [
        .gate "formalize-statement" {
          verdict := "formalize_statement_result",
          first := "submitted",
          recovery := true,
          conduct := {
            outcomes := [.noted "submitted" "check-premises" ["premises.json"]],
            writes := ["premises.json"] },
          brief := .start ("Start by opening the assigned primary statement and the bound Lean project. Work on the first\n" ++
              "missing definition or declaration now. Keep this gate open while working on your own definitions\n" ++
              "or awaiting an assigned construction. A native block disables the child's binding and verification.\n" ++
              "Use it only for a genuine external obstacle. Define local prerequisites in the statement module\n" ++
              "yourself. Delegate only to a separate importable module. Before delegating, record it in this run's\n" ++
              "premises.json under constructions, keyed by fully qualified declaration. Give module, source locator\n" ++
              "(source), complete Lean type (type) and exact consuming expression (consumer). Use an empty object\n" ++
              "for constructions only when nothing was delegated. Preserve the assignments when recording premises.\n" ++
              "For each prerequisite start `") "statement-construction" (" construction:{{ context.run_id }}:Module:Declaration` here, with its real module and fully qualified declaration.\n" ++
              "The planning authority remains this statement assignment. Use that workflow for every construction\n" ++
              "assigned to a swarm. Check its publication, import it and use it in the actual proposition. The\n" ++
              "native consumer check rejects unfinished or unused constructions. This is the statement and\n" ++
              "definition workflow for the exact ordered tasks {{ inputs.task_ids }} at approved assignment {{ inputs.plan_revision }}. Read and preserve the complete original request, actual source statements\n" ++
              "and every assigned requirement in the existing native work context. Use speckit-specify,\n" ++
              "speckit-plan and speckit-tasks in mathematical statement mode. Define the literal proposition {{ steps.bind-lean-statement.output.data.proposition }} in {{ steps.bind-lean-statement.output.data.statement_module }} at {{ steps.bind-lean-statement.output.data.project }}. Preserve every hypothesis, quantifier, map,\n" ++
              "structure and universal property; use existing semantic definitions and actual library declarations.\n" ++
              "Discover available Lean agent tools from their real help and repository instructions, and use\n" ++
              "library retrieval before creating definitions. Apply steps 1 to 3 of the section Proof discovery in\n" ++
              "opencode/skills/mathematics/research/research.md to the definitions and the statement: read the\n" ++
              "actual sources and formalizations, and check them before reuse. Read\n" ++
              "opencode/skills/mathematics/research/references/statement-fidelity.md; apply SOURCE003, SOURCE007,\n" ++
              "SOURCE011 and DEF-51 when reconstructing the assigned source and its defining objects. Read the\n" ++
              "Literature Links procedure in $HOME/ai/spec-kit/workflows/README.md#literature-links. Search\n" ++
              "existing annotations by the exact source work, numbered result and declaration; resolve each\n" ++
              "relevant endpoint and compare the actual mathematics before defining P. Record useful\n" ++
              "correspondences in the existing source context, not in the independent reviewer briefing. A match\n" ++
              "may guide definition reuse but does not establish a proof of P. Ground tool choice in the installed\n" ++
              "interfaces, including the effective Google formal-papers agent workflow. Do not replace the intended\n" ++
              "mathematics by a prose verdict, record of desired conclusions, chosen weaker statement, missing-case\n" ++
              "assumption or new axiom. Cover the whole assigned task set. This workflow defines P and its\n" ++
              "prerequisites; it does not attempt the proof or disproof. Commit attributable source as required,\n" ++
              "preserve unrelated work, and record actual source/library locators, commands and feature-repository\n" ++
              "commits in the existing native context. The next native step must compile and check the actual\n" ++
              "proposition before the independent fidelity review. Submit only when that concrete definition is\n" ++
              "ready. Write premises.json in this run's directory with the key premises: an array, empty when P\n" ++
              "uses no outside result. Each entry names one hypothesis of P that a proof may use without proving\n" ++
              "it, with its basis. For basis citation give hypothesis, source (the repository-relative path of the\n" ++
              "source text), locator (numbered statement and page) and quote (the statement, copied from that\n" ++
              "source). For basis certificate give hypothesis, command (an argument array that prints the\n" ++
              "certificate) and sha256 (the digest of that output). The next check finds each quote in its source\n" ++
              "and runs each command again.")
        },
        .shell "retain-statement-request" {
          json := true,
          timeout := some 120,
          env := [
            ("REVIEW_RUN_ID", "{{ context.run_id }}"),
            ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
            ("REVIEW_ROLE", "planner"),
            ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
            ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
            ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
            ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
            ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
            ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
            ("REVIEW_PLAN", "{{ inputs.plan_revision }}")
          ],
          run := "set -eu\n" ++
            "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review freeze \"$REVIEW_RUN_ID\""
        },
        .shell "check-lean-statement" {
          json := true,
          timeout := some 600,
          env := [
            ("NATIVE_RUN_ID", "{{ context.run_id }}")
          ],
          run := "set -eu\n" ++
            "\"$HOME/ai/scripts/speckit-flow\" prepare-statement \"$NATIVE_RUN_ID\"\n" ++
            "\"$HOME/ai/scripts/speckit-flow\" statement-constructions \"$NATIVE_RUN_ID\" > /dev/null"
        },
        .shell "check-premises" {
          json := true,
          timeout := some 600,
          env := [
            ("REVIEW_RUN_ID", "{{ context.run_id }}"),
            ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
            ("REVIEW_ROLE", "planner"),
            ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
            ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
            ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
            ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
            ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
            ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
            ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
            ("REVIEW_ORIGINAL_SHA", "{{ steps.retain-statement-request.output.data.sha256 }}"),
            ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-mathematical-plan.output.data.workflow_revision }}")
          ],
          run := "set -eu\n" ++
            "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review premises \"$REVIEW_RUN_ID\""
        },
        .shell "prepare-statement-review" {
          json := true,
          timeout := some 120,
          env := [
            ("REVIEW_RUN_ID", "{{ context.run_id }}"),
            ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
            ("REVIEW_ROLE", "planner"),
            ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
            ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
            ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
            ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
            ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
            ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
            ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
            ("REVIEW_ORIGINAL_SHA", "{{ steps.retain-statement-request.output.data.sha256 }}"),
            ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-mathematical-plan.output.data.workflow_revision }}")
          ],
          run := "set -eu\n" ++
            "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review prepare \"$REVIEW_RUN_ID\" statement"
        },
        .gate "await-statement-review" {
          verdict := "await_statement_review_result",
          first := "reviewed",
          conduct := {
            judges := some {
              of := ["formalize-statement"],
              read := some (Review.reading "review-statement" "statement") },
            outcomes := [.judged "reviewed" .route Forms.policies],
            uses := ["premises.json"],
            review := some {
              briefs := .clerk,
              frozen := some "retain-statement-request",
              examined := some "review-statement",
              bound := some "review-statement",
              attempts := .clerk,
              recorded := true } },
          brief := .start ("The candidate is frozen at {{ steps.prepare-statement-review.output.data.directory }}. Run this command. The clerk files the request, a reviewer that you do not start or brief judges it, and the command ends when the verdict is filed: ") "review" (" --request {{ steps.prepare-statement-review.output.data.directory }} review:{{ steps.prepare-statement-review.output.data.directory }} . Advance received when it has ended. The next step reads the reviewer's form policy-review in the clerk's register; you do not choose the verdict. The review compares P, its definitions and premises.json with the original assignment and its sources; it does no proof work.")
        },
        .shell "review-statement" {
          json := true,
          timeout := some 120,
          env := [
            ("REVIEW_RUN_ID", "{{ context.run_id }}"),
            ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
            ("REVIEW_ROLE", "planner"),
            ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
            ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
            ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
            ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
            ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
            ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
            ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
            ("REVIEW_DIRECTORY", "{{ steps.prepare-statement-review.output.data.directory }}"),
            ("REVIEW_REQUEST_SHA", "{{ steps.prepare-statement-review.output.data.request_sha256 }}"),
            ("REVIEW_PHASE", "statement")
          ],
          run := "set -eu\n" ++
            "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review consume \"$REVIEW_DIRECTORY\""
        }
      ],
      .branch "require-reviewed-statement" (condition! "{{ steps.review-statement.output.data.verdict != 'accepted' }}") [
        .halt "statement-not-accepted" "The original mathematical statement has not passed independent fidelity review" true true
      ] [],
      .gate "publish-statement" {
        verdict := "publish_statement_result",
        first := "submitted",
        conduct := {
          outcomes := [.shown "submitted" "verify-statement-publication"],
          writes := ["proof.json"] },
        brief := .text ("Publish the exact independently reviewed Lean statement and its owned source dependencies at the lean-categories owner on origin/main. Preserve the reviewed proposition and definitions. Commit the actual source and project inputs, including the actual dependency manifest, and publish through the repository's authorized contribution path. Apply the Literature Links publication procedure to the source units and definitions just accepted by statement review. Publish their correspondence annotations at their existing mathematical owner, with the actual committed Lean revision and no claim that an unproved P is proved. Apply Research preservation in AGENTS.global.md and the runbook Durable context and attributable work to the established source findings, definition comparisons and mathematical obstructions from this assignment. Preserve them in their maintained source owners, not solely in the issue or private run. Do not substitute a status document or a review receipt for the Lean source. The next native step recompiles committed source privately, compares its export with the reviewed proposition and verifies actual main reachability. The completed producer's reviewed exports will be the unchanged input to the separate proof/disproof workflow. Write proof.json in .specify/workflows/runs/{{ context.run_id }}/ with exactly two strings, solution_module (the Lean module in this project where the proof author will define theorem result for P or Not P) and budget (the permitted number of submitted candidates, 1 through 20). Preserve the original assignment. If validation fails, correct that file and resume this run.")
      },
      .shell "verify-statement-publication" {
        json := true,
        timeout := some 600,
        env := [
          ("NATIVE_RUN_ID", "{{ context.run_id }}")
        ],
        run := "set -eu\n" ++
          "\"$HOME/ai/scripts/speckit-flow\" statement-publication \"$NATIVE_RUN_ID\""
      },
      .shell "record-proof-assignment" {
        json := true,
        timeout := some 120,
        env := [
          ("NATIVE_RUN_ID", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/scripts/speckit-flow\" proof-assignment \"$NATIVE_RUN_ID\""
      }
    ] [
      .shell "capture-baseline" {
        json := true,
        timeout := some 120,
        env := [
          ("REVIEW_RUN_ID", "{{ context.run_id }}"),
          ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
          ("REVIEW_ROLE", "planner"),
          ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
          ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
          ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
          ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
          ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
        ],
        run := "set -eu\n" ++
          "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review capture \"$REVIEW_RUN_ID\""
      },
      .gate "intake" {
        verdict := "intake_result",
        first := "grounded",
        conduct := {
          outcomes := [.noted "grounded" "freeze-request" ["request.jsonl"]],
          writes := ["request.jsonl"] },
        brief := .text ("Separate authorized planner for {{ inputs.feature_directory }} ({{ inputs.domain }}). Read the separately authorized original planning assignment, actual constitution, existing spec, plan, tasks, task order, issue and primary sources; record the original request and source locators in private request.jsonl before editing. Preserve predecessor evidence and all original requirements. If existing approved tasks are ready, the allocator uses them directly rather than assigning planning. Planning changes only its assigned artifacts and existing ordering authority. Set SPECIFY_FEATURE_DIRECTORY to the bound feature_directory and SPECIFY_FEATURE_NO_PERSIST=1 for every native planning command; never let the active feature pointer choose a different feature.")
      },
      .shell "freeze-request" {
        json := true,
        timeout := some 120,
        env := [
          ("REVIEW_RUN_ID", "{{ context.run_id }}"),
          ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
          ("REVIEW_ROLE", "planner"),
          ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
          ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
          ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
          ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
          ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
        ],
        run := "set -eu\n" ++
          "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review freeze \"$REVIEW_RUN_ID\""
      },
      .loop "planning-loop" (condition! "{{ not (((steps.review-new-design.output.condition_result == false and steps.design.output.choice == 'retained') or (steps.review-new-design.output.condition_result == true and steps.review-design.output.data.verdict == 'accepted')) and ((steps.review-new-spec.output.condition_result == false and steps.specify.output.choice == 'retained') or (steps.review-new-spec.output.condition_result == true and steps.review-spec.output.data.verdict == 'accepted')) and steps.review-plan.output.data.verdict == 'accepted' and (steps.publish-plan.output.choice == 'submitted' and steps.verify-plan-publication.output.data.verified == true)) }}") 5 [
        .loop "design-loop" (condition! "{{ not ((steps.review-new-design.output.condition_result == false and steps.design.output.choice == 'retained') or (steps.review-new-design.output.condition_result == true and steps.review-design.output.data.verdict == 'accepted')) }}") 5 [
          .gate "design" {
            verdict := "design_result",
            first := "retained",
            alternatives := ["submitted"],
            conduct := {
              outcomes := [.exempted "retained",
                .noted "submitted" "prepare-design-review" ["commits.json"]],
              writes := ["commits.json", "work.json"] },
            brief := .text ("Separate authorized planner for {{ inputs.feature_directory }} ({{ inputs.domain }}). Read the original owner requirement, source authority, applicable domain planning standard and existing accepted design. For new/changed design perform the actual source/ordinary-use/prior-art and mathematical design work in the feature's research/design artifacts. Retain a sound unchanged previously reviewed design with its actual review locator; do not redo it for a task-only repair. An outstanding redesign or repair_design verdict, or a design-review repair finding, invalidates prior acceptance of that design. Correct the actual design and submit it for independent review; retained does not release a rejected design. No product implementation. Record only attributable commits, in history order, as a JSON array of full SHAs in this native run's commits.json (empty only for an evidence-only deliverable). Record exact source and check locators in work.json. Commit the actual candidate before requesting review. Preserve unrelated dirty work, earlier accepted evidence and actual checkpoints.")
          },
          .branch "review-new-design" (condition! "{{ steps.design.output.choice == 'submitted' or steps.review-design.output.data.verdict == 'repair' or steps.review-spec.output.data.verdict == 'redesign' or steps.review-plan.output.data.verdict == 'repair_design' }}") [
            .shell "prepare-design-review" {
              json := true,
              timeout := some 120,
              env := [
                ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                ("REVIEW_ROLE", "planner"),
                ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                ("REVIEW_ORIGINAL_SHA", "{{ steps.freeze-request.output.data.sha256 }}"),
                ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-baseline.output.data.workflow_revision }}"),
                ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
              ],
              run := "set -eu\n" ++
                "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review prepare \"$REVIEW_RUN_ID\" design"
            },
            .gate "await-design-review" {
              verdict := "await_design_review_result",
              first := "received",
              conduct := {
                judges := some {
                  of := ["design"],
                  read := some (Review.reading "review-design" "design") },
                outcomes := [.judged "received" .route Forms.policies],
                review := some {
                  briefs := .clerk,
                  frozen := some "freeze-request",
                  examined := some "review-design",
                  bound := some "review-design",
                  attempts := .clerk,
                  recorded := true } },
              brief := .start ("The candidate is frozen at {{ steps.prepare-design-review.output.data.directory }}. Run this command. The clerk files the request, a reviewer that you do not start or brief judges it, and the command ends when the verdict is filed: ") "review" (" --request {{ steps.prepare-design-review.output.data.directory }} review:{{ steps.prepare-design-review.output.data.directory }} . Advance received when it has ended. The next step reads the reviewer's form policy-review in the clerk's register; you do not choose the verdict.")
            },
            .shell "review-design" {
              json := true,
              timeout := some 120,
              env := [
                ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                ("REVIEW_ROLE", "planner"),
                ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                ("REVIEW_DIRECTORY", "{{ steps.prepare-design-review.output.data.directory }}"),
                ("REVIEW_REQUEST_SHA", "{{ steps.prepare-design-review.output.data.request_sha256 }}"),
                ("REVIEW_PHASE", "design"),
                ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
              ],
              run := "set -eu\n" ++
                "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review consume \"$REVIEW_DIRECTORY\""
            }
          ] []
        ],
        .branch "design-is-ready" (condition! "{{ ((steps.review-new-design.output.condition_result == false and steps.design.output.choice == 'retained') or (steps.review-new-design.output.condition_result == true and steps.review-design.output.data.verdict == 'accepted')) }}") [
          .loop "spec-loop" (condition! "{{ not ((steps.review-new-spec.output.condition_result == false and steps.specify.output.choice == 'retained') or (steps.review-new-spec.output.condition_result == true and steps.review-spec.output.data.verdict == 'accepted')) and not (steps.review-new-spec.output.condition_result == true and steps.review-spec.output.data.verdict == 'redesign') }}") 5 [
            .gate "specify" {
              verdict := "specify_result",
              first := "retained",
              alternatives := ["submitted"],
              conduct := {
                outcomes := [.exempted "retained",
                  .noted "submitted" "prepare-spec-review" ["commits.json"]],
                writes := ["commits.json", "work.json"] },
              brief := .text ("Separate authorized planner for {{ inputs.feature_directory }} ({{ inputs.domain }}). Run speckit-specify for the actual authorized feature against the accepted design, including its requirements checklist. Preserve the exact mathematical or ordinary user-facing behavior, original acceptance and IDs. Retain unchanged previously independently approved specification with actual review locator; if prior findings require specification repair, perform it. A repaired design or an outstanding repair_spec, repair_design, redesign or spec-review repair finding requires independent review of the affected specification; retained does not release it. A new design requires actual design acceptance before specification. Record only attributable commits, in history order, as a JSON array of full SHAs in this native run's commits.json (empty only for an evidence-only deliverable). Record exact source and check locators in work.json. Commit the actual candidate before requesting review. Preserve unrelated dirty work, earlier accepted evidence and actual checkpoints.")
            },
            .branch "review-new-spec" (condition! "{{ steps.specify.output.choice == 'submitted' or steps.review-new-design.output.condition_result == true or steps.review-spec.output.data.verdict == 'repair' or steps.review-spec.output.data.verdict == 'redesign' or steps.review-plan.output.data.verdict == 'repair_spec' or steps.review-plan.output.data.verdict == 'repair_design' }}") [
              .shell "prepare-spec-review" {
                json := true,
                timeout := some 120,
                env := [
                  ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                  ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                  ("REVIEW_ROLE", "planner"),
                  ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                  ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                  ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                  ("REVIEW_ORIGINAL_SHA", "{{ steps.freeze-request.output.data.sha256 }}"),
                  ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-baseline.output.data.workflow_revision }}"),
                  ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                  ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                ],
                run := "set -eu\n" ++
                  "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review prepare \"$REVIEW_RUN_ID\" spec"
              },
              .gate "await-spec-review" {
                verdict := "await_spec_review_result",
                first := "received",
                conduct := {
                  judges := some {
                    of := ["specify"],
                    read := some (Review.reading "review-spec" "spec") },
                  outcomes := [.judged "received" .route Forms.policies],
                  review := some {
                    briefs := .clerk,
                    frozen := some "freeze-request",
                    examined := some "review-spec",
                    bound := some "review-spec",
                    attempts := .clerk,
                    recorded := true } },
                brief := .start ("The candidate is frozen at {{ steps.prepare-spec-review.output.data.directory }}. Run this command. The clerk files the request, a reviewer that you do not start or brief judges it, and the command ends when the verdict is filed: ") "review" (" --request {{ steps.prepare-spec-review.output.data.directory }} review:{{ steps.prepare-spec-review.output.data.directory }} . Advance received when it has ended. The next step reads the reviewer's form policy-review in the clerk's register; you do not choose the verdict.")
              },
              .shell "review-spec" {
                json := true,
                timeout := some 120,
                env := [
                  ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                  ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                  ("REVIEW_ROLE", "planner"),
                  ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                  ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                  ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                  ("REVIEW_DIRECTORY", "{{ steps.prepare-spec-review.output.data.directory }}"),
                  ("REVIEW_REQUEST_SHA", "{{ steps.prepare-spec-review.output.data.request_sha256 }}"),
                  ("REVIEW_PHASE", "spec"),
                  ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                  ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                ],
                run := "set -eu\n" ++
                  "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review consume \"$REVIEW_DIRECTORY\""
              }
            ] []
          ],
          .branch "spec-is-ready" (condition! "{{ ((steps.review-new-spec.output.condition_result == false and steps.specify.output.choice == 'retained') or (steps.review-new-spec.output.condition_result == true and steps.review-spec.output.data.verdict == 'accepted')) }}") [
            .gate "prepare-tasks" {
              verdict := "prepare_tasks_result",
              first := "submitted",
              conduct := {
                outcomes := [.noted "submitted" "prepare-plan-review" ["commits.json"]],
                writes := ["commits.json", "work.json"] },
              brief := .text ("Separate authorized planner for {{ inputs.feature_directory }} ({{ inputs.domain }}). Apply only the relevant native speckit-plan, speckit-checklist, speckit-tasks and speckit-analyze commands and required hooks. Repair the affected artifact and its dependent planning artifacts; do not regenerate accepted research/spec/plan on a task-order-only finding. Write exact mathematical or product tasks, source locators, actual prerequisites, prescribed method or scoped investigation, focused proof and full acceptance at their actual feature and ordering owner. Do not invent another queue or order. Do not author implementation or solve the future research task. Record only attributable commits, in history order, as a JSON array of full SHAs in this native run's commits.json (empty only for an evidence-only deliverable). Record exact source and check locators in work.json. Commit the actual candidate before requesting review. Preserve unrelated dirty work, earlier accepted evidence and actual checkpoints. Before a changed plan, apply the global before_plan Frontier command ~/ai/spec-kit/extensions/frontier-simplify/commands/speckit.frontier-simplify.plan.md; apply the same command after changed tasks at after_tasks. Reuse unchanged actual hook evidence. Read the shared native hook rules and actual project hooks. A task-only correction must preserve previously accepted design and specification.")
            },
            .shell "prepare-plan-review" {
              json := true,
              timeout := some 120,
              env := [
                ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                ("REVIEW_ROLE", "planner"),
                ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                ("REVIEW_ORIGINAL_SHA", "{{ steps.freeze-request.output.data.sha256 }}"),
                ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-baseline.output.data.workflow_revision }}"),
                ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
              ],
              run := "set -eu\n" ++
                "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review prepare \"$REVIEW_RUN_ID\" plan"
            },
            .gate "await-plan-review" {
              verdict := "await_plan_review_result",
              first := "received",
              conduct := {
                judges := some {
                  of := ["prepare-tasks"],
                  read := some (Review.reading "review-plan" "plan") },
                outcomes := [.judged "received" .route Forms.policies],
                review := some {
                  briefs := .clerk,
                  frozen := some "freeze-request",
                  examined := some "review-plan",
                  bound := some "review-plan",
                  attempts := .clerk,
                  recorded := true } },
              brief := .start ("The candidate is frozen at {{ steps.prepare-plan-review.output.data.directory }}. Run this command. The clerk files the request, a reviewer that you do not start or brief judges it, and the command ends when the verdict is filed: ") "review" (" --request {{ steps.prepare-plan-review.output.data.directory }} review:{{ steps.prepare-plan-review.output.data.directory }} . Advance received when it has ended. The next step reads the reviewer's form policy-review in the clerk's register; you do not choose the verdict.")
            },
            .shell "review-plan" {
              json := true,
              timeout := some 120,
              env := [
                ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                ("REVIEW_ROLE", "planner"),
                ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                ("REVIEW_DIRECTORY", "{{ steps.prepare-plan-review.output.data.directory }}"),
                ("REVIEW_REQUEST_SHA", "{{ steps.prepare-plan-review.output.data.request_sha256 }}"),
                ("REVIEW_PHASE", "plan"),
                ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
              ],
              run := "set -eu\n" ++
                "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review consume \"$REVIEW_DIRECTORY\""
            },
            .branch "plan-is-accepted" (condition! "{{ steps.review-plan.output.data.verdict == 'accepted' }}") [
              .loop "publish-plan-loop" (condition! "{{ not (steps.publish-plan.output.choice == 'submitted' and steps.verify-plan-publication.output.data.verified == true) and not (steps.publish-plan.output.choice == 'repair_result' or (steps.publish-plan.output.choice == 'submitted' and steps.verify-plan-publication.output.data.repair_result == true)) }}") 5 [
                .gate "publish-plan" {
                  verdict := "publish_plan_result",
                  first := "submitted",
                  alternatives := ["repair_result"],
                  conduct := {
                    outcomes := [.shown "submitted" "verify-plan-publication",
                      .setback "repair_result"] },
                  brief := .text ("Separate authorized planner for {{ inputs.feature_directory }} ({{ inputs.domain }}). Publish only the independently accepted planning contribution at the actual owner. Preserve accepted task completion and unrelated work; do not implement the feature. Record actual published planning revision and review locator. If reviewed source changed, return repair_result for affected review.")
                },
                .branch "check-plan-publication" (condition! "{{ steps.publish-plan.output.choice == 'submitted' }}") [
                  .shell "verify-plan-publication" {
                    json := true,
                    timeout := some 120,
                    env := [
                      ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                      ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                      ("REVIEW_ROLE", "planner"),
                      ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                      ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                      ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                      ("REVIEW_DIRECTORY", "{{ steps.prepare-plan-review.output.data.directory }}"),
                      ("REVIEW_REQUEST_SHA", "{{ steps.prepare-plan-review.output.data.request_sha256 }}"),
                      ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                      ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                    ],
                    run := "set -eu\n" ++
                      "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review published \"$REVIEW_DIRECTORY\""
                  }
                ] []
              ]
            ] []
          ] []
        ] []
      ],
      .branch "planning-not-delivered" (condition! "{{ not (((steps.review-new-design.output.condition_result == false and steps.design.output.choice == 'retained') or (steps.review-new-design.output.condition_result == true and steps.review-design.output.data.verdict == 'accepted')) and ((steps.review-new-spec.output.condition_result == false and steps.specify.output.choice == 'retained') or (steps.review-new-spec.output.condition_result == true and steps.review-spec.output.data.verdict == 'accepted')) and steps.review-plan.output.data.verdict == 'accepted' and (steps.publish-plan.output.choice == 'submitted' and steps.verify-plan-publication.output.data.verified == true)) }}") [
        .halt "planning-not-delivered-failure" "Original planning obligation is not independently accepted and published" true true
      ] []
    ]
  ]
}

end OpenMath.Definitions.ResearchPlan
