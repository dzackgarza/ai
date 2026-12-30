import WorkflowTool
/- New prose, or a review of prose whose only deliverable is findings. It is written from
`spec-kit/workflows/formal/Definitions/Writing.lean`, which is the workflow in use. What the two do not share is in
`docs/workflow-authoring-tool.md`, "The first real workflow". -/

workflow writing where
  roles owner, author, reviewer, clerk
  apart author from reviewer
  documents work_unit, text
  given work_unit by owner
  goal text
  steps
    intake: author answers draft | review
      "Before any work, follow Prose intake in $HOME/ai/spec-kit/workflows/README.md#prose-intake, including the \
       private verbatim request, starting revision and any exhausted predecessor. Apply `WRITE001` and `WRITE003` \
       in the `writing` skill. Use draft for other new prose and review for inspection whose only deliverable is \
       findings. An assignment to transform supplied writing uses source-transfer; an assignment to develop a \
       mathematical subject into a monograph uses mathematical-monograph. A reviewer commissioned by an existing \
       run remains in that run. Revisions within this authoring assignment stay here."
    read_skills: author answers skills_read | not_done
      "Read the required skills in full with file tools, using `skill-cli get NAME` to locate them. Read the \
       repository's contribution rules and local skills for this text. A skill complete in the current context \
       needs no second reading. Apply `WRITE001` and `WRITE002` in `writing`; select its audience and purpose \
       specialist. Read `writing`. For mathematical text read `mathematical-writing-policy` and the appropriate \
       mathematical authoring skill. For scholarly prose read `research-writing` and the leaf it selects for the \
       actual assignment; creation of a formal paper uses `research-paper-writer`. When reviewing a transfer, \
       also read `source-fidelity` and its worked cases. For cited mathematics or formal counterparts, read the \
       Literature Links procedure in the runbook within the assigned source-access boundary. When this step is \
       not finished and you cannot finish it now, for whatever reason, submit not_done. It needs no evidence and \
       no further work, and it counts as a correct answer. The run then ends as not complete, its commits and \
       files stay, and a successor run takes the work up. Any other answer states that the step is finished."
    if read_skills is not_done then
      read_skills_not_done_failure: give_up
        "The step read-skills was answered with not_done; a successor run takes the work up"
    if intake is review then
      read_source: author answers source_read | not_done
        "Read the entire text under review. For a review of a transfer, read the original source and apply \
         `SOURCE011`, `SOURCE014` and `SOURCE015` of `source-fidelity`. Do not edit the text under review. When \
         this step is not finished and you cannot finish it now, for whatever reason, submit not_done. It needs \
         no evidence and no further work, and it counts as a correct answer. The run then ends as not complete, \
         its commits and files stay, and a successor run takes the work up. Any other answer states that the step \
         is finished."
      if read_source is not_done then
        read_source_not_done_failure: give_up
          "The step read-source was answered with not_done; a successor run takes the work up"
    at_most 10 times
      guard_commission_write: clerk answers permitted
      write: author writes text succeeds written fails not_done
        "Do the assigned writing under the skills read. On draft, write the new prose for the assigned reader and \
         use. On review, write findings only, each with its location, cited rule and evidence; do not edit the \
         reviewed text or its annotations. Apply the Literature Links procedure to mathematical citations and \
         correspondences within the assignment. On a return, correct the recorded findings in your deliverable \
         while preserving the assignment."
      if write is not_done then
        write_not_done_failure: give_up
          "The step write was answered with not_done; a successor run takes the work up"
      git_commit_write: clerk answers committed
      git_push_write: clerk answers pushed
      compare: author judges text against work_unit accepts converged rejects tasks_appended
        "Read the whole deliverable against the assignment and its reader's use, then the applicable writing \
         policies. Check the mathematics written or changed: statements, proofs, corrections and citations under \
         `CITE-4` of `mathematical-writing-policy`; check assigned correspondences under Literature Links. On \
         review, verify each finding against the reviewed text and its cited rule, using `SOURCE014` for a \
         transfer. Return tasks_appended for any gap and converged only when none remains."
      if compare is converged then
        independent_review: reviewer judges text against work_unit accepts aligned rejects tasks_appended
          "Request the review with speckit-flow review RUN_ID (RUN_ID is this run's run_id). The program computes \
           the subject from this run and its commits, the clerk files the request and signs it, and a reviewer \
           that you do not brief reads the commits from GitHub. The command waits and prints the filed answer; \
           run it again when your shell stops first. Select aligned only when the reviewer's form \
           contribution-review is filed as aligned: the program reads the register and refuses the word \
           otherwise. Select tasks_appended for an adverse review or for any gap that you know yourself; it needs \
           no review and is as acceptable as aligned. Then correct the holding findings, or answer a wrong \
           finding with the text or the evidence that settles it. A change to the contribution takes a new \
           review, which sees the earlier ones. A finding that does not hold the work stays in the filed review; \
           a short edit closes it now. When no review can be had, record the reason with speckit-flow block."
        if independent_review is aligned then
          git_commit_independent_review: clerk answers committed
          git_push_independent_review: clerk answers pushed
          deliver: author delivers text succeeds delivered fails tasks_appended
            "Apply `WRITE003` in `writing` and Prose delivery in \
             $HOME/ai/spec-kit/workflows/README.md#prose-delivery. Deliver only the candidate covered by valid \
             independent review. Return tasks_appended for a remaining textual obligation; repair unchanged \
             publication failures at this stage. Return delivered only after verifying the requested artifact and \
             its publication. On review, deliver findings only; leave the reviewed text and its annotations \
             unchanged."
          if deliver is delivered then
            observe_delivery: clerk answers observed
    until compare is converged and independent_review is aligned and deliver is delivered
    if not (compare is converged and independent_review is aligned and deliver is delivered) then
      writing_not_complete_failure: give_up
        "Writing, comparison, independent review and delivery did not converge; work is not complete"
    conclusion: clerk answers concluded
    finish

spec_kit writing where
  title "New prose or findings-only review"
  version "3.1.0"
  about "Author other new prose or inspect an existing text; source transformation and mathematical monograph development have separate workflows."
  work_unit is input "Stable owning issue, document path or authorized assignment identity"
  more inputs block_reason, block_resolution, supersedes
  reject asks again
  guard_commission_write is program "SPECKIT_GIT_RUN=\"$WORKFLOW_RUN\" SPECKIT_GIT_STEP=guard-commission-write \
    \"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage guard-commission" json timeout 120
  git_commit_write is program "SPECKIT_GIT_RUN=\"$WORKFLOW_RUN\" SPECKIT_GIT_STEP=git-commit-write \
    \"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit" json timeout 300
  git_push_write is program "SPECKIT_GIT_RUN=\"$WORKFLOW_RUN\" SPECKIT_GIT_STEP=git-push-write \
    \"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push" json timeout 3600
  git_commit_independent_review is program "SPECKIT_GIT_RUN=\"$WORKFLOW_RUN\" SPECKIT_GIT_STEP=git-commit-independent-review \
    \"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit" json timeout 300
  git_push_independent_review is program "SPECKIT_GIT_RUN=\"$WORKFLOW_RUN\" SPECKIT_GIT_STEP=git-push-independent-review \
    \"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push" json timeout 3600
  observe_delivery is program "SPECKIT_GIT_RUN=\"$WORKFLOW_RUN\" \
    \"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe published" json timeout 300
  conclusion is program "SPECKIT_GIT_RUN=\"$WORKFLOW_RUN\" GUARANTEES='[[\"The last text converged against its sources, then the review gate took `aligned`, then the delivery gate took `delivered`.\",[[\"is\",\"steps.compare.output.choice\",\"converged\"],[\"is\",\"steps.independent-review.output.choice\",\"aligned\"],[\"all\"],[\"is\",\"steps.deliver.output.choice\",\"delivered\"],[\"all\"],[\"since\",\"compare\",\"write\"],[\"all\"],[\"since\",\"independent-review\",\"compare\"],[\"all\"],[\"since\",\"deliver\",\"independent-review\"],[\"all\"],[\"since\",\"observe-delivery\",\"deliver\"],[\"all\"]]],[\"The loop writing-loop did not end by its last pass with its condition still true.\",[[\"since\",\"guard-commission-write\",\"\"],[\"no\"],[\"is\",\"steps.compare.output.choice\",\"converged\"],[\"no\"],[\"is\",\"steps.independent-review.output.choice\",\"aligned\"],[\"no\"],[\"any\"],[\"is\",\"steps.deliver.output.choice\",\"delivered\"],[\"no\"],[\"any\"],[\"no\"],[\"any\"]]]]' \
    \"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe conclusion" json timeout 300
