import Exp.Language
import Exp.Library
open W

workflow design_review where
  roles author, reviewer
  apart author from reviewer
  documents design
  goal design
  steps
    at_most 3 times
      draft: author writes design
      review: reviewer judges design accepts approve rejects reject
    until review is approve
    if review is approve then
      ship: author delivers design
      finish
    else
      give_up
#eval audit "design_review" design_review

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
#eval audit "late_polish" late_polish

-- an early end: giving up ends the run (review A1); the accepting word stands last (A2)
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
#eval audit "early_end" early_end

-- delivers exactly when the verdict is a rejection (A2)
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
#eval audit "inverted" inverted

-- two reviewers, both must accept (A3, A8)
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
#eval audit "panel" panel

-- security accepted, the design changes, only the spec reviewer looks again (A3)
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
#eval audit "panel_stale" panel_stale

-- one acceptance is enough, against the other reviewer's rejection (A3)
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
#eval audit "panel_or" panel_or

-- an appeal to the owner after the last round (A3)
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
#eval audit "appeal" appeal

-- a list of tasks, each with a document of its own, and one that is not rejected on failure (A4)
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
#eval audit "tasks" tasks

-- code judged against a design that changes afterwards (L9, L11)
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
#eval audit "moved_standard" moved_standard

-- nothing is judged and nothing delivered; one step can never run
workflow empty_talk where
  roles author
  documents design
  steps
    check: author answers yes | no
    if check is yes and check is no then
      draft: author writes design
    finish
#eval audit "empty_talk" empty_talk

workflow bad_apart where
  roles author
  apart author from author
  documents design
  steps
    finish
workflow bad_scope where
  roles author
  documents plan
  steps
    for_each task at_most 2 with change
      do_it: author writes change
    if do_it is done then
      finish
workflow bad_max where
  roles author
  documents plan
  steps
    at_most 0 times
      do_it: author writes plan
    until do_it is done

open Lasso in
/-- "Never two writes without a judgement between them", with "next", and the pair F(write and (write U judge)). -/
def twoWrites : W.F := .not (.eventually (.and (W.wrote 0) (.next (W.wrote 0))))
open Lasso in
def untilForm : W.F := .eventually (.and (W.wrote 0) (.until (W.wrote 0) (W.ev {kind := .judge})))
def flat (p : W.Prog → W.Prog → W.Prog → W.Prog) (ks : List W.Kind) : W.Workflow :=
  let a (i : Nat) (k : W.Kind) : W.Prog := .act {line := i, id := i, kind := k, role := some 0, doc := some 0}
  match ks with | [x, y, z] => {«roles» := 1, docs := 1, prog := p (a 1 x) (a 2 y) (a 3 z)} | _ => {«roles» := 1, docs := 1, prog := .skip}
#eval show IO Unit from do
  for (n, p) in [("left", fun a b c => W.Prog.seq (.seq a b) c), ("right", fun a b c => .seq a (.seq b (.seq .skip c)))] do
    for ks in [[W.Kind.write, .judge, .write], [.write, .write, .judge]] do
      let v (φ : W.F) := match W.ask φ (flat p ks) with | .empty _ => "satisfied" | .nonEmpty .. => "not"
      IO.println s!"{n} {ks.length} {if ks[1]! == .write then "w w j" else "w j w"}: no two writes in a row {v twoWrites}; until {v untilForm}"
