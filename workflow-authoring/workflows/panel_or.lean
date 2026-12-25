import WorkflowTool
open WorkflowTool

-- Two reviewers judge one design. One acceptance is enough, even against the other reviewer's rejection.
workflow panel_or where
  roles author, security, spec
  apart author from security
  apart author from spec
  documents design
  steps
    draft: author writes design
    sec: security judges design accepts pass rejects fail
    sp: spec judges design accepts pass rejects fail
    if sec is pass or sp is pass then
      ship: author delivers design
      finish
    give_up
