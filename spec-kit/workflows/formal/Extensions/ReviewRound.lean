import Extension

namespace OpenMath.Extensions.ReviewRound
open Extension

def program : Extension.Program := {
  id := "mr-review-round",
  name := "One independent review round",
  version := "0.1.2",
  description := "Derive candidate-specific mathematical attacks, run a statement-only reconstruction alongside fresh proof-visible examinations, then adjudicate their preserved arguments and possible replacements.",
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
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}-design"),
        ("MR_STAGE", "integrate"),
        ("MR_INPUT_JSON", "{\"task\":\"Inspect the fixed statement, full proof and dependency closure. Design the examinations that can decide its actual mathematical uncertainties. Read the attack-design procedure in .specify/extensions/mathematical-research/skills/research-review/SKILL.md. Return one or more review items with genuinely distinct obligations. Commission one early reconstruct item for the exact supplied statement when it can answer a distinct mathematical uncertainty. Reuse a preserved complete independent derivation when its statement and background dependencies are unchanged; a local repair of the candidate proof does not itself require reinvention. If a previous reconstruction remains unresolved, commission another only with a new mathematical question or input that could change its outcome. Explain any reuse or decision not to repeat in your own report and identify the preserved receipt. Do not waive any reconstruction required by the original completion contract: an unresolved attempt does not satisfy that requirement. Choose the number of attacks from the proof, within the configured bounds; do not fill a fixed list of generic categories. For every review item put four substantive strings in constraints: mathematical_hinge (the precise inference and its location), relevant_hypotheses (including the quantitative range or normalization at issue), discriminating_construction (a worked starting construction, source derivation or calculation that could decide the issue), and outcome_interpretation (what each possible result would establish). An attack name such as logical-step is not an examination. State neutral mathematical questions; omit your confidence, preferred verdict, prior review conclusions and claimant defenses. For reconstruct select only the exact statement, definitions and independently usable background, without the candidate proof, proof hints, notes or verdicts. Each item needs a neutral unique scope_id, action review or reconstruct, deliberately selected typed materials, receipts, and the unchanged complete subject including dependency bindings. The original subject will be bound unchanged for every child. Do not narrow the statement silently or require an unproved input as accepted background. Preserve your planning rationale in your own report only; children receive their mathematical question and permitted materials, never this report. When commissioning reconstruction, put it first so it can proceed while proof-visible attacks run. The accepted decision concerns the completed examination design, not acceptance of the mathematical candidate; set next_action to none.\",\"subject\":{{ steps.bind.output.data.input.subject | to_json }},\"materials\":{{ steps.bind.output.data.input.materials | to_json }},\"receipts\":{{ steps.bind.output.data.input.receipts | to_json }},\"constraints\":{{ steps.bind.output.data.input.constraints | to_json }},\"formal_binding\":{{ steps.bind.output.data.input.formal_binding | to_json }}}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}")
      ]
    },
    .call "design-work" "mr-execute" [
      ("campaign_dir", "{{ inputs.campaign_dir }}"),
      ("scope_id", "{{ inputs.scope_id }}-design"),
      ("input_json", "{\"agent_args\":{{ steps.design-packet.output.data.agent_args | to_json }}}"),
      ("integration", "{{ inputs.integration }}")
    ],
    .shell "design-check" {
      run := Runtime.check,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}-design"),
        ("MR_STAGE", "integrate"),
        ("MR_INPUT_JSON", "{}"),
        ("MR_NATIVE_RUN_ID", "{{ context.run_id }}"),
        ("MR_PACKET_PATH", "{{ steps.design-packet.output.data.packet_path }}")
      ]
    },
    .shell "examination-context" {
      run := "uv run --project .specify/extensions/mathematical-research python -c 'import json,os\n" ++
        "from copy import deepcopy\n" ++
        "base=json.loads(os.environ[\"MR_BASE_JSON\"])\n" ++
        "items=json.loads(os.environ[\"MR_ITEMS_JSON\"])\n" ++
        "if not isinstance(items,list) or not items:\n" ++
        "    raise ValueError(\"The examination design must supply substantive work items\")\n" ++
        "subject=base.get(\"subject\",{})\n" ++
        "if not subject.get(\"statement\") or not subject.get(\"proof\") or \"dependencies\" not in subject:\n" ++
        "    raise ValueError(\"Examinations require the exact statement, proof and dependency binding\")\n" ++
        "questions={\"mathematical_hinge\":\"Exact inference and location\", \"relevant_hypotheses\":\"Hypotheses and quantitative scope\", \"discriminating_construction\":\"Discriminating mathematical investigation\", \"outcome_interpretation\":\"Interpret the possible outcomes\"}\n" ++
        "allowed={\"target\",\"statement\",\"definition\",\"background\",\"source\",\"control\",\"candidate_proof\",\"construction\",\"formal_target\",\"formal_proof\",\"statement_surface\"}\n" ++
        "blind={\"target\",\"statement\",\"definition\",\"background\",\"source\",\"control\"}\n" ++
        "seen=set()\n" ++
        "prepared=[]\n" ++
        "for raw in items:\n" ++
        "    action=raw.get(\"action\")\n" ++
        "    if action not in {\"review\",\"reconstruct\"}:\n" ++
        "        raise ValueError(\"This round permits only review and reconstruct examinations\")\n" ++
        "    name=raw.get(\"scope_id\")\n" ++
        "    if not name or name in seen:\n" ++
        "        raise ValueError(\"Each independent examination needs its own neutral scope_id\")\n" ++
        "    seen.add(name)\n" ++
        "    selected=raw.get(\"materials\",[])\n" ++
        "    permitted=blind if action==\"reconstruct\" else allowed\n" ++
        "    if any(m.get(\"kind\") not in permitted for m in selected):\n" ++
        "        raise ValueError(\"An examination was assigned material outside its information boundary\")\n" ++
        "    if action==\"review\":\n" ++
        "        parts=raw.get(\"constraints\",{})\n" ++
        "        if any(not isinstance(parts.get(key),str) or not parts[key].strip() for key in questions):\n" ++
        "            raise ValueError(\"A reviewer needs a mathematical hinge, hypotheses, discriminating construction and outcome interpretation\")\n" ++
        "        attack=\"\\n\\n\".join(label+\":\\n\"+parts[key].strip() for key,label in questions.items())\n" ++
        "        attack+=\"\\n\\nExamine these claims without adopting a predicted verdict. Preserve the original statement and investigate any actual defect the proposed attack reveals. A failed proposed counterexample is not a proof.\"\n" ++
        "    else:\n" ++
        "        attack=\"Derive or refute the exact supplied statement from its definitions and permitted background alone. Do not read the candidate proof, planning rationale, proof hints or any reviewer verdict. Preserve a complete independent derivation before comparison. An unresolved derivation does not refute the statement.\"\n" ++
        "    item={\"scope_id\":name,\"action\":action,\"examination\":action,\"attack\":attack,\"subject\":deepcopy(subject),\"materials\":selected,\"receipts\":list(dict.fromkeys([*base.get(\"receipts\",[]),*raw.get(\"receipts\",[])]))}\n" ++
        "    if base.get(\"formal_binding\") is not None:\n" ++
        "        item[\"formal_binding\"]=base[\"formal_binding\"]\n" ++
        "    prepared.append(item)\n" ++
        "if sum(item[\"action\"]==\"reconstruct\" for item in prepared)>1 or not any(item[\"action\"]==\"review\" for item in prepared):\n" ++
        "    raise ValueError(\"The round permits at most one new reconstruction and requires at least one candidate-specific proof examination\")\n" ++
        "prepared.sort(key=lambda item:item[\"action\"]!=\"reconstruct\")\n" ++
        "print(json.dumps(prepared,ensure_ascii=False))'",
      timeout := some 60,
      env := [
        ("MR_BASE_JSON", "{{ steps.bind.output.data.input | to_json }}"),
        ("MR_ITEMS_JSON", "{{ steps.design-check.output.data.items | to_json }}")
      ]
    },
    .fanOut "reviewers" (.expression "{{ steps.examination-context.output.data }}") 4 (
      .call "reviewer" "mr-review-task" [
        ("campaign_dir", "{{ inputs.campaign_dir }}"),
        ("scope_id", "{{ inputs.scope_id }}-{{ item.scope_id }}"),
        ("input_json", "{{ item | to_json }}"),
        ("integration", "{{ inputs.integration }}"),
        ("examination", "{{ item.examination }}")
      ]),
    .fanIn "join-reviewers" ["reviewers"],
    .shell "adjudication-context" {
      run := Runtime.directionContext,
      timeout := some 60,
      env := [
        ("MR_BASE_JSON", "{{ steps.bind.output.data.input | to_json }}"),
        ("MR_ROWS_JSON", "{{ steps.reviewers.output.results | to_json }}"),
        ("MR_ANCHOR_JSON", "null"),
        ("MR_TASK", "Inspect every preserved proof-visible finding and any new or applicable preserved statement-only reconstruction against the original fixed candidate and its exact dependencies. Decide diagnoses separately from proposed repairs. Compare the independent derivation with the original statement, hypotheses, normalization, ranges and consumers; inspect its actual mathematics. A reconstruction can expose the same defect independently, supply a different complete proof, or leave an unresolved obligation. None of these is a vote. Preserve the verdict on the original snapshot. If a complete alternative can replace an invalid or needlessly strong step, identify the exact replacement and affected consumers and route it through repair and examination; do not clear the defective old snapshot. Do not adopt an alternative merely because it arose independently. Return clear when the actual arguments establish the candidate and substantive adverse findings have been resolved for this snapshot. An unsuccessful attempt to discover a second proof is not itself a defect in the candidate. A specific invalid implication or counterexample found by reconstruction requires mathematical resolution. Preserve an unresolved reconstruction at its actual scope; do not invent a gap in the candidate merely from that attempt. Any reconstruction expressly required by the original completion contract remains an outstanding closing obligation until fulfilled; this local verdict cannot waive it. A preserved completed reconstruction applies only to its unchanged statement and background dependencies, even if the candidate proof has changed. The planning report is a rationale for allocation, not independent mathematical evidence."),
        ("MR_ATTACK", "Inspect every preserved proof-visible finding and any new or applicable preserved statement-only reconstruction against the original fixed candidate and its exact dependencies. Decide diagnoses separately from proposed repairs. Compare the independent derivation with the original statement, hypotheses, normalization, ranges and consumers; inspect its actual mathematics. A reconstruction can expose the same defect independently, supply a different complete proof, or leave an unresolved obligation. None of these is a vote. Preserve the verdict on the original snapshot. If a complete alternative can replace an invalid or needlessly strong step, identify the exact replacement and affected consumers and route it through repair and examination; do not clear the defective old snapshot. Do not adopt an alternative merely because it arose independently. Return clear when the actual arguments establish the candidate and substantive adverse findings have been resolved for this snapshot. An unsuccessful attempt to discover a second proof is not itself a defect in the candidate. A specific invalid implication or counterexample found by reconstruction requires mathematical resolution. Preserve an unresolved reconstruction at its actual scope; do not invent a gap in the candidate merely from that attempt. Any reconstruction expressly required by the original completion contract remains an outstanding closing obligation until fulfilled; this local verdict cannot waive it. A preserved completed reconstruction applies only to its unchanged statement and background dependencies, even if the candidate proof has changed. The planning report is a rationale for allocation, not independent mathematical evidence.")
      ]
    },
    .shell "adjudication-packet" {
      run := Runtime.packet,
      env := [
        ("MR_CAMPAIGN_DIR", "{{ inputs.campaign_dir }}"),
        ("MR_SCOPE_ID", "{{ inputs.scope_id }}-{{ context.run_id }}"),
        ("MR_STAGE", "adjudicate"),
        ("MR_INPUT_JSON", "{{ steps.adjudication-context.output.data | to_json }}"),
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
    ("iteration", "{{ steps.adjudication-packet.output.data.iteration }}"),
    ("iteration-limit", "{{ steps.adjudication-packet.output.data.iteration_limit }}")
  ]
}

end OpenMath.Extensions.ReviewRound
