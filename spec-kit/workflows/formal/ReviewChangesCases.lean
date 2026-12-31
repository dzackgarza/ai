import ReviewChanges

/-!
The change listing on the texts of a design that was reviewed three times, and the choice of the
request that it starts from.
-/

namespace OpenMath.ReviewChanges.Cases

open Lean

def first : String := "One pane.\nA list.\n"
def second : String := "One pane.\nA tree.\n"
def third : String := "One pane.\nA tree.\nA search.\n"

/-! The listing names the file on both sides, then each changed line with the lines around it. -/
#guard listing "product-design.md" second third ==
  "--- earlier/product-design.md\n+++ files/product-design.md\n@@ -1,2 +1,3 @@\n One pane.\n A tree.\n+A search.\n"
#guard listing "product-design.md" first second ==
  "--- earlier/product-design.md\n+++ files/product-design.md\n@@ -1,2 +1,2 @@\n One pane.\n-A list.\n+A tree.\n"

/-! A new file is added as a whole and a removed one is dropped as a whole. -/
#guard listing "new.md" "" "a\nb\n" == "--- earlier/new.md\n+++ files/new.md\n@@ -0,0 +1,2 @@\n+a\n+b\n"
#guard listing "old.md" "a\nb\n" "" == "--- earlier/old.md\n+++ files/old.md\n@@ -1,2 +0,0 @@\n-a\n-b\n"

def long (changed : List Nat) : String :=
  "".intercalate ((List.range 20).map fun n => (if changed.contains n then "changed " else "line ") ++ toString n ++ "\n")

/-! Two changes that are far from each other are two parts, each with three lines around it, and
    each part says where it starts in both texts. -/
#guard listing "plan.md" (long []) (long [2, 15]) ==
  "--- earlier/plan.md\n+++ files/plan.md\n" ++
  "@@ -1,6 +1,6 @@\n line 0\n line 1\n-line 2\n+changed 2\n line 3\n line 4\n line 5\n" ++
  "@@ -13,7 +13,7 @@\n line 12\n line 13\n line 14\n-line 15\n+changed 15\n line 16\n line 17\n line 18\n"

/-! Changes that are near each other are one part. -/
#guard ((listing "plan.md" (long []) (long [2, 6])).splitOn "@@ -").length == 2

/-! The comparison keeps the common lines when lines move apart. -/
#guard script ["a", "b", "c", "d"] ["b", "x", "c", "d", "e"] ==
  [.drop "a", .keep "b", .add "x", .keep "c", .keep "d", .add "e"]

/-! The listing of a request has one part for each changed file, by name. -/
#guard changes (json% {"b.md": "same\n", "a.md": "old\n"}) (json% {"b.md": "same\n", "a.md": "new\n", "c.md": "added\n"}) ==
  "--- earlier/a.md\n+++ files/a.md\n@@ -1,1 +1,1 @@\n-old\n+new\n--- earlier/c.md\n+++ files/c.md\n@@ -0,0 +1,1 @@\n+added\n"

def design (digest : String) : Json := json% {"phase": "design", "policies": [], "files": {"product-design.md": $digest}}
def asked (number : Nat) (digest : String) : Json := json% {"form": "request", "number": $number, "subject": $(design digest)}
def answered (request : Nat) : Json := json% {"form": "review", "request": $request, "reviewer": {"model": "one"}}
def unanswered (request : Nat) : Json := json% {"form": "review", "request": $request, "unfinished": "No answer."}

/-! The first request has no listing. A reading without an answer judged nothing, so the request after
    it has none either. After an answered review the listing starts from the files of its request, and
    from the last such request when there are several. -/
#guard since (design "c") [] == none
#guard since (design "c") [asked 1 "a", unanswered 1] == none
#guard since (design "c") [asked 1 "a", unanswered 1, asked 3 "b", answered 3] == some (json% {"product-design.md": "b"})
#guard since (design "c") [asked 3 "b", answered 3, asked 1 "a", answered 1] == some (json% {"product-design.md": "b"})
#guard since (design "c") [asked 1 "a", answered 1, asked 3 "b", unanswered 3] == some (json% {"product-design.md": "a"})

/-! A contribution is read whole, and so is a research request. -/
#guard since (json% {"phase": "contribution", "policies": []}) [asked 1 "a", answered 1] == none
#guard since (json% {"phase": "definition", "policies": ["fidelity"]}) [asked 1 "a", answered 1] == none

end OpenMath.ReviewChanges.Cases
