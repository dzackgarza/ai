import Extension

namespace OpenMath.Extensions.Formalization
open Extension

def program : Extension.Program := {
  id := "mr-formalization",
  name := "Formalization and meaning",
  version := "0.1.1",
  description := "Compiler feedback, mathematical-gap routing, independent semantic agreement and a separate trusted native completion gate.",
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
    .loop "compiler-loop" "{{ steps.formal-check.output.data.decision == 'implementation_gap' and steps.recover.output.decision == 'resumed' and steps.formal-packet.output.data.iteration < steps.formal-packet.output.data.iteration_limit }}" 32 [
      .shell "formal-packet" {
        run := Runtime.packet,
        timeout := some 900,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
          ("MR_STAGE", "formalize"),
          ("MR_INPUT_JSON", "{{ steps.recover.output.input-json | default(steps.formal-check.output.data.continuation_json) | default(inputs.input_json) }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "formal-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}"),
        ("input_json", "{\"agent_args\":{{ steps.formal-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "formal-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
          ("MR_STAGE", "formalize"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.formal-packet.output.data.packet_path }}")
        ]
      },
      .branch "repair-tooling" "{{ steps.formal-check.output.data.decision == 'implementation_gap' and steps.formal-packet.output.data.iteration < steps.formal-packet.output.data.iteration_limit }}" [
        .shell "tooling-context" {
          run := Runtime.directionContext,
          timeout := some 60,
          env := [
            ("MR_BASE_JSON", "{{ steps.formal-check.output.data.continuation_json }}"),
            ("MR_ROWS_JSON", "[]"),
            ("MR_ANCHOR_JSON", "{{ steps.formal-check.output.data | to_json }}"),
            ("MR_TASK", "Resolve the exact implementation obstacle from the surviving formal artifacts and compiler evidence. Supply the concrete corrected implementation or diagnosis for the next formalizer, preserving the exact target and permitted source writes.")
          ]
        },
        .call "recover" "mr-recovery" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}-recovery"),
          ("input_json", "{{ steps.tooling-context.output.data | to_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ] []
    ],
    .branch "interpret-exact-target" "{{ steps.formal-check.output.data.decision == 'candidate' }}" [
      .call "semantic" "mr-semantics" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-semantics"),
        ("input_json", "{{ steps.formal-check.output.data.continuation_json }}"),
        ("integration", "{{ inputs.integration }}")
      ]
    ] [],
    .branch "formal-exhausted" "{{ steps.formal-check.output.data.decision == 'implementation_gap' }}" [
      .shell "formal-exhausted-context" {
        run := Runtime.attemptContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ inputs.input_json }}"),
          ("MR_ROWS_JSON", "{{ [steps.recover.output] | to_json }}"),
          ("MR_ANCHOR_JSON", "{{ steps.formal-check.output.data | to_json }}"),
          ("MR_TASK", "The native formalize loop has ended while its mathematical continuation remains open. Distinguish an exhausted configured allowance from a mathematical obstruction or saturation. Preserve the exact target, all failed mechanisms, valid residue, current version and next concrete action. Return an external question or unresolved pause. Do not certify the goal or silently start another loop.")
        ]
      },
      .shell "formal-exhausted-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-exhaustion-{{ context.run_id }}"),
          ("MR_STAGE", "saturation"),
          ("MR_INPUT_JSON", "{{ steps.formal-exhausted-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "formal-exhausted-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-exhaustion"),
        ("input_json", "{\"agent_args\":{{ steps.formal-exhausted-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "formal-exhausted-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-exhaustion-{{ context.run_id }}"),
          ("MR_STAGE", "saturation"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.formal-exhausted-packet.output.data.packet_path }}")
        ]
      }
    ] []
  ],
  outputs := [
    ("decision", "{{ steps.formal-exhausted-check.output.data.decision | default(steps.semantic.output.decision) | default(steps.formal-check.output.data.decision) }}"),
    ("packet-path", "{{ steps.formal-exhausted-check.output.data.packet_path | default(steps.semantic.output.packet-path) | default(steps.formal-check.output.data.packet_path) }}"),
    ("result-path", "{{ steps.formal-exhausted-check.output.data.result_path | default(steps.semantic.output.result-path) | default(steps.formal-check.output.data.result_path) }}"),
    ("receipt-path", "{{ steps.formal-exhausted-check.output.data.receipt_path | default(steps.semantic.output.receipt-path) | default(steps.formal-check.output.data.receipt_path) }}"),
    ("scope-id", "{{ steps.formal-exhausted-check.output.data.scope_id | default(steps.semantic.output.scope-id) | default(steps.formal-check.output.data.scope_id) }}"),
    ("state", "{{ steps.formal-exhausted-check.output.data.state | default(steps.semantic.output.state) | default(steps.formal-check.output.data.state) }}"),
    ("items", "{{ steps.formal-exhausted-check.output.data.items | default(steps.semantic.output.items) | default(steps.formal-check.output.data.items) }}"),
    ("next-action", "{{ steps.formal-exhausted-check.output.data.next_action | default(steps.semantic.output.next-action) | default(steps.formal-check.output.data.next_action) }}"),
    ("subject", "{{ steps.formal-exhausted-check.output.data.subject | default(steps.semantic.output.subject) | default(steps.formal-check.output.data.subject) }}"),
    ("materials", "{{ steps.formal-exhausted-check.output.data.materials | default(steps.semantic.output.materials) | default(steps.formal-check.output.data.materials) }}"),
    ("result", "{{ steps.formal-exhausted-check.output.data.result | default(steps.semantic.output.result) | default(steps.formal-check.output.data.result) }}"),
    ("report-material", "{{ steps.formal-exhausted-check.output.data.report_material | default(steps.semantic.output.report-material) | default(steps.formal-check.output.data.report_material) }}"),
    ("material-json", "{{ steps.formal-exhausted-check.output.data.report_material | default(steps.semantic.output.report-material) | default(steps.formal-check.output.data.report_material) | to_json }}"),
    ("input-json", "{{ steps.formal-exhausted-check.output.data.continuation_json | default(steps.semantic.output.input-json) | default(steps.formal-check.output.data.continuation_json) }}")
  ]
}

end OpenMath.Extensions.Formalization
