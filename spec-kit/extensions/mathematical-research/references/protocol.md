# Native research protocol

## Authority and execution boundary

Treat the installed [workflow YAML](../workflows/) as the authoritative graph. Native Spec Kit owns execution, child workflows, fan-out, loops, retries, and run state. The [role command](../commands/work.md) executes one assignment. The helper (`flow research`, in `spec-kit/workflows/formal/Research.lean` of the `ai` repository) prepares packets and checks artifact contracts; it is not a second workflow engine.

Use the [README](../README.md) for installation and entry commands. Inside a packet, perform the assigned stage and return its artifacts. Do not relaunch the campaign, call a second scheduler, edit receipts, or advance parent run state.

The narrow exception is the formalize role's verified binding to a separate existing native research-task run. That worker may execute that bound task under its own rules and write the explicitly authorized solution module. It may not reinterpret this permission as control over the parent research campaign.

Read [context.md](context.md) for role visibility and [stages.json](../schemas/stages.json) for each stage's role, decisions, material allowlist, independence flag, and bound. A skill supplies mathematical judgment; the active packet supplies the actual assignment and access contract.

## Bind a campaign

Create contract.json in the campaign directory before starting a workflow. Follow [contract.schema.json](../schemas/contract.schema.json). Use absolute project and source-root paths. Bind target.path to a file and target.sha256 to the SHA-256 of its bytes; a relative target path is resolved against project_root.

The contract fixes:

- The original target and project.
- The goal: prove, settle, or report.
- Source roots from which local inputs may be supplied.
- Named deliverables and required examinations.
- Operational round bounds, concurrency, timeout, and retries.
- The declared context isolation and any authorization note.

Use prove for an assertion that must be proved; use settle only when proof or refutation is authorized. Use report for an actual artifact request, not to evade an unfulfilled proof task. A report completion records delivery, not certification of its subject matter.

The helper checks the target hash whenever it reads the contract. Restore accidental changes. Create a separately authorized contract for a genuine target change; do not edit the active contract to make existing results pass. Contract changes invalidate earlier receipt bindings.

## Native workflow inputs

The installed mr-* workflows accept:

| Input | Meaning |
| --- | --- |
| campaign_dir | Absolute path to the directory containing contract.json |
| scope_id | Stable task scope; use letters, digits, underscores, periods, or hyphens, starting with a letter or digit |
| input_json | A serialized JSON object supplying task-local context |
| integration | Native Spec Kit agent integration; auto selects according to the installed runtime |

Use a unique mathematical scope for each branch or independent assignment. Do not use scope names to change the original target.

The task-local object may contain:

| Field | Meaning |
| --- | --- |
| action | A route supported by the active native switch |
| task | The assigned question for a nonindependent role |
| attack | A neutral, specific test for an independent examination |
| materials | Objects with path and kind; supply exact artifacts, not a transcript dump |
| subject | Statement, proof, formal target, formal proof, manuscript, statement surface, and dependency-file references relevant to this task |
| receipts | Frozen predecessor receipt paths |
| role | Optional declaration; if supplied, it must match the stage's fixed role |
| constraints | Additional nonindependent task constraints |
| formal_binding | The verified native proof binding required for formalize and corresponding semantic/closing work |

Independent packets omit free-form task additions and constraints and expose only permitted subject fields. Use attack to state the mathematical test without supplying the claimant's conclusion. First-pass examinations withhold sibling verdicts. Adjudication deliberately receives preserved findings; its judge is separate from their authors. Do not relabel a forbidden proof or review as background. Controller assignment metadata is stored separately under assignments/, outside the supplied worker manifest.

For native formalization and formal semantic examination, the helper replaces subject.formal_target with the statement_source returned by the verified native proof-input binding and includes its proposition_print. These native artifacts must lie under declared source roots. The semantic role does not receive formal_proof material. Its result therefore refers to the actual native statement rather than a claimant's substitute; final completion checks this identity again.

Material kinds are defined by the result schema and stage allowlists. In particular, statement_surface identifies the selected principal statements, deduction and clause correspondence; it does not replace the original subject.statement. self_check identifies the author's investigated vulnerable sentence or inference. Source-visible fidelity examination can receive it; a cold reader cannot. The helper inserts the original target automatically.

Input paths resolve against project_root unless absolute. They must identify files under the project, campaign, or declared source roots. The packet uses read-only copies; its manifest records source paths and hashes. Consult only the listed copies and authorized source acquisitions. The full subject dependency set binds the examined version privately; it does not grant read permission. Supply the definitions, lemmas and other inputs needed for this role as permitted typed materials. A blind examination retains the original dependency binding while withholding excluded content. Identify a missing necessary input explicitly instead of assuming its contents or relabeling an excluded proof as background.

The director, seed designer, integrator, adjudicator, repairer, salvager and recovery roles can receive the verified receipt ancestry as specified in stages.json. Read the accumulated arguments and failures through those artifacts. This permission is explicit in their manifests and does not propagate to the narrower workers they commission. First-pass reviewers and reconstructors retain their selected contexts.

## Continue exploration from each completed branch

The exploration workflow starts a bounded wave of continuation lanes. A lane runs one assigned branch, preserves its returned mathematics, and makes its next decision as soon as that branch finishes. It need not wait for the other lanes' terminal returns. The decision uses its completed branch, frozen same-wave sibling results available at the boundary, and active assignment metadata. These inputs describe the current mathematical opportunities and work already assigned; they do not supply live worker transcripts.

Inspect the actual new conclusion, assumptions, derivation, obstruction, and relationship to the original target. Choose a distinct useful successor, a justified reopening, or a stop for this lane. A successor can consume a completed peer's lemma, develop its construction, or attack a compatibility that becomes visible when the results are combined. Keep an unfinished peer obligation conditional. Retain failed-route residue and the precise reopening condition, including when no successor is selected.

Publish the successor's question and selected context at its assignment boundary. Peer results enter through completed frozen artifacts, and the successor's own role restrictions still govern what it can see. A running blind reviewer retains its original context; new evidence reaches a later authorized assignment. Return the selected receipts and their mathematical dependencies so final integration can inspect the complete chain rather than only the last branch report.

Each lane keeps a stable continuation scope, bounded by campaign_rounds. Each successor branch also obeys its branch, review, and repair allowances. Stop when the lane's allowance is exhausted; do not rename it or reissue an unchanged exhausted branch to obtain more attempts. The wave uses at most min(4, parallel_branches) lanes. Native bounded loops own continuation, and the outer integration collects the lanes' terminal results. No polling daemon or globally serialized allocator is required. A lane stopping or exhausting its allowance does not resolve the original research goal.

## The helper's actual operations

Native shell nodes invoke:

```sh
"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow" research OPERATION \
  .specify/extensions/mathematical-research
```

The Lean executable validates the whole JSON contract, result and proof binding against the installed schemas. It rejects unsupported schema keywords. The packet manifest names the assigned resources, allowed decisions, frozen inputs and output path. Recovery reads the same manifest and a JSON diagnostic.

OPERATION is one of the following:

| Operation | Responsibility |
| --- | --- |
| packet | Verify contract, predecessor receipts, stage, bound, and material kinds; create a fresh packet, prompt, and result template |
| inspect | Check a surviving return without freezing it; provide a diagnostic and same-assignment recovery arguments when its representation is incomplete |
| check | Validate the returned result, identities, files, exposure declaration, and dependencies; freeze artifacts and create a receipt |
| decision | Validate predecessor receipts and expose their results, input and remaining stage allowance to native expressions; it does not consume an allowance |
| finish | Examine closing evidence against the contract and perform the actual goal-specific completion checks |

These nodes receive MR_CAMPAIGN_DIR, MR_SCOPE_ID, MR_STAGE, and MR_INPUT_JSON. MR_NATIVE_RUN_ID records the native invocation. MR_RETURNS_TO names the step that starts work from the items of the return: lanes, successor or examinations. packet records it in the manifest, and check applies the conditions of this step before it freezes the return, so that its author can still correct it; the step applies the same conditions (formal/Receiving.lean). A composed scope with more than 160 characters keeps its first 95 and ends with the digest of the whole. inspect and check also receive MR_PACKET_PATH. decision and finish receive MR_RESULT_JSON as receipt paths or an object containing receipts.

Use the native workflow to invoke these operations. Do not fabricate environment values, receipts, or verifier results to bypass a failed transition.

packet returns packet_path, result_path, agent_args, the input context, and the current bounds, iteration, and iteration_limit. The command receives only its assigned packet arguments. A new packet is a new invocation; native run resumption does not resume an earlier agent session.

check returns the frozen result and receipt_path, together with report_material, continuation_json and next_input_json. report_material gives the report its stage-appropriate material kind. continuation_json carries the original assignment and current receipt dependency. A nonindependent continuation also carries its updated subject, frozen feedback and returned task, attack, constraints and formal binding. next_input_json adds the proposed next action for native dispatch. An independent continuation receives the original permitted context without its earlier report; it does not inherit its predecessor's verdict merely because the role repeats. Every exported child item includes the parent receipt automatically, preserving the evidence that generated it while leaving its visible materials deliberately selected.

For native exploration lanes, decision also accepts MR_PORTFOLIO_ID identifying the wave and optional MR_PORTFOLIO_EVENT=start, returned, or snapshot. A start or returned event uses MR_PORTFOLIO_ASSIGNMENT as its unique work-unit identifier; MR_RESULT_JSON supplies completed receipt paths as before. Events are published only after their contents are complete. The operation retains its ordinary input unchanged and adds director_input, portfolio_snapshot, and results. director_input contains an immutable coordination snapshot and verified completed sibling ancestry for the continuation decision. Snapshots reside under portfolios/<wave>/snapshots in the campaign directory. They report published assignments and completed receipts; they never read live worker outputs or replace the current mathematical subject. Only the permitted director assignment receives this expanded context. Its chosen successor is still supplied through the role-specific packet rules.

inspect returns valid, retryable, diagnostic_path and recovery_args. It reuses the same validation as check without creating a receipt. A complete surviving return can be checked even when the command exited unsuccessfully. An incomplete representation receives the one permitted same-packet retry with its diagnostic and existing mathematical checkpoints. Unexpected prohibited exposure requires a fresh independent assignment; it cannot be erased by editing the return. Broken target or packet bindings fail their guards. check freezes an accepted return once.

## Return a mathematical result

Copy result-template.json to the assigned output/result.json and complete every required field. Use [result.schema.json](../schemas/result.schema.json); leave no template decision or next_action blank.

Write a substantive checkpoint early and update it when a derivation advances, before replacing a mechanism and before long calculations. Keep the actual argument, checked imports and exact open implication there. Begin the compact return with its mathematical verdict, established conclusion, first remaining implication and artifact locator. The checkpoint carries the mathematics; the return directs the next reader to it.

| Field group | Required interpretation |
| --- | --- |
| packet_id, packet_digest, job_id, target_digest, stage | Copy the exact supplied bindings |
| decision | Use one of the active stage's decisions and support it with mathematics |
| report | Path to a nonempty substantive report under the output directory |
| evidence | Paths to supporting files under the output directory, each with an evidence kind |
| first_unjustified_step | State the first remaining mathematical gap, or use null when no gap remains within the assigned claim |
| dependencies | Paths to frozen receipts on which this return relies |
| materials | Artifacts deliberately exported for later contexts, with material kinds |
| subject | The exact claim and artifact versions this return supplies or examines |
| items | Child work descriptions when the active graph requests them |
| next_action | A valid action for the active graph; use none when no handoff is requested |
| state | Schema-checked, separate descriptive fields B, P, R, S, and N |
| exposure | Report packet compliance and every unexpected material exposure |

Interpret B as branch status, P as proposition/proof status, R as examination status, S as semantic correspondence, and N as provenance/novelty. These are descriptive strings, not machine proofs. Native execution status remains separate.

Evidence kinds are proof, counterexample, source, calculation, diagnosis, semantic-comparison, manuscript, provenance, formal-check, obstruction, and construction. An evidence kind identifies the material's claimed role; the helper does not establish the truth of its contents. In the report, distinguish proved statements, conditional deductions, numerical observations, and unproved proposals explicitly.

The state properties in [result.schema.json](../schemas/result.schema.json) define the exact permitted values for branch, claim, examination, semantic correspondence, and novelty declarations. A role may omit a dimension it is not assessing. These declarations do not override native transitions or completion checks. Native Spec Kit separately owns process status. A certified mathematical conclusion is emitted only by the goal-closing native proof check; workers cannot select a certified value in this declaration. Examination judgments refer to the examined snapshot and questions.

Use optional findings for exact objections. Use novelty only with its permitted values and a bounded source comparison. A closing return includes open_obligations, deliverables, dispositions, and, for prove or settle, formal_binding. dispositions is an object keyed by adverse receipt absolute path. Each value has status, reason, and evidence; evidence is a file path, not an assurance. The permitted statuses are repaired, objection_rejected, evidence_for_refutation, and route_not_used. Use the last only when the discarded route is absent from the final proof's dependency closure; it does not discharge a surviving obligation.

For a proof candidate, provide the required subject.statement and subject.proof artifacts. A reconstruction returning a counterexample supplies its exact refuted statement and the counterexample argument in those fields. A concept candidate still needs a precise statement of its proposed definition. A formalize candidate additionally supplies subject.formal_target and subject.formal_proof, preserving the informal statement and proof instead of overwriting them with code or a build log.

Statement drafters and the reconciler return the exact selected architecture as subject.statement_surface while retaining subject.statement. The clause examiner judges that surface against its sources. Section writers use the frozen surface and produce separate manuscript and self_check artifacts. The manuscript examinations in the [exposition workflow](../workflows/exposition.yml) and [section workflow](../workflows/section.yml) have distinct visibility contracts; a cold reading does not supply a source-fidelity judgment.

Subject dependency files and receipt dependencies are different: subject.dependencies identifies mathematical files used by the claim; result.dependencies identifies frozen task returns. Do not substitute one for the other.

For unchanged subjects, preserve the statement and relevant dependency contents. check computes content-based subject fingerprints and a version rather than trusting a human-written version label. Do not edit an old receipt to describe a new proof.

## Export work items and durable evidence

When a seed or integration stage requests items, give each item a unique scope_id and the fields needed by its actual child route: task or attack, typed materials, predecessor receipts, and a complete subject where relevant. Supply action only as required by that graph. The general result schema does not authorize routes absent from the YAML.

Keep task briefs mathematical: question, imports, decisive gap, control, intended output, and consumer. Avoid copying campaign confidence or hidden reviewer conclusions.

Returned artifact references, including nested item materials, subjects, evidence, deliverables, disposition evidence, and subject dependency files, are copied into frozen receipt artifacts and remapped. Use the checked result's paths for later work rather than continuing to mutate the proposal files.

The helper validates receipt digests and referenced artifact hashes recursively. It also checks original packet inputs, so an altered source invalidates the affected receipt use. Preserve original frozen inputs when developing a new version.

Independent results reporting unexpected exposure are rejected as the required independent examination. Preserve their mathematical finding through an appropriate nonindependent route and obtain a fresh properly supplied examination.

## Formal binding and actual proof completion

Use [proof-binding.schema.json](../schemas/proof-binding.schema.json):

```json
{
  "run_id": "EXISTING_NATIVE_RESEARCH_TASK_RUN",
  "project_root": "/absolute/path/to/owning-speckit-project",
  "inputs_digest": "SHA256_OF_CANONICAL_PROOF_INPUTS_JSON",
  "target_digest": "SHA256_OF_THE_CAMPAIGN_TARGET",
  "outcome": "proved"
}
```

The alternative outcome is refuted, permitted for a settle goal. project_root is the project owning the native run, which may differ from the Lean project's location.

Obtain the actual native inputs in that owning project:

```sh
speckit-flow proof-inputs EXISTING_NATIVE_RESEARCH_TASK_RUN
```

Compute inputs_digest from the parsed JSON serialized with sorted keys, comma/colon separators, UTF-8, and non-ASCII characters unescaped. The helper uses exactly that canonicalization. Do not hash the pretty-printed command output as raw text.

For a formalize packet, the helper checks that binding and derives the one additional writable Lean file from the native input's project and solution_module. Write reports under the packet output directory and source changes only at the listed authorized path. The worker may execute its bound native research-task run under that run's existing rules; do not modify the parent campaign or arbitrary project files.

The native proof task must have the appropriate solve outcome and committed Lean source required by its own checker. A returned candidate file does not automatically become the checked project source. Follow the bound run's rules; do not create an unbound declaration or unrelated successful build.

At completion, the helper reads proof-config for the bound run, checks the actual proved/refuted outcome, invokes check-proof with a report path, and requires the native report's successful exit_code and checked source_revision. It rereads the native configuration to detect changes during verification. Reviewer confidence cannot replace this execution.

Also require a current independent semantic comparison for the same formal_binding and intended target. The kernel checks the formal proposition; semantic correspondence is a separate mathematical judgment.

## Bounds, completion, and failure

The native role command has a 14,400-second timeout and one same-packet operational retry. Exploration uses at most four lanes, reduced by a smaller parallel_branches bound. Each lane's continuation allowance is campaign_rounds at a stable scope, with separate branch/review bounds on its successors. Every fan-out has a concurrency limit of four; nested claim/review fan-outs can expose up to sixteen workers. This is not a machine-wide global concurrency guarantee.

Contract bounds limit campaign, branch, review, repair, concept, and section rounds within the static native loop ceilings. The helper counts existing packet manifests for the same scope and stage to compute iteration and enforce its limit; caller-supplied iteration values do not reset it. Reuse the same packet for the permitted operational retry. A rejected out-of-bound packet is not permission to rename a scope or start another loop privately.

The native definitions include the root run identifier in helper scopes and the director occurrence in action scopes. A resumed run retains these identities. Deliberately starting a new native run creates a new namespace; do that only for an authorized new attempt, never as a worker's way around an exhausted allowance.

Return the last complete derivation, unresolved implication, and concrete next action when a run exhausts its allowance. Repeated review agreement is not mathematical saturation, and resource exhaustion is not proof of impossibility.

finish verifies the supplied receipts and traverses their receipt ancestry. It requires exactly one current closing judgment, no declared open target obligations, the required deliverables, and favorable examinations bound to the closing subject's exact file hashes:

| Examination | Content compared with the closing subject | Favorable result |
| --- | --- | --- |
| review, controls | Statement, proof, dependency files | survives |
| adjudicate | Statement, proof, dependency files | clear |
| reconstruct | Statement and dependency files | proved; counterexample for an authorized refutation |
| semantics | Formal target and dependency files | matched |
| fresh_read | Manuscript and dependency files | clear |
| clause_audit | Original statement, statement surface and dependency files | clear |
| fidelity | Statement, source proof, manuscript, statement surface and dependency files | clear |
| prose | Manuscript, statement surface, dependency files, and source proof/formal artifacts when present | clear |
| ownership | Statement, manuscript, statement surface and dependency files | clear |
| sources | Statement and dependency files | ready |

Every adverse examined receipt in that ancestry needs an explicit evidence-backed disposition, including objections to earlier versions. A favorable examination of an older proof does not count for a changed proof. Supply empty subject.dependencies explicitly when there are no dependency files; omitted required subject fields cannot match a current examination.

Prove and settle additionally require the semantic match for the same formal_binding and the actual native proof check. Report requires delivery and a current independent clear reader result whose input hashes include every required deliverable. A reader who saw only one of several required files does not certify delivery of the others.

The final dispositions are proved, refuted, delivered, unresolved, and cancelled. Only the contract-permitted completed goal receives resolved true. Unresolved and cancelled returns preserve resolved false; a successful native process can still produce either.

Read failures as the specific failed obligation: malformed result, changed input, forbidden exposure, unavailable checker, semantic mismatch, or mathematical defect. Repair that obligation rather than editing a status flag. Preserve evidence from interrupted work. Inspect native state with specify workflow status RUN_ID --json and specify workflow definition RUN_ID --json; resume an eligible run with specify workflow resume RUN_ID, using fresh worker packets.

Artifact guards bind declared roles and material versions. They do not authenticate agents or enforce an operating-system sandbox. Mathematical validity, scope, originality, and the usefulness of the next investigation still require the respective arguments and examinations.
