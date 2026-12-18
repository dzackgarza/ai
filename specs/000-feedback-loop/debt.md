# Debt

Recorded by the analysis of owner-sdd run 6c605cca (feature000 T001, ai#84). Each row is a MEDIUM or LOW finding that
holds no loop open.

| ID | Severity | Finding | Correction |
| --- | --- | --- | --- |
| D3 | LOW | FR-008, *Storage, retention, coverage and owners* and the runbook *Timing history* state the storage rule in three wordings (FR-008 "may transfer", the others "only transfer"). | Make *Storage* the one full statement; FR-008 and the runbook point to it. |
| D4 | LOW | Task names vary: AI T002 / ai000:T002; QC T009 / ai-review-ci feature000 T009; CAS160 / CAS T160 / cas001:T160; Contract001 / contract001; formal T001 / formal010 T001. | Use one form per task, e.g. `repo-feature:TNNN`. |
| D6 | LOW | Links are pinned inconsistently: `[leaves-tasks]` points at `main`, `[qc-tasks]` at `55445eb` while ai-review-ci main is `f26b379`. Task IDs and prerequisites agree at both. | Repin to one checked revision per repository. |
| D8 | LOW | `checklists/requirements.md` L5 and L24-28 still describe a design-source route with older design revisions. | Update or remove those lines. |
| D9 | MEDIUM | FR-001 to FR-004 and SC-001 to SC-003 have no tasks; outside the ai#84 slice. | Decompose them into tasks at ai#84 or a new owning issue. |
| A1-D1 | LOW | The runbook *Timing history* has the native checkpoint stage the finalized records of its cut, while *Native Git checkpoints* says the commit holds exactly the listed files and `tasks.md` (contribution audit 1 of run 6c605cca). | T004 replaces the *Native Git checkpoints* rule when it implements the publication. |
| A1-D5 | LOW | T001's completion clause was reworded during its own unit, from "all existing global/local source statements agree" to "all existing statements in this repository agree …, and T005–T008 route the remaining receiving work". If "global" meant other repositories, the new clause is narrower (contribution audit 1 of run 6c605cca). | The ai-review-ci README statement is replaced by QC T009, which T007 routes; record the reading at ai#84 when T007 lands. |
