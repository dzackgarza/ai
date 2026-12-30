import Author

namespace OpenMath.Definitions.MathematicalMonograph

def workflow : Workflow := {
  id := "mathematical-monograph",
  name := "Develop a mathematical monograph",
  version := "2.1.0",
  description := "Develop the assigned mathematical subject for its intended reader, check the complete manuscript and obtain independent mathematical reading before delivery.",
  prose := true,
  promises := [
    {
      says := "The last text converged against its sources, then the review gate took `aligned`, then the delivery gate took `delivered`.",
      about := ["check-monograph", "independent-review", "deliver"],
      claim := .every (.chose "check-monograph" "converged") [
        .chose "independent-review" "aligned",
        .chose "deliver" "delivered",
        .since "check-monograph" "develop-subject",
        .since "independent-review" "check-monograph",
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
    .optional "develop_subject_result",
    .optional "check_monograph_result",
    .optional "independent_review_result",
    .optional "deliver_result",
    .optional "supersedes"
  ],
  steps := honestly [
    .gate "intake" {
      verdict := "intake_result",
      first := "author",
      conduct := { outcomes := [.route "author"] },
      brief := .text ("Work unit: {{ inputs.work_unit }}. Before any work, follow Prose intake in $HOME/ai/spec-kit/workflows/README.md#prose-intake, including the private verbatim request, starting revision and any exhausted predecessor. Apply `WRITE001` and `WRITE003` in the `writing` skill. Confirm that the assignment authorizes developing a mathematical subject into a monograph. Identify the mathematical aim, reader and intended use from that assignment. Transforming supplied writing into a monograph uses source-transfer. References, supporting notes and later revisions within an authorized authoring assignment do not change its workflow.")
    },
    .gate "read-skills" {
      verdict := "read_skills_result",
      first := "skills_read",
      conduct := { outcomes := [.claim "skills_read"] },
      brief := .text ("Work unit: {{ inputs.work_unit }}. Read the required skills in full with file tools, using `skill-cli get NAME` to locate them. Read the repository's contribution rules and local skills for this text. A skill complete in the current context needs no second reading. Apply `WRITE001` and `WRITE002` in `writing`; select its audience and purpose specialist. Read `writing`, `dzack-mathematical-writing` with its document-architecture reference, and `mathematical-writing-policy`, including the owners of `SEC-6`, `SEC-9`, `SEC-19`, `SEC-20` and `CITE-4`. Read `research-writing` for scholarly scope and attribution; load its other leaves only for their actual operation. Read `source-fidelity` when incorporating existing writing. Read the Literature Links procedure for source location and mathematical correspondences.")
    },
    .loop "mathematical-monograph-loop" (condition! "{{ steps.check-monograph.output.choice != 'converged' or steps.independent-review.output.choice != 'aligned' or steps.deliver.output.choice != 'delivered' }}") 10 [
      .shell "guard-commission-develop-subject" {
        json := true,
        timeout := some 120,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "guard-commission-develop-subject")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage guard-commission"
      },
      .gate "develop-subject" {
        verdict := "develop_subject_result",
        first := "written",
        guarded := true,
        conduct := { outcomes := [.shown "written" "git-commit-develop-subject"] },
        brief := .text ("Work unit: {{ inputs.work_unit }}. Develop the actual manuscript toward the assigned mathematical aim under `dzack-mathematical-writing` and `SEC-6`, `SEC-9`, `SEC-19` and `SEC-20` of `mathematical-writing-policy`. Use the existing project and verified sources. Apply `CITE-4` and the Literature Links procedure to imported results and correspondences; apply the relevant `SOURCE` policies when incorporating existing writing. Produce the manuscript itself, including its mathematical development, rather than a separate outline in place of it. On a return, repair the recorded findings while preserving the assigned aim and reader.")
      },
      .branch "git-after-develop-subject" (condition! "{{ steps.develop-subject.output.choice == 'written' }}") [
        .shell "git-commit-develop-subject" {
          json := true,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-commit-develop-subject")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
        },
        .shell "git-push-develop-subject" {
          json := true,
          timeout := some 3600,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-push-develop-subject")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
        }
      ] [],
      .gate "check-monograph" {
        verdict := "check_monograph_result",
        first := "converged",
        alternatives := ["tasks_appended"],
        guarded := true,
        conduct := { outcomes := [.claim "converged", .setback "tasks_appended"] },
        brief := .text ("Work unit: {{ inputs.work_unit }}. Read the complete manuscript against its assigned mathematical aim, reader and intended use. Check its development under `SEC-6`, `SEC-9`, `SEC-19` and `SEC-20` of `mathematical-writing-policy`, then the applicable mathematical and prose rules. Read the definitions, statements, proof steps and citations, applying `CITE-4` at the source locators; check assigned correspondences under Literature Links. Apply source-fidelity to incorporated source text. Return tasks_appended for any remaining obligation and converged only when none remains.")
      },
      .branch "review-if-converged" (condition! "{{ steps.check-monograph.output.choice == 'converged' }}") [
        .gate "independent-review" {
          verdict := "independent_review_result",
          first := "aligned",
          alternatives := ["tasks_appended"],
          guarded := true,
          conduct := {
            judges := some { of := ["develop-subject"] },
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
      .branch "deliver-if-aligned" (condition! "{{ steps.check-monograph.output.choice == 'converged' and steps.independent-review.output.choice == 'aligned' }}") [
        .gate "deliver" {
          verdict := "deliver_result",
          first := "delivered",
          alternatives := ["tasks_appended"],
          guarded := true,
          conduct := { outcomes := [.shown "delivered" "observe-delivery", .setback "tasks_appended"] },
          brief := .text ("Work unit: {{ inputs.work_unit }}. Apply `WRITE003` in `writing` and Prose delivery in $HOME/ai/spec-kit/workflows/README.md#prose-delivery. Deliver only the candidate covered by valid independent review. Return tasks_appended for a remaining textual obligation; repair unchanged publication failures at this stage. Return delivered only after verifying the requested artifact and its publication. Verify the manuscript source and requested compiled output using the established project conventions.")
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
    .branch "mathematical-monograph-not-complete" (condition! "{{ steps.check-monograph.output.choice != 'converged' or steps.independent-review.output.choice != 'aligned' or steps.deliver.output.choice != 'delivered' }}") [
      .halt "mathematical-monograph-not-complete-failure" "Writing, comparison, independent review and delivery did not converge; work is not complete" false true
    ] []
  ]
}

end OpenMath.Definitions.MathematicalMonograph
