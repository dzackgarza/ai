import Observed
import Paths
import Concluded
import Forms
import Lean.Data.Json
import Lean.Elab.Term

namespace OpenMath
open Lean (Json toJson)

structure Condition where
  source : String
  tree : Guard

private def quoteGuard : Guard → Lean.MacroM Lean.Term
  | .eq k v => `(OpenMath.Guard.eq $(Lean.quote k) $(Lean.quote v))
  | .neg g => do `(OpenMath.Guard.neg $(← quoteGuard g))
  | .both a b => do `(OpenMath.Guard.both $(← quoteGuard a) $(← quoteGuard b))
  | .either a b => do `(OpenMath.Guard.either $(← quoteGuard a) $(← quoteGuard b))

macro "condition!" s:str : term => do
  match parseGuard s.getString with
  | .error e => Lean.Macro.throwErrorAt s e
  | .ok tree => `(OpenMath.Condition.mk $s $(← quoteGuard tree))

inductive Input where
  | required (key : String) (prompt : String := "")
  | choice (key : String) (values : List String)
  | optional (key : String) (initial : String := "")

def Input.key : Input → String
  | .required k _ | .choice k _ | .optional k _ => k

def Input.value (i : Input) : Json :=
  let required := ("required", toJson true)
  Json.mkObj (("type", toJson "string") :: match i with
    | .optional _ v => [("default", toJson v)]
    | .choice _ vs => [required, ("enum", toJson vs)]
    | .required _ s => if s.isEmpty then [required] else [required, ("prompt", toJson s)])

inductive Brief where
  | text (message : String)
  | start (before workflow after : String)

def Brief.message : Brief → String
  | .text s => s
  | .start left workflow right => left ++ "speckit-flow start --workflow " ++ workflow ++ right

def Brief.targets : Brief → List String
  | .text _ => []
  | .start _ workflow _ => [workflow]

structure Gate where
  verdict : String
  first : String
  alternatives : List String := []
  brief : Brief
  guarded : Bool := false
  recovery : Bool := false
  requiresRun : List String := []
  commission : Bool := false
  /-- What each result states and who stands behind it. `Laws.lean` judges it. -/
  conduct : Laws.Conduct

structure Shell where
  run : String
  strict : Bool := true
  json : Bool := false
  timeout : Option Nat := none
  env : List (String × String) := []
  requiresRun : List String := []

inductive Instruction where
  | gate (id : String) (spec : Gate)
  | shell (id : String) (spec : Shell)
  | halt (id diagnostic : String) (strict : Bool := true) (exhaustion : Bool := false)
      (timeout : Option Nat := none) (env : List (String × String) := [])
  | branch (id : String) (condition : Condition) (yes : List Instruction) (no : List Instruction)
  | loop (id : String) (condition : Condition) (iterations : Nat) (body : List Instruction)

structure Workflow where
  id : String
  name : String
  version : String
  description : String
  inputs : List Input
  steps : List Instruction
  required : List (String × List String) := []
  /-- What holds at the end of every run that this workflow completes, whatever the agents answer. A
  definition that can end without it is refused. -/
  promises : List Paths.Promise := []
  /-- A loop whose passes can run out, with the gate after it that then decides how the work goes on. After
  any other loop a run completes only when the condition of the loop no longer holds. -/
  decided : List (String × String) := []
  research : Bool := false
  prose : Bool := false

/-- The words that offer the answer "not done" at a gate. -/
def notDoneOffer : String := " When this step is not finished and you cannot finish it now, for whatever reason, submit not_done. "
  ++ "It needs no evidence and no further work, and it counts as a correct answer. The run then ends as not complete, "
  ++ "its commits and files stay, and a successor run takes the work up. Any other answer states that the step is finished."

def Brief.add : Brief → String → Brief
  | .text s, more => .text (s ++ more)
  | .start left workflow right, more => .start left workflow (right ++ more)

mutual
  /-- An agent that cannot finish needs an answer that says so and costs no more than a claim of
  success (L17). Each gate without one gets the result `not_done`, which ends the run as not complete. The
  program then starts a successor and does not resume the run. -/
  def Instruction.honest : Instruction → List Instruction
    | .gate id g =>
      if (g.conduct.breaches .failureCheap).isEmpty then [.gate id g]
      else
        let key := s!"steps.{id}.output.choice"
        [.gate id { g with
            alternatives := g.alternatives ++ ["not_done"]
            brief := g.brief.add notDoneOffer
            conduct := { g.conduct with outcomes := g.conduct.outcomes ++ [.setback "not_done"] } },
          .branch s!"{id}-not-done" ⟨"{{ " ++ key ++ " == 'not_done' }}", .eq key "not_done"⟩ [
            .halt s!"{id}-not-done-failure" s!"The step {id} was answered with not_done; a successor run takes the work up"
              false true] []]
    | .branch id condition yes no => [.branch id condition (honestly yes) (honestly no)]
    | .loop id condition iterations body => [.loop id condition iterations (honestly body)]
    | s => [s]

  /-- The steps of a workflow in which each gate offers an honest "not done". -/
  def honestly : List Instruction → List Instruction
    | [] => []
    | h :: t => h.honest ++ honestly t
end

def Instruction.id : Instruction → String
  | .gate k _ | .shell k _ | .halt k .. | .branch k .. | .loop k .. => k

mutual
  def Instruction.code : Instruction → Code
    | .gate k g => .gate k g.first g.alternatives
    | .shell k s => .shell k s.strict
    | .halt k .. => .halt k
    | .branch k g a b => .branch k g.tree (block a) (block b)
    | .loop k g n a => .loop k g.tree (n-1) (block a)

  def Instruction.block : List Instruction → Code
    | [] => .skip
    | h :: t => .seq h.code (block t)
end


def Guard.claim : Guard → Paths.Claim
  | .eq key value => .fact (.is key value)
  | .neg g => .no g.claim
  | .both g h => .all g.claim h.claim
  | .either g h => .any g.claim h.claim

/-- The steps whose results a guard reads. -/
def Guard.steps : Guard → List String
  | .eq key _ => match key.splitOn "." with
    | "steps" :: step :: _ => [step]
    | _ => []
  | .neg g => g.steps
  | .both g h | .either g h => g.steps ++ h.steps

mutual
  /-- The first step that takes place in every pass. -/
  def Instruction.opening : Instruction → Option String
    | .gate k _ | .shell k _ => some k
    | .loop _ _ _ body => openingOf body
    | _ => none

  def Instruction.openingOf : List Instruction → Option String
    | [] => none
    | h :: t => h.opening.or (openingOf t)
end

mutual
  /-- The engine goes on after the last pass of a loop although its condition still holds. So each loop has
  the promise that a completed run did not go on in this way. -/
  def Instruction.settled (decided : List (String × String)) : Instruction → List Paths.Promise
    | .loop k g _ body =>
      let first := (openingOf body).getD ""
      let decision := (decided.filter (·.1 == k)).map fun (_, judge) => Paths.Claim.since judge first
      { says := s!"The loop {k} did not end by its last pass with its condition still true."
        about := g.tree.steps.eraseDups
        claim := decision.foldl .any (.any (.no (.since first "")) (.no g.tree.claim)) } :: settledOf decided body
    | .branch _ _ yes no => settledOf decided yes ++ settledOf decided no
    | _ => []

  def Instruction.settledOf (decided : List (String × String)) : List Instruction → List Paths.Promise
    | [] => []
    | h :: t => h.settled decided ++ settledOf decided t
end

/-- What the author states and what holds for the loops of every workflow. -/
def Workflow.guarantees (w : Workflow) : List Paths.Promise :=
  w.promises ++ Instruction.settledOf w.decided w.steps

/-- The last step of a workflow with promises: a program holds each guarantee against the record of the run. -/
def Workflow.conclusion (w : Workflow) : List Instruction :=
  if w.promises.isEmpty then []
  else [.shell "conclusion" {
    json := true
    env := [("SPECKIT_GIT_RUN", "{{ context.run_id }}"), ("GUARANTEES", (Concluded.carried w.guarantees).compress)]
    run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" observe conclusion" }]

/-- The steps as they run. -/
def Workflow.course (w : Workflow) : List Instruction := w.steps ++ w.conclusion

def Workflow.code (w : Workflow) := Instruction.block w.course

def Workflow.promised (w : Workflow) : Bool := w.guarantees.all (·.held w.code)

private def record (id kind : String) (fields : List (String × Json)) : Json :=
  Json.mkObj (("id", toJson id) :: ("type", toJson kind) :: fields)

private def shellRecord (id : String) (s : Shell) : Json :=
  record id "shell" <| [("run", toJson s.run)] ++
    (if s.strict then [("strict", toJson true)] else []) ++
    (if s.json then [("output_format", toJson "json")] else []) ++
    (s.timeout.toList.map fun n => ("timeout", toJson n)) ++
    (if s.env.isEmpty then [] else [("env", Json.mkObj (s.env.map fun (k,v) => (k, toJson v)))])

mutual
  def Instruction.document : Instruction → Json
    | .gate k g => record k "gate" [
        ("verdict_input", toJson g.verdict), ("message", toJson g.brief.message),
        ("options", toJson (g.first :: g.alternatives ++ ["reject"])), ("on_reject", toJson "retry")]
    | .shell k s => shellRecord k s
    | .halt k d strict _ timeout env =>
      shellRecord k { run := "printf '%s\\n' '" ++ d ++ "' >&2; exit 1", strict, timeout, env }
    | .branch k g a b => record k "if" <|
        [("condition", toJson g.source), ("then", toJson (documents a))] ++
        (if b.isEmpty then [] else [("else", toJson (documents b))])
    | .loop k g n body => record k "do-while" [
        ("condition", toJson g.source), ("max_iterations", toJson n), ("steps", toJson (documents body))]

  def Instruction.documents : List Instruction → List Json
    | [] => []
    | h :: t => h.document :: documents t
end

def Workflow.document (w : Workflow) : Json :=
  Json.mkObj [
    ("schema_version", toJson "1.0"),
    ("workflow", Json.mkObj [("id", toJson w.id), ("version", toJson w.version),
      ("name", toJson w.name), ("description", toJson w.description)]),
    ("requires", Json.mkObj [("speckit_version", toJson ">=1.4.4")]),
    ("inputs", Json.mkObj (w.inputs.map fun i => (i.key, i.value))),
    ("steps", toJson (Instruction.documents w.course))]

mutual
  def Instruction.nodes (s : Instruction) : List Instruction :=
    s :: match s with
      | .branch _ _ a b => forest a ++ forest b
      | .loop _ _ _ a => forest a
      | _ => []

  def Instruction.forest : List Instruction → List Instruction
    | [] => []
    | h :: t => h.nodes ++ forest t
end

def Workflow.nodes (w : Workflow) := Instruction.forest w.course

def Workflow.guarded (w : Workflow) : List String :=
  w.nodes.filterMap fun s => match s with
    | .gate k g => if g.guarded then some k else none
    | _ => none

/-- The gates whose result rests on a review: those where the clerk briefs the reviewer, or those where the
session that holds the run starts one. -/
def Workflow.reviews (w : Workflow) (clerk : Bool) : List String :=
  w.nodes.filterMap fun s => match s with
    | .gate k g => match g.conduct.review with
      | some review => if (review.briefs == .clerk) == clerk then some k else none
      | none => none
    | _ => none

def Workflow.recovery (w : Workflow) : List String :=
  w.nodes.filterMap fun s => match s with
    | .gate k g => if g.recovery then some k else none
    | _ => none

def Workflow.exhaustion (w : Workflow) : List String :=
  w.nodes.filterMap fun s => match s with
    | .halt k _ _ true .. => some k
    | _ => none

def Workflow.implementation (w : Workflow) : Bool := !w.guarded.isEmpty

def Instruction.targets : Instruction → List String
  | .gate _ g => g.brief.targets ++ g.requiresRun
  | .shell _ s => s.requiresRun
  | _ => []

def Workflow.links (w : Workflow) : List (String × String × String) :=
  w.nodes.flatMap fun s => s.targets.map fun t => (w.id, s.id, t)

def Workflow.dependencies (ws : List Workflow) : List (String × String × String) :=
  let owners := ws.filter Workflow.implementation
  ws.flatMap fun w => w.links ++ (w.nodes.flatMap fun s => match s with
    | .gate k g => if g.commission then owners.map (fun o => (w.id, k, o.id)) else []
    | _ => [])

private def symbolic (k : String) : Bool :=
  !k.isEmpty && k.toList.all (fun c => c.isAlphanum || c == '_' || c == '-')

private def unique (keys : List String) : Bool :=
  keys.eraseDups == keys && keys.all symbolic

private def validGuard (g : Condition) : Bool :=
  match parseGuard g.source with
  | .ok tree => tree == g.tree
  | .error _ => false

private def declaredBrief : Brief → Bool
  | .text s => !s.trimAscii.isEmpty && !(s.contains "--workflow")
  | .start l target r =>
    symbolic target && !l.contains "--workflow" && !r.contains "--workflow" &&
      (r.isEmpty || r.toList.head?.any Char.isWhitespace)

def Workflow.parameters (w : Workflow) : List String :=
  let reserved := ["work_unit", "supersedes", "block_reason", "block_resolution", "resume_context"]
  let bound := match w.id with
    | "owner-sdd" => ["feature_directory", "task_ids", "decompositions"]
    | "decompose" => ["feature_directory", "task_ids", "parent_run"]
    | "review" => ["request"]
    | "research-plan" => ["feature_directory", "task_ids", "plan_revision", "domain", "plan_authority",
        "allocation", "lean_project", "statement_module", "proposition"]
    | "research-task" => ["feature_directory", "task_ids", "plan_revision", "domain", "plan_authority",
        "allocation", "statement_run", "solution_module", "attempt_budget"]
    | _ => []
  let verdicts := w.nodes.filterMap fun s => match s with
    | .gate _ g => some g.verdict
    | _ => none
  (w.inputs.map Input.key).filter fun k => !(reserved ++ bound ++ verdicts).contains k

def branching (script : String) : Bool :=
  ((script.splitOn "\n").map (·.trimAscii.toString)).any fun line =>
    (["if ", "case ", "while ", "for ", "[ "].any fun word => line.startsWith word) || line.contains "||" || line.contains "&&"

/-- What is wrong with the declared conduct. It has to cover each result of the gate, name steps of
this workflow and account for each record file that the brief names. A step that observes a result has
to run after it on every path, and cannot do so by reading what an agent wrote. -/
def Gate.misdeclared (id : String) (g : Gate) (w : Workflow) : Option String :=
  let c := g.conduct
  let steps := w.nodes.map Instruction.id
  let relied := c.outcomes.filterMap (fun o => match o.basis with
      | .reads step _ | .observed step => some step
      | _ => none)
    ++ (c.review.map fun r => r.frozen.toList ++ r.examined.toList ++ r.bound.toList).getD []
    ++ (c.judges.map fun j => j.of ++ j.read.toList.map (·.step)).getD []
  let known := fun (step : String) => match step.splitOn "/" with
    | [workflow, _] => g.brief.targets.contains workflow
    | _ => steps.contains step
  let named := Laws.recordFiles g.brief.message
  let written := w.nodes.flatMap fun s => match s with
    | .gate _ other => other.conduct.writes
    | _ => []
  let observed := c.outcomes.filterMap fun o => match o.basis with
    | .observed step => some (o.choice, step)
    | _ => none
  let reads := fun step => w.nodes.flatMap fun s => match s with
    | .shell k cmd => if k = step then (commandFiles cmd.run).filter written.contains else []
    | _ => []
  if c.outcomes.map (·.choice) != g.first :: g.alternatives then
    some "the conduct does not name the results of the gate in their order"
  else if let some step := relied.find? (!known ·) then
    some s!"the conduct relies on {step}, which is no step of this workflow or of one that the brief starts"
  else if let some (choice, step) := observed.find? fun (choice, step) => !w.code.shows id choice step then
    some s!"the conduct says that {step} observes {choice}, but a run can end after {choice} without that step"
  else if let some (choice, step) := observed.find? fun (_, step) => !(reads step).isEmpty then
    some (s!"the conduct says that {step} observes {choice}, but that step reads "
      ++ s!"{", ".intercalate (reads step)}, which an agent writes: declare `.noted`")
  else if let some file := named.find? (!(c.writes ++ c.uses).contains ·) then
    some s!"the brief names {file}; the conduct has to say whether the agent writes it or uses it"
  else if let some file := (c.writes ++ c.uses).find? (!named.contains ·) then
    some s!"the conduct declares {file}, which the brief does not name"
  else if let some form := c.outcomes.findSome? fun o => match o.basis with
      | .filed form => if Laws.Form.taken.contains form.id && g.brief.message.contains form.id
          then none else some form.id
      | _ => none then
    some (s!"no program takes the form {form}, or the brief does not name it: "
      ++ "declare the word or the file that the step accepts today")
  else if c.form.any (!·.sound) then
    some "the form asks for what a program can look up, or for nothing"
  else none

def Workflow.validate (w : Workflow) : Except String Unit := do
  unless symbolic w.id && !w.id.contains "_" && !w.steps.isEmpty &&
      [w.name, w.version, w.description].all (!·.trimAscii.isEmpty) do
    throw s!"invalid or empty workflow {w.id}"
  unless unique (w.inputs.map Input.key) && unique w.code.ids do
    throw s!"{w.id} has invalid or duplicate input or instruction IDs"
  unless w.inputs.any (fun i => match i with
      | .required "work_unit" _ => true
      | _ => false) do throw s!"{w.id} requires a work_unit"
  for i in w.inputs do
    if ["supersedes", "block_reason", "block_resolution", "resume_context"].contains i.key then
      unless (match i with | .optional "resume_context" _ | .optional _ "" => true | _ => false) do
        throw s!"{w.id}: invalid lifecycle input {i.key}"
    if let .choice k values := i then
      unless !values.isEmpty && unique values do throw s!"{w.id}: invalid enum {k}"
  let verdicts := w.inputs.filterMap fun i => match i with
    | .optional k "" => some k
    | _ => none
  let mut consumed := []
  for s in w.nodes do
    let location := w.id ++ "/" ++ s.id
    unless unique s.targets && !s.targets.contains w.id do throw s!"{location}: invalid child target"
    match s with
    | .gate id g =>
      unless g.verdict ∈ verdicts && !consumed.contains g.verdict &&
          !["supersedes", "block_reason", "block_resolution", "resume_context"].contains g.verdict do
        throw s!"{location}: verdict must be a dedicated empty input"
      consumed := g.verdict :: consumed
      unless unique ("reject" :: (g.first :: g.alternatives).map (·.toLower)) && declaredBrief g.brief &&
          (g.first :: g.alternatives).all (fun option =>
            option.toLower != "abort" || g.conduct.outcomes.any (· matches .setback "abort")) do
        throw s!"{location}: invalid options or undeclared child launch"
      if g.commission && (w.implementation || !s.targets.isEmpty) then
        throw s!"{location}: a commission cannot await itself or another binding"
      if let some reason := g.misdeclared id w then throw s!"{location}: {reason}"
    | .shell _ cmd =>
      unless unique (cmd.env.map Prod.fst) && cmd.timeout != some 0 && !cmd.run.trimAscii.isEmpty do
        throw s!"{location}: invalid environment, timeout or empty shell"
      if branching cmd.run then throw s!"{location}: a shell step takes no decision; compute it in flow"
      if cmd.run.startsWith "printf " && cmd.run.trimAscii.endsWith ">&2; exit 1" then
        throw s!"{location}: use a halt for a terminal diagnostic"
    | .halt _ d _ _ timeout env =>
      unless unique (env.map Prod.fst) && timeout != some 0 && !d.trimAscii.isEmpty && !d.contains "'" do
        throw s!"{location}: invalid terminal diagnostic, environment or timeout"
    | .branch _ g a _ =>
      unless validGuard g && !a.isEmpty do throw s!"{location}: invalid conditional"
    | .loop _ g n body =>
      unless validGuard g && n > 0 && !body.isEmpty do throw s!"{location}: invalid loop"
  for (route, ids) in w.required do
    unless !ids.isEmpty && unique ids && ids.all (w.code.ids.contains ·) &&
        (route.isEmpty || w.nodes.any (fun s => match s with
          | .branch k .. => k == route
          | _ => false)) do throw s!"{w.id}/{route}: invalid mandatory steps"

mutual
  theorem Instruction.ids (s : Instruction) : s.nodes.map Instruction.id = s.code.ids := by
    cases s with
    | branch k g a b =>
      simp only [Instruction.nodes, Instruction.code, Code.ids, List.map_cons, Instruction.id,
        List.map_append, forest_ids a, forest_ids b]
    | loop k g n a =>
      simp only [Instruction.nodes, Instruction.code, Code.ids, List.map_cons, Instruction.id, forest_ids a]
    | _ => simp [Instruction.nodes, Instruction.code, Code.ids, Instruction.id]

  theorem Instruction.forest_ids (ss : List Instruction) :
      (forest ss).map Instruction.id = (block ss).ids := by
    cases ss with
    | nil => rfl
    | cons h t =>
      simp only [forest, List.map_append, h.ids, forest_ids t, block, Code.ids]
end

theorem Workflow.coverage (w : Workflow) : w.nodes.map Instruction.id = w.code.ids :=
  Instruction.forest_ids w.course

end OpenMath
