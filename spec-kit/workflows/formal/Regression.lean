import Breaches
import ExtensionChecks
import Lower
import Extensions.Execute
import Definitions.Review
import Definitions.DriveAgent
import FlowProof
import Obligations
import Replay
import Completion
open OpenMath
def ex := Definitions.Review.workflow
def bad (w : Workflow) : IO Unit := do
  if let .ok _ := w.validate then throw (IO.userError "bad source accepted")
def expect (ok : Bool) (events : String) : IO Unit := do
  let workflow := Definitions.DriveAgent.workflow
  let trace ← IO.ofExcept (Lean.Json.parse events)
  let request := Lean.Json.mkObj [
    ("workflow", .str workflow.id), ("version", .str workflow.version),
    ("runId", .str "test"), ("authority", .str "fixture"),
    ("inputs", Lean.Json.mkObj [("work_unit", .str "fixture")]), ("events", trace)]
  let result := replayRequest [workflow] request
  unless result.isOk == ok do throw (IO.userError s!"unexpected trace result for {events}")

def main : IO Unit := do
  IO.ofExcept Evidence.regressions
  IO.ofExcept ex.validate
  bad {ex with inputs := []}
  let unfinishable := {ex with steps := [.halt "stop" "blocked"]}
  if (Completion.find? unfinishable).isSome then throw (IO.userError "abort certified as success")
  let generic := {ex with id := "alternate", inputs := ex.inputs ++ [Input.choice "mode" ["x","y"]]}
  IO.ofExcept generic.validate
  unless generic.parameters == ["request","mode"] do throw (IO.userError "incorrect public parameters")
  bad {ex with steps := ex.steps ++ ex.steps}
  bad {ex with steps := [.loop "a" (condition! "{{ inputs.request == 'abc' }}") 0 [.halt "b" "unreachable"]]}
  bad {ex with steps := [.gate "c" {verdict := "judge_result", first := "reject", conduct := { outcomes := [.route "reject"] }, brief := .text "go"}]}
  bad {ex with steps := [.gate "c" {verdict := "judge_result", first := "done", conduct := { outcomes := [.route "done"] }, brief := .text "speckit-flow start --workflow review"}]}
  bad {ex with steps := [.gate "c" {verdict := "judge_result", first := "done", conduct := { outcomes := [.route "done"] }, brief := .start "here " "review" " now"}]}
  let noted := Brief.text "Write what you did in notes.md."
  let declared (conduct : Laws.Conduct) : Workflow :=
    {ex with steps := [.gate "c" {verdict := "judge_result", first := "done", conduct, brief := noted}]}
  IO.ofExcept (declared { outcomes := [.claim "done"], writes := ["notes.md"] }).validate
  bad (declared { outcomes := [.claim "done"] })
  bad (declared { outcomes := [.claim "finished"], writes := ["notes.md"] })
  bad (declared { outcomes := [.shown "done" "no-such-step"], writes := ["notes.md"] })
  bad (declared { outcomes := [.claim "done"], writes := ["notes.md", "other.md"] })
  bad (declared { outcomes := [⟨"done", .report, .filed Forms.visit, none, false⟩], writes := ["notes.md"] })
  let gate : Laws.Conduct := { outcomes := [.claim "done"], writes := ["notes.md"] }
  unless Laws.Law.all.filter (!gate.keeps ·) == [.namedAuthor, .claimantProves, .failureCheap, .onlyClerkWrites] do
    throw (IO.userError "a bare claim keeps a law that it breaks")
  let found := Laws.breaches (declared gate)
  unless Laws.fresh found [] (fun _ => true) == found && (Laws.fresh found [] (fun _ => false)).isEmpty
      && (Laws.fresh found (found.map Laws.Breach.row) (fun _ => true)).isEmpty do
    throw (IO.userError "the list of breaches takes a new one, or refuses an old one")
  bad {ex with steps := [.shell "s" {run := "echo test", env := [("A","a"), ("A","b")]}]}
  for run in ["if true; then echo a; fi", "case a in a) echo a ;; esac", "echo a || echo b"] do
    bad {ex with steps := [.shell "s" {run := run}]}
  bad {ex with steps := [.branch "b" ⟨"{{ inputs.request == 'abc' }}", .eq "inputs.request" "xyz"⟩ [.halt "d" "halt"] []]}
  bad {ex with steps := [.halt "d" "quote'bad"]}
  let before := {ex with steps := [.branch "b" (condition! "{{ steps.bind-review.output.data.flag == true }}")
    [.halt "d" "halt"] []] ++ ex.steps}
  if let .ok _ := checkWorkflowFlow before then throw (IO.userError "forward reference was accepted")
  let bypass := {ex with required := [("", ["issue-verdict"])], steps := [
    .branch "conditional" (condition! "{{ inputs.request == 'abc' }}") ex.steps []]}
  if bypass.mandates then throw (IO.userError "optional verdict was accepted")
  let blocked := r#"[{"actor":"a","action":"claim","revision":0},
    {"actor":"a","action":"block","revision":1,"step":"ground","reason":"busy"},"#
  expect true (blocked ++ r#"{"actor":"a","revision":2,"action":"unblock","step":"ground","evidence":"released"},
    {"actor":"a","revision":3,"action":"choose","step":"ground","value":"grounded"}]"#)
  for event in [
    r#"{"actor":"a","revision":2,"action":"choose","step":"ground","value":"grounded"}"#,
    r#"{"actor":"a","revision":1,"action":"unblock","step":"ground","evidence":"released"}"#,
    r#"{"actor":"b","revision":2,"action":"unblock","step":"ground","evidence":"released"}"#,
    r#"{"actor":"a","revision":2,"action":"unblock","step":"ground","evidence":""}"#,
    r#"{"actor":"a","revision":2,"action":"retry","step":"ground"}"#] do
    expect false (blocked ++ event ++ "]")

  let p := Extensions.Execute.program
  let invalid := fun (nodes : List Extension.Node) => Extension.checkPrograms [{p with steps := nodes, outputs := []}]
  let spawn := Extension.Node.fanOut "jobs" (.literal ["item"]) 1 (.call "child" "missing" [])
  for nodes in [[spawn], [.fanIn "join" ["jobs"],spawn], [spawn,.fanIn "join" ["jobs"]],
      [.call "missing" p.id []]] do
    if (invalid nodes).isOk then throw (IO.userError "invalid child interface or join accepted")
  let w ← IO.ofExcept p.lower
  let j ← IO.ofExcept (Lean.Json.parse r#"{
    "workflow":"mr-execute","version":"0.1.1","runId":"r","authority":"fixture",
    "inputs":{"campaign_dir":"fixture"},"events":[
      {"actor":"a","revision":0,"action":"claim"},
      {"actor":"a","revision":1,"action":"success","step":"bind","output":{}},
      {"actor":"a","revision":2,"action":"success","step":"primary","output":{}},
      {"actor":"a","revision":3,"action":"success","step":"primary-inspect","output":{"data":{"valid":false,"retryable":true}}}
    ]}"#)
  let result ← IO.ofExcept (replayRequest [w] j)
  let states ← IO.ofExcept ((result.getObjVal? "states") >>= Lean.Json.getArr?)
  unless (states.back?.bind fun last => (last.getObjVal? "step").toOption) == some (.str "retry") do
    throw (IO.userError "retryable failed return did not enter the repair arm")
