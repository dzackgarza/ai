import Std.Data.HashMap
import Std.Data.HashSet
import Ordered
import Wire

open Lean

namespace OpenMath.Tasks

open Wire

structure Ref where
  task : String
  issue : Option String
  text : String

structure Task where
  id : String
  order : Nat
  complete : Bool
  refs : List Ref
  acceptance : String
  body : Json

structure Group where
  name : String
  tasks : List String
  raw : Json

structure Document where
  path : String
  title : String
  content : Except String (Bool × List Task)
  units : List Group

structure Record where
  key : String
  path : String
  task : Task
  group : String

def task (row : Json) : Task where
  id := text (get row "id")
  order := (get row "order").getNat?.toOption.getD 0
  complete := get row "state" == .str "complete"
  refs := (rows (get row "prerequisites")).map fun ref =>
    ⟨text (get ref "task"), match get ref "issue" with | .str issue => some issue | _ => none,
      text (get ref "text")⟩
  acceptance := text (get row "acceptance")
  body := row

def content (path : String) (reading : Json) : Except String (Bool × List Task) :=
  match get reading "failure" with
  | .str reason => .error s!"{path} {reason}"
  | _ => .ok (get reading "wrapped" == .bool true, (rows (get reading "tasks")).map task)

def word (c : Char) : Bool := c.isAlphanum || c == '_'

def slug (name : String) : Bool := name != "" && name.all fun c => word c || c == '.' || c == '-'

def issues (title : String) : List String :=
  ((title.splitOn "https://github.com/").drop 1).filterMap fun tail =>
    match tail.splitOn "/" with
    | owner :: name :: "issues" :: piece :: _ =>
      let digits := piece.toList.takeWhile Char.isDigit
      let after := piece.toList.dropWhile Char.isDigit
      if slug owner && slug name && digits.head? != some '0' && !digits.isEmpty
          && !((after.head?.map word).getD false) then
        some s!"{owner.toLower}/{name.toLower}#{String.ofList digits}"
      else none
    | _ => none

def quoted (items : List String) : String :=
  "[" ++ ", ".intercalate (items.map fun item => s!"'{item}'") ++ "]"

def sweep (nodes : List String) (edges : List (String × String)) :
    Nat → Std.HashSet String → List String → List String
  | 0, _, out => out
  | fuel + 1, done, out =>
    let blocked : Std.HashSet String :=
      edges.foldl (fun held edge => if done.contains edge.1 then held else held.insert edge.2) {}
    let next := nodes.filter fun node => !done.contains node && !blocked.contains node
    if next.isEmpty then out
    else sweep nodes edges fuel (next.foldl (fun held node => held.insert node) done) (out ++ next)

def arrange (nodes : List String) (edges : List (String × String)) : List String :=
  sweep nodes edges nodes.length {} []

def ranked (order : List String) (edges : List (String × String)) : Bool :=
  edges.all fun edge => decide (order.idxOf edge.1 < order.idxOf edge.2)

inductive Path (edges : List (String × String)) : String → String → Prop where
  | edge {a b : String} : (a, b) ∈ edges → Path edges a b
  | step {a b c : String} : (a, b) ∈ edges → Path edges b c → Path edges a c

theorem path_rank {order : List String} {edges : List (String × String)} {a b : String}
    (ok : ranked order edges = true) (path : Path edges a b) : order.idxOf a < order.idxOf b := by
  have each : ∀ edge ∈ edges, order.idxOf edge.1 < order.idxOf edge.2 := by
    simpa [ranked] using ok
  induction path with
  | edge member => exact each _ member
  | step member _ rest => exact Nat.lt_trans (each _ member) rest

theorem acyclic {order : List String} {edges : List (String × String)}
    (ok : ranked order edges = true) (node : String) : ¬ Path edges node node :=
  fun path => Nat.lt_irrefl _ (path_rank ok path)

def sorted (kind : String) (nodes : List String) (edges : List (String × String)) :
    Except String Unit :=
  let order := arrange nodes edges
  if ranked order edges then .ok ()
  else .error (s!"{kind} cycle involving "
    ++ ", ".intercalate (nodes.filter fun node => !order.contains node))

theorem sorted_acyclic {kind : String} {nodes : List String} {edges : List (String × String)}
    (ok : sorted kind nodes edges = .ok ()) (node : String) : ¬ Path edges node node := by
  by_cases holds : ranked (arrange nodes edges) edges = true
  · exact acyclic holds node
  · simp [sorted, holds] at ok

def ascending (items : List String) : List String :=
  items.eraseDups.mergeSort fun a b => !decide (b < a)

def blockers (edges : List (String × String)) (complete : String → Bool) (members : List String) :
    List String :=
  ascending (members.flatMap fun node =>
    ((edges.filter fun edge => edge.2 == node).map Prod.fst).filter fun dependency =>
      !members.contains dependency && !complete dependency)

def leads (head : Option String) (members : List String) : Bool :=
  head.isSome && members.head? == head

def offered (head : Option String) (edges : List (String × String)) (complete : String → Bool)
    (units : List (List String × Group)) : List (List String × Group) :=
  units.filter fun unit => leads head unit.1 && (blockers edges complete unit.1).isEmpty

theorem offered_head {head : Option String} {edges : List (String × String)}
    {complete : String → Bool} {units : List (List String × Group)} {unit : List String × Group}
    (member : unit ∈ offered head edges complete units) :
    unit.1.head? = head ∧ head.isSome = true ∧ blockers edges complete unit.1 = [] := by
  simp only [offered, List.mem_filter, Bool.and_eq_true, leads, beq_iff_eq,
    List.isEmpty_iff] at member
  exact ⟨member.2.1.2, member.2.1.1, member.2.2⟩

def label (path : String) (unit : Group) : String :=
  s!"{path} unit {unit.name} ({", ".intercalate unit.tasks})"

def feature (path : String) : String :=
  match (System.FilePath.mk path).parent with
  | some parent => if parent.toString == "" then "." else parent.toString
  | none => "."

def place (owners : List (String × List String)) (issue path : String) :
    List (String × List String) :=
  if owners.any (·.1 == issue) then
    owners.map fun (name, paths) => if name == issue then (name, paths ++ [path]) else (name, paths)
  else owners ++ [(issue, [path])]

structure Graph where
  nodes : List String
  edges : List (String × String)
  result : Json

def validate (target : Option String) (documents : List Document) : Except String Graph := do
  let mut owners : List (String × List String) := []
  let mut records : Array Record := #[]
  let mut index : Std.HashMap String Record := {}
  let mut heads : List (String × Option String) := []
  for document in documents do
    let (wrapped, tasks) ← document.content
    unless wrapped && !tasks.isEmpty do
      throw s!"{document.path} requires itree v1 task records. Return it to planning."
    match issues document.title with
    | [] => pure ()
    | [issue] => owners := place owners issue document.path
    | _ => throw s!"{document.path} names multiple owning issues"
    let head ← Ordered.orderedHead (tasks.map fun task =>
      (s!"{document.path}:{task.id}", task.complete))
    heads := heads ++ [(document.path, head)]
    unless document.units.flatMap (·.tasks) == tasks.map (·.id) do
      throw s!"{document.path} unit membership differs from the itree records"
    for unit in document.units do
      let members := tasks.filter fun task => unit.tasks.contains task.id
      if members.any fun task => some task.complete != members.head?.map (·.complete) then
        throw s!"Partially completed {label document.path unit}"
      for task in members do
        let record : Record :=
          ⟨s!"{document.path}:{task.id}", document.path, task, label document.path unit⟩
        records := records.push record
        index := index.insert record.key record
  let mut edges : Array (String × String) := #[]
  let mut seen : Std.HashSet (String × String) := {}
  let mut between : Array (String × String) := #[]
  for record in records do
    for ref in record.task.refs do
      let provider ← match ref.issue with
        | none => pure record.path
        | some issue =>
          match (owners.lookup issue).getD [] with
          | [path] => pure path
          | found => throw s!"{record.key} requires {issue}:{ref.task}, found {found.length} local providers {quoted found}"
      let dependency := s!"{provider}:{ref.task}"
      let some source := index[dependency]?
        | throw s!"{record.key} requires missing {dependency}"
      if seen.contains (dependency, record.key) then
        throw s!"{record.key} repeats prerequisite {dependency}"
      seen := seen.insert (dependency, record.key)
      edges := edges.push (dependency, record.key)
      if record.group != source.group then between := between.push (source.group, record.group)
      else if source.task.order ≥ record.task.order then
        throw s!"{dependency} must precede {record.key} in {record.group}"
      if record.task.complete && !source.task.complete then
        throw s!"Completed {record.key} requires unfinished {dependency}"
  let nodes := records.toList.map (·.key)
  let groups (pairs : List (String × String)) := (pairs.flatMap fun (a, b) => [a, b]).eraseDups
  sorted "Task" nodes edges.toList
  sorted "Commit unit" (groups between.toList) between.toList
  let sequence := documents.flatMap fun document =>
    let order := document.units.map (label document.path)
    order.zip (order.drop 1)
  let execution := between.toList ++ sequence
  sorted "Execution order" (groups execution) execution
  let complete (key : String) : Bool := (index[key]?.map (·.task.complete)).getD false
  let mut ready : List (String × List Json) := []
  let mut waiting : List (String × List String) := []
  for document in documents do
    let head := ((heads.lookup document.path).getD none)
    let units := document.units.map fun unit =>
      (unit.tasks.map fun id => s!"{document.path}:{id}", unit)
    ready := ready ++ [(document.path, (offered head edges.toList complete units).map (·.2.raw))]
    waiting := waiting ++ [(document.path, (units.filter fun unit =>
        leads head unit.1 && !(blockers edges.toList complete unit.1).isEmpty).map fun unit =>
      s!"{label document.path unit.2} requires "
        ++ ", ".intercalate (blockers edges.toList complete unit.1))]
  let mut byIssue : List (String × Json) := []
  for (issue, paths) in owners do
    let [path] := paths | throw s!"{issue} has multiple local plans {quoted paths}"
    if let some first := ((ready.lookup path).getD []).head? then
      byIssue := byIssue ++ [(issue, Json.mkObj (("feature", Json.str (feature path)) :: entries first))]
  let texts (items : List String) := Json.arr (items.map Json.str).toArray
  let result ← match target with
    | none => pure (Json.mkObj [
        ("ready_by_issue", Json.mkObj byIssue),
        ("ready", Json.mkObj (ready.map fun (path, units) => (path, Json.arr units.toArray))),
        ("feature_by_issue", Json.mkObj (owners.map fun (issue, paths) =>
          (issue, Json.str (feature (paths.headD ""))))),
        ("waiting", Json.mkObj ((owners.filter fun (issue, _) =>
          !byIssue.any (·.1 == issue)).map fun (issue, paths) =>
            (issue, texts ((waiting.lookup (paths.headD "")).getD []))))])
    | some path =>
      let some units := ready.lookup path | throw s!"{path} is not among the task documents"
      pure (Json.mkObj [
        ("ready", Json.arr units.toArray), ("waiting", texts ((waiting.lookup path).getD [])),
        ("ready_by_issue", Json.mkObj byIssue)])
  return ⟨nodes, edges.toList, result⟩

def dot (graph : Graph) : String :=
  let name (node : String) := (Json.str node).compress
  "digraph tasks {\n" ++ "\n".intercalate
    ((graph.nodes.map fun node => s!"  {name node};")
      ++ graph.edges.map fun (a, b) => s!"  {name a} -> {name b};") ++ "\n}\n"

def legacyId (line : String) : Option String :=
  match line.toList with
  | '-' :: ' ' :: '[' :: mark :: ']' :: ' ' :: rest =>
    match rest.dropWhile (· == '*') with
    | 'T' :: tail =>
      let digits := tail.takeWhile Char.isDigit
      let id := "T" ++ String.ofList digits
      if digits.isEmpty || !(mark == ' ' || mark == 'x' || mark == 'X') then none
      else match tail.dropWhile Char.isDigit with
        | [] => some id
        | c :: next =>
          if c.isLower then
            if (next.head?.map word).getD false then none else some (id.push c)
          else if word c then none
          else some id
    | _ => none
  | _ => none

def legacy (source : String) : List String := ((source.splitOn "\n").filterMap legacyId).eraseDups

def fields := ["state", "requirements", "evidence", "goals", "description", "acceptance"]

structure Split where
  target : String
  before : List Task
  legacy : List String
  after : List Task
  replaced : List String
  reviewed : List String

namespace Split

def known (s : Split) : List String := s.before.map (·.id) ++ s.legacy

def previous (s : Split) : List String :=
  if s.before.isEmpty then s.legacy else s.before.map (·.id)

def added (s : Split) : List Task := s.after.filter fun task => !s.known.contains task.id

def start (s : Split) : Nat := s.previous.idxOf (s.replaced.headD "")

def expected (s : Split) : List String :=
  s.previous.take s.start ++ s.added.map (·.id) ++ s.previous.drop (s.start + s.replaced.length)

def held (part whole : String) : Bool := part == "" || within part whole

def carried (s : Split) (id : String) : Bool :=
  s.before.isEmpty || match s.before.find? (·.id == id), s.added.getLast? with
    | some old, some final => held old.acceptance final.acceptance
    | none, _ => true
    | some _, none => false

def changed (s : Split) : Option String :=
  s.after.findSome? fun task => (s.before.find? (·.id == task.id)).bind fun old =>
    (fields.find? fun name => get old.body name != get task.body name).map fun name =>
      s!"{task.id} {name} changed; the split may change only order and references to the replaced unit."

def dropped (s : Split) : List String :=
  let incoming := (s.replaced.filterMap fun id => s.before.find? (·.id == id)).flatMap fun old =>
    (old.refs.filter fun ref => !s.replaced.contains ref.task).map (·.text)
  let retained := s.added.flatMap fun task => task.refs.map (·.text)
  ascending (incoming.filter fun ref => !retained.contains ref)

def checks (s : Split) : List (Bool × String) :=
  let list (items : List String) := ", ".intercalate items
  let after := s.after.map (·.id)
  let missing := s.replaced.filter fun id => !s.known.contains id
  let kept := s.replaced.filter after.contains
  let unreviewed := (s.added.map (·.id)).filter fun id => !s.reviewed.contains id
  let lost := s.known.filter fun id => !s.replaced.contains id && !after.contains id
  let head := Ordered.orderedHead (s.before.map fun task => (task.id, task.complete))
  [(missing.isEmpty, s!"{s.target} at HEAD has no {list missing}."),
   (kept.isEmpty, s!"{s.target} still holds the replaced {list kept}."),
   (!s.added.isEmpty, s!"{s.target} holds no replacement subtask."),
   (unreviewed.isEmpty, s!"{list unreviewed} are not in the reviewed decomposition.md."),
   (lost.isEmpty, s!"{s.target} lost the unreplaced {list lost}."),
   (s.changed.isNone, s.changed.getD ""),
   (s.replaced.eraseDups.length == s.replaced.length, "Replacement requires one nonempty ordered unit."),
   ((s.previous.drop s.start).take s.replaced.length == s.replaced,
     "Replaced tasks must form one contiguous ordered unit."),
   (after == s.expected && s.added.all (fun task => !task.complete),
     "Insert only unfinished replacements at the exact position of their parent."),
   (s.before.isEmpty || head.toOption == some s.replaced.head?,
     match head with
     | .error reason => reason
     | .ok _ => "Only the first unfinished unit may be decomposed."),
   (s.replaced.all s.carried,
     s!"The acceptance of {list (s.replaced.filter fun id => !s.carried id)} is not word for word in the last subtask {(s.added.getLast?.map (·.id)).getD ""}."),
   (s.dropped.isEmpty, s!"The subtasks drop the incoming prerequisites {list s.dropped}.")]

theorem exact {s : Split} (ok : refusal s.checks = none) :
    s.after.map (·.id)
      = s.previous.take s.start ++ s.added.map (·.id) ++ s.previous.drop (s.start + s.replaced.length)
    ∧ ∀ task ∈ s.added, task.complete = false := by
  have held := accepted ok (check := (s.after.map (·.id) == s.expected
    && s.added.all (fun task => !task.complete),
    "Insert only unfinished replacements at the exact position of their parent.")) (by simp [checks])
  simp only [Bool.and_eq_true, beq_iff_eq, List.all_eq_true, Bool.not_eq_true'] at held
  exact ⟨held.1, held.2⟩

theorem keeps {s : Split} (ok : refusal s.checks = none) :
    (s.previous.take s.start ++ s.previous.drop (s.start + s.replaced.length)).Sublist
      (s.after.map (·.id)) := by
  rw [(exact ok).1, List.append_assoc]
  exact (List.Sublist.refl _).append (List.sublist_append_right _ _)

theorem carries {s : Split} (ok : refusal s.checks = none) {id : String} (member : id ∈ s.replaced) :
    s.carried id = true := by
  have held := accepted ok (check := (s.replaced.all s.carried,
    s!"The acceptance of {", ".intercalate (s.replaced.filter fun id => !s.carried id)} is not word for word in the last subtask {(s.added.getLast?.map (·.id)).getD ""}.")) (by simp [checks])
  exact List.all_eq_true.mp held id member

theorem reviewed_only {s : Split} (ok : refusal s.checks = none) {task : Task}
    (member : task ∈ s.added) : s.reviewed.contains task.id = true := by
  have held := accepted ok (check := (((s.added.map (·.id)).filter fun id =>
    !s.reviewed.contains id).isEmpty,
    s!"{", ".intercalate ((s.added.map (·.id)).filter fun id => !s.reviewed.contains id)} are not in the reviewed decomposition.md.")) (by simp [checks])
  simp only [List.isEmpty_iff, List.filter_eq_nil_iff, List.mem_map, Bool.not_eq_true,
    Bool.not_eq_false', forall_exists_index, and_imp, forall_apply_eq_imp_iff₂] at held
  simpa using held task member

end Split

def replacement (target : String) (documents : List Document) (baseText : String)
    (base : Except String (Bool × List Task)) (replaced reviewed : List String) :
    Except String Json := do
  let texts (items : List String) := Json.arr (items.map Json.str).toArray
  let some document := documents.find? (·.path == target)
    | throw s!"The approved split does not change {target}."
  if replaced.isEmpty then
    unless blank baseText do
      throw s!"{target} exists; the decomposition of a whole work unit creates a new task list."
    let created := (← document.content).2
    let unreviewed := (created.map (·.id)).filter fun id => !reviewed.contains id
    if created.isEmpty || !unreviewed.isEmpty || created.any (·.complete) then
      throw s!"{target} must hold only unfinished subtasks of the reviewed decomposition.md; unreviewed: {if unreviewed.isEmpty then "none" else ", ".intercalate unreviewed}."
    return Json.mkObj [("replaces", texts []), ("replacements", texts (created.map (·.id)))]
  let before := (← base).2
  let split : Split :=
    ⟨target, before, if before.isEmpty then legacy baseText else [], (← document.content).2,
      replaced, reviewed⟩
  refuse split.checks
  let owner := (issues ((baseText.splitOn "\n").headD "")).head?
  for other in documents do
    for task in (← other.content).2 do
      for ref in task.refs do
        let bound := match ref.issue with
          | none => other.path == target
          | some issue => some issue == owner
        if bound && replaced.contains ref.task then
          throw s!"{other.path}:{task.id} still requires the replaced {ref.task}."
  return Json.mkObj [("replaces", texts replaced), ("replacements", texts (split.added.map (·.id)))]

partial def preorder (repository : String) (closed : Option String) (issue : Json) :
    Except String (List (String × Bool)) := do
  let url := text (get issue "url")
  let live := get issue "live" == .bool true
  let .str owner := get issue "repository"
    | throw s!"cannot read repository from html_url {url}"
  if owner.toLower != repository.toLower || get issue "pull" == .bool true then return []
  if let some parent := closed then
    if live then throw s!"{parent} is closed above unfinished {url}"
  if get issue "grouping" == .bool true then
    return (← (rows (get issue "children")).mapM
      (preorder repository (if live then closed else some url))).flatten
  unless (rows (get issue "children")).isEmpty do
    throw s!"Work unit {url} contains child issues"
  return [(url, !live)]

def issueHead (repository : String) (tree : Json) : Except String Json := do
  match ← Ordered.orderedHead (← preorder repository none tree) with
  | some url => return Json.str url
  | none => return Json.null

def run (cmd : String) (args : Array String) : IO String := do
  let out ← IO.Process.output { cmd, args }
  if out.exitCode != 0 then
    throw (IO.userError s!"{cmd} {" ".intercalate args.toList} exited {out.exitCode}: {out.stderr.trimAscii}")
  return out.stdout

def read (directory : System.FilePath) (sources : List (String × String)) (tree : Option Json) :
    IO Json := do
  let workflows := ((← IO.appPath).parent >>= (·.parent) >>= (·.parent) >>= (·.parent)
    >>= (·.parent)).getD "."
  let request := directory / "request.json"
  IO.FS.writeFile request (Json.mkObj (
    [("sources", Json.mkObj (sources.map fun (name, source) => (name, Json.str source)))]
    ++ (tree.toList.map fun value => ("tree", value)))).compress
  IO.ofExcept (Json.parse (← run "uv" #["run", "--locked", "--project", workflows.toString,
    "python", (workflows / "itree_records.py").toString, request.toString]))

def group (row : Json) : Group :=
  ⟨text (get row "unit"), (rows (get row "tasks")).map text, row⟩

def gather (readings documents : Json) : List Document :=
  (entries documents).map fun (path, document) =>
    let source := text (get document "source")
    ⟨path, (source.splitOn "\n").headD "", content path (get (get readings "documents") path),
      (rows (get document "units")).map group⟩

def answer (directory : System.FilePath) (data : Json) : IO Json := do
  let sources (documents : Json) := (entries documents).map fun (path, document) =>
    (path, text (get document "source"))
  if let .ok tree := data.getObjVal? "tree" then
    let readings ← read directory [] (some tree)
    return ← IO.ofExcept (issueHead (text (get data "repository")) (get readings "tree"))
  if let .ok request := data.getObjVal? "replacement" then
    let target := text (get request "target")
    let baseText := text (get (get request "base") target)
    let readings ← read directory (("", baseText) :: sources (get request "documents")) none
    return ← IO.ofExcept (replacement target (gather readings (get request "documents")) baseText
      (content target (get (get readings "documents") "")) ((rows (get request "replaced")).map text)
      ((rows (get request "reviewed")).map text))
  let readings ← read directory (sources (get data "documents")) none
  let target := match get data "target" with | .str path => some path | _ => none
  let graph ← IO.ofExcept (validate target (gather readings (get data "documents")))
  let output := text (get data "output")
  IO.FS.writeFile (directory / "tasks.dot") (dot graph)
  discard <| run "dot" #["-Tdot", "-o", output, (directory / "tasks.dot").toString]
  discard <| run "acyclic" #["-n", output]
  return graph.result

def main : List String → IO UInt32
  | [] => do
    let directory ← IO.FS.createTempDir
    try
      let data ← IO.ofExcept (Json.parse (← (← IO.getStdin).getLine))
      IO.println (← answer directory data).compress
      return 0
    catch error =>
      IO.eprintln error
      return 1
    finally
      IO.FS.removeDirAll directory
  | _ => do
    IO.eprintln "usage: flow tasks"
    return 2

end OpenMath.Tasks
