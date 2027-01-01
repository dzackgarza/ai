import Author

namespace OpenMath.Definitions.Decompose

def workflow : Workflow := {
  id := "decompose",
  name := "Decomposition of a task that did not land",
  version := "1.4.0",
  description := "A fresh planner diagnoses why one unit of an implementing run did not land and replaces it with independently committable subtasks whose acceptances together yield the original acceptance; the unit is a task unit of a task list, or the whole work of a run on a route without a task list, whose subtasks form a new task list",
  promises := [
    {
      says := "The review gate took `accepted` after the last split, and the tasks were written after that review, unless the split found a flaw in the plan.",
      about := ["review-decomposition", "plan-decomposition"],
      claim := .every (.chose "review-decomposition" "accepted") [
        .since "review-decomposition" "plan-decomposition",
        .any (.chose "plan-decomposition" "planning_flaw") (.since "write-tasks" "review-decomposition")]
    }
  ],
  inputs := [
    .required "work_unit" "Identity of the decomposition, set by speckit-flow from the implementing run and its task IDs",
    .required "parent_run" "Run ID of the implementing owner-sdd run that waits at await-decomposition",
    .required "feature_directory" "Repository-relative feature directory whose plan.json holds the unit, or receives the new task list of a whole work unit",
    .optional "task_ids",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "plan_decomposition_result",
    .optional "review_decomposition_result",
    .optional "write_tasks_result",
    .optional "supersedes"
  ],
  steps := honestly [
    .loop "decomposition-loop" (condition! "{{ steps.review-decomposition.output.choice != 'accepted' }}") 3 [
      .gate "plan-decomposition" {
        verdict := "plan_decomposition_result",
        first := "decomposed",
        alternatives := ["planning_flaw"],
        conduct := {
          outcomes := [.relayed "decomposed" .report .worker, .setback "planning_flaw"],
          writes := ["decomposition.json"] },
        brief := .text ("A unit did not land in implementing run {{ inputs.parent_run }}: unit {{ inputs.task_ids }} of {{ inputs.feature_directory }}/plan.json or, when no task IDs are bound, the whole work of that run, which has no task list; then the decomposition creates {{ inputs.feature_directory }}/plan.json. The agent that attempted the unit does not plan its decomposition, and neither does the agent that coordinates this run. Use the running agent's native subagent mechanism to give the planning to a fresh agent that did not attempt the unit. Its whole prompt is the Decomposition planner prompt of ~/ai/spec-kit/workflows/README.md with the repository path, this run's id, the implementing run's id, the feature directory and the task IDs (the word unit when no task IDs are bound) filled in. State no diagnosis, no proposed split and no conclusion to it. On a pass after a review, put the answer that speckit-flow review printed into a file of this run's directory, unchanged, and list only its path under the prompt. Wait for its completed answer. The planner writes decomposition.json in this run's directory and returns one result, which you submit unchanged: decomposed when it holds subtasks and the argument that their acceptances yield the original acceptance, planning_flaw when it holds evidence that the original acceptance cannot stand as written. Record outcome, tasks (ordered replacement IDs), plans (an object mapping each proposed plan.json path to its complete proposed JSON value), original_acceptance and evidence. For planning_flaw use empty tasks and plans. The planner edits no task list, specification, plan or acceptance, and no code. If inputs.supersedes names an exhausted predecessor ({{ inputs.supersedes }}), list the path of its decomposition.json under the prompt as well. Use speckit-flow block only for an unmet external dependency.")
      },
      .gate "review-decomposition" {
        verdict := "review_decomposition_result",
        first := "accepted",
        alternatives := ["repair"],
        conduct := {
          judges := some { of := ["plan-decomposition"] },
          outcomes := [.judged "accepted" .approval Forms.contribution, .setback "repair"],
          uses := ["decomposition.json"],
          review := some {
            briefs := .clerk,
            examined := some "confirm-decomposition-review",
            bound := some "confirm-decomposition-review",
            attempts := .clerk,
            recorded := true } },
        brief := .text ("Unit {{ inputs.task_ids }} of {{ inputs.feature_directory }}/plan.json, or, when no task IDs are bound, the whole work of run {{ inputs.parent_run }}. Request the review with speckit-flow review RUN_ID (RUN_ID is this run's run_id). The program computes the subject from this run, the clerk files the request and signs it, and a reviewer that you do not brief reads decomposition.json, the implementer's report on the unit, the documents of the feature, the published authority and the repository. The review covers the planner's result whichever it is: for decomposed, the diagnosis, each subtask and the composition argument; for planning_flaw, whether the evidence shows that the acceptance cannot stand. The command waits and prints the filed answer; run it again when your shell stops first. Select accepted only when the reviewer's form contribution-review is filed as aligned: the program reads the register and refuses the word otherwise. Select repair for an adverse review or for any gap that you know of yourself; it needs no review and returns the run to planning. A third repair ends this run without a decomposition, and a successor takes the unit up. Use speckit-flow block when the command reports that the reviewer cannot run.")
      }
    ],
    .branch "decomposition-not-complete" (condition! "{{ steps.review-decomposition.output.choice != 'accepted' }}") [
      .halt "decomposition-not-complete-failure" "The decomposition did not pass independent review; the implementing run stays stopped" false true
    ] [],
    .shell "confirm-decomposition-review" {
      json := true,
      timeout := some 300,
      env := [("SPECKIT_GIT_RUN", "{{ context.run_id }}")],
      run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe reviewed review-decomposition"
    },
    .branch "apply-decomposition" (condition! "{{ steps.plan-decomposition.output.choice == 'decomposed' }}") [
      .gate "write-tasks" {
        verdict := "write_tasks_result",
        first := "written",
        conduct := {
          outcomes := [.shown "written" "git-commit-write-tasks"],
          uses := ["decomposition.json", "commit-message.json"] },
        brief := .text ("Stage precisely the plans object from decomposition.json. Write its reviewed subtasks into {{ inputs.feature_directory }}/plan.json in place of unit {{ inputs.task_ids }}, at the position of that unit and in the reviewed order. When no task IDs are bound, the run has no task list: create {{ inputs.feature_directory }}/plan.json holding only the reviewed subtasks in the reviewed order, with the acceptance of the whole work, word for word as decomposition.json states it, as the acceptance of the last subtask, in one milestone that states that work. Use the task format of speckit-tasks. Copy each subtask word for word from the reviewed text: its ID, its paths, its budget, its prerequisites, its acceptance check and the private just recipe that runs it. Each subtask is one commit unit. Keep the acceptance of the original unit word for word in the task list as the acceptance of the last subtask, in addition to that subtask's own check, so the original acceptance is still checked when the group completes. Use the speckit.plan.v1 schema. Retain incoming prerequisites, update order fields and redirect every reference to a replaced ID to the last subtask, including qualified references in other local task lists. Preserve every other task, its relative order, specification, plan and acceptance. Stage only affected task lists; confirm with git diff --cached --name-only that nothing else is staged, and leave the implementer's partial work unstaged in the working tree. Write the message field of commit-message.json in this run's directory: the unit, the diagnosed difficulty and the subtask IDs. Do not commit or push: the workflow does. Then select written.")
      },
      .branch "git-after-write-tasks" (condition! "{{ steps.write-tasks.output.choice == 'written' }}") [
        .shell "git-commit-write-tasks" {
          json := true,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-commit-write-tasks")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
        },
        .shell "git-push-write-tasks" {
          json := true,
          timeout := some 3600,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-push-write-tasks")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
        }
      ] []
    ] []
  ]
}

end OpenMath.Definitions.Decompose
