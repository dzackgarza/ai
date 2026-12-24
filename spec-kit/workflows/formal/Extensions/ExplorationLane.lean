import Extension

namespace OpenMath.Extensions.ExplorationLane
open Extension

def program : Extension.Program := {
  id := "mr-exploration-lane",
  name := "Adaptive exploration lane",
  version := "0.1.3",
  description := "After each completed mathematical assignment, consult frozen same-wave results and choose one useful successor while other lanes continue. Native bounded iteration owns execution; current assignments are metadata, not mathematical evidence.",
  inputs := [
    .required "campaign_dir",
    .required "scope_id",
    .optional "input_json" "{}",
    .optional "integration" "auto",
    .required "portfolio_id",
    .optional "controls_json" "[]"
  ],
  steps := [
    .loop "lane" "{{ steps.successor.output.data.continue }}" 32 [
      .shell "assignment-start" {
        run := Runtime.decision,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-director-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_INPUT_JSON", "{{ steps.successor.output.data.input_json | default(inputs.input_json) }}"),
          ("MR_RESULT_JSON", "[]"),
          ("MR_PORTFOLIO_ID", "{{ inputs.portfolio_id }}"),
          ("MR_PORTFOLIO_EVENT", "start"),
          ("MR_PORTFOLIO_ASSIGNMENT", "{{ inputs.scope_id }}-unit-{{ steps.lane-director-packet.output.data.iteration | default(0) }}")
        ]
      },
      .call "branch-work" "mr-branch" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-unit-{{ steps.lane-director-packet.output.data.iteration | default(0) }}"),
        ("input_json", "{{ steps.assignment-start.output.data.input | to_json }}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "return-context" {
        run := Runtime.research "context return",
        timeout := some 60,
        env := [
          ("MR_ASSIGNMENT_JSON", "{{ steps.assignment-start.output.data.input | to_json }}"),
          ("MR_RETURN_JSON", "{{ steps.branch-work.output | to_json }}")
        ]
      },
      .shell "assignment-returned" {
        run := Runtime.decision,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-director-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_INPUT_JSON", "{{ steps.return-context.output.data | to_json }}"),
          ("MR_RESULT_JSON", "[{{ steps.branch-work.output.receipt-path | to_json }}]"),
          ("MR_PORTFOLIO_ID", "{{ inputs.portfolio_id }}"),
          ("MR_PORTFOLIO_EVENT", "returned"),
          ("MR_PORTFOLIO_ASSIGNMENT", "{{ inputs.scope_id }}-unit-{{ steps.lane-director-packet.output.data.iteration | default(0) }}")
        ]
      },
      .shell "direction-context" {
        run := Runtime.research "context direction-task",
        timeout := some 60,
        env := [
          ("MR_DIRECTOR_JSON", "{{ steps.assignment-returned.output.data.director_input | to_json }}"),
          ("MR_TASK", "Inspect the just-returned mathematical argument and the already frozen same-wave results before choosing this lane's next question. Other original lanes may still be active: do not wait for them or assume their conclusions. The portfolio snapshot distinguishes completed evidence from current assignment metadata; inspect actual preserved arguments, not status labels or confidence. Use the fixed target, common controls, source ancestry, exact obstructions, and every valid incidental result. Compare active questions to avoid redundant identical work; deliberate independent methods remain distinct assignments. A stale snapshot is not an atomic global allocation.\nChoose whether this available lane should extend a surviving construction, investigate a specific bottleneck exposed elsewhere, reuse an obstructed route's valid residue, combine compatible inputs, or stop because no useful distinct assignment is currently available. Derive the next question from the mathematics. A new unit must change the precise question, mechanism, or available mathematical input; never rename an exhausted unchanged task to reset its allowance. Preserve the current mathematical subject unless the successor explicitly poses a different obligation related to the original target. Do not replace it with an unrelated sibling subject.\nFor one immediate successor return exactly one item with action explore, a precise task, a complete selected subject, deliberately selected typed materials, and predecessor receipts. It executes through mr-branch, which preserves its own controls, examination and repair. Select only the arguments and sources that worker needs. Carry every obstruction that bears on the successor mechanism as deliberately selected failure material: its exact failed step, surviving deductions, and the changed input or argument that makes further work useful. Never pass the portfolio snapshot or the director's allocation commentary as worker background. Every successor retains the original common controls and verified evidence ancestry. Use next_action explore only with that item. To stop this lane return items [] and next_action none, preserving the reason and any pending useful question in the report. Accepted refers to completion of this allocation decision, not truth or completion of the research target. At the last remaining lane turn, preserve the proposed continuation for the campaign and return no immediate successor. An actual branch return informs allocation whether it is a candidate, counterexample, precise obstruction, useful incidental result, or operational interruption; do not require proof success before learning from it.")
        ]
      },
      .shell "lane-director-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-director-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_INPUT_JSON", "{{ steps.direction-context.output.data | to_json }}")
        ]
      },
      .call "lane-director-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-director"),
        ("input_json", "{\"agent_args\":{{ steps.lane-director-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "lane-director-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-director-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_PACKET_PATH", "{{ steps.lane-director-packet.output.data.packet_path }}")
        ]
      },
      .shell "successor" {
        run := Runtime.research "context successor",
        timeout := some 60,
        env := [
          ("MR_DIRECTOR_RETURN_JSON", "{{ steps.lane-director-check.output.data | to_json }}"),
          ("MR_DIRECTOR_INPUT_JSON", "{{ steps.direction-context.output.data | to_json }}"),
          ("MR_CONTROLS_JSON", "{{ inputs.controls_json }}"),
          ("MR_PORTFOLIO_SNAPSHOT", "{{ steps.assignment-returned.output.data.portfolio_snapshot }}"),
          ("MR_LANE_SCOPE", "{{ inputs.scope_id }}"),
          ("MR_ROUND", "{{ steps.lane-director-packet.output.data.iteration }}"),
          ("MR_LIMIT", "{{ steps.lane-director-packet.output.data.iteration_limit }}")
        ]
      }
    ]
  ],
  outputs := [
    ("decision", "{{ steps.lane-director-check.output.data.decision }}"),
    ("packet-path", "{{ steps.lane-director-check.output.data.packet_path }}"),
    ("result-path", "{{ steps.lane-director-check.output.data.result_path }}"),
    ("receipt-path", "{{ steps.lane-director-check.output.data.receipt_path }}"),
    ("scope-id", "{{ steps.lane-director-check.output.data.scope_id }}"),
    ("state", "{{ steps.lane-director-check.output.data.state }}"),
    ("items", "{{ steps.lane-director-check.output.data.items }}"),
    ("next-action", "{{ steps.lane-director-check.output.data.next_action }}"),
    ("subject", "{{ steps.lane-director-check.output.data.subject }}"),
    ("materials", "{{ steps.lane-director-check.output.data.materials }}"),
    ("result", "{{ steps.lane-director-check.output.data.result }}"),
    ("report-material", "{{ steps.lane-director-check.output.data.report_material }}"),
    ("input-json", "{{ steps.lane-director-check.output.data.continuation_json }}"),
    ("material-json", "{{ steps.lane-director-check.output.data.report_material | to_json }}"),
    ("iteration", "{{ steps.lane-director-packet.output.data.iteration }}"),
    ("iteration-limit", "{{ steps.lane-director-packet.output.data.iteration_limit }}")
  ]
}

end OpenMath.Extensions.ExplorationLane
