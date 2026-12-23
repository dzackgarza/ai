import Extension

namespace OpenMath.Extensions.Formulation
open Extension

def program : Extension.Program := {
  id := "mr-formulation",
  name := "Formulation",
  version := "0.1.1",
  description := "Fix the exact statement, definitions, quantifier order, parameter choices, consumer interfaces and unproved obligations. Preserve the original target.",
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
    .loop "attempts" "{{ (steps.attempt-check.output.data.decision == 'needs_revision') and steps.attempt-packet.output.data.iteration < steps.attempt-packet.output.data.iteration_limit }}" 8 [
      .shell "attempt-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
          ("MR_STAGE", "formulation"),
          ("MR_INPUT_JSON", "{{ steps.attempt-check.output.data.continuation_json | default(inputs.input_json) }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "attempt-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}"),
        ("input_json", "{\"agent_args\":{{ steps.attempt-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "attempt-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
          ("MR_STAGE", "formulation"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.attempt-packet.output.data.packet_path }}")
        ]
      }
    ],
    .branch "exhausted" "{{ steps.attempt-check.output.data.decision == 'needs_revision' }}" [
      .shell "exhausted-context" {
        run := Runtime.attemptContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ inputs.input_json }}"),
          ("MR_ROWS_JSON", "[]"),
          ("MR_ANCHOR_JSON", "{{ steps.attempt-check.output.data | to_json }}"),
          ("MR_TASK", "The native formulation loop has ended while its mathematical continuation remains open. Distinguish an exhausted configured allowance from a mathematical obstruction or saturation. Preserve the exact target, all failed mechanisms, valid residue, current version and next concrete action. Return an external question or unresolved pause. Do not certify the goal or silently start another loop.")
        ]
      },
      .shell "exhausted-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-exhaustion-{{ context.run_id }}"),
          ("MR_STAGE", "saturation"),
          ("MR_INPUT_JSON", "{{ steps.exhausted-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "exhausted-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-exhaustion"),
        ("input_json", "{\"agent_args\":{{ steps.exhausted-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "exhausted-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-exhaustion-{{ context.run_id }}"),
          ("MR_STAGE", "saturation"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.exhausted-packet.output.data.packet_path }}")
        ]
      }
    ] []
  ],
  outputs := [
    ("decision", "{{ steps.exhausted-check.output.data.decision | default(steps.attempt-check.output.data.decision) }}"),
    ("packet-path", "{{ steps.exhausted-check.output.data.packet_path | default(steps.attempt-check.output.data.packet_path) }}"),
    ("result-path", "{{ steps.exhausted-check.output.data.result_path | default(steps.attempt-check.output.data.result_path) }}"),
    ("receipt-path", "{{ steps.exhausted-check.output.data.receipt_path | default(steps.attempt-check.output.data.receipt_path) }}"),
    ("scope-id", "{{ steps.exhausted-check.output.data.scope_id | default(steps.attempt-check.output.data.scope_id) }}"),
    ("state", "{{ steps.exhausted-check.output.data.state | default(steps.attempt-check.output.data.state) }}"),
    ("items", "{{ steps.exhausted-check.output.data.items | default(steps.attempt-check.output.data.items) }}"),
    ("next-action", "{{ steps.exhausted-check.output.data.next_action | default(steps.attempt-check.output.data.next_action) }}"),
    ("subject", "{{ steps.exhausted-check.output.data.subject | default(steps.attempt-check.output.data.subject) }}"),
    ("materials", "{{ steps.exhausted-check.output.data.materials | default(steps.attempt-check.output.data.materials) }}"),
    ("result", "{{ steps.exhausted-check.output.data.result | default(steps.attempt-check.output.data.result) }}"),
    ("report-material", "{{ steps.exhausted-check.output.data.report_material | default(steps.attempt-check.output.data.report_material) }}"),
    ("material-json", "{{ steps.exhausted-check.output.data.report_material | default(steps.attempt-check.output.data.report_material) | to_json }}"),
    ("input-json", "{{ steps.exhausted-check.output.data.continuation_json | default(steps.attempt-check.output.data.continuation_json) }}"),
    ("iteration", "{{ steps.attempt-packet.output.data.iteration }}"),
    ("iteration-limit", "{{ steps.attempt-packet.output.data.iteration_limit }}")
  ]
}

end OpenMath.Extensions.Formulation
