# Design basis: shared feedback timing history

## Existing authority and observed conflict

At ai revision `4b9bf5d0af3ca6d77222e02da764310af11bd40a`,
`spec-kit/workflows/README.md` *Constitution defaults → Timing history* requires
recording every test, build step and computation exercised by the feedback loop,
including setup, fixtures, construction and nested work. Records must be durable,
ship with the repository and carry run, revision, environment and input context.
Feature000 FR-005/FR-006 records that the current implementation is incomplete.
The observed cross-owner conflict is [ai#84][issue].

At ai-review-ci revision `c93e0e6714d40037ee617af5a91a52df4f510927`, README
*Pytest timing history* says to keep history out of Git, use ignored local
directories and request 90-day CI artifact retention. Its coverage is Python,
bun-python and Sage pytest paths. Feature000 FR-004/FR-005 records missing
revision context and the storage conflict. Neither baseline states that the
full shared requirement is met. These are source findings; this planning change
does not claim recorder tests or a corrected implementation have run.

## Existing owners and selected design

The implementation already exists at the shared QC owner:
`tool-artifacts/pytest_plugins/qc_test_history.py` records session/start/test/
finish JSONL; `tool-artifacts/scripts/pytest_history.py` compares those runs and
preserves unfinished/interrupted outcomes. `scripts/hook-timing.py` and
`scripts/test-focus.py` keep hook/focused records. `justfiles/*.just`,
`scripts/ci-triage.py`, `_qc.yml` and `_acceptance.yml` own actual execution and
CI delivery. Extend those sources and native runner reports/events, rather than
creating a new recorder in each consuming repository.

The selected durable destination is tracked `records/timing/` in the caller
repository. Reuse run-owned JSONL files and existing pending stores; ordinary
authorized workflow publication carries finalized records at a declared evidence
cut. Existing CI artifacts can transfer records into that publication, but their
expiry cannot define the retained history. The recorder does not commit or push.
Publication does not rerun measurements; its later hook observations remain
durable pending history for the next publication. This finite cut avoids a
recursive publication obligation while retaining every observed run.

Each actual operation has its measured result and run/child identity, exact
source and dirty input identity, environment/tool versions and input context.
Native reports and event boundaries cover constituent work, not just the outer
recipe. Missing data is diagnosed, never manufactured from a parent duration.
Existing incomplete historical records retain their original evidence and are
not retroactively promoted to complete measurements.

Weakening the default to pytest-only or expiring artifacts would fail the
existing authority. Adding a database, archive service or replacement test runner
would duplicate existing mechanisms. Neither is part of this plan. No new
latency threshold, consumer silencing switch or install in focused/hook tiers
is introduced.

## Native reporting precedents

The official [pytest hook API](https://docs.pytest.org/en/stable/reference/reference.html) exposes the setup, call and teardown reports; its fixture hooks expose fixture boundaries. The existing QC plugin uses that runner-owned reporting surface. [Bun's reporters](https://bun.sh/docs/test/reporters) expose native JUnit results and test start/end events, with documented limits; the shared profile must retain actual reported context and add required observations at the existing execution boundary. Neither source justifies inventing unobserved child durations. [GitHub's artifact retention policy](https://docs.github.com/en/organizations/managing-organization-settings/configuring-the-retention-period-for-github-actions-artifacts-and-logs-in-your-organization) confirms that hosted artifacts expire. They can transfer records, while the owner's explicit repository-carried history requirement determines durable publication. These primary interfaces were inspected on 2026-12-12; the future implementer must bind each caller's actual pinned version.

## Priority and complete owner result

Independent feedback engineering is front-loaded with the first real slice under
[cas-dsl #16](https://github.com/dzackgarza/cas-dsl/issues/16). This timing work
may proceed alongside core development; it neither waits for T172 nor makes full
shared timing history an additional prerequisite of the core's existing checks. The exact cross-owner prerequisites are represented
in [timing-dependencies.dot](timing-dependencies.dot). Future implementers are
separately allocated at ai, ai-review-ci, lean-cas-dsl-leaves and
lean-cas-dsl-leaf-contracts. The complete QC implementation is consumed by ai's
own feedback paths, leaves000 T003 for the leaf's original FR-007, and contract
[feature001 T035][contract-tasks] after its existing T003 harness. The contract
keeps raw local captures separate from normalized repository-carried history;
it reuses the shared recorder. Cas T056 consumes both integrations. A link to the issue or an accepted planning document does
not complete any implementation task.

[issue]: https://github.com/dzackgarza/ai/issues/84

[contract-tasks]: https://github.com/dzackgarza/lean-cas-dsl-leaf-contracts/blob/main/specs/001-released-contract-v2/tasks.md
