import Extension

namespace OpenMath.Extensions.Controls
open Extension

def program : Extension.Program := {
  id := "mr-controls",
  name := "Controls",
  version := "0.1.1",
  description := "Attack the fixed mechanism using the assigned controls; distinguish an invalid inference, a counterexample to the statement, an underpowered control and an operational problem.",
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
        ("MR_STAGE", "controls"),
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
        ("MR_STAGE", "controls"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_PACKET_PATH", "{{ steps.attempt-packet.output.data.packet_path }}")
      ]
    }
  ],
  outputs := [
    ("decision", "{{ steps.attempt-check.output.data.decision }}"),
    ("packet-path", "{{ steps.attempt-check.output.data.packet_path }}"),
    ("result-path", "{{ steps.attempt-check.output.data.result_path }}"),
    ("receipt-path", "{{ steps.attempt-check.output.data.receipt_path }}"),
    ("scope-id", "{{ steps.attempt-check.output.data.scope_id }}"),
    ("state", "{{ steps.attempt-check.output.data.state }}"),
    ("items", "{{ steps.attempt-check.output.data.items }}"),
    ("next-action", "{{ steps.attempt-check.output.data.next_action }}"),
    ("subject", "{{ steps.attempt-check.output.data.subject }}"),
    ("materials", "{{ steps.attempt-check.output.data.materials }}"),
    ("result", "{{ steps.attempt-check.output.data.result }}"),
    ("report-material", "{{ steps.attempt-check.output.data.report_material }}"),
    ("material-json", "{{ steps.attempt-check.output.data.report_material | to_json }}"),
    ("input-json", "{{ steps.attempt-check.output.data.continuation_json }}"),
    ("iteration", "{{ steps.attempt-packet.output.data.iteration }}"),
    ("iteration-limit", "{{ steps.attempt-packet.output.data.iteration_limit }}")
  ]
}

end OpenMath.Extensions.Controls
