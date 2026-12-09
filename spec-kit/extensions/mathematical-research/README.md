# Mathematical Research

Direct mathematical research through native Spec Kit workflows with exact targets, source-informed exploration, independent examinations, explicit repair, formal statement comparison, and complete mathematical artifacts.

The package supplies fifteen role skills, native workflow definitions, and an artifact-contract helper. The YAML is the authoritative execution graph. Skills explain how to do the mathematics; the helper checks context, artifact identity, and completion prerequisites. It does not replace the native engine.

## Install in an existing Spec Kit project

Use Python 3.11 or newer, uv, and a Spec Kit installation satisfying the package's declared version range and providing native workflows. Configure a supported native agent integration. Prove and settle goals additionally require the existing native speckit-flow research-task mechanism and its Lean/checker environment; this proof adapter is specific to the owning AI workspace.

From the project root, set the path to this package and install the extension and every flat YAML workflow:

```sh
research_package="/absolute/path/to/mathematical-research"
specify extension add --dev "$research_package"
for research_workflow in "$research_package"/workflows/*.yml; do
  specify workflow add "$research_workflow" --dev
done
```

Install all workflow files: the campaign invokes the narrower mr-* workflows by their installed identifiers. Edit the YAML definitions directly; they are the source of the execution graph.

The extension registers speckit.mathematical-research.work. Native workflows invoke that command with one packet; do not invoke it as an alternative campaign scheduler. Loading the skills into an agent alone does not register the native extension or workflow definitions.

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
    "required_examinations": ["review", "semantics", "fresh_read"],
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

Use fresh recovery packets for workers. Native state resumption does not restore a previous agent session. Do not fabricate transcript continuity or duplicate a still-running job. Inspect an installed workflow's metadata and steps with specify workflow info mr-campaign.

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

The skills contain mathematical decision procedures and prompt templates. [protocol.md](references/protocol.md) documents the actual interfaces; [context.md](references/context.md) specifies visibility; [provenance.md](references/provenance.md) distinguishes public evidence, historical adoption, and this implementation.

## Check and inspect the implementation

From this package directory:

```sh
python3 scripts/check_workflows.py --dot-directory diagrams
uv run --locked python scripts/check_contracts.py
```

The graph checker uses the installed native Spec Kit validator, verifies child-workflow identifiers and declared output references, and checks native call depth. When necessary it reexecutes with the installed specify interpreter. It derives the DOT views directly from the YAML; the diagrams are views, not separately maintained transition rules. The [workflow call graph](diagrams/workflow-calls.dot) links the nested machines; each accompanying DOT file displays one native workflow's branches and backedges.

The focused artifact exercises cover forbidden supplied context, immutable returned paths, stale inputs, loop allowances, current independent reading, transitive closure, and rejection of unsupported completion claims. They exercise concrete contract mechanics. They do not simulate mathematical research, establish agent independence, or measure research effectiveness.

## Operational limits

Each fan-out is limited to four workers. Nested claim/review fan-outs can expose sixteen workers; this is not a global concurrency limit of four. Each native role command has a 14,400-second timeout and one same-packet process retry. Mathematical round limits are separately fixed by the campaign contract and bounded by the YAML. The helper counts existing packet manifests per scope and stage; a caller cannot reset the count by supplying a smaller iteration value.

Packet-only context, read-only copies, hashes, and role declarations do not create an operating-system sandbox or authenticate which actor read a file. They support declared information boundaries and version checks. Report unexpected exposure and obtain fresh independent examination when required.

The package does not claim a theoretical or empirical guarantee of research effectiveness. Artifact checks do not prove the mathematics in a report. Keep source authority, proof validity, semantic correspondence, originality, and process success distinct throughout the work.
