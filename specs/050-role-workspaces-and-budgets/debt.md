# Debt of feature 050

| Source | Finding | Owner |
| --- | --- | --- |
| Analysis 1 (run 5903f907) D3: runbook Execution order check, "first use of any unavailable capability" | The T005 acceptance runs `check_role_diff.py -C ~/ws/integration/cas-dsl --range HEAD~3..HEAD`: no unit creates that workspace, and the expected output depends on the live history of cas-dsl. | T005 record: materialize the integration area into a temporary root and check a fixed range. |
| Planning of v1.1a and v1.1b | `test-native-unit-acceptance` names a fixed acceptance for feature 050 T008 only; the units T003, T009, T007, T004, T005 and T006 fail their native commit with "No fixed acceptance for feature 050 unit" until their recipes are scaffolded. | Planning of feature 050, before the first run of T003. |
| Milestone v1.1p added by run 5903f907 | The cas-dsl roadmap file `plan/milestones.tsv` has one row per milestone and has no row for `v1.1p`. | cas-dsl roadmap. |
