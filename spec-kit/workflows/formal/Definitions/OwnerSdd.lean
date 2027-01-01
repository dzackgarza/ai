import Author

namespace OpenMath.Definitions.OwnerSdd

def workflow : Workflow := {
  id := "owner-sdd",
  name := "Autonomous Spec Kit work unit",
  version := "8.5.0",
  description := "Product design, independent design and specification review, evidence-based execution and verified delivery",
  promises := [
    {
      says := "Unless the owner authorized a plan only: after the last task the work converged, then the audit gate took `aligned`, then the delivery gate took `delivered`.",
      about := ["authorization", "converge", "audit-contribution", "deliver"],
      claim := .any (.chose "authorization" "plan_only")
        (.every (.chose "converge" "converged") [
          .chose "audit-contribution" "aligned",
          .chose "deliver" "delivered",
          .since "converge" "execute",
          .since "audit-contribution" "converge",
          .since "deliver" "audit-contribution",
          .since "observe-delivery" "deliver"])
    },
    {
      says := "A plan that was written has the answer `approve` of its review gate after its last version.",
      about := ["review-plan"],
      claim := .any (.no (.entered "prepare-plan"))
        (.all (.chose "review-plan" "approve") (.since "review-plan" "plan"))
    },
    {
      says := "The review gate of a written specification took an answer after its last version, and the answer is not `repair`.",
      about := ["review-product-design", "review-specification"],
      claim := .any (.no (.entered "product-development"))
        (.every (.no (.chose "review-specification" "repair")) [
          .since "review-specification" "specify",
          .since "review-specification" "revise-spec",
          .since "review-specification" "plan-repair"])
    },
    {
      says := "A start at the analysis went on only after the program read the filed reviews of all documents again, after the last answer at the gate of the analysis.",
      about := ["intake", "analyze"],
      claim := .any (.no (.chose "intake" "analyze")) (.since "confirm-analysis-review" "analyze")
    },
    {
      says := "A start as a defect ran its regression, and the program saw it fail, or saw the repair hold.",
      about := ["intake"],
      claim := .any (.no (.chose "intake" "bug"))
        (.since "witness-defect" "reproduce")
    }
  ],
  decided := [("analysis-loop", "analysis-not-converged")],
  inputs := [
    .required "work_unit" "Stable owning issue, feature path or authorized assignment identity",
    .optional "feature_directory",
    .optional "task_ids",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "intake_result",
    .optional "authorization_result",
    .optional "specify_result",
    .optional "revise_spec_result",
    .optional "plan_result",
    .optional "speckit_review_plan_verdict",
    .optional "checklist_result",
    .optional "tasks_result",
    .optional "analyze_result",
    .optional "repair_artifacts_result",
    .optional "analysis_not_converged_result",
    .optional "reproduce_result",
    .optional "plan_repair_result",
    .optional "frame_research_result",
    .optional "execute_result",
    .optional "unit_landed_result",
    .optional "await_decomposition_result",
    .optional "decompositions",
    .optional "converge_result",
    .optional "deliver_result",
    .optional "audit_contribution_result",
    .optional "product_ideation_result",
    .optional "interaction_design_result",
    .optional "product_design_review_result",
    .optional "specification_review_result",
    .optional "supersedes"
  ],
  steps := honestly [
    .gate "intake" {
      verdict := "intake_result",
      first := "feature",
      alternatives := ["revise", "plan", "checklist", "tasks", "analyze", "bug", "research", "design-source", "source", "diagnose"],
      conduct := {
        outcomes := [.route "feature", .route "revise", .exempted "plan", .exempted "checklist",
          .exempted "tasks", .judged "analyze" .exempt Forms.contribution,
          { choice := "bug", act := .exempt, basis := .observed "witness-defect" }, .exempted "research",
          .exempted "design-source", .exempted "source", .exempted "diagnose"],
        writes := ["request.md", "intake.json"],
        uses := ["commit-message.txt", "commit-paths.txt"] },
      brief := .text ("Work unit: {{ inputs.work_unit }}. In native-Git repositories (chat-on-steroids or speckit.nativeGit=true), stage only your own paths and write the commit message to the run directory commit-message.txt before advancing a writing stage. The native workflow commits and pushes at its declared checkpoints. Do not run git commit or git push yourself. First, before any other act, record the acceptance standard. Write the owner's messages that assign this work, from every session that holds one, word for word, to `.specify/workflows/runs/RUN_ID/request.md` (RUN_ID is this run's run_id), with the output of `git rev-parse HEAD` and of `git status --short` at this moment. Search the session records of every agent tool and every machine that the owner used for this work, and list in the file the records that you searched. Append each later message of the owner about this work, word for word, when it arrives. Never rewrite, shorten or summarize this file. The independent reviewer judges the work against it, and you state no acceptance criteria at review time. Never commit the file or copy it to an issue: before you write it, confirm with `git check-ignore` that Git excludes it, and add the run directory to `.git/info/exclude` when it does not. Read the actual authorized assignment, owning issue and discussion (if any), dependencies, constitution, existing feature artifacts, code and relevant evidence. Do not create a second issue or replace existing artifacts. Record what you observed in intake.json of this run's directory, one JSON object with exactly these keys: authorization (diagnosis: a diagnosis only, no repair; design: a bounded design or specification-only assignment; planning: planning artifacts only; implementation), defect (true for a requested repair of an observed defect or failed acceptance, even if filed as a feature issue), research (true for substantive research, proof or investigation), product_behavior (true when the assignment defines or changes product behavior; false for a bounded source or artifact-only correction), specification (missing, changed when an existing specification needs changed requirements, or current), plan (stale also when absent, or current), checklist (stale when a requirements review is needed, or current), tasks (stale also when absent, or current), evidence (the locators of what you read). The workflow computes the route from these observations and the assigned unit, and refuses any other choice. With analyze the run goes past the stages that write and review the specification, the plan and the checklist. You do not decide that these documents are current: the clerk gives your record of them to the reviewer of the analysis, and the run goes on to its tasks with that reviewer's form contribution-review on all documents. So a document that you call current and that is stale comes back as a finding; record it as stale now. An exact assigned unit ({{ inputs.feature_directory }}:{{ inputs.task_ids }}) uses its committed plan; list only the run's attributable staged paths in commit-paths.txt at every writing checkpoint, not only execute; leave both commit files absent when there are no changes of this run. Do not widen the assignment to the entire feature. For a mixed feature/defect, preserve every authorized requirement. A GitHub issue is a source of work, not a route. Reuse existing obligations and evidence. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency. Identify the contribution's actual starting revision and worktree/issue scope, including pre-existing changes; retain this evidence in the existing owning issue or workstream handoff. Inspect all applicable global, root, ancestor and nested AGENTS.md and contribution rules, the constitution and owning specifications before editing. The final review covers the complete work unit, not just its last commit. Resolve the canonical globally installed stage skills and the shared Frontier extension before proceeding. Use the shared workflow runbook's Global Frontier hooks procedure; a project-local extension copy or registry is not required. Read the owning repository rules and runbook, including the correct scope of independent reviews. If inputs.supersedes names an exhausted predecessor ({{ inputs.supersedes }}), read its request, original starting revision, evidence, and all outstanding findings. Preserve the original acceptance and starting revision in the new private request; append the current recovery baseline. Reuse valid evidence and remedy the cause of nonconvergence; the new run is not permission to weaken or replace the assignment.")
    },
    .branch "planning-routes" (condition! "{{ steps.intake.output.choice == 'feature' or steps.intake.output.choice == 'revise' or steps.intake.output.choice == 'plan' or steps.intake.output.choice == 'checklist' or steps.intake.output.choice == 'tasks' or steps.intake.output.choice == 'analyze' }}") [
      .gate "authorization" {
        verdict := "authorization_result",
        first := "implement",
        alternatives := ["plan_only"],
        conduct := {
          outcomes := [.authorised "implement", .route "plan_only"],
          uses := ["request.md"] },
        brief := .text ("Work unit: {{ inputs.work_unit }}. Route: {{ steps.intake.output.choice }}. The route names the earliest planning artifact to produce. Record now what the authorized assignment permits, from the owner's messages in request.md and the owning issue. Select implement when the assignment authorizes implementation of the feature or of the assigned task scope. Select plan_only when the assignment asks for planning artifacts (specification, plan, requirements checklist, tasks, analysis) and authorizes no implementation. A plan_only run ends when its planning artifacts are reviewed, committed and pushed; it does not enter execution. A later assignment that authorizes implementation of the accepted plan starts its own run and goes to execution with no further approval. A complete plan is not an authorization to implement it.")
      }
    ] [],
    .branch "defect-first" (condition! "{{ steps.intake.output.choice == 'bug' }}") [
      .loop "reproduce-loop" (condition! "{{ steps.reproduce.output.choice == 'prepare_focused' }}") 1000 [
        .gate "reproduce" {
          verdict := "reproduce_result",
          first := "red_verified",
          alternatives := ["red_committed", "already_fixed", "prepare_focused"],
          conduct := {
            outcomes := [.shown "red_verified" "witness-defect", .shown "red_committed" "witness-defect",
              .shown "already_fixed" "witness-defect", .route "prepare_focused"],
            uses := ["commit-message.txt"] },
          brief := .text ("Work unit: {{ inputs.work_unit }}. Reproduce the actual reported defect against the unfixed implementation through its real affected boundary. Write or identify the same meaningful failing regression, run it, verify the intended failure. In a repository using native Git stages, stage the red proof and select red_verified; the workflow commits it before correction. Otherwise commit the red proof BEFORE correction and select red_committed. Write the one command that runs the test as a line of its own in the message of the commit that brings the test (commit-message.txt in the run directory, or your own red commit): `Regression: COMMAND`. The program runs this command now, and it must fail; it runs the same command when you say that the whole work is executed, and it must succeed then. A test that is committed already is used when its commit has that line. For an already repaired report, verify historical reproduction and current passing behavior or equivalent decisive evidence; never manufacture a red failure. Write the line `Regression: COMMAND` in commit-message.txt for it too: at already_fixed the program runs this command, and it must succeed. If not reproduced, continue investigating; do not move on merely because a test is green. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency. When the focused test needs a prepared environment in this checkout (locked dependencies or a built target), select prepare_focused: the graph runs the repository's private recipe _prepare-test from the justfile at HEAD and returns to this gate before any commit. Do not run private recipes yourself. Failed preparation stops at prepare-focused-reproduce; inspect focused-preparation.jsonl in the run directory, correct the cause and run speckit-flow resume RUN_ID. Preparation is not a red result.")
        },
        .branch "prepare-if-requested-reproduce" (condition! "{{ steps.reproduce.output.choice == 'prepare_focused' }}") [
          .shell "prepare-focused-reproduce" {
            json := true,
            timeout := some 310,
            env := [
              ("SPECKIT_PREPARE_RUN", "{{ context.run_id }}")
            ],
            run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage prepare-focused"
          }
        ] []
      ],
      .branch "reproduce-not-settled" (condition! "{{ steps.reproduce.output.choice == 'prepare_focused' }}") [
        .halt "reproduce-not-complete-failure" "The last pass still asked for a prepared environment; the defect is neither reproduced nor shown to be repaired" false true
      ] [],
      .shell "witness-defect" {
        json := true,
        timeout := some 1800,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe defect"
      },
      .branch "git-after-reproduce" (condition! "{{ steps.reproduce.output.choice == 'red_verified' }}") [
        .shell "git-commit-reproduce" {
          json := true,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-commit-reproduce")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
        },
        .shell "git-push-reproduce" {
          json := true,
          timeout := some 3600,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-push-reproduce")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
        }
      ] []
    ] [],
    .branch "product-development" (condition! "{{ steps.intake.output.choice == 'feature' or steps.intake.output.choice == 'revise' or steps.intake.output.choice == 'plan' or steps.intake.output.choice == 'checklist' or steps.intake.output.choice == 'tasks' or steps.intake.output.choice == 'analyze' or steps.intake.output.choice == 'design-source' or steps.intake.output.choice == 'bug' }}") [
      .loop "design-specification-loop" (condition! "{{ (steps.review-product-design.output.choice != 'accepted' and steps.review-product-design.output.choice != 'not_converged') or (steps.review-specification.output.choice != 'aligned' and steps.review-specification.output.choice != 'aligned_replan' and steps.review-specification.output.choice != 'not_converged') }}") 5 [
        .gate "product-ideation" {
          verdict := "product_ideation_result",
          first := "framed",
          conduct := {
            outcomes := [.noted "framed" "observe-framed" ["product-design.md"]],
            writes := ["product-design.md"],
            uses := ["request.md"] },
          brief := .text ("Work unit: {{ inputs.work_unit }}. A program asks the questions of the product design one at a time and holds their order. Run speckit-flow product show RUN_ID (RUN_ID is this run's run_id) to read the question that is due and the form of its answer. Do the reading that the question names, in the product, the repository and the owner's systems themselves, then file the answer with speckit-flow product answer RUN_ID, which reads it as JSON from standard input. The program compares each quotation with request.md of the run. It refuses an answer that the request or an earlier answer does not allow, and says why: correct the answer. It then prints the next question. To change an earlier answer, file the new answer to its question in the same way. The program keeps each later answer that still fits and asks again for each that does not. The program keeps your answers and writes product-design.md in the private run directory from them. Do not edit that file. Find each fact yourself: do not ask the owner for what a file, a command or the product shows. Use known-solution-first and, for interfaces, the applicable design skills for the reading. Choose no screen, control or mechanism at this gate. On a return from a review, file a new answer to each question that a finding concerns. No functional requirements yet; no implementation. When the owner is in the session, report the paragraph of the product and the lines of the requirements in chat in plain words and do not wait for an answer. Advance framed when the program says that the product is stated. A step of the run then reads the record.")
        },
        .branch "framed-design" (condition! "{{ steps.product-ideation.output.choice == 'framed' }}") [
          .shell "observe-framed" {
            json := true,
            env := [("SPECKIT_GIT_RUN", "{{ context.run_id }}")],
            run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe framed"
          }
        ] [],
        .gate "interaction-design" {
          verdict := "interaction_design_result",
          first := "proposed",
          conduct := {
            outcomes := [.noted "proposed" "observe-proposed" ["product-design.md"]],
            writes := ["product-design.md"],
            uses := ["request.md"] },
          brief := .text ("Work unit: {{ inputs.work_unit }}. Continue with the same program: speckit-flow product show RUN_ID (RUN_ID is this run's run_id) prints the question that is due, and speckit-flow product answer RUN_ID files its answer, read as JSON from standard input. The program compares each answer with request.md of the run and with the earlier answers. The questions of this gate ask for what the user already knows, for whole models of the product before single controls, for three situations walked through with actual items of the owner, for the reasons why the owner would stop using the product after one week, for what only the owner can decide, and for the choice. A departure from convention must solve a demonstrated problem or an explicit owner constraint; implementation convenience, existing broken behavior and a well-documented assumption are not justification. When an answer shows that an earlier one is wrong, file a new answer to that question: do not defend it. Use reviewer findings on a return in the same way. The program keeps your answers and writes product-design.md in the private run directory from them. Do not edit that file. No implementation or normative spec yet. When the owner is in the session, report the selected model in chat in a few plain lines and do not wait for an answer. Advance proposed when the program says that each question has its answer. A step of the run then reads the record.")
        },
        .branch "proposed-design" (condition! "{{ steps.interaction-design.output.choice == 'proposed' }}") [
          .shell "observe-proposed" {
            json := true,
            env := [("SPECKIT_GIT_RUN", "{{ context.run_id }}")],
            run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe proposed"
          }
        ] [],
        .gate "review-product-design" {
          verdict := "product_design_review_result",
          first := "accepted",
          alternatives := ["redesign", "not_converged"],
          conduct := {
            judges := some { of := ["product-ideation", "interaction-design"] },
            outcomes := [.judged "accepted" .approval Forms.contribution, .setback "redesign",
              .judged "not_converged" .overrule Forms.contribution],
            uses := ["product-design.md"],
            review := some {
              briefs := .clerk,
              examined := some "confirm-design-review",
              bound := some "confirm-design-review",
              attempts := .clerk,
              recorded := true } },
          brief := .text ("Work unit: {{ inputs.work_unit }}. Request the review of product-design.md with speckit-flow review RUN_ID (RUN_ID is this run's run_id). The program computes the subject from this run, the clerk files the request and signs it, and a reviewer that you do not brief reads the design, the published authority and the repository. The command waits and prints the filed answer; run it again when your shell stops first. Select accepted only when the reviewer's form contribution-review is filed as aligned: the program reads the register and refuses the word otherwise. Select redesign for an adverse review or for any gap that you know yourself; it needs no review and is as acceptable as accepted. Then correct the holding findings, or answer a wrong finding with the text or the evidence that settles it. A changed product-design.md takes a new review, which sees the earlier ones; when the design did not change after the review that accepted it, submit accepted again. The rules of Review findings in ~/ai/spec-kit/workflows/README.md govern this gate. Correct a debt finding now when a short edit closes it, and leave each other one in the filed review; it needs no list of yours. When the third finished review of this run still has a holding finding, request no fourth and submit not_converged; the program counts the filed reviews. You do not decide the open findings: the clerk puts each of them to the reviewer of the later analysis and of the finished contribution, who accepts the work only when a file shows the correction or shows that the finding was wrong. So correct in place what you can, and record a decision that only the owner can make at the owning issue. Use the explicit dependency block only when the clerk or its reviewer cannot be reached.")
        },
        .branch "formalize-reviewed-design" (condition! "{{ steps.review-product-design.output.choice == 'accepted' or steps.review-product-design.output.choice == 'not_converged' }}") [
          .branch "new-spec" (condition! "{{ steps.intake.output.choice == 'feature' }}") [
            .gate "specify" {
              verdict := "specify_result",
              first := "specified",
              conduct := { outcomes := [.shown "specified" "git-commit-specify"] },
              brief := .text ("Work unit: {{ inputs.work_unit }}. Use speckit-flow planning spec show RUN_ID as you write. File each answer on stdin with speckit-flow planning spec answer RUN_ID before requesting review. Formalize the independently accepted product design and original request using speckit-specify. Preserve the owning issue. On a repair pass amend the same feature in place, not a second feature. Persist the design rationale, concrete user journeys and cited prior-art decisions in the governing specification; do not introduce new material product behavior that the accepted design did not establish. Use the exact request, not the work-unit identifier as the feature description. Resolve ambiguity autonomously, check requirements, and persist the spec. No mandatory interactive clarify stage. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency. The specification is complete only when an implementer can build and test each user story without a decision that the specification does not state. Run the coverage scan of speckit-clarify over every category of its taxonomy, with no questions: answer each Partial or Missing category from evidence and write the answer in the specification. For each story with an interface, state each screen, its elements, their arrangement and each of its states. A rule that points to an external source (another program, a standard, a document) is not an answer: state the content in the specification and cite the source file or section at a fixed revision. Write each decision that you make in the specification, as a requirement or as a labelled default. Trace each feature to a real journey. Model real source types and responsibilities before code. Start with the minimal architecture and UI skeleton, then the happy path and observed blockers with current data. Defer tuning and rare cases. Remove unsupported obligations. A binding performance figure needs a cited measurement or publication under comparable conditions. Preserve explicit owner constraints as such (runbook, Constitution defaults, Order of development).")
            },
            .branch "git-after-specify" (condition! "{{ steps.specify.output.choice == 'specified' }}") [
              .shell "git-commit-specify" {
                json := true,
                env := [
                  ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                  ("SPECKIT_GIT_STEP", "git-commit-specify")
                ],
                run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
              },
              .shell "git-push-specify" {
                json := true,
                timeout := some 3600,
                env := [
                  ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                  ("SPECKIT_GIT_STEP", "git-push-specify")
                ],
                run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
              }
            ] []
          ] [],
          .branch "revise-existing-spec" (condition! "{{ steps.intake.output.choice == 'revise' or steps.intake.output.choice == 'plan' or steps.intake.output.choice == 'checklist' or steps.intake.output.choice == 'tasks' or steps.intake.output.choice == 'analyze' or steps.intake.output.choice == 'design-source' }}") [
            .gate "revise-spec" {
              verdict := "revise_spec_result",
              first := "revised",
              alternatives := ["retained"],
              conduct := {
                outcomes := [.shown "revised" "git-commit-revise-spec", .shown "retained" "observe-retained-spec"] },
              brief := .text ("Work unit: {{ inputs.work_unit }}. Use speckit-flow planning spec show RUN_ID as you write. File each answer on stdin with speckit-flow planning spec answer RUN_ID before requesting review. Compare the actual governing specification with the original request and independently accepted product design. Revise it in place wherever behavior or rationale is wrong, absent or stale, even on a plan/checklist/tasks/analyze continuation. For design-source, create or revise only the explicitly authorized artifact; do not authorize implementation. Preserve the approved rationale, concrete user journeys and prior-art citations at the existing owner. Do not introduce material product decisions beyond the accepted design. Submit retained only when an existing specification already preserves the approved design and rationale; otherwise submit revised. Correct obsolete governing rules when the owner-authorized design changes them; do not preserve the wrong behavior merely because an earlier specification mandated it. Retain compatible obligations, task identities and prior evidence; invalidate only affected downstream assertions. Do not generate a second feature or erase the existing work. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency. The specification is complete only when an implementer can build and test each user story without a decision that the specification does not state. Run the coverage scan of speckit-clarify over every category of its taxonomy, with no questions: answer each Partial or Missing category from evidence and write the answer in the specification. For each story with an interface, state each screen, its elements, their arrangement and each of its states. A rule that points to an external source (another program, a standard, a document) is not an answer: state the content in the specification and cite the source file or section at a fixed revision. Write each decision that you make in the specification, as a requirement or as a labelled default. Trace each feature to a real journey. Model real source types and responsibilities before code. Start with the minimal architecture and UI skeleton, then the happy path and observed blockers with current data. Defer tuning and rare cases. Remove unsupported obligations. A binding performance figure needs a cited measurement or publication under comparable conditions. Preserve explicit owner constraints as such (runbook, Constitution defaults, Order of development).")
            },
            .branch "retained-spec" (condition! "{{ steps.revise-spec.output.choice == 'retained' }}") [
              .shell "observe-retained-spec" {
                json := true,
                env := [("SPECKIT_GIT_RUN", "{{ context.run_id }}")],
                run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe retained spec"
              }
            ] [],
            .branch "git-after-revise-spec" (condition! "{{ steps.revise-spec.output.choice == 'revised' }}") [
              .shell "git-commit-revise-spec" {
                json := true,
                env := [
                  ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                  ("SPECKIT_GIT_STEP", "git-commit-revise-spec")
                ],
                run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
              },
              .shell "git-push-revise-spec" {
                json := true,
                timeout := some 3600,
                env := [
                  ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                  ("SPECKIT_GIT_STEP", "git-push-revise-spec")
                ],
                run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
              }
            ] []
          ] [],
          .branch "repair-contract" (condition! "{{ steps.intake.output.choice == 'bug' }}") [
            .gate "plan-repair" {
              verdict := "plan_repair_result",
              first := "planned",
              conduct := { outcomes := [.shown "planned" "git-commit-plan-repair"] },
              brief := .text ("Work unit: {{ inputs.work_unit }}. Use the reproduced failure, actual root cause and independently accepted design to establish the focused repair and acceptance plan in the existing owning issue/feature. Correct any existing specification that mandates the observed faulty behavior; retain the approved design reasoning and evidence at that owner. If the red regression encoded the wrong expected interaction, correct and verify the meaningful red proof against the accepted behavior before any production fix. Preserve the real regression and all authorized requirements; use existing valid plan/tasks if any. No artificial new feature specification. If the repair is already present, plan verification rather than an unnecessary correction. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency.")
            },
            .branch "git-after-plan-repair" (condition! "{{ steps.plan-repair.output.choice == 'planned' }}") [
              .shell "git-commit-plan-repair" {
                json := true,
                env := [
                  ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                  ("SPECKIT_GIT_STEP", "git-commit-plan-repair")
                ],
                run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
              },
              .shell "git-push-plan-repair" {
                json := true,
                timeout := some 3600,
                env := [
                  ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                  ("SPECKIT_GIT_STEP", "git-push-plan-repair")
                ],
                run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
              }
            ] []
          ] [],
          .gate "review-specification" {
            verdict := "specification_review_result",
            first := "aligned",
            alternatives := ["aligned_replan", "repair", "not_converged"],
            conduct := {
              judges := some { of := ["specify", "revise-spec", "plan-repair"] },
              outcomes := [.judged "aligned" .approval Forms.contribution, .judged "aligned_replan" .approval Forms.contribution,
                .setback "repair", .judged "not_converged" .overrule Forms.contribution],
              uses := ["product-design.md"],
              review := some {
                briefs := .clerk,
                examined := some "confirm-specification-review",
                bound := some "confirm-specification-review",
                attempts := .clerk,
                recorded := true } },
            brief := .text ("Work unit: {{ inputs.work_unit }}. Request the review with speckit-flow review RUN_ID (RUN_ID is this run's run_id). The program computes the subject from this run, the clerk files the request and signs it, and a reviewer that you do not brief reads product-design.md and the documents of the feature, the published authority and the repository as it was before this run. The command waits and prints the filed answer; run it again when your shell stops first. Select aligned or aligned_replan only when the reviewer's form contribution-review is filed as aligned: the program reads the register and refuses the word otherwise. Select repair for an adverse review or for any gap that you know yourself; it needs no review and is as acceptable as aligned. Then correct the holding findings, or answer a wrong finding with the text or the evidence that settles it. A changed document takes a new review, which sees the earlier ones. The rules of Review findings in ~/ai/spec-kit/workflows/README.md govern this gate. Select aligned_replan instead of aligned when the specification is sound but the existing plan, tasks or acceptance are stale because governing behavior changed during this run; it forces downstream replanning, also for resumed routes. Correct a debt finding now when a short edit closes it, and leave each other one in the filed review; it needs no list of yours. When the third finished review of this run still has a holding finding, request no fourth and submit not_converged; the program counts the filed reviews. You do not decide the open findings: the clerk puts each of them to the reviewer of the later analysis and of the finished contribution, who accepts the work only when a file shows the correction or shows that the finding was wrong. So correct in place what you can, and record a decision that only the owner can make at the owning issue. Stage the documents that you corrected and give their commit message first, as Native Git checkpoints in ~/ai/spec-kit/workflows/README.md describes: the next step commits them, and the run stands still while HEAD lacks the reviewed text. Do not advance to planning or implementation on repair. Use the explicit dependency block only when the clerk or its reviewer cannot be reached.")
          }
        ] []
      ],
      .branch "design-not-complete" (condition! "{{ (steps.review-product-design.output.choice != 'accepted' and steps.review-product-design.output.choice != 'not_converged') or (steps.review-specification.output.choice != 'aligned' and steps.review-specification.output.choice != 'aligned_replan' and steps.review-specification.output.choice != 'not_converged') }}") [
        .halt "design-not-complete-failure" "Product design or specification review did not converge; no planning or implementation is authorized" false true
      ] [],
      .branch "git-after-specification-corrections" (condition! "{{ steps.review-specification.output.choice == 'not_converged' }}") [
        .shell "git-commit-specification-corrections" {
          json := true,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-commit-specification-corrections")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
        },
        .shell "git-push-specification-corrections" {
          json := true,
          timeout := some 3600,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-push-specification-corrections")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
        }
      ] [],
      .shell "confirm-design-review" {
        json := true,
        timeout := some 300,
        env := [("SPECKIT_GIT_RUN", "{{ context.run_id }}")],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe reviewed review-product-design"
      },
      .shell "confirm-specification-review" {
        json := true,
        timeout := some 300,
        env := [("SPECKIT_GIT_RUN", "{{ context.run_id }}")],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe reviewed review-specification"
      }
    ] [],
    .branch "prepare-plan" (condition! "{{ steps.intake.output.choice == 'feature' or steps.intake.output.choice == 'revise' or steps.intake.output.choice == 'plan' or steps.intake.output.choice == 'checklist' or steps.intake.output.choice == 'tasks' or ((steps.intake.output.choice == 'feature' or steps.intake.output.choice == 'revise' or steps.intake.output.choice == 'plan' or steps.intake.output.choice == 'checklist' or steps.intake.output.choice == 'tasks' or steps.intake.output.choice == 'analyze') and steps.review-specification.output.choice == 'aligned_replan') }}") [
      .loop "plan-review-loop" (condition! "{{ steps.review-plan.output.choice == 'repair' }}") 3 [
        .gate "plan" {
          verdict := "plan_result",
          first := "planned",
          alternatives := ["retained"],
          conduct := { outcomes := [.shown "planned" "git-commit-plan", .shown "retained" "observe-retained-plan"] },
          brief := .text ("Work unit: {{ inputs.work_unit }}. Execute speckit-plan and required hooks against the actual specification. For new and retained plans run speckit-flow planning show RUN_ID. Write the evidence in the feature documents as each question comes up. File the displayed form as JSON on standard input to speckit-flow planning answer RUN_ID. Use speckit-flow planning revise RUN_ID QUESTION to reopen an earlier answer and its dependents. Finish the audit before advancing. Plan review checks the answers against the current documents. Reuse valid existing research and plan portions, repair missing or stale obligations. Apply the necessity and cost standard in Review findings to architectural choices: compare against the simplest supported design, justify added mechanisms by actual shortfalls or binding constraints, and do not make an optional optimization a prerequisite for a sufficient baseline. Check each proposed unit and its acceptance against the repository's actual execution order as directed in the runbook's Execution order check. Correct ordering defects at their source on repair. Finish all planning now: write each specification, interface and milestone that the work needs in every repository of the owner, and leave no decision and no planning task for implementation (runbook, Constitution defaults, Complete planning). Persist the plan. For an unchanged valid plan with no pending edits, submit retained. Otherwise stage the plan and submit planned. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency. Before planning, execute the global before_plan hook by reading and applying the shared Frontier Simplify extension at ~/ai/spec-kit/extensions/frontier-simplify/commands/speckit.frontier-simplify.plan.md. Use its actual instructions in the current agent, even if the project has no local extensions registry. Reuse the result for unchanged relevant inputs if a native local registration already executed it. Trace each feature to a real journey. Model real source types and responsibilities before code. Start with the minimal architecture and UI skeleton, then the happy path and observed blockers with current data. Defer tuning and rare cases. Remove unsupported obligations. A binding performance figure needs a cited measurement or publication under comparable conditions. Preserve explicit owner constraints as such (runbook, Constitution defaults, Order of development).")
        },
        .gate "review-plan" {
          verdict := "speckit_review_plan_verdict",
          first := "approve",
          alternatives := ["repair"],
          conduct := {
            judges := some { of := ["plan"] },
            outcomes := [.judged "approve" .approval Forms.contribution, .setback "repair"],
            uses := ["product-design.md"],
            review := some {
              briefs := .clerk,
              examined := some "confirm-plan-review",
              bound := some "confirm-plan-review",
              attempts := .clerk,
              recorded := true } },
          brief := .text ("Request the review with speckit-flow review RUN_ID (RUN_ID is this run's run_id). The program computes the subject from this run, the clerk files the request and signs it, and a reviewer that you do not brief reads product-design.md where the run has one, the plan and the documents of its feature, the published authority and the repository as it was before this run. The command waits and prints the filed answer; run it again when your shell stops first. Select approve only when the reviewer's form contribution-review is filed as aligned: the program reads the register and refuses the word otherwise. Select repair for an adverse review or for any gap that you know yourself; it needs no review and is as acceptable as approve. Then correct the holding findings, or answer a wrong finding with the text or the evidence that settles it. A changed document takes a new review, which sees the earlier ones. The rules of Review findings in ~/ai/spec-kit/workflows/README.md govern this gate. On the third repair, record the owners under Review findings. Task generation requires approval.")
        }
      ],
      .branch "plan-not-approved" (condition! "{{ steps.review-plan.output.choice != 'approve' }}") [
        .halt "planning-not-delivered-failure" "The plan lacks independent approval. Correct the planning findings before generating tasks." true true
      ] [],
      .branch "git-after-plan" (condition! "{{ steps.plan.output.choice == 'planned' or steps.plan.output.choice == 'retained' }}") [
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
        }
      ] [],
      .shell "confirm-plan-review" {
        json := true,
        timeout := some 300,
        env := [("SPECKIT_GIT_RUN", "{{ context.run_id }}")],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe reviewed review-plan"
      },
      .branch "retained-plan" (condition! "{{ steps.plan.output.choice == 'retained' }}") [
        .shell "observe-retained-plan" {
          json := true,
          env := [("SPECKIT_GIT_RUN", "{{ context.run_id }}")],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe retained plan"
        }
      ] []
    ] [],
    .branch "review-requirements" (condition! "{{ steps.intake.output.choice == 'feature' or steps.intake.output.choice == 'revise' or steps.intake.output.choice == 'plan' or steps.intake.output.choice == 'checklist' or ((steps.intake.output.choice == 'feature' or steps.intake.output.choice == 'revise' or steps.intake.output.choice == 'plan' or steps.intake.output.choice == 'checklist' or steps.intake.output.choice == 'tasks' or steps.intake.output.choice == 'analyze') and steps.review-specification.output.choice == 'aligned_replan') }}") [
      .gate "checklist" {
        verdict := "checklist_result",
        first := "checked",
        conduct := { outcomes := [.shown "checked" "git-commit-checklist"] },
        brief := .text ("Work unit: {{ inputs.work_unit }}. Review the existing requirements checklist with speckit-checklist; generate only missing required review artifacts. Fix actual deficiencies at their source; verify the checks rather than marking them complete. No interactive questions or approval gates. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency.")
      },
      .branch "git-after-checklist" (condition! "{{ steps.checklist.output.choice == 'checked' }}") [
        .shell "git-commit-checklist" {
          json := true,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-commit-checklist")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
        },
        .shell "git-push-checklist" {
          json := true,
          timeout := some 3600,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-push-checklist")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
        }
      ] []
    ] [],
    .branch "prepare-tasks" (condition! "{{ steps.intake.output.choice == 'feature' or steps.intake.output.choice == 'revise' or steps.intake.output.choice == 'plan' or steps.intake.output.choice == 'checklist' or steps.intake.output.choice == 'tasks' or ((steps.intake.output.choice == 'feature' or steps.intake.output.choice == 'revise' or steps.intake.output.choice == 'plan' or steps.intake.output.choice == 'checklist' or steps.intake.output.choice == 'tasks' or steps.intake.output.choice == 'analyze') and steps.review-specification.output.choice == 'aligned_replan') }}") [
      .gate "tasks" {
        verdict := "tasks_result",
        first := "tasked",
        conduct := { outcomes := [.shown "tasked" "git-commit-tasks"] },
        brief := .text ("Work unit: {{ inputs.work_unit }}. Use speckit-flow planning tasks show RUN_ID as you write. File each answer on stdin with speckit-flow planning tasks answer RUN_ID before requesting review. Execute speckit-tasks to complete or revise the existing ordered task list, retaining stable task IDs and verified progress. Apply the Execution order check in the runbook. Use the itree v1 records in Native Git checkpoints. Declare each prerequisite, including qualified references to other local features, and give roots an empty list. Preserve all acceptance obligations. When the work unit is not the feature directory, write its repository-relative directory to feature in this run before advancing. Write each committable unit as a heading `### Unit <n>: <task IDs>`, then a line `Paths: <path or glob>, ...` that names what the unit changes, then the unit's task checkboxes. Put each unit below its milestone heading `## Milestone <version>.<n>: <name>` with its Deliverable, Inspect and Acceptance lines, and give each unit a `Budget: <hours>h` line; the commit of a new task list refuses a list without them (runbook, Native Git checkpoints). The commit step of a unit runs the commands that its acceptances show in ```console blocks, in one shell for each block, and compares the lines shown below a command: ... stands for any text, <n> for a number, and a command with nothing shown must exit 0. It runs them before the commit, so no command reads HEAD. Where the planned focused selector needs a separate build or dependency preparation, declare its exact Focused preparation recipe in the unit before implementation (runbook, Focused feedback and evidence reuse). Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency. After producing the tasks, execute the global after_tasks hook from the shared Frontier Simplify extension at ~/ai/spec-kit/extensions/frontier-simplify/commands/speckit.frontier-simplify.plan.md. Apply the result before advancing; do not duplicate an already executed hook for unchanged relevant inputs. Trace each feature to a real journey. Model real source types and responsibilities before code. Start with the minimal architecture and UI skeleton, then the happy path and observed blockers with current data. Defer tuning and rare cases. Remove unsupported obligations. A binding performance figure needs a cited measurement or publication under comparable conditions. Preserve explicit owner constraints as such (runbook, Constitution defaults, Order of development).")
      },
      .branch "git-after-tasks" (condition! "{{ steps.tasks.output.choice == 'tasked' }}") [
        .shell "git-commit-tasks" {
          json := true,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-commit-tasks")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
        },
        .shell "git-push-tasks" {
          json := true,
          timeout := some 3600,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-push-tasks")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
        }
      ] []
    ] [],
    .branch "feature-analysis" (condition! "{{ steps.intake.output.choice == 'feature' or steps.intake.output.choice == 'revise' or steps.intake.output.choice == 'plan' or steps.intake.output.choice == 'checklist' or steps.intake.output.choice == 'tasks' or steps.intake.output.choice == 'analyze' }}") [
      .loop "analysis-loop" (condition! "{{ steps.analyze.output.choice == 'repair' }}") 3 [
        .gate "analyze" {
          verdict := "analyze_result",
          first := "consistent",
          alternatives := ["repair"],
          conduct := {
            judges := some { of := ["specify", "revise-spec", "plan", "checklist", "tasks", "repair-artifacts"] },
            outcomes := [.judged "consistent" .approval Forms.contribution, .setback "repair"],
            uses := ["product-design.md"],
            review := some {
              briefs := .clerk,
              examined := some "confirm-analysis-review",
              bound := some "confirm-analysis-review",
              attempts := .clerk,
              recorded := true } },
          brief := .text ("Work unit: {{ inputs.work_unit }}. If the work unit is not a feature path, record its repository-relative directory in the feature file in this run. You wrote these artifacts, so you do not analyze them. Request the review with speckit-flow review RUN_ID (RUN_ID is this run's run_id). The program computes the subject from this run, the clerk files the request and signs it, and a reviewer that you do not brief reads product-design.md where the run has one, all documents of the feature with their task list, the published authority and the repository as it was before this run. The command waits and prints the filed answer; run it again when your shell stops first. Select consistent only when the reviewer's form contribution-review is filed as aligned: the program reads the register and refuses the word otherwise. Select repair for an adverse review or for any gap that you know yourself; it needs no review and is as acceptable as consistent. Then correct the holding findings, or answer a wrong finding with the text or the evidence that settles it; remove unnecessary machinery while preserving the original requirements. A changed document takes a new review, which sees the earlier ones. Correct a finding that does not hold when a short edit closes it before you select repair; leave each other one in the filed review; it needs no list of yours. A finding that only the owner can decide goes to the owning issue. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency.")
        },
        .branch "repair-if-needed" (condition! "{{ steps.analyze.output.choice == 'repair' }}") [
          .gate "repair-artifacts" {
            verdict := "repair_artifacts_result",
            first := "repaired",
            conduct := { outcomes := [.shown "repaired" "git-commit-repair-artifacts"] },
            brief := .text ("Work unit: {{ inputs.work_unit }}. Correct the CRITICAL and HIGH findings that hold the loop open in their owning artifacts without reducing scope or erasing completed evidence. Apply the necessity and cost standard in Review findings; remove unnecessary obligations or machinery rather than adding complexity to satisfy an unsupported premise. If the artifact already satisfies the actual requirement, retain the independent evidence with the existing repair evidence and submit repaired without a needless edit. The next analysis checks the repair and decides whether to withdraw the finding. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency.")
          },
          .branch "git-after-repair-artifacts" (condition! "{{ steps.repair-artifacts.output.choice == 'repaired' }}") [
            .shell "git-commit-repair-artifacts" {
              json := true,
              env := [
                ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                ("SPECKIT_GIT_STEP", "git-commit-repair-artifacts")
              ],
              run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
            },
            .shell "git-push-repair-artifacts" {
              json := true,
              timeout := some 3600,
              env := [
                ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                ("SPECKIT_GIT_STEP", "git-push-repair-artifacts")
              ],
              run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
            }
          ] []
        ] []
      ],
      .branch "analysis-not-complete" (condition! "{{ steps.analyze.output.choice != 'consistent' }}") [
        .gate "analysis-not-converged" {
          verdict := "analysis_not_converged_result",
          first := "continue",
          conduct := {
            outcomes := [.judged "continue" .overrule Forms.contribution] },
          brief := .text ("Work unit: {{ inputs.work_unit }}. You selected repair three times. The program accepts continue when the reviewer's form contribution-review for the present documents is filed as aligned, or when the register holds three finished reviews of this kind for the run; request the next one with speckit-flow review RUN_ID (RUN_ID is this run's run_id). You do not decide the open findings: the clerk puts each of them to the reviewer of the finished contribution, who accepts the work only when a file shows the correction or shows that the finding was wrong. So correct each one in place or give it an open task of the task list, and record a decision that only the owner can make at the owning issue. Correct any impossible order in planning before continuing. Stage the documents that you corrected and give their commit message first, as Native Git checkpoints in ~/ai/spec-kit/workflows/README.md describes: the next step commits them, and the run stands still while HEAD lacks the reviewed text. A run with plan_only has no such later reviewer, so there the program accepts continue only with an aligned review; request it again after the correction, as often as needed, or end the run as not complete with speckit-flow block. Use speckit-flow block only for an unmet external dependency.")
        },
        .shell "git-commit-analysis-corrections" {
          json := true,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-commit-analysis-corrections")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
        },
        .shell "git-push-analysis-corrections" {
          json := true,
          timeout := some 3600,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-push-analysis-corrections")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
        }
      ] [],
      .shell "confirm-analysis-review" {
        json := true,
        timeout := some 300,
        env := [("SPECKIT_GIT_RUN", "{{ context.run_id }}")],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe reviewed analyze"
      },
      .shell "validate-tasks" {
        json := true,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage validate-tasks accepted"
      }
    ] [],
    .branch "research-framing" (condition! "{{ steps.intake.output.choice == 'research' }}") [
      .gate "frame-research" {
        verdict := "frame_research_result",
        first := "framed",
        conduct := { outcomes := [.claim "framed"] },
        brief := .text ("Work unit: {{ inputs.work_unit }}. Establish the actual research question, precise definitions, existing results, source-first method and proof/verification obligations. Reuse existing research notes and issue; no artificial software user stories. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency.")
      }
    ] [],
    .branch "implementation-authorized" (condition! "{{ steps.authorization.output.choice != 'plan_only' }}") [
      .loop "delivery-loop" (condition! "{{ steps.converge.output.choice != 'converged' or steps.audit-contribution.output.choice != 'aligned' or steps.deliver.output.choice != 'delivered' }}") 10 [
        .loop "task-loop" (condition! "{{ steps.execute.output.choice == 'prepare_focused' or steps.execute.output.choice == 'task_done' or (steps.execute.output.choice == 'task_too_large' and steps.await-decomposition.output.choice == 'decomposed') }}") 1000 [
          .shell "guard-commission-execute" {
            json := true,
            timeout := some 120,
            env := [
              ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
              ("SPECKIT_GIT_STEP", "guard-commission-execute")
            ],
            run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage guard-commission"
          },
          .gate "execute" {
            verdict := "execute_result",
            first := "prepare_focused",
            alternatives := ["task_done", "executed", "task_too_large"],
            guarded := true,
            conduct := {
              outcomes := [.route "prepare_focused", .shown "task_done" "git-commit-execute",
                .shown "executed" "observe-finished",
                .setback "task_too_large"],
              writes := ["too-large-TASKS.md", "too-large-unit.md"],
              uses := ["commit-paths.txt", "commit-message.txt"] },
            brief := .text ("Work unit: {{ inputs.work_unit }}. Route: {{ steps.intake.output.choice }}. This gate lands one committable unit per pass. The workflow commits each unit before the next begins. For a planned milestone it pushes to main when all units of the milestone are complete. Until then, unpublished_unit identifies the remaining units and where the workflow kept the commit. For feature/revise/plan/checklist/tasks/analyze, the unit is the exact ready unit of an assigned task scope ({{ inputs.task_ids }}), or otherwise the first ready unit in the assigned feature under the checked itree prerequisites. It is one task or the tasks that planning grouped into one commit. Before the first edit, run speckit-flow bind RUN_ID; it prints the bound unit, its tasks and its paths. If none is ready, use the reported prerequisites to coordinate with their planning or implementation owner. Never switch features or claim completion. Execute speckit-implement on that unit only, with required hooks; repair any real checklist deficiencies that the unit meets. Do not reorder, merge, split, skip or re-scope units, and do not change a unit's acceptance. Stage the unit's changes and its task checkboxes, list the files of the unit one per line in commit-paths.txt in the run directory, and write its commit message to commit-message.txt there; the commit holds the listed files, tasks.md and the timing records that the checkpoint publishes. Do not commit, push, or run builds or suites: the commit step first runs the commands that the unit's acceptance shows in its console blocks and compares their output with the lines of the plan, and the hooks run the checks of the repository. Select task_done when incomplete units of this run's assignment remain after this one and executed when this unit completes the assigned work. An exact task assignment does not own the entire feature. The other routes have no task list: their whole authorized work is one unit, and its result is executed. When a decomposition of that whole unit has created a task list ({{ inputs.feature_directory }}:{{ inputs.task_ids }}), the run binds and lands the units of that task scope as above. When the commit or push step of the workflow fails, the run stops at that step: read the complete log, correct the same unit, stage the correction, and run speckit-flow resume RUN_ID, which runs the step again. Do not begin another unit, and do not weaken or bypass the check. A unit is too large when its declared budget runs out before it lands (speckit-flow next then shows over_budget), or when at least two materially different approaches failed against its acceptance or its commit checks: a unit of a task list, or the whole work of a route without one. Do not divide it yourself. Write too-large-TASKS.md in the run directory, where TASKS is the task IDs of the unit joined by commas, or too-large-unit.md for the whole work of a run without a task list: the unit and its acceptance word for word, each approach that you tried, the path of each failure log, and the exact step at which the work stops. Unstage the unit's paths and keep the work in the working tree. Before selecting task_too_large for a unit of a task list, verify the retained binding, the report and the exact first assigned task in the committed and checked-out FEATURE_DIRECTORY/tasks.md. If either copy is missing or differs from the binding, restore the authorized task list through its owner and recheck the same unit before leaving execute. For bug, repair the root cause only after the recorded red proof, then rerun the unchanged regression; if intake established a prior repair, verify it instead. For research, carry out the framed investigation/proof/computation. For design-source, finish and verify only the reviewed, authorized design/specification artifact; never implement it. For source, edit the governing source or specifically requested artifact directly; use relevant spec skills only for the requested artifacts, with no invented feature artifacts or unauthorized product implementation. For diagnose, reproduce and diagnose only; do not repair or make unauthorized changes. Whenever an observed defect requires a correction, its real failing regression is its own unit, committed before the fix (except direct instruction/policy source edits as provided by governing rules). Persist the evidence of the unit before you advance. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency. On a return from contribution alignment, correct each actual outstanding violation at its owner, preserve original requirements, and reverify the corrected result. Do not substitute a policy amendment, waiver, new audit document or reduced acceptance for remediation. For implementation/convergence work, execute the global before_implement hook from the shared Frontier Simplify extension at ~/ai/spec-kit/extensions/frontier-simplify/commands/speckit.frontier-simplify.audit.md at the corresponding stage, honoring its milestone/stall applicability. Use the global command even when no local extension is registered; reuse an already executed result for unchanged relevant inputs. Other mandatory project hooks still apply. Apply the focused-feedback and evidence-reuse procedure in the shared runbook: one exact case or small file, a 60-second default process bound, one red and one post-fix run, full retained logs, and explicit build/install ownership. For a bound planned unit with a Focused preparation declaration, select prepare_focused when locked dependencies or the selected target need preparation before the public focused check. The graph runs the declared recipe only and returns to execute with the same binding; do not bind again, commit, or invoke private recipes. On a route without a task list, prepare_focused runs the repository's private recipe _prepare-test from the justfile at HEAD and returns to execute. Failed preparation stops at prepare-focused; inspect its separately retained output and resume that step after correcting the failure. It is not a red test result and does not consume a focused check. Reuse valid prepared inputs. Inspect failure evidence before another attempt. Broader acceptance runs once at its planned milestone or in CI; never reconstruct it with batches, regex unions, fan-out, or repeated trials. When implementation exposes an unstated decision, distinguish a technical realization from a change to user-visible or caller-visible behavior. For a material product decision or change, stop that implementation work, revise the written product design, obtain the same independent product design and specification reviews under the fixed runbook prompts, update affected governing artifacts and plan, and retain the accepted evidence before changing the behavior. Write other required decisions in the specification before the code that depends on them.")
          },
          .branch "prepare-if-requested" (condition! "{{ steps.execute.output.choice == 'prepare_focused' }}") [
            .shell "prepare-focused" {
              json := true,
              timeout := some 310,
              env := [
                ("SPECKIT_PREPARE_RUN", "{{ context.run_id }}")
              ],
              run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage prepare-focused"
            }
          ] [],
          .branch "git-after-execute" (condition! "{{ steps.execute.output.choice == 'task_done' or steps.execute.output.choice == 'executed' }}") [
            .branch "finished-if-executed" (condition! "{{ steps.execute.output.choice == 'executed' }}") [
              .shell "observe-finished" {
                json := true,
                timeout := some 120,
                env := [
                  ("SPECKIT_GIT_RUN", "{{ context.run_id }}")
                ],
                run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe finished"
              }
            ] [],
            .shell "git-commit-execute" {
              json := true,
              timeout := some 3600,
              env := [
                ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                ("SPECKIT_GIT_STEP", "git-commit-execute")
              ],
              run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit accepted"
            },
            .shell "git-push-execute" {
              json := true,
              timeout := some 3600,
              env := [
                ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                ("SPECKIT_GIT_STEP", "git-push-execute")
              ],
              run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
            }
          ] [],
          .branch "pause-after-unit" (condition! "{{ steps.execute.output.choice == 'task_done' }}") [
            .gate "unit-landed" {
              verdict := "unit_landed_result",
              first := "next_unit",
              conduct := { outcomes := [.route "next_unit"] },
              brief := .text ("The unit landed. speckit-flow passes this gate itself; the next pass starts at the execute gate.")
            }
          ] [],
          .branch "decompose-if-too-large" (condition! "{{ steps.execute.output.choice == 'task_too_large' }}") [
            .gate "await-decomposition" {
              verdict := "await_decomposition_result",
              first := "decomposed",
              alternatives := ["planning_flaw"],
              conduct := {
                outcomes := [.shown "decomposed" "observe-decomposition", .setback "planning_flaw"],
                uses := ["too-large-TASKS.md", "too-large-unit.md"] },
              brief := .start ("Work unit: {{ inputs.work_unit }}. The unit reported in too-large-TASKS.md, or in too-large-unit.md for the whole work of a run without a task list, is too large, and implementation does not continue until a completed decomposition run exists for it. You attempted the unit, so you do not plan its decomposition. Use the same checkout, bound feature directory and task IDs from this run's binding. For the whole work of a run without a task list, omit --tasks and name a new feature directory specs/NAME that holds no tasks.md: the decomposition creates the task list there, and this run then binds and lands its units. Start the decomposition workflow for this run with ") "decompose" (" --parent RUN_ID --feature FEATURE_DIRECTORY --tasks TASKS decompose (RUN_ID is this run's run_id) and follow its gates to completion; it delegates the planning and its review to fresh agents (runbook, Task decomposition). Do not implement, commit or edit the task list meanwhile. When that run has completed, advance this gate with --decomposition DECOMPOSITION_RUN_ID and the result of that run: decomposed when its reviewed subtasks replaced the unit in the task list or formed the new task list, and implementation continues with the first of them; planning_flaw when its reviewed finding is that the acceptance of the unit cannot stand. planning_flaw ends this run: continue the same work unit with speckit-flow start --supersede RUN_ID WORK_UNIT and the revise route, which returns it to product design and specification review. The acceptance of the unit is changed nowhere else.")
            },
            .branch "planning-flaw" (condition! "{{ steps.await-decomposition.output.choice == 'planning_flaw' }}") [
              .halt "task-planning-flaw-failure" "A reviewed decomposition found a planning flaw in the acceptance of a task; continue this work unit in a successor run on the revise route" false true
            ] [
              .shell "observe-decomposition" {
                json := true,
                timeout := some 120,
                env := [
                  ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                  ("SPECKIT_GIT_STEP", "observe-decomposition")
                ],
                run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe decomposed"
              }
            ]
          ] []
        ],
        .branch "units-not-settled" (condition! "{{ steps.execute.output.choice == 'prepare_focused' or steps.execute.output.choice == 'task_done' or (steps.execute.output.choice == 'task_too_large' and steps.await-decomposition.output.choice == 'decomposed') }}") [
          .halt "units-not-complete-failure" "The last pass still left work of this run open; the finished units stay and a successor run takes the rest up" false true
        ] [],
        .shell "guard-commission-converge" {
          json := true,
          timeout := some 120,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "guard-commission-converge")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage guard-commission"
        },
        .gate "converge" {
          verdict := "converge_result",
          first := "converged",
          alternatives := ["tasks_appended"],
          guarded := true,
          conduct := { outcomes := [.claim "converged", .setback "tasks_appended"] },
          brief := .text ("Work unit: {{ inputs.work_unit }}. Route: {{ steps.intake.output.choice }}. Check the completed work against the original authorization and all applicable acceptance conditions. For feature routes execute speckit-converge and hooks. For bug check the original failing regression now passes unchanged and the root cause is fixed; for research verify the actual claims/proofs, calculations and sources; for source or design-source compare intended meaning and diff; for diagnosis verify the reproduction and causal evidence without expanding scope. Record real remaining work in its existing owner, not a new tracker. Return tasks_appended for any substantive gap; converged only when the requested work is fully verified. No iteration count, test count, or agent assertion substitutes for evidence. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency. For implementation/convergence work, execute the global before_converge hook from the shared Frontier Simplify extension at ~/ai/spec-kit/extensions/frontier-simplify/commands/speckit.frontier-simplify.audit.md at the corresponding stage, honoring its milestone/stall applicability. Use the global command even when no local extension is registered; reuse an already executed result for unchanged relevant inputs. Other mandatory project hooks still apply.")
        },
        .branch "audit-if-converged" (condition! "{{ steps.converge.output.choice == 'converged' }}") [
          .gate "audit-contribution" {
            verdict := "audit_contribution_result",
            first := "aligned",
            alternatives := ["tasks_appended"],
            guarded := true,
            conduct := {
              judges := some { of := ["execute"] },
              outcomes := [.judged "aligned" .approval Forms.contribution, .setback "tasks_appended"],
              review := some {
                briefs := .clerk,
                examined := some "git-push-audit-contribution",
                bound := some "git-push-audit-contribution",
                attempts := .clerk,
                recorded := true } },
            brief := .text ("Work unit: {{ inputs.work_unit }}. Route: {{ steps.intake.output.choice }}. If unpublished_unit lists outstanding units, have their existing owners finish the milestone from the held commit. Return to this gate once the complete milestone reaches main. Request the review with speckit-flow review RUN_ID (RUN_ID is this run's run_id). The program computes the subject from this run and its commits, the clerk files the request and signs it, and a reviewer that you do not brief reads the commits from GitHub. The command waits and prints the filed answer; run it again when your shell stops first. Select aligned only when the reviewer's form contribution-review is filed as aligned: the program reads the register and refuses the word otherwise. Select tasks_appended for an adverse review or for any gap that you know yourself; it needs no review and is as acceptable as aligned. Then correct the holding findings, or answer a wrong finding with the text or the evidence that settles it. A change to the contribution takes a new review, which sees the earlier ones. A finding that does not hold the work stays in the filed review; a short edit closes it now. When no review can be had, record the reason with speckit-flow block.")
          },
          .branch "git-after-audit-contribution" (condition! "{{ steps.audit-contribution.output.choice == 'aligned' }}") [
            .shell "git-commit-audit-contribution" {
              json := true,
              env := [
                ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                ("SPECKIT_GIT_STEP", "git-commit-audit-contribution")
              ],
              run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
            },
            .shell "git-push-audit-contribution" {
              json := true,
              timeout := some 3600,
              env := [
                ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
                ("SPECKIT_GIT_STEP", "git-push-audit-contribution")
              ],
              run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
            },
            .shell "install-delivered" {
              timeout := some 7200,
              run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" install project"
            }
          ] []
        ] [],
        .branch "deliver-if-converged" (condition! "{{ steps.converge.output.choice == 'converged' and steps.audit-contribution.output.choice == 'aligned' }}") [
          .shell "guard-commission-deliver" {
            json := true,
            timeout := some 120,
            env := [
              ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
              ("SPECKIT_GIT_STEP", "guard-commission-deliver")
            ],
            run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage guard-commission"
          },
          .gate "deliver" {
            verdict := "deliver_result",
            first := "delivered",
            alternatives := ["tasks_appended"],
            guarded := true,
            conduct := { outcomes := [.shown "delivered" "observe-delivery", .setback "tasks_appended"] },
            brief := .text ("Work unit: {{ inputs.work_unit }}. Route: {{ steps.intake.output.choice }}. Perform the authorized delivery contract: verify the workflow's native Git publication where enabled; otherwise commit/push as required. Integrate, close the owning issue or deploy only where required and authorized. For diagnosis or research-only work deliver the requested findings and evidence; do not turn them into an implementation request. Verify the delivered result. Persist evidence at its existing owner. Return tasks_appended if any obligation remains, delivered only after verified delivery. Decide every open question yourself, with your best judgement, from evidence and existing contracts. Use speckit-flow block only for an unmet external dependency. Deliver only the revision/contribution that passed the full independent alignment review. Before publication verify that the reviewed contribution and applicable requirements have not changed. If merge, integration, formatter, hook, generated output, spec or governing rules change the reviewed result, inspect the changed inputs, preserve unaffected proof, and return to the review of the contribution and repeat affected acceptance. Documentation-only and unrelated formatter changes do not trigger whole-suite or build reruns. Return tasks_appended on any new gap or stale evidence; never declare delivered on unreviewed changes. Do not publish a known nonconforming contribution or close its issue before verification.")
          },
          .branch "delivery" (condition! "{{ steps.deliver.output.choice == 'delivered' }}") [
            .shell "observe-delivery" {
              json := true,
              env := [("SPECKIT_GIT_RUN", "{{ context.run_id }}")],
              run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe published"
            }
          ] []
        ] []
      ],
      .branch "delivery-not-complete" (condition! "{{ steps.converge.output.choice != 'converged' or steps.audit-contribution.output.choice != 'aligned' or steps.deliver.output.choice != 'delivered' }}") [
        .halt "delivery-not-complete-failure" "Implementation, contribution alignment and delivery did not converge; work is not complete" false true
      ] []
    ] []
  ]
}

end OpenMath.Definitions.OwnerSdd
