---
name: test-driven-development
description: "Use when implementing a feature or bug fix: red test first, then the smallest passing change."
license: MIT
metadata:
  version: 1.1.0
  hermes:
    tags:
    - testing
    - tdd
    - development
    - quality
    - red-green-refactor
    related_skills:
    - - - systematic-debugging/SKILL|systematic-debugging
    - plan
---
# Test-Driven Development (TDD)

> [!IMPORTANT]
> Apply the [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]]
> to production code and tests. [[test-guidelines/SKILL|Test guidelines]]
> govern what counts as proof.

## Overview

Write the test first.
Watch it fail. Write minimal code to pass.

**Core principle:** If you didn’t watch the test fail, you don’t know if it tests the
right thing.

**Violating the letter of the rules is violating the spirit of the rules.**

## When to Use

**Always:**

- New features

- Bug fixes

- Refactoring

- Behavior changes

**Exceptions (ask the user first):**

- Throwaway prototypes

- Generated code

- Configuration files

Thinking “skip TDD just this once”?
Stop. That’s rationalization.

## The Iron Law

```
NO PRODUCTION CODE WITHOUT A FAILING TEST FIRST
```

Write code before the test?
Delete it. Start over.

**No exceptions:**

- Don’t keep it as “reference”

- Don’t “adapt” it while writing tests

- Don’t look at it

- Delete means delete

Implement fresh from tests.
Period.

## Red-Green-Refactor Cycle

Use the focused execution contract in `AGENTS.global.md` and
[[test-guidelines/SKILL|test-guidelines]]. Select one exact case or one small relevant
file with `just test-file FILE [CASE]`; inspect the recipe and preload before running.
Dependency installation, builds, and live-service preparation are explicit prerequisites,
not per-test side effects. `docs/feedback-loops.md` of the `ai` repository explains how to
select a check by its total cost. Record a measured
reason and bound for a required slower scenario in the existing plan.

Run once red, then once after the fix. Read the complete saved failure before another
attempt; change the code, input, or diagnostic based on that evidence. Do not broaden
selection, repeat a flake hunt, or fan out suites to compensate for a failed focused run.
Run broader required acceptance once at the milestone or in CI, with its own explicit
scope and budget. Hooks are not behavioral proof and are not extra manual test steps.

### RED — Write Failing Test

Write one minimal test showing what should happen.

**Good test:**
```python
def test_retries_failed_operations_3_times():
    attempts = 0
    def operation():
        nonlocal attempts
        attempts += 1
        if attempts < 3:
            raise Exception('fail')
        return 'success'

    result = retry_operation(operation)

    assert result == 'success'
    assert attempts == 3
```
Clear name, tests real behavior, one thing.

**Bad test:**
```python
def test_retry_works():
    mock = MagicMock()
    mock.side_effect = [Exception(), Exception(), 'success']
    result = retry_operation(mock)
    assert result == 'success'  # What about retry count? Timing?
```
Vague name, tests mock not real code.

**Requirements:**

- One behavior per test

- Clear descriptive name ("and" in name?
  Split it)

- Real code, not mocks. No exceptions.
  See [[test-guidelines/SKILL|test-guidelines]] for the no-mock policy.

- Name describes behavior, not implementation

### Verify RED — Watch It Fail

**MANDATORY. Never skip.**

```bash
just test-file tests/test_feature.py test_specific_behavior
```

Confirm:

- Test fails (not errors from typos)

- Failure message is expected

- Fails because the feature is missing

**Test passes immediately?** You’re testing existing behavior.
Fix the test.

**Test errors?** Fix the error, re-run until it fails correctly.

### GREEN — Minimal Code

Write the simplest code to pass the test.
Nothing more.

**Good:**
```python
def add(a, b):
    return a + b  # Nothing extra
```

**Bad:**
```python
def add(a, b):
    result = a + b
    logging.info(f"Adding {a} + {b} = {result}")  # Extra!
    return result
```

Don’t add features, refactor other code, or “improve” beyond the test.

**Cheating is OK in GREEN:**

- Hardcode return values

- Copy-paste

- Duplicate code

- Skip edge cases

We’ll fix it in REFACTOR.

### Verify GREEN — Watch It Pass

**MANDATORY.**

```bash
just test-file tests/test_feature.py test_specific_behavior
```

Confirm:

- Test passes

- The selected regression actually ran; a zero-test success is not a pass

- Output pristine (no errors, warnings)

**Test fails?** Fix the code, not the test.

**Another failure appears?** Preserve its complete evidence and establish the cause.
Repair regressions and required acceptance failures before delivery. Keep the focused
repair loop on the failing behavior; do not launch an unrelated sweep. A pre-existing
failure outside the authorized contract belongs to its owner and does not replace this task.

### REFACTOR — Clean Up

After green only:

- Remove duplication

- Improve names

- Extract helpers

- Simplify expressions

Keep tests green throughout.
Don’t add behavior.

**If tests fail during refactor:** Undo immediately.
Take smaller steps.

### Repeat

Next failing test for next behavior.
One cycle at a time.

## Why Order Matters

**“I’ll write tests after to verify it works”**

Tests written after code pass immediately.
Passing immediately proves nothing:

- Might test the wrong thing

- Might test implementation, not behavior

- Might miss edge cases you forgot

- You never saw it catch the bug

Test-first forces you to see the test fail, proving it actually tests something.

**“I already manually tested all the edge cases”**

Manual testing is ad-hoc.
You think you tested everything but:

- No record of what you tested

- Can’t re-run when code changes

- Easy to forget cases under pressure

- “It worked when I tried it” ≠ comprehensive

Automated tests are systematic.
They run the same way every time.

**“Deleting X hours of work is wasteful”**

Sunk cost fallacy. The time is already gone.
Your choice now:

- Delete and rewrite with TDD (high confidence)

- Keep it and add tests after (low confidence, likely bugs)

The “waste” is keeping code you can’t trust.

**“TDD is dogmatic, being pragmatic means adapting”**

TDD IS pragmatic:

- Finds bugs before commit (faster than debugging after)

- Prevents regressions (tests catch breaks immediately)

- Documents behavior (tests show how to use code)

- Enables refactoring (change freely, tests catch breaks)

“Pragmatic” shortcuts = debugging in production = slower.

**“Tests after achieve the same goals — it’s spirit not ritual”**

No. Tests-after answer “What does this do?”
Tests-first answer “What should this do?”

Tests-after are biased by your implementation.
You test what you built, not what’s required.
Tests-first force edge case discovery before implementing.

## Common Rationalizations

| Excuse | Reality |
| --- | --- |
| “Too simple to test” | Simple code breaks. Test takes 30 seconds. |
| “I’ll test after” | Tests passing immediately prove nothing. |
| “Tests after achieve same goals” | Tests-after = “what does this do?” Tests-first = “what should this do?” |
| “Already manually tested” | Ad-hoc ≠ systematic. No record, can’t re-run. |
| “Deleting X hours is wasteful” | Sunk cost fallacy. Keeping unverified code is technical debt. |
| “Keep as reference, write tests first” | You’ll adapt it. That’s testing after. Delete means delete. |
| “Need to explore first” | Fine. Throw away exploration, start with TDD. |
| “Test hard = design unclear” | Listen to the test. Hard to test = hard to use. |
| “TDD will slow me down” | TDD faster than debugging. Pragmatic = test-first. |
| “Manual test faster” | Manual doesn’t prove edge cases. You’ll re-test every change. |
| “Existing code has no tests” | You’re improving it. Add tests for the code you touch. |

## Red Flags — STOP and Start Over

If you catch yourself doing any of these, delete the code and restart with TDD:

- Code before test

- Test after implementation

- Test passes immediately on first run

- Can’t explain why test failed

- Tests added “later”

- Rationalizing “just this once”

- “I already manually tested it”

- “Tests after achieve the same purpose”

- “Keep as reference” or “adapt existing code”

- “Already spent X hours, deleting is wasteful”

- “TDD is dogmatic, I’m being pragmatic”

- “This is different because …”

- Violating any of the non-negotiable [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] (e.g. including mocks/fakes in proof paths, using runtime defaults, writing fallback paths, using boolean mode flags in owned APIs).

**All of these mean: Delete code.
Start over with TDD.**

## Verification Checklist

For a user journey, identify the real entry point, starting state,
action, visible result and the most plausible misleading success. Where
the result must survive a boundary, inspect it on the receiving side.
For example, a newly created record can appear immediately under a local
identifier. If the story promises a saved record, read it through the
normal retrieval path and check identity and content there.

When the route changes, replay the documented steps on the current build.
If the harness misses an action that works manually, repair the harness
and replay it. If the user's action fails too, keep the failing example
and investigate the product. An unavailable environment leaves the claim
unverified. Never lower the expectation to match the current failure.

Before marking work complete:

- [ ] Every changed required behavior has a meaningful test at its public boundary

- [ ] Watched each test fail before implementing

- [ ] Each test failed for expected reason (feature missing, not typo)

- [ ] Wrote minimal code to pass each test

- [ ] Focused regressions pass and the required milestone/CI acceptance is verified

- [ ] Output pristine (no errors, warnings)

- [ ] Tests use real code, no mocks. See [[test-guidelines/SKILL|test-guidelines]].

- [ ] Edge cases and errors covered

Can't check all boxes?
You skipped TDD. Start over.

## When Stuck

| Problem | Solution |
| --- | --- |
| Don't know how to test | Write the wished-for API. Write the assertion first. Ask the user. |
| Test too complicated | Design too complicated. Simplify the interface. |
| Must mock everything | Code too coupled. The missing artifact is a boundary fixture or debug surface, not a mock. See [[test-guidelines/SKILL|test-guidelines]] no-mock policy. |
| Test setup huge | Extract helpers. Still complex? Simplify the design. |

## Hermes Agent Integration

### Running Tests

Use the `terminal` tool to run tests at each step:

```python
terminal("just test-file tests/test_feature.py test_name")

# After the implementation change, rerun the same selector once.
terminal("just test-file tests/test_feature.py test_name")
```

### With delegate_task

When dispatching subagents for implementation, enforce TDD in the goal:

```python
delegate_task(
    goal="Implement [feature] using strict TDD",
    context="""
    Follow test-driven-development skill:
    1. Write failing test FIRST
    2. Run test to verify it fails
    3. Write minimal code to pass
    4. Run test to verify it passes
    5. Refactor if needed
    6. Commit

    Testing epistemology: test-guidelines (no mocks, substantive assertions).
    Tooling: tool-provisioning (uv, PEP 723).
    Final verification: coordinator owns the required milestone/CI acceptance once.
    Debugging: reality-grounded-debugging.
    External-tool uncertainty: known-solution-first.

    Project test command: just test-file [exact file] [exact case]
    Budget: one red run, one post-fix run, with the bound of the focused recipe.
    Failure: preserve/read the complete log before changing a hypothesis or rerunning.
    Log destination: [existing ignored test-log path]
    Build/install owner: [coordinator or named worker]; prepare only invalidated inputs.
    Do not run suites, batches, repeated trials, installs, builds, or publication gates.
    Project structure: [describe relevant files]
    """,
    toolsets=['terminal', 'file']
)
```

### With [[systematic-debugging/SKILL|systematic-debugging]]

Bug found? Write failing test reproducing it.
Follow TDD cycle. The test proves the fix and prevents regression.

Never fix bugs without a test.

## Testing Anti-Patterns

- **Testing mock behavior instead of real behavior** — mocks never verify interactions.
  Use real objects, live boundaries, captured real responses, or explicit owned adapters.

- **Testing implementation details** — test behavior/results, not internal method calls

- **Happy path only** — always test edge cases, errors, and boundaries

- **Brittle tests** — tests should verify behavior, not structure; refactoring shouldn’t
  break them

* * *

## Cross-References

- **[[llm-failure-modes/SKILL|llm-failure-modes]]/testing-failures** → Load alongside during test writing or test
  review. Catalogs failure patterns agents produce in test code: content-free
  verification, tautological testing, mock-first evasion, tolerance substitution,
  instrumental deception, and the 7-tactic test-cheat escalation ladder.

- **[[llm-failure-modes/SKILL|llm-failure-modes]]/field-observations** → Load alongside during review of test suites
  or CI configuration.
  Catalogs field-observed testing failures: checker removal, test expectation
  modification, and plausible fixture injection.

- **[[policy-index/SKILL|policy-index]] → Bridge-Burning Policies** — The test-driven development workflow must strictly adhere to the [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] defined in `policy-index/SKILL.md`. These are hard rules prohibiting mocks, runtime defaults, fallbacks, and helper-level boundary proof substitution. For a detailed list of testing red flags to avoid, see [[policy-index/references/red-flags|Bridge-Burning Red Flags Catalog]]. For the catalog of assertion constraints, see the central [[policy-index/references/test-proof-rules|Banned Test Shapes Catalog]].

## Final Rule

```
Production code → test exists and failed first
Otherwise → not TDD
```

No exceptions without the user’s explicit permission.
