# Plan: Complete worker disk measurement and scheduling evidence

[spec.md](spec.md) states the requirements. The starting revision is `78603707c218ae3ac294f6a80c2ee97888ac94f0`.

## Owners and changes

- `spec-kit/workflows/disk.py`: replace stderr line counting and ignored return codes with checked `du`/`find` execution. Capture failed paths and status, fail before publishing, and write an explicit complete report only on success. Keep `floor()` and the complete-path store/copy schema.
- `spec-kit/workflows/disk-repair.yml`: make the measure step fail the run on a measurement error and keep the no-work branch reachable only from a complete report. Keep the existing attribution, correction and floor gates unchanged.
- `scripts/openmath-disk-due`: treat only recent complete reports, or explicit provider-supplied complete evidence accepted by the ownership boundary, as suppression evidence. Missing, legacy or incomplete records do not suppress a pass.
- `scripts/tests/test_disk_repair.py` and `scripts/tests/test_openmath_disk_due.py`: add the reproduced unreadable-descendant case, copy-scan failure, publish failure behavior, legacy/incomplete scheduling behavior and complete-path preservation.

## Design decisions

- The worker scan fails loudly on an inaccessible path. It does not synthesize a partial inventory. Equivalent provider-side evidence, if an environment owner records it on #60, is external acceptance evidence; no new service or adapter framework is added.
- The report schema gains an explicit completion marker rather than treating presence of fields as proof. Readers that require complete evidence reject old reports by that marker.
- Publication remains a single report write after all checks succeed; a failed run does not overwrite a previously valid report with a false success.

## Test boundary

Focused checks use the existing recipes:

- `just test-disk-repair DiskRepairTest.test_inaccessible_descendant_fails_instead_of_publishing_complete_measurement`
- `just test-disk-repair DiskRepairTest.test_measure_lists_the_stores_of_every_home_publishes_the_report_and_floor_compares_the_free_space`
- `just test-disk-repair DiskRepairTest.test_measure_names_each_copy_of_the_environment_in_a_project_home_and_not_the_shared_instance`
- `just test-openmath-disk-due OpenMathDiskDueTest.test_incomplete_recent_measurement_does_not_suppress_a_pass`
- `just test-openmath-disk-due OpenMathDiskDueTest.test_only_projects_with_an_idle_chat_an_index_no_pass_in_progress_and_an_old_measurement_are_due`

The T001 regression uses a disposable directory with real GNU `du`/`find`, a mode-000 descendant and a known `.elan` payload. It asserts the current code returns success with empty `copies` and `due: no`, then T002 makes the same test pass. The real-worker measurement remains an external acceptance item recorded on #60; this plan does not substitute a fixture for it.

## Order

T001 adds the failing regression and scheduling discriminator on the unfixed code. T002 implements the checked measurement, report completion state, workflow failure and scheduling consumption together because the report contract couples them.
