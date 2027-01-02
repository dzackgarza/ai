import Std.Data.HashMap
import Std.Data.HashSet
import Ordered
import PlanCheckout
import Wire

open Lean

namespace OpenMath.Tasks

open Wire

/-- Review covers all proposed plan files, including changed dependencies in other features. -/
structure Division where
  outcome : String
  tasks : List String
  plans : Json
  original_acceptance : String
  evidence : String
  deriving FromJson

def Division.parse (raw : Json) : Except String Division := do
  unless Plan.exactFields raw ["outcome","tasks","plans","original_acceptance","evidence"] [] do
    throw "Expected a division with outcome, tasks, plans, original_acceptance and evidence"
  let d : Division ← fromJson? raw
  let proposed ← d.plans.getObj?
  if blank d.original_acceptance || blank d.evidence then throw "Give the original acceptance and evidence"
  if d.outcome == "planning_flaw" then
    unless proposed.isEmpty && d.tasks.isEmpty do throw "A planning flaw proposes no tasks"
    return d
  unless d.outcome == "decomposed" && !proposed.isEmpty && !d.tasks.isEmpty &&
      d.tasks.all Plan.taskId && d.tasks.eraseDups == d.tasks do
    throw "A decomposition needs ordered distinct replacement IDs and their plans"
  for (path, value) in proposed.toList do
    let p ← Plan.parseText value.compress
    unless path == s!"specs/{p.feature}/plan.json" do throw s!"Invalid proposed plan path {path}"
  return d

def Division.agrees (d : Division) (staged : Json) (ids : List String) : Bool :=
  d.outcome == "decomposed" && d.plans == staged && d.tasks == ids

theorem Division.reviewed_plans {d : Division} {staged : Json} {ids : List String}
    (h : d.agrees staged ids = true) : (d.plans == staged) = true ∧ d.tasks = ids := by
  simp only [Division.agrees, Bool.and_eq_true, beq_iff_eq (a := d.tasks)] at h
  exact ⟨h.1.2, h.2⟩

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
  apart : Bool
  body : Json

def openAgent (name : String) : Bool := name == "open-standard" || name == "open-high"

structure Group where
  name : String
  tasks : List String
  raw : Json

structure Document where
  path : String
  issue : Option String
  tasks : List Task
  units : List Group

structure Record where
  key : String
  path : String
  task : Task
  group : String

def task (t : Plan.TaskDef) (i : Nat) (complete apart : Bool) : Task where
  id := t.id
  order := i
  complete := complete
  refs := t.prerequisites.map fun ref => match ref with
    | .localTask id => ⟨id, none, Plan.formatPrereq ref⟩
    | .crossRepo dep => ⟨dep.task, some dep.issue.toLower, Plan.formatPrereq ref⟩
  acceptance := t.acceptance
  apart := apart
  body := (Plan.taskJson t).mergeObj (Json.mkObj [("complete", .bool complete)])

def document (path : String) (row : Json) : Except String Document := do
  let p ← fromJson? (α := Plan.PlanDocument) (get row "plan")
  Plan.validate p
  unless (path.splitOn "/").reverse.take 3 == ["plan.json", p.feature, "specs"] do
    throw s!"{path} does not match plan feature {p.feature}"
  let done ← row.getObjValAs? (List String) "completed"
  unless done.all (fun id => p.tasks.any (·.id == id)) do
    throw s!"Unknown completed task in {path}"
  let tasks := p.orderedTasks.zipIdx.map fun (t, i) =>
    task t i (done.contains t.id) ((p.agentFor t.id).any openAgent)
  return ⟨path, p.issue.map String.toLower, tasks, p.units.map fun u => ⟨u.id, u.task_ids, u.binding⟩⟩

inductive Publication where
  | published
  | «open»
  | absent
  deriving BEq, DecidableEq, Repr

def home (issue : String) : String := ((issue.splitOn "#").headD "").toLower

def ascending (items : List String) : List String :=
  items.eraseDups.mergeSort fun a b => !decide (b < a)

def blockers (edges : List (String × String)) (complete : String → Bool) (members : List String) :
    List String :=
  ascending (members.flatMap fun node =>
    ((edges.filter fun edge => edge.2 == node).map Prod.fst).filter fun dependency =>
      !members.contains dependency && !complete dependency)

def leads (head : Option String) (members : List String) : Bool :=
  head.isSome && members.head? == head

/-- An unfinished commit of open agents' tasks. -/
def free (standing : String → Bool) (members : List String) : Bool :=
  !members.isEmpty && members.all standing

/-- The unit that has the next turn comes first, then the open agents' units in
the order of the list. -/
def due (head : Option String) (standing : String → Bool) (units : List (List String × Group)) :
    List (List String × Group) :=
  units.filter (leads head ·.1) ++ units.filter fun unit => !leads head unit.1 && free standing unit.1

def offered (head : Option String) (standing : String → Bool) (edges : List (String × String))
    (complete : String → Bool) (units : List (List String × Group)) : List (List String × Group) :=
  (due head standing units).filter fun unit => (blockers edges complete unit.1).isEmpty

theorem offered_exact {head : Option String} {standing : String → Bool} {edges : List (String × String)}
    {complete : String → Bool} {units : List (List String × Group)} {unit : List String × Group} :
    unit ∈ offered head standing edges complete units ↔
      unit ∈ units ∧ blockers edges complete unit.1 = [] ∧
        ((head.isSome = true ∧ unit.1.head? = head) ∨
          (unit.1 ≠ [] ∧ ∀ task ∈ unit.1, standing task = true)) := by
  have turn : leads head unit.1 = true ↔ head.isSome = true ∧ unit.1.head? = head := by
    simp [leads]
  have alone : free standing unit.1 = true ↔ unit.1 ≠ [] ∧ ∀ task ∈ unit.1, standing task = true := by
    simp [free]
  simp only [offered, due, List.mem_filter, List.mem_append, List.isEmpty_iff, Bool.and_eq_true,
    Bool.not_eq_true', ← turn, ← alone]
  cases leads head unit.1 <;> cases free standing unit.1 <;> simp [and_comm]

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

def away (repository issue : String) : Bool := !repository.isEmpty && home issue != repository.toLower

def absentNote : String := " (no task list on main there has it)"

def validate (target : Option String) (documents : List Document) (repository : String := "")
    (table : List (String × Publication) := []) : Except String Graph := do
  let mut owners : List (String × List String) := []
  let mut records : Array Record := #[]
  let mut index : Std.HashMap String Record := {}
  let mut heads : List (String × Option String) := []
  for document in documents do
    let tasks := document.tasks
    if let some issue := document.issue then owners := place owners issue document.path
    let head ← Ordered.laneHead (tasks.map fun task =>
      ⟨s!"{document.path}:{task.id}", task.complete, task.apart⟩)
    heads := heads ++ [(document.path, head)]
    unless document.units.flatMap (·.tasks) == tasks.map (·.id) do
      throw s!"{document.path} unit membership differs from the plan"
    for unit in document.units do
      let members := tasks.filter fun task => unit.tasks.contains task.id
      if members.any fun task => some task.complete != members.head?.map (·.complete) then
        throw s!"Partially completed {label document.path unit}"
      if members.any fun task => some task.apart != members.head?.map (·.apart) then
        throw (s!"{label document.path unit} mixes tasks for open agents with other tasks. "
          ++ "Only the open agents' tasks may land outside the written order, so one commit cannot hold both.")
      for task in members do
        let record : Record :=
          ⟨s!"{document.path}:{task.id}", document.path, task, label document.path unit⟩
        records := records.push record
        index := index.insert record.key record
  let mut edges : Array (String × String) := #[]
  let mut seen : Std.HashSet (String × String) := {}
  let mut between : Array (String × String) := #[]
  let mut outside : Array String := #[]
  for record in records do
    for ref in record.task.refs do
      let mut provider := record.path
      if let some issue := ref.issue then
        let found := (owners.lookup issue).getD []
        let key := s!"{issue}:{ref.task}"
        if found.isEmpty && away repository issue then
          if record.task.complete then continue
          if (table.lookup key).isSome then
            if seen.contains (key, record.key) then
              throw s!"{record.key} repeats prerequisite {key}"
            seen := seen.insert (key, record.key)
            unless outside.contains key do outside := outside.push key
            edges := edges.push (key, record.key)
            continue
        match found with
        | [path] => provider := path
        | _ => throw s!"{record.key} requires {key}, found {found.length} local providers {quoted found}"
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
  let nodes := records.toList.map (·.key) ++ outside.toList
  let groups (pairs : List (String × String)) := (pairs.flatMap fun (a, b) => [a, b]).eraseDups
  sorted "Task" nodes edges.toList
  sorted "Commit unit" (groups between.toList) between.toList
  let sequence := documents.flatMap fun document =>
    let apart (unit : Group) := unit.tasks.any fun id =>
      (index[s!"{document.path}:{id}"]?).any (·.task.apart)
    let order := (document.units.filter fun unit => !apart unit).map (label document.path)
    order.zip (order.drop 1)
  let execution := between.toList ++ sequence
  sorted "Execution order" (groups execution) execution
  let complete (key : String) : Bool := match index[key]? with
    | some record => record.task.complete
    | none => table.lookup key == some .published
  let named (key : String) : String :=
    if table.lookup key == some .absent then key ++ absentNote else key
  let standing (key : String) : Bool :=
    (index[key]?).any fun record => record.task.apart && !record.task.complete
  let mut ready : List (String × List Json) := []
  let mut waiting : List (String × List String) := []
  for document in documents do
    let head := ((heads.lookup document.path).getD none)
    let units := document.units.map fun unit =>
      (unit.tasks.map fun id => s!"{document.path}:{id}", unit)
    ready := ready ++ [(document.path, (offered head standing edges.toList complete units).map (·.2.raw))]
    waiting := waiting ++ [(document.path, ((due head standing units).filter fun unit =>
        !(blockers edges.toList complete unit.1).isEmpty).map fun unit =>
      s!"{label document.path unit.2} requires "
        ++ ", ".intercalate ((blockers edges.toList complete unit.1).map named))]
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

structure Listing where
  issue : Option String
  states : List (String × Bool)

def names (issue : String) (list : Listing) : Bool := list.issue == some issue.toLower

def stateOf (list : Listing) (task : String) : Option Bool := list.states.lookup task

def publication (lists : List Listing) (issue task : String) : Publication :=
  match (lists.filter (names issue)).findSome? (stateOf · task) with
  | some true => .published
  | some false => .«open»
  | none => .absent

theorem publication_published {lists : List Listing} {issue task : String}
    (ok : publication lists issue task = .published) :
    ∃ list ∈ lists, names issue list = true ∧ stateOf list task = some true := by
  unfold publication at ok
  split at ok
  · rename_i found
    obtain ⟨list, member, holds⟩ := List.exists_of_findSome?_eq_some found
    simp only [List.mem_filter] at member
    exact ⟨list, member.1, member.2, holds⟩
  · cases ok
  · cases ok

def fields := ["complete", "requirements", "expected_evidence", "description", "acceptance", "token_budget", "checks", "artifacts"]

structure Split where
  target : String
  before : List Task
  after : List Task
  replaced : List String
  reviewed : List String

namespace Split

def known (s : Split) : List String := s.before.map (·.id)

def previous (s : Split) : List String :=
  s.known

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
  let rows : List Ordered.Row := s.before.map fun task => ⟨task.id, task.complete, task.apart⟩
  let head := Ordered.laneHead rows
  [(missing.isEmpty, s!"{s.target} at HEAD has no {list missing}."),
   (kept.isEmpty, s!"{s.target} still holds the replaced {list kept}."),
   (!s.added.isEmpty, s!"{s.target} holds no replacement subtask."),
   (unreviewed.isEmpty, s!"{list unreviewed} are not in the reviewed decomposition.json."),
   (lost.isEmpty, s!"{s.target} lost the unreplaced {list lost}."),
   (s.changed.isNone, s.changed.getD ""),
   (s.replaced.eraseDups.length == s.replaced.length, "Replacement requires one nonempty ordered unit."),
   ((s.previous.drop s.start).take s.replaced.length == s.replaced,
     "Replaced tasks must form one contiguous ordered unit."),
   (after == s.expected && s.added.all (fun task => !task.complete),
     "Insert only unfinished replacements at the exact position of their parent."),
   (s.before.isEmpty || head.toOption == some s.replaced.head?
      || (head.toOption.isSome && free (Ordered.standing rows) s.replaced),
     match head with
     | .error reason => reason
     | .ok _ => "Only the first unfinished unit, or an unfinished unit for open agents, may be decomposed."),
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
    s!"{", ".intercalate ((s.added.map (·.id)).filter fun id => !s.reviewed.contains id)} are not in the reviewed decomposition.json.")) (by simp [checks])
  simp only [List.isEmpty_iff, List.filter_eq_nil_iff, List.mem_map, Bool.not_eq_true,
    Bool.not_eq_false', forall_exists_index, and_imp, forall_apply_eq_imp_iff₂] at held
  simpa using held task member

end Split

def replacement (target : String) (documents : List Document) (base : Option Document)
    (replaced reviewed : List String) :
    Except String Json := do
  let texts (items : List String) := Json.arr (items.map Json.str).toArray
  let some document := documents.find? (·.path == target)
    | throw s!"The approved split does not change {target}."
  if replaced.isEmpty then
    if base.isSome then
      throw s!"{target} exists; the decomposition of a whole work unit creates a new task list."
    let created := document.tasks
    let unreviewed := (created.map (·.id)).filter fun id => !reviewed.contains id
    if created.isEmpty || !unreviewed.isEmpty || created.any (·.complete) then
      throw s!"{target} must hold only unfinished subtasks of the reviewed decomposition.json; unreviewed: {if unreviewed.isEmpty then "none" else ", ".intercalate unreviewed}."
    return Json.mkObj [("replaces", texts []), ("replacements", texts (created.map (·.id)))]
  let some prior := base | throw s!"No committed plan for {target}."
  let split : Split :=
    ⟨target, prior.tasks, document.tasks,
      replaced, reviewed⟩
  refuse split.checks
  let owner := prior.issue
  for other in documents do
    for task in other.tasks do
      for ref in task.refs do
        let bound := match ref.issue with
          | none => other.path == target
          | some issue => some issue == owner
        if bound && replaced.contains ref.task then
          throw s!"{other.path}:{task.id} still requires the replaced {ref.task}."
  return Json.mkObj [("replaces", texts replaced), ("replacements", texts (split.added.map (·.id)))]

partial def preorder (repository : String) (closed : Option String) (issue : Json) :
    Except String (List (String × Bool)) := do
  let row := get issue "issue"
  let url ← row.getObjValAs? String "html_url"
  let ["https:", "", "github.com", org, repo, kind, number] := url.splitOn "/"
    | throw s!"Invalid GitHub issue URL {url}"
  let owner := org ++ "/" ++ repo
  unless ["issues", "pull"].contains kind && Plan.issueRef (owner ++ "#" ++ number) do
    throw s!"Invalid GitHub issue URL {url}"
  if owner.toLower != repository.toLower || kind == "pull" || get row "pull_request" != .null then return []
  let state ← row.getObjValAs? String "state"
  unless ["open", "closed"].contains state do throw s!"Unknown issue state for {url}"
  let live := state == "open"
  let title := (← row.getObjValAs? String "title").toLower
  let grouping := ["ledger:", "roadmap:", "phase:", "backlog"].any (title.startsWith ·) ||
    (title.startsWith "milestone:" && title.length > 10)
  let children ← issue.getObjValAs? (List Json) "children"
  if let some parent := closed then
    if live then throw s!"{parent} is closed above unfinished {url}"
  if grouping then
    return (← children.mapM
      (preorder repository (if live then closed else some url))).flatten
  unless children.isEmpty do
    throw s!"Work unit {url} contains child issues"
  return [(url, !live)]

/-- The first unfinished unit. An issue may close at any time (declined, absorbed, already done),
so a closed unit after an open one is no defect of the tree. -/
def issueHead (repository : String) (tree : Json) : Except String Json := do
  match ← Ordered.orderedHead ((← preorder repository none tree).filter fun unit => !unit.2) with
  | some url => return Json.str url
  | none => return Json.null

/-- What a failed program said. A program such as itree prints its diagnostics to stdout. -/
def diagnostic (out : IO.Process.Output) : String :=
  let parts := [out.stderr, out.stdout].map (·.trimAscii.toString) |>.filter (· != "")
  if parts.isEmpty then "it printed no diagnostic" else "\n".intercalate parts

def run (cmd : String) (args : Array String) : IO String := do
  let out ← IO.Process.output { cmd, args }
  if out.exitCode != 0 then
    throw (IO.userError s!"{cmd} {" ".intercalate args.toList} exited {out.exitCode}: {diagnostic out}")
  return out.stdout

def git (directory : String) (args : List String) : IO String := do
  let out ← IO.Process.output { cmd := "git", args := args.toArray, cwd := some directory, stdin := .null }
  if out.exitCode != 0 then throw (IO.userError out.stderr.trimAscii.toString)
  return out.stdout

def mirrors : IO String := do
  match ← IO.getEnv "SPECKIT_MIRRORS" with
  | some directory => if directory.isEmpty then fallback else pure directory
  | none => fallback
where fallback : IO String := do return s!"{(← IO.getEnv "HOME").getD ""}/.local/share/speckit-allocate"

def featuresAt (path commit : String) : IO (List String) := do
  let files ← Plan.git path ["ls-tree", "-rz", "--name-only", commit, "--", "specs"]
  return (files.splitOn "\x00").filterMap fun name => match name.splitOn "/" with
    | ["specs", feature, "plan.json"] => some feature
    | _ => none

/-- A receipt reads the task contract at its original commit. Materialize those
    plan versions while online so reads of the published revision stay local. -/
def fetchPlans (path head : String) : IO Unit := do
  let files := (← featuresAt path head).map fun feature => s!"specs/{feature}/plan.json"
  let objects ← Plan.git path (["--literal-pathspecs", "rev-list", "--objects", "--full-history",
    "--missing=print", "--no-object-names", head, "--", Plan.baselinePath] ++ files)
  let missing := ((objects.splitOn "\n").filterMap fun line =>
    if line.startsWith "?" then some (line.drop 1).toString else none).toArray
  unless missing.all Plan.isSha do throw (IO.userError "Invalid missing Git object name")
  for i in [:missing.size:256] do
    discard <| git path (["-c", "fetch.negotiationAlgorithm=noop", "fetch", "-q", "--no-tags",
      "--no-write-fetch-head", "--filter=blob:none", "origin"] ++ (missing.extract i (i+256)).toList)

def mirror (repository : String) : IO (String × String) := do
  let path := s!"{← mirrors}/{repository}.git"
  if ← System.FilePath.isDir path then
    let branch := (← git path ["symbolic-ref", "HEAD"]).trimAscii.toString
    discard <| git path ["fetch", "-q", "origin", s!"+{branch}:{branch}"]
  else
    if let some parent := (System.FilePath.mk path).parent then IO.FS.createDirAll parent
    discard <| git "." ["clone", "-q", "--bare", "--single-branch", "--filter=blob:none",
      s!"https://github.com/{repository}.git", path]
  let head ← Plan.rev path
  fetchPlans path head
  return (path, head)

def plansAt (path commit : String) : IO (List Plan.PlanDocument × Plan.Receipts) := do
  let features ← featuresAt path commit
  let plans ← features.mapM (Plan.document path commit)
  let (receipts, _) ← Plan.receipts path commit plans
  return (plans, receipts)

def listsAt (path commit : String) : IO (List Listing) := do
  let (plans, receipts) ← plansAt path commit
  return plans.map fun p =>
    ⟨p.issue.map String.toLower, p.tasks.map fun t => (t.id, receipts.contains (p.feature,t.id))⟩

def pinned : String := "refs/speckit/published"

def listsOf (repository : String) : IO (List Listing) := do
  let path := s!"{← mirrors}/{repository}.git"
  match ← (mirror repository).toBaseIO with
  | .ok (path, head) =>
    let lists ← listsAt path head
    discard <| git path ["update-ref", pinned, head]
    let time := (← IO.Process.output { cmd := "date", args := #["-u", "+%Y-%m-%dT%H:%M:%SZ"] }).stdout.trimAscii.toString
    IO.FS.writeFile s!"{path}/published-at" (time ++ "\n")
    return lists
  | .error problem =>
    unless ← System.FilePath.isDir path do throw problem
    let some commit := (← (git path ["rev-parse", "--verify", "-q", pinned]).toBaseIO).toOption
      | throw problem
    let time := ((← (IO.FS.readFile s!"{path}/published-at").toBaseIO).toOption.getD "").trimAscii.toString
    IO.eprintln s!"{repository}: fetch failed ({((toString problem).splitOn "\n").headD ""}); using the task lists read at {time}"
    listsAt path commit.trimAscii.toString

def wanted (repository : String) (documents : List Document) : List (String × String) :=
  (documents.flatMap fun document => (document.tasks.filter (!·.complete)).flatMap fun task =>
    task.refs.filterMap fun ref =>
      ref.issue.bind fun issue => if away repository issue then some (issue, ref.task) else none).eraseDups

def published (repository : String) (documents : List Document) : IO (List (String × Publication)) := do
  let refs := wanted repository documents
  let mut table := []
  for name in (refs.map (home ·.1)).eraseDups do
    let lists ← listsOf name
    for (issue, task) in refs.filter (home ·.1 == name) do
      table := table ++ [(s!"{issue}:{task}", publication lists issue task)]
  return table

def gather (documents : Json) : Except String (List Document) := do
  let _ ← documents.getObj?
  (entries documents).mapM fun (path, row) => document path row

def answer (data : Json) : IO Json := do
  if let .ok tree := data.getObjVal? "tree" then
    return ← IO.ofExcept (issueHead (text (get data "repository")) tree)
  if let .ok request := data.getObjVal? "replacement" then
    let target ← IO.ofExcept (request.getObjValAs? String "target")
    let prior := get (get request "base") target
    let base ← if prior == .null then pure none else some <$> IO.ofExcept (document target prior)
    let documents ← IO.ofExcept (gather (get request "documents"))
    return ← IO.ofExcept (replacement target documents base
      (← IO.ofExcept (request.getObjValAs? (List String) "replaced"))
      (← IO.ofExcept (request.getObjValAs? (List String) "reviewed")))
  let target := match get data "target" with | .str path => some path | _ => none
  let documents ← IO.ofExcept (gather (get data "documents"))
  let repository := match get data "repository" with | .str name => name | _ => ""
  let table ← published repository documents
  let graph ← IO.ofExcept (validate target documents repository table)
  let output := text (get data "output")
  IO.FS.writeFile output (dot graph)
  discard <| run "acyclic" #["-n", output]
  return graph.result

def main : List String → IO UInt32
  | [] => do
    try
      let data ← IO.ofExcept (Json.parse (← (← IO.getStdin).getLine))
      IO.println (← answer data).compress
      return 0
    catch error =>
      IO.eprintln error
      return 1
  | _ => do
    IO.eprintln "usage: flow tasks"
    return 2

end OpenMath.Tasks
