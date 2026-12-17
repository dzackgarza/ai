# Tasks for [Research image and actual consumer revision evidence](https://github.com/dzackgarza/sage/issues/23)

This file is an itree v1 task document. The `prerequisites` of each record are the tasks of this repository that precede it.

<!-- itree-task-document:v1:start -->
### Unit 1: T001

Paths: justfile

- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = []
    evidence = {"pending":"Workflow-owned result of this task's focused check."}
    goals = []
    description = "Verify actual published package reuse against the original duplicate-checkout failure."
    acceptance = "Complete actual package reuse evidence."

### Unit 2: T002

Paths: justfile

- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T003"]
    requirements = []
    evidence = {"pending":"Workflow-owned result of this task's focused check."}
    goals = []
    description = "Establish the full develop publication and consumer jobs against the original criteria."
    acceptance = "Successful publication and consumer jobs at exact revisions."

### Unit 3: T003

Paths: justfile

- [ ] T003 id = "T003"
    order = 2
    prerequisites = []
    requirements = []
    evidence = {"pending":"Workflow-owned result of this task's focused check."}
    goals = []
    description = "Verify the consumer revision attribution of consumer-contracts and consumer-records."
    acceptance = "Exact revision evidence and successful timed stages."
<!-- itree-task-document:v1:end -->
