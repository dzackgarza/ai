import PlanIndex

open Lean OpenMath.Wire
namespace OpenMath.Plan

private def patternChar (chars : List Char) (c : Char) : Bool :=
  match chars with
  | a :: '-' :: b :: rest => (a ≤ c && c ≤ b) || patternChar rest c
  | a :: rest => a == c || patternChar rest c
  | [] => false

/-- Match one path component. A star consumes any number of characters in that component. -/
private def glob : Nat → List Char → List Char → Bool
  | 0, _, _ => false
  | _+1, [], xs => xs.isEmpty
  | n+1, '*' :: rest, xs => glob n rest xs ||
      (!xs.isEmpty && glob n ('*' :: rest) (xs.drop 1))
  | n+1, '?' :: rest, _ :: xs => glob n rest xs
  | n+1, '[' :: rest, x :: xs =>
    let chars := rest.takeWhile (· != ']')
    let neg := chars.head? == some '!'
    if chars.length == rest.length then x == '[' && glob n rest xs
    else (patternChar (if neg then chars.drop 1 else chars) x != neg) &&
      glob n (rest.drop (chars.length + 1)) xs
  | n+1, p :: rest, x :: xs => p == x && glob n rest xs
  | _+1, _, [] => false

def matchesPath (path raw : String) : Bool :=
  let pattern := ((raw.dropPrefix ":(glob)").dropSuffix "/").toString
  let parts := (pattern.splitOn "/").reverse
  let actual := (path.splitOn "/").reverse
  pattern != "" && (pattern == path || path.startsWith (pattern ++ "/") ||
    (parts.length ≤ actual.length && (parts.zip actual).all fun (p,x) =>
      glob (p.length + x.length + 1) p.toList x.toList))

private def inspectUnit (s : Snapshot) (row : Json) : Json :=
  let tasks := (texts row "tasks").filterMap fun id => s.plan.tasks.find? (·.id == id)
  let m := s.plan.milestones.find? (·.id == field row "milestone")
  row.mergeObj <| Json.mkObj [("contract",toJson (tasks.map taskJson)),
    ("formalization_search",toJson (s.plan.search.forTasks (texts row "tasks"))),
    ("acceptance_cmd",toJson (m.map (·.acceptance_cmd)))]

private def sortedNames (xs : List String) := xs.eraseDups.mergeSort (· ≤ ·)

def committedFeatures (root : Root) (head : String) : IO (List String) := do
  let files ← git root ["ls-tree","-rz","--name-only",head,"--","specs"]
  return (files.splitOn "\x00").filterMap fun file =>
    match file.splitOn "/" with
    | ["specs",f,"plan.json"] => some f
    | _ => none

def committedPlans (root : Root) (head : String) : IO (List PlanDocument) := do
  (← committedFeatures root head).mapM (document root head)

def nextWork (name : String) : IO Json := do
  let root : Root := ← rev "." "--show-toplevel"
  let head ← rev root
  let plans ← committedPlans root head
  let features := plans.map (·.feature)
  let selected := ((name.dropSuffix "/plan.json").dropSuffix "/").toString
  if name != "" && !features.any (fun f => "specs/" ++ f == selected) then
    throw (IO.userError s!"No committed plan for {name}")
  if features.isEmpty then throw (IO.userError "No committed feature plans")
  let snapshots := plans.map fun p => Snapshot.mk "" head p
  let index := providers snapshots
  let (proofs, ambiguous) ← receipts root head plans selected
  let status ← git root ["--no-optional-locks","status","--porcelain=v1","-z","--no-renames",
    "--untracked-files=all"]
  let changes := (status.splitOn "\x00").filter (· != "")
  let dirty := changes.map fun line => (line.drop 3).toString
  let mut owners : Std.HashMap String (List (String × String)) := {}
  let mut results := #[]
  for s in snapshots do
    let p := s.plan
    let path := "specs/" ++ p.feature
    if selected != "" && path != selected then continue
    if dirty.contains (path ++ "/plan.json") then
      throw (IO.userError s!"{path}/plan.json differs from HEAD. Inspect the plan diff first.")
    let done := (entries (stateMap proofs p)).map fun (id,r) => (id,get r "commit")
    let completed := done.map Prod.fst
    let mut ready := #[]
    let mut touched := #[]
    let mut blocked := []
    for u in p.units do
      let remaining := u.task_ids.filter (!completed.contains ·)
      if remaining.isEmpty then continue
      let unmet := (dependencies s u remaining).filterMap fun dep => do
        let met := (resolve index s.owner dep).any fun ((_,f),id) => proofs.contains (f,id)
        guard (!met)
        return formatPrereq dep
      let gaps := (p.search.gaps u.paths remaining completed).map ("search record of " ++ ·)
      let missing := sortedNames (unmet ++ gaps)
      let edits := sortedNames (dirty.filter fun f => u.paths.any (matchesPath f))
      let row := Json.mkObj [("unit",.str u.id),("tasks",toJson remaining),("paths",toJson u.paths),
        ("milestone",.str u.milestone_id),("unmet",toJson missing),("edits",toJson edits)]
      if !edits.isEmpty then
        for f in edits do owners := owners.insert f (owners.getD f [] ++ [(path,u.id)])
        touched := touched.push row
      if missing.isEmpty then ready := ready.push row
      else blocked := (u.id,toJson missing) :: blocked
    let extra := if touched.any (fun r => (texts r "unmet").isEmpty) then [] else ready.toList.take 1
    let inspectRows := (touched.toList ++ extra).map (inspectUnit s)
    results := results.push (Json.mkObj [("feature",.str path), ("workflow",.str p.workflow),
      ("total",toJson p.tasks.length), ("task_commits",Json.mkObj done), ("inspect",toJson inspectRows),
      ("ready",toJson (ready.map (field · "unit"))), ("blocked",Json.mkObj blocked)])
  let shared := owners.toList.filterMap fun (file,units) =>
    if units.length > 1 then some (file,toJson units) else none
  return Json.mkObj [("root",.str root.toString), ("head",.str head),
    ("shallow",.bool ((← rev root "--is-shallow-repository") == "true")), ("features",.arr results),
    ("unassigned_commits",toJson ambiguous), ("changes",toJson changes), ("shared_paths",Json.mkObj shared),
    ("unmatched_paths",toJson (sortedNames (dirty.filter (!owners.contains ·))))]

end OpenMath.Plan
