# Tasks for [complete worker disk measurement](https://github.com/dzackgarza/ai/issues/60)

<!-- itree-task-document:v1:start -->
### Unit 1: T001
Paths: scripts/tests/test_disk_repair.py, scripts/tests/test_openmath_disk_due.py
- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-006", "SC-001", "SC-002"]
    evidence = {"pending":"focused red regression and scheduling discriminator"}
    goals = []
    description = "Add the readable-root/mode-000-descendant fixture containing a known .elan payload to test_disk_repair.py, and a recent incomplete or legacy report case to test_openmath_disk_due.py. Assert that current measure returns success with empty copies and due no, and that current scheduling suppresses a pass. Use real GNU filesystem commands in a disposable directory and preserve existing complete cases."
    acceptance = "On the parent revision, just test-disk-repair DiskRepairTest.test_inaccessible_descendant_fails_instead_of_publishing_complete_measurement and just test-openmath-disk-due OpenMathDiskDueTest.test_incomplete_recent_measurement_does_not_suppress_a_pass fail at their stated assertions because the incomplete scan is accepted and the recent invalid record suppresses the pass."

### Unit 2: T002
Paths: spec-kit/workflows/disk.py, spec-kit/workflows/disk-repair.yml, scripts/openmath-disk-due, scripts/tests/test_disk_repair.py, scripts/tests/test_openmath_disk_due.py
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001"]
    requirements = ["FR-001", "FR-002", "FR-003", "FR-004", "FR-005", "FR-006", "FR-007", "SC-001", "SC-002", "SC-003", "SC-004"]
    evidence = {"pending":"focused measurement, workflow and scheduling checks plus real worker acceptance on #60"}
    goals = []
    description = "Check every du and find return status and failed path in disk.py, fail before publishing on incomplete scans, add an explicit complete report marker, make disk-repair.yml stop on measurement failure before its no-work or attribution path, and make openmath-disk-due ignore legacy or incomplete recent records while preserving complete-report suppression and the capacity floor. Deploy the fixed measurement to a real worker and record a measurement reaching attribution with actual store rows, or explicit provider-side inventory with equivalent evidence, on #60 without relaxing the capacity gate."
    acceptance = "The two T001 checks pass; just test-disk-repair DiskRepairTest.test_measure_lists_the_stores_of_every_home_publishes_the_report_and_floor_compares_the_free_space and DiskRepairTest.test_measure_names_each_copy_of_the_environment_in_a_project_home_and_not_the_shared_instance pass; the existing disk-repair walk cases pass; just test-openmath-disk-due OpenMathDiskDueTest.test_only_projects_with_an_idle_chat_an_index_no_pass_in_progress_and_an_old_measurement_are_due passes; a failed scan publishes no complete or no-work report and names the failed path; a real worker measurement with actual store rows or explicit provider-side equivalent evidence is recorded on #60."
<!-- itree-task-document:v1:end -->
