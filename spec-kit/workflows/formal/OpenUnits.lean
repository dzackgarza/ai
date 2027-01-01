import PlanCheckout

open Lean OpenMath.Wire OpenMath.Plan

namespace OpenMath.OpenUnits

def openAgent (agent : String) := ["open-standard","open-high"].contains agent

def key (s : Snapshot) (task : String) := (s.plan.feature.splitOn "-").headD "" ++ "/" ++ task

def waiting (index : Providers) (owner : Owner) (done : Receipts) (needed : Prereq) : Bool :=
  !(resolve index owner needed).any fun k => done.contains (k.1.2,k.2)

theorem discharged_by_commit {index : Providers} {owner : Owner} {done : Receipts} {p : Prereq}
    (free : waiting index owner done p = false) :
    ∃ k, resolve index owner p = some k ∧ done.contains (k.1.2,k.2) = true := by
  unfold waiting at free
  cases h : resolve index owner p <;> simp [h] at free ⊢
  exact free

def name : Prereq → String
  | .localTask id => id
  | .crossRepo ref => ref.issue ++ ":" ++ ref.task

structure Pending where
  task : String
  prerequisites : List String
  deriving FromJson

/-- A caller supplies its priority order. Dependencies outside the batch remain
    visible to the landing gate. Keep cycles in the result so it can report them. -/
def order (batch : List Pending) : List String :=
  let names := (batch.map (·.task)).eraseDups
  let edges := batch.flatMap fun row =>
    let feature := (row.task.splitOn "/").headD ""
    row.prerequisites.filterMap fun dep =>
      let k := feature ++ "/" ++ dep
      if names.contains k then some (k, row.task) else none
  let ready := Tasks.arrange names edges
  ready ++ names.filter (fun k => !ready.contains k)

theorem requested_in_order {batch : List Pending} {row : Pending} (h : row ∈ batch) :
    row.task ∈ order batch := by
  unfold order
  dsimp only
  rw [List.mem_append, List.mem_filter]
  generalize Tasks.arrange _ _ = ready
  by_cases done : row.task ∈ ready
  · exact .inl done
  · right
    exact ⟨by simpa using List.mem_map_of_mem (f := fun r : Pending => r.task) h, by simp [done]⟩

def selection (snapshots : List Snapshot) (done : Receipts) : Except String (List Json) := do
  let index := providers snapshots
  let mut result := #[]
  let mut seen := []
  for s in snapshots do
    let p := s.plan
    for t in p.orderedTasks do
      let some unit := p.units.find? (·.task_ids.contains t.id) | throw s!"Missing unit of {t.id}"
      unless openAgent unit.agent_class do continue
      let receipt := done[(p.feature,t.id)]?
      if t.brief.isNone && receipt.isNone then continue
      let id := key s t.id
      if seen.contains id then throw s!"Multiple features supply open unit {id}"
      seen := id :: seen
      let issue := ((p.issue.getD "").splitOn "#").getLastD ""
      let needs := (dependencies s unit [t.id]).filter (waiting index s.owner done)
      let commit := (receipt.map (field · "commit")).getD ""
      let pending := needs.map name
      let task := taskJson { t with token_budget := none }
      let contract := Json.mkObj [("task",task),("unit",toJson unit),
        ("requirements",toJson (p.requirements.filter fun r => t.requirements.contains r.id))]
      let gaps := p.search.gaps unit.paths unit.task_ids (if receipt.isSome then unit.task_ids else [])
      unless gaps.isEmpty do throw (searchRefusal p.feature gaps)
      let title := (t.brief.map (·.title)).getD t.id
      let record := "specs/" ++ p.feature ++ "/plan.json"
      result := result.push <| Json.mkObj [
        ("task",.str id),("feature",.str p.feature),("record",.str record),
        ("agent",.str unit.agent_class),("paths",toJson unit.paths),
        ("prerequisites",toJson pending),("issue",.str issue),("title",.str title),
        ("done",.bool receipt.isSome),("commit",.str commit),("contract",contract),
        ("trailers",toJson [s!"Spec-Kit-Feature: specs/{p.feature}",s!"Spec-Kit-Unit: {unit.id}",
          s!"Spec-Kit-Tasks: {t.id}","Spec-Kit-Step: git-commit-execute"])]
  return result.toList

def catalog (root : Root) (revision : String) : IO (List Json) := do
  unless revision == "HEAD" || isSha revision do throw (IO.userError "Use HEAD or a full commit id")
  let head ← rev root revision
  unless (← rev root "--is-shallow-repository") == "false" do
    throw (IO.userError "Open units require full history for execution receipts")
  let plans ← committedPlans root head
  let (done,_) ← receipts root head plans
  IO.ofExcept (selection (plans.map fun p => ⟨"",head,p⟩) done)

end OpenMath.OpenUnits
