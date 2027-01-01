import ReviewChat

/-!
The program that the queue starts for one request. It runs as agent-reviewer, which holds no login. It
asks the reader for the reviews, hands each new one to the clerk, and files that the reading is
unfinished when the reader or the clerk refused. A reading that the system ends files nothing, so the
queue starts it again without a wait.
-/

open Lean

namespace OpenMath.ReviewRequest

open Wire

/-- The models whose reviews of a request the register holds. -/
def filed (register : List Json) (number : Nat) : List String :=
  (register.filter fun entry => get entry "form" == .str "review" && get entry "request" == toJson number).filterMap
    fun entry => (get (get entry "reviewer") "model").getStr?.toOption

/-- The reviews of a reading that the register does not hold. -/
def fresh (found : Json) (held : List String) : List Json :=
  (rows (get found "reviews")).filter fun review => !held.contains (text (get review "model"))

/-- No model is filed twice for one request. -/
theorem fresh_is_new (found : Json) (held : List String) :
    ∀ review ∈ fresh found held, text (get review "model") ∉ held := by
  intro review member
  simp only [fresh, List.mem_filter, Bool.not_eq_true'] at member
  intro inside
  have := member.2
  simp [inside] at this

/-- A review as the clerk takes it. -/
def entry (request review : Json) : Json :=
  Json.mkObj [("request", request), ("answer", get review "answer"),
    ("reviewer", Json.mkObj (["model", "started", "ended", "transcript", "prompt"].map fun key => (key, get review key)))]

/-- What the register says of a reading without both reviews: the start of the reader's refusal. -/
def note (problem : String) : String :=
  String.ofList ((problem.toList.take 500).map fun c => if c == '\n' then ' ' else c)
    ++ "The review needs another reading."

/-- The register, the account of this program, the clerk and the reader. -/
structure Desk where
  entries : System.FilePath
  home : System.FilePath
  file : Json → Bool → IO Bool
  read : Nat → System.FilePath → IO Bool

def register (entries : System.FilePath) : IO (List Json) := do
  let names := ((← entries.readDir).toList.map (·.fileName)).filter (·.endsWith ".json")
  (names.toArray.qsort (· < ·)).toList.mapM fun (name : String) => do
    ReviewChat.parsed (← IO.FS.readFile (entries / name))

def run (desk : Desk) (number : Nat) : IO UInt32 := do
  let asked ← ReviewChat.parsed (← IO.FS.readFile (desk.entries / (ReviewQueue.padded number ++ ".json")))
  if get asked "form" != .str "request" then
    IO.eprintln s!"Entry {number} is not a request."
    return 1
  let reviews := desk.home / "reviews"
  IO.FS.createDirAll reviews
  let lock ← IO.FS.Handle.mk (reviews / s!"{number}.lock") .write
  if !(← lock.tryLock) then
    IO.eprintln s!"The review of request {number} is running."
    return 3
  let unfinished := fun (reason : String) => do
    discard (desk.file (Json.mkObj [("request", toJson number), ("unfinished", .str reason)]) true).toBaseIO
  let done ← (do
    let made ← IO.Process.output { cmd := "/usr/bin/mktemp", args := #[(reviews / s!"{number}-XXXXXX.json").toString] }
    if made.exitCode != 0 then ReviewClients.fail "mktemp failed"
    let found : System.FilePath := made.stdout.trimAscii.toString
    let mut problem := !(← desk.read number found)
    let held := filed (← register desk.entries) number
    let report := (Json.parse (String.fromUTF8Lossy (← IO.FS.readBinFile found))).toOption.getD .null
    for review in fresh report held do
      if !(← desk.file (entry (get report "request") review) false) then problem := true
    if problem then
      unfinished (note (String.fromUTF8Lossy (← IO.FS.readBinFile (found.toString ++ ".problem"))))
      return (1 : UInt32)
    return 0 : IO UInt32).toBaseIO
  lock.unlock
  match done with
  | .ok code => return code
  | .error problem =>
    unfinished "The reading stopped before it had an answer."
    throw problem

/-- Hand one entry to the clerk. -/
def clerk (entry : Json) (quiet : Bool) : IO Bool := do
  let out ← IO.Process.output {
    cmd := "/usr/bin/sudo", args := #["-n", "-u", "clerk", "/usr/local/bin/clerk", "review"] } (some entry.compress)
  if !quiet then IO.print out.stdout
  IO.eprint out.stderr
  return out.exitCode == 0

/-- Ask the holder of the logins for the reviews of a request. -/
def reader (number : Nat) (found : System.FilePath) : IO Bool := do
  let name := (← IO.FS.readFile "/usr/local/lib/clerk/reader").trimAscii.toString
  let child ← IO.Process.spawn {
    cmd := "/bin/sh", stdin := .null
    args := #["-c", "exec /usr/bin/sudo -n -u \"$1\" /usr/local/bin/review-chat \"$2\" > \"$3\" 2> \"$3.problem\"",
      "sh", name, toString number, found.toString] }
  return (← child.wait) == 0

def main (arguments : List String) : IO UInt32 := do
  let some number := (match arguments with | [argument] => ReviewChat.numbered argument | _ => none)
    | do
      IO.eprintln "Use review-request NUMBER, the number of a request in the register."
      return 2
  if !(← ReviewChat.closed) then
    IO.eprintln "Start the reading through its installed program review-request."
    return 2
  run { entries := "/var/lib/clerk/entries", home := ← ReviewClients.home, file := clerk, read := reader } number

end OpenMath.ReviewRequest
