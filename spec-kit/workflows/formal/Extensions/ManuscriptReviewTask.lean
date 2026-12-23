import Extension

namespace OpenMath.Extensions.ManuscriptReviewTask
open Extension

def program : Extension.Program := {
  id := "mr-manuscript-review-task",
  name := "Examine one manuscript obligation",
  version := "0.1.2",
  description := "Use a separate permitted context for clause fidelity, source fidelity, prose, ownership, or cold reading.",
  inputs := [
    .required "campaign_dir",
    .optional "scope_id" "campaign",
    .optional "input_json" "{}",
    .optional "integration" "auto",
    .optional "examination" "fidelity"
  ],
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
    .switch "examination" "{{ inputs.examination }}" [
      ("clause_audit", [
        .shell "clause-audit-context" {
          run := Runtime.auditContext,
          timeout := some 60,
          env := [
            ("MR_INPUT_JSON", "{{ inputs.input_json }}"),
            ("MR_ALLOWED_KINDS", "[\"target\", \"statement\", \"statement_surface\", \"definition\", \"background\", \"source\", \"candidate_proof\", \"formal_target\", \"formal_proof\", \"control\", \"construction\", \"prior_art\"]"),
            ("MR_EXAMINATION", "clause_audit")
          ]
        },
        .shell "clause-audit-packet" {
          run := Runtime.packet,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
            ("MR_STAGE", "clause_audit"),
            ("MR_INPUT_JSON", "{{ steps.clause-audit-context.output.data | to_json }}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
          ]
        },
        .call "clause-audit-work" "mr-execute" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{\"agent_args\":{{ steps.clause-audit-packet.output.data.agent_args | to_json }}}"),
          ("integration", "{{ inputs.integration }}")
        ],
        .shell "clause-audit-check" {
          run := Runtime.check,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
            ("MR_STAGE", "clause_audit"),
            ("MR_INPUT_JSON", "{}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
            ("MR_PACKET_PATH", "{{ steps.clause-audit-packet.output.data.packet_path }}")
          ]
        }
      ]),
      ("fidelity", [
        .shell "fidelity-context" {
          run := Runtime.auditContext,
          timeout := some 60,
          env := [
            ("MR_INPUT_JSON", "{{ inputs.input_json }}"),
            ("MR_ALLOWED_KINDS", "[\"target\", \"statement\", \"statement_surface\", \"definition\", \"background\", \"source\", \"candidate_proof\", \"formal_target\", \"formal_proof\", \"manuscript\", \"construction\", \"prior_art\", \"self_check\"]"),
            ("MR_EXAMINATION", "fidelity")
          ]
        },
        .shell "fidelity-packet" {
          run := Runtime.packet,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
            ("MR_STAGE", "fidelity"),
            ("MR_INPUT_JSON", "{{ steps.fidelity-context.output.data | to_json }}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
          ]
        },
        .call "fidelity-work" "mr-execute" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{\"agent_args\":{{ steps.fidelity-packet.output.data.agent_args | to_json }}}"),
          ("integration", "{{ inputs.integration }}")
        ],
        .shell "fidelity-check" {
          run := Runtime.check,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
            ("MR_STAGE", "fidelity"),
            ("MR_INPUT_JSON", "{}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
            ("MR_PACKET_PATH", "{{ steps.fidelity-packet.output.data.packet_path }}")
          ]
        }
      ]),
      ("prose", [
        .shell "prose-context" {
          run := "uv run --project .specify/extensions/mathematical-research python -c 'import json,os\n" ++
            "x=json.loads(os.environ[\"MR_INPUT_JSON\"])\n" ++
            "kinds=set(json.loads(os.environ[\"MR_ALLOWED_KINDS\"]))\n" ++
            "subject=x.get(\"subject\",{})\n" ++
            "materials=[m for m in x.get(\"materials\",[]) if m[\"kind\"] in kinds]\n" ++
            "selected=[m for m in materials if m[\"kind\"] in [\"target\",\"definition\",\"background\",\"source\",\"self_check\"]]\n" ++
            "selected.extend(m for m in materials if m[\"kind\"] == \"manuscript\" and m.get(\"reader_visible\") is True)\n" ++
            "field_kinds={\"statement\":\"statement\",\"proof\":\"candidate_proof\",\"formal_target\":\"formal_target\",\"formal_proof\":\"formal_proof\",\"manuscript\":\"manuscript\",\"statement_surface\":\"statement_surface\"}\n" ++
            "for field,kind in field_kinds.items():\n" ++
            "    path=subject.get(field)\n" ++
            "    if path:\n" ++
            "        entry=next((m for m in materials if m[\"path\"] == path and m[\"kind\"] == kind),None)\n" ++
            "        selected.append(entry or {\"path\":path,\"kind\":kind})\n" ++
            "x[\"materials\"]=list({(m[\"path\"],m[\"kind\"]):m for m in selected}.values())\n" ++
            "x[\"subject\"]=subject\n" ++
            "x.pop(\"task\",None)\n" ++
            "x.pop(\"constraints\",None)\n" ++
            "x.pop(\"attack\",None)\n" ++
            "print(json.dumps(x,ensure_ascii=False))'",
          timeout := some 60,
          env := [
            ("MR_INPUT_JSON", "{{ inputs.input_json }}"),
            ("MR_ALLOWED_KINDS", "[\"target\", \"statement\", \"definition\", \"background\", \"source\", \"manuscript\", \"statement_surface\", \"self_check\", \"candidate_proof\", \"formal_target\", \"formal_proof\"]"),
            ("MR_EXAMINATION", "prose")
          ]
        },
        .shell "prose-packet" {
          run := Runtime.packet,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
            ("MR_STAGE", "prose"),
            ("MR_INPUT_JSON", "{{ steps.prose-context.output.data | to_json }}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
          ]
        },
        .call "prose-work" "mr-execute" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{\"agent_args\":{{ steps.prose-packet.output.data.agent_args | to_json }}}"),
          ("integration", "{{ inputs.integration }}")
        ],
        .shell "prose-check" {
          run := Runtime.check,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
            ("MR_STAGE", "prose"),
            ("MR_INPUT_JSON", "{}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
            ("MR_PACKET_PATH", "{{ steps.prose-packet.output.data.packet_path }}")
          ]
        }
      ]),
      ("ownership", [
        .shell "ownership-context" {
          run := Runtime.auditContext,
          timeout := some 60,
          env := [
            ("MR_INPUT_JSON", "{{ inputs.input_json }}"),
            ("MR_ALLOWED_KINDS", "[\"target\", \"statement\", \"statement_surface\", \"definition\", \"background\", \"manuscript\"]"),
            ("MR_EXAMINATION", "ownership")
          ]
        },
        .shell "ownership-packet" {
          run := Runtime.packet,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
            ("MR_STAGE", "ownership"),
            ("MR_INPUT_JSON", "{{ steps.ownership-context.output.data | to_json }}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
          ]
        },
        .call "ownership-work" "mr-execute" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{\"agent_args\":{{ steps.ownership-packet.output.data.agent_args | to_json }}}"),
          ("integration", "{{ inputs.integration }}")
        ],
        .shell "ownership-check" {
          run := Runtime.check,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
            ("MR_STAGE", "ownership"),
            ("MR_INPUT_JSON", "{}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
            ("MR_PACKET_PATH", "{{ steps.ownership-packet.output.data.packet_path }}")
          ]
        }
      ]),
      ("fresh_read", [
        .shell "fresh-read-context" {
          run := Runtime.auditContext,
          timeout := some 60,
          env := [
            ("MR_INPUT_JSON", "{{ inputs.input_json }}"),
            ("MR_ALLOWED_KINDS", "[\"manuscript\", \"definition\", \"background\", \"source\"]"),
            ("MR_EXAMINATION", "fresh_read")
          ]
        },
        .shell "fresh-read-packet" {
          run := Runtime.packet,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
            ("MR_STAGE", "fresh_read"),
            ("MR_INPUT_JSON", "{{ steps.fresh-read-context.output.data | to_json }}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
          ]
        },
        .call "fresh-read-work" "mr-execute" [
          ("campaign_dir", "{{ inputs.campaign_dir }}"),
          ("scope_id", "{{ inputs.scope_id }}"),
          ("input_json", "{\"agent_args\":{{ steps.fresh-read-packet.output.data.agent_args | to_json }}}"),
          ("integration", "{{ inputs.integration }}")
        ],
        .shell "fresh-read-check" {
          run := Runtime.check,
          env := [
            ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
            ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
            ("MR_STAGE", "fresh_read"),
            ("MR_INPUT_JSON", "{}"),
            ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
            ("MR_PACKET_PATH", "{{ steps.fresh-read-packet.output.data.packet_path }}")
          ]
        }
      ])
    ] [
      .shell "reject-unknown-examination" {
        run := "exit 2",
        json := false,
        timeout := none
      }
    ]
  ],
  outputs := [
    ("decision", "{{ steps.clause-audit-check.output.data.decision | default(steps.fidelity-check.output.data.decision) | default(steps.prose-check.output.data.decision) | default(steps.ownership-check.output.data.decision) | default(steps.fresh-read-check.output.data.decision) }}"),
    ("packet-path", "{{ steps.clause-audit-check.output.data.packet_path | default(steps.fidelity-check.output.data.packet_path) | default(steps.prose-check.output.data.packet_path) | default(steps.ownership-check.output.data.packet_path) | default(steps.fresh-read-check.output.data.packet_path) }}"),
    ("result-path", "{{ steps.clause-audit-check.output.data.result_path | default(steps.fidelity-check.output.data.result_path) | default(steps.prose-check.output.data.result_path) | default(steps.ownership-check.output.data.result_path) | default(steps.fresh-read-check.output.data.result_path) }}"),
    ("receipt-path", "{{ steps.clause-audit-check.output.data.receipt_path | default(steps.fidelity-check.output.data.receipt_path) | default(steps.prose-check.output.data.receipt_path) | default(steps.ownership-check.output.data.receipt_path) | default(steps.fresh-read-check.output.data.receipt_path) }}"),
    ("scope-id", "{{ steps.clause-audit-check.output.data.scope_id | default(steps.fidelity-check.output.data.scope_id) | default(steps.prose-check.output.data.scope_id) | default(steps.ownership-check.output.data.scope_id) | default(steps.fresh-read-check.output.data.scope_id) }}"),
    ("state", "{{ steps.clause-audit-check.output.data.state | default(steps.fidelity-check.output.data.state) | default(steps.prose-check.output.data.state) | default(steps.ownership-check.output.data.state) | default(steps.fresh-read-check.output.data.state) }}"),
    ("items", "{{ steps.clause-audit-check.output.data.items | default(steps.fidelity-check.output.data.items) | default(steps.prose-check.output.data.items) | default(steps.ownership-check.output.data.items) | default(steps.fresh-read-check.output.data.items) }}"),
    ("next-action", "{{ steps.clause-audit-check.output.data.next_action | default(steps.fidelity-check.output.data.next_action) | default(steps.prose-check.output.data.next_action) | default(steps.ownership-check.output.data.next_action) | default(steps.fresh-read-check.output.data.next_action) }}"),
    ("subject", "{{ steps.clause-audit-check.output.data.subject | default(steps.fidelity-check.output.data.subject) | default(steps.prose-check.output.data.subject) | default(steps.ownership-check.output.data.subject) | default(steps.fresh-read-check.output.data.subject) }}"),
    ("materials", "{{ steps.clause-audit-check.output.data.materials | default(steps.fidelity-check.output.data.materials) | default(steps.prose-check.output.data.materials) | default(steps.ownership-check.output.data.materials) | default(steps.fresh-read-check.output.data.materials) }}"),
    ("result", "{{ steps.clause-audit-check.output.data.result | default(steps.fidelity-check.output.data.result) | default(steps.prose-check.output.data.result) | default(steps.ownership-check.output.data.result) | default(steps.fresh-read-check.output.data.result) }}"),
    ("report-material", "{{ steps.clause-audit-check.output.data.report_material | default(steps.fidelity-check.output.data.report_material) | default(steps.prose-check.output.data.report_material) | default(steps.ownership-check.output.data.report_material) | default(steps.fresh-read-check.output.data.report_material) }}"),
    ("material-json", "{{ steps.clause-audit-check.output.data.report_material | default(steps.fidelity-check.output.data.report_material) | default(steps.prose-check.output.data.report_material) | default(steps.ownership-check.output.data.report_material) | default(steps.fresh-read-check.output.data.report_material) | to_json }}"),
    ("input-json", "{{ steps.clause-audit-check.output.data.continuation_json | default(steps.fidelity-check.output.data.continuation_json) | default(steps.prose-check.output.data.continuation_json) | default(steps.ownership-check.output.data.continuation_json) | default(steps.fresh-read-check.output.data.continuation_json) }}"),
    ("next-input-json", "{{ steps.clause-audit-check.output.data.next_input_json | default(steps.fidelity-check.output.data.next_input_json) | default(steps.prose-check.output.data.next_input_json) | default(steps.ownership-check.output.data.next_input_json) | default(steps.fresh-read-check.output.data.next_input_json) }}")
  ]
}

end OpenMath.Extensions.ManuscriptReviewTask
