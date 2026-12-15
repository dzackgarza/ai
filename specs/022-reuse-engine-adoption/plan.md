# Plan: Ordinary implementation work adopts existing engines and deletes bespoke replacements

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- `opencode/skills/known-solution-first/SKILL.md`: make the description and opening trigger on ordinary implementation responsibilities and repairs to local invented machinery, not only named external errors/standards. Keep the existing procedure and add the responsibility-recognition, capability-check, owner-change, accumulated-repair and deletion/completion requirements at that owner. Keep the skill description one sentence, at most 160 characters, starting with "Use when", as required by `README.md` "Working in this repo".
- `AGENTS.global.md`: update the existing concrete-object routing row(s) for ordinary implementation responsibilities and local-machinery repairs so the skill is reached before custom design; preserve the existing external-error, standard/idiomatic, parity/interop and dependency rules.
- `spec-kit/workflows/owner-sdd.yml`: update the product-ideation, interaction-design, plan and execute gate messages to require the existing procedure at responsibility recognition, a capability check that changes ownership, planning through real callers (dependency config, smallest adapter, complete data transition, deletion), repair-accumulation reconsideration/spec correction, and product/deletion judging. Add no stage or gate.
- `opencode/skills/plan/SKILL.md`, `opencode/skills/speckit-plan/SKILL.md`, `opencode/skills/speckit-implement/SKILL.md` and `spec-kit/workflows/README.md`: align existing planning/implementation instructions and the shared product-design/plan/execute procedure with the same requirements; keep Frontier Simplify process-focused and remove no legitimate failure-analysis scope.
- The linked product issues #74, #75, #77, #66, #60 and #62 and evidence index #78 keep their own owners and acceptance. Do not modify `automated-reviews/ai#8` here.

## Design decisions

- The defect is that existing rules are not reached from ordinary responsibility/repair situations and do not always require the selected owner to change. Extend the actual skill/open and existing workflow instructions rather than adding a policy restatement or checker.
- A capability rejection must cite the installed/pinned public API or implementation, inspect the manifest and same-repo usage, and name concrete required behavior unsupported by the candidate. A failed symbol-name grep or package aversion is not evidence.
- The replacement plan is dependency configuration plus the smallest required domain adapter, a complete data transition when needed, and deletion of the superseded engine from every affected live path. Side-by-side code, wrappers and relocation stay unresolved.
- Accumulated repairs are a design-return trigger: perform the fresh capability check before extending, and correct a governing specification that preserved the mistake.
- Acceptance judges actual public behavior and source semantics, preserves mathematical assertions/data/identities/provider behavior/portability, and removes tests freezing replaced incidental details. No new tracking file, quota, microtest or approval is added.

## Historical grounding and test boundary

Before editing, record the original-transcript analysis and baseline for the relevant motivating cases, corroborated with actual commits/issues/artifacts, as required by #109. The evidence goes to #76 and its existing linked owners; no standalone progress diary or new tracker is created.

The instruction change is verified with focused existing checks plus a real-run demonstration:

- `just test-speckit-flow` validates the shared workflow definitions with the native parser after gate-message edits.
- Skill-vault checks (`just check-skill-wikilinks`, `just check-skill-frontmatter` or the repository's existing skill check) verify the skill description/links; run one relevant check at the edit boundary.
- A real linked remediation (for example the concrete #74 or #66 work or another actual assignment whose owner suite records the baseline) is inspected before and after the change: ordinary request without a library hint, disproved incompatibility rationale checked against the dependency, selected owner integrated, and old engine deleted. The evaluation distinguishes measured outcomes from hypotheses and records results on #76; it does not close the linked issues.
- A synthetic assertion that the new wording exists is not acceptance. No live service/model probe is needed for the instruction edits.

## Order

T001 first recovers the historical-transcript baseline and updates the existing skill and routing entry point, so ordinary requests reach the procedure. T002 updates the actual shared workflow design/spec/plan/execute instructions and existing plan/implement skills to require capability-based owner selection, caller-based replacement, repair-triggered reconsideration and deletion/product acceptance. After T002 lands, the real linked remediation demonstration and effectiveness evaluation are recorded on #76 against the unchanged acceptance; any discovered instruction defect is corrected at its owner and the affected evaluation reused or repeated.
