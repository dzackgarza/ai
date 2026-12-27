import Socratic

namespace Policy.Socratic.Checks

open Lean OpenMath

private def asks (history : List Json) (q : Question) (phrases : List String := []) : Bool :=
  match route (toJson history) with
  | .error _ => false
  | .ok reply =>
    let prompt := Wire.text (Wire.get reply "prompt")
    Wire.get reply "question" == toJson q && phrases.all (prompt.contains ·) &&
      (Wire.rows (Wire.get reply "forms")).isEmpty == q.form.isNone

private def order (history : List Json) (tasks : List String) : Bool :=
  match replay history with
  | .ok r => r.question == .execute && r.work == tasks
  | .error _ => false

private def rejected (history : List Json) : Bool := (replay history).toOption.isNone

private def request := json% {"request": {"tasks": ["Review every conversation"]}}
private def inventory := json% {"inventory": {"tasks":
  ["Read the 557 conversations assigned defaults", "Redesign the report"]}}
private def openSteps := json% {"unfinished": {"items": [2, 3]}}
private def necessary := json% {"necessary": {"items": [2]}}
private def inherited := json% {"inherited": {"items": []}}
private def omissions := json% {"omissions": {"actions": ["Record each individual decision"]}}
private def nothingElse := json% {"omissions": {"actions": []}}
private def classified := [request, inventory, openSteps, necessary]
private def issued := classified ++ [inherited, omissions]
private def attempt := json% {"attempt": {}}

#guard asks [] .request
#guard asks [request] .inventory ["Review every conversation"]
#guard asks [request, inventory] .unfinished ["2. Read the 557", "3. Redesign"]
#guard asks [request, inventory, openSteps] .necessary ["2. Read the 557", "3. Redesign"]
#guard asks classified .inherited ["1. Review every conversation"]
#guard asks (classified ++ [inherited]) .omissions ["Read the 557"]
#guard order issued ["Read the 557 conversations assigned defaults", "Record each individual decision"]
#guard asks issued .execute ["* Read the 557", "* Record each individual decision"]
#guard order (classified ++ [inherited, nothingElse]) ["Read the 557 conversations assigned defaults"]
#guard order ([request, inventory, json% {"unfinished": {"items": [1]}},
  json% {"necessary": {"items": []}}, inherited, nothingElse]) ["Review every conversation"]

private def blank := [request, json% {"inventory": {"tasks": []}},
  json% {"unfinished": {"items": []}}]
#guard asks blank .inherited
#guard asks (blank ++ [inherited]) .omissions
private def quiet := blank ++ [inherited, nothingElse]
private def rushed := json% {"counterexample": {"tasks": [
  "Read the chats assigned defaults", "Check each reason against its conversation"]}}
private def absent := json% {"applicable": {"items": []}}
#guard asks quiet .counterexample ["Review every conversation"]
#guard rejected (quiet ++ [json% {"counterexample": {"tasks": []}}])
#guard rejected (quiet ++ [absent])
#guard asks (quiet ++ [rushed]) .applicable ["1. Read the chats", "2. Check each reason"]
#guard asks (quiet ++ [rushed, absent]) .reply
#guard order (quiet ++ [rushed, json% {"applicable": {"items": [2]}}])
  ["Check each reason against its conversation"]
#guard order (blank ++ [json% {"inherited": {"items": [1]}}, nothingElse]) ["Review every conversation"]
#guard order (blank ++ [inherited, omissions]) ["Record each individual decision"]

private def next := issued ++ [attempt]
#guard asks next .unfinished ["1. Read the 557", "2. Record each individual decision"]
private def stillOpen := next ++ [json% {"unfinished": {"items": [1, 2]}}, inherited, nothingElse]
#guard asks stillOpen .inputs ["1. Read the 557", "2. Record"]
#guard asks (stillOpen ++ [json% {"inputs": {"needs": [
  {"item": 1, "input": "Access to the archive"}]}}]) .execute ["* Record each", "Access to the archive"]
#guard asks (stillOpen ++ [json% {"inputs": {"needs": [
  {"item": 1, "input": "Archive access"}, {"item": 2, "input": "Report access"}]}}])
  .owner ["Archive access", "Report access"]
#guard asks (next ++ [json% {"unfinished": {"items": []}}, inherited, nothingElse, rushed, absent]) .reply

private def vouch := json% {"evidence": {"distinction": "I am certain it works", "source": "I say so"}}
#guard rejected [json% {"scope": {"outcomes": [
  {"outcome": "Deliver a working export", "criterion": "The exported file opens"}]}},
  json% {"observation": {"observed": "The export was requested", "source": "summary"}},
  json% {"exampleCase": {"example": "No file was produced"}}, vouch,
  json% {"followups": {"outcomes": []}}]
#guard rejected (classified ++ [vouch])
#guard rejected (issued ++ [vouch])
#guard rejected (issued ++ [json% {"result": {"observed": "All checks passed", "after": 6}}])
#guard rejected (issued ++ [json% {"attempt": {"done": true}}])
#guard rejected (issued ++ [nothingElse])
#guard rejected (quiet ++ [rushed, absent, attempt])
#guard rejected [json% {"request": {"tasks": []}}]
#guard rejected [json% {"request": {"tasks": ["  "]}}]
#guard rejected [json% {"request": {"tasks": ["A\n* B"]}}]
#guard rejected [request, inventory, json% {"unfinished": {"items": [], "proof": "verified"}}]
#guard rejected [request, inventory, json% {"unfinished": {"items": [0]}}]
#guard rejected [request, inventory, json% {"unfinished": {"items": [4]}}]
#guard rejected [request, inventory, json% {"unfinished": {"items": [2, 2]}}]
#guard rejected [request, inventory, openSteps, json% {"necessary": {"items": [1]}}]
#guard rejected (stillOpen ++ [json% {"inputs": {"needs": [
  {"item": 1, "input": "Access"}, {"item": 1, "input": "Credentials"}]}}])

end Policy.Socratic.Checks
