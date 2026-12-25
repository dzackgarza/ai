import WorkflowTool
open WorkflowTool

workflow design_review where
  roles author, reviewer
  apart author from reviewer
  documents design
  goal design
  steps
    at_most 3 times
      draft: author writes design
        "Write the design, or revise it so that every point of the last review is answered."
      review: reviewer judges design accepts approve rejects reject
        "Approve only if the design can be built as it stands. Otherwise list what is missing."
    until review is approve
    if review is approve then
      ship: author delivers design
      finish
    else
      give_up

spec_kit design_review where
  author is person
  reviewer is person
  design in "design.md"
