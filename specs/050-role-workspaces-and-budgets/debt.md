# Debt of feature 050

| Source | Finding | Owner |
| --- | --- | --- |
| Analysis 1 (run 5903f907) D3: runbook Execution order check, "first use of any unavailable capability" | The T005 acceptance runs `check_role_diff.py -C ~/ws/integration/cas-dsl --range HEAD~3..HEAD`: no unit creates that workspace, and the expected output depends on the live history of cas-dsl. | T005 record: materialize the integration area into a temporary root and check a fixed range. |
| Analysis 2 (run 5903f907) P5 | The cas-dsl roadmap file `plan/milestones.tsv` has no row for any v1.x milestone (cas-dsl 9cbcb15): v1.1p, v1.1a and v1.1b have none, though the header of tasks.md says it has one row for each milestone. | cas-dsl roadmap. |
