import Extension

namespace OpenMath.Extensions.Exploration
open Extension

def program : Extension.Program := {
  id := "mr-exploration",
  name := "Parallel exploration",
  version := "0.1.3",
  description := "Distant seeds start bounded concurrent lanes with common controls. Each returned assignment can redirect its available lane using frozen same-wave mathematics while other lanes continue; final integration inspects the complete retained evidence.",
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
    .shell "seed-packet" {
      run := Runtime.packet,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "seeds"),
        ("MR_INPUT_JSON", "{\"task\":\"Design distant mechanism seeds with the same fixed target and controls. Return at most the configured parallel_branches initial items, each with unique scope_id, explicit materials, subject and one discriminating task. Preserve further seed ideas and their mathematical rationale in the report for later lane allocation. Every selected lane may continue adaptively after a return; do not pad the first allocation with redundant questions. Include prior refutations; do not reseed an unchanged failed mechanism.\",\"subject\":{{ steps.bind.output.data.input.subject | to_json }},\"materials\":{{ steps.bind.output.data.input.materials | default([]) | to_json }},\"receipts\":{{ steps.bind.output.data.input.receipts | default([]) | to_json }},\"constraints\":{{ steps.bind.output.data.input.constraints | to_json }},\"formal_binding\":{{ steps.bind.output.data.input.formal_binding | to_json }},\"attack\":{{ steps.bind.output.data.input.attack | default('') | to_json }}}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
      ]
    },
    .call "seed-work" "mr-execute" [
      ("campaign_dir", "{{ inputs.campaign_dir }}"),
      ("scope_id", "{{ inputs.scope_id }}"),
      ("input_json", "{\"agent_args\":{{ steps.seed-packet.output.data.agent_args | to_json }}}"),
      ("integration", "{{ inputs.integration }}")
    ],
    .shell "seed-check" {
      run := Runtime.check,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "seeds"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_PACKET_PATH", "{{ steps.seed-packet.output.data.packet_path }}")
      ]
    },
    .shell "common-controls" {
      run := "uv run --project .specify/extensions/mathematical-research python -c 'import json,os\n" ++
        "from pathlib import Path\n" ++
        "base=json.loads(os.environ[\"MR_BASE_JSON\"])\n" ++
        "items=json.loads(os.environ[\"MR_ITEMS_JSON\"])\n" ++
        "shared=json.loads(os.environ[\"MR_SHARED_MATERIALS_JSON\"])\n" ++
        "controls=list({(m[\"path\"],m[\"kind\"]):m for m in [*base.get(\"materials\",[]),*shared] if m[\"kind\"]==\"control\"}.values())\n" ++
        "limit=int(os.environ[\"MR_LANE_LIMIT\"])\n" ++
        "selected=items[:limit]\n" ++
        "for item in selected:\n" ++
        "    item[\"materials\"]=list({(m[\"path\"],m[\"kind\"]):m for m in [*controls,*item.get(\"materials\",[])]}.values())\n" ++
        "    if base.get(\"formal_binding\") is not None: item.setdefault(\"formal_binding\",base[\"formal_binding\"])\n" ++
        "print(json.dumps({\"portfolio_id\":Path(os.environ[\"MR_SEED_RECEIPT\"]).parent.name,\"controls\":controls,\"items\":selected,\"retained_seed_count\":len(items)-len(selected)},ensure_ascii=False))'",
      timeout := some 60,
      env := [
        ("MR_BASE_JSON", "{{ inputs.input_json }}"),
        ("MR_ITEMS_JSON", "{{ steps.seed-check.output.data.items | to_json }}"),
        ("MR_SHARED_MATERIALS_JSON", "{{ steps.seed-check.output.data.materials | to_json }}"),
        ("MR_SEED_RECEIPT", "{{ steps.seed-check.output.data.receipt_path }}"),
        ("MR_LANE_LIMIT", "{{ steps.seed-packet.output.data.bounds.parallel_branches }}")
      ]
    },
    .fanOut "branches" (.expression "{{ steps.common-controls.output.data.items }}") 4 (
      .call "branch" "mr-exploration-lane" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-{{ item.scope_id }}"),
        ("input_json", "{{ item | to_json }}"),
        ("integration", "{{ inputs.integration }}"),
        ("portfolio_id", "{{ steps.common-controls.output.data.portfolio_id }}"),
        ("controls_json", "{{ steps.common-controls.output.data.controls | to_json }}")
      ]),
    .fanIn "join-branches" ["branches"],
    .shell "collection-context" {
      run := Runtime.attemptContext,
      timeout := some 60,
      env := [
        ("MR_BASE_JSON", "{{ inputs.input_json }}"),
        ("MR_ROWS_JSON", "{{ steps.branches.output.results | to_json }}"),
        ("MR_ANCHOR_JSON", "{{ steps.seed-check.output.data | to_json }}"),
        ("MR_TASK", "Compare every completed lane and its full receipt ancestry against the exact target and common controls. Lanes may have pursued successive questions and used earlier frozen results from other lanes; inspect all retained candidates, obstructions, controls and reviews, not merely each lane director's last summary. Preserve every failed mechanism and incidental result, including seed ideas not selected initially. Assemble only compatible conclusions. Select the next concrete mathematical action. A newly assembled or changed argument needs its own review; do not repeat review of an unchanged already examined snapshot. A finished lane or exhausted allowance does not close the original target.")
      ]
    },
    .shell "collect-packet" {
      run := Runtime.packet,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "integrate"),
        ("MR_INPUT_JSON", "{{ steps.collection-context.output.data | to_json }}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
      ]
    },
    .call "collect-work" "mr-execute" [
      ("campaign_dir", "{{ inputs.campaign_dir }}"),
      ("scope_id", "{{ inputs.scope_id }}"),
      ("input_json", "{\"agent_args\":{{ steps.collect-packet.output.data.agent_args | to_json }}}"),
      ("integration", "{{ inputs.integration }}")
    ],
    .shell "collect-check" {
      run := Runtime.check,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "integrate"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_PACKET_PATH", "{{ steps.collect-packet.output.data.packet_path }}")
      ]
    }
  ],
  outputs := [
    ("decision", "{{ steps.collect-check.output.data.decision }}"),
    ("packet-path", "{{ steps.collect-check.output.data.packet_path }}"),
    ("result-path", "{{ steps.collect-check.output.data.result_path }}"),
    ("receipt-path", "{{ steps.collect-check.output.data.receipt_path }}"),
    ("scope-id", "{{ steps.collect-check.output.data.scope_id }}"),
    ("state", "{{ steps.collect-check.output.data.state }}"),
    ("items", "{{ steps.collect-check.output.data.items }}"),
    ("next-action", "{{ steps.collect-check.output.data.next_action }}"),
    ("subject", "{{ steps.collect-check.output.data.subject }}"),
    ("materials", "{{ steps.collect-check.output.data.materials }}"),
    ("result", "{{ steps.collect-check.output.data.result }}"),
    ("report-material", "{{ steps.collect-check.output.data.report_material }}"),
    ("material-json", "{{ steps.collect-check.output.data.report_material | to_json }}"),
    ("input-json", "{{ steps.collect-check.output.data.continuation_json }}")
  ]
}

end OpenMath.Extensions.Exploration
