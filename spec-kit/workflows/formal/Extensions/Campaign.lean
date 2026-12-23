import Extension

namespace OpenMath.Extensions.Campaign
open Extension

def program : Extension.Program := {
  id := "mr-campaign",
  name := "Mathematical research campaign",
  version := "0.1.1",
  description := "Fixed target and flexible research entry, exact native action handoffs, mathematical saturation routing within authorized bounds, and independent evidence-bound completion.",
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
    .shell "contract-packet" {
      run := Runtime.packet,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "contract"),
        ("MR_INPUT_JSON", "{\"task\":\"Inspect the immutable campaign contract and exact target. Confirm permitted sources, independence constraints, controls, completion standard, deliverables and resource bounds. Do not modify the contract.\",\"subject\":{{ steps.bind.output.data.input.subject | to_json }},\"materials\":{{ steps.bind.output.data.input.materials | default([]) | to_json }},\"receipts\":{{ steps.bind.output.data.input.receipts | default([]) | to_json }},\"constraints\":{{ steps.bind.output.data.input.constraints | to_json }},\"formal_binding\":{{ steps.bind.output.data.input.formal_binding | to_json }},\"attack\":{{ steps.bind.output.data.input.attack | default('') | to_json }}}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
      ]
    },
    .call "contract-work" "mr-execute" [
      ("campaign_dir", "{{ inputs.campaign_dir }}"),
      ("scope_id", "{{ inputs.scope_id }}"),
      ("input_json", "{\"agent_args\":{{ steps.contract-packet.output.data.agent_args | to_json }}}"),
      ("integration", "{{ inputs.integration }}")
    ],
    .shell "contract-check" {
      run := Runtime.check,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "contract"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_PACKET_PATH", "{{ steps.contract-packet.output.data.packet_path }}")
      ]
    },
    .branch "require-unambiguous-contract" "{{ steps.contract-check.output.data.decision != 'ready' }}" [
      .shell "stop-ambiguous-contract" {
        run := "exit 2",
        json := false,
        timeout := none
      }
    ] [],
    .shell "initial-direction-context" {
      run := Runtime.directionContext,
      timeout := some 60,
      env := [
        ("MR_BASE_JSON", "{{ inputs.input_json }}"),
        ("MR_ROWS_JSON", "[]"),
        ("MR_ANCHOR_JSON", "{{ steps.contract-check.output.data | to_json }}"),
        ("MR_TASK", "Choose the first concrete mathematical action for the supplied target, current artifacts, independence mode and permitted sources. Respect an explicitly requested entry action. Route to source work or formulation when needed; an existing candidate may go directly to its appropriate independent examination. Preserve source restrictions and the exact completion contract. Return next_action and a precise task or neutral attack, with deliberately selected materials and unchanged common controls.")
      ]
    },
    .shell "initial-director-packet" {
      run := Runtime.packet,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-initial-director-{{ context.run_id }}"),
        ("MR_STAGE", "integrate"),
        ("MR_INPUT_JSON", "{{ steps.initial-direction-context.output.data | to_json }}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
      ]
    },
    .call "initial-director-work" "mr-execute" [
      ("campaign_dir", "{{ inputs.campaign_dir }}"),
      ("scope_id", "{{ inputs.scope_id }}-initial-director"),
      ("input_json", "{\"agent_args\":{{ steps.initial-director-packet.output.data.agent_args | to_json }}}"),
      ("integration", "{{ inputs.integration }}")
    ],
    .shell "initial-director-check" {
      run := Runtime.check,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-initial-director-{{ context.run_id }}"),
        ("MR_STAGE", "integrate"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_PACKET_PATH", "{{ steps.initial-director-packet.output.data.packet_path }}")
      ]
    },
    .whileLoop "campaign-loop" "{{ (steps.director-check.output.data.next_action | default(steps.initial-director-check.output.data.next_action)) != 'close' and (steps.route-context.output.data.action | default('continue')) not in ['stop', 'none'] and (steps.director-packet.output.data.iteration | default(0)) < steps.contract-packet.output.data.bounds.campaign_rounds }}" 32 [
      .shell "cycle-input" {
        run := Runtime.decision,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-campaign-cycle-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_INPUT_JSON", "{{ steps.director-check.output.data.next_input_json | default(steps.initial-director-check.output.data.next_input_json) }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_RESULT_JSON", "[]")
        ]
      },
      .branch "assess-internal-saturation" "{{ steps.cycle-input.output.data.input.action in ['stop', 'none'] }}" [
        .shell "cycle-saturation-context" {
          run := Runtime.directionContext,
          timeout := some 60,
          env := [
            ("MR_BASE_JSON", "{{ steps.cycle-input.output.data.input | to_json }}"),
            ("MR_ROWS_JSON", "[]"),
            ("MR_ANCHOR_JSON", "null"),
            ("MR_TASK", "The director has proposed stopping or has no next action. Determine whether a different authorized examination can add mathematical information. Return continue with its exact actionable next_action and task/attack, external with the exact expert question, or pause with the unresolved obligation. Agreement counts do not establish saturation. The campaign still has its recorded remaining allowance.")
          ]
        },
        .shell "cycle-saturation-packet" {
          run := Runtime.packet,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-saturation-{{ steps.cycle-input.output.data.iteration }}-{{ context.run_id }}"),
            ("MR_STAGE", "saturation"),
            ("MR_INPUT_JSON", "{{ steps.cycle-saturation-context.output.data | to_json }}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
          ]
        },
        .call "cycle-saturation-work" "mr-execute" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}-saturation-{{ steps.cycle-input.output.data.iteration }}"),
          ("input_json", "{\"agent_args\":{{ steps.cycle-saturation-packet.output.data.agent_args | to_json }}}"),
          ("integration", "{{ inputs.integration }}")
        ],
        .shell "cycle-saturation-check" {
          run := Runtime.check,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-saturation-{{ steps.cycle-input.output.data.iteration }}-{{ context.run_id }}"),
            ("MR_STAGE", "saturation"),
            ("MR_INPUT_JSON", "{}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
            ("MR_PACKET_PATH", "{{ steps.cycle-saturation-packet.output.data.packet_path }}")
          ]
        }
      ] [],
      .shell "route-context" {
        run := "uv run --project .specify/extensions/mathematical-research python -c 'import json,os\n" ++
          "x=json.loads(os.environ[\"MR_DIRECTED_JSON\"])\n" ++
          "if x.get(\"action\") in [\"stop\",\"none\"]:\n" ++
          "    assessment=json.loads(os.environ[\"MR_ASSESSMENT_JSON\"])\n" ++
          "    x=json.loads(assessment[\"next_input_json\"])\n" ++
          "    if assessment[\"decision\"]==\"external\": x[\"action\"]=\"external\"\n" ++
          "    elif assessment[\"decision\"]==\"pause\": x[\"action\"]=\"none\"\n" ++
          "    else:\n" ++
          "        if x.get(\"action\") in [None,\"\",\"stop\",\"none\",\"close\"]: raise ValueError(\"A continuation requires a concrete permitted research action\")\n" ++
          "print(json.dumps(x,ensure_ascii=False))'",
        timeout := some 60,
        env := [
          ("MR_DIRECTED_JSON", "{{ steps.cycle-input.output.data.input | to_json }}"),
          ("MR_ASSESSMENT_JSON", "{{ steps.cycle-saturation-check.output.data | to_json }}")
        ]
      },
      .branch "perform-next-action" "{{ steps.route-context.output.data.action not in ['close', 'stop', 'none'] }}" [
        .call "next-action" "mr-dispatch" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}-action-{{ steps.cycle-input.output.data.iteration }}"),
          ("input_json", "{{ steps.route-context.output.data | to_json }}"),
          ("integration", "{{ inputs.integration }}")
        ],
        .shell "director-context" {
          run := Runtime.directionContext,
          timeout := some 60,
          env := [
            ("MR_BASE_JSON", "{{ steps.route-context.output.data | to_json }}"),
            ("MR_ROWS_JSON", "[]"),
            ("MR_ANCHOR_JSON", "{{ steps.next-action.output | to_json }}"),
            ("MR_TASK", "Inspect the returned action and the relevant accumulated receipt ancestry against the original target. Preserve every unresolved finding, failed-route mechanism, common control and dependency interface. Choose the next concrete action and supply its task or neutral attack. Reopen affected consumers only. Use close solely to propose the final independent completion assessment, never because a process or loop ended.")
          ]
        },
        .shell "director-packet" {
          run := Runtime.packet,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-campaign-cycle-{{ context.run_id }}"),
            ("MR_STAGE", "integrate"),
            ("MR_INPUT_JSON", "{{ steps.director-context.output.data | to_json }}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
          ]
        },
        .call "director-work" "mr-execute" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}-campaign-cycle"),
          ("input_json", "{\"agent_args\":{{ steps.director-packet.output.data.agent_args | to_json }}}"),
          ("integration", "{{ inputs.integration }}")
        ],
        .shell "director-check" {
          run := Runtime.check,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-campaign-cycle-{{ context.run_id }}"),
            ("MR_STAGE", "integrate"),
            ("MR_INPUT_JSON", "{}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
            ("MR_PACKET_PATH", "{{ steps.director-packet.output.data.packet_path }}")
          ]
        }
      ] []
    ],
    .branch "assess-exhausted-campaign" "{{ (steps.director-check.output.data.next_action | default(steps.initial-director-check.output.data.next_action)) != 'close' and (steps.route-context.output.data.action | default('continue')) not in ['stop', 'none'] }}" [
      .shell "boundary-context" {
        run := Runtime.directionContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.director-check.output.data.next_input_json | default(steps.initial-director-check.output.data.next_input_json) }}"),
          ("MR_ROWS_JSON", "[]"),
          ("MR_ANCHOR_JSON", "null"),
          ("MR_TASK", "The configured campaign allowance has been consumed while the exact goal remains open. Identify the precise remaining obligation and distinguish resource exhaustion from mathematical repetition. Prepare an external question if useful. A proposed internal continuation is retained for a separately authorized attempt and cannot reset this allowance. Do not certify the original goal from exhaustion.")
        ]
      },
      .shell "boundary-saturation-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-boundary-{{ context.run_id }}"),
          ("MR_STAGE", "saturation"),
          ("MR_INPUT_JSON", "{{ steps.boundary-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "boundary-saturation-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-boundary"),
        ("input_json", "{\"agent_args\":{{ steps.boundary-saturation-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "boundary-saturation-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-boundary-{{ context.run_id }}"),
          ("MR_STAGE", "saturation"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.boundary-saturation-packet.output.data.packet_path }}")
        ]
      },
      .branch "prepare-boundary-external-question" "{{ steps.boundary-saturation-check.output.data.decision == 'external' }}" [
        .call "boundary-external" "mr-external" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}-boundary-external"),
          ("input_json", "{{ steps.boundary-saturation-check.output.data.continuation_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ] []
    ] [],
    .shell "closure-context" {
      run := "uv run --project .specify/extensions/mathematical-research python -c 'import json,os\n" ++
        "x=json.loads(os.environ[\"MR_DIRECTOR_JSON\"])\n" ++
        "route=json.loads(os.environ[\"MR_ROUTE_JSON\"])\n" ++
        "if route is not None and route.get(\"action\") in [\"stop\",\"none\"]: x=route\n" ++
        "boundary=json.loads(os.environ[\"MR_BOUNDARY_JSON\"])\n" ++
        "external=json.loads(os.environ[\"MR_EXTERNAL_JSON\"])\n" ++
        "if boundary is not None: x=json.loads(boundary[\"continuation_json\"])\n" ++
        "if external is not None: x=json.loads(external[\"input-json\"])\n" ++
        "x[\"task\"]=os.environ[\"MR_TASK\"]\n" ++
        "print(json.dumps(x,ensure_ascii=False))'",
      timeout := some 60,
      env := [
        ("MR_DIRECTOR_JSON", "{{ steps.director-check.output.data.next_input_json | default(steps.initial-director-check.output.data.next_input_json) }}"),
        ("MR_ROUTE_JSON", "{{ steps.route-context.output.data | to_json }}"),
        ("MR_BOUNDARY_JSON", "{{ steps.boundary-saturation-check.output.data | to_json }}"),
        ("MR_EXTERNAL_JSON", "{{ steps.boundary-external.output | to_json }}"),
        ("MR_TASK", "Assess the original immutable target and every required deliverable against the full verified receipt dependency closure. Inspect actual arguments, current examinations and the evidence for every adverse-finding disposition. Propose proved or refuted only with the matching native formal binding and independent semantic agreement, or delivered for the requested report. Preserve unresolved or cancelled when the completion condition is unmet. The finish guard executes the trusted native proof check.")
      ]
    },
    .shell "closure-packet" {
      run := Runtime.packet,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-closure-{{ context.run_id }}"),
        ("MR_STAGE", "close"),
        ("MR_INPUT_JSON", "{{ steps.closure-context.output.data | to_json }}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
      ]
    },
    .call "closure-work" "mr-execute" [
      ("campaign_dir", "{{ inputs.campaign_dir }}"),
      ("scope_id", "{{ inputs.scope_id }}-closure"),
      ("input_json", "{\"agent_args\":{{ steps.closure-packet.output.data.agent_args | to_json }}}"),
      ("integration", "{{ inputs.integration }}")
    ],
    .shell "closure-check" {
      run := Runtime.check,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-closure-{{ context.run_id }}"),
        ("MR_STAGE", "close"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_PACKET_PATH", "{{ steps.closure-packet.output.data.packet_path }}")
      ]
    },
    .shell "finish" {
      run := Runtime.finish,
      timeout := some 1800,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-closure-{{ context.run_id }}"),
        ("MR_STAGE", "close"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_RESULT_JSON", "[{{ steps.closure-check.output.data.receipt_path | to_json }}]")
      ]
    }
  ],
  outputs := [
    ("decision", "{{ steps.finish.output.data.decision }}"),
    ("resolved", "{{ steps.finish.output.data.resolved }}"),
    ("receipt-path", "{{ steps.closure-check.output.data.receipt_path }}"),
    ("completion-path", "{{ steps.finish.output.data.completion_path | default('') }}")
  ]
}

end OpenMath.Extensions.Campaign
