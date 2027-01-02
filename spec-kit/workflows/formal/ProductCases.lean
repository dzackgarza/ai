import Product

/-!
One design, answered from start to end, and the answers that the program refuses. The checks of a
form run a program that the kernel does not unfold, so these are evaluated cases.
-/

namespace OpenMath.Product.Cases

open Lean

def request := "Put my two reading lists into one tool. I want to see what I have not read yet and mark a paper as read. The old export to BibTeX is not needed any more."

def inventory := json% {"inventory": {"entries": [
  {"capability": "The user can see the papers of one list", "place": "list view", "level": "one list", "state": "working"},
  {"capability": "The user can mark a paper as read", "place": "list view", "level": "one paper", "state": "working"},
  {"capability": "The user can export a list to BibTeX", "place": "export command", "level": "one list", "state": "working"}]}}

def aim := json% {"aim": {"quote": "Put my two reading lists into one tool", "entries": [1]}}

def situations := json% {"situations": {"rows": [
  {"who": "the owner", "situation": "a new paper appeared in a feed", "wants": "to keep it for later"},
  {"who": "the owner", "situation": "an hour is free", "wants": "to choose what to read"},
  {"who": "the owner", "situation": "a paper is finished", "wants": "to stop seeing it as open"}]}}

def requirements := json% {"requirements": {"lines": [
  {"line": "The user can see the papers of both lists together", "quote": "two reading lists into one tool"},
  {"line": "The user can see which papers are unread", "quote": "see what I have not read yet"},
  {"line": "The user can mark a paper as read", "inventory": 2}]}}

def dropped := json% {"dropped": {"items": [{"item": 1, "line": 1}, {"item": 3, "quote": "export to BibTeX is not needed"}]}}

def systems := json% {"systems": {"rows": [
  {"item": 1, "system": "the reference manager", "read": "its collection list", "adds": "one list in place of two"},
  {"item": 2, "system": "the reference manager", "read": "its tag list", "adds": "nothing"},
  {"item": 3, "system": "the reference manager", "read": "its tag list", "adds": "nothing"}]}}

def product := json% {"product": {"paragraph": "One list of the papers to read.", "model": "Papers, each read or unread.",
  "places": [{"item": 1, "place": "the list"}, {"item": 2, "place": "the list"}, {"item": 3, "place": "a paper"}],
  "excludes": ["a reference manager"], "failure": ["a paper stands in it twice"]}}

def precedent := json% {"precedent": {"rows": [{"known": "an inbox", "expects": "that a handled item leaves the list"}]}}

def models := json% {"models": {"rows": [
  {"name": "one list", "model": "All papers in one list.", "weak": [], "cost": "none"},
  {"name": "two lists side by side", "model": "Each list keeps its place.", "weak": [1], "cost": "the user compares by eye"}]}}

def walkthrough := json% {"walkthrough": {"walks": [
  {"situation": 1, "items": ["a paper on lattices"], "steps": ["add the paper"], "friction": "none"},
  {"situation": 2, "items": ["the unread papers"], "steps": ["open the list"], "friction": "none"},
  {"situation": 3, "items": ["a finished paper"], "steps": ["mark it as read"], "friction": "none"}]}}

def premortem := json% {"premortem": {"reasons": [
  {"reason": "The list is not where the papers arrive.", "answer": "open"},
  {"reason": "Marking takes too many steps.", "answer": "one step in the list"},
  {"reason": "The two lists drift apart again.", "answer": "the product reads both"}]}}

def assumptions := json% {"assumptions": {"rows": []}}

def decision := json% {"decision": {"model": 1, "reason": "It serves each line.", "accepts": []}}

def whole := [inventory, aim, situations, requirements, dropped, systems, product, precedent, models, walkthrough,
  premortem, assumptions, decision]

def after (entries : List Json) : Option Step := ((replay request false entries).toOption).map (·.next)

def refusal (entries : List Json) : String :=
  match replay request false entries with
  | .ok _ => ""
  | .error reason => reason

/-! Each prefix of the answers leaves the next question of the order. Two entries have no line, so
    the question about them is asked. -/
#guard (List.range 14).map (fun n => after (whole.take n)) ==
  (Question.all.map fun q => some (Step.ask q)) ++ [some Step.done]

/-! With a line for each entry, the question about dropped entries is not asked. -/
#guard after [json% {"inventory": {"entries": [
    {"capability": "The user can mark a paper as read", "place": "list view", "level": "one paper", "state": "working"}]}},
  aim, situations, json% {"requirements": {"lines": [{"line": "The user can mark a paper as read", "inventory": 1}]}}] ==
  some (.ask .systems)

/-! The statement of the product ends the first gate, and not before. -/
#guard ((replay request false (whole.take 6)).toOption.map (·.framed)) == some false
#guard ((replay request false (whole.take 7)).toOption.map (·.framed)) == some true

/-! A repair is asked for the reported defect and the intended operation only. -/
#guard ((replay request true []).toOption.map (·.next)) == some (.ask .aim)
def repairAnswers := [json% {"aim": {"quote": "mark a paper as read", "entries": []}},
  json% {"requirements": {"lines": [{"line": "The user can mark a paper as read", "quote": "mark a paper as read"}]}}]
#guard ((replay request true repairAnswers).toOption.map (·.next)) == some Step.done

/-! A repair can identify an existing operation even when it inherits answers without an inventory. -/
def repairAim := json% {"aim": {"quote": "mark a paper as read", "entries": [2]}}
#guard (replay request true (repairAnswers ++ [repairAim])).isOk == false
#guard ((replay request true (repairAnswers ++ [inventory, repairAim])).toOption.map fun r =>
  r.next == .done && Wire.within "2. The user can mark a paper as read (list view" r.document &&
  Wire.within "Entries [2] of the existing product." r.document) == some true

/-! A line that names a control is refused. -/
#guard Wire.within "no screen and no control" (refusal [inventory, aim, situations,
  json% {"requirements": {"lines": [{"line": "The user can click the read button", "inventory": 2}]}}])

/-! A source that the request does not hold is refused: the author of a design cannot give its own
    purpose as a requirement. -/
#guard refusal [inventory, aim, situations,
  json% {"requirements": {"lines": [{"line": "The user can triage papers by urgency", "quote": "a dashboard for triage of papers"}]}}] ==
  unquoted

/-! An entry of the existing product cannot leave the design without a statement. -/
#guard Wire.within "[1, 3]" (refusal [inventory, aim, situations, requirements, json% {"dropped": {"items": [{"item": 1, "line": 1}]}}])
#guard refusal [inventory, aim, situations, requirements,
  json% {"dropped": {"items": [{"item": 1, "line": 1}, {"item": 3, "quote": "nobody needs an export of papers"}]}}] == unquoted

/-! An answer to another question than the due one is refused. -/
#guard refusal [inventory, situations] == "The question that is due is aim."

/-! One model is no comparison, and two situations are no walkthrough. -/
#guard Wire.within "two to four" (refusal (whole.take 8 ++ [json% {"models": {"rows": [
  {"name": "one list", "model": "All papers in one list.", "weak": [], "cost": "none"}]}}]))
#guard Wire.within "three different situations" (refusal (whole.take 9 ++ [json% {"walkthrough": {"walks": [
  {"situation": 1, "items": ["a"], "steps": ["b"], "friction": "none"},
  {"situation": 1, "items": ["a"], "steps": ["b"], "friction": "none"},
  {"situation": 2, "items": ["a"], "steps": ["b"], "friction": "none"}]}}]))

/-! Taking back the requirements opens that question again, with the answers before it kept. -/
#guard after (whole ++ [json% {"revise": "requirements"}]) == some (.ask .requirements)

/-! A new answer to an answered question replaces it. The later answers still fit, so they stay and the design is
    whole again at once. -/
#guard after (whole ++ [systems]) == some Step.done

/-! With one line less, the rows and the places for three lines fit no longer. The program asks again for these two
    answers and for no other. -/
def fewer := json% {"requirements": {"lines": [
  {"line": "The user can see the papers of both lists together", "quote": "two reading lists into one tool"},
  {"line": "The user can mark a paper as read", "inventory": 2}]}}

def fewerSystems := json% {"systems": {"rows": [
  {"item": 1, "system": "the reference manager", "read": "its collection list", "adds": "one list in place of two"},
  {"item": 2, "system": "the reference manager", "read": "its tag list", "adds": "nothing"}]}}

def fewerProduct := json% {"product": {"paragraph": "One list of the papers to read.", "model": "Papers, each read or unread.",
  "places": [{"item": 1, "place": "the list"}, {"item": 2, "place": "a paper"}],
  "excludes": ["a reference manager"], "failure": ["a paper stands in it twice"]}}

#guard after (whole ++ [fewer]) == some (.ask .systems)
#guard after (whole ++ [fewer, fewerSystems]) == some (.ask .product)
#guard after (whole ++ [fewer, fewerSystems, fewerProduct]) == some Step.done

/-! A record of the time when each later answer was given again after a revision still replays. -/
#guard after (whole ++ [json% {"revise": "inventory"}] ++ whole) == some Step.done

/-! No answer is given ahead of the question that is due, also after a revision. -/
#guard refusal (whole.take 3 ++ [systems]) == "The question that is due is requirements."

/-! The answers of an earlier run hold as far as the request of the new run still has their sources. -/
#guard (inherited request false whole).length == 13
#guard (inherited "Put my two reading lists into one tool." false whole).length == 3

/-! The document that leaves the host holds no words of the request. -/
#guard ((replay request false whole).toOption.map fun r =>
  !Wire.within "two reading lists into one tool" r.document && Wire.within "## User requirements" r.document) == some true

end OpenMath.Product.Cases
