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
  pause := 5000,
  patience := 3300000 }

initialize trusted : IO.Ref Trust ← IO.mkRef standing

def rack := ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=10", "rack"]

def laptop : Trust := { standing with clerk := rack ++ standing.clerk }

/-- Only the production client on bahamut uses the mesh. The clerk always uses standing. -/
def connect : IO Unit := do
  let hostname : System.FilePath := "/proc/sys/kernel/hostname"
  if (← hostname.pathExists) && (← IO.FS.readFile hostname).trimAscii.toString == "bahamut" then
    trusted.set laptop

def publicEntries (trust : Trust) : IO Json := do
  let folder := trust.register / "entries"
  let names := (((← folder.readDir).toList.map (·.fileName)).filter (·.endsWith ".json")).mergeSort (· ≤ ·)
  let mut records := #[]
  for (name,index) in names.zipIdx do
    demand (name == entryName (index+1)) s!"Unexpected entry {name}"
    let entry ← IO.FS.readFile (folder / name)
    let signature ← IO.FS.readFile (folder / (name ++ ".asc"))
    records := records.push (toJson [name,entry,signature])
  return .arr records

/-- Fetch only public entries. Use locally generated filenames and verify the chain with
the same pinned key as on the host. Never reuse a snapshot after a failed connection. -/
def withRegister {α : Type} (trust : Trust) (work : Trust → IO α) : IO α := do
  if trust.clerk != laptop.clerk then return ← work trust
  temporary fun directory => do
    let output ← done "ssh" (rack.tail ++ ["exec ~/.local/bin/speckit-flow public-register"])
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

/-- On bahamut export the verified snapshot fetched from rack. On the host,
    read its public files directly so the client can verify them. -/
def publicRegister : IO Json := do
  let trust ← trusted.get
  withRegister trust fun source => do
    if trust.clerk == laptop.clerk then discard <| entriesOf source
    publicEntries source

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
systemctl is-active --quiet review-queue.service || { echo The service review-queue is not active on $(hostname) >&2; exit 1; }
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

/-- Hands the request to the clerk and returns when the register holds both reviews. The service review-queue on
the review host reads each filed request, so nothing from the author reaches the reviewer outside the filed form.
A reading without an answer does not end the wait, because the queue repeats it. `again` is the command that waits
for the same request. -/
def obtain (form : Json) (again : String) : IO Unit := do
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
  IO.eprintln (waiting number again)
  let stop := (← IO.monoMsNow) + trust.patience
  let mut told := before.length
  repeat
    let (reviewed, failed) ← found
    if reviewed then return
    if failed.length > told then
      IO.eprintln s!"A reading of request {number} gave no answer: {failed.getLastD ""} The queue repeats it."
      told := failed.length
    demand ((← IO.monoMsNow) < stop) (s!"Request {number} is filed and has no two verdicts yet. The queue goes on reading. "
      ++ s!"Run {again} to wait for the same request. The state of the queue on rack: systemctl status review-queue.")
    IO.sleep trust.pause

end OpenMath.Clerk
