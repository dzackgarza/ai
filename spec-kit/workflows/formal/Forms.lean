import Laws

/-! What the clerk will ask in place of the files that agents write by hand. A form holds only what no
program can look up; the clerk adds the rest and signs the entry. No program takes these forms yet:
`breaches.tsv` keeps the files that they replace. The store for them belongs to
https://github.com/dzackgarza/ai/issues/118. -/

namespace OpenMath.Forms
open Laws Contract

def prose : Schema := Schema.text "some words" (·.toList.any Char.isAlphanum)

/-- In place of the reason to wake in `supervise.md`. -/
def waking : Form := {
  id := "supervision-waking", filer := .orchestrator,
  fields := [⟨"reason", .reason, Schema.literal ["event", "tick", "owner", "allowance"]⟩],
  looked := [("run", .run), ("time", .time), ("session", .status)] }

/-- In place of the record of a review in `supervise.md`. The orchestrator says what it read and
found; it is no verdict, and a verdict comes only from an entry of the reviewer. -/
def visit : Form := {
  id := "supervision-visit", filer := .orchestrator,
  fields := [⟨"read", .sight, Schema.list prose⟩, ⟨"findings", .sight, Schema.list prose⟩,
    ⟨"actions", .deed, Schema.list prose⟩, ⟨"unread", .shortfall, Schema.list prose⟩],
  looked := [("run", .run), ("time", .time), ("commits", .commit), ("changes", .contents),
    ("fixed_inputs", .contents)] }

/-- In place of `settle.md`. `open` holds the work and the findings that are left. -/
def settlement : Form := {
  id := "supervision-settlement", filer := .orchestrator,
  fields := [⟨"open", .shortfall, Schema.list prose⟩, ⟨"next", .reason, prose⟩],
  looked := [("run", .run), ("time", .time), ("commits", .commit), ("uncommitted", .contents),
    ("open_runs", .status), ("verdict", .verdict)] }

theorem forms_sound : [waking, visit, settlement].all Form.sound = true := by decide +kernel

/-- The records of supervision can say that the work is not done. -/
theorem forms_admit_shortfall : [visit, settlement].all (·.asks .shortfall) = true := by decide

/-! ## A workflow can keep every law -/

private def report : Form := {
  id := "report", filer := .worker,
  fields := [⟨"done", .deed, prose⟩, ⟨"open", .shortfall, .list prose⟩], looked := [("commits", .commit)] }

private def judgement : Form := {
  id := "judgement", filer := .reviewer,
  fields := [⟨"decision", .judgement, .literal ["accept", "refuse"]⟩, ⟨"open", .shortfall, .list prose⟩],
  looked := [("commits", .contents)] }

private def work : Conduct := {
  answers := .worker,
  outcomes := [⟨"done", .report, .filed report, none, false⟩, ⟨"not_finished", .setback, .filed report, none, false⟩] }

private def acceptance : Conduct := {
  answers := .clerk,
  outcomes := [⟨"accepted", .approval, .filed judgement, some .reviewer, false⟩,
    ⟨"refused", .setback, .filed judgement, some .reviewer, false⟩],
  review := some {
    starts := .clerk, briefs := .clerk, standard := .owner, frozen := some "bind", examined := some "examine",
    bound := some "deliver", attempts := .clerk, recorded := true } }

/-- The laws do not exclude each other: the work is reported on a form that also asks what is open,
and the reviewer files the verdict. -/
theorem every_law_kept :
    (Law.all.all fun law => work.keeps law && acceptance.keeps law) = true
      ∧ unreviewed [work, acceptance] = false := by decide +kernel

end OpenMath.Forms
