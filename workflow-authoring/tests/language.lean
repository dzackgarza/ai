import WorkflowTool
open WorkflowTool Lasso
/- What the language does not accept, with the message that the author sees, and how references and properties behave. -/

/-- error: a role cannot be apart from itself -/
#guard_msgs in
workflow bad_apart where
  roles author
  apart author from author
  documents design
  steps
    finish

/-- error: no earlier step named 'do_it' -/
#guard_msgs in
workflow bad_scope where
  roles author
  documents plan
  steps
    for_each task at_most 2 with change
      do_it: author writes change
    if do_it is done then
      finish

/-- error: a loop runs at least once -/
#guard_msgs in
workflow bad_max where
  roles author
  documents plan
  steps
    at_most 0 times
      do_it: author writes plan
    until do_it is done

/-- error: no role named 'editor'; declared: [author] -/
#guard_msgs in
workflow bad_role where
  roles author
  documents plan
  steps
    do_it: editor writes plan

/-- error: no declared result named 'approved'; declared: [approve, reject] -/
#guard_msgs in
workflow bad_result where
  roles author, reviewer
  documents plan
  steps
    review: reviewer judges plan accepts approve rejects reject
    if review is approved then
      finish

/-- error: the result 'Yes' is declared twice (upper and lower case count as the same) -/
#guard_msgs in
workflow bad_words where
  roles reviewer
  documents plan
  steps
    review: reviewer judges plan accepts yes rejects Yes

/-- error: 'réview' is not a name here: use letters without accents, digits and underscores -/
#guard_msgs in
workflow bad_name where
  roles reviewer
  documents plan
  steps
    «réview»: reviewer writes plan

workflow two where
  roles author, reviewer
  documents plan
  steps
    draft: author writes plan
    review: reviewer judges plan accepts approve rejects reject
    again: author writes plan

/-- error: no role, list or step named 'editor'; declared: [author, reviewer, draft, review, again] -/
#guard_msgs in
spec_kit two where
  editor is person

/-- error: the step 'review' has more than one result, so the program has to say which one it is: `json` is for steps with one result -/
#guard_msgs in
spec_kit two where
  author is program "true"
  review is program "true" json

/-- error: 'plan' is not a document that is given before the work starts -/
#guard_msgs in
spec_kit two where
  plan is input "The plan?"

/-- error: the step 'review' declares 'reject' or 'abort' as a result of its own -/
#guard_msgs in
spec_kit two where
  reject asks again

workflow twice where
  roles author
  documents plan
  steps
    author: author writes plan

/-- error: 'author' is a step and also a role or a list -/
#guard_msgs in
spec_kit twice where
  author is person

/- A step or a result that is not declared cannot be written down, in the language or in Lean. -/
example : two.decls.steps.length = 3 := by decide +kernel
example : Cond two.decls := .last ⟨⟨1, by decide +kernel⟩, ⟨1, by decide +kernel⟩⟩
#guard_msgs (drop all) in
#check_failure (.last ⟨⟨7, by decide +kernel⟩, ⟨0, by decide +kernel⟩⟩ : Cond two.decls)
#guard_msgs (drop all) in
#check_failure (.last ⟨⟨1, by decide +kernel⟩, ⟨2, by decide +kernel⟩⟩ : Cond two.decls)

/- "Next" and "until" see every event exactly once, whatever the program around it looks like. -/
def wroteIt : F two.decls := ev {kind := .write}
def holds (w : Workflow) (φ : F w.decls) : Bool := match ask w φ with | .empty _ => true | .nonEmpty .. => false
#guard holds two (.not (.eventually (.and wroteIt (.next wroteIt))))
#guard holds two (.eventually (.and wroteIt (.until wroteIt (ev {kind := .judge}))))
workflow three where
  roles author, reviewer
  documents plan
  steps
    draft: author writes plan
    if draft is done then
      if draft is done then
        again: author writes plan
    review: reviewer judges plan accepts approve rejects reject
#guard !holds three (.not (.eventually (.and (ev {kind := .write}) (.next (ev {kind := .write})))))
#guard holds three (.next (.next (ev {kind := .judge})))
#guard !holds three (.next (ev {kind := .judge}))
