import Author

namespace OpenMath.Definitions.Writing

def workflow : Workflow := {
  id := "writing",
  name := "New prose or findings-only review",
  version := "3.1.0",
  description := "Author other new prose or inspect an existing text; source transformation and mathematical monograph development have separate workflows.",
  prose := true,
  promises := [
    {
      says := "The last text converged against its sources, then the review gate took `aligned`, then the delivery gate took `delivered`.",
      about := ["compare", "independent-review", "deliver"],
      claim := .every (.chose "compare" "converged") [
        .chose "independent-review" "aligned",
        .chose "deliver" "delivered",
        .since "compare" "write",
        .since "independent-review" "compare",
        .since "deliver" "independent-review",
        .since "observe-delivery" "deliver"]
    }
  ],
  inputs := [
    .required "work_unit" "Stable owning issue, document path or authorized assignment identity",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "intake_result",
    .optional "read_skills_result",
    .optional "read_source_result",
    .optional "write_result",
    .optional "compare_result",
    .optional "independent_review_result",
    .optional "deliver_result",
    .optional "supersedes"
  ],
  steps := honestly [
    .gate "intake" {
      verdict := "intake_result",
      first := "draft",
      alternatives := ["review"],
      conduct := { outcomes := [.route "draft", .route "review"] },
      brief := .text ("Work unit: {{ inputs.work_unit }}. Before any work, follow Prose intake in $HOME/ai/spec-kit/workflows/README.md#prose-intake, including the private verbatim request, starting revision and any exhausted predecessor. Apply `WRITE001` and `WRITE003` in the `writing` skill. Use draft for other new prose and review for inspection whose only deliverable is findings. An assignment to transform supplied writing uses source-transfer; an assignment to develop a mathematical subject into a monograph uses mathematical-monograph. A reviewer commissioned by an existing run remains in that run. Revisions within this authoring assignment stay here.")
    },
    .gate "read-skills" {
      verdict := "read_skills_result",
      first := "skills_read",
      conduct := { outcomes := [.claim "skills_read"] },
      brief := .text ("Work unit: {{ inputs.work_unit }}. Read the required skills in full with file tools, using `skill-cli get NAME` to locate them. Read the repository's contribution rules and local skills for this text. A skill complete in the current context needs no second reading. Apply `WRITE001` and `WRITE002` in `writing`; select its audience and purpose specialist. Read `writing`. For mathematical text read `mathematical-writing-policy` and the appropriate mathematical authoring skill. For scholarly prose read `research-writing` and the leaf it selects for the actual assignment; creation of a formal paper uses `research-paper-writer`. When reviewing a transfer, also read `source-fidelity` and its worked cases. For cited mathematics or formal counterparts, read the Literature Links procedure in the runbook within the assigned source-access boundary.")
    },
    .branch "source-first" (condition! "{{ steps.intake.output.choice == 'review' }}") [
      .gate "read-source" {
        verdict := "read_source_result",
        first := "source_read",
        conduct := { outcomes := [.claim "source_read"] },
        brief := .text ("Work unit: {{ inputs.work_unit }}. Read the entire text under review. For a review of a transfer, read the original source and apply `SOURCE011`, `SOURCE014` and `SOURCE015` of `source-fidelity`. Do not edit the text under review.")
      }
    ] [],
    .loop "writing-loop" (condition! "{{ steps.compare.output.choice != 'converged' or steps.independent-review.output.choice != 'aligned' or steps.deliver.output.choice != 'delivered' }}") 10 [
      .shell "guard-commission-write" {
        json := true,
        timeout := some 120,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "guard-commission-write")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage guard-commission"
      },
      .gate "write" {
        verdict := "write_result",
        first := "written",
        guarded := true,
        conduct := { outcomes := [.shown "written" "git-commit-write"] },
        brief := .text ("Work unit: {{ inputs.work_unit }}. Do the assigned writing under the skills read. On draft, write the new prose for the assigned reader and use. On review, write findings only, each with its location, cited rule and evidence; do not edit the reviewed text or its annotations. Apply the Literature Links procedure to mathematical citations and correspondences within the assignment. On a return, correct the recorded findings in your deliverable while preserving the assignment.")
      },
      .branch "git-after-write" (condition! "{{ steps.write.output.choice == 'written' }}") [
        .shell "git-commit-write" {
          json := true,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-commit-write")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
        },
        .shell "git-push-write" {
          json := true,
          timeout := some 3600,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-push-write")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
        }
      ] [],
      .gate "compare" {
        verdict := "compare_result",
        first := "converged",
        alternatives := ["tasks_appended"],
        guarded := true,
        conduct := { outcomes := [.claim "converged", .setback "tasks_appended"] },
        brief := .text ("Work unit: {{ inputs.work_unit }}. Read the whole deliverable against the assignment and its reader's use, then the applicable writing policies. Check the mathematics written or changed: statements, proofs, corrections and citations under `CITE-4` of `mathematical-writing-policy`; check assigned correspondences under Literature Links. On review, verify each finding against the reviewed text and its cited rule, using `SOURCE014` for a transfer. Return tasks_appended for any gap and converged only when none remains.")
      },
      .branch "review-if-converged" (condition! "{{ steps.compare.output.choice == 'converged' }}") [
        .gate "independent-review" {
          verdict := "independent_review_result",
          first := "aligned",
          alternatives := ["tasks_appended"],
          guarded := true,
          conduct := {
            judges := some { of := ["write"] },
            outcomes := [.judged "aligned" .approval Forms.contribution, .setback "tasks_appended"],
            review := some {
              briefs := .clerk,
              examined := some "git-push-independent-review",
              bound := some "git-push-independent-review",
              attempts := .clerk,
              recorded := true } },
          brief := .text ("Work unit: {{ inputs.work_unit }}. Request the review with speckit-flow review RUN_ID (RUN_ID is this run's run_id). The program computes the subject from this run and its commits, the clerk files the request and signs it, and a reviewer that you do not brief reads the commits from GitHub. The command waits and prints the filed answer; run it again when your shell stops first. Select aligned only when the reviewer's form contribution-review is filed as aligned: the program reads the register and refuses the word otherwise. Select tasks_appended for an adverse review or for any gap that you know yourself; it needs no review and is as acceptable as aligned. Then correct the holding findings, or answer a wrong finding with the text or the evidence that settles it. A change to the contribution takes a new review, which sees the earlier ones. A finding that does not hold the work stays in the filed review; a short edit closes it now. When no review can be had, record the reason with speckit-flow block.")
        },
        .branch "git-after-independent-review" (condition! "{{ steps.independent-review.output.choice == 'aligned' }}") [
          .shell "git-commit-independent-review" {
            json := true,
            env := [
              ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
              ("SPECKIT_GIT_STEP", "git-commit-independent-review")
            ],
            run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
          },
          .shell "git-push-independent-review" {
            json := true,
            timeout := some 3600,
            env := [
              ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
              ("SPECKIT_GIT_STEP", "git-push-independent-review")
            ],
            run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
          }
        ] []
      ] [],
      .branch "deliver-if-aligned" (condition! "{{ steps.compare.output.choice == 'converged' and steps.independent-review.output.choice == 'aligned' }}") [
        .gate "deliver" {
          verdict := "deliver_result",
          first := "delivered",
          alternatives := ["tasks_appended"],
          guarded := true,
          conduct := { outcomes := [.shown "delivered" "observe-delivery", .setback "tasks_appended"] },
          brief := .text ("Work unit: {{ inputs.work_unit }}. Apply `WRITE003` in `writing` and Prose delivery in $HOME/ai/spec-kit/workflows/README.md#prose-delivery. Deliver only the candidate covered by valid independent review. Return tasks_appended for a remaining textual obligation; repair unchanged publication failures at this stage. Return delivered only after verifying the requested artifact and its publication. On review, deliver findings only; leave the reviewed text and its annotations unchanged.")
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
    .branch "writing-not-complete" (condition! "{{ steps.compare.output.choice != 'converged' or steps.independent-review.output.choice != 'aligned' or steps.deliver.output.choice != 'delivered' }}") [
      .halt "writing-not-complete-failure" "Writing, comparison, independent review and delivery did not converge; work is not complete" false true
    ] []
  ]
}

end OpenMath.Definitions.Writing
