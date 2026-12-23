import Author
import Extension
import Expressions

namespace OpenMath.Extension

def guard (s : String) : Except String Condition := do
  let e ← Expressions.parse s
  unless Expressions.valid e do throw s!"invalid field observation in {s}"
  return ⟨s, Expressions.compile e⟩

private def observe (k : String) (children : List String := []) : Instruction :=
  .shell k {run := k, requiresRun := children, json := true}

mutual
  def Node.lower : Node → Except String Instruction
    | .shell k s => pure <| if s.run.trimAscii == "exit 2".toSlice then
        .halt k s.run else .shell k {run := s.run, strict := s.strict, json := s.json, timeout := s.timeout, env := s.env}
    | .command k c => pure <| .shell k {run := c.command, strict := !c.continueOnError, timeout := some c.timeout}
    | .call k child _ => pure <| observe k [child]
    | .fanOut k _ n child => do
      let .call _ t _ := child | throw s!"unsupported fan child at {k}"
      unless 0 < n do throw s!"zero capacity at {k}"
      return observe k [t]
    | .fanIn k _ => pure <| observe k
    | .branch k s a b => do return .branch k (← guard s) (← lowerList a) (← lowerList b)
    | .loop k s n a => do
      unless 0 < n do throw s!"empty loop bound at {k}"
      return .loop k (← guard s) n (← lowerList a)
    | .whileLoop k s n a => do
      unless 0 < n do throw s!"empty loop bound at {k}"
      let g ← guard s
      return .branch k g [.loop (k ++ "#again") g n (← lowerList a)] []
    | .switch k s cases fallback => do
      unless !cases.isEmpty do throw s!"switch without cases at {k}"
      let [entry] ← lowerArms k s cases (← lowerList fallback) | throw s!"invalid switch {k}"
      return entry

  def Node.lowerList : List Node → Except String (List Instruction)
    | [] => pure []
    | n :: ns => do return (← n.lower) :: (← lowerList ns)

  def Node.lowerArms (id selector : String) : List (String × List Node) →
      List Instruction → Except String (List Instruction)
    | [], fallback => pure fallback
    | (label, body) :: rest, fallback => do
      let g ← Expressions.switchCase selector label
      let other ← lowerArms (id ++ "#next") selector rest fallback
      return [.branch id ⟨selector, g⟩ (← lowerList body) other]
end

def Program.lower (p : Program) : Except String Workflow := do
  let inputs := p.inputs.map fun i => match i with
    | .required k => OpenMath.Input.required k
    | .optional k v [] => .optional k v
    | .optional k _ choices => .choice k choices
  let w : Workflow := {
    id := p.id, name := p.name, version := p.version, description := p.description,
    inputs, steps := ← Node.lowerList p.steps}
  let parentSteps := p.nodes.map Node.id
  let delegated := p.nodes.filterMap fun s => match s with
    | .fanOut _ _ _ child => some child.id
    | _ => none
  unless w.code.ids.Nodup && parentSteps.all (fun k => w.code.ids.contains k || delegated.contains k) do
    throw s!"step coverage mismatch in {p.id}"
  return w

def Program.capacities (p : Program) := p.nodes.filterMap fun n => match n with
  | .fanOut _ _ c _ => some c
  | _ => none

end OpenMath.Extension
