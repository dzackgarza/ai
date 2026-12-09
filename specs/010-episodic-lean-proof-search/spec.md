# Does episodic proof search from a validated sketch settle harder propositions

**Issue**: [dzackgarza/ai#53](https://github.com/dzackgarza/ai/issues/53). Research route: the deliverable is a measured comparison, then the smallest workflow change that the evidence supports.

## Question

Does the proof worker of `research-task.yml` settle more fixed Lean propositions `P` when each episode restarts from the last compiler-checked sketch with a short account of what it learned, compared with repeated submission of a complete candidate? Source: Tsoukalas et al., "Advancing Mathematics Research with AI-Driven Formal Proof Search" (arXiv 2605.22763v2), the basic agent of section 2 and Appendix A.

## Requirements

- **FR-001 Reading.** Read the paper's sections 2, 3 and 5 and Appendix A.1 and A.2 (prompts, selection, validation), and the released artifacts (`google-deepmind/alphaproof-nexus-results`). Record what the basic agent keeps between episodes and what its validator checks. Replay the released Erdős #125 file's final declaration against the original problem.
- **FR-002 Basic mechanism only, first.** The tested mechanism, inside the existing proof worker:
  - A sketch is a Lean module in run-owned scratch storage (the run directory), outside the solution module and outside every dependency export. It can hold `sorry`. It is checked with the project's own Lean (`lake env lean` on the scratch module in the pinned project).
  - The worker keeps the last sketch that compiles. A sketch that fails to compile does not replace it.
  - `sketch-notes.md` in the run directory holds, for the next episode: the next unresolved goal, what earlier approaches established, and what they ruled out, each with its mathematical reason.
  - A fresh episode gets the exact `P`, the kept sketch, the notes, the applicable sources and Lean's feedback.
  - At a real mathematical obstruction the worker starts an alternate route from the original binding. A lemma that the alternate route proves and checks transfers to the first route with its dependencies.
- **FR-003 Acceptance stays native.** A scratch placeholder never discharges a task. Only `result : P` or `result : Not P` accepted by the native Comparator settles `P`. A reduction to new propositions passes `check-reduction` and is not a proof of `P`. A failed search is unsettled, not a disproof. No speculative commit on `main`.
- **FR-004 Comparison.** Arms: (A) the present workflow; (B) the basic mechanism. Both arms run inside one proof run, because `speckit-flow` refuses a second proof run on one task; a proof from arm B is not published until arm A ends. The episode cap of each arm is the attempt budget of the run. Targets: at least one proposition that an earlier run left unsettled and at least one formalization of a known source proof, from the current research programme, each with the same producer-approved `P`, dependencies and budget in both arms. Report for each target and arm: accepted `P`, accepted `Not P` or unsettled; the cost in submitted candidates, episodes and tokens, with failures included; and the argument or lemma that transferred between episodes or routes. `sorry` counts and gate advances are not results.
- **FR-005 Population arm, conditional.** Only when arm B loses insights that a second route had, or its cost is the problem: test selection among several kept sketches on the scratch artifacts that arms A and B produced. No Elo service, scheduler or database is built for the test. Exact-goal caching is used only when an existing tool keys it on the full local context, dependencies and toolchain.
- **FR-006 Adoption.** Two targets give no success rate, so adoption is the owner's decision on #53 in every outcome. The report states what each arm did on each target and gives no verdict. Default until the owner decides: no adoption. On a decision to adopt, FR-002 is encoded in the `solve-mathematical-task` and `diagnose-attempt` gates of `research-task.yml` and in the proof execution text of `speckit-implement`, and `just pin-research-blobs` runs.
- **FR-007 Record.** One report in `docs/` with the reading notes, the targets, the per-arm results and the decision; a summary comment on #53 links it.

## Acceptance

- Each target has a result for each arm from a real run, with the Comparator log for each accepted result.
- The adoption question of FR-006 is on #53 with the report.
- No scratch file is in a solution module, a dependency export or a commit on `main` of the research repository.

## Out of scope

Source-first discovery (#51); process recovery (#15); reproduction of the paper's reported numbers.
