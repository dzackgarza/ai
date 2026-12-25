import Register

open Lean OpenMath.Wire

namespace OpenMath.Clerk

/-- The public half of the key in the clerk's home on the review host. -/
def key : String := "-----BEGIN PGP PUBLIC KEY BLOCK-----

mDMEay1nuBYJKwYBBAHaRw8BAQdAD5AQCpj8mp8DHfJqorK5UrNlF8FvvLFnyq4D
qqSYwiG0HENsZXJrIG9mIHRoZSByZXZpZXcgcmVnaXN0ZXKIkwQTFgoAOxYhBJVy
MCi6h+ngtL23sEky7uOP5fXZBQJrLWe4AhsDBQsJCAcCAiICBhUKCQgLAgQWAgMB
Ah4HAheAAAoJEEky7uOP5fXZfhQA/RakyKB0cMBssLb3uYjkFSOPJYl9x32krvhs
8hhIHkn2AQDYbW3UpuMQL3CWgXBjjkowbP9HXXDkLYSJ9kqYk0dEDQ==
=lQTL
-----END PGP PUBLIC KEY BLOCK-----
"

def standing : Trust := {
  register := "/var/lib/clerk",
  key := key,
  clerk := ["sudo", "-n", "-u", "clerk", "/usr/local/bin/clerk"],
  reviewer := ["sudo", "-n", "-u", "agent-reviewer", "/usr/local/bin/review-request"],
  pause := 5000 }

initialize trusted : IO.Ref Trust ← IO.mkRef standing

def reviewDesk (filer : String) : Desk := {
  trust := standing,
  home := "/home/clerk",
  source := "https://github.com/",
  api := "https://api.github.com/",
  filer := filer,
  role := if filer == "agent-reviewer" then .reviewer else .worker }

/-- Hands a form to the clerk and returns the place of the filed entry. -/
def handed (command name : String) (form : Json) : IO System.FilePath := do
  let trust ← trusted.get
  let (code, output, problem) ← ran (trust.clerk.headD "") (trust.clerk.tail ++ [command]) form.compress
  demand (code == 0) s!"The clerk did not take the {name}. {Orchestrator.strip problem}"
  let some number := (Orchestrator.strip output).toNat? | refused s!"The clerk answered {output}"
  return trust.register / "entries" / entryName number

/-- Hands an assignment to the clerk and returns the filed entry with its signature. -/
def assign (form : Json) : IO Json := do
  let path ← handed "assign" "assignment" form
  return carried (← IO.FS.readFile path) (← IO.FS.readFile (path.toString ++ ".asc"))

/-- Hands the request to the clerk and starts the reviewer, which runs as its own user and goes on when
this program stops. It returns when the register holds the review. The caller passes only the number of
the request, so nothing from the author reaches the reviewer outside the filed form. -/
def obtain (form : Json) : IO Unit := do
  let trust ← trusted.get
  let (code, output, problem) ← ran (trust.clerk.headD "") (trust.clerk.tail ++ ["request"]) form.compress
  demand (code == 0) s!"The clerk did not take the request. {Orchestrator.strip problem}"
  let number := Orchestrator.strip output
  let found : IO (Bool × List String) := do
    let register ← entriesOf trust
    let answers := register.filter fun entry => Wire.get entry "form" == .str "review"
      && (Wire.get entry "request").compress == number
    let asked := register.find? fun entry => (Wire.get entry "number").compress == number
    return ((asked.bind (reviewOf register)).isSome,
      (answers.map (Wire.text <| Wire.get · "unfinished")).filter (!blank ·))
  let (reviewed, before) ← found
  if reviewed then return
  let (code, _, problem) ← ran (trust.reviewer.headD "") (trust.reviewer.tail ++ [number])
  demand (code == 0 || code == 3) (s!"Request {number} is filed, and this user does not start its review. "
    ++ s!"{Orchestrator.strip problem} {startReviewer}")
  repeat
    let (reviewed, now) ← found
    if reviewed then return
    demand (now.length == before.length) (s!"The review of request {number} did not finish: {now.getLastD ""} "
      ++ "Run this step again for a new reading.")
    IO.sleep trust.pause

end OpenMath.Clerk
