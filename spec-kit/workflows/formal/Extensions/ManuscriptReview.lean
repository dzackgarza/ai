import Extension

namespace OpenMath.Extensions.ManuscriptReview
open Extension

def program : Extension.Program := {
  id := "mr-manuscript-review",
  name := "Independently examine a manuscript",
  version := "0.1.1",
  description := "Separate source fidelity, prose claims, statement ownership and cold reading, followed by mathematical adjudication.",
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
    .fanOut "reviewers" (.literal ["fidelity", "prose", "ownership", "fresh_read"]) 4 (
      .call "reviewer" "mr-manuscript-review-task" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-{{ item }}"),
        ("input_json", "{{ inputs.input_json }}"),
        ("integration", "{{ inputs.integration }}"),
        ("examination", "{{ item }}")
      ]),
    .fanIn "join-reviewers" ["reviewers"],
    .shell "findings-context" {
      run := Runtime.research "context findings",
      timeout := some 60,
      env := [
        ("MR_BASE_JSON", "{{ inputs.input_json }}"),
        ("MR_ROWS_JSON", "{{ steps.reviewers.output.results | to_json }}"),
        ("MR_ANCHOR_JSON", "null"),
        ("MR_TASK", "Adjudicate the independently preserved source-fidelity, prose, statement-ownership and cold-reader findings for this exact integrated manuscript. Judge each diagnosis and remedy separately. A correct objection requires a complete correction; rejecting an objection requires mathematical evidence and a fresh confirmation of its assigned question. Return clear only when each required examination is currently clear for the same manuscript. Return repair for an expository correction, and unresolved with a concrete repair/explore action when a source-proof gap requires mathematical work. A favorable majority does not discharge a finding."),
        ("MR_ATTACK", "Assess the source-fidelity, prose, statement-ownership and cold-reader obligations of this exact integrated manuscript separately. Require current clear evidence for each; rejection of an objection still requires independent confirmation of its assigned question. For a concrete expository correction return repair with next_action explain. For an underlying source-proof gap return unresolved with next_action repair, explore, or sources as mathematically appropriate. Decide by the actual arguments, not by a majority or the writer interpretation.")
      ]
    },
    .shell "adjudication-packet" {
      run := Runtime.packet,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "adjudicate"),
        ("MR_INPUT_JSON", "{{ steps.findings-context.output.data | to_json }}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
      ]
    },
    .call "adjudication-work" "mr-execute" [
      ("campaign_dir", "{{ inputs.campaign_dir }}"),
      ("scope_id", "{{ inputs.scope_id }}"),
      ("input_json", "{\"agent_args\":{{ steps.adjudication-packet.output.data.agent_args | to_json }}}"),
      ("integration", "{{ inputs.integration }}")
    ],
    .shell "adjudication-check" {
      run := Runtime.check,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "adjudicate"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_PACKET_PATH", "{{ steps.adjudication-packet.output.data.packet_path }}")
      ]
    }
  ],
  outputs := [
    ("decision", "{{ steps.adjudication-check.output.data.decision }}"),
    ("packet-path", "{{ steps.adjudication-check.output.data.packet_path }}"),
    ("result-path", "{{ steps.adjudication-check.output.data.result_path }}"),
    ("receipt-path", "{{ steps.adjudication-check.output.data.receipt_path }}"),
    ("scope-id", "{{ steps.adjudication-check.output.data.scope_id }}"),
    ("state", "{{ steps.adjudication-check.output.data.state }}"),
    ("items", "{{ steps.adjudication-check.output.data.items }}"),
    ("next-action", "{{ steps.adjudication-check.output.data.next_action }}"),
    ("subject", "{{ steps.adjudication-check.output.data.subject }}"),
    ("materials", "{{ steps.adjudication-check.output.data.materials }}"),
    ("result", "{{ steps.adjudication-check.output.data.result }}"),
    ("report-material", "{{ steps.adjudication-check.output.data.report_material }}"),
    ("material-json", "{{ steps.adjudication-check.output.data.report_material | to_json }}"),
    ("input-json", "{{ steps.adjudication-check.output.data.continuation_json }}"),
    ("next-input-json", "{{ steps.adjudication-check.output.data.next_input_json }}")
  ]
}

end OpenMath.Extensions.ManuscriptReview
