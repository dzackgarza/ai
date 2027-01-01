import Planning

open Lean
namespace OpenMath.Planning.Cases

def body := "Read saved papers. Reuse Reader for imports. Journal list.png groups by issue. " ++
    "Import owns DOI strings. Show list, then open a paper from the current library. Tune later."
def journeys := fun (surface : String) => json% {"journeys":{"surface":$surface,"stories":[
    {"name":"Read saved papers","input":"current library","steps":"Show list","outcome":"open a paper"}]}}
def reuse := json% {"reuse":[{"source":"Reader","decision":"Reuse Reader for imports"}]}
def model := json% {"model":{"sourceTypes":"DOI strings","ownership":"Import owns DOI strings","skeleton":"Show list"}}
def order (tuningFirst : Bool) : Json :=
  let first := json% {"feature":"open a paper","story":1,"need":"normal journey","reason":"current library"}
  let later := json% {"feature":"Tune","story":1,"need":"tuning","reason":"Tune later"}
  if tuningFirst then json% {"order":[$later,$first]} else json% {"order":[$first,$later]}
def audit := json% {"audit":[{"claim":"open a paper","kind":"behaviour","citation":"Read saved papers"}]}

def answers := [journeys "nonvisual", reuse, model, order false, audit]

#guard match answers.foldlM (accept [body]) [] with
  | .ok accepted => (next accepted).isNone
  | .error _ => false

end OpenMath.Planning.Cases
