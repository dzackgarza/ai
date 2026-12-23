import Extension

namespace OpenMath.Extensions.Branch
open Extension

def program : Extension.Program := {
  id := "mr-branch",
  name := "Explore",
  version := "0.1.1",
  description := "Pursue one mechanism, test its controls, and immediately review a surviving candidate while sibling branches continue. Preserve failed routes and incidental mathematics with their exact evidence.",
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
    .loop "attempts" "{{ (steps.attempt-check.output.data.decision == 'continue') and steps.attempt-packet.output.data.iteration < steps.attempt-packet.output.data.iteration_limit }}" 32 [
      .shell "attempt-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
          ("MR_STAGE", "explore"),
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
          ("MR_STAGE", "explore"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.attempt-packet.output.data.packet_path }}")
        ]
      }
    ],
    .branch "exhausted" "{{ steps.attempt-check.output.data.decision == 'continue' }}" [
      .shell "exhausted-context" {
        run := Runtime.attemptContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ inputs.input_json }}"),
          ("MR_ROWS_JSON", "[]"),
          ("MR_ANCHOR_JSON", "{{ steps.attempt-check.output.data | to_json }}"),
          ("MR_TASK", "The native explore loop has ended while its mathematical continuation remains open. Distinguish an exhausted configured allowance from a mathematical obstruction or saturation. Preserve the exact target, all failed mechanisms, valid residue, current version and next concrete action. Return an external question or unresolved pause. Do not certify the goal or silently start another loop.")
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
    ] [],
    .branch "test-candidate-controls" "{{ steps.attempt-check.output.data.decision == 'candidate' }}" [
      .call "tested" "mr-controls" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-controls"),
        ("input_json", "{{ steps.attempt-check.output.data.continuation_json }}"),
        ("integration", "{{ inputs.integration }}")
      ]
    ] [],
    .branch "review-tested-candidate" "{{ steps.attempt-check.output.data.decision == 'candidate' and steps.tested.output.decision == 'survives' }}" [
      .call "reviewed" "mr-review" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-review"),
        ("input_json", "{{ steps.tested.output.input-json }}"),
        ("integration", "{{ inputs.integration }}")
      ]
    ] [],
    .branch "retain-failed-pursuit" "{{ steps.attempt-check.output.data.decision in ['refuted_mechanism', 'missing_input', 'incidental', 'operational_failure'] or steps.tested.output.decision in ['defect', 'counterexample', 'inconclusive'] or steps.reviewed.output.decision in ['repair', 'refuted', 'unresolved', 'continue', 'external', 'pause'] }}" [
      .shell "salvage-context" {
        run := Runtime.attemptContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ inputs.input_json }}"),
          ("MR_ROWS_JSON", "{{ [steps.tested.output, steps.reviewed.output] | to_json }}"),
          ("MR_ANCHOR_JSON", "{{ steps.attempt-check.output.data | to_json }}"),
          ("MR_TASK", "Retain the exact branch obstruction, independent control and review findings, justified residue and reopening condition. Preserve every actual reviewed version and its findings. Distinguish a rejected mechanism, an unresolved examination and an incidental theorem from a refutation of the original target.")
        ]
      },
      .call "salvaged" "mr-salvage" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-salvage"),
        ("input_json", "{{ steps.salvage-context.output.data | to_json }}"),
        ("integration", "{{ inputs.integration }}")
      ]
    ] []
  ],
  outputs := [
    ("decision", "{{ steps.exhausted-check.output.data.decision | default(steps.salvaged.output.decision) | default(steps.reviewed.output.decision) | default(steps.tested.output.decision) | default(steps.attempt-check.output.data.decision) }}"),
    ("packet-path", "{{ steps.exhausted-check.output.data.packet_path | default(steps.salvaged.output.packet-path) | default(steps.reviewed.output.packet-path) | default(steps.tested.output.packet-path) | default(steps.attempt-check.output.data.packet_path) }}"),
    ("result-path", "{{ steps.exhausted-check.output.data.result_path | default(steps.salvaged.output.result-path) | default(steps.reviewed.output.result-path) | default(steps.tested.output.result-path) | default(steps.attempt-check.output.data.result_path) }}"),
    ("receipt-path", "{{ steps.exhausted-check.output.data.receipt_path | default(steps.salvaged.output.receipt-path) | default(steps.reviewed.output.receipt-path) | default(steps.tested.output.receipt-path) | default(steps.attempt-check.output.data.receipt_path) }}"),
    ("scope-id", "{{ steps.exhausted-check.output.data.scope_id | default(steps.salvaged.output.scope-id) | default(steps.reviewed.output.scope-id) | default(steps.tested.output.scope-id) | default(steps.attempt-check.output.data.scope_id) }}"),
    ("state", "{{ steps.exhausted-check.output.data.state | default(steps.salvaged.output.state) | default(steps.reviewed.output.state) | default(steps.tested.output.state) | default(steps.attempt-check.output.data.state) }}"),
    ("items", "{{ steps.exhausted-check.output.data.items | default(steps.salvaged.output.items) | default(steps.reviewed.output.items) | default(steps.tested.output.items) | default(steps.attempt-check.output.data.items) }}"),
    ("next-action", "{{ steps.exhausted-check.output.data.next_action | default(steps.salvaged.output.next-action) | default(steps.reviewed.output.next-action) | default(steps.tested.output.next-action) | default(steps.attempt-check.output.data.next_action) }}"),
    ("subject", "{{ steps.exhausted-check.output.data.subject | default(steps.salvaged.output.subject) | default(steps.reviewed.output.subject) | default(steps.tested.output.subject) | default(steps.attempt-check.output.data.subject) }}"),
    ("materials", "{{ steps.exhausted-check.output.data.materials | default(steps.salvaged.output.materials) | default(steps.reviewed.output.materials) | default(steps.tested.output.materials) | default(steps.attempt-check.output.data.materials) }}"),
    ("result", "{{ steps.exhausted-check.output.data.result | default(steps.salvaged.output.result) | default(steps.reviewed.output.result) | default(steps.tested.output.result) | default(steps.attempt-check.output.data.result) }}"),
    ("report-material", "{{ steps.exhausted-check.output.data.report_material | default(steps.salvaged.output.report-material) | default(steps.reviewed.output.report-material) | default(steps.tested.output.report-material) | default(steps.attempt-check.output.data.report_material) }}"),
    ("material-json", "{{ steps.exhausted-check.output.data.report_material | default(steps.salvaged.output.report-material) | default(steps.reviewed.output.report-material) | default(steps.tested.output.report-material) | default(steps.attempt-check.output.data.report_material) | to_json }}"),
    ("input-json", "{{ steps.exhausted-check.output.data.continuation_json | default(steps.salvaged.output.input-json) | default(steps.reviewed.output.input-json) | default(steps.tested.output.input-json) | default(steps.attempt-check.output.data.continuation_json) }}"),
    ("iteration", "{{ steps.attempt-packet.output.data.iteration }}"),
    ("iteration-limit", "{{ steps.attempt-packet.output.data.iteration_limit }}")
  ]
}

end OpenMath.Extensions.Branch
