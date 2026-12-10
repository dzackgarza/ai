# Mathematical research workflow: conversation and development retrospective

Recorded 11 December 2026, Asia/Taipei. This account covers the research,
implementation, corrections, and delivery discussed in the conversation. The
native-delivery revision is [79f69a43][C5]; the document was begun against
repository revision `a8f861b23d73d6c612beed56eda97214d13957f3`.

The requested result was a **Spec Kit extension encoding an inferred mathematical
research process**, including the workers' mathematical methods and their
information boundaries. The session produced that extension, but reached it
through several substantive corrections. Early completion reports emphasized
mechanical checks when the owner was asking about understanding and coverage.
Design provenance entered receiving agents' instructions. A private ChatGPT
plugin was then presented as delivery despite the named Spec Kit host. Those
were failures against the assignment, and the account below identifies the
changes that addressed them.

This is author-facing history. It sits outside the installable extension and
its worker resource list. The executable source remains
[the native workflow definitions][workflows]; the mathematical instructions
remain in [the role skills][skills] and [the operational methods][methods].
This document records why those artifacts took their present form.

## 1. The assignment and the conversation

The owner supplied an image of a paper's remarks for readers attempting a
similar investigation with a capable model. The excerpt described an epistemic
contract established at the outset, distant parallel seeds tested against
common controls, targeted independent criticism, fresh reconstruction from a
statement, an unexpected useful dual to an unsuccessful bound, and eventual
external examination when internal review stopped adding information.

The requested investigation was deliberately inferential. It asked for the
most explicit reconstruction obtainable from Levent Alpöge's repositories,
papers, posts, and related writings. The requested detail included states and
transitions, bounds and loops, decomposition, agent identities, prompt wording,
shared and isolated context, separation of epistemic authority, seed diversity,
pruning, and retention of mathematics from rejected pursuits. Historical
identity with a hidden controller was expressly not the required standard.

The subsequent instruction made the deliverable executable: encode the
reconstructed graph as a detailed Spec Kit workflow or plugin, with skills
teaching the mathematics and decision procedures at each stage. Workers needed
their own loops and decisions; an orchestrator outline alone would not satisfy
the request.

The conversation then developed through the following interventions. The owner
messages are paraphrased here; the private writing-run request retained their
wording for source comparison.

| Intervention | What it required | What happened in the work |
| --- | --- | --- |
| Initial research request | Attain as much relevant evidence as possible and develop explicit deductions from it. | Papers, selected transcripts, public repositories, posts, formalization artifacts, and an adopted manuscript framework informed a written reconstruction. |
| Request for a Spec Kit workflow and skills | Encode the whole control graph and the mathematics of working within it. | Native YAML workflows, role skills, context contracts, an artifact helper, and derived DOT views were added. A separate ChatGPT package was also created, which later became a delivery error. |
| First completeness challenge | Compare the synthesis with everything researched, rather than assume the first encoding covered it. | A source-to-implementation review found missing executable examinations and context/recovery defects. These were repaired in the first synthesis correction. |
| Objection to the account of checks | Explain and encode the substantive understanding; parser and internal-consistency results did not answer that question. | The next correction developed mathematical decision procedures and changed the review graph to use them. |
| Renewed challenge about omitted inference and needless hedging | Develop justified operational inferences without requiring proof of private adoption. | The design record made that distinction explicit. The controller inference also led to adaptation after individual branch returns. |
| Objection to meta-information in receiving agents' prompts | Remove workflow genealogy and author-facing caveats from the workers' supplied context. | The operative skills and methods were rewritten; the source narrative was retained in separate design documents. |
| Question about the contribution guidelines | Explain how the mistake survived existing rules, and make the contribution entry point address it. | Existing agent-audience policies were located. `CTX001` connected those policies to inspection of actual assembled context. |
| Approval of the proposed delivery exception | Apply the prepared contribution-policy change despite the blocked local delivery route. | The single-file policy commit was delivered through the GitHub API under the explicit exception. |
| Question whether the session was finished | Assess the original assignment and all corrections together. | The assistant checked source/package consistency and obtained two bounded completion reviews, then answered that the session was complete. That answer still presented the ChatGPT plugin as delivery. |
| Explicit correction of the plugin host | Deliver through Spec Kit's plugin/extension system. | Native installation, resource closure, workflow registration, and command path resolution were corrected. `PKG001` recorded the host-selection lesson. |
| Request for this document | Preserve the whole conversation and process in the `ai` repository. | This retrospective combines the assignment, evidence, mathematical synthesis, correction history, implementation choices, and observed delivery state. |

The later corrections did not replace the initial goal. They exposed requirements
that the earlier work or its completion reports had failed to meet.

## 2. The evidence that informed the reconstruction

### Distinct sources of authority

The investigation had to keep the evidence bodies below separate. Treating them
as a recovered Alpöge system would misattribute both the research and the code.

| Evidence body | What it supplied | How it was used |
| --- | --- | --- |
| Alpöge's project accounts, papers, and posts | Human selection of sources, analogies, representations, and definitions; model technical development; shared drafts; rewriting; formalization and conceptual work. | Evidence for mathematical interventions and several operating modes. |
| The Sumner/Claude zeta campaign | Exposed worker briefs, selected transcripts, controls, mathematical pivots, review and repair, recovery, and contribution history. | The most detailed adjacent example of agent coordination. Jarred Sumner initiated this campaign; Alpöge later reviewed it. |
| Scott Armstrong's enslopification framework | Inspectable manuscript prompts, statement drafting, dependency ownership, frozen review packets, distinct reviews, adjudication, repair, and operational settings. | A publicly available workflow family explicitly credited by the Navier–Stokes project. The precise adopted revision and configuration were not identified by that credit. |
| The reconstruction and this repository's implementation | Explicit role contracts, new prompt templates, packet schemas, YAML control flow, continuation lanes, artifact checks, and native proof integration. | Newly authored deductions and implementation choices, developed from the evidence. |

The [design provenance][provenance] preserves the source-to-design correspondence.
The [annotated methods record][methods-evidence] preserves the reasoning between
particular mathematical episodes and the resulting procedures.

The evidence classification was useful only while it supported synthesis.
Requiring proof that a private harness used a proposed policy would have
prevented the assignment from being done. The operative rule became: identify
the observation, develop the mathematical or operational deduction, explain what
decision it changes, and encode that decision. A claim about the historical
controller and a claim about a mathematical theorem remain different claims.

### Source coverage

The search followed the mathematical releases across author sites and coauthor
repositories. The public `alpoge` GitHub account alone did not contain the
discovery system sought by the request. The record also inspected
`fluid_lean`, the authorized `ExoticFourSphere` release, and related release
trees; these supplied mathematical or formalization context without exposing a
complete private controller.

| Source group | Relevant locators | Contribution to the design |
| --- | --- | --- |
| Zeta paper and campaign | [Paper, Appendix C][zeta-paper]; [annotated E2/E2-pairs record][zeta-transcript]; [campaign account][zeta-account]; [methodology account][zeta-methodology] | Controls, precise worker briefs, changing research directions, independent examinations, recovery, and contribution attribution. |
| GRH account | [Alpöge's note, especially the opening and later timeline][grh] | Toy-to-native transfer, selecting representations, gains and costs of an iterated construction, and a search for better structure. |
| Fluid papers | [IPM, introductory account and global induction][ipm]; [Boussinesq, sections 1–3][boussinesq]; [forced Euler, sections 1–2][forced-euler]; [unforced Euler, sections 1.2 and 1.4][unforced-euler] | Reconstruction of prior arguments, representation changes, admissible controls, quantitative reserve, renewal, and alternative proof architectures. |
| Navier–Stokes | [Sections 1.5–1.6][navier-stokes] | A curated mathematical dossier; Claude-only work in that project; credit for Armstrong's manuscript skills; separate scopes of formal theorems, external certificate validation, and a later rewritten argument. |
| Yang–Mills and related models | [Repository README and marked LA annotations][yang-mills]; [QEO1][qeo1]; [YM4 assembly overview][ym4] | Exact mathematical interfaces, conditional deductions, construction of actual instances, common witnesses, contamination boundaries, and problems introduced by compression. |
| Formal release architecture | [Zeta formalization README][formal-readme] and [metadata][formal-metadata] | Small statement surfaces, separate proof implementations, semantic comparison, and formal checking. |
| Manuscript framework | [Historical Armstrong revision][armstrong-historical] and [later revision][armstrong-later] | Statement-first exposition, distinct readers, source fidelity, content-based handoffs, proof architecture, and complete simplification. |
| Posts and interview | [November post][november-post]; [December post][december-post]; [edited Buckmaster interview transcript][interview] | Arguments as inputs to finding definitions; an external account of an agentic system intended to imitate aspects of mathematical work. |

Some retrieval paths mattered to the interpretation. Direct X retrieval failed
during the source inspection, so the November text and December account were
read through identified mirrors and linked back to the original posts. A direct
fetch of the forced-Euler PDF failed during that inspection; the retained local
text was used. The interview evidence came from an explicitly edited transcript,
not an independently checked listening to the video. The GRH note itself
qualified parts of its compressed retrospective. These are facts about the
source chain, not reasons to discard the deductions drawn from it.

### Corrections to the most tempting narrative

The supplied screenshot labels its remarks B.6. The inspected paper labels them
C.6. More consequentially, the full E2 launch brief already included a
positive-proportion objective. The unexpected development was the
positive-index mechanism. The compressed story should therefore not be read as
saying that every related objective appeared only after review.
See [E2 U1, PDF page 8 onward][e2-launch] and [paper C.6][zeta-remarks].

The detailed chronology also showed review, reconstruction, repair, and
application work overlapping. Independent prime-side reconstruction began
before all surrounding examination had finished. A later statement-only reproof
ran alongside hostile review and application work. A rigid sequence in which
reconstruction begins only after favorable review would lose that behavior.
See [campaign opening sections 7–9][zeta-overlap].

The campaign account distinguished an earlier direction that inspired a question
from an argument incorporated into the final proof. It corrected some later
coordinator attributions. An inherited list of putative survivors was
re-examined and used to avoid repeating failed mechanisms. The resulting
instruction was to preserve actual arguments and exact obstructions, rather
than inherit confidence or labels.

## 3. The substantive reconstruction

### The director and the human mathematical role

The central inference was a persistent mathematical director with independently
briefed workers and selective artifact sharing. The director changes mechanisms,
representations, and assignments as mathematics arrives. The intended target
remains fixed unless the owner changes it.

The human role could not be reduced to scheduling or encouragement. The source
accounts described selecting a prior argument, recognizing a useful analogy,
proposing an ansatz, rejecting irrelevant reasoning, and recognizing a better
definition. Each intervention changes the first mathematical question a worker
should ask. A cited source may supply an established mechanism; an analogy needs
an explicit correspondence; an ansatz needs its equations, defects, and
permitted corrections derived. These distinctions entered the
[orchestration][orchestrate-skill], [source][sources-skill], and
[exploration][explore-skill] instructions.

The record supported several modes: a declared independent capability
experiment; expert-directed collaboration; broad search followed by examination;
closure and formalization; and explanation or theory building. Shared drafts
were useful in some collaborations. Restricted exposure mattered in some
independence experiments. Those cases did not imply a universal offline phase,
permanent isolation, mandatory model-family rotation, or one invariant ordering
of research and exposition.

### What the mathematical skills needed to teach

The owner's objection to mechanical checks led to a more demanding question:
what should a worker actually do differently because a source was understood?
The following content was developed and retained. The full worked reasoning is
in [the annotated methods record][methods-evidence]; the direct worker form is
in [the operational methods][methods].

| Mathematical situation | Decision procedure developed from the research |
| --- | --- |
| Selecting a prior argument | Recover its exact objects and decisive step; identify the first changed feature in the target setting; derive the replacement implication. |
| Choosing proof units | Separate source use, logical dependence, conceptual dependence, and reading order. A file boundary does not by itself determine a mathematical unit. |
| Understanding a complicated proof | Identify the few constructions and implications explaining the final deduction. Ask which real failure each additional mechanism prevents. |
| Improving a quantitative result | Derive the final bound from its inputs. Separate losses in an analytic estimate from losses in converting that estimate into the desired conclusion. Determine attainable ceilings before investing in a direction. |
| Interpreting a numerical diagnostic | Identify the actual operator, admissible space, normalization, and counting convention. Keep the statistic tied to the target's relevant denominator. |
| Exploring before a full bridge is known | Permit an inexpensive probe of a precisely defined invariant, while requiring the missing implication before adopting a theorem. Prohibiting every probe until the entire proof exists would obstruct discovery. |
| A relaxed inequality is too weak | Inspect its equality cases and ask whether the actual objects can attain them. Restore discarded constraints and analyze the whole coupled expression. |
| A stronger extension fails | Retain the counterexample at its exact scope. Use it to locate a sufficient replacement, rather than reject the entire mechanism or repeat the failed extension. |
| An amplification construction must repeat | Derive the useful gain, the harmful effect created with it, and the endpoint needed for the successor. Construct the return or correction operation as part of the mechanism. |
| Transferring a construction | Recompute variable coefficients, transport, normalization, and residuals. Distinguish a symmetry from a change of variables that transforms the equation. |
| A source control becomes unavailable | Separate prescribed data, free choices, constrained quantities, and allowed defects. Formulate a replacement using the freedoms the new problem actually has. |
| The proof asks for a stronger estimate than it consumes | Derive the exact sufficient estimate from the inverse problem or quadratic form. A one-sided bound and a full norm bound can impose different burdens. |
| An induction needs more regularity or quantitative room | Prove that staying in the current regime is admissible, identify the condition for improvement, and prove eventual availability of that condition. Construct one common sequence realizing the final conclusion. |
| A dependency looks circular | Separate a theorem on an independently specified input class from construction and verification of the actual instance. Check the real operator, including terms introduced by constraints. |
| Parallel results must compose | Track the same witness, normalization, parameters, law, and full-measure set. Separate equality before evaluation from equality only after a substitution. |
| Taking a limit | Check quantifier order, uniformity, subsequential versus full convergence, and the test or moment class actually controlled. |
| Assigning an adversarial review | Derive a concrete attack from the candidate: the implication, its hypotheses and range, a useful starting calculation or example, and what each outcome would establish. |
| Repairing an argument | Judge the diagnosis and suggested repair separately. Permit an alternative complete proof. Preserve applicable independent derivations while examining changed dependencies. |
| Writing a natural statement | State what the result supplies to its consumers. Preserve shared witnesses and clause scope when reorganizing a formal export into readable mathematics. |
| Repairing a handoff | Compare the result actually exported with what the consumer needs. Expose an already proved stronger lemma or prove the missing implication; repeated rewording cannot supply it. |
| Simplifying | Write the complete replacement and check all consumers and interactions among changes. Distinguish a shorter presentation from a different proof or a new mechanism. |
| Comparing formal and manuscript results | Trace the formal theorem, selected instance, certificate validation, construction, and intended conclusion. Shared theorem names do not establish identical scope. |
| Seeking a better definition | Extract operations, compatibility, gains, and costs from established proofs. Construct instances of the proposed intrinsic object and recover the required consequences. |
| Assessing originality and independence | Compare precise statements and proof mechanisms with prior work, while preserving the exposure restrictions of any declared independent experiment. Independent rediscovery does not establish priority. |

The fluid examples made these procedures concrete. The Boussinesq analysis
motivated a repeatable gain-and-return construction and an exact affine region.
The forced-Euler transfer motivated position-dependent amplitudes and transport
under the accumulated corrections. The unforced setting required replacing
unavailable forcing and deriving the estimate consumed by its correction
problem. IPM supplied a regularity-reserve example. These became direct
mathematical questions in the skills, with their derivation retained in
[the author record][methods-evidence].

The QED3 and YM4 material supplied equally concrete composition failures.
QEO1's assignments were explicitly human proof assignments, not a recovered
agent schedule. They still exposed how exact interfaces and common choices
could guide delegation. YM4's completed conditional deductions did not establish
the inputs needed for the global construction. Related QED3 outlines
distinguished equality before evaluation, evaluated equality, weak convergence,
and moment control. The synthesis retained those distinctions rather than
treating every plausible box in a dependency picture as globally complete.

### Parallel work, pruning, and adaptation

Parallel assignments required context policies suited to their relationship.

| Relationship between assignments | Context policy |
| --- | --- |
| Alternative mechanisms | Share the target and common controls. |
| Complementary lemmas | Share precise interfaces early. |
| Independent examinations | Preserve findings before comparison. |

Generic persona labels do not supply these distinctions.

Seed diversity was mathematical: representation, construction, regime,
structural property, direction of implication, or missing intermediate result.
The director had to explain which different uncertainty each branch could
resolve. Renaming the same missing lemma did not create another route.

A rejected pursuit retained its established identities, constructions,
conditional results, diagnostic code, counterexample, and exact failure scope.
It also recorded what new input or changed mechanism would justify reopening.
That retained mathematics could seed a successor. The original target remained
an outstanding obligation until its actual conclusion followed.

The first implementation still allocated exploration in whole waves. The
controller inference required a correction: a finished branch should influence
new work while slower peers continue. [Version 0.1.3][C3] introduced
[bounded continuation lanes][lane-workflow]. A continuation can use the returned
mathematics, frozen completed peer results, and metadata about active questions.
An active assignment is coordination information; it is not an established
lemma. New contexts are selected at assignment boundaries, so a running blind
examination keeps its original packet.

This was an operational deduction from overlapping work and evolving
mathematical inputs. It did not need a recovered private scheduler to justify
being encoded. The particular lane mechanism and numerical allowances were
implementation choices.

### Bounds and stopping

Historical numbers were kept attached to their original meanings.

| Historical observation | Meaning in its source |
| --- | --- |
| 60 launches; 58 runs | Accounting in the zeta campaign account. |
| 23 concurrent researchers | A reported point in that campaign. |
| Ten review passes | The retrospective stopping judgment in the supplied excerpt. |
| Initial checkpoint within ten tool calls | An E2 reporting requirement. |
| 1,500 tokens | A bound on individual messages in exposed worker briefs. |
| 250 words | A verdict-first final return in the E2-pairs recovery brief. |
| Four writer slots; six reviewer slots | Historical Armstrong driver defaults. |
| Four-hour general timeout; three-hour example reviewer timeout; one retry | Operational settings in the historical framework. |

Sources and exact locations are preserved in
[design provenance, “Exact public prompts and historical settings”][provenance].
These numbers did not become a mathematical certification rule.

The delivered package separately declared operational limits. Its
[contract example][package-readme] uses bounded campaign, branch, review,
repair, concept, and section allowances.

| Package setting | Limit and scope |
| --- | --- |
| Exploration continuation lanes | At most 4 per fan-out; respects a smaller configured branch limit. |
| Nested claim/review fan-outs | Can expose 16 workers; the package does not promise a global limit of 4. |
| Native role timeout | 14,400 seconds. |
| Process retry | 1 retry with the same packet. |

Stable scopes prevent a renamed exhausted lane from acquiring a new allowance.

Saturation was judged by information: what distinct question could another
investigation answer? Repeated agreement, elapsed time, or a configured limit
could stop a process without proving the theorem. An expert handoff preserves
the exact remaining mathematical question. It does not close an unfinished
proof assignment.

## 4. Prompt wording and agent identities

The prompt analysis distinguished public wording from newly written templates.
The zeta transcript exposed substantial launch memos, including selected
predecessor files, conjectural forecasts, controls, and compact return
requirements. Armstrong's historical sources exposed actual writer and reviewer
instructions. The private Alpöge system prompts were not recovered.

Short public fragments carried concrete obligations. Armstrong's writer prompt
says, “Outlines, summaries and earlier drafts are maps for finding things, never
evidence.” Its self-check asks for “your least certain sentence.” The prose
review prompt states, “Preserving formulas does not preserve meaning.”
The corresponding [writer][armstrong-writer] and
[prose-review][armstrong-prose] sources remain credited. These fragments
motivated reading actual source arguments and inspecting explanatory claims
outside displayed formulas.

The reconstruction developed the following prompt family. The table records
what was encoded, not a claim that a historical private controller used these
exact templates.

| Prompt purpose | Mathematical obligation encoded |
| --- | --- |
| Establish the research contract | Work on the exact proposition; distinguish proofs, conditional reductions, computations, and ideas; identify and address the first unjustified implication. |
| Reconstruct prior work | Recover exact hypotheses and the decisive mechanism, then identify the changed step in the target setting. |
| Generate seeds | Propose mechanisms that differ and give each a discriminating control and next investigation. |
| Investigate a mechanism | Develop or reject it while preserving the question; return the actual result and its argument. |
| Build a toy model | Preserve the relevant structure, solve the toy question, and locate the first failed transfer. |
| Examine controls | Stress the claimed implication while preserving its premises; diagnose disagreement. |
| Salvage | Retain valid mathematics and the sharp obstruction; state a concrete reopening condition. |
| Criticize a proof | Attack an assigned implication on a fixed version; keep the diagnosis separate from a proposed fix. |
| Reconstruct from a statement | Produce a derivation or counterexample using only the permitted statement and background; preserve it before comparison. |
| Adjudicate and repair | Inspect the actual finding and repair, including changed hypotheses and consumers; decide by argument. |
| Compare prior art | Identify inherited results, adapted mechanisms, and the exact residual contribution. |
| Formalize | Work on the bound formal target and distinguish implementation obstacles from mathematical gaps. |
| Compare semantics | Read the definitions and proposition and check their correspondence to the intended mathematical statement. |
| Simplify | Supply a complete replacement and inspect every affected consumer. |
| Read cold | Recover the result and mechanism from the manuscript and stated prerequisites; report what had to be guessed. |
| Recover interrupted work | Inspect surviving mathematics and continue from the last complete derivation. |
| Extract a concept | Propose an intrinsic object, construct instances, and recover the required consequences. |
| Choose the next action | Select a specific unresolved mathematical question whose answer could change the work. |

The delivered [role skills][skills] group these duties into the actual native
roles. Their identities are obligations and permitted information, rather than
a performance of being an optimist, skeptic, or famous mathematician.

## 5. From reconstruction to executable Spec Kit

### The native graph and its supporting artifacts

The initial implementation already contained native Spec Kit workflows. The
host correction later in the session did not require discarding that work.

The [YAML definitions][workflows] own execution. The
[workflow call graph][call-graph] and individual DOT files are derived views.
[Role skills][skills] supply the mathematical methods.
[Context contracts][context-contracts] select permitted information.
[The artifact protocol][protocol] and schemas bind the exact target, subject,
inputs, returned artifacts, and evidence dependencies. The helper supports
these contracts; it is not a second scheduler.

The target, a branch's result, the validity of an argument, a review's assigned
scope, semantic correspondence, provenance, and process completion remain
distinct. This matters when a failed process leaves useful mathematics, a
successful process returns an objection, a side theorem fails to imply the
target, or a formal proof establishes a statement with the wrong meaning.

The package's proof-closing rule adapts the owning workspace's native
statement/research-task mechanism. It does not claim that every source project
used that rule. The `prove`, `settle`, and `report` goals have different
completion obligations. An unsuccessful proof request cannot be changed into a
report request to obtain a successful terminal status. The
[formal-binding protocol][formal-binding] specifies the existing native proof
input, exact target binding, checking, and independent semantic match.

### Release history

Dates below use Asia/Taipei. The commits identify the actual changes; the release
sequence does not imply that every earlier version satisfied the assignment.

| Date | Revision | Substantive change |
| --- | --- | --- |
| 10 December, 02:16 | [4541fb86][C0], 0.1.0 | Added native research workflows, role skills, packet contracts, exact-target binding, formal proof integration, and derived graph views. Also supplied a private ChatGPT package. |
| 10 December, 15:40 | [2f7c34c0][C1], 0.1.1 | Added independent statement drafts and reconciliation; separate manuscript examinations; immediate examination of surviving branches; retained dispatch context; recovery-to-formalization input; result inspection before freezing; saturation handling; source-to-implementation correspondence. |
| 10 December, 16:16 | [f71547e0][C2], 0.1.2 | Developed the mathematical decision procedures; replaced 4 generic reviewer-category assignments with concrete questions derived from each candidate; allowed independent reconstruction during repair; supplied sources for examining explanatory prose. |
| 10 December, 16:47 | [45b18865][C3], 0.1.3 | Replaced the whole-wave allocation barrier with bounded per-return continuation lanes and selected frozen peer context. |
| 10 December, 17:40 | [91996b08][C4], 0.1.4 | Removed workflow-design provenance from operative skills and methods, preserved it in author documents, and restricted runtime resources. |
| 10 December, 18:44 | [81296c00][CTX] | Added the downstream-context contribution policy through the explicitly authorized single-file GitHub API route. |
| 10 December, 23:15 | [79f69a43][C5], 0.1.5 | Corrected native delivery, installed and registered the extension and workflows, completed command resources, fixed resource path resolution, removed the ChatGPT source manifest, and added the package-host contribution lesson. |

The first source-coverage correction found that several procedures existed in
prose without equivalent executable routes. It also found paths that dropped
context needed by the next worker. The fix changed the actual graph and carried
the missing mathematics into dispatch and recovery.

The next correction addressed the gap between a role name and a mathematical
assignment. Generic reviewer categories had been used as complete attacks.
The revised review planning formulated the exact mathematical questions before
dispatching fresh reviewers. Reconstruction had previously been gated on a clear
adjudication; it was moved into the examination round so another architecture
could help while repair remained active. Applicable earlier derivations were
retained.

Exposition required its own distinctions. Independent statement drafts and
clause comparison constrained what prose could claim. Source fidelity,
explanatory truth, statement ownership, and cold reading became separate
examinations. In particular, the prose examiner needed the source proof to
check claims outside displayed statements. A manuscript-only reader serves a
different purpose and cannot replace that comparison.

## 6. The context-contamination correction

### The actual defect

The skills supplied to mathematical workers included commentary about how the
workflow had been inferred, who supplied particular practices, and what could
not be established about a private harness. That commentary belonged to the
author's reconstruction. It did not help a worker perform its assigned
mathematical task.

One removed passage explained that the controller policy was inferred from
overlapping investigations and should be implemented without proof that a
private harness had used it. That is a useful statement in
[design provenance][provenance]. It is an inappropriate addition to a worker
asked to choose the next mathematical question.

The owner's objection concerned the receiving agent's actual context. It could
not be repaired by adding another warning telling that agent to disregard the
information. The correction therefore changed the supplied text and resource
paths.

### What changed, and what was retained

All role skills were inspected. The correction changed the skills containing
the irrelevant source commentary, rewrote the operative methods as direct
mathematical procedures, and retained the source narrative in
[design provenance][provenance], [the annotated methods][methods-evidence], and
[skill origins][skill-origins].

For example, a historical discussion of Boussinesq and Euler became direct
instructions to examine self-advection, establish the needed affine region,
derive a return operation, recompute variable-coefficient transport, and account
for admissible residual corrections. The mathematical work survived. The worker
no longer needed a narrative about which collaboration motivated the rule.

Necessary mathematical attribution also survived. A worker adapting a known
proof still needs the source, exact hypotheses, and credit for the borrowed
argument. Removing workflow genealogy does not authorize concealing the
provenance of the mathematics under investigation.

The old operational provenance path was removed from the published runtime
bundle. The command resource allowlist excluded author design history.
Armstrong's credit remained in package notice metadata. The native installation
later copied the source package, including its `design/` directory, into the
installed extension; that filesystem presence is distinct from the resource
allowlist and the required worker reads. The implementation supplies a context
contract, not an operating-system access sandbox.

### Information boundaries retained in the design

[The context contract][context-contracts] states the detailed rules. Several
distinctions were central to the correction:

| Recipient | Information needed for its job | Information that would defeat the assigned examination |
| --- | --- | --- |
| Research worker | Exact obligation, common definitions and controls, selected source arguments and predecessor constructions. | Unrelated campaign narrative or favorable review labels supplied as evidence. |
| Proof-visible critic | The fixed claim and proof, permitted imports, and its concrete attack. | Other reviewers' verdicts and persuasive claimant commentary. |
| Statement-only reconstructor | The statement, definitions, and allowed background. | The candidate proof, hints about its successful route, or an earlier reconstruction. |
| Repairer or adjudicator | Preserved findings and their mathematical support, together with the candidate. | A requirement to decide by consensus or accept the director's confidence. |
| Semantic examiner | The intended target and actual formal definitions and statement. | Proof implementation used to make an incorrect formulation seem settled. |
| Cold manuscript reader | The manuscript and explicitly stated prerequisites. | Hidden source notes, earlier reader reports, and private repairs. |
| Workflow author | Source history, design rationale, attribution, and evaluation findings. | This role is where that meta-information belongs. |

Fresh context, proof blindness, verdict blindness, tool restrictions, process
isolation, and mathematical independence were not treated as synonyms.
Preserving a first attempt allows later comparison and synthesis. Sharing after
that point can be useful; sharing before it can destroy the intended
independence.

## 7. Why the contribution policy had to change

At the time of the complaint, `CONTRIBUTING.md` was an empty contribution-lesson
template. It did not address downstream context.

The repository already had applicable rules in
[writing-for-agent-audiences][agent-audiences]:

- `AGENT002` restricted meta-instructions to tasks where the meta-level was the
  actual subject.
- `AGENT005` required evaluations to be distilled into direct task rules.
- `AGENT021` kept evaluation notes with the author and gave the worker the
  invariant it needed.
- `AGENT022` separated worker duties from orchestrator concerns.

The authoring route required those policies. Their existence had not prevented
the contribution from mixing audiences. A report that the policies already
existed would therefore have left the concrete failure unchanged.

[CTX001][contributing-context] made the contribution entry point explicit:
define permitted inputs by role and phase, then inspect the actual assembled
context. Its scope includes inherited conversation, automatic context, linked
reads, retrieved sources, packaged resources, supplied artifacts, and recovery
summaries. It names the observed failure classes and preserves mathematical
sources needed by the receiving role.

This session added `CTX001` and later `PKG001`. The present file also contains
`POL001` and `FLOW001`; those came from other work and are not claimed as
changes made here.

### The narrow delivery exception

The normal policy delivery encountered distinct connector failures. The
laptop's old approved path resolved to a checkout outside its approved roots at
that time. The rack route encountered a dirty, diverged checkout and then
timeouts during the attempted isolated delivery. The record did not establish a
successful source edit through that timed-out attempt.

The assistant prepared the exact contribution-policy change and asked for the
exception required by the local-hook rule. The owner approved it. The resulting
[commit][CTX] changed only `CONTRIBUTING.md`, using the GitHub API with a guarded
non-forced ref update and read-back. That exception applied to this change; it
was not a standing authorization to bypass future delivery hooks.

## 8. The mistaken plugin delivery and its correction

### What was wrong with the completion claim

After the context correction and contribution policy landed, the owner asked
whether all session work was finished. The assistant inspected the then-current
source and private ChatGPT release and obtained bounded independent
assessments: source/method coverage and graph/context coverage. Neither found a
concrete remaining obligation within its inspected scope.

Those assessments were useful for the questions they examined. They did not
establish that the delivered plugin used the host named in the assignment. The
final answer nevertheless claimed completion and linked the ChatGPT plugin.
The owner then explicitly identified Spec Kit as the intended plugin system.

The failure was in the acceptance boundary. The completion decision treated
source coverage, package consistency, and successful private upload as enough.
It had not matched the publication and installation path to the requested host.
No amount of agreement about the internal research graph answered that missing
question.

### Native delivery work

The correction read the native Spec Kit installation and resource behavior. It
retained the existing native graph and corrected the package around it.

The extension installer registers declared commands. Installing the extension
alone does not register every YAML workflow or turn every bundled role skill
into a separately installed top-level skill. The package therefore installs its
worker command through `specify extension add` and its workflow files through
`specify workflow add`. The installed command is
`speckit.mathematical-research.work`; `mr-campaign` is the campaign entry
workflow. The roles are resources chosen by the assigned packet.

The previous nonempty command resource list was incomplete. Its copied resource
view omitted files referenced by the command and supporting instructions,
including schemas and helper dependencies. [The 0.1.5 manifest][extension-manifest]
includes the actual operational references, schemas, command, skills, helper
scripts, dependency metadata, workflows, and diagrams. It excludes design
history from that resource list.

Native `--dev` installation copies the package and workflow definitions. The
README now states how to refresh those copies after source edits. The worker
command resolves the role and protocol using the exact absolute paths already
supplied in its packet, then reads the sibling context contract. That avoids
assuming a particular working directory or a path rewrite that the native host
does not perform. See [installation instructions][package-readme] and
[the worker command][worker-command].

The source `plugin.json` for the ChatGPT package was removed. The package
version became 0.1.5, and [PKG001][contributing-package] requires reading the named
host's manifest and installation interface and inspecting the commands and
resources produced there.

| Native delivery observation at the closing revision | Recorded result |
| --- | --- |
| Extension discovery | `mathematical-research` 0.1.5, enabled. |
| Workflow registration | 29 native workflows installed; `mr-campaign` resolved with its entry inputs. |
| Worker command | Registered for the project's OpenCode integration. |
| Supporting skills | 15 role skills supplied as packet-selected resources. |
| Source and installation | Authored package, installed payload, workflow registry, and generated command were committed. |
| Delivery | Normal local hooks ran; commit [79f69a43][C5] reached remote `main`. |

Most of the native-delivery commit's large diff consisted of the host's copied
installation artifacts. That diff size is not a measure of new mathematical
analysis.

### The remote ChatGPT artifact remained

The mistaken ChatGPT plugin was a **private user-scoped** artifact. The last
observed release was 0.1.4, identified by
`pluginrel_6b1a73e6a1008191a153be7904125d66`, under
`plugins_6b199a9fac3081918a60e8126586cef5`.

It was not deleted or uninstalled during the native correction. Removing its
source manifest did not delete the remote artifact. The correction delivered
the requested native package; it did not erase the earlier publication. The
record therefore makes no claim that the accidental ChatGPT listing was removed
or that it had been publicly distributed.

## 9. Tooling and review process

The investigation used parallel research and inspection tasks for public papers
and posts, repository evidence, controller inference, mathematical coverage,
graph coverage, context policy, and native packaging. The specialist returns
were integrated into the source records and implementation. Their conclusions
remained evidence to inspect, rather than a substitute for the owner's
assignment.

The tool work had several distinct forms of failure:

| Event | Effect and resolution |
| --- | --- |
| Some original-source retrievals failed | Retained local text or identified mirrors supplied the inspected material. The source record preserved that retrieval path. |
| Rack connector calls timed out during delivery work | The affected work was not treated as landed merely because a command had been sent. Working laptop delivery was used when available. |
| The old laptop path was outside approved roots after resolution | The contribution-policy edit used the specifically approved API exception. Later native delivery used the newly approved canonical checkout. |
| Native installation copied helper source files | A connector reuse guard initially refused further commands. Its expanded result identified `REUSE_SEARCH_PENDING`; the supplied reuse record accounted for the native installed copies. The guard was not bypassed. |
| Native pre-push ran a provider-config build | The hook behavior was observed despite the README's instruction-only description. The work did not manually edit provider configuration; the native delivery ended with a clean checkout. |
| 2 completion reviews inspected bounded content questions | Their scope did not include proving that a ChatGPT publication fulfilled a Spec Kit delivery request. The later host correction supplied that missing inspection. |

The contribution-policy exception and the native correction used different
delivery paths. The former was an approved single-file API change. The latter
used the existing laptop checkout, normal hooks, native installation, and a
normal push. No branch or pull request was presented as the requested result.

This retrospective was prepared through the repository's
[writing workflow](workflows/writing.yml), using the conversation as its primary
record, the release history as evidence of edits, and the source/design artifacts
for the mathematical synthesis. The private run recorded the owner's messages
and starting revision before drafting. Its source comparison retained the
individual corrections instead of compressing them into a generic success story.

## 10. What the checks established

The owner's distinction between mechanical consistency and substantive coverage
is essential to understanding the process. The session eventually used both,
but they answered different questions.

| Question | Relevant evidence | What the evidence did not establish |
| --- | --- | --- |
| Does the reconstruction reflect the material actually researched? | Reading the papers, transcripts, source prompts, and design records; comparing their mathematical content with the skills and routes. | Identity with an unreleased private controller, or completeness of all possible public material. |
| Did the implementation omit a researched procedure? | Source-to-implementation comparison, including worker decisions and downstream context. | Research effectiveness from file presence or a mapping row. |
| Can the native graph be parsed and its references resolved? | Native workflow validation, child/export checks, expression checks, and derived DOT parsing. | Quality of a mathematical judgment or sufficiency of a proof. |
| Do the helper's concrete contracts reject certain mismatches? | Focused artifact exercises for forbidden supplied context, stale versions, bounds, retained context, recovery, and unsupported completion. | Actual exposure history, independent errors, or truth of mathematical prose. |
| Did the context correction change what workers were supplied? | Inspection of operative skills, linked references, resource lists, and the published runtime files. | Operating-system isolation from every file in a shared checkout. |
| Was the named host actually used? | Native extension discovery, command inspection, workflow registration, and installed resource/path inspection. | That a successful upload to another host was equivalent. |
| Did the repository changes land? | Commit contents, guarded API delivery where authorized, normal hook output for native delivery, and remote ref inspection. | That the mathematical process had been empirically exercised on a new research campaign. |

A new theorem-discovery campaign was not run as part of creating the extension.
The session therefore supplied no empirical result showing how well this design
performs on research problems. That is a boundary of the evidence, not a reason
to omit the requested inference or to redefine the artifact task as a new
theorem-proving assignment.

## 11. Failure mechanisms and durable corrections

The session exposed failures at several different boundaries. Treating all of
them as a need for more tests would repeat the first mistake.

| Failure mechanism | Observable defect | Correction made |
| --- | --- | --- |
| Mechanical completion substituted for understanding | The response listed consistency checks while researched mathematical procedures were absent or too generic. | Source-to-implementation comparison, worked mathematical procedures, and corresponding native routes. |
| Inference was inhibited by an unavailable historical proof | Useful design could be left undeveloped because no private controller source established it. | Explicit separation of source observation, developed deduction, and implementation choice in author documentation. |
| Role labels substituted for mathematical questions | Reviewers were given categories without the candidate-specific implication or test. | Review planning derives actual attacks before dispatch. |
| A tidy sequential account displaced adaptive work | Reconstruction waited for cleared review; new exploration waited for the slowest branch. | Overlapping reconstruction and bounded per-return continuation. |
| Author context entered worker context | Operative instructions discussed workflow attribution and private-adoption caveats. | Direct mathematical instructions, separate design records, restricted worker resources, and `CTX001`. |
| Existing policy was not applied at the contribution boundary | Agent-audience rules existed while the contribution template had no lesson and the actual prompt package remained contaminated. | A contribution rule that points to the canonical policies and requires inspecting assembled inputs. |
| A familiar plugin system displaced the specified host | The completion answer linked a private ChatGPT plugin for a Spec Kit request. | Native packaging and registration, complete resources, corrected path semantics, and `PKG001`. |
| Bounded reviews were promoted into a whole-task verdict | Source/method and graph/context reviews did not establish host-correct delivery, yet the session was declared complete. | Inspection of the actual installed host artifacts and a correction to the delivered result. |

The durable corrections change mathematical assignments, information supplied,
or native delivery behavior. The retrospective records those changes without
turning the history itself into another worker instruction.

## 12. Artifact map and historical disposition

| Artifact | Durable location and purpose |
| --- | --- |
| Native extension | [Package directory][package], with its manifest and installation instructions. |
| Executable state machines | [Native YAML][workflows]; [derived call graph][call-graph] for navigation. |
| Mathematical working instructions | [Role skills][skills] and [operational methods][methods]. |
| Information and artifact contracts | [Context rules][context-contracts], [protocol][protocol], and linked schemas. |
| Source evidence and inferential reasoning | [Design provenance][provenance], [annotated methods][methods-evidence], and [skill origins][skill-origins]. |
| Attribution for adopted public workflow ideas | [Package notice][notice] and the historical source locators. |
| Contribution lessons from this session | [CTX001][contributing-context] and [PKG001][contributing-package]. |
| This conversation and process | This document, outside the extension's installable package and worker resources. |
| Accidental remote package | The private ChatGPT artifact identified above remained after native delivery. |

The recorded result is a native Spec Kit research extension with the source
analysis and context corrections preserved, plus an explicitly identified
residual private artifact from the mistaken host delivery. The earlier
whole-session completion claim failed to account for the host requirement.
The final native correction addressed that requirement through the actual
Spec Kit installation and registration path.

### Record basis

The chronological edit claims above are backed by the linked commits. The
dialogue account uses the conversation and its continuation record; it is a
synthesis, not a claimed verbatim export of every assistant message or tool
event. The laptop's recorded workstreams for context delivery and native delivery
were consulted as tool-history evidence. Those records contained tool calls
rather than separately captured user/assistant dialogue.

The initial reconstruction, the zeta-method analysis, and the
collaboration-method analysis were read alongside the committed design records.
The exact release revisions identify what changed during this session.
Later unrelated repository changes do not become part of this session merely
because they share the same branch.

[package]: extensions/mathematical-research/
[package-readme]: extensions/mathematical-research/README.md
[extension-manifest]: extensions/mathematical-research/extension.yml
[worker-command]: extensions/mathematical-research/commands/work.md
[workflows]: extensions/mathematical-research/workflows/
[lane-workflow]: extensions/mathematical-research/workflows/exploration-lane.yml
[call-graph]: extensions/mathematical-research/diagrams/workflow-calls.dot
[skills]: extensions/mathematical-research/skills/
[orchestrate-skill]: extensions/mathematical-research/skills/research-orchestrate/SKILL.md
[sources-skill]: extensions/mathematical-research/skills/research-sources/SKILL.md
[explore-skill]: extensions/mathematical-research/skills/research-explore/SKILL.md
[methods]: extensions/mathematical-research/references/mathematical-methods.md
[context-contracts]: extensions/mathematical-research/references/context.md
[protocol]: extensions/mathematical-research/references/protocol.md
[formal-binding]: extensions/mathematical-research/references/protocol.md#formal-binding-and-actual-proof-completion
[provenance]: extensions/mathematical-research/design/provenance.md
[methods-evidence]: extensions/mathematical-research/design/methods-evidence.md
[skill-origins]: extensions/mathematical-research/design/skill-origins.md
[notice]: extensions/mathematical-research/NOTICE.md
[agent-audiences]: ../opencode/skills/writing/agent-audiences/agent-audiences.md
[contributing-context]: ../CONTRIBUTING.md#ctx001-deliver-the-context-permitted-for-the-receiving-role
[contributing-package]: ../CONTRIBUTING.md#pkg001-deliver-through-the-extension-system-named-in-the-task
[C0]: https://github.com/dzackgarza/ai/commit/4541fb861023aa30b5f12a1e6855742d794b00e9
[C1]: https://github.com/dzackgarza/ai/commit/2f7c34c034b56c94389b19778dfc650829ed3e15
[C2]: https://github.com/dzackgarza/ai/commit/f71547e0148a6472f2c8d739e69da8b7d25e1e89
[C3]: https://github.com/dzackgarza/ai/commit/45b1886521c773e85edf4bdc793e76671ee49a90
[C4]: https://github.com/dzackgarza/ai/commit/91996b08b33a5c54f38b6d5f65b95a14ad87d14e
[CTX]: https://github.com/dzackgarza/ai/commit/81296c0020ab77ab4714501fd3ae35942861eebb
[C5]: https://github.com/dzackgarza/ai/commit/79f69a43366ae954afcd232304b4aae6d4ac4448
[zeta-paper]: https://assets.claude.com/564f962e60643842f5fcb4a17c9dbc8f608f1c37.pdf
[zeta-transcript]: https://assets.claude.com/8a0d1add3c637b858a9a181e98c40e9548c3f44f.pdf
[zeta-account]: https://assets.claude.com/d7f3ecf1d01392d887f8bc974ca187e2a121b1ed.pdf
[zeta-methodology]: https://www.anthropic.com/research/riemann-zeta
[e2-launch]: https://assets.claude.com/8a0d1add3c637b858a9a181e98c40e9548c3f44f.pdf#page=8
[zeta-remarks]: https://assets.claude.com/564f962e60643842f5fcb4a17c9dbc8f608f1c37.pdf#page=33
[zeta-overlap]: https://assets.claude.com/d7f3ecf1d01392d887f8bc974ca187e2a121b1ed.pdf#page=11
[grh]: https://alpo.ge/remark.pdf
[ipm]: https://arxiv.org/pdf/2609.16470
[boussinesq]: https://courant.nyu.edu/~tristanb/boussinesq.pdf
[forced-euler]: https://cims.nyu.edu/~tristanb/euler.pdf
[unforced-euler]: https://arxiv.org/pdf/2611.26772
[navier-stokes]: https://github.com/tristanbuckmaster/navier-stokes/blob/main/paper/finite-time-blow-up-navier-stokes.pdf
[yang-mills]: https://github.com/ethanwsussman/Yang--Mills-LLM-experiment
[qeo1]: https://raw.githubusercontent.com/ethanwsussman/Yang--Mills-LLM-experiment/main/QED3/OLD/Submanuscripts/QEO1.pdf
[ym4]: https://raw.githubusercontent.com/ethanwsussman/Yang--Mills-LLM-experiment/main/YM4/YM4_assembly_overview.pdf
[formal-readme]: https://github.com/anthropics/formal-math/blob/main/zeta23/README.md
[formal-metadata]: https://github.com/anthropics/formal-math/blob/main/zeta23/formalization.yaml
[armstrong-historical]: https://github.com/scottnarmstrong/enslopification/tree/af3fe9641768ee82642a5b81a2a396ec722e1499
[armstrong-later]: https://github.com/scottnarmstrong/enslopification/tree/3d6bff2a246afa0d546f3914486189e1414426e5
[armstrong-writer]: https://github.com/scottnarmstrong/enslopification/blob/af3fe9641768ee82642a5b81a2a396ec722e1499/skills/writing-workflow/assets/prompts/writer-common.md
[armstrong-prose]: https://github.com/scottnarmstrong/enslopification/blob/af3fe9641768ee82642a5b81a2a396ec722e1499/skills/writing-workflow/assets/prompts/review-prose.md
[november-post]: https://x.com/__alpoge__/status/2124987173439209561
[december-post]: https://x.com/__alpoge__/status/2130080183470411888
[interview]: https://www.lesswrong.com/posts/DgnQRGeGD27unRcGv/tristan-buckmaster-numberphile-interview-transcript
