import Wire

open Lean

namespace OpenMath.Lanes

open Wire

def files := ["lanes", "bindings", "reclaim", "disk"]

def required := ["lanes", "bindings"]

def optionalText :=
  ["run_id", "holder", "step", "work_unit", "tasks", "feature", "updated", "block", "request",
   "parent_run_id"]

inductive Reading where
  | missing
  | value (data : Json)
  | failed (reason : String)

def isText : Json → Bool
  | .str _ => true
  | _ => false

def zoned (time : String) : Bool :=
  time.endsWith "Z" || match time.splitOn "T" with
    | [_, clock] => clock.any fun c => c == '+' || c == '-'
    | _ => false

def index (name : String) (data : Json) : Except String Json := do
  let .obj _ := data | throw "expected a JSON object"
  if name == "disk" then
    unless zoned (← (← data.getObjVal? "time").getStr?) do
      throw "disk observation lacks a timezone"
  if required.contains name then
    let needed := if name == "lanes" then ["workflow", "state"]
      else ["workflow", "status", "run_id", "feature", "tasks"]
    for (checkout, listed) in entries data do
      let .arr _ := listed | throw "invalid checkout index"
      if blank checkout then throw "invalid checkout index"
      for row in rows listed do
        unless needed.all fun key => isText (get row key) do
          throw s!"invalid {name} row in {checkout}"
        for field in optionalText do
          match get row field with
          | .null | .str _ => pure ()
          | _ => throw s!"invalid {field} in {checkout}"
  return data

structure Seen where
  data : Json
  fault : String
  failed : Bool

def observe (name : String) : Reading → Seen
  | .missing =>
    { data := .null, fault := if required.contains name then s!"missing {name}.json" else "",
      failed := false }
  | .failed reason =>
    { data := .null, fault := String.ofList (reason.toList.take 400), failed := required.contains name }
  | .value data =>
    match index name data with
    | .ok checked => { data := checked, fault := "", failed := false }
    | .error reason =>
      { data := .null, fault := s!"ValueError: {reason}", failed := required.contains name }

structure Project where
  chats : List Json := []
  fault : Option String := none

def chatRow (seen : List Json) (chat : Json) : Except String Json := do
  let ref ← chat.getObjVal? "ref"
  let session ← (← ref.getObjVal? "session").getStr?
  if blank session || seen.any (fun row => get row "chat" == .str session) then
    throw "invalid or ambiguous chat"
  let live ← (← chat.getObjVal? "live").getBool?
  let queue ← (← chat.getObjVal? "queue").getArr?
  let busy := truthy (← chat.getObjVal? "active_swarms")
    || (live && (← chat.getObjVal? "state") != .str "Idle")
  return Json.mkObj [
    ("chat", session), ("ref", ref), ("state", if busy then "busy" else "idle"),
    ("queued", Json.arr (← queue.mapM (·.getObjVal? "id"))), ("model", ← chat.getObjVal? "turn_model")]

def place (repository : String) (update : Project → Project) (all : List (String × Project)) :
    List (String × Project) :=
  if all.any (·.1 == repository) then
    all.map fun (name, project) => if name == repository then (name, update project) else (name, project)
  else all ++ [(repository, update {})]

def named (row : Json) : Option String :=
  match get (get row "repository") "repository" with
  | .str name => some name
  | _ => none

def projects (fleet listed : List Json) : List (String × Project) :=
  let connected := listed.foldl (fun all row =>
    match named row with
    | some name => place name id all
    | none => all) []
  fleet.foldl (fun all chat =>
    match named chat with
    | some name => place name (fun project =>
        match chatRow project.chats chat with
        | .ok row => { project with chats := project.chats ++ [row] }
        | .error reason => { project with fault := some s!"invalid chat: {reason}" }) all
    | none => all) connected

def sight (read : String → Reading) : List (String × Seen) :=
  files.map fun name => (name, observe name (read name))

def withholds (project : Project) (seen : List (String × Seen)) : Bool :=
  project.fault.isSome || seen.any (·.2.failed)

def datum (project : Project) (seen : List (String × Seen)) (name : String) (own : Seen) : Json :=
  if withholds project seen && required.contains name then .null else own.data

def faults (project : Project) (seen : List (String × Seen)) : List (String × Json) :=
  (project.fault.toList.map fun reason => ("chats", Json.str reason)) ++
  seen.filterMap fun (name, own) => if own.fault == "" then none else some (name, Json.str own.fault)

def entry (project : Project) (seen : List (String × Seen)) : Json :=
  Json.mkObj ([("chats", Json.arr project.chats.toArray)]
    ++ (seen.map fun (name, own) => (name, datum project seen name own))
    ++ (if (faults project seen).isEmpty then []
        else [("observation_errors", Json.mkObj (faults project seen))]))

def snapshot (fleet listed : Json) (read : String → String → Reading) : Except String Json :=
  match fleet, listed with
  | .arr chats, .arr connected =>
    .ok (Json.mkObj ((projects chats.toList connected.toList).map fun (repository, project) =>
      (repository, entry project (sight (read repository)))))
  | _, _ => .error "missing fleet inventory"

theorem isolation (project : Project) {read other : String → Reading}
    (same : ∀ name ∈ files, read name = other name) :
    entry project (sight read) = entry project (sight other) := by
  have lanes := same "lanes" (by simp [files])
  have bindings := same "bindings" (by simp [files])
  have reclaim := same "reclaim" (by simp [files])
  have disk := same "disk" (by simp [files])
  have equal : sight read = sight other := by simp [sight, files, lanes, bindings, reclaim, disk]
  rw [equal]

theorem withheld {project : Project} {seen : List (String × Seen)} {name : String} (own : Seen)
    (bad : withholds project seen = true) (needed : name ∈ required) :
    datum project seen name own = .null := by
  simp [datum, bad, needed]

theorem failed_index_withholds {project : Project} {seen : List (String × Seen)} {name : String}
    {own : Seen} (member : (name, own) ∈ seen) (bad : own.failed = true) :
    withholds project seen = true := by
  simp only [withholds, Bool.or_eq_true, List.any_eq_true]
  exact .inr ⟨(name, own), member, bad⟩

theorem inventory_required {fleet listed : Json} {read : String → String → Reading} {out : Json}
    (ok : snapshot fleet listed read = .ok out) : (∃ chats, fleet = .arr chats) ∧ ∃ rows, listed = .arr rows := by
  unfold snapshot at ok
  split at ok
  · exact ⟨⟨_, rfl⟩, ⟨_, rfl⟩⟩
  · cases ok

def limit := 30

def budget := 240

def provider (seconds : Nat) (args : Array String) : IO IO.Process.Output :=
  IO.Process.output { cmd := "timeout", args := #[toString seconds, "openmath-status"] ++ args }

def strict (path : System.FilePath) : IO (Except String Json) := do
  let paths ← IO.Process.output { cmd := "jq", args := #["--stream", "-c",
    "if length == 2 then .[0] else .[0][:-1] end", path.toString] }
  if paths.exitCode != 0 then return .error "invalid JSON"
  let sorted := ((paths.stdout.splitOn "\n").filter (· != "")).mergeSort fun a b => !decide (b < a)
  if (sorted.zip (sorted.drop 1)).any fun (a, b) => a == b then return .error "duplicate JSON key"
  return Json.parse (← IO.FS.readFile path)

def record (deadline : Nat) (repository name : String) (target : System.FilePath) : IO Reading := do
  let now ← IO.monoMsNow
  if deadline ≤ now then return .failed "TimeoutError: snapshot deadline exceeded"
  let got ← provider (min limit ((deadline - now + 999) / 1000)) #[
    "files", "get", repository, s!".specify/workflows/{name}.json", "--output", target.toString]
  if got.exitCode == 0 then
    match ← strict target with
    | .ok data => return .value data
    | .error reason => return .failed s!"ValueError: {reason}"
  if within "no such file or directory" got.stderr.toLower then return .missing
  if got.exitCode == 124 then return .failed "TimeoutExpired: openmath-status files get"
  let stderr := toString got.stderr.trimAscii
  return .failed s!"RuntimeError: {if stderr == "" then s!"provider exited {got.exitCode}" else stderr}"

def inventory (directory : System.FilePath) (name : String) (args : Array String) : IO Json := do
  let out ← provider limit (args ++ #["--json"])
  if out.exitCode != 0 then
    throw (IO.userError s!"openmath-status {" ".intercalate args.toList} exited {out.exitCode}: {out.stderr.trimAscii}")
  let path := directory / s!"{name}.json"
  IO.FS.writeFile path out.stdout
  IO.ofExcept (← strict path)

def collect : IO Json := do
  let deadline := (← IO.monoMsNow) + budget * 1000
  let directory ← IO.FS.createTempDir
  try
    let fleet ← inventory directory "status" #["status"]
    let listed ← inventory directory "listed" #["github", "list"]
    let names := match fleet, listed with
      | .arr chats, .arr connected => (projects chats.toList connected.toList).map Prod.fst
      | _, _ => []
    let wanted := (files.flatMap fun name => names.map fun repository => (repository, name)).zipIdx
    let tasks ← wanted.mapM fun ((repository, name), number) =>
      IO.asTask (prio := .dedicated) (record deadline repository name (directory / s!"{number}.json"))
    let readings ← (wanted.zip tasks).mapM fun (((repository, name), _), task) => do
      let reading := match ← IO.wait task with
        | .ok reading => reading
        | .error error => Reading.failed s!"OSError: {error}"
      pure ((repository, name), reading)
    IO.ofExcept (snapshot fleet listed fun repository name =>
      (readings.find? fun (key, _) => key == (repository, name)).map (·.2) |>.getD .missing)
  finally
    IO.FS.removeDirAll directory

def main : List String → IO UInt32
  | [] => do
    try
      IO.println (← collect).pretty
      return 0
    catch error =>
      IO.eprintln error
      return 1
  | _ => do
    IO.eprintln "usage: flow lanes"
    return 2

end OpenMath.Lanes
