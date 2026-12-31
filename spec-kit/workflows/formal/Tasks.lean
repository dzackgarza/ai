import Std.Data.HashMap
import Std.Data.HashSet
import Ordered
import Wire

open Lean

namespace OpenMath.Tasks

open Wire

def wordy (c : Char) : Bool := c.isAlphanum || c == '_' || c.toNat > 127

structure TaskLine where
  lead : Nat
  mark : Char
  id : String

def bounded (rest : List Char) : Bool := rest.head?.all fun c => !wordy c

def taskLabel (chars : List Char) : Option String :=
  match chars with
  | 'T' :: more =>
    let digits := more.takeWhile Char.isDigit
    if digits.isEmpty then none else
    match more.drop digits.length with
    | letter :: beyond =>
      if letter.isLower && bounded beyond then some (String.ofList ('T' :: digits ++ [letter]))
      else if bounded (letter :: beyond) then some (String.ofList ('T' :: digits))
      else none
    | [] => some (String.ofList ('T' :: digits))
  | _ => none

def taskLine (line : String) : Option TaskLine :=
  let chars := line.toList
  let lead := (chars.takeWhile fun c => c == ' ' || c == '\t').length
  match chars.drop lead with
  | '-' :: ' ' :: '[' :: mark :: ']' :: ' ' :: rest =>
    if !(mark == ' ' || mark == 'x' || mark == 'X') then none
    else (taskLabel (rest.dropWhile (· == '*'))).map fun id => { lead, mark, id }
  | _ => none

def boxes (listing : String) : Except String (List (String × Bool)) := do
  let mut states : List (String × Bool) := []
  for line in listing.splitOn "\n" do
    if let some found := taskLine line then
      if (states.lookup found.id).isSome then throw s!"Duplicate task identity {found.id}"
      states := states ++ [(found.id, found.mark != ' ')]
  return states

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

/-- The first word after `Agent: ` in a line of an approved plan: `frontier`,
`weaker`, `open-standard` or `open-high`. -/
def agentNamed (line : String) : Option String :=
  match line.splitOn "Agent: " with
  | _ :: rest :: _ =>
    let name := String.ofList (rest.toList.takeWhile fun c => c.isAlpha || c == '-')
    if name.isEmpty then none else some name
  | _ => none

/-- The planner marks a task `open-standard` or `open-high` when its record
holds the finished statement and the check of it, so that an open agent can
write it with no knowledge of its neighbours. -/
def openAgent (name : String) : Bool := name == "open-standard" || name == "open-high"

def standsApart (line : String) : Bool := (agentNamed line).any openAgent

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
  apart := standsApart (text (get row "description"))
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

inductive Publication where
  | published
  | «open»
  | absent
  deriving BEq, DecidableEq, Repr

def home (issue : String) : String := ((issue.splitOn "#").headD "").toLower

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
    let (wrapped, tasks) ← document.content
    unless wrapped && !tasks.isEmpty do
      throw s!"{document.path} requires itree v1 task records. Return it to planning."
    match issues document.title with
    | [] => pure ()
    | [issue] => owners := place owners issue document.path
    | _ => throw s!"{document.path} names multiple owning issues"
    let head ← Ordered.laneHead (tasks.map fun task =>
      ⟨s!"{document.path}:{task.id}", task.complete, task.apart⟩)
    heads := heads ++ [(document.path, head)]
    unless document.units.flatMap (·.tasks) == tasks.map (·.id) do
      throw s!"{document.path} unit membership differs from the itree records"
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

def box (line : String) : Option (String × Bool) :=
  (legacyId line).map fun id => (id, ['x', 'X'].contains ((line.toList.drop 3).headD ' '))

structure Listing where
  issues : List String
  boxes : List (String × Bool)

def listing (source : String) : Listing :=
  let lines := source.splitOn "\n"
  ⟨issues (lines.headD ""), lines.filterMap box⟩

def names (issue : String) (list : Listing) : Bool := list.issues.contains issue.toLower

def boxed (list : Listing) (task : String) : Option Bool := list.boxes.lookup task

def publication (lists : List Listing) (issue task : String) : Publication :=
  match (lists.filter (names issue)).findSome? (boxed · task) with
  | some true => .published
  | some false => .«open»
  | none => .absent

theorem publication_published {lists : List Listing} {issue task : String}
    (ok : publication lists issue task = .published) :
    ∃ list ∈ lists, names issue list = true ∧ boxed list task = some true := by
  unfold publication at ok
  split at ok
  · rename_i found
    obtain ⟨list, member, holds⟩ := List.exists_of_findSome?_eq_some found
    simp only [List.mem_filter] at member
    exact ⟨list, member.1, member.2, holds⟩
  · cases ok
  · cases ok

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
  let rows : List Ordered.Row := s.before.map fun task => ⟨task.id, task.complete, task.apart⟩
  let head := Ordered.laneHead rows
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

/-- The first unfinished unit. An issue may close at any time (declined, absorbed, already done),
so a closed unit after an open one is no defect of the tree, unlike a checked task in a task list. -/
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

def mirror (repository : String) : IO String := do
  let path := s!"{← mirrors}/{repository}.git"
  if ← System.FilePath.isDir path then
    let branch := (← git path ["symbolic-ref", "HEAD"]).trimAscii.toString
    discard <| git path ["fetch", "-q", "origin", s!"+{branch}:{branch}"]
    return path
  match (System.FilePath.mk path).parent with
  | some parent => IO.FS.createDirAll parent
  | none => pure ()
  discard <| git "." ["clone", "-q", "--bare", "--single-branch", "--filter=blob:none",
    s!"https://github.com/{repository}.git", path]
  return path

def listsAt (path commit : String) : IO (List Listing) := do
  let paths := ((← git path ["ls-tree", "-r", "--name-only", commit, "--", "specs"]).splitOn "\n").filter
    fun name => match name.splitOn "/" with | ["specs", _, "tasks.md"] => true | _ => false
  paths.mapM fun name => return listing (← git path ["cat-file", "blob", s!"{commit}:{name}"])

def pinned : String := "refs/speckit/published"

def listsOf (repository : String) : IO (List Listing) := do
  let path := s!"{← mirrors}/{repository}.git"
  match ← (mirror repository).toBaseIO with
  | .ok _ =>
    let head := (← git path ["rev-parse", "HEAD"]).trimAscii.toString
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
  (documents.flatMap fun document => match document.content with
    | .ok (_, tasks) => (tasks.filter (!·.complete)).flatMap fun task => task.refs.filterMap fun ref =>
      ref.issue.bind fun issue => if away repository issue then some (issue, ref.task) else none
    | .error _ => []).eraseDups

def published (repository : String) (documents : List Document) : IO (List (String × Publication)) := do
  let refs := wanted repository documents
  let mut table := []
  for name in (refs.map (home ·.1)).eraseDups do
    let lists ← listsOf name
    for (issue, task) in refs.filter (home ·.1 == name) do
      table := table ++ [(s!"{issue}:{task}", publication lists issue task)]
  return table

def read (directory : System.FilePath) (sources : List (String × Json)) (tree : Option Json) :
    IO Json := do
  let workflows := ((← IO.appPath).parent >>= (·.parent) >>= (·.parent) >>= (·.parent)
    >>= (·.parent)).getD "."
  let request := directory / "request.json"
  IO.FS.writeFile request (Json.mkObj (
    [("sources", Json.mkObj sources)]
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
    (path, if get document "plan" == .null then get document "source" else document)
  if let .ok tree := data.getObjVal? "tree" then
    let readings ← read directory [] (some tree)
    return ← IO.ofExcept (issueHead (text (get data "repository")) (get readings "tree"))
  if let .ok request := data.getObjVal? "replacement" then
    let target := text (get request "target")
    let baseText := text (get (get request "base") target)
    let readings ← read directory (("", .str baseText) :: sources (get request "documents")) none
    return ← IO.ofExcept (replacement target (gather readings (get request "documents")) baseText
      (content target (get (get readings "documents") "")) ((rows (get request "replaced")).map text)
      ((rows (get request "reviewed")).map text))
  let readings ← read directory (sources (get data "documents")) none
  let target := match get data "target" with | .str path => some path | _ => none
  let documents := gather readings (get data "documents")
  let repository := match get data "repository" with | .str name => name | _ => ""
  let table ← published repository documents
  let graph ← IO.ofExcept (validate target documents repository table)
  let output := text (get data "output")
  IO.FS.writeFile output (dot graph)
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
