import Author

namespace OpenMath.Definitions.Review

def workflow : Workflow := {
  id := "review",
  name := "Independent review of one frozen request",
  version := "2.0.0",
  description := "The clerk files one frozen review request, an independent reviewer that the clerk's host starts judges it against the registered policies, and the clerk files the answer.",
  inputs := [
    .required "work_unit",
    .optional "supersedes",
    .required "request"
  ],
  steps := honestly [
    .shell "bind-review" {
      json := true,
      timeout := some 120,
      env := [
        ("REVIEW_REQUEST", "{{ inputs.request }}"),
        ("REVIEW_RUN_ID", "{{ context.run_id }}")
      ],
      run := "set -eu\n" ++
        "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review review-bind \"$REVIEW_REQUEST\""
    },
    .shell "obtain-review" {
      json := true,
      timeout := some 3600,
      env := [
        ("REVIEW_REQUEST", "{{ inputs.request }}"),
        ("REVIEW_RUN_ID", "{{ context.run_id }}")
      ],
      run := "set -eu\n" ++
        "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review obtain \"$REVIEW_REQUEST\""
    },
    .shell "issue-verdict" {
      json := true,
      timeout := some 120,
      env := [
        ("REVIEW_REQUEST", "{{ inputs.request }}"),
        ("REVIEW_RUN_ID", "{{ context.run_id }}")
      ],
      run := "set -eu\n" ++
        "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" review review-issue \"$REVIEW_REQUEST\" \"$REVIEW_RUN_ID\""
    }
  ]
}

end OpenMath.Definitions.Review
