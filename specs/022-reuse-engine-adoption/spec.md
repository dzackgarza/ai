# Feature Specification: Ordinary implementation work adopts existing engines and deletes bespoke replacements

**Feature Directory**: `specs/022-reuse-engine-adoption`

**Issue**: [dzackgarza/ai#76](https://github.com/dzackgarza/ai/issues/76)

**Status**: Draft

**Input**: Issue #76, its mandatory historical grounding clarification linked to #109, the audit evidence index in #78 and its comments, the existing rules in `AGENTS.global.md` and `opencode/skills/known-solution-first/SKILL.md`, `spec-kit/workflows/owner-sdd.yml`, and the concrete ai-owned remediation issues #74, #75, #77, #66, #60 and #62.

## Problem and design rationale

The existing rules already prefer dependencies and require a source-first survey, but ordinary work still builds a second catalog, table-recognition engine, cleanup implementation, record store or protocol and then repairs it. A policy statement alone did not change selected ownership. The correction changes the existing trigger, design, plan and execute instructions at their actual owners. It adds no new classifier, reviewer, approval gate, score or tracking system.

The evidence index #78 is the source record for the audited failures; it owns no implementation tasks and is not another execution system. Concrete product remediation remains owned by the issues already named there and in #76 (for ai, #74, #75, #77, #66, #60 and #62); completing this workflow correction does not close those issues. The separate overbroad reviewer passage owned by `automated-reviews/ai#8` is out of scope here.

## Historical grounding and evaluation requirement

Before changing instructions, analyze the relevant original agent transcripts in detail and corroborate them with actual work, commits, artifacts and outcomes. Identify the motivating failure mechanisms, applicable requirements at the time, and the baseline behavior. Proposed guidance must follow from observed failures or inefficiencies, not imagined future risks. Evaluate the change against the motivating cases and comparable real assignments within the authorized scope, distinguish measured outcomes from hypotheses, retain negative results, and leave original acceptance and evidence on #76 and the linked owners. A synthetic test that the new rule exists is not effectiveness evidence.

## User Scenarios & Testing

### User Story 1 - An ordinary request triggers responsibility ownership before implementation (Priority: P1)

An agent receives a request such as "store chat history", "add retry to the queue", "parse these shell files" or a repair to locally invented durability, cache or protocol machinery. Without the user naming a library, the existing `known-solution-first` dispatch and the product-design/plan/execute instructions require identifying the established responsibility and surveying the existing owner before designing an implementation.

**Independent Test**: Read the updated skill description/opening and applicable workflow gates with only the ordinary request and repository context; the required next action is the existing known-solution-first procedure, not a new skill or classification framework.

**Acceptance Scenarios**:

1. **Given** a request that describes an ordinary responsibility (durable records/transactions, language parsing, OAuth/protocol transport, artifact caching, image distribution or comparable established work), **When** an agent enters design, planning or bug repair, **Then** the existing instructions invoke `known-solution-first` at responsibility recognition, including when the failing code is local or the user did not mention a library.
2. **Given** the user asks for "standard", "idiomatic", "prior art", "parity" or an external error, **When** routing runs, **Then** the existing skill triggers and content remain intact and can reach the same owner-selection procedure.
3. **Given** a proposed ownership change, **When** the agent records its decision, **Then** it cites the installed or pinned public API/implementation, checks the capabilities the alleged incompatibility depends on in the dependency manifest and same repository's use, and requires a concrete required behavior unsupported by the candidate; dislike of adding a package, old file layout or rejecting one option without surveying the solution class does not justify bespoke code.

### User Story 2 - Planning and implementation remove the superseded engine through real callers (Priority: P1)

A design accepted for a mature owner becomes dependency configuration plus the smallest required domain adapter, a complete data transition where needed, and deletion of the old engine. The plan and execution gates require every affected live path to change, not a wrapper, side-by-side dependency or relocation into a shared internal framework.

**Independent Test**: The updated product-design, plan and execute gate text and the plan/implement skills state the required acts and deletion criteria without creating a new stage or artifact.

**Acceptance Scenarios**:

1. **Given** a mature owner fits the requirements, **When** product design and planning finish, **Then** the plan names dependency configuration, the smallest domain adapter, any complete data transition and deletion of the superseded engine from every affected live path.
2. **Given** repeated durability, quoting, transaction, cache-consistency, protocol or archive-compatibility repairs on the same local mechanism, **When** repair/design returns, **Then** the instructions require a fresh capability check before extending the mechanism and correction of any governing specification that preserved the mistake.
3. **Given** an implementation that adds a dependency but leaves the old engine, wraps it or relocates it, **When** the resulting product is judged, **Then** the finding remains unresolved.
4. **Given** the replacement is complete, **When** acceptance is judged, **Then** actual public workflow and source semantics preserve meaningful mathematical assertions, exact data, identities, provider behavior and portability; tests that merely freeze an accidental implementation detail are removed while actual guarantees remain.

### User Story 3 - The work is demonstrated on real linked remediation (Priority: P1)

The workflow change is evaluated on actual linked remediation rather than a policy-existence test: it recognizes an ordinary request without a library hint, rejects a disproved incompatibility rationale, and carries the selected owner through working integration and removal of the old engine.

**Acceptance Scenarios**:

1. **Given** the updated instructions, **When** a real linked remediation run reaches selection and integration, **Then** the recorded evidence shows the ordinary request reached the owner survey, a concrete incompatibility claim was checked against the maintained implementation, and the old engine was deleted after working integration.
2. **Given** the evaluation, **When** a historical case or comparable assignment is compared, **Then** baseline and post-change outcomes/effort are stated with measured observations separated from hypotheses; ineffective guidance is corrected or retained as a negative result rather than claimed successful.
3. **Given** a linked product issue, **When** the workflow correction is delivered, **Then** the product issue keeps its own full completion requirements and is not marked closed by the workflow change.

## Requirements

- **FR-001**: Update the actual existing `known-solution-first` dispatch description and opening so ordinary implementation requests and repairs to locally invented machinery invoke its survey when they concern an established responsibility; the user does not need to name a library or standard. Include the responsibilities named by #76 (durable records/transactions, language syntax/parsing, OAuth/authentication protocol, provider transport, artifact caching, image distribution and analogous established responsibilities) without adding a new classification framework.
- **FR-002**: Update the actual product-design, plan and execute instructions in `spec-kit/workflows/owner-sdd.yml` and the corresponding existing plan/implement skills to invoke that procedure at responsibility recognition, including when failing code is local. Require use of the installed or pinned version's public API and implementation where needed, checking the dependency manifest and the same repository's successful use. A claimed gap must name concrete required behavior unsupported by the candidate; a failed symbol-name search, dislike of a package, layout difference or rejecting one option without surveying the solution class is insufficient.
- **FR-003**: Once a mature owner fits, require the plan and implementation to be dependency configuration plus the smallest required domain adapter, a complete data transition where needed, and deletion of the superseded engine from every affected live path. A new dependency beside the old implementation, a wrapper or relocation into a shared internal framework does not resolve the finding.
- **FR-004**: Require a fresh capability check before extending a mechanism after accumulated durability, quoting, transaction, cache-consistency, protocol or archive-compatibility repairs; where a governing specification preserved that mistake, correct it while preserving authorized user requirements.
- **FR-005**: Require judging the resulting product including deletion through actual public workflow and source semantics: preserve meaningful mathematical assertions, exact data, identities, provider behavior and portability; remove tests that freeze an accidental replaced implementation detail while retaining real guarantees. A dependency name, smaller diff, green subset, research note or declaration that the old design is bad is not completion.
- **FR-006**: Preserve Frontier Simplify's legitimate process-focused scope; do not add tracking files, line-count quotas, permanent per-branch microtests, approvals, another workflow stage or another reviewer. Run the historical evidence and effectiveness requirement of #109 against relevant original transcripts and real outcomes, recording baseline and evaluation evidence on #76 and linked owners.
- **FR-007**: Preserve `AGENTS.global.md`'s existing dependency and standards/parity routing, the skill's existing parity/standard/error procedure, and the concrete ownership of issues #74, #75, #77, #66, #60, #62 and #78. Do not attribute a historical miss to `automated-reviews/ai#8` without a reviewer trace and leave that owner separate.

## Success Criteria

- **SC-001**: An ordinary request without a "use a library" hint reaches the existing `known-solution-first` procedure from the actual dispatch and workflow instructions; no new skill/classifier/gate is added.
- **SC-002**: The instructions require a real capability check and an actual owner change, including planning through real callers and deleting the old engine from every affected path.
- **SC-003**: Accumulated repairs trigger reconsideration and governing-spec correction; completion is judged by public behavior, preserved semantics and deletion rather than declarations or green subsets.
- **SC-004**: A real linked remediation demonstrates the required journey with baseline/evaluation evidence on #76; linked product issues remain open for their own acceptance.

## Assumptions

- Existing skill/workflow/test owners remain the places for edits; no parallel policy document or new checker is created.
- Concrete remediation cases #74, #75, #77, #66, #60 and #62 retain their own feature artifacts and acceptance; this feature may reference them for demonstration without taking over their implementation.
- `automated-reviews/ai#8` remains the owner of its separate reviewer-instruction correction.
