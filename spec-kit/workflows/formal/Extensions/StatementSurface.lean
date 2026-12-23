import Extension

namespace OpenMath.Extensions.StatementSurface
open Extension

def program : Extension.Program := {
  id := "mr-statement-surface",
  name := "Reconcile independently drafted statements",
  version := "0.1.1",
  description := "Two independent source-based drafts, explicit reconciliation, and repeated clause-level source examination before section writing.",
  inputs := Runtime.inputs,
  steps := [
    .shell "bind" {
      run := Runtime.decision,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "integrate"),
        ("MR_INPUT_JSON", "{{ inputs.input_json }}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_RESULT_JSON", "[]")
      ]
    },
    .fanOut "drafts" (.literal ["first", "second"]) 4 (
      .call "draft" "mr-statement-draft" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-{{ item }}"),
        ("input_json", "{{ inputs.input_json }}"),
        ("integration", "{{ inputs.integration }}")
      ]),
    .fanIn "join-drafts" ["drafts"],
    .shell "draft-comparison-context" {
      run := Runtime.planningContext,
      timeout := some 60,
      env := [
        ("MR_BASE_JSON", "{{ inputs.input_json }}"),
        ("MR_ROWS_JSON", "{{ steps.drafts.output.results | to_json }}"),
        ("MR_ANCHOR_JSON", "null"),
        ("MR_TASK", "Reconcile the two independently preserved statement surfaces against the authoritative source. Compare corresponding interfaces, quantifier scope, constant choices, dependencies and deduction of the original target. Write the complete chosen statement surface with a clause-to-source correspondence and planned manuscript destinations. Preserve subject.statement as the original candidate; return the chosen surface in subject.statement_surface. Resolve identified uncertainty by inspecting or proving the disputed implication, not by weakening the target.")
      ]
    },
    .loop "reconcile-and-check" "{{ steps.clause-review.output.decision == 'revise' and steps.clause-review.output.next-action == 'formulate' and steps.reconcile-packet.output.data.iteration < steps.reconcile-packet.output.data.iteration_limit }}" 16 [
      .shell "reconcile-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
          ("MR_STAGE", "statement_reconcile"),
          ("MR_INPUT_JSON", "{{ steps.reconciliation-feedback.output.data | default(steps.draft-comparison-context.output.data) | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "reconcile-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}"),
        ("input_json", "{\"agent_args\":{{ steps.reconcile-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "reconcile-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
          ("MR_STAGE", "statement_reconcile"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.reconcile-packet.output.data.packet_path }}")
        ]
      },
      .shell "clause-context" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ inputs.input_json }}"),
          ("MR_ROWS_JSON", "[]"),
          ("MR_ANCHOR_JSON", "{{ steps.reconcile-check.output.data | to_json }}"),
          ("MR_TASK", "Independently check every clause of the reconciled statement surface against the actual source and the deduction of the intended target.")
        ]
      },
      .call "clause-review" "mr-manuscript-review-task" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-clause-{{ steps.reconcile-packet.output.data.iteration }}"),
        ("input_json", "{{ steps.clause-context.output.data | to_json }}"),
        ("integration", "{{ inputs.integration }}"),
        ("examination", "clause_audit")
      ],
      .shell "reconciliation-feedback" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.draft-comparison-context.output.data | to_json }}"),
          ("MR_ROWS_JSON", "{{ [steps.clause-review.output] | to_json }}"),
          ("MR_ANCHOR_JSON", "{{ steps.reconcile-check.output.data | to_json }}"),
          ("MR_TASK", "Address the exact clause audit findings in a complete revised statement surface, retaining the original target and authoritative sources. Check proposed remedies independently from diagnoses, and identify any missing source implication instead of adding it as an assumption.")
        ]
      }
    ],
    .shell "surface-continuation" {
      run := Runtime.continuationContext,
      timeout := some 60,
      env := [
        ("MR_BASE_JSON", "{{ inputs.input_json }}"),
        ("MR_ROWS_JSON", "{{ [steps.clause-review.output] | to_json }}"),
        ("MR_ANCHOR_JSON", "{{ steps.reconcile-check.output.data | to_json }}"),
        ("MR_TASK", "Use this exact reconciled statement surface and its clause audit. Preserve the source statements and proof; do not treat a nonclear audit as authorization to write downstream sections."),
        ("MR_NEXT_ACTION", "{{ steps.clause-review.output.next-action }}")
      ]
    }
  ],
  outputs := [
    ("decision", "{{ steps.clause-review.output.decision }}"),
    ("packet-path", "{{ steps.clause-review.output.packet-path }}"),
    ("result-path", "{{ steps.clause-review.output.result-path }}"),
    ("receipt-path", "{{ steps.clause-review.output.receipt-path }}"),
    ("scope-id", "{{ steps.clause-review.output.scope-id }}"),
    ("state", "{{ steps.clause-review.output.state }}"),
    ("items", "{{ steps.clause-review.output.items }}"),
    ("next-action", "{{ steps.clause-review.output.next-action }}"),
    ("subject", "{{ steps.reconcile-check.output.data.subject }}"),
    ("materials", "{{ steps.surface-continuation.output.data.materials }}"),
    ("result", "{{ steps.clause-review.output.result }}"),
    ("report-material", "{{ steps.clause-review.output.report-material }}"),
    ("material-json", "{{ steps.clause-review.output.report-material | to_json }}"),
    ("input-json", "{{ steps.surface-continuation.output.data | to_json }}"),
    ("next-input-json", "{{ steps.surface-continuation.output.data | to_json }}")
  ]
}

end OpenMath.Extensions.StatementSurface
