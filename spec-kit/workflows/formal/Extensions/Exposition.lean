import Extension

namespace OpenMath.Extensions.Exposition
open Extension

def program : Extension.Program := {
  id := "mr-exposition",
  name := "Mathematical exposition",
  version := "0.1.1",
  description := "Independent statement drafts and clause reconciliation, diagnostic sections, introduction last, and distinct examinations of the integrated manuscript.",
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
    .call "statement-surface" "mr-statement-surface" [
      ("campaign_dir", "{{ inputs.campaign_dir }}"),
      ("scope_id", "{{ inputs.scope_id }}-statements"),
      ("input_json", "{{ inputs.input_json }}"),
      ("integration", "{{ inputs.integration }}")
    ],
    .branch "opening-after-accepted-prerequisite" "{{ steps.statement-surface.output.decision == 'clear' }}" [
      .shell "opening-planning-context" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.statement-surface.output.input-json }}"),
          ("MR_ROWS_JSON", "[]"),
          ("MR_ANCHOR_JSON", "null"),
          ("MR_TASK", "Use the independently reconciled and clause-audited statement surface. Plan the opening as one coherent unit with necessary definitions, principal statements, exact deduction of the original target and proof architecture. Carry the source proof and subject.statement_surface into the section task. Do not redraft the mathematical contract while writing prose.")
        ]
      },
      .shell "opening-plan-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-opening-plan-{{ context.run_id }}"),
          ("MR_RETURNS_TO", "one-unit"),
          ("MR_STAGE", "write"),
          ("MR_INPUT_JSON", "{{ steps.opening-planning-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "opening-plan-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-opening-plan"),
        ("input_json", "{\"agent_args\":{{ steps.opening-plan-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "opening-plan-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-opening-plan-{{ context.run_id }}"),
          ("MR_STAGE", "write"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.opening-plan-packet.output.data.packet_path }}")
        ]
      },
      .shell "opening-require-unit-count" {
        run := "test \"$MR_UNIT_COUNT\" -eq 1",
        json := false,
        timeout := some 30,
        env := [
          ("MR_UNIT_COUNT", "{{ steps.opening-plan-check.output.data.items | length | to_json }}")
        ]
      },
      .fanOut "opening-units" (.expression "{{ steps.opening-plan-check.output.data.items }}") 4 (
        .call "opening-unit" "mr-section" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}-opening-{{ item.scope_id }}"),
          ("input_json", "{{ item | to_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]),
      .fanIn "opening-join" ["opening-units"],
      .shell "opening-integration-context" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.statement-surface.output.input-json }}"),
          ("MR_ROWS_JSON", "{{ steps.opening-units.output.results | to_json }}"),
          ("MR_ANCHOR_JSON", "{{ steps.opening-plan-check.output.data | to_json }}"),
          ("MR_TASK", "Integrate this phase plan and examined unit proposals into the actual versioned manuscript. Inspect every unit disposition, reconcile producer/consumer uses, and record the actual manuscript destination of every fixed statement-surface clause. Return accepted only when the phase obligations and required unit examinations are clear. A failed section or mathematical gap returns to its exact owner. Preserve the original target and the approved subject.statement_surface bytes; changing its mathematical clauses requires a fresh clause audit. The final assembled manuscript will receive source-fidelity, prose, ownership and cold-reader examinations after this integration.")
        ]
      },
      .shell "opening-integrate-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-opening-integrate-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_INPUT_JSON", "{{ steps.opening-integration-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "opening-integrate-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-opening-integrate"),
        ("input_json", "{\"agent_args\":{{ steps.opening-integrate-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "opening-integrate-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-opening-integrate-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.opening-integrate-packet.output.data.packet_path }}")
        ]
      }
    ] [],
    .branch "pilots-after-accepted-prerequisite" "{{ steps.opening-integrate-check.output.data.decision == 'accepted' }}" [
      .shell "pilots-planning-context" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.statement-surface.output.input-json }}"),
          ("MR_ROWS_JSON", "[]"),
          ("MR_ANCHOR_JSON", "{{ steps.opening-integrate-check.output.data | to_json }}"),
          ("MR_TASK", "Plan the most diagnostic pilot proof units, up to two when the manuscript has that many distinct difficult units. Test the intended detail standard, notation, clause correspondence and difficult interfaces before expanding the manuscript. Return only actual pilot units, with authoritative sources, fixed statement surface and consumer interfaces in every item.")
        ]
      },
      .shell "pilots-plan-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-pilots-plan-{{ context.run_id }}"),
          ("MR_RETURNS_TO", "pilot-units"),
          ("MR_STAGE", "write"),
          ("MR_INPUT_JSON", "{{ steps.pilots-planning-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "pilots-plan-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-pilots-plan"),
        ("input_json", "{\"agent_args\":{{ steps.pilots-plan-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "pilots-plan-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-pilots-plan-{{ context.run_id }}"),
          ("MR_STAGE", "write"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.pilots-plan-packet.output.data.packet_path }}")
        ]
      },
      .shell "pilots-require-unit-count" {
        run := "test \"$MR_UNIT_COUNT\" -le 2",
        json := false,
        timeout := some 30,
        env := [
          ("MR_UNIT_COUNT", "{{ steps.pilots-plan-check.output.data.items | length | to_json }}")
        ]
      },
      .fanOut "pilots-units" (.expression "{{ steps.pilots-plan-check.output.data.items }}") 4 (
        .call "pilots-unit" "mr-section" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}-pilots-{{ item.scope_id }}"),
          ("input_json", "{{ item | to_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]),
      .fanIn "pilots-join" ["pilots-units"],
      .shell "pilots-integration-context" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.statement-surface.output.input-json }}"),
          ("MR_ROWS_JSON", "{{ steps.pilots-units.output.results | to_json }}"),
          ("MR_ANCHOR_JSON", "{{ steps.pilots-plan-check.output.data | to_json }}"),
          ("MR_TASK", "Integrate this phase plan and examined unit proposals into the actual versioned manuscript. Inspect every unit disposition, reconcile producer/consumer uses, and record the actual manuscript destination of every fixed statement-surface clause. Return accepted only when the phase obligations and required unit examinations are clear. A failed section or mathematical gap returns to its exact owner. Preserve the original target and the approved subject.statement_surface bytes; changing its mathematical clauses requires a fresh clause audit. The final assembled manuscript will receive source-fidelity, prose, ownership and cold-reader examinations after this integration.")
        ]
      },
      .shell "pilots-integrate-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-pilots-integrate-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_INPUT_JSON", "{{ steps.pilots-integration-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "pilots-integrate-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-pilots-integrate"),
        ("input_json", "{\"agent_args\":{{ steps.pilots-integrate-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "pilots-integrate-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-pilots-integrate-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.pilots-integrate-packet.output.data.packet_path }}")
        ]
      }
    ] [],
    .branch "body-after-accepted-prerequisite" "{{ steps.pilots-integrate-check.output.data.decision == 'accepted' }}" [
      .shell "body-planning-context" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.statement-surface.output.input-json }}"),
          ("MR_ROWS_JSON", "[]"),
          ("MR_ANCHOR_JSON", "{{ steps.pilots-integrate-check.output.data | to_json }}"),
          ("MR_TASK", "Partition the remaining actual dependency closure into mathematically coherent proof units with exact producer/consumer interfaces. Use the compiler-derived closure for formal sources, and inspect the proof dependencies for informal sources. Return only runnable remaining proof sections, carrying sources, the fixed statement surface and lessons from the pilots into each item.")
        ]
      },
      .shell "body-plan-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-body-plan-{{ context.run_id }}"),
          ("MR_STAGE", "write"),
          ("MR_INPUT_JSON", "{{ steps.body-planning-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "body-plan-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-body-plan"),
        ("input_json", "{\"agent_args\":{{ steps.body-plan-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "body-plan-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-body-plan-{{ context.run_id }}"),
          ("MR_STAGE", "write"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.body-plan-packet.output.data.packet_path }}")
        ]
      },
      .fanOut "body-units" (.expression "{{ steps.body-plan-check.output.data.items }}") 4 (
        .call "body-unit" "mr-section" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}-body-{{ item.scope_id }}"),
          ("input_json", "{{ item | to_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]),
      .fanIn "body-join" ["body-units"],
      .shell "body-integration-context" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.statement-surface.output.input-json }}"),
          ("MR_ROWS_JSON", "{{ steps.body-units.output.results | to_json }}"),
          ("MR_ANCHOR_JSON", "{{ steps.body-plan-check.output.data | to_json }}"),
          ("MR_TASK", "Integrate this phase plan and examined unit proposals into the actual versioned manuscript. Inspect every unit disposition, reconcile producer/consumer uses, and record the actual manuscript destination of every fixed statement-surface clause. Return accepted only when the phase obligations and required unit examinations are clear. A failed section or mathematical gap returns to its exact owner. Preserve the original target and the approved subject.statement_surface bytes; changing its mathematical clauses requires a fresh clause audit. The final assembled manuscript will receive source-fidelity, prose, ownership and cold-reader examinations after this integration.")
        ]
      },
      .shell "body-integrate-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-body-integrate-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_INPUT_JSON", "{{ steps.body-integration-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "body-integrate-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-body-integrate"),
        ("input_json", "{\"agent_args\":{{ steps.body-integrate-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "body-integrate-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-body-integrate-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.body-integrate-packet.output.data.packet_path }}")
        ]
      }
    ] [],
    .branch "introduction-after-accepted-prerequisite" "{{ steps.body-integrate-check.output.data.decision == 'accepted' }}" [
      .shell "introduction-planning-context" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.statement-surface.output.input-json }}"),
          ("MR_ROWS_JSON", "[]"),
          ("MR_ANCHOR_JSON", "{{ steps.body-integrate-check.output.data | to_json }}"),
          ("MR_TASK", "The principal statements and proof sections are fixed and examined. Plan the introduction, abstract, contribution and provenance account last, with no stronger informal claim. Supply one coherent unit with its authoritative statement surface and final proof contents.")
        ]
      },
      .shell "introduction-plan-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-introduction-plan-{{ context.run_id }}"),
          ("MR_RETURNS_TO", "one-unit"),
          ("MR_STAGE", "write"),
          ("MR_INPUT_JSON", "{{ steps.introduction-planning-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "introduction-plan-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-introduction-plan"),
        ("input_json", "{\"agent_args\":{{ steps.introduction-plan-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "introduction-plan-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-introduction-plan-{{ context.run_id }}"),
          ("MR_STAGE", "write"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.introduction-plan-packet.output.data.packet_path }}")
        ]
      },
      .shell "introduction-require-unit-count" {
        run := "test \"$MR_UNIT_COUNT\" -eq 1",
        json := false,
        timeout := some 30,
        env := [
          ("MR_UNIT_COUNT", "{{ steps.introduction-plan-check.output.data.items | length | to_json }}")
        ]
      },
      .fanOut "introduction-units" (.expression "{{ steps.introduction-plan-check.output.data.items }}") 4 (
        .call "introduction-unit" "mr-section" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}-introduction-{{ item.scope_id }}"),
          ("input_json", "{{ item | to_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]),
      .fanIn "introduction-join" ["introduction-units"],
      .shell "introduction-integration-context" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.statement-surface.output.input-json }}"),
          ("MR_ROWS_JSON", "{{ steps.introduction-units.output.results | to_json }}"),
          ("MR_ANCHOR_JSON", "{{ steps.introduction-plan-check.output.data | to_json }}"),
          ("MR_TASK", "Integrate this phase plan and examined unit proposals into the actual versioned manuscript. Inspect every unit disposition, reconcile producer/consumer uses, and record the actual manuscript destination of every fixed statement-surface clause. Return accepted only when the phase obligations and required unit examinations are clear. A failed section or mathematical gap returns to its exact owner. Preserve the original target and the approved subject.statement_surface bytes; changing its mathematical clauses requires a fresh clause audit. The final assembled manuscript will receive source-fidelity, prose, ownership and cold-reader examinations after this integration.")
        ]
      },
      .shell "introduction-integrate-packet" {
        run := Runtime.packet,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-introduction-integrate-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_INPUT_JSON", "{{ steps.introduction-integration-context.output.data | to_json }}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
        ]
      },
      .call "introduction-integrate-work" "mr-execute" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-introduction-integrate"),
        ("input_json", "{\"agent_args\":{{ steps.introduction-integrate-packet.output.data.agent_args | to_json }}}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .shell "introduction-integrate-check" {
        run := Runtime.check,
        env := [
          ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
          ("MR_SCOPE_ID", "{{ inputs.scope_id }}-introduction-integrate-{{ context.run_id }}"),
          ("MR_STAGE", "integrate"),
          ("MR_INPUT_JSON", "{}"),
          ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
          ("MR_PACKET_PATH", "{{ steps.introduction-integrate-packet.output.data.packet_path }}")
        ]
      }
    ] [],
    .branch "read-complete-manuscript" "{{ steps.introduction-integrate-check.output.data.decision == 'accepted' }}" [
      .shell "whole-manuscript-context" {
        run := Runtime.planningContext,
        timeout := some 60,
        env := [
          ("MR_BASE_JSON", "{{ steps.statement-surface.output.input-json }}"),
          ("MR_ROWS_JSON", "[]"),
          ("MR_ANCHOR_JSON", "{{ steps.introduction-integrate-check.output.data | to_json }}"),
          ("MR_TASK", "Examine the actual final integrated manuscript against its fixed statement surface and source proof. Read all requested deliverables and resolve cross-unit definitions, deductions, clauses and explanatory assertions. Preserve the precise unresolved question if source mathematics requires repair.")
        ]
      },
      .call "whole-manuscript-review" "mr-manuscript-review" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-whole-manuscript"),
        ("input_json", "{{ steps.whole-manuscript-context.output.data | to_json }}"),
        ("integration", "{{ inputs.integration }}")
      ],
      .branch "repair-integrated-manuscript" "{{ steps.whole-manuscript-review.output.decision == 'repair' and steps.whole-manuscript-review.output.next-action == 'explain' }}" [
        .shell "whole-repair-context" {
          run := Runtime.planningContext,
          timeout := some 60,
          env := [
            ("MR_BASE_JSON", "{{ steps.whole-manuscript-context.output.data | to_json }}"),
            ("MR_ROWS_JSON", "{{ [steps.whole-manuscript-review.output] | to_json }}"),
            ("MR_ANCHOR_JSON", "{{ steps.introduction-integrate-check.output.data | to_json }}"),
            ("MR_TASK", "Repair the exact findings in the entire integrated manuscript. Preserve the fixed target, approved statement surface, all proof units and source correspondences. Make the complete correction in a proposal, integrate it, and obtain current independent examinations. Do not substitute a repaired isolated section for the full required manuscript.")
          ]
        },
        .call "whole-manuscript-repair" "mr-section" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}-whole-repair"),
          ("input_json", "{{ steps.whole-repair-context.output.data | to_json }}"),
          ("integration", "{{ inputs.integration }}")
        ]
      ] []
    ] []
  ],
  outputs := [
    ("decision", "{{ steps.whole-manuscript-repair.output.decision | default(steps.whole-manuscript-review.output.decision) | default(steps.introduction-integrate-check.output.data.decision) | default(steps.body-integrate-check.output.data.decision) | default(steps.pilots-integrate-check.output.data.decision) | default(steps.opening-integrate-check.output.data.decision) | default(steps.statement-surface.output.decision) }}"),
    ("packet-path", "{{ steps.whole-manuscript-repair.output.packet-path | default(steps.whole-manuscript-review.output.packet-path) | default(steps.introduction-integrate-check.output.data.packet_path) | default(steps.body-integrate-check.output.data.packet_path) | default(steps.pilots-integrate-check.output.data.packet_path) | default(steps.opening-integrate-check.output.data.packet_path) | default(steps.statement-surface.output.packet-path) }}"),
    ("result-path", "{{ steps.whole-manuscript-repair.output.result-path | default(steps.whole-manuscript-review.output.result-path) | default(steps.introduction-integrate-check.output.data.result_path) | default(steps.body-integrate-check.output.data.result_path) | default(steps.pilots-integrate-check.output.data.result_path) | default(steps.opening-integrate-check.output.data.result_path) | default(steps.statement-surface.output.result-path) }}"),
    ("receipt-path", "{{ steps.whole-manuscript-repair.output.receipt-path | default(steps.whole-manuscript-review.output.receipt-path) | default(steps.introduction-integrate-check.output.data.receipt_path) | default(steps.body-integrate-check.output.data.receipt_path) | default(steps.pilots-integrate-check.output.data.receipt_path) | default(steps.opening-integrate-check.output.data.receipt_path) | default(steps.statement-surface.output.receipt-path) }}"),
    ("scope-id", "{{ steps.whole-manuscript-repair.output.scope-id | default(steps.whole-manuscript-review.output.scope-id) | default(steps.introduction-integrate-check.output.data.scope_id) | default(steps.body-integrate-check.output.data.scope_id) | default(steps.pilots-integrate-check.output.data.scope_id) | default(steps.opening-integrate-check.output.data.scope_id) | default(steps.statement-surface.output.scope-id) }}"),
    ("state", "{{ steps.whole-manuscript-repair.output.state | default(steps.whole-manuscript-review.output.state) | default(steps.introduction-integrate-check.output.data.state) | default(steps.body-integrate-check.output.data.state) | default(steps.pilots-integrate-check.output.data.state) | default(steps.opening-integrate-check.output.data.state) | default(steps.statement-surface.output.state) }}"),
    ("items", "{{ steps.whole-manuscript-repair.output.items | default(steps.whole-manuscript-review.output.items) | default(steps.introduction-integrate-check.output.data.items) | default(steps.body-integrate-check.output.data.items) | default(steps.pilots-integrate-check.output.data.items) | default(steps.opening-integrate-check.output.data.items) | default(steps.statement-surface.output.items) }}"),
    ("next-action", "{{ steps.whole-manuscript-repair.output.next-action | default(steps.whole-manuscript-review.output.next-action) | default(steps.introduction-integrate-check.output.data.next_action) | default(steps.body-integrate-check.output.data.next_action) | default(steps.pilots-integrate-check.output.data.next_action) | default(steps.opening-integrate-check.output.data.next_action) | default(steps.statement-surface.output.next-action) }}"),
    ("subject", "{{ steps.whole-manuscript-repair.output.subject | default(steps.whole-manuscript-review.output.subject) | default(steps.introduction-integrate-check.output.data.subject) | default(steps.body-integrate-check.output.data.subject) | default(steps.pilots-integrate-check.output.data.subject) | default(steps.opening-integrate-check.output.data.subject) | default(steps.statement-surface.output.subject) }}"),
    ("materials", "{{ steps.whole-manuscript-repair.output.materials | default(steps.whole-manuscript-review.output.materials) | default(steps.introduction-integrate-check.output.data.materials) | default(steps.body-integrate-check.output.data.materials) | default(steps.pilots-integrate-check.output.data.materials) | default(steps.opening-integrate-check.output.data.materials) | default(steps.statement-surface.output.materials) }}"),
    ("result", "{{ steps.whole-manuscript-repair.output.result | default(steps.whole-manuscript-review.output.result) | default(steps.introduction-integrate-check.output.data.result) | default(steps.body-integrate-check.output.data.result) | default(steps.pilots-integrate-check.output.data.result) | default(steps.opening-integrate-check.output.data.result) | default(steps.statement-surface.output.result) }}"),
    ("report-material", "{{ steps.whole-manuscript-repair.output.report-material | default(steps.whole-manuscript-review.output.report-material) | default(steps.introduction-integrate-check.output.data.report_material) | default(steps.body-integrate-check.output.data.report_material) | default(steps.pilots-integrate-check.output.data.report_material) | default(steps.opening-integrate-check.output.data.report_material) | default(steps.statement-surface.output.report-material) }}"),
    ("material-json", "{{ steps.whole-manuscript-repair.output.report-material | default(steps.whole-manuscript-review.output.report-material) | default(steps.introduction-integrate-check.output.data.report_material) | default(steps.body-integrate-check.output.data.report_material) | default(steps.pilots-integrate-check.output.data.report_material) | default(steps.opening-integrate-check.output.data.report_material) | default(steps.statement-surface.output.report-material) | to_json }}"),
    ("input-json", "{{ steps.whole-manuscript-repair.output.input-json | default(steps.whole-manuscript-review.output.input-json) | default(steps.introduction-integrate-check.output.data.continuation_json) | default(steps.body-integrate-check.output.data.continuation_json) | default(steps.pilots-integrate-check.output.data.continuation_json) | default(steps.opening-integrate-check.output.data.continuation_json) | default(steps.statement-surface.output.input-json) }}"),
    ("next-input-json", "{{ steps.whole-manuscript-repair.output.next-input-json | default(steps.whole-manuscript-review.output.next-input-json) | default(steps.introduction-integrate-check.output.data.next_input_json) | default(steps.body-integrate-check.output.data.next_input_json) | default(steps.pilots-integrate-check.output.data.next_input_json) | default(steps.opening-integrate-check.output.data.next_input_json) | default(steps.statement-surface.output.next-input-json) }}")
  ]
}

end OpenMath.Extensions.Exposition
