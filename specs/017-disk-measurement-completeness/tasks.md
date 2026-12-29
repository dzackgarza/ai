<!-- GENERATED FROM plan.json — DO NOT EDIT -->

# Tasks for complete worker disk measurement (dzackgarza/ai#60)

- **Feature:** `017-disk-measurement-completeness`
- **Workflow:** `owner-sdd`

## Milestone v1.0: Tasks for complete worker disk measurement
- **Deliverable:** Tasks for complete worker disk measurement
- **Inspect:** `see plan.md`
- **Acceptance:** `just test`
- **Budget:** 2h

### U01 (T001) — 1h [standard]
Paths: scripts/tests/test_disk_repair.py, scripts/tests/test_openmath_disk_due.py
- [ ] T001 Add the readable-root/mode-000-descendant fixture containing a known .elan payload to test_disk_repair.py, and a recent incomplete or legacy report case to test_openmath_disk_due.py. Assert that current measure returns success with empty copies and due no, and that current scheduling suppresses a pass. Use real GNU filesystem commands in a disposable directory and preserve existing complete cases.
  - Acceptance: On the parent revision, just test-disk-repair DiskRepairTest.test_inaccessible_descendant_fails_instead_of_publishing_complete_measurement and just test-openmath-disk-due OpenMathDiskDueTest.test_incomplete_recent_measurement_does_not_suppress_a_pass fail at their stated assertions because the incomplete scan is accepted and the recent invalid record suppresses the pass.

### U02 (T002) — 1h [standard]
Paths: spec-kit/workflows/disk.py, spec-kit/workflows/disk-repair.yml, scripts/openmath-disk-due, scripts/tests/test_disk_repair.py, scripts/tests/test_openmath_disk_due.py
- [ ] T002 Check every du and find return status and failed path in disk.py, fail before publishing on incomplete scans, add an explicit complete report marker, make disk-repair.yml stop on measurement failure before its no-work or attribution path, and make openmath-disk-due ignore legacy or incomplete recent records while preserving complete-report suppression and the capacity floor. Deploy the fixed measurement to a real worker and record a measurement reaching attribution with actual store rows, or explicit provider-side inventory with equivalent evidence, on #60 without relaxing the capacity gate. *(after: T001)*
  - Acceptance: The two T001 checks pass; just test-disk-repair DiskRepairTest.test_measure_lists_the_stores_of_every_home_publishes_the_report_and_floor_compares_the_free_space and DiskRepairTest.test_measure_names_each_copy_of_the_environment_in_a_project_home_and_not_the_shared_instance pass; the existing disk-repair walk cases pass; just test-openmath-disk-due OpenMathDiskDueTest.test_only_projects_with_an_idle_chat_an_index_no_pass_in_progress_and_an_old_measurement_are_due passes; a failed scan publishes no complete or no-work report and names the failed path; a real worker measurement with actual store rows or explicit provider-side equivalent evidence is recorded on #60.
