import WorkflowTool
open WorkflowTool
/- Workflows whose report was written down by hand in `expected.txt`. -/

workflow late_polish where
  roles author, reviewer
  documents design
  goal design
  steps
    at_most 3 times
      draft: author writes design
      review: reviewer judges design accepts approve rejects reject
    until review is approve
    if review is approve then
      polish: author writes design
      ship: author delivers design
      finish

-- an early end: giving up ends the run; the accepting word stands last
workflow early_end where
  roles author, reviewer
  apart author from reviewer
  documents design
  goal design
  steps
    draft: author writes design
    review: reviewer judges design accepts fine rejects hopeless
    if review is hopeless then
      give_up
    ship: author delivers design
    finish

-- delivers exactly when the verdict is a rejection
workflow inverted where
  roles author, reviewer
  apart author from reviewer
  documents design
  steps
    draft: author writes design
    review: reviewer judges design accepts approve rejects reject
    if review is approve then
      give_up
    ship: author delivers design
    finish

-- two reviewers, both must accept
workflow panel where
  roles author, security, spec
  apart author from security
  apart author from spec
  documents design
  goal design
  steps
    at_most 3 times
      draft: author writes design
      sec: security judges design accepts pass rejects fail
      sp: spec judges design accepts pass rejects fail
    until sec is pass and sp is pass
    if not (sec is pass and sp is pass) then
      give_up
    ship: author delivers design
    finish

-- security accepted, the design changes, only the spec reviewer looks again
workflow panel_stale where
  roles author, security, spec
  apart author from security
  apart author from spec
  documents design
  steps
    draft: author writes design
    sec: security judges design accepts pass rejects fail
    if sec is fail then
      give_up
    fix: author writes design
    sp: spec judges design accepts pass rejects fail
    if sp is fail then
      give_up
    ship: author delivers design
    finish

-- an appeal to the owner after the last round
workflow appeal where
  roles author, reviewer, owner
  apart author from reviewer
  apart author from owner
  documents design
  goal design
  steps
    at_most 2 times
      draft: author writes design
      review: reviewer judges design accepts approve rejects reject
    until review is approve
    if review is reject then
      decide: owner judges design overruling review accepts release rejects stop
      if decide is stop then
        give_up
    ship: author delivers design
    finish

-- a list of tasks, each with a document of its own; a rejected change is delivered all the same
workflow tasks where
  roles author, reviewer
  apart author from reviewer
  documents plan
  steps
    planning: author writes plan
    for_each task at_most 2 with change
      do_it: author writes change
      review: reviewer judges change accepts approve rejects reject
      ship: author delivers change
    finish

-- code judged against a design that changes afterwards
workflow moved_standard where
  roles author, reviewer, owner
  apart author from reviewer
  documents request, code
  given request by owner
  goal code
  steps
    build: author writes code
    review: reviewer judges code against request accepts ok rejects bad
    if review is bad then
      amend: owner writes request
      second: reviewer judges code against request accepts ok rejects bad
      if second is bad then
        give_up
    ship: author delivers code
    finish

-- nothing is judged and nothing delivered; one step can never run
workflow empty_talk where
  roles author
  documents design
  steps
    check: author answers yes | no
    if check is yes and check is no then
      draft: author writes design
    finish

-- a loop in a loop, a judgement that only some rounds make, and a condition that can read an answer of an earlier round
workflow nested where
  roles author, reviewer, owner
  apart author from reviewer
  apart author from owner
  documents plan, code
  goal code
  steps
    at_most 2 times
      planning: author writes plan
      at_most 2 times
        build: author writes code
        review: reviewer judges code against plan accepts good rejects bad
        if review is bad then
          second: owner judges code against plan overruling review accepts fine rejects poor
      until review is good or second is fine
    until review is good or second is fine
    if review is good or second is fine then
      ship: author delivers code
      finish
    give_up

-- a list whose items have a loop each; the run ends in the middle of the list if an item fails
workflow fragile where
  roles author, reviewer
  apart author from reviewer
  documents plan
  given plan by author
  steps
    for_each item at_most 3 with change
      at_most 2 times
        do_it: author writes change
        review: reviewer judges change against plan accepts approve rejects reject
      until review is approve
      if review is reject then
        give_up
      ship: author delivers change
    finish

-- two goals: the loop gives up on the design without a word, and the acceptance of the manual finishes the run
workflow half_done where
  roles author, reviewer
  apart author from reviewer
  documents design, manual
  goal design
  goal manual
  steps
    at_most 2 times
      draft: author writes design
      review: reviewer judges design accepts approve rejects reject
    until review is approve
    explain: author writes manual
    check: reviewer judges manual accepts clear rejects unclear
    if check is unclear then
      give_up
    ship: author delivers manual
    finish

-- a change that did not succeed is no change after a rejection, and a delivery that did not succeed ends the run
workflow failed_change where
  roles author, reviewer, owner
  apart author from reviewer
  documents request, design
  given request by owner
  goal design
  steps
    draft: author writes design
    review: reviewer judges design against request accepts approve rejects refuse
    if review is refuse then
      amend: author writes design succeeds amended | rewritten fails not_done
    ship: author delivers design succeeds sent | printed fails lost | late
    if ship is lost or ship is late then
      not_sent: give_up "It is 'lost' or \"late\", {{ inputs.name }} $HOME"
    check: author answers done
    finish

-- an accepted design may have been changed by an attempt that failed, and a delivery that failed finishes the run
workflow lost_delivery where
  roles author, reviewer
  apart author from reviewer
  documents design
  goal design
  steps
    draft: author writes design
    review: reviewer judges design accepts approve rejects reject
    if review is reject then
      give_up
    polish: author writes design succeeds polished fails not_done
    ship: author delivers design succeeds sent fails lost
    finish

-- a loop that waits for an answer and no judgement; the rejection stands outside it
workflow no_verdict where
  roles author, reviewer
  apart author from reviewer
  documents design
  steps
    draft: author writes design
    review: reviewer judges design accepts approve rejects reject
    at_most 2 times
      ready: author answers yes | no
    until ready is yes
    finish

-- the loop gives up on the design, and somebody else accepts it afterwards, but not in every run
workflow late_rescue where
  roles author, reviewer, owner
  apart author from reviewer
  apart author from owner
  documents design
  goal design
  steps
    at_most 2 times
      draft: author writes design
      review: reviewer judges design accepts approve rejects reject
    until review is approve
    if review is reject then
      asked: owner answers yes | no
      if asked is yes then
        decide: owner judges design accepts good rejects bad
        if decide is bad then
          give_up
      else
        finish
    ship: author delivers design
    finish

-- the code was accepted against a request that changes before the delivery
workflow late_request where
  roles author, reviewer, owner
  apart author from reviewer
  documents request, code
  given request by owner
  goal code
  steps
    build: author writes code
    review: reviewer judges code against request accepts ok rejects bad
    if review is bad then
      give_up
    amend: owner writes request
    ship: author delivers code
    finish

-- agents, programs and persons in one workflow, with texts that mean something to YAML, the shell and Spec Kit
workflow «mixed_team» where
  roles writer, tester, reader, owner
  apart writer from reader
  documents report
  goal report
  steps
    at_most 5 times
      draft: writer writes report
        "Use {{ inputs.name }} and \"quotes\", a \\ backslash, $HOME, `ls`, 'single', # hash: colon, {% x %}, ü 数 😀.
A second line, and }} too."
      tests: tester judges report accepts pass rejects fail
      read: reader judges report accepts yes rejects no | unclear
        "- yes: {{ steps.draft.output }}"
    until tests is pass and read is yes
    if not (tests is pass and read is yes) then
      give_up
    ask: owner answers now | later
    if ask is now then
      ship: writer delivers report
    finish

spec_kit mixed_team where
  writer is agent "claude" model "some {{ model }}"
  tester is program "test \"{{ x }}$WORKFLOW_STEP\" = '{{ x }}tests' && test -f \"$WORKFLOW_DOCUMENT\" && echo pass || echo fail"
  reader is agent "codex"
  owner is person
  report in "out dir/it's a {{ report }}.md"

spec_kit fragile where
  author is person
  reviewer is program "./review"
  item is program "./next-item"
  change in "changes/change.md"

spec_kit failed_change where
  author is agent "claude"
  draft is program "printf '{\"made\": \"%s\", \"in\": \"%s\"}' \"$WORKFLOW_STEP\" \"$WORKFLOW_RUN\"" json timeout 60
  ship is person
  check is program "true"
  request is input "What is the request?"
  design in "design.md"
  more inputs topic
  reject asks again
  title "A change: that # fails"
  version "2.0.1"
  about "One line, with \"quotes\"."
