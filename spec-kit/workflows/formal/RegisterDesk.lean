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

def rack := ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=10", "rack"]

def laptop : Trust := { standing with
  clerk := rack ++ standing.clerk, reviewer := rack ++ standing.reviewer }

/-- Only the production client on bahamut uses the mesh. The clerk always uses standing. -/
def connect : IO Unit := do
  let hostname : System.FilePath := "/proc/sys/kernel/hostname"
  if (← hostname.pathExists) && (← IO.FS.readFile hostname).trimAscii.toString == "bahamut" then
    trusted.set laptop

/-- Fetch only public entries. Use locally generated filenames and verify the chain with
the same pinned key as on the host. Never reuse a snapshot after a failed connection. -/
def withRegister {α : Type} (trust : Trust) (work : Trust → IO α) : IO α := do
  if trust.clerk != laptop.clerk then return ← work trust
  temporary fun directory => do
    let output ← done "ssh" (rack.tail ++ ["python3", "-"]) "import json, pathlib, sys
folder = pathlib.Path('/var/lib/clerk/entries')
entries = sorted(p for p in folder.iterdir() if p.suffix == '.json')
json.dump([[p.name, p.read_text(), p.with_suffix('.json.asc').read_text()] for p in entries], sys.stdout)
"
    let records ← IO.ofExcept (Json.parse output >>= Json.getArr?)
    let folder := directory / "entries"
    IO.FS.createDir folder
    for (record, index) in records.toList.zipIdx do
      let name := entryName (index + 1)
      let fields ← IO.ofExcept record.getArr?
      demand (fields.size == 3 && fields[0]? == some (.str name)) s!"Expected {name} from rack."
      IO.FS.writeFile (folder / name) (← IO.ofExcept fields[1]!.getStr?)
      IO.FS.writeFile (folder / (name ++ ".asc")) (← IO.ofExcept fields[2]!.getStr?)
    work { trust with register := directory }

def readRegister : IO (List Json) := do
  withRegister (← trusted.get) entriesOf

def checkConnection : IO Unit := do
  let trust ← trusted.get
  let transport := if trust.clerk == laptop.clerk then rack else []
  let probe := transport ++ ["sh", "-s"]
  discard <| done (probe.headD "") probe.tail "set -eu
for program in /usr/local/bin/clerk /usr/local/bin/review-request /usr/local/bin/review-chat; do
  test -x $program || { echo Missing executable $program on $(hostname) >&2; exit 1; }
done
sudo -n -l -u clerk /usr/local/bin/clerk request
sudo -n -l -u clerk /usr/local/bin/clerk assign
if [ $(id -un) != agent-worker ]; then
  sudo -n -l -u agent-reviewer /usr/local/bin/review-request 1
fi
"
  discard readRegister

def reviewDesk (filer : String) : Desk := {
  trust := standing,
  home := "/home/clerk",
  source := "https://github.com/",
  api := "https://api.github.com/",
  filer := filer,
  role := if filer == "agent-reviewer" then .reviewer else .worker }

/-- Hands a form to the clerk and returns the filed entry with its signature. -/
def handed (command name : String) (form : Json) : IO Json := do
  let trust ← trusted.get
  let (code, output, problem) ← ran (trust.clerk.headD "") (trust.clerk.tail ++ [command]) form.compress
  demand (code == 0) s!"The clerk did not take the {name}. {Orchestrator.strip problem}"
  let some number := (Orchestrator.strip output).toNat? | refused s!"The clerk answered {output}"
  withRegister trust fun snapshot => do
    let path := snapshot.register / "entries" / entryName number
    let token := carried (← IO.FS.readFile path) (← IO.FS.readFile (path.toString ++ ".asc"))
    discard <| opened trust token
    return token

/-- Hands an assignment to the clerk and returns the filed entry with its signature. -/
def assign (form : Json) : IO Json := handed "assign" "assignment" form

/-- Hands the request to the clerk and starts the reviewer, which runs as its own user and goes on when
this program stops. It returns when the register holds the review. The caller passes only the number of
the request, so nothing from the author reaches the reviewer outside the filed form. A user that sudo refuses
the reviewer gets the step of its driver and the exit status awaitsDriver. `run` is the run that waits and
`again` the command that reads the filed review. -/
def obtain (form : Json) (run again : String) : IO Unit := do
  let trust ← trusted.get
  let (code, output, problem) ← ran (trust.clerk.headD "") (trust.clerk.tail ++ ["request"]) form.compress
  demand (code == 0) s!"The clerk did not take the request. {Orchestrator.strip problem}"
  let number := Orchestrator.strip output
  demand (number.toNat?.getD 0 > 0) "Expected a positive request number from the clerk."
  let found : IO (Bool × List String) := do
    let register ← readRegister
    let answers := register.filter fun entry => Wire.get entry "form" == .str "review"
      && (Wire.get entry "request").compress == number
    let asked := register.find? fun entry => (Wire.get entry "number").compress == number
    return ((asked.bind (reviewOf register)).isSome,
      (answers.map (Wire.text <| Wire.get · "unfinished")).filter (!blank ·))
  let (reviewed, before) ← found
  if reviewed then return
  let (code, _, problem) ← ran (trust.reviewer.headD "") (trust.reviewer.tail ++ [number])
  let problem := Orchestrator.strip problem
  if code != 0 && code != 3 && (lines problem).any (fun line => line.startsWith "sudo: " || line.startsWith "Sorry, user ") then
    IO.eprintln (handToDriver number run again problem)
    throw (IO.userError s!"\x00{awaitsDriver}")
  demand (code == 0 || code == 3) s!"Request {number} is filed, and its reading did not start. {problem} {startReviewer number}"
  repeat
    let (reviewed, now) ← found
    if reviewed then return
    demand (now.length == before.length) (s!"The review of request {number} did not finish: {now.getLastD ""} "
      ++ "Run this step again for a new reading.")
    IO.sleep trust.pause

end OpenMath.Clerk
