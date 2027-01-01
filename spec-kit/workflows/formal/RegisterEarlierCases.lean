import Register

/-!
The earlier findings that a reviewer answers, on small registers: what stays owed, what an answer leaves out,
and which adverse review lets the same text be asked again.
-/

namespace OpenMath.Clerk.EarlierCases

open Lean Wire

def asking (number : Nat) (earlier : List Nat) (policies : List String := []) : Json :=
  json% {"form": "request", "number": $number, "earlier": $earlier, "subject": {"phase": "design", "policies": $policies}}

def finding (id : String) : Json := json% {"id": $id, "holding": true, "finding": "A view is missing."}

def settle (review : Nat) (id : String) (settled : Bool := true) : Json :=
  json% {"review": $review, "id": $id, "settled": $settled, "path": "design.md", "line": 1}

def reviewed (number request : Nat) (findings earlier : List Json) (outcome : String := "adverse") : Json :=
  json% {"form": "review", "number": $number, "request": $request, "outcome": $outcome, "reviewer": {"model": "m"},
    "answer": {"verdict": "aligned", "findings": $findings, "earlier": $earlier,
      "requirements": [{"requirement": "r", "status": "met", "path": "design.md"}]}}

/-- Request 1 got the finding F1 from its review 2. -/
def first : List Json := [asking 1 [], reviewed 2 1 [finding "F1"] []]

/-! A holding finding of an earlier review is owed by the reviewer of the next request. -/
#guard held first (asking 3 [1]) == [(2, "F1")]

/-! Both reviewers of request 3 settled it, so the reviewer of request 6 does not answer it again. -/
#guard held (first ++ [asking 3 [1], reviewed 4 3 [] [settle 2 "F1"], reviewed 5 3 [] [settle 2 "F1"]]) (asking 6 [1, 3]) == []

/-! One reviewer does not settle it for the next request. -/
#guard held (first ++ [asking 3 [1], reviewed 4 3 [] [settle 2 "F1"]]) (asking 6 [1, 3]) == [(2, "F1")]

/-! A reviewer that left it out, or called it open, keeps it owed. -/
#guard held (first ++ [asking 3 [1], reviewed 4 3 [] [settle 2 "F1"], reviewed 5 3 [] []]) (asking 6 [1, 3]) == [(2, "F1")]
#guard held (first ++ [asking 3 [1], reviewed 4 3 [] [settle 2 "F1"], reviewed 5 3 [] [settle 2 "F1" false]]) (asking 6 [1, 3])
  == [(2, "F1")]

/-! A reading without an answer is not one of the two reviewers. -/
#guard held (first ++ [asking 3 [1], reviewed 4 3 [] [settle 2 "F1"],
  json% {"form": "review", "number": 5, "request": 3, "unfinished": "No quota."}]) (asking 6 [1, 3]) == [(2, "F1")]

/-! A finding that a review of request 3 raised is owed for request 6, although request 3 settled the older one. -/
#guard held (first ++ [asking 3 [1], reviewed 4 3 [finding "F2"] [settle 2 "F1"], reviewed 5 3 [] [settle 2 "F1"]])
  (asking 6 [1, 3]) == [(4, "F2")]

/-! An answer that names each owed finding is complete, also when it calls one open. An answer that leaves one
    out, or names another id, is not. -/
#guard leftOut [(2, "F1")] (json% {"earlier": [$(settle 2 "F1")]}) == []
#guard leftOut [(2, "F1")] (json% {"earlier": [$(settle 2 "F1" false)]}) == []
#guard leftOut [(2, "F1")] (json% {"earlier": []}) == [(2, "F1")]
#guard leftOut [(2, "F1")] (json% {"earlier": [$(settle 2 "F2")]}) == [(2, "F1")]
#guard leftOut [(2, "F1")] (json% {"earlier": [$(settle 3 "F1")]}) == [(2, "F1")]

/-! The reader refuses an answer that leaves out a finding that it handed over, and names the finding. -/
#guard (covers (forReviewer first (asking 3 [1])) (json% {"earlier": [$(settle 2 "F1")]})).toOption.isSome
#guard (match covers (forReviewer first (asking 3 [1])) (json% {"earlier": []}) with | .error said => some said | .ok _ => none) ==
  some ("The answer leaves out 1 of the findings in earlier-findings.json: F1 of review 2. Answer each one under "
    ++ "earlier, with settled true and the path that shows it, or with settled false.")

/-! The reviewer gets each owed finding with the number of its review. A research request has none. -/
#guard forReviewer first (asking 3 [1]) == [json% {"id": "F1", "holding": true, "finding": "A view is missing.", "review": 2}]
#guard forReviewer first (asking 3 [1] ["fidelity"]) == []

/-! An adverse review whose answer names nothing against the work lets the same text be asked again. One that
    holds a finding, calls an earlier finding open, or has an unmet requirement does not, and neither does an
    aligned one. -/
#guard unexplained (reviewed 4 3 [] [settle 2 "F1"])
#guard !unexplained (reviewed 4 3 [] [settle 2 "F1"] "aligned")
#guard !unexplained (reviewed 4 3 [finding "F2"] [])
#guard !unexplained (reviewed 4 3 [] [settle 2 "F1" false])
#guard !unexplained (json% {"form": "review", "outcome": "adverse", "answer": {"verdict": "aligned", "findings": [],
  "earlier": [], "requirements": [{"requirement": "r", "status": "unmet"}]}})
#guard !unexplained (json% {"form": "review", "outcome": "adverse", "answer": {"verdict": "tasks_appended", "findings": [],
  "earlier": [], "requirements": [{"requirement": "r", "status": "met", "path": "design.md"}]}})
#guard !unexplained (json% {"form": "review", "number": 5, "request": 3, "unfinished": "No quota."})

/-! The newest request for a subject is the one that a second request for the same text filed. -/
#guard (requestOf [asking 1 [], asking 7 []] (json% {"phase": "design", "policies": []})).map (get · "number") == some (toJson (7 : Nat))

def text : Json := json% {"phase": "design", "policies": []}

def same (number : Nat) : Json := json% {"form": "request", "number": $number, "earlier": [], "subject": $text}

/-! A second request for the same text files nothing while its request stands: before a review, after an aligned
    one, and after an adverse one that gives its reason. After an adverse review without a reason the text is
    asked again, and that new request then stands. -/
#guard stands [] text == none
#guard stands [same 1] text == some 1
#guard stands [same 1, reviewed 2 1 [] [] "aligned"] text == some 1
#guard stands [same 1, reviewed 2 1 [finding "F2"] []] text == some 1
#guard stands [same 1, reviewed 2 1 [] []] text == none
#guard stands [same 1, reviewed 2 1 [] [], same 3] text == some 3
#guard dismissed [same 1, reviewed 2 1 [] []] (same 1)
#guard !dismissed [same 1, reviewed 2 1 [finding "F2"] []] (same 1)

end OpenMath.Clerk.EarlierCases
