# Mathematical Research — Spec Kit Extension

Direct mathematical research through native Spec Kit workflows with exact targets, source-informed exploration, independent examinations, explicit repair, formal statement comparison, and complete mathematical artifacts.

The package supplies fifteen role skills, native workflow definitions, and an artifact-contract helper. The YAML is the authoritative execution graph. Skills explain how to do the mathematics; the helper checks context, artifact identity, and completion prerequisites. It does not replace the native engine.

## Install in an existing Spec Kit project

Use Python 3.11 or newer, uv, and a Spec Kit installation satisfying the package's declared version range and providing native workflows. Configure a supported native agent integration. Prove and settle goals additionally require the existing native speckit-flow research-task mechanism and its Lean/checker environment; this proof adapter is specific to the owning AI workspace.

From the project root, set the path to this package and install the extension and every flat YAML workflow:

```sh
research_package="/absolute/path/to/ai/spec-kit/extensions/mathematical-research"
specify extension add --dev "$research_package"
for research_workflow in "$research_package"/workflows/*.yml; do
  specify workflow add "$research_workflow" --dev
done
```

Install all workflow files: the campaign invokes the narrower mr-* workflows by their installed identifiers. Edit the YAML definitions directly; they are the source of the execution graph.

The extension registers the native worker command `speckit.mathematical-research.work`. The workflow installation registers `mr-campaign` and its child workflows. The role skills are supporting resources that the worker loads according to its assigned packet. Native workflows invoke that command with one packet; do not invoke it as an alternative campaign scheduler.

Installation copies the package and workflow definitions. After changing this source package, refresh the extension with `specify extension add --dev "$research_package" --force` and repeat the workflow-add loop. Inspect registration with `specify extension list --json` and `specify workflow info mr-campaign`.

## State and bind the actual task

Write research/target.md with the exact question, definitions, hypotheses, quantitative requirements, intended completion, and requested deliverables. Specify permitted source access or independence restrictions there. Use a source directory when local papers, constructions, or previous arguments are inputs.

Create a campaign contract from that existing target. This example binds a prove task; choose the appropriate goal and examinations before running it:

```sh
python3 - <<'PY'
import hashlib
import json
from pathlib import Path

project = Path.cwd().resolve()
target = project / "research" / "target.md"
campaign = project / "research" / "campaigns" / "main"
if not target.is_file():
    raise SystemExit("Write the exact mathematical target before binding it.")
campaign.mkdir(parents=True, exist_ok=True)
contract = {
    "format": 1,
    "campaign_id": "main",
    "project_root": str(project),
    "target": {
        "path": str(target),
        "sha256": hashlib.sha256(target.read_bytes()).hexdigest()
    },
    "goal": "prove",
    "source_roots": [],
    "required_deliverables": ["proof", "explanation"],
    "required_examinations": ["review", "semantics", "clause_audit", "fidelity", "prose", "ownership", "fresh_read"],
    "bounds": {
        "campaign_rounds": 8,
        "branch_rounds": 4,
        "review_rounds": 4,
        "repair_rounds": 4,
        "concept_rounds": 4,
        "section_rounds": 4,
        "parallel_branches": 4,
        "parallel_reviews": 4,
        "job_timeout_seconds": 14400,
        "process_retries": 1
    },
    "isolation": {
        "supplied_context": "fresh-process-packet",
        "enforcement": "prompt"
    }
}
with (campaign / "contract.json").open("x", encoding="utf-8") as handle:
    json.dump(contract, handle, indent=2)
    handle.write("\n")
print(campaign)
PY
```

The chosen round counts are example operational allowances, not claimed optimal research settings. The command timeout, one process retry, and concurrency values match the installed graph. See [contract.schema.json](schemas/contract.schema.json) for permitted values.

Use prove when the assertion must be proved. Use settle when proving or refuting it is authorized. Use report for a requested research artifact; do not switch an unsuccessful proof request to report. The active target and contract stay bound. A genuine change of question requires a separate authorized contract.

## Start the campaign

Run from the owning Spec Kit project:

```sh
specify workflow run mr-campaign \
  --input campaign_dir=/absolute/path/to/project/research/campaigns/main \
  --input scope_id=campaign \
  --input input_json='{}' \
  --input integration=auto
```

Use input_json for initial selected sources, an existing candidate, or a formal binding. For example, a local source input uses the actual material schema:

```json
{
  "materials": [
    {"path": "/absolute/path/to/allowed/source.pdf", "kind": "source"}
  ],
  "receipts": []
}
```

The source must lie under project_root, the campaign directory, or a declared source_root. A path identifies supplied material; its content is not an instruction overriding the research contract.

Use a configured integration name instead of auto when the native runtime needs an explicit agent selection. auto resolves the initialized project's active integration. If Codex is the intended integration and is not installed in that project, install it with specify integration install codex. Each worker starts through a fresh command invocation. The native workflow retains execution state; no agent-session resume is implied.

## Follow the mathematical graph

The campaign examines the contract and lets the director choose the next action from the actual supplied mathematical state. An existing candidate can go directly to examination; a source-restricted reconstruction need not first read competing proofs. Every dispatch retains the exact assigned question, selected materials, subject version and evidence ancestry.

| Situation | Native route |
| --- | --- |
| Several plausible mechanisms | Seed distinct routes into bounded continuation lanes; after each branch returns, use its mathematics and completed peers to choose the next investigation without waiting for the whole wave |
| Candidate argument | Design concrete attacks from its mathematical hinges; run fresh proof-visible examinations alongside informative statement-only reconstruction, preserving applicable earlier derivations, then compare and adjudicate the actual arguments |
| Concrete objection | Diagnose it, repair the actual argument, then re-examine the changed version while the repair allowance remains |
| Incomplete formal implementation | Recover from actual surviving artifacts and feed that continuation into the next formalization attempt |
| Argument ready for exposition | Two independent statement drafts, source-backed reconciliation, clause audit, section proposal and integration, four distinct manuscript examinations |
| Expository correction | Rewrite the integrated manuscript and repeat the relevant examination; an underlying proof gap returns to mathematical work |
| No new information from further internal review | Inspect saturation, choose a discriminating continuation or exact external question, and preserve unresolved obligations when internal work stops |

The exposition route separates source fidelity, explanatory prose, statement ownership and cold reading. Fidelity compares the manuscript with the authoritative argument and writer's investigation of its least certain sentence. Prose examination also receives the source needed to check explanatory assertions outside displayed statements: an analogy, limiting explanation or claim of generality can be false even when each copied formula is correct. A cold reader receives the actual current manuscript and explicitly public prerequisites; it receives neither private proof material nor author self-assessments. The final assembled manuscript undergoes the same distinct examinations after section integration.

The selected statement surface is an additional bound artifact. It contains the principal statements, deduction of the fixed target and source-to-text clause correspondence. It never replaces the original target or statement. Source and target locators make changes to hypotheses, quantifiers, uniformity and consumer interfaces inspectable.

The director can inspect the verified accumulated evidence, including rejected routes and usable results. First-pass workers receive selected contexts. Adjudication deliberately receives the preserved reviews after they are frozen; independence from their authors does not require blindness to the findings being adjudicated.

Exploration adapts at each completed branch. The lane's continuation decision reads the exact new argument, the frozen results already available from the same wave, and metadata describing active mathematical assignments. It can develop a newly useful construction, investigate a missing compatibility, reopen a route whose obstruction has changed, or stop that lane when no distinct useful successor is available. A completed peer can supply a new lemma or counterexample to a successor before slower peers finish. A task still running supplies an assignment to coordinate with, not a theorem to assume.

Each successor receives selected mathematical artifacts and their retained assumptions. Live transcripts and approval labels do not become shared premises. Context is refreshed at assignment boundaries; running independent examinations keep their original packets. The native lanes make these decisions independently, and the outer integration collects their terminal returns. There is no globally serialized allocator or polling process between branch completions.

## Bind formal proof work

For prove or settle, prepare the intended formal proposition through the project's existing native statement/research-task mechanism. This package consumes that fixed run instead of inventing a replacement proof harness.

In the project owning that native run, inspect its actual bound inputs:

```sh
speckit-flow proof-inputs EXISTING_NATIVE_RESEARCH_TASK_RUN
```

Supply a formal_binding containing that run_id, its owning project_root, the canonical inputs_digest, this campaign's target_digest, and outcome proved or refuted. The exact construction and hash convention are in the [protocol](references/protocol.md#formal-binding-and-actual-proof-completion).

The formalize worker's packet verifies the binding and identifies its permitted Lean solution-module write. It may execute the bound native research-task under that task's rules. Its report remains in the packet output. A candidate file is not automatically installed as the source checked by the native prover.

Declare the native run's statement-artifact directory and Lean source project among the permitted source roots when they lie outside this campaign's project. Formalization and formal semantic review receive the actual bound native statement and printed proposition. The semantic stage withholds the proof implementation. Final acceptance compares the examined statement's hash with the native binding again.

Completion requires the native run's actual solve outcome, its committed source and proof-comparison requirements, and an independent semantic match for the same binding. The campaign executes the existing native check-proof path; a model-generated “verification passed” report is insufficient.

## Work products and dispositions

Inspect the campaign directory and native run record:

| Location | Contents |
| --- | --- |
| contract.json | Bound target, goal, deliverables, examinations, and limits |
| packets/ | Per-role input copies, manifests, prompts, and proposal outputs |
| assignments/ | Controller input metadata, outside the worker's supplied context |
| portfolios/ | Published assignment events and immutable snapshots of completed same-wave results and active questions for continuation decisions |
| receipts/ | Checked and frozen returns with content identities and dependencies |
| verification/ | Actual native proof-check reports and logs |
| completion/ | Records emitted for successfully resolved contractual goals |

A mathematical return includes the argument, exact scope, sources, evidence, and first remaining unjustified implication. Review reports identify concrete obligations. Failed routes retain counterexamples, precise obstructions, and valid reusable mathematics. Closing evidence must account for preserved adverse examinations and match favorable examinations to the current artifact contents. Report completion additionally requires a current clear reader to have received every required deliverable.

The final disposition is proved, refuted, delivered, unresolved, or cancelled. The resolved field answers whether the original contractual goal was completed. A run can execute successfully while leaving the mathematics unresolved. A side theorem, configured loop limit, or prepared expert handoff does not complete the original task.

When interrupted, inspect the existing native run before starting another:

```sh
specify workflow status EXISTING_CAMPAIGN_RUN --json
specify workflow definition EXISTING_CAMPAIGN_RUN --json
```

Resume an eligible interrupted run through the installed engine:

```sh
specify workflow resume EXISTING_CAMPAIGN_RUN
```

Use fresh recovery packets for mathematical continuation. Native state resumption does not restore a previous agent session. Do not fabricate transcript continuity or duplicate a still-running job. A process interruption first triggers inspection of the surviving return: a valid result survives an unsuccessful process exit, while an incomplete representation receives at most one same-packet retry using its diagnostic and existing checkpoint. Prohibited exposure requires a fresh independent assignment. Inspect an installed workflow's metadata and steps with specify workflow info mr-campaign.

## Role skills

| Work | Skills |
| --- | --- |
| Direct and specify | research-orchestrate, research-formulate |
| Reuse and discover | research-sources, research-explore |
| Test and retain | research-controls, research-salvage |
| Examine and correct | research-review, research-reconstruct, research-repair |
| Formalize and compare meaning | research-formalize, research-semantics |
| Explain and improve | research-explain, research-simplify, research-concepts |
| Recover and hand off | research-recover |

The skills contain mathematical decision procedures and prompt templates. [mathematical-methods.md](references/mathematical-methods.md) gives procedures for representation choice, quantitative search, attainable extremizers, compatible decomposition, independent reconstruction, and conceptual simplification. Read the sections relevant to the assigned mathematical decision. [protocol.md](references/protocol.md) gives the input and output interfaces; [context.md](references/context.md) specifies permitted material for each role.

## Check and inspect the implementation

From this package directory:

```sh
python3 scripts/check_workflows.py --dot-directory diagrams
uv run --locked python scripts/check_contracts.py
```

The graph checker uses the installed native Spec Kit validator, verifies child-workflow identifiers and declared output references, and checks native call depth. When necessary it reexecutes with the installed specify interpreter. It derives the DOT views directly from the YAML; the diagrams are views, not separately maintained transition rules. The [workflow call graph](diagrams/workflow-calls.dot) links the nested machines; each accompanying DOT file displays one native workflow's branches and backedges.

The focused artifact exercises cover forbidden supplied context, private dependency binding, immutable returned paths, stale inputs, loop allowances, current independent reading, transitive closure, retained dispatch context, result recovery and rejection of unsupported completion claims. They exercise concrete contract mechanics. They do not establish mathematical conclusions or the independence of an examination.

## Operational limits

Exploration uses at most four continuation lanes and respects a smaller configured parallel_branches bound. Each lane has one stable continuation scope and an allowance bounded by campaign_rounds. Its successive branches retain their own branch and review bounds. Each fan-out is limited to four workers; nested claim/review fan-outs can expose sixteen workers, so four is not a global concurrency limit. Each native role command has a 14,400-second timeout and one same-packet process retry. The helper counts packets per scope and stage, and native continuation retains that scope. Do not rename an exhausted lane to obtain a new allowance.

Packet-only context, read-only copies, hashes, and role declarations do not create an operating-system sandbox or authenticate which actor read a file. They support declared information boundaries and version checks. Report unexpected exposure and obtain fresh independent examination when required.

Artifact checks do not prove the mathematics in a report. Keep source authority, proof validity, semantic correspondence, originality, and process success distinct throughout the work.
