import Laws

/-! What the clerk asks in place of the files that agents write by hand. A form holds only what no
program can look up; the clerk adds the rest and signs the entry. `Form.taken` lists the forms that
the clerk takes today, in `Register.lean`. For the others `breaches.tsv` keeps the files that they replace:
https://github.com/dzackgarza/ai/issues/118. -/

namespace OpenMath.Forms
open Laws Contract

def prose : Schema := Schema.text "some words" (·.toList.any Char.isAlphanum)

def stated : Schema := .text "statement" fun value => !value.trimAscii.isEmpty

/-- What a reviewer that nobody briefed says of a contribution, on the commits that the clerk names. -/
def contribution : Form := {
  id := "contribution-review", filer := .reviewer,
  fields := [⟨"assessment", .judgement, string⟩, ⟨"verdict", .judgement, among ["aligned", "tasks_appended"]⟩,
    ⟨"requirements", .judgement, .list (.record "requirement" true [need "requirement" stated, need "source" stated,
      need "status" (among ["met", "unmet", "unverified"]), preset "unseen" (among ["", "command", "place"]) "",
      preset "path" string "", preset "line" (.integer 0) 0])⟩,
    ⟨"findings", .shortfall, .list (.record "finding" true [need "id" stated, need "holding" .flag, need "source" stated,
      preset "path" string "", preset "line" (.integer 0) 0, need "finding" stated, need "correction" stated])⟩,
    ⟨"earlier", .shortfall, .list (.record "earlier" true [need "review" (.integer 1), need "id" stated,
      need "settled" .flag, preset "path" string "", preset "line" (.integer 0) 0])⟩],
  absent := [("assessment", .str ""), ("earlier", .arr #[])],
  looked := [("commits", .commit), ("base", .commit), ("outcome", .status), ("filed", .time)] }

/-- What a reviewer that nobody briefed says of a research candidate, one policy after the other. -/
def policies : Form := {
  id := "policy-review", filer := .reviewer,
  fields := [⟨"policies", .judgement, .list (.record "policy" true [need "policy" stated,
      need "result" (among ["pass", "fail"]), need "evidence" (.list stated), preset "finding" string ""])⟩,
    ⟨"publication", .judgement, .optional (.record "publication" true [need "kind" (among ["git", "independent"]),
      need "ref" stated])⟩],
  absent := [("publication", .null)],
  looked := [("files", .contents), ("outcome", .status), ("filed", .time)] }

/-- What the supervisor of a worker's session states before the worker starts. The branch is the one that the
worker pushes to. The clerk enters where it stands, so every later commit belongs to the session. -/
def opening : Form := {
  id := "supervision-opening", filer := .orchestrator,
  fields := [⟨"repository", .reference, stated⟩, ⟨"branch", .reference, stated⟩, ⟨"writers", .shortfall, .list prose⟩],
  looked := [("run", .run), ("filed", .time), ("revision", .commit)] }

/-- One look at the worker, in place of a paragraph in `supervise.md`. The supervisor says what it read and
found; it is no verdict, and a verdict comes only from an entry of the reviewer. -/
def visit : Form := {
  id := "supervision-visit", filer := .orchestrator,
  fields := [⟨"reason", .reason, among ["event", "tick", "owner", "allowance"]⟩, ⟨"read", .sight, .list prose⟩,
    ⟨"findings", .sight, .list prose⟩, ⟨"actions", .deed, .list prose⟩, ⟨"unread", .shortfall, .list prose⟩],
  looked := [("run", .run), ("filed", .time), ("revision", .commit), ("commits", .commit)] }

/-- In place of `settle.md`. `open` holds the work and the findings that are left. The clerk enters each commit
of the session with the verdict that the register has on it. -/
def settlement : Form := {
  id := "supervision-settlement", filer := .orchestrator,
  fields := [⟨"open", .shortfall, .list prose⟩, ⟨"next", .reason, prose⟩],
  looked := [("run", .run), ("filed", .time), ("revision", .commit), ("commits", .verdict)] }

/-- The records of a supervisor. -/
def supervision : List Form := [opening, visit, settlement]

/-- The clerk takes these. -/
theorem taken : ([contribution, policies] ++ supervision).map Form.id = Form.taken := rfl

theorem forms_sound : ([contribution, policies] ++ supervision).all Form.sound = true := by decide +kernel

/-- A reviewer judges the whole before its parts: the form asks for that judgement first. -/
theorem whole_before_parts : contribution.fields.map (·.key) =
    ["assessment", "verdict", "requirements", "findings", "earlier"] := by decide +kernel

/-- An answer that a reviewer wrote before the form asked for the judgement of the whole still has a
    value for it, so the clerk can file that answer. -/
theorem whole_has_a_fallback : (contribution.absent.map (·.1)).contains "assessment" = true := by decide +kernel

/-- The records of supervision can say that the work is not done. -/
theorem forms_admit_shortfall : supervision.all (·.asks .shortfall) = true := by decide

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
