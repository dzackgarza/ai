import Register

/-!
What the clerk files as a request. A request names what its reader is given, and the entry holds the facts of the
commits wherever the request names a revision. The checks of a form run a program that the kernel does not unfold,
so these are evaluated cases.
-/

namespace OpenMath.Clerk.RequestCases

open Lean Wire Contract

def revision : Json := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

def page : Json := json% {"product-design.md": "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}

def subject (phase : String) (revision files : Json) (policies : List String := []) : Json := json% {
  "phase": $phase, "repository": "dzackgarza/ai", "runs": ["run"], "unit": "dzackgarza/ai#1", "revision": $revision,
  "commits": null, "authority": ["https://github.com/dzackgarza/ai/issues/1"], "policies": $policies,
  "request": null, "files": $files, "withheld": []}

def facts : Json := json% {"base": "cccccccccccccccccccccccccccccccccccccccc", "commits": ["aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"], "others": [], "writers": ["Claude"]}

def entry (subject facts : Json) : Json := json% {"form": "request", "subject": $subject, "facts": $facts, "earlier": [1]}

def refusal (schema : Schema) (value : Json) : String :=
  match check schema value with
  | .ok _ => ""
  | .error reason => reason

/-! A contribution is its commits. Without a revision the request is refused, with files or without. -/
#guard refusal subjectForm (subject "contribution" .null (json% {})) == unreadable
#guard refusal subjectForm (subject "contribution" .null page) == unreadable
#guard refusal subjectForm (subject "contribution" revision (json% {})) == ""

/-! Documents and a frozen candidate are read from the files of the form. Without a file and without a revision
    there is nothing to read. -/
#guard refusal subjectForm (subject "design" .null page) == ""
#guard refusal subjectForm (subject "result" .null page ["fidelity"]) == ""
#guard refusal subjectForm (subject "design" .null (json% {})) == unreadable
#guard refusal subjectForm (subject "result" .null (json% {}) ["fidelity"]) == unreadable

/-! The filed entry of a request that names a revision holds the facts of its commits, in their form. -/
#guard refusal requestEntry (entry (subject "contribution" revision (json% {})) facts) == ""
#guard refusal requestEntry (entry (subject "contribution" revision (json% {})) .null) != ""
#guard refusal requestEntry (entry (subject "contribution" revision (json% {})) (json% {"commits": []})) != ""
#guard within unreadable (refusal requestEntry (entry (subject "contribution" .null (json% {})) .null))
#guard refusal requestEntry (entry (subject "result" .null page ["fidelity"]) .null) == ""
#guard refusal requestEntry (entry (subject "design" .null page) facts) == ""

end OpenMath.Clerk.RequestCases
