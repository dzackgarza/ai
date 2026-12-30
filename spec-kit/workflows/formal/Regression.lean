import RunLaws
import ExtensionChecks
import Lower
import Extensions.Execute
import Definitions.Review
import Definitions.DriveAgent
import FlowProof
import Obligations
import Replay
import Completion
import Definitions.WorkflowDesign
open OpenMath
def ex : Workflow := {Definitions.Review.workflow with
  inputs := Definitions.Review.workflow.inputs ++ [.optional "judge_result"]}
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

/-- Small workflows for the laws over whole runs: one that breaks each law in some run, and one that keeps
it in every run. -/
def wholeRuns : List (String × Laws.Law × String × List Instruction) :=
  let gate := fun (id : String) (outcomes : List Laws.Outcome) (judges : Option Laws.Judgement) =>
    Instruction.gate id {
      verdict := id, brief := .text "", first := (outcomes.map (·.choice)).headD ""
      alternatives := (outcomes.map (·.choice)).drop 1, conduct := { outcomes, judges } }
  let work := gate "work" [.claim "done", .setback "stuck"] none
  let of := some { of := ["work"] }
  let review := gate "review" [.judged "accepted" .approval Forms.contribution, .setback "repair"] of
  let stuck := condition! "{{ steps.work.output.choice == 'stuck' }}"
  let repair := condition! "{{ steps.review.output.choice == 'repair' }}"
  let small := condition! "{{ inputs.small == 'yes' }}"
  let stop := fun (id : String) (c : Condition) => Instruction.branch id c [.halt (id ++ "-halt") "stop"] []
  let reading := fun (rejects : List String) => [work,
    gate "review" [.judged "received" .route Forms.contribution]
      (some { of := ["work"], read := some { step := "read", name := "verdict", accepts := ["accepted"], rejects } }),
    .shell "read" { run := "flow look", json := true },
    stop "adverse" (condition! "{{ steps.read.output.data.verdict == 'repair' }}")]
  [("an author who accepts the own work", .notOwnJudge, "broken", [work, gate "review" [.approved "accepted"] of]),
    ("a reviewer who accepts", .notOwnJudge, "kept", [work, review]),
    ("a review that small work leaves out", .claimantProves, "broken", [work, .branch "b" small [] [review]]),
    ("a review of all work", .claimantProves, "kept", [work, review]),
    ("work after its review", .exactScope, "broken", [work, review, .branch "b" repair [work] []]),
    ("a review after each repair", .exactScope, "kept", [.loop "l" repair 3 [work, review]]),
    ("an adverse verdict that nothing follows", .verdictBinds, "broken", [work, review]),
    ("an adverse verdict that ends the run", .verdictBinds, "kept", [work, review, stop "s" repair]),
    ("a printed verdict without its other values", .verdictBinds, "broken", reading []),
    ("a printed verdict with its other values", .verdictBinds, "kept", reading ["repair"]),
    ("work that is not done", .badNews, "broken", [work, review]),
    ("a run that stops when work is not done", .badNews, "kept", [work, stop "s" stuck, review]),
    ("a review that does not say of what", .exactScope, "unstated", [work, gate "review" [.approved "accepted"] none])]

def main : IO Unit := do
  for (label, law, state, steps) in wholeRuns do
    let rows := (Laws.runRows {ex with steps}).filter fun r => r.law == law && (r.state == "broken") == !r.run.isEmpty
    unless rows.map (·.state) == [state] do
      throw (IO.userError s!"the laws over whole runs decide wrongly on {label}")
  IO.ofExcept Evidence.regressions
  IO.ofExcept ex.validate
  bad {ex with inputs := []}
  let unfinishable := {ex with steps := [.halt "stop" "blocked"]}
  if (Completion.find? unfinishable).isSome then throw (IO.userError "abort certified as success")
  let generic := {Definitions.Review.workflow with
    id := "alternate", inputs := Definitions.Review.workflow.inputs ++ [Input.choice "mode" ["x","y"]]}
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
  let resting (form : Laws.Form) (message : String) : Workflow :=
    {ex with steps := [.gate "c" {
      verdict := "judge_result", first := "done", brief := .text message
      conduct := { outcomes := [.judged "done" .approval form] }}]}
  IO.ofExcept (resting Forms.contribution "The reviewer files contribution-review.").validate
  bad (resting Forms.contribution "Select done.")
  bad (resting {Forms.visit with id := "supervision-note"} "Select done with supervision-note.")
  let gate : Laws.Conduct := { outcomes := [.claim "done"], writes := ["notes.md"] }
  unless Laws.Law.all.filter (!gate.keeps ·) == [.namedAuthor, .claimantProves, .failureCheap, .onlyClerkWrites] do
    throw (IO.userError "a bare claim keeps a law that it breaks")
  let found := (Laws.found (declared gate)).filter (·.broken)
  unless Laws.fresh found [] (fun _ => true) == found && (Laws.fresh found [] (fun _ => false)).isEmpty
      && (Laws.fresh found (found.map (·.text) |>.filterMap Laws.Row.read) (fun _ => true)).isEmpty do
    throw (IO.userError "the list of breaches takes a new one, or refuses an old one")
  let lone := Laws.alone "example"
  let lacks : Laws.Row := ⟨"L2", "example", "c", "review", true, ""⟩
  let new := fun now before => Laws.fresh now before (fun _ => true)
  unless (new [lacks] [lone]).isEmpty && new [lacks, lone] [lone] == [lacks] && new [lacks] [] == [lacks]
      && new [{lacks with law := "L18"}] [lone] == [{lacks with law := "L18"}] do
    throw (IO.userError "a first review costs more than none, or what it lacks passes without the review")
  let asks (g : Gate) (rest : List Instruction) : Workflow := {ex with steps := .gate "c" g :: rest}
  let claimed : Gate := {
    verdict := "judge_result", first := "done", brief := .text "Do it."
    conduct := { outcomes := [.claim "done"] }}
  let step (id run : String) := Instruction.shell id {run}
  let kept := fun (before after : Workflow) => do
    after.validate
    let was ← Laws.Reading.of before.document
    let is ← Laws.Reading.of after.document
    return (Laws.vanished (fun _ => some (after, was, is)) (Laws.found after) (Laws.found before)).isEmpty
  let checked := {claimed with conduct := { outcomes := [.shown "done" "check"] }}
  let reworded := {checked with brief := .text "Do it now."}
  let checking := asks claimed [step "check" "flow look"]
  for (label, wanted, before, after) in [
      ("a new label", false, checking, asks checked [step "check" "flow look"]),
      ("a new label with other words in the brief", false, checking, asks reworded [step "check" "flow look"]),
      ("a new label with another step changed", false, checking,
        asks checked [step "check" "flow look", step "other" "flow other"]),
      ("a claim called a route", false, checking,
        asks {claimed with conduct := { outcomes := [.route "done"] }} [step "check" "flow look twice"]),
      ("a check called a route", false, asks checked [step "check" "flow look"],
        asks {claimed with conduct := { outcomes := [.route "done"] }} [step "check" "flow look"]),
      ("a check called a claim", true, asks checked [step "check" "flow look"], checking),
      ("a new check", true, asks claimed [], asks checked [step "check" "flow look"]),
      ("a changed check", true, checking, asks checked [step "check" "flow look twice"]),
      ("a new way to say not done", true, checking, asks {claimed with alternatives := ["stuck"], conduct := {
        outcomes := [.claim "done", .setback "stuck"] }} [step "check" "flow look"]),
      ("a file declared as used", false, declared gate, declared { gate with writes := [], uses := ["notes.md"] }),
      ("a review that the clerk files", true, declared { gate with review := some {} },
        asks { claimed with
          brief := .text "The reviewer files contribution-review."
          conduct := {
            outcomes := [.judged "done" .approval Forms.contribution]
            review := some { briefs := .clerk, attempts := .clerk, recorded := true, starts := .clerk } }} []),
      ("a review dropped", false, declared { gate with review := some {} }, declared gate)] do
    unless (← IO.ofExcept (kept before after)) == wanted do
      throw (IO.userError s!"the list of breaches decides wrongly on {label}")
  let asked := asks {checked with alternatives := ["stuck"], conduct := {
    outcomes := [.shown "done" "check", .setback "stuck"] }}
  let onDone := condition! "{{ steps.c.output.choice == 'done' }}"
  IO.ofExcept (asked [.branch "b" onDone [step "check" "flow look"] []]).validate
  bad (asked [.branch "b" onDone [] [step "check" "flow look"]])
  bad (asked [.branch "b" (condition! "{{ inputs.request == 'x' }}") [step "check" "flow look"] []])
  bad {ex with steps := step "check" "flow look" :: (asked []).steps}
  bad (asks {checked with brief := noted, conduct := {
    outcomes := [.shown "done" "check"], writes := ["notes.md"] }}
    [step "check" "test -s \"$RUN/notes.md\""])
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
  let design := Definitions.WorkflowDesign.workflow
  unless design.promised do throw (IO.userError "a promise that holds was refused")
  let stale := {design with steps := design.steps ++ [step "implement" "true"]}
  if stale.promised then throw (IO.userError "an evaluation before the last change was accepted")
  let some broken := design.promises.head? | throw (IO.userError "the design workflow promises nothing")
  unless ((broken.counterexample stale.code).splitOn "steps.evaluate.output.choice = complete").length == 2 do
    throw (IO.userError "the counterexample does not name the old answer")
  let asking := condition! "{{ steps.g.output.choice == 'again' }}"
  let passes : List Instruction := [.loop "l" asking 3 [
    .gate "g" {claimed with alternatives := ["again"], conduct := { outcomes := [.claim "done", .route "again"] }}]]
  if {ex with steps := passes}.promised then throw (IO.userError "a loop that ran out was accepted as finished")
  unless {ex with steps := passes ++ [Instruction.branch "b" asking [.halt "h" "ran out"] []]}.promised do
    throw (IO.userError "a loop with a halt after its last pass was refused")
  let judged := passes ++ [Instruction.branch "b" asking [
    .gate "ruling" {claimed with verdict := "ruling_result"}] []]
  if {ex with steps := judged}.promised then throw (IO.userError "an undeclared decision was accepted")
  unless {ex with steps := judged, decided := [("l", "ruling")]}.promised do
    throw (IO.userError "a declared decision after the last pass was refused")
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
