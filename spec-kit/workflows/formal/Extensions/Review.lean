import Extension

namespace OpenMath.Extensions.Review
open Extension

def program : Extension.Program := {
  id := "mr-review",
  name := "Review and repair",
  version := "0.1.1",
  description := "Version-bound review, adjudication, exact-target repair, independent reconstruction, and explicit exhaustion.",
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
    .loop "review-repair-loop" "{{ steps.round.output.decision == 'repair' and steps.fix.output.decision == 'candidate' and steps.round.output.iteration < steps.round.output.iteration-limit and steps.repair-allowance.output.data.available }}" 32 [
      .call "round" "mr-review-round" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}"),
        ("input_json", "{{ steps.fix.output.input-json | default(inputs.input_json) }}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "repair-allowance" {
        run := Runtime.decision,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-repair-{{ context.run_id }}"),
          ("MR_STAGE", "repair"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_RESULT_JSON", "[]")
        ]
      },
      .branch "repair-valid-objections" "{{ steps.round.output.decision == 'repair' and steps.round.output.iteration < steps.round.output.iteration-limit and steps.repair-allowance.output.data.available }}" [
        .shell "repair-context" {
          run := Runtime.attemptContext,
          timeout := some 60,
          env := [
            ("MR_BASE_JSON", "{{ inputs.input_json }}"),
            ("MR_ROWS_JSON", "[]"),
            ("MR_ANCHOR_JSON", "{{ steps.round.output | to_json }}"),
            ("MR_TASK", "Apply the adjudicator's exact accepted findings and test every proposed remedy. Preserve the target and existing source/control interfaces.")
          ]
        },
        .call "fix" "mr-repair" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}-repair"),
          ("input_json", "{{ steps.repair-context.output.data | to_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ] []
    ],
    .branch "review-exhausted" "{{ steps.round.output.decision == 'repair' }}" [
      .shell "review-exhausted-context" {
        run := Runtime.attemptContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ inputs.input_json }}"),
          ("MR_ROWS_JSON", "{{ [steps.fix.output] | to_json }}"),
          ("MR_ANCHOR_JSON", "{{ steps.round.output | to_json }}"),
          ("MR_TASK", "The native review loop has ended with an unresolved mathematical finding or an exhausted review/repair allowance. Inspect the exact current candidate, preserved objections, attempted repairs and both remaining allowances. Distinguish a rejected mechanism from repetition and resource exhaustion. Return a precise different examination, external question or unresolved pause without certifying the target or silently restarting an exhausted loop.")
        ]
      },
      .shell "review-exhausted-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-exhaustion-{{ context.run_id }}"),
          ("MR_STAGE", "saturation"),
          ("MR_INPUT_JSON", "{{ steps.review-exhausted-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "review-exhausted-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-exhaustion"),
        ("input_json", "{\"agent_args\":{{ steps.review-exhausted-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "review-exhausted-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-exhaustion-{{ context.run_id }}"),
          ("MR_STAGE", "saturation"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.review-exhausted-packet.output.data.packet_path }}")
        ]
      }
    ] []
  ],
  outputs := [
    ("decision", "{{ steps.review-exhausted-check.output.data.decision | default(steps.round.output.decision) }}"),
    ("packet-path", "{{ steps.review-exhausted-check.output.data.packet_path | default(steps.round.output.packet-path) }}"),
    ("result-path", "{{ steps.review-exhausted-check.output.data.result_path | default(steps.round.output.result-path) }}"),
    ("receipt-path", "{{ steps.review-exhausted-check.output.data.receipt_path | default(steps.round.output.receipt-path) }}"),
    ("scope-id", "{{ steps.review-exhausted-check.output.data.scope_id | default(steps.round.output.scope-id) }}"),
    ("state", "{{ steps.review-exhausted-check.output.data.state | default(steps.round.output.state) }}"),
    ("items", "{{ steps.review-exhausted-check.output.data.items | default(steps.round.output.items) }}"),
    ("next-action", "{{ steps.review-exhausted-check.output.data.next_action | default(steps.round.output.next-action) }}"),
    ("subject", "{{ steps.review-exhausted-check.output.data.subject | default(steps.round.output.subject) }}"),
    ("materials", "{{ steps.review-exhausted-check.output.data.materials | default(steps.round.output.materials) }}"),
    ("result", "{{ steps.review-exhausted-check.output.data.result | default(steps.round.output.result) }}"),
    ("report-material", "{{ steps.review-exhausted-check.output.data.report_material | default(steps.round.output.report-material) }}"),
    ("material-json", "{{ steps.review-exhausted-check.output.data.report_material | default(steps.round.output.report-material) | to_json }}"),
    ("input-json", "{{ steps.review-exhausted-check.output.data.continuation_json | default(steps.round.output.input-json) }}")
  ]
}

end OpenMath.Extensions.Review
