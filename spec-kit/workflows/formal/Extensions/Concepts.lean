import Extension

namespace OpenMath.Extensions.Concepts
open Extension

def program : Extension.Program := {
  id := "mr-concepts",
  name := "Concept and definition search",
  version := "0.1.1",
  description := "Parallel abstraction proposals, nonvacuity probes, construction obligations and target-preserving integration.",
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
    .shell "design-packet" {
      run := Runtime.packet,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "concept"),
        ("MR_INPUT_JSON", "{\"task\":\"Propose mathematically distinct definitions or abstractions. Return task items with exact target maps, nonvacuity tests and consumer obligations; account for the full construction burden.\",\"subject\":{{ steps.bind.output.data.input.subject | to_json }},\"materials\":{{ steps.bind.output.data.input.materials | default([]) | to_json }},\"receipts\":{{ steps.bind.output.data.input.receipts | default([]) | to_json }},\"constraints\":{{ steps.bind.output.data.input.constraints | to_json }},\"formal_binding\":{{ steps.bind.output.data.input.formal_binding | to_json }},\"attack\":{{ steps.bind.output.data.input.attack | default('') | to_json }}}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
      ]
    },
    .call "design-work" "mr-execute" [
      ("campaign_dir", "{{ inputs.campaign_dir }}"),
      ("scope_id", "{{ inputs.scope_id }}"),
      ("input_json", "{\"agent_args\":{{ steps.design-packet.output.data.agent_args | to_json }}}"),
      ("integration", "{{ inputs.integration }}")
    ],
    .shell "design-check" {
      run := Runtime.check,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "concept"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_PACKET_PATH", "{{ steps.design-packet.output.data.packet_path }}")
      ]
    },
    .fanOut "definitions" (.expression "{{ steps.design-check.output.data.items }}") 4 (
      .call "definition" "mr-concept-task" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-{{ item.scope_id }}"),
        ("input_json", "{{ item | to_json }}"),
        ("integration", "{{ inputs.integration }}")
      ]),
    .fanIn "join-definitions" ["definitions"],
    .shell "definition-context" {
      run := Runtime.attemptContext,
      timeout := some 60,
      env := [
        ("MR_BASE_JSON", "{{ inputs.input_json }}"),
        ("MR_ROWS_JSON", "{{ steps.definitions.output.results | to_json }}"),
        ("MR_ANCHOR_JSON", "{{ steps.design-check.output.data | to_json }}"),
        ("MR_TASK", "Compare candidate definitions by the entire target construction, abstract implication and reconstruction burden. Check nonvacuity and every consumer. Retain failed probes and select only justified changes without changing the original target.")
      ]
    },
    .shell "select-definition-packet" {
      run := Runtime.packet,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "integrate"),
        ("MR_INPUT_JSON", "{{ steps.definition-context.output.data | to_json }}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
      ]
    },
    .call "select-definition-work" "mr-execute" [
      ("campaign_dir", "{{ inputs.campaign_dir }}"),
      ("scope_id", "{{ inputs.scope_id }}"),
      ("input_json", "{\"agent_args\":{{ steps.select-definition-packet.output.data.agent_args | to_json }}}"),
      ("integration", "{{ inputs.integration }}")
    ],
    .shell "select-definition-check" {
      run := Runtime.check,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "integrate"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_PACKET_PATH", "{{ steps.select-definition-packet.output.data.packet_path }}")
      ]
    }
  ],
  outputs := [
    ("decision", "{{ steps.select-definition-check.output.data.decision }}"),
    ("packet-path", "{{ steps.select-definition-check.output.data.packet_path }}"),
    ("result-path", "{{ steps.select-definition-check.output.data.result_path }}"),
    ("receipt-path", "{{ steps.select-definition-check.output.data.receipt_path }}"),
    ("scope-id", "{{ steps.select-definition-check.output.data.scope_id }}"),
    ("state", "{{ steps.select-definition-check.output.data.state }}"),
    ("items", "{{ steps.select-definition-check.output.data.items }}"),
    ("next-action", "{{ steps.select-definition-check.output.data.next_action }}"),
    ("subject", "{{ steps.select-definition-check.output.data.subject }}"),
    ("materials", "{{ steps.select-definition-check.output.data.materials }}"),
    ("result", "{{ steps.select-definition-check.output.data.result }}"),
    ("report-material", "{{ steps.select-definition-check.output.data.report_material }}"),
    ("material-json", "{{ steps.select-definition-check.output.data.report_material | to_json }}"),
    ("input-json", "{{ steps.select-definition-check.output.data.continuation_json }}")
  ]
}

end OpenMath.Extensions.Concepts
