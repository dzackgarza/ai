# Implementation-Adjacent Tier

> Load this after routing to the implementation-adjacent tier in `../SKILL.md`. The
> universal skeleton and policies there still apply; this file supplies the implementation
> body and quality bar.

An implementation-adjacent plan is a scoring rubric for one coherent piece of work:
endpoint, constraints, acceptance, proof. It is loose on mechanism and tight on outcome.


## Which decisions can change the first slice?

Use the existing plan sections. Skip questions that do not apply.

- **Unclear outcome.** Take the raw input and ask what a successful user
  can do next. If two interpretations lead to different work, look for a
  real example that distinguishes them. Ask only about a choice the
  evidence leaves to the owner.
- **Unclear ownership.** Trace a read, a change and the next read. Mark
  where each value becomes authoritative. Compare plausible boundaries
  by walking the same change through them. Prefer the one with fewer
  independent writers and fewer decisions left to every caller.
- **Concurrent writes.** Are these independent facts? Keep them separate
  and combine them when reading. If writers compete over one value,
  identify the indivisible operation and the result of a stale write.
  For example, separate notes can coexist. Saving two versions of the
  same note needs the store's actual conflict rules.
- **Interrupted work.** If a step can finish before its caller learns the
  result, locate the durable evidence of completion. Check that evidence
  before retrying. When the destination cannot tell you, record the
  uncertainty and resolve it before repeating an irreversible effect.
- **Change of contract.** Identify consumers, including saved data,
  generated clients and other entry points. Order the work so each
  consumer can use its provider. Give temporary bridges a removal
  condition tied to actual callers and supported versions.
- **Parallel work.** Draw dependencies from the artifacts consumed. A
  shared deadline creates no ordering. Where parallel execution is
  authorized, give each writer a distinct output and identify who
  exercises the combined result. A comparison uses the same brief and
  acceptance evidence for each candidate.

At a handoff, record the last demonstrated result, its evidence, pending
effects and next check in the current plan. On resumption, compare those
claims with the running version and current inputs before repeating work.

## Required pre-implementation model pass

Every implementation-adjacent plan must be preceded by a pre-implementation modeling
plan. Use:

- `type-system-prepass-template.md` as the required template.
- `~/transcripts/Modeling-with-Type-Systems.md` as the canonical playbook source.
- required typed stubs and at least one explicit compile-time checking step for those stubs and typed boundaries before task execution.

This required pass defines the slice’s domain language before task ordering and captures:

- bounded context and terminology map;
- invariants and illegal-state checks;
- typed domain core (bounded primitives, product/sum types, explicit transitions, typed errors);
- pure versus effectful boundary separation with ports/interactions;
- boundary parsing policy (untrusted input enters adapters, domain consumes typed values);
- shared algorithm-policy contracts (ordering, retries, idempotency, rounding, conflict
  resolution, pagination, clocks, identifiers, etc.);
- escape-hatch policy and debt ledger (`any`/`unknown`/casts/type assertions).

No implementation-adjacent plan is complete until this model pass exists and is linked as a
prerequisite.

## First question: does this leaf need to exist?

Often it does not. When the parent plan already constrains the endpoint, a strong
implementer's own internal planning covers the rest, and writing a leaf artifact only steps
on their toes while tracking nothing more auditable than the resulting commits. Write a leaf
plan only when it coordinates multiple actors, preserves restartable state across a long or
risky task, or records a decision the commits alone would not explain. Otherwise hand the
implementer the parent rubric and let them work.

## Calibration: rubric, not leash

When you do write it, keep it a rubric: tight enough to (1) tell the implementer roughly
what the right endpoint is and (2) rank several independent implementations of it, and loose
enough that many implementations pass. Do not prescribe the exact diff or the lines to
touch — that is the implementer's job and is no more auditable than the commits.

## Body sections (replace the universal work-decomposition slot)

```markdown
## Task Plan
### <Task name>
- Obligation served:
- Files:
- Preconditions:
- Change:
- Acceptance criteria:
- Proof / verification:
- Commit boundary:
- Budget (hours):

## System-Level Validation
- Real boundary checks:
- Regression checks:
- Review or artifact checks:
```

## Task quality

Every nontrivial task must answer:

- **Where:** exact file, module, command, route, artifact, or external surface.
- **What:** the concrete state change, not a vague action verb.
- **Why:** the obligation or milestone it serves.
- **Before:** dependencies and inputs that must already exist.
- **Done:** observable acceptance criteria.
- **Proof:** command, test, artifact, diff, or inspection that would fail if the work were
  wrong.
- **Commit:** the smallest coherent checkpoint boundary.

Even at this tier, **What** is the state change and **Where** is the surface; the exactness
that matters most lives in **Done** and **Proof**, which must be sharp enough to fail a
plausible broken implementation. Naming files and a change is fine; dictating the literal
diff is not.

For code tasks, include the TDD or reproducer sequence when applicable: write or identify
the failing proof, confirm it fails for the intended reason, implement narrowly, rerun the
same proof, then run the relevant system gate.

Tasks should be assignment-sized: small enough for a focused implementation pass, but not
so small that they track typing, file touching, classification, or environment trivia. A
task is one commit and fits in a few hours, counted as continuous work. State its budget. A task that
passes its budget is decomposed or planned again, not extended.
