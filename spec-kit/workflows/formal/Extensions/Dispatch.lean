import Extension

namespace OpenMath.Extensions.Dispatch
open Extension

def program : Extension.Program := {
  id := "mr-dispatch",
  name := "Dispatch the next mathematical action",
  version := "0.1.1",
  description := "A native switch over the explicit checked next action, with private child scope and fixed installed workflow targets.",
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
    .switch "route" "{{ steps.bind.output.data.input.action }}" [
      ("sources", [
        .call "route-sources" "mr-sources" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("formulate", [
        .call "route-formulate" "mr-formulation" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("explore", [
        .call "route-explore" "mr-exploration" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("continue", [
        .call "route-continue" "mr-exploration" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("controls", [
        .call "route-controls" "mr-controls" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("review", [
        .call "route-review" "mr-review" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("reconstruct", [
        .call "route-reconstruct" "mr-reconstruction" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("repair", [
        .call "route-repair" "mr-repair" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("formalize", [
        .call "route-formalize" "mr-formalization" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("semantics", [
        .call "route-semantics" "mr-semantics" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("explain", [
        .call "route-explain" "mr-exposition" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("simplify", [
        .call "route-simplify" "mr-simplification" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("concepts", [
        .call "route-concepts" "mr-concepts" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("external", [
        .call "route-external" "mr-external" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("recover", [
        .call "route-recover" "mr-recovery" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ]),
      ("integrate", [
        .call "route-integrate" "mr-integration" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{{ inputs.input_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ])
    ] [
      .shell "reject-unknown-route" {
        run := "exit 2",
        json := false,
        timeout := none
      }
    ]
  ],
  outputs := [
    ("decision", "{{ steps.route-sources.output.decision | default(steps.route-formulate.output.decision) | default(steps.route-explore.output.decision) | default(steps.route-continue.output.decision) | default(steps.route-controls.output.decision) | default(steps.route-review.output.decision) | default(steps.route-reconstruct.output.decision) | default(steps.route-repair.output.decision) | default(steps.route-formalize.output.decision) | default(steps.route-semantics.output.decision) | default(steps.route-explain.output.decision) | default(steps.route-simplify.output.decision) | default(steps.route-concepts.output.decision) | default(steps.route-external.output.decision) | default(steps.route-recover.output.decision) | default(steps.route-integrate.output.decision) }}"),
    ("packet-path", "{{ steps.route-sources.output.packet-path | default(steps.route-formulate.output.packet-path) | default(steps.route-explore.output.packet-path) | default(steps.route-continue.output.packet-path) | default(steps.route-controls.output.packet-path) | default(steps.route-review.output.packet-path) | default(steps.route-reconstruct.output.packet-path) | default(steps.route-repair.output.packet-path) | default(steps.route-formalize.output.packet-path) | default(steps.route-semantics.output.packet-path) | default(steps.route-explain.output.packet-path) | default(steps.route-simplify.output.packet-path) | default(steps.route-concepts.output.packet-path) | default(steps.route-external.output.packet-path) | default(steps.route-recover.output.packet-path) | default(steps.route-integrate.output.packet-path) }}"),
    ("result-path", "{{ steps.route-sources.output.result-path | default(steps.route-formulate.output.result-path) | default(steps.route-explore.output.result-path) | default(steps.route-continue.output.result-path) | default(steps.route-controls.output.result-path) | default(steps.route-review.output.result-path) | default(steps.route-reconstruct.output.result-path) | default(steps.route-repair.output.result-path) | default(steps.route-formalize.output.result-path) | default(steps.route-semantics.output.result-path) | default(steps.route-explain.output.result-path) | default(steps.route-simplify.output.result-path) | default(steps.route-concepts.output.result-path) | default(steps.route-external.output.result-path) | default(steps.route-recover.output.result-path) | default(steps.route-integrate.output.result-path) }}"),
    ("receipt-path", "{{ steps.route-sources.output.receipt-path | default(steps.route-formulate.output.receipt-path) | default(steps.route-explore.output.receipt-path) | default(steps.route-continue.output.receipt-path) | default(steps.route-controls.output.receipt-path) | default(steps.route-review.output.receipt-path) | default(steps.route-reconstruct.output.receipt-path) | default(steps.route-repair.output.receipt-path) | default(steps.route-formalize.output.receipt-path) | default(steps.route-semantics.output.receipt-path) | default(steps.route-explain.output.receipt-path) | default(steps.route-simplify.output.receipt-path) | default(steps.route-concepts.output.receipt-path) | default(steps.route-external.output.receipt-path) | default(steps.route-recover.output.receipt-path) | default(steps.route-integrate.output.receipt-path) }}"),
    ("scope-id", "{{ steps.route-sources.output.scope-id | default(steps.route-formulate.output.scope-id) | default(steps.route-explore.output.scope-id) | default(steps.route-continue.output.scope-id) | default(steps.route-controls.output.scope-id) | default(steps.route-review.output.scope-id) | default(steps.route-reconstruct.output.scope-id) | default(steps.route-repair.output.scope-id) | default(steps.route-formalize.output.scope-id) | default(steps.route-semantics.output.scope-id) | default(steps.route-explain.output.scope-id) | default(steps.route-simplify.output.scope-id) | default(steps.route-concepts.output.scope-id) | default(steps.route-external.output.scope-id) | default(steps.route-recover.output.scope-id) | default(steps.route-integrate.output.scope-id) }}"),
    ("state", "{{ steps.route-sources.output.state | default(steps.route-formulate.output.state) | default(steps.route-explore.output.state) | default(steps.route-continue.output.state) | default(steps.route-controls.output.state) | default(steps.route-review.output.state) | default(steps.route-reconstruct.output.state) | default(steps.route-repair.output.state) | default(steps.route-formalize.output.state) | default(steps.route-semantics.output.state) | default(steps.route-explain.output.state) | default(steps.route-simplify.output.state) | default(steps.route-concepts.output.state) | default(steps.route-external.output.state) | default(steps.route-recover.output.state) | default(steps.route-integrate.output.state) }}"),
    ("items", "{{ steps.route-sources.output.items | default(steps.route-formulate.output.items) | default(steps.route-explore.output.items) | default(steps.route-continue.output.items) | default(steps.route-controls.output.items) | default(steps.route-review.output.items) | default(steps.route-reconstruct.output.items) | default(steps.route-repair.output.items) | default(steps.route-formalize.output.items) | default(steps.route-semantics.output.items) | default(steps.route-explain.output.items) | default(steps.route-simplify.output.items) | default(steps.route-concepts.output.items) | default(steps.route-external.output.items) | default(steps.route-recover.output.items) | default(steps.route-integrate.output.items) }}"),
    ("next-action", "{{ steps.route-sources.output.next-action | default(steps.route-formulate.output.next-action) | default(steps.route-explore.output.next-action) | default(steps.route-continue.output.next-action) | default(steps.route-controls.output.next-action) | default(steps.route-review.output.next-action) | default(steps.route-reconstruct.output.next-action) | default(steps.route-repair.output.next-action) | default(steps.route-formalize.output.next-action) | default(steps.route-semantics.output.next-action) | default(steps.route-explain.output.next-action) | default(steps.route-simplify.output.next-action) | default(steps.route-concepts.output.next-action) | default(steps.route-external.output.next-action) | default(steps.route-recover.output.next-action) | default(steps.route-integrate.output.next-action) }}"),
    ("subject", "{{ steps.route-sources.output.subject | default(steps.route-formulate.output.subject) | default(steps.route-explore.output.subject) | default(steps.route-continue.output.subject) | default(steps.route-controls.output.subject) | default(steps.route-review.output.subject) | default(steps.route-reconstruct.output.subject) | default(steps.route-repair.output.subject) | default(steps.route-formalize.output.subject) | default(steps.route-semantics.output.subject) | default(steps.route-explain.output.subject) | default(steps.route-simplify.output.subject) | default(steps.route-concepts.output.subject) | default(steps.route-external.output.subject) | default(steps.route-recover.output.subject) | default(steps.route-integrate.output.subject) }}"),
    ("materials", "{{ steps.route-sources.output.materials | default(steps.route-formulate.output.materials) | default(steps.route-explore.output.materials) | default(steps.route-continue.output.materials) | default(steps.route-controls.output.materials) | default(steps.route-review.output.materials) | default(steps.route-reconstruct.output.materials) | default(steps.route-repair.output.materials) | default(steps.route-formalize.output.materials) | default(steps.route-semantics.output.materials) | default(steps.route-explain.output.materials) | default(steps.route-simplify.output.materials) | default(steps.route-concepts.output.materials) | default(steps.route-external.output.materials) | default(steps.route-recover.output.materials) | default(steps.route-integrate.output.materials) }}"),
    ("result", "{{ steps.route-sources.output.result | default(steps.route-formulate.output.result) | default(steps.route-explore.output.result) | default(steps.route-continue.output.result) | default(steps.route-controls.output.result) | default(steps.route-review.output.result) | default(steps.route-reconstruct.output.result) | default(steps.route-repair.output.result) | default(steps.route-formalize.output.result) | default(steps.route-semantics.output.result) | default(steps.route-explain.output.result) | default(steps.route-simplify.output.result) | default(steps.route-concepts.output.result) | default(steps.route-external.output.result) | default(steps.route-recover.output.result) | default(steps.route-integrate.output.result) }}"),
    ("report-material", "{{ steps.route-sources.output.report-material | default(steps.route-formulate.output.report-material) | default(steps.route-explore.output.report-material) | default(steps.route-continue.output.report-material) | default(steps.route-controls.output.report-material) | default(steps.route-review.output.report-material) | default(steps.route-reconstruct.output.report-material) | default(steps.route-repair.output.report-material) | default(steps.route-formalize.output.report-material) | default(steps.route-semantics.output.report-material) | default(steps.route-explain.output.report-material) | default(steps.route-simplify.output.report-material) | default(steps.route-concepts.output.report-material) | default(steps.route-external.output.report-material) | default(steps.route-recover.output.report-material) | default(steps.route-integrate.output.report-material) }}"),
    ("material-json", "{{ steps.route-sources.output.material-json | default(steps.route-formulate.output.material-json) | default(steps.route-explore.output.material-json) | default(steps.route-continue.output.material-json) | default(steps.route-controls.output.material-json) | default(steps.route-review.output.material-json) | default(steps.route-reconstruct.output.material-json) | default(steps.route-repair.output.material-json) | default(steps.route-formalize.output.material-json) | default(steps.route-semantics.output.material-json) | default(steps.route-explain.output.material-json) | default(steps.route-simplify.output.material-json) | default(steps.route-concepts.output.material-json) | default(steps.route-external.output.material-json) | default(steps.route-recover.output.material-json) | default(steps.route-integrate.output.material-json) }}"),
    ("input-json", "{{ steps.route-sources.output.input-json | default(steps.route-formulate.output.input-json) | default(steps.route-explore.output.input-json) | default(steps.route-continue.output.input-json) | default(steps.route-controls.output.input-json) | default(steps.route-review.output.input-json) | default(steps.route-reconstruct.output.input-json) | default(steps.route-repair.output.input-json) | default(steps.route-formalize.output.input-json) | default(steps.route-semantics.output.input-json) | default(steps.route-explain.output.input-json) | default(steps.route-simplify.output.input-json) | default(steps.route-concepts.output.input-json) | default(steps.route-external.output.input-json) | default(steps.route-recover.output.input-json) | default(steps.route-integrate.output.input-json) }}")
  ]
}

end OpenMath.Extensions.Dispatch
