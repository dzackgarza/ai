import WorkflowTool
import Lean
open Lean WorkflowTool
/-
The command. It elaborates the author's file with Lean, takes every workflow and binding that the file declares, and
audits or exports them.
-/
def usage : String :=
"usage:
  workflow audit FILE [--seconds N]        report which properties of the library each workflow in FILE satisfies
  workflow export FILE DIR [--seconds N]   write each workflow to DIR/NAME for Spec Kit and TLA+, with the report
A property that is not satisfied changes neither the export nor the exit code. A question that has no answer after N
seconds is reported as \"not finished\"."

unsafe def load (path : System.FilePath) : IO (Array Workflow × Array Binding) := do
  let text ← IO.FS.readFile path
  let ctx := Parser.mkInputContext text path.toString
  let (header, state, messages) ← Parser.parseHeader ctx
  let (env, messages) ← Elab.processHeader header {} messages ctx (leakEnv := true)
  -- a list becomes one copy of its body for each item, which nests deeper and takes longer than Lean allows by default
  let opts : Options := maxHeartbeats.set (maxRecDepth.set {} 100000) 0
  let s ← Elab.IO.processCommands ctx state (Elab.Command.mkState env messages opts)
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

/-- Computes each value in a thread of its own, and gives up on those that are not there at the deadline. -/
def within {α : Type} (seconds : Nat) (work : List (Unit → α)) : IO (List (Option α)) := do
  let tasks ← work.mapM fun f => IO.asTask (prio := .dedicated) (IO.lazyPure f)
  let start ← IO.monoMsNow
  while (← IO.monoMsNow) - start < seconds * 1000 && !(← tasks.allM fun t => return (← IO.hasFinished t)) do
    IO.sleep 5
  tasks.mapM fun t => do
    if ← IO.hasFinished t then return some (← IO.ofExcept t.get) else return none

def verdicts (w : Workflow) (seconds : Nat) : IO (List (Entry × Verdict w)) := do
  let vs ← within seconds (library.map fun e _ => e.verdict w)
  return library.zip (vs.map (·.getD .notFinished))

def exportOne (b : Binding) (dir : System.FilePath) (seconds : Nat) : IO Unit := do
  let w := b.workflow
  let vs ← verdicts w seconds
  let [never] ← within seconds [fun _ => w.never.map (shown w)] | unreachable!
  let [runs] ← within seconds [fun _ => runsJson b vs] | unreachable!
  let names := SpecKit.inputNames b
  if let some n := names.find? fun n => names.count n > 1 then
    throw <| IO.userError s!"{w.name}: two inputs of the Spec Kit file have the name '{n}'"
  let out := dir / w.name
  IO.FS.createDirAll (out / "tla")
  IO.FS.writeFile (out / "report.txt") (report w vs ++ "\n" ++ assumptions ++ "\n")
  IO.FS.writeFile (out / "workflow.yml") (SpecKit.file b)
  IO.FS.writeFile (out / "spec-kit-report.md") (SpecKit.report b (never.getD ["not finished: the search for such results took too long"]))
  match runs with
  | some runs => IO.FS.writeFile (out / "runs.json") (runs.pretty ++ "\n")
  | none =>
    if ← (out / "runs.json").pathExists then IO.FS.removeFile (out / "runs.json")
    IO.println s!"{w.name}: the runs for the comparison with Spec Kit were not finished after {seconds} seconds"
  match Tla.module w library with
  | .error e => throw <| IO.userError s!"{w.name}: {e}"
  | .ok m => IO.FS.writeFile (out / "tla" / s!"{w.name}.tla") m
  -- a question of an earlier export may have no answer now
  for f in ← (out / "tla").readDir do if f.path.extension == some "cfg" then IO.FS.removeFile f.path
  for (n, text) in tlaModules do IO.FS.writeFile (out / "tla" / n) text
  let qs := Tla.questions w vs
  for q in qs do IO.FS.writeFile (out / "tla" / s!"{q.name}.cfg") (Tla.config q.name)
  IO.FS.writeFile (out / "tla" / "expected.json")
    ((Json.mkObj (qs.map fun q => (q.name, Json.str (if q.breaks then "broken" else "holds")))).pretty ++ "\n")
  IO.println s!"{report w vs}  exported to {out}\n"

unsafe def run (args : List String) : IO UInt32 := do
  initSearchPath (← findSysroot) ((← searchPathRef.get) ++ (((← IO.getEnv "LEAN_PATH").map (System.SearchPath.parse)).getD []))
  enableInitializersExecution
  let (args, seconds) := match args.reverse with
    | n :: "--seconds" :: rest => match n.toNat? with | some n => (rest.reverse, n) | none => ([], 0)
    | _ => (args, 60)
  match args with
  | ["audit", file] =>
      let (ws, _) ← load file
      for w in ws do IO.println (report w (← verdicts w seconds))
      IO.println assumptions
      return 0
  | ["export", file, dir] =>
      let (ws, bs) ← load file
      for w in ws do exportOne ((bs.find? (·.workflow.name == w.name)).getD {«workflow» := w}) dir seconds
      return 0
  | _ => IO.eprintln usage; return 2
unsafe def main (args : List String) : IO UInt32 := do
  let code ← try run args catch e => IO.eprintln s!"{e}"; pure 1
  -- a question that did not finish still runs in its thread
  IO.Process.exit code.toUInt8
