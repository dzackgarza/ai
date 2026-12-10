# Plan: the driver allocates the next task of an itree-named unit

[spec.md](spec.md) states the requirements.

## Owners

- `scripts/speckit-flow`: `publish_lanes` writes `bindings.json` (FR-001) and the refusal entries (FR-009) under the lock that writes `lanes.json`; `lock` records a refused `start` (FR-009) before it publishes; the new subcommand `allocate` (FR-002 to FR-006). It reads the repository through a bare blob-less mirror (`git clone --bare --filter=blob:none`; later `git fetch --prune origin '+refs/heads/*:refs/heads/*'`), finds the feature with `git grep -F` over `specs/*/spec.md` at HEAD, and reuses research-review.py: `task_states` for the checkboxes, `plan_check` (run with the mirror as working directory and HEAD as revision) for FR-005, and `authorize` (the runbook's command line) for the signature. FR-010 reads `plan.md` and lists the range with `git ls-tree` in the mirror. It runs `itree next OWNER/REPO --json` and `gh api --paginate repos/OWNER/REPO/issues/N/comments --jq '.[] | {html_url, created_at, body}'`. `allocate` runs from any directory: it reads no local Spec Kit state.
- `scripts/openmath-lanes`: fetch `bindings` with `lanes`, `reclaim` and `disk`.
- `spec-kit/workflows/openmath-orchestrator.yml`: select-lane and start-task (FR-007); version 5.4.0.
- `spec-kit/workflows/allocator/Allocator.tla` with the configurations `Allocator`, `NoRefusalRecord`, `UnitHold` and `NoStartedMark`, and the recipe `check-allocator-model`, copied from `just machine` of openmath-status (branch `preserved/openmath-journal-001`) with the pinned `tla2tools` 1.7.4 jar, one worker and a 512 MB heap (FR-011).
- `spec-kit/workflows/README.md`: FR-008.
- `scripts/tests/test_openmath_allocate.py`, its fixtures in `scripts/tests/fixtures/allocate/` and `scripts/tests/fixtures/allocate-writing/`, and the recipe `test-openmath-allocate case=""`.
- `scripts/tests/test_research_task_workflow.py` (no requirement; it makes the acceptance case of T002 runnable): its child processes get the host's uv cache and Python directories from `uv cache dir` and `uv python dir`. With the default `~/.cache/uv` of its temporary `HOME`, `uv run --script` of the driver did not finish in 60 s on this host, on the base revision 16a97ab3 too; the host's uv configuration sets another cache directory.

Measured on 2026-12-10: a blob-less mirror of sage takes 21 s and 133 MB once, research 5 s and 29 MB; the feature lookup with `git grep` takes under 1 s.

## Test boundary

The fixture repository is sage feature 023 at its accepted revision 78e33430 (spec.md with its Authority line, plan.md, tasks.md, AGENTS.md, constitution), with a second commit that checks T001. It is served to the mirror through Git's `url.<base>.insteadOf` in the test's global Git configuration, so the clone and the fetch are real. `itree` and `gh` are the GitHub boundary: the test puts on `PATH` two programs that print the answers captured on 2026-12-10 from `itree next dzackgarza/sage --json` and from the comments of sage#23, for exactly the argument list that `allocate` sends, and fail for any other. In the captured comments the accepted revision becomes the fixture's revision. The run records are the captured state of sage run 850a0fdf with the status, step, task and domain of each case; the real `speckit-flow lanes` publishes `lanes.json` and `bindings.json` from them. The signing key is generated in the test's `HOME`; the test verifies the printed allocation with `ssh-keygen -Y verify` against that key.

The per-artifact fixture is new-qual-site feature 200 at plan revision 239e54ed (spec.md, plan.md, and the head of tasks.md with BASE, T001, T002 and T003), with T001 checked. Its repository holds the 128 paths of `corpus/collections` that T002 and T003 select at BASE d6140f16 (captured with `git ls-tree`), so BASE is the fixture's own commit. The run records are the 34 completed `writing` runs of T002 of the worker checkout (captured run IDs and work units, state of run 87ef0e5e). The captured `itree next dzackgarza/new-qual-site --json` answer names #200.

The refusal cases start a `research-task` of sage feature 023 with the domain `qual-corpus` and no statement run through the real `speckit-flow start`, as cycles 46278c98, 04392f1c and f4bf2f10 did for new-qual-site 200; the driver refuses it, and the real `speckit-flow lanes` publishes the record. The completed T001 run records `qual-corpus`, so the start that the allocator computes has the refused start's binding. The exhausted writing case adds the captured shape of a `writing` run failed at `writing-not-complete-failure` for the first uncovered path.

Eight test methods cover the ten acceptance scenarios: US2-1 (the start line); US1-1 with US2-3 (a held feature and the refused start form); US2-2 with US1-3 (a second start, a second cycle allocation); US1-2 (two domains); US1-4 (a refused start is in the lane index); US1-5 (a refused start is not allocated again); US2-4 (the writing start of the first uncovered artifact); US2-5 (the supersede of an exhausted writing run).

## Order

Two units. T001 lands the regression of the reported defect: on the base revision a refused start leaves no lane entry, so the next cycle sends the same start again (cycles 46278c98, 04392f1c, f4bf2f10). T002 lands the bindings, the refusal record, the allocator, the model, the snapshot field, the graph, the runbook and the other tests together, because the graph's gate calls the command and the command reads the bindings.
