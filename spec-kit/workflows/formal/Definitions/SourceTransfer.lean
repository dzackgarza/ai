import Author

namespace OpenMath.Definitions.SourceTransfer

def workflow : Workflow := {
  id := "source-transfer",
  name := "Transform or synthesize supplied writing",
  version := "1.0.1",
  description := "Carry out the authorized transformation of supplied writing, then compare complete source and destination in both directions before independent review and delivery.",
  prose := true,
  inputs := [
    .required "work_unit" "Stable owning issue, document path or authorized assignment identity",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "intake_result",
    .optional "read_skills_result",
    .optional "read_source_result",
    .optional "transfer_result",
    .optional "compare_source_result",
    .optional "independent_review_result",
    .optional "deliver_result",
    .optional "supersedes"
  ],
  steps := [
    .gate "intake" {
      verdict := "intake_result",
      first := "transfer",
      conduct := { outcomes := [.route "transfer"] },
      brief := .text ("Work unit: {{ inputs.work_unit }}. Before any work, follow Prose intake in $HOME/ai/spec-kit/workflows/README.md#prose-intake, including the private verbatim request, starting revision and any exhausted predecessor. Apply `WRITE001` and `WRITE003` in the `writing` skill. Confirm that the assignment transforms supplied writing. Name the operation, originals and destination; apply `SOURCE001` of `source-fidelity`. The destination may be a monograph, notes, slides or another format; the assigned operation selects this workflow. Revisions and repairs of this transformation stay in this run.")
    },
    .gate "read-skills" {
      verdict := "read_skills_result",
      first := "skills_read",
      conduct := { outcomes := [.claim "skills_read"] },
      brief := .text ("Work unit: {{ inputs.work_unit }}. Read the required skills in full with file tools, using `skill-cli get NAME` to locate them. Read the repository's contribution rules and local skills for this text. A skill complete in the current context needs no second reading. Apply `WRITE001` and `WRITE002` in `writing`; select its audience and purpose specialist. Read `writing`, `source-fidelity` and its worked cases. For mathematical text read `mathematical-writing-policy`, including the owners of `PR-75`, `PR-77`, `DIA-7`, `DEF-51`, `PROSE-17` and `CITE-4`. For scholarly text read `research-writing`, then its revision or synthesis leaf for the named operation. Read the Literature Links procedure when citations or formal counterparts are involved, within `SOURCE009` and the assigned source-access boundary.")
    },
    .gate "read-source" {
      verdict := "read_source_result",
      first := "source_read",
      conduct := { outcomes := [.claim "source_read"] },
      brief := .text ("Work unit: {{ inputs.work_unit }}. Read and inventory the complete original sources under `SOURCE003` and `SOURCE011` of `source-fidelity`. Apply `SOURCE015` to source-reading delegation. Keep the inventory for comparison; do not write or edit the destination at this stage.")
    },
    .loop "source-transfer-loop" (condition! "{{ steps.compare-source.output.choice != 'converged' or (steps.independent-review.output.choice != 'aligned' and steps.independent-review.output.choice != 'findings_applied') or steps.deliver.output.choice != 'delivered' }}") 10 [
      .shell "guard-commission-transfer" {
        json := true,
        timeout := some 120,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "guard-commission-transfer")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage guard-commission"
      },
      .gate "transfer" {
        verdict := "transfer_result",
        first := "written",
        guarded := true,
        conduct := { outcomes := [.shown "written" "git-commit-transfer"] },
        brief := .text ("Work unit: {{ inputs.work_unit }}. Perform the named transformation under `SOURCE001` and `SOURCE002` of `source-fidelity` and the selected specialist. Apply `SOURCE006` and `SOURCE007` to any verdict or correction, `SOURCE010` before developing or delegating additions, and `SOURCE009` before reference searches. Use Literature Links for the citations and correspondences the assignment calls for. On a return, repair the recorded findings against the same originals and operation.")
      },
      .branch "git-after-transfer" (condition! "{{ steps.transfer.output.choice == 'written' }}") [
        .shell "git-commit-transfer" {
          json := true,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-commit-transfer")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
        },
        .shell "git-push-transfer" {
          json := true,
          timeout := some 3600,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-push-transfer")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
        }
      ] [],
      .gate "compare-source" {
        verdict := "compare_source_result",
        first := "converged",
        alternatives := ["tasks_appended"],
        guarded := true,
        conduct := { outcomes := [.claim "converged", .setback "tasks_appended"] },
        brief := .text ("Work unit: {{ inputs.work_unit }}. Apply `SOURCE014` of `source-fidelity` to existing comparison evidence before repeating work. On the first pass, compare the whole original source and current destination in both directions under `SOURCE011`. On later passes, reuse valid coverage and compare the changes and affected dependencies under `SOURCE014`; incomplete or invalidated coverage requires the affected full comparison. Include rendered mathematical structures and check authorization before correctness of added theory. Apply `PR-75`, `PR-77`, `DIA-7`, `DEF-51` and `PROSE-17` from `mathematical-writing-policy` where mathematical. Check the resulting text against the assignment, its reader's use and all applicable writing rules. Check its mathematics, corrections under `SOURCE007`, citations under `CITE-4` and assigned correspondences under Literature Links. Return tasks_appended for any gap and converged only when none remains.")
      },
      .branch "review-if-converged" (condition! "{{ steps.compare-source.output.choice == 'converged' }}") [
        .gate "independent-review" {
          verdict := "independent_review_result",
          first := "aligned",
          alternatives := ["findings_applied", "tasks_appended"],
          guarded := true,
          conduct := {
            outcomes := [.relayed "aligned", .overruled "findings_applied",
              .setback "tasks_appended"],
            review := some {} },
          brief := .text ("Work unit: {{ inputs.work_unit }}. Follow Prose independent review, Reviewer invocation and Review findings in $HOME/ai/spec-kit/workflows/README.md. Use the fixed Reviewer prompt with this repository, run ID and workflow name, followed only by evidence paths. Record the actual completed conclusion without restating the acceptance standard. Apply `SOURCE014` of `source-fidelity` when reviewing a transfer, including on the findings-only route, before reusing evidence or selecting findings_applied. Missing, incomplete, invalidated or stale review cannot pass. Only a correction that exactly applies findings from a valid complete review and adds nothing takes findings_applied without another review.")
        },
        .branch "git-after-independent-review" (condition! "{{ steps.independent-review.output.choice == 'aligned' or steps.independent-review.output.choice == 'findings_applied' }}") [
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
      .branch "deliver-if-aligned" (condition! "{{ steps.compare-source.output.choice == 'converged' and (steps.independent-review.output.choice == 'aligned' or steps.independent-review.output.choice == 'findings_applied') }}") [
        .gate "deliver" {
          verdict := "deliver_result",
          first := "delivered",
          alternatives := ["tasks_appended"],
          guarded := true,
          conduct := { outcomes := [.claim "delivered", .setback "tasks_appended"] },
          brief := .text ("Work unit: {{ inputs.work_unit }}. Apply `WRITE003` in `writing` and Prose delivery in $HOME/ai/spec-kit/workflows/README.md#prose-delivery. Deliver only the candidate covered by valid independent review. Return tasks_appended for a remaining textual obligation or a change outside findings_applied; repair unchanged publication failures at this stage. Return delivered only after verifying the requested artifact and its publication. Apply `SOURCE012`, `SOURCE013` and `SOURCE014` of `source-fidelity` to source disposition, delivery and review coverage.")
        }
      ] []
    ],
    .branch "source-transfer-not-complete" (condition! "{{ steps.compare-source.output.choice != 'converged' or (steps.independent-review.output.choice != 'aligned' and steps.independent-review.output.choice != 'findings_applied') or steps.deliver.output.choice != 'delivered' }}") [
      .halt "source-transfer-not-complete-failure" "Writing, comparison, independent review and delivery did not converge; work is not complete" false true
    ] []
  ]
}

end OpenMath.Definitions.SourceTransfer
