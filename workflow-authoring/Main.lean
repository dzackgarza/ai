import WorkflowTool
import Lean
open Lean WorkflowTool
/-
The command. It elaborates the author's file with Lean, takes every workflow and binding that the file declares, and
audits or exports them.
-/
def usage : String :=
"usage:
  workflow audit FILE          report which properties of the library each workflow in FILE satisfies
  workflow export FILE DIR     write each workflow to DIR/NAME for Spec Kit and TLA+, with the report
A property that is not satisfied changes neither the export nor the exit code."

unsafe def load (path : System.FilePath) : IO (Array Workflow × Array Binding) := do
  let text ← IO.FS.readFile path
  let ctx := Parser.mkInputContext text path.toString
  let (header, state, messages) ← Parser.parseHeader ctx
  let (env, messages) ← Elab.processHeader header {} messages ctx (leakEnv := true)
  let s ← Elab.IO.processCommands ctx state (Elab.Command.mkState env messages {})
  let messages := s.commandState.messages
  for m in messages.toList do IO.eprint (← m.toString)
  if messages.hasErrors then throw <| IO.userError s!"{path} does not elaborate"
  let env := s.commandState.env
  let mut found : Array (Nat × Name × Name) := #[]
  for (n, c) in env.constants.map₂.toList do
    if let .const t _ := c.type then
      if (t == ``Workflow || t == ``Binding) && !n.isInternal then
        let line := (declRangeExt.find? (level := .server) env n).map (·.range.pos.line) |>.getD 0
        found := found.push (line, n, t)
  let mut ws := #[]; let mut bs := #[]
  for (_, n, t) in found.qsort (fun a b => a.1 < b.1) do
    if t == ``Workflow then ws := ws.push (← IO.ofExcept (env.evalConst Workflow {} n))
    else bs := bs.push (← IO.ofExcept (env.evalConst Binding {} n))
  if ws.isEmpty then throw <| IO.userError s!"{path} declares no workflow"
  return (ws, bs)

def report (w : Workflow) (vs : List (Entry × Verdict w)) : String :=
  "\n".intercalate (w.name :: vs.map fun (e, v) => e.line w v) ++ "\n"

/-- The generic modules are part of the program, so an export needs nothing else. -/
def tlaModules : List (String × String) :=
  [("Property.tla", include_str "tla/Property.tla"), ("WorkflowRun.tla", include_str "tla/WorkflowRun.tla")]

def exportOne (b : Binding) (dir : System.FilePath) : IO Unit := do
  let w := b.workflow
  let vs := library.map fun e => (e, e.verdict w)
  let out := dir / w.name
  IO.FS.createDirAll (out / "tla")
  IO.FS.writeFile (out / "report.txt") (report w vs ++ "\n" ++ assumptions ++ "\n")
  IO.FS.writeFile (out / "workflow.yml") (SpecKit.file b)
  IO.FS.writeFile (out / "spec-kit-report.md") (SpecKit.report b (w.never.map (shown w)))
  IO.FS.writeFile (out / "runs.json") ((runsJson w library).pretty ++ "\n")
  match Tla.module w library with
  | .error e => throw <| IO.userError s!"{w.name}: {e}"
  | .ok m => IO.FS.writeFile (out / "tla" / s!"{w.name}.tla") m
  for (n, text) in tlaModules do IO.FS.writeFile (out / "tla" / n) text
  let qs := Tla.questions w vs
  for q in qs do IO.FS.writeFile (out / "tla" / s!"{q.name}.cfg") (Tla.config q.name)
  IO.FS.writeFile (out / "tla" / "expected.json")
    ((Json.mkObj (qs.map fun q => (q.name, Json.str (if q.breaks then "broken" else "holds")))).pretty ++ "\n")
  IO.println s!"{report w vs}  exported to {out}\n"

unsafe def run (args : List String) : IO UInt32 := do
  initSearchPath (← findSysroot) ((← searchPathRef.get) ++ (((← IO.getEnv "LEAN_PATH").map (System.SearchPath.parse)).getD []))
  enableInitializersExecution
  match args with
  | ["audit", file] =>
      let (ws, _) ← load file
      for w in ws do IO.println (report w (library.map fun e => (e, e.verdict w)))
      IO.println assumptions
      return 0
  | ["export", file, dir] =>
      let (ws, bs) ← load file
      for w in ws do exportOne ((bs.find? (·.workflow.name == w.name)).getD {«workflow» := w}) dir
      return 0
  | _ => IO.eprintln usage; return 2
unsafe def main (args : List String) : IO UInt32 := do
  try run args catch e => IO.eprintln s!"{e}"; return 1
