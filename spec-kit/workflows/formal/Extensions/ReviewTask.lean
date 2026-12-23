import Extension

namespace OpenMath.Extensions.ReviewTask
open Extension

def program : Extension.Program := {
  id := "mr-review-task",
  name := "Review",
  version := "0.1.2",
  description := "Run one fresh proof-visible examination or statement-only reconstruction, preserving the exact subject and the role-specific information boundary.",
  inputs := [
    .required "campaign_dir",
    .optional "scope_id" "campaign",
    .optional "input_json" "{}",
    .optional "integration" "auto",
    .optional "examination" "review" ["review", "reconstruct"]
  ],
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
    .switch "examination" "{{ inputs.examination }}" [
      ("review", [
        .shell "allowed-context" {
          run := Runtime.allowedContext,
          timeout := some 60,
          env := [
            ("MR_INPUT_JSON", "{{ inputs.input_json }}"),
            ("MR_ALLOWED_KINDS", "[\"target\", \"statement\", \"definition\", \"background\", \"source\", \"control\", \"candidate_proof\", \"construction\", \"formal_target\", \"formal_proof\", \"statement_surface\"]")
          ]
        },
        .shell "attempt-packet" {
          run := Runtime.packet,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
            ("MR_STAGE", "review"),
            ("MR_INPUT_JSON", "{{ steps.allowed-context.output.data | to_json }}"),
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
            ("MR_STAGE", "review"),
            ("MR_INPUT_JSON", "{}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
            ("MR_PACKET_PATH", "{{ steps.attempt-packet.output.data.packet_path }}")
          ]
        }
      ]),
      ("reconstruct", [
        .call "independent-derivation" "mr-reconstruction" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ])
    ] [
      .shell "reject-unknown-examination" {
        run := "exit 2",
        json := false,
        timeout := none
      }
    ]
  ],
  outputs := [
    ("decision", "{{ steps.attempt-check.output.data.decision | default(steps.independent-derivation.output.decision) }}"),
    ("packet-path", "{{ steps.attempt-check.output.data.packet_path | default(steps.independent-derivation.output.packet-path) }}"),
    ("result-path", "{{ steps.attempt-check.output.data.result_path | default(steps.independent-derivation.output.result-path) }}"),
    ("receipt-path", "{{ steps.attempt-check.output.data.receipt_path | default(steps.independent-derivation.output.receipt-path) }}"),
    ("scope-id", "{{ steps.attempt-check.output.data.scope_id | default(steps.independent-derivation.output.scope-id) }}"),
    ("state", "{{ steps.attempt-check.output.data.state | default(steps.independent-derivation.output.state) }}"),
    ("items", "{{ steps.attempt-check.output.data.items | default(steps.independent-derivation.output.items) }}"),
    ("next-action", "{{ steps.attempt-check.output.data.next_action | default(steps.independent-derivation.output.next-action) }}"),
    ("subject", "{{ steps.attempt-check.output.data.subject | default(steps.independent-derivation.output.subject) }}"),
    ("materials", "{{ steps.attempt-check.output.data.materials | default(steps.independent-derivation.output.materials) }}"),
    ("result", "{{ steps.attempt-check.output.data.result | default(steps.independent-derivation.output.result) }}"),
    ("report-material", "{{ steps.attempt-check.output.data.report_material | default(steps.independent-derivation.output.report-material) }}"),
    ("material-json", "{{ steps.attempt-check.output.data.report_material | default(steps.independent-derivation.output.report-material) | to_json }}"),
    ("input-json", "{{ steps.attempt-check.output.data.continuation_json | default(steps.independent-derivation.output.input-json) }}"),
    ("iteration", "{{ steps.attempt-packet.output.data.iteration | default(steps.independent-derivation.output.iteration) }}"),
    ("iteration-limit", "{{ steps.attempt-packet.output.data.iteration_limit | default(steps.independent-derivation.output.iteration-limit) }}")
  ]
}

end OpenMath.Extensions.ReviewTask
