# Episodic proof search: reading notes

These notes record what the AlphaProof Nexus paper and its released artifacts
say about episodic Lean proof search. They are the reading of FR-001 of
[specs/010-episodic-lean-proof-search](../specs/010-episodic-lean-proof-search/spec.md)
(issue [#53](https://github.com/dzackgarza/ai/issues/53)). The proof worker
instructions of arm B (task T002) start from them.

## Sources

| Source | Revision read | Locator form |
| --- | --- | --- |
| G. Tsoukalas et al., "Advancing Mathematics Research with AI-Driven Formal Proof Search", [arXiv 2605.22763v2](https://arxiv.org/html/2605.22763v2) | HTML of v2, read 2026-12-10 | section (§) and figure (Fig.) of v2 |
| [google-deepmind/alphaproof-nexus-results](https://github.com/google-deepmind/alphaproof-nexus-results) | `0647711a71183c1ea492ad60860776617ce1ea88` (2026-06-05) | path |
| [GasStationManager/SafeVerify](https://github.com/GasStationManager/SafeVerify), README, the paper's validator (reference 24) | `b291b588a53999a7e837dda61c7dbfe8c550c814` (2026-04-22) | README section |
| This repository: [`spec-kit/workflows/research-task.yml`](../spec-kit/workflows/research-task.yml), [`scripts/lean_actions.py`](../scripts/lean_actions.py), [`scripts/speckit-flow`](../scripts/speckit-flow) | `a8f861b2` | workflow step ID or function name |

Figures 4 to 8 of the paper are images. The notes quote them from the
rendered SVG files of the v2 HTML.

## What the basic agent keeps between episodes

The basic agent is agent (A) (§2 "Agent Architecture"; §A.1 "Basic Agent";
pseudocode Fig. 4; prompt Fig. 8).

- **The sketch is the only state.** A sketch is a Lean file: the target
  theorem, its definitions and imports, and `sorry` where proof is missing
  (§2 "Input and Output"). The prompt says: "Only file content will be passed
  to the next session" (Fig. 8). The conversation, the compiler messages and
  the rejected drafts of an episode do not go to the next episode.
- **The lessons are comments in the sketch.** "If the sketch contains sorry
  when the episode terminates, the subagent adds a comment to the sketch
  summarizing the lessons learned from the episode. The resulting sketch is
  the input to the next episode" (§2; the same in §A.1). The prompt tells the
  model to "Put any findings, plans or solutions as comments in the file"
  (Fig. 8).
- **A rejected sketch does not replace the kept one.** In Fig. 4,
  `prover_step` returns the sketch only when
  `lean_compiler.verify_integrity(sketch)` holds (lines 13-14), and
  `prover_subagent` assigns `sketch = new_sketch` only when a sketch comes
  back (lines 19-20). §A.1: "If validation fails, the subagent reverts to the
  previous sketch." The prompt: "Don't end a session with the code which
  doesn't compile. You session will be discarded if the final proof doesn't
  compile" (Fig. 8).
- **The loop ends on budget or on a sorry-free sketch.** Fig. 4 line 18:
  `while within_budget() and sketch.contains_sorry()`. §A.1: "If validation
  succeeds and the proof is sorry-free, the proof is returned."
- **Subagents share nothing.** $N$ subagents start from the same initial
  sketch, share no state, and stop when one of them finds a proof (§A.1).
- **Inside an episode** the model edits the sketch with a `search_replace`
  tool. Lean compiles the sketch after each edit, and the compiler output goes
  back to the model (§2; Fig. 4 lines 7-11).
- **The edit boundary.** The user marks the regions that the agent can change
  with `EVOLVE-BLOCK` and `EVOLVE-VALUE` comments (§2 "Input and Output"). The
  prompt repeats the rule (Fig. 8).
- **Search advice in the prompt** (Fig. 8): when stuck, "study specific cases,
  or define and attempt to prove interesting generalizations,
  specializations, or variants of the problem statement as new helper
  lemmas"; "NEVER put off formalization work to the next session if you have
  more tool calls available".

## What the validator checks

- **The paper's statement.** At the end of each episode of agent (A), "the
  code is validated using SafeVerify, which checks the proof against the
  theorem specification and guards against environment exploits (e.g., axiom
  injection)" (§A.1). Fig. 4 names the call
  `lean_compiler.verify_integrity(sketch)` with the comment "Check for hacks"
  (line 13).
- **What SafeVerify checks** (README at `b291b588`, "List of checks performed
  by the script"). It takes two `.olean` files, a target and a submission.
  - It replays the content of each file through `Environment.replay`, so the
    kernel checks each declaration again. It does not replay the imports.
  - For each declaration of the target, the submission has a declaration with
    the same name, the same kind (definition or theorem) and the same type.
  - A definition keeps its body, unless the target's definition depends on
    `sorry`.
  - The submission uses no axioms other than `propext`, `Quot.sound` and
    `Classical.choice`.
  - No definition is `partial` or `unsafe`.
  - It does not check `implemented_by`, `extern` or `noncomputable`, and it
    does not guard the file system against code that runs at compile time.
- **A gap in the paper.** SafeVerify refuses the axiom `sorryAx`, but the
  sketch of a continuing episode contains `sorry`. The paper does not say
  which check a sketch with `sorry` passes in agent (A). For agent (D), §A.1
  step 3 names a different check at the end of an episode, "a sandbox check
  that permits sorry placeholders but verifies that the original target
  theorem statement was not altered", and step 4 uses SafeVerify only on the
  complete, sorry-free proof.
- **The environment.** Validation and compilation run in Docker sandboxes
  with Lean v4.27 and Pantograph (§A.1 "Implementation").

## Comparison with the local proof tooling

The local proof worker is the `proof-attempts` loop of
`spec-kit/workflows/research-task.yml`.

| Element | Basic agent (A) | Local proof worker |
| --- | --- | --- |
| What goes to the next try | The sketch file, with `sorry` and the lesson comments (§2; Fig. 8). | The committed solution module, `attempts.md` (attempt number, first error from the check log, one cause; at a new obstruction also its mathematical reason) and `scout.md` (routes) in the run directory (steps `solve-mathematical-task`, `diagnose-attempt`). |
| Unit that the budget counts | One episode; the loop runs while `within_budget()` (Fig. 4 line 18). | One submitted candidate, "not one edit" (step `solve-mathematical-task`); `count_attempt` in `scripts/speckit-flow` counts it against `attempt_budget`. A return to scouting at a new obstruction uses no attempt (step `diagnose-attempt`). |
| A candidate that the check rejects | The subagent reverts to the previous sketch (§A.1; Fig. 4 lines 19-20). | The workflow text names no revert. At step `diagnose-attempt` the worker records the failure and chooses `missing_lemma`, `wrong_route`, `new_obstruction` or `tooling_defect`. |
| An incomplete proof | A sketch with `sorry` is the input of the next episode (§2). | Not a result. The worker can choose `decompose`: it states the missing statements as `Prop` declarations and proves `C1 → … → Cn → P`; `check_reduction` in `scripts/lean_actions.py` compiles that theorem with `lake env lean` and accepts it only when `#print axioms` lists no axiom other than `propext`, `Quot.sound` and `Classical.choice`, so a `sorry` fails it. |
| Final validator | SafeVerify on a target `.olean` and a submission `.olean` (§A.1; README at `b291b588`). | Native Lean Comparator: `compare_proof` in `scripts/lean_actions.py` runs `lake comparator --config … --challenge-from-export … --solution-from-export … --paranoid`. `proof_config` in `scripts/speckit-flow` refuses a challenge configuration other than one theorem `result`, no definitions, and the permitted axioms `propext`, `Quot.sound` and `Classical.choice`. |

## The full agent, for comparison

Agent (D) adds a shared population of sketches, a ranking of sketches by
other models, and AlphaProof as a tool (§2; §A.1 "Full-featured Agent";
Fig. 5).

| Element | Paper |
| --- | --- |
| Parent selection | One root sketch and $M = 2$ inspiration sketches from the population (§A.1 step 1). The root comes from the 64 sketches with the highest Elo rating; the score is $q + c\sqrt{\sum_i V_i}/(v+1)$ with $c = 0.2$, where $q$ is the normalized Elo rating and $v$ the visit count (§A.1 "Evolutionary Selection"). |
| Prompt | The formal problem, the root's Lean source and plan, and AlphaProof feedback on the inspirations. The controller adds one random instruction such as "decompose unsolved goals", "combine ideas from prior attempts" or "try a completely new approach" (§A.1 step 2). The prover prompt has "Prior Attempts" and "Current Plan" sections and asks for a summary paragraph after the code (Fig. 6). |
| Ranking | Rater models rank $P = 7$ sketches by "the clarity of the proof strategy, the plausibility of remaining goals, and the mathematical novelty". A Plackett-Luce model with Gibbs sampling gives the Elo rating $1200 + 400\log_{10}\lambda^{\mathrm{mean}}$, where $\lambda^{\mathrm{mean}}$ is the posterior mean strength of the sketch (§A.1 "Elo-based Rating"). The rater prompt puts strategy and generality first, the quality of the `sorry` gaps second ("It is unacceptable to sorry the core insight of the proof"), and logical correctness third (Fig. 7). |
| Episode limits | At most 5 AlphaProof queries and 90 search-and-replace edits (§A.1 step 3). |
| Goal cache | A key for each open goal: "a deep hash of the exact formal Lean context and target". A proof or disproof found for the same key in any sketch goes into the current sketch (§A.1 "Global Goal Caching and Incorporation"). |

## What the paper reports about the two designs

- Agent (A) solved all nine Erdős problems that agent (D) had solved, in a
  comparison made after the fact on those nine problems only (§1; §5).
- Agent (D) cost 2 to 5 times less on problems #138 and #125, and about half
  as cost-efficient on the others (§5, Fig. 3). Costs have "high variance"
  (§5 "Cost and Variance").
- Agent (D) with one generator that samples from the population, in place of
  the previous session's output, did worse than the basic agent (§B.3).
- On failed problems, the best-rated sketches moved the core difficulty into
  one `sorry` in a helper lemma that restated the target, or relied on
  `sorry` lemmas that the agent called known results and that were
  hallucinations. "Explicitly prompting against this behavior failed to
  prevent it" (§3 "Failure Analysis").

## The released artifacts

The results repository at `0647711a` holds the Lean proofs (`APNOutputs/`),
prose proofs (`NaturalLanguageProofs/`), the list of attempted Erdős problems
(`erdos_problems_attempted.txt`, 352 lines; the paper says 353 in §3), and the
build configuration. It holds no agent controller, no prompt files and no
population history.
