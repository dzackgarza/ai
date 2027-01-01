import ReviewClients
import ReviewChanges
import ReviewQueue

/-!
The reader of one numbered request. It runs as the holder of the logins, and the clerk alone supplies
the work: each file that it reads is one that the clerk or the installer wrote, judged on the file that
was opened and not on its name. Only data goes into the folder of the reading, and no filed text is
run as a command.
-/

open Lean

namespace OpenMath.ReviewChat

open Wire

def reviewers : Nat := 2
def documents : List String := ["design", "spec", "plan", "analysis", "decomposition", "definition"]

/-- What the system says about one name: the owner, the mode and the place of the file that was opened
    there, and the mode and the place of what the name itself holds, with no link followed. -/
structure Seen where
  uid : Nat
  mode : Nat
  place : String
  size : Nat
  named : Nat
  held : String
  deriving Repr, DecidableEq

inductive Verdict where
  | text
  | foreign
  | missing
  deriving Repr, DecidableEq

def regular (mode : Nat) : Bool := mode / 4096 == 8
def link (mode : Nat) : Bool := mode / 4096 == 10

/-- The opened file is a text of the owner when the name holds that very file and no link, the file is
    a plain one of the owner, and neither the group nor the others can write it. -/
def judge (owner : Nat) (seen : Seen) : Verdict :=
  if link seen.named || seen.held != seen.place then .missing
  else if regular seen.mode && seen.uid == owner && seen.mode &&& 0o022 == 0 then .text
  else .foreign

/-- A text that the reader takes is a plain file of the owner alone, and it is the file at the name. -/
theorem text_is_of_the_owner_alone {owner : Nat} {seen : Seen} (taken : judge owner seen = .text) :
    regular seen.mode = true ∧ seen.uid = owner ∧ seen.mode &&& 0o022 = 0 ∧ seen.held = seen.place
      ∧ link seen.named = false := by
  unfold judge at taken
  split at taken
  · cases taken
  · split at taken
    · simp_all
    · cases taken

/-- Open each name once and keep it open. The facts of the open files come first, then the facts of the
    names, then the texts of the open files. So the facts and the text are of one file. -/
def taking : String := "fds=()
for name in \"$@\"; do
  exec {fd}< \"$name\" || { printf '%s\\n' \"$name\"; exit 3; }
  fds+=(\"/proc/self/fd/$fd\")
done
stat -L -c '%u %f %d:%i %s' -- \"${fds[@]}\" || exit 4
stat -c '%f %d:%i' -- \"$@\" || exit 4
exec cat -- \"${fds[@]}\"
"

def hex (digits : String) : Option Nat :=
  digits.toList.foldlM (fun total c =>
    if c.isDigit then some (total * 16 + (c.toNat - '0'.toNat))
    else if 'a' ≤ c && c ≤ 'f' then some (total * 16 + (c.toNat - 'a'.toNat + 10))
    else none) 0

/-- The facts of one name from its two lines. -/
def seen (opened name : String) : Option Seen :=
  match opened.splitOn " ", name.splitOn " " with
  | [uid, mode, place, size], [named, held] => do
    some { uid := ← uid.toNat?, mode := ← hex mode, place, size := ← size.toNat?, named := ← hex named, held }
  | _, _ => none

/-- The first lines of the output and the place after them. -/
def heads (count : Nat) (bytes : ByteArray) : Option (List String × Nat) := Id.run do
  let mut found := #[]
  let mut start := 0
  let mut position := 0
  while found.size < count && position < bytes.size do
    if bytes[position]! == 10 then
      found := found.push (String.fromUTF8Lossy (bytes.extract start position))
      start := position + 1
    position := position + 1
  return if found.size == count then some (found.toList, start) else none

/-- The facts of each name, and the place where the texts start. -/
def described (count : Nat) (bytes : ByteArray) : Option (List Seen × Nat) := do
  let (lines, start) ← heads (2 * count) bytes
  let facts ← ((lines.take count).zip (lines.drop count)).mapM fun (opened, name) => seen opened name
  some (facts, start)

/-- The bytes of each file, when the output holds exactly the sizes that the facts name. -/
def cut (facts : List Seen) (start : Nat) (bytes : ByteArray) : Option (List ByteArray) :=
  if start + (facts.map (·.size)).sum != bytes.size then none
  else some (facts.foldl (fun (position, found) fact =>
    (position + fact.size, found ++ [bytes.extract position (position + fact.size)])) (start, [])).2

/-- The facts and the bytes of each name, from the output of the taking. -/
def parts (count : Nat) (bytes : ByteArray) : Option (List (Seen × ByteArray)) := do
  let (facts, start) ← described count bytes
  some (facts.zip (← cut facts start bytes))

/-- A refusal that the caller of the reader may read. Any other failure stays with the reader. -/
abbrev Reader := ExceptT String IO

def uid (owner : String) : IO (Option Nat) := do
  let out ← IO.Process.output { cmd := "/usr/bin/id", args := #["-u", "--", owner] }
  return if out.exitCode == 0 then out.stdout.trimAscii.toString.toNat? else none

def nameOf (path : System.FilePath) : String := path.fileName.getD path.toString

/-- The texts of plain files that only the owner can have written. -/
def writtenAll (paths : List System.FilePath) (owner : String) : Reader (List String) := do
  if paths.isEmpty then return []
  let absent := fun (path : System.FilePath) => s!"There is no file {nameOf path} of {owner}."
  let some owning ← uid owner | throw (absent (paths.headD ""))
  let out ← IO.Process.binOutput {
    cmd := "/bin/bash", args := #["-c", taking, "bash"] ++ (paths.map (·.toString)).toArray, stdin := .null }
  if out.exitCode == 3 then throw (absent (String.fromUTF8Lossy out.stdout).trimAscii.toString)
  let some (facts, start) := described paths.length out.stdout
    | ReviewClients.fail "The files of the register could not be taken."
  for (path, fact) in paths.zip facts do
    match judge owning fact with
    | .missing => throw (absent path)
    | .foreign => throw s!"{nameOf path} is not a file of {owner} alone."
    | .text => pure ()
  let some found := (if out.exitCode == 0 then cut facts start out.stdout else none)
    | ReviewClients.fail "The files of the register could not be taken."
  found.mapM fun bytes => do
    let some text := String.fromUTF8? bytes | ReviewClients.fail "A file of the register is not text."
    pure text

def written (path : System.FilePath) (owner : String) : Reader String := do
  return ((← writtenAll [path] owner).headD "")

/-- Where the register and the installed texts are, and who wrote them. -/
structure Places where
  register : System.FilePath := "/var/lib/clerk"
  library : System.FilePath := "/usr/local/lib/clerk"
  clerk : String := "clerk"
  installer : String := "root"

def natural (value : Json) : Nat := value.getNat?.toOption.getD 0

def parsed (source : String) : IO Json := IO.ofExcept (Json.parse source)

def request (places : Places) (number : Nat) : Reader (Json × String) := do
  let source ← written (places.register / "entries" / (ReviewQueue.padded number ++ ".json")) places.clerk
  let entry ← parsed source
  if get entry "form" != .str "request" || get entry "number" != toJson number then
    throw s!"Entry {number} is not a request."
  return (entry, source)

def fileName (name : String) : Bool :=
  let plain := fun (c : Char) => c.isAlphanum || c == '_' || c == '-'
  match name.toList with
  | first :: rest => plain first && rest.all fun c => plain c || c == '.'
  | [] => false

def digestName (name : String) : Bool :=
  name.length == 64 && name.all fun c => c.isDigit || ('a' ≤ c && c ≤ 'f')

def groups {α : Type} (size : Nat) (items : List α) : List (List α) :=
  if size == 0 then [items] else go items.length items
where
  go : Nat → List α → List (List α)
    | 0, _ => []
    | _, [] => []
    | fuel + 1, items => items.take size :: go fuel (items.drop size)

def rstrip (value : String) : String := String.ofList (value.toList.reverse.dropWhile space).reverse

/-- The prompts of a request: a policy request, a document of a planning phase, or a contribution. -/
def prompts (subject : Json) : List String :=
  if truthy (get subject "policies") then ["policies.md", "workflow-output.md"]
  else if documents.contains (text (get subject "phase")) then ["document.md", text (get subject "phase") ++ ".md"]
  else ["contribution.md", "workflow-output.md"]

/-- Put the work of a request into the folder of the reading, and return the prompt and the models
    whose reviews the register holds. -/
def material (host : ReviewClients.Host) (places : Places) (folder : System.FilePath) (entry : Json)
    (source : String) : Reader (String × List String) := do
  let number := natural (get entry "number")
  let subject := get entry "subject"
  IO.FS.writeFile (folder / "request-entry.json") source
  IO.FS.createDir (folder / "files")
  IO.FS.createDir (folder / "earlier")
  let kept := fun (files : Json) => do
    let named := (entries files).map fun (name, digest) => (name, text digest)
    if !named.all fun (name, digest) => fileName name && digestName digest then
      throw s!"Request {number} names a file that the clerk cannot have filed."
    let texts ← writtenAll (named.map fun (_, digest) => places.register / "files" / digest) places.clerk
    for ((_, digest), content) in named.zip texts do
      if (← Orchestrator.sha256 content) != digest then throw s!"Request {number} has a changed file."
    pure ((named.map (·.1)).zip texts : List (String × String))
  let own ← kept (get subject "files")
  for (name, content) in own do IO.FS.writeFile (folder / "files" / name) content
  let earlier := rows (get entry "earlier")
  let names := ((← (places.register / "entries").readDir).toList.map (·.fileName)).filter fun name =>
    name.endsWith ".json" && (name.toList.head?.any Char.isDigit)
  let sorted := (names.toArray.qsort (· < ·)).toList
  let mut filed := []
  let mut held := []
  for group in groups 200 sorted do
    let texts ← writtenAll (group.map fun (name : String) => places.register / "entries" / name) places.clerk
    for (name, content) in group.zip texts do
      let found ← parsed content
      if get found "request" == toJson number && truthy (get found "reviewer") then
        filed := filed ++ [text (get (get found "reviewer") "model")]
      if (get found "form" == .str "request" && earlier.contains (get found "number"))
          || earlier.contains (get found "request") then
        IO.FS.writeFile (folder / "earlier" / name) content
        held := held ++ [found]
  if !held.isEmpty then
    if let some judged := ReviewChanges.since subject held then
      let before ← kept judged
      let stated := fun (files : List (String × String)) => Json.mkObj (files.map fun (name, content) => (name, .str content))
      IO.FS.writeFile (folder / "changes.diff") (ReviewChanges.changes (stated before) (stated own))
  let owed := if held.isEmpty then [] else Clerk.forReviewer held entry
  IO.FS.writeFile (folder / "earlier-findings.json") ((Json.arr owed.toArray).pretty ++ "\n")
  let mut prompt := "\n\n".intercalate
    ((← (prompts subject).mapM fun (name : String) => written (places.library / name) places.installer).map rstrip)
  let script ← written (places.library / "material.sh") places.installer
  if filed.length < reviewers then
    let parent := (folder.parent.getD folder).toString
    let done ← ReviewClients.call ["/bin/bash", "-e"] folder [("HOME", parent), ("PATH", "/usr/bin:/bin"),
      ("LANG", "C.UTF-8"), ("GH_CONFIG_DIR", (host.home / ".config" / "gh").toString), ("GH_PROMPT_DISABLED", "1"),
      ("GIT_CONFIG_NOSYSTEM", "1"), ("GIT_TERMINAL_PROMPT", "0")] script 900
    if done.late then ReviewClients.fail "The evidence took too long."
    if done.code != 0 then
      throw (s!"Could not prepare {text (get subject "repository")} for request {number}. "
        ++ "Check the reader's GitHub access and the filed revision.")
    let revision := (← IO.FS.readFile (folder / "evidence" / "revision")).trimAscii.toString
    prompt := s!"Published repository snapshot {revision}.\n\n{prompt}"
  return (s!"Request {number}, SHA-256 {← Orchestrator.sha256 source}.\n\n{prompt}", filed)

/-- The reports that a reading before this one left, as far as they answer this prompt and the register
    does not hold them. -/
def reusable (kept : List Json) (filed : List String) (digest : String) : List Json :=
  kept.filter fun report => !filed.contains (text (get report "model")) && get report "prompt" == .str digest

/-- No report is used again that the register holds already. -/
theorem reusable_is_new (kept : List Json) (filed : List String) (digest : String) :
    ∀ report ∈ reusable kept filed digest, text (get report "model") ∉ filed := by
  intro report member
  simp only [reusable, List.mem_filter, Bool.and_eq_true, Bool.not_eq_true'] at member
  intro inside
  have := member.2.1
  simp [inside] at this

/-- Read the request until the register and this reading hold both reviews. The reports are printed
    for the program that files them. -/
def read (host : ReviewClients.Host) (places : Places) (records : System.FilePath) (entry : Json)
    (source : String) (folder : System.FilePath) : Reader UInt32 := do
  let number := natural (get entry "number")
  let (prompt, filed) ← material host places folder entry source
  let record := records / s!"{number}.clients.json"
  let kept ← if ← record.pathExists then pure (rows (← parsed (← IO.FS.readFile record))) else pure []
  let digest ← Orchestrator.sha256 prompt
  let world := ReviewClients.world host folder prompt ((rows (get (get entry "facts") "writers")).map text)
    (some (rows (get (get entry "subject") "policies"))) none
  let mut reports := reusable kept filed digest
  let mut failures := []
  let mut details := []
  let mut problem := none
  for _ in List.range (reviewers - (filed.length + reports.length)) do
    let found ← (ReviewClients.review world digest (filed ++ reports.map (text ∘ (get · "model"))) failures details
      : IO ReviewClients.Outcome)
    failures := found.failures
    details := found.kept
    match found.report with
    | .ok report =>
      reports := reports ++ [report]
      let fresh := records / s!"{number}.clients.new"
      IO.FS.writeFile fresh (toJson reports).compress
      IO.FS.rename fresh record
    | .error reason =>
      problem := some reason
      break
  if !details.isEmpty then IO.FS.writeFile (records / s!"{number}.failures.json") (toJson details).compress
  IO.println (Json.mkObj [("request", toJson number), ("reviews", toJson reports)]).compress
  if let some reason := problem then
    for failure in failures do IO.eprintln s!"{text (get failure "model")}: {text (get failure "reason")}."
    IO.eprintln reason
    return 1
  return 0

def numbered (argument : String) : Option Nat :=
  match argument.toList with
  | first :: rest =>
    if first.isDigit && first != '0' && rest.all Char.isDigit && rest.length ≤ 5 then argument.toNat? else none
  | [] => none

def user : IO String := do
  return (← IO.Process.output { cmd := "/usr/bin/id", args := #["-un"] }).stdout.trimAscii.toString

/-- What this program creates is for its own account alone. The installed program sets that before it
    starts this one. -/
def closed : IO Bool := do
  let out ← IO.Process.output { cmd := "/bin/sh", args := #["-c", "umask"] }
  return ["0077", "077"].contains out.stdout.trimAscii.toString

def serve (places : Places) (number : Nat) : Reader UInt32 := do
  if !(← closed) then throw "Start the reader through its installed program review-chat."
  if (← written (places.library / "reader") "root").trimAscii.toString != (← user) then
    throw "Only the reader runs review-chat."
  let (entry, source) ← request places number
  let home ← ReviewClients.home
  let records := home / ".local" / "state" / "review-chat"
  IO.FS.createDirAll records
  let lock ← IO.FS.Handle.mk (records / s!"{number}.lock") .write
  if !(← lock.tryLock) then throw s!"The review of request {number} is running."
  let directory ← ReviewClients.folderOf "review"
  try
    IO.FS.createDir (directory / "review")
    read { home, library := places.library } places records entry source (directory / "review")
  finally
    IO.FS.removeDirAll directory
    lock.unlock

def main (arguments : List String) : IO UInt32 := do
  let some number := (match arguments with | [argument] => numbered argument | _ => none)
    | do
      IO.eprintln "Use review-chat NUMBER, the number of a request in the register."
      return 2
  match ← (serve {} number).run.toBaseIO with
  | .ok (.ok code) => return code
  | .ok (.error reason) =>
    IO.eprintln reason
    return 2
  | .error _ =>
    IO.eprintln "The reader could not load the request or prepare its evidence."
    return 2

end OpenMath.ReviewChat
