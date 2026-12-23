import Author

namespace OpenMath.Definitions.Review

def workflow : Workflow := {
  id := "review",
  name := "Independent review of one frozen request",
  version := "1.0.1",
  description := "A fresh agent judges one frozen review request against the registered policies and writes the verdict into the request directory.",
  inputs := [
    .required "work_unit",
    .required "request",
    .optional "reconstruct_result",
    .optional "judge_result"
  ],
  steps := [
    .shell "bind-review" {
      json := true,
      timeout := some 120,
      env := [
        ("REVIEW_REQUEST", "{{ inputs.request }}"),
        ("REVIEW_POLICIES_BLOB", "400018c3267569b5ec3c1c7bdcb0c0f19aa89ec4"),
        ("REVIEW_RUN_ID", "{{ context.run_id }}")
      ],
      run := "set -eu\n" ++
        "\n" ++
        "helper=\"$(git -C \"$HOME/ai\" cat-file blob 5583378cc07ee93132ff041960f3c918f255bcc3)\"\n" ++
        "\n" ++
        "python3 -c \"$helper\" review-bind \"$REVIEW_REQUEST\""
    },
    .gate "reconstruct" {
      verdict := "reconstruct_result",
      first := "written",
      brief := .text ("You did not write this work, and you change nothing outside {{ steps.bind-review.output.data.directory }}. Read original-request.md there, then each source and repository rule that it names, at the revisions in request.json. Do not open candidate.patch or work.md yet. Write {{ steps.bind-review.output.data.directory }}/reconstruction.md: what the assignment requires, in your own words, with one locator for each requirement.")
    },
    .shell "check-reconstruction" {
      json := true,
      timeout := some 120,
      env := [
        ("REVIEW_REQUEST", "{{ inputs.request }}"),
        ("REVIEW_POLICIES_BLOB", "400018c3267569b5ec3c1c7bdcb0c0f19aa89ec4"),
        ("REVIEW_RUN_ID", "{{ context.run_id }}")
      ],
      run := "set -eu\n" ++
        "\n" ++
        "helper=\"$(git -C \"$HOME/ai\" cat-file blob 5583378cc07ee93132ff041960f3c918f255bcc3)\"\n" ++
        "\n" ++
        "python3 -c \"$helper\" review-reconstruction \"$REVIEW_REQUEST\""
    },
    .gate "judge" {
      verdict := "judge_result",
      first := "judged",
      brief := .text ("Read {{ steps.bind-review.output.data.directory }}/policies.json. Take the policies in that order. For each one: read its source, inspect candidate.patch and the candidate commits, and answer its question from what you see, not from work.md. Write {{ steps.bind-review.output.data.directory }}/findings.json with the key policies: an array with one object for each policy, in the same order, with the keys policy (the ID), result (pass or fail), evidence (an array of exact locators that you read) and finding (the defect, for a fail only). A defect that no listed policy owns is not a finding. When every result is pass and the phase in request.json is plan, statement or result, add the key publication: {\"kind\": \"git\", \"ref\": \"refs/heads/BRANCH\"} when Git publication alone satisfies the original task, or kind independent when the task also requires a separate delivery. The next step computes the verdict from findings.json; you do not choose it.")
    },
    .shell "issue-verdict" {
      json := true,
      timeout := some 120,
      env := [
        ("REVIEW_REQUEST", "{{ inputs.request }}"),
        ("REVIEW_POLICIES_BLOB", "400018c3267569b5ec3c1c7bdcb0c0f19aa89ec4"),
        ("REVIEW_RUN_ID", "{{ context.run_id }}")
      ],
      run := "set -eu\n" ++
        "\n" ++
        "helper=\"$(git -C \"$HOME/ai\" cat-file blob 5583378cc07ee93132ff041960f3c918f255bcc3)\"\n" ++
        "\n" ++
        "python3 -c \"$helper\" review-issue \"$REVIEW_REQUEST\" \"$REVIEW_RUN_ID\""
    }
  ]
}

end OpenMath.Definitions.Review
