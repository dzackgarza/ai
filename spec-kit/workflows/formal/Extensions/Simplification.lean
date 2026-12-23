import Extension

namespace OpenMath.Extensions.Simplification
open Extension

def program : Extension.Program := {
  id := "mr-simplification",
  name := "Audited simplification",
  version := "0.1.1",
  description := "Construct and adversarially audit a full-burden simplification; retain refuted mechanisms without accepting them.",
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
    .shell "simplification-packet" {
      run := Runtime.packet,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "simplify"),
        ("MR_INPUT_JSON", "{\"task\":\"Propose a complete target-preserving simplification and seriously try to break it. Name every changed consumer, new lemma, parameter loss, and total mathematical work saved or introduced.\",\"subject\":{{ steps.bind.output.data.input.subject | to_json }},\"materials\":{{ steps.bind.output.data.input.materials | default([]) | to_json }},\"receipts\":{{ steps.bind.output.data.input.receipts | default([]) | to_json }},\"constraints\":{{ steps.bind.output.data.input.constraints | to_json }},\"formal_binding\":{{ steps.bind.output.data.input.formal_binding | to_json }},\"attack\":{{ steps.bind.output.data.input.attack | default('') | to_json }}}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
      ]
    },
    .call "simplification-work" "mr-execute" [
      ("campaign_dir", "{{ inputs.campaign_dir }}"),
      ("scope_id", "{{ inputs.scope_id }}"),
      ("input_json", "{\"agent_args\":{{ steps.simplification-packet.output.data.agent_args | to_json }}}"),
      ("integration", "{{ inputs.integration }}")
    ],
    .shell "simplification-check" {
      run := Runtime.check,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "simplify"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_PACKET_PATH", "{{ steps.simplification-packet.output.data.packet_path }}")
      ]
    },
    .branch "audit-proposed-simplification" "{{ steps.simplification-check.output.data.decision == 'candidate' }}" [
      .call "audit" "mr-review" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-audit"),
        ("input_json", "{{ steps.simplification-check.output.data.continuation_json }}"),
        ("integration", "{{ inputs.integration }}")
      ]
    ] []
  ],
  outputs := [
    ("decision", "{{ steps.audit.output.decision | default(steps.simplification-check.output.data.decision) }}"),
    ("packet-path", "{{ steps.audit.output.packet-path | default(steps.simplification-check.output.data.packet_path) }}"),
    ("result-path", "{{ steps.audit.output.result-path | default(steps.simplification-check.output.data.result_path) }}"),
    ("receipt-path", "{{ steps.audit.output.receipt-path | default(steps.simplification-check.output.data.receipt_path) }}"),
    ("scope-id", "{{ steps.audit.output.scope-id | default(steps.simplification-check.output.data.scope_id) }}"),
    ("state", "{{ steps.audit.output.state | default(steps.simplification-check.output.data.state) }}"),
    ("items", "{{ steps.audit.output.items | default(steps.simplification-check.output.data.items) }}"),
    ("next-action", "{{ steps.audit.output.next-action | default(steps.simplification-check.output.data.next_action) }}"),
    ("subject", "{{ steps.audit.output.subject | default(steps.simplification-check.output.data.subject) }}"),
    ("materials", "{{ steps.audit.output.materials | default(steps.simplification-check.output.data.materials) }}"),
    ("result", "{{ steps.audit.output.result | default(steps.simplification-check.output.data.result) }}"),
    ("report-material", "{{ steps.audit.output.report-material | default(steps.simplification-check.output.data.report_material) }}"),
    ("material-json", "{{ steps.audit.output.report-material | default(steps.simplification-check.output.data.report_material) | to_json }}"),
    ("input-json", "{{ steps.audit.output.input-json | default(steps.simplification-check.output.data.continuation_json) }}")
  ]
}

end OpenMath.Extensions.Simplification
