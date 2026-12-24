import Extension

namespace OpenMath.Extensions.Section
open Extension

def program : Extension.Program := {
  id := "mr-section",
  name := "Write and examine a mathematical section",
  version := "0.1.1",
  description := "Proposal, editor integration, four distinct independent examinations, adjudication, exact rewrite and current re-examination.",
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
    .loop "section-cycle" "{{ steps.manuscript-review.output.decision == 'repair' and steps.manuscript-review.output.next-action == 'explain' and steps.draft-packet.output.data.iteration < steps.draft-packet.output.data.iteration_limit }}" 16 [
      .shell "writer-context" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ inputs.input_json }}"),
          ("MR_ROWS_JSON", "[]"),
          ("MR_ANCHOR_JSON", "{{ steps.manuscript-review.output | to_json }}"),
          ("MR_TASK", "Write the complete assigned unit, or repair the last round of exact findings. Preserve the original target, reconciled statement surface, every clause and consumer. Return a proposal manuscript and separate self_check material identifying and investigating the most vulnerable substantive sentence. Carry exact source correspondence and required interface material forward. If a finding is a mathematical gap, supply its actual correction or expose the precise missing implication for the mathematical owner; never polish it away.")
        ]
      },
      .shell "draft-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
          ("MR_STAGE", "write"),
          ("MR_INPUT_JSON", "{{ steps.writer-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "draft-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}"),
        ("input_json", "{\"agent_args\":{{ steps.draft-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "draft-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
          ("MR_STAGE", "write"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.draft-packet.output.data.packet_path }}")
        ]
      },
      .shell "editor-context" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.writer-context.output.data | to_json }}"),
          ("MR_ROWS_JSON", "[]"),
          ("MR_ANCHOR_JSON", "{{ steps.draft-check.output.data | to_json }}"),
          ("MR_TASK", "Integrate the exact proposal into a versioned section candidate. Preserve the approved statement surface and source correspondence, resolve the producer/consumer uses, and keep self_check notes separate from the manuscript. Recheck any changed self-identified inference and export the self_check for this integrated version. Return subject.manuscript for the actual integrated candidate. This integration selects the artifact for examination; it does not clear the manuscript. Record changes to statements, definitions, estimates and dependencies so the following independent examinations inspect them.")
        ]
      },
      .shell "editor-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-editor-{{ steps.draft-packet.output.data.iteration }}-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_INPUT_JSON", "{{ steps.editor-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "editor-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-editor-{{ steps.draft-packet.output.data.iteration }}"),
        ("input_json", "{\"agent_args\":{{ steps.editor-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "editor-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-editor-{{ steps.draft-packet.output.data.iteration }}-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.editor-packet.output.data.packet_path }}")
        ]
      },
      .shell "integrated-review-context" {
        run := Runtime.research "context integrated",
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.editor-context.output.data | to_json }}"),
          ("MR_ROWS_JSON", "[]"),
          ("MR_ANCHOR_JSON", "{{ steps.editor-check.output.data | to_json }}"),
          ("MR_TASK", "Examine the integrated section candidate, not an earlier proposal. All source, clause and reader obligations refer to this exact manuscript version."),
          ("MR_EDITOR_MATERIALS", "{{ steps.editor-check.output.data.materials | to_json }}"),
          ("MR_DRAFT_MATERIALS", "{{ steps.draft-check.output.data.materials | to_json }}")
        ]
      },
      .call "manuscript-review" "mr-manuscript-review" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-examination-{{ steps.draft-packet.output.data.iteration }}"),
        ("input_json", "{{ steps.integrated-review-context.output.data | to_json }}"),
        ("integration", "{{ inputs.integration }}")
      ]
    ],
    .shell "section-continuation" {
      run := Runtime.continuationContext,
      timeout := some 60,
      env := [
        ("MR_BASE_JSON", "{{ inputs.input_json }}"),
        ("MR_ROWS_JSON", "{{ [steps.manuscript-review.output] | to_json }}"),
        ("MR_ANCHOR_JSON", "{{ steps.editor-check.output.data | to_json }}"),
        ("MR_TASK", "Return the actual integrated section, the independent findings and their adjudication, retaining source and clause correspondences. A nonclear examination remains an unresolved obligation for its exact owner; no section is deliverable merely because a writing process ended."),
        ("MR_NEXT_ACTION", "{{ steps.manuscript-review.output.next-action }}")
      ]
    }
  ],
  outputs := [
    ("decision", "{{ steps.manuscript-review.output.decision }}"),
    ("packet-path", "{{ steps.manuscript-review.output.packet-path }}"),
    ("result-path", "{{ steps.manuscript-review.output.result-path }}"),
    ("receipt-path", "{{ steps.manuscript-review.output.receipt-path }}"),
    ("scope-id", "{{ steps.manuscript-review.output.scope-id }}"),
    ("state", "{{ steps.manuscript-review.output.state }}"),
    ("items", "{{ steps.manuscript-review.output.items }}"),
    ("next-action", "{{ steps.manuscript-review.output.next-action }}"),
    ("subject", "{{ steps.manuscript-review.output.subject }}"),
    ("materials", "{{ steps.section-continuation.output.data.materials }}"),
    ("result", "{{ steps.manuscript-review.output.result }}"),
    ("report-material", "{{ steps.manuscript-review.output.report-material }}"),
    ("material-json", "{{ steps.manuscript-review.output.report-material | to_json }}"),
    ("input-json", "{{ steps.section-continuation.output.data | to_json }}"),
    ("next-input-json", "{{ steps.section-continuation.output.data | to_json }}")
  ]
}

end OpenMath.Extensions.Section
