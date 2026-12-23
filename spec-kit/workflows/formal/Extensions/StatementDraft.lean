import Extension

namespace OpenMath.Extensions.StatementDraft
open Extension

def program : Extension.Program := {
  id := "mr-statement-draft",
  name := "Independently draft statement interfaces",
  version := "0.1.1",
  description := "Recover principal statements and their deduction from authoritative mathematics without seeing another draft.",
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
    .shell "source-context" {
      run := Runtime.auditContext,
      timeout := some 60,
      env := [
        ("MR_INPUT_JSON", "{{ inputs.input_json }}"),
        ("MR_ALLOWED_KINDS", "[\"target\", \"statement\", \"definition\", \"background\", \"source\", \"candidate_proof\", \"formal_target\", \"formal_proof\", \"control\", \"construction\", \"prior_art\"]"),
        ("MR_EXAMINATION", "statement_draft")
      ]
    },
    .shell "draft-packet" {
      run := Runtime.packet,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "statement_draft"),
        ("MR_INPUT_JSON", "{{ steps.source-context.output.data | to_json }}"),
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
        ("MR_STAGE", "statement_draft"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_PACKET_PATH", "{{ steps.draft-packet.output.data.packet_path }}")
      ]
    }
  ],
  outputs := [
    ("decision", "{{ steps.draft-check.output.data.decision }}"),
    ("packet-path", "{{ steps.draft-check.output.data.packet_path }}"),
    ("result-path", "{{ steps.draft-check.output.data.result_path }}"),
    ("receipt-path", "{{ steps.draft-check.output.data.receipt_path }}"),
    ("scope-id", "{{ steps.draft-check.output.data.scope_id }}"),
    ("state", "{{ steps.draft-check.output.data.state }}"),
    ("items", "{{ steps.draft-check.output.data.items }}"),
    ("next-action", "{{ steps.draft-check.output.data.next_action }}"),
    ("subject", "{{ steps.draft-check.output.data.subject }}"),
    ("materials", "{{ steps.draft-check.output.data.materials }}"),
    ("result", "{{ steps.draft-check.output.data.result }}"),
    ("report-material", "{{ steps.draft-check.output.data.report_material }}"),
    ("material-json", "{{ steps.draft-check.output.data.report_material | to_json }}"),
    ("input-json", "{{ steps.draft-check.output.data.continuation_json }}"),
    ("next-input-json", "{{ steps.draft-check.output.data.next_input_json }}")
  ]
}

end OpenMath.Extensions.StatementDraft
