import Stage

open Lean
open OpenMath.Wire
open OpenMath.Contract

namespace OpenMath.Proof

def halt (code : UInt32) : IO α := throw (IO.userError ("\x00" ++ toString code))

def refused (reason : String) : IO α := throw (IO.userError reason)

def namePart (part : String) : Bool := !part.isEmpty && part.all fun (c : Char) => Stage.wordy c || c == '\''

def leanNamed (value : String) : Bool := (value.splitOn ".").all namePart

def leanName : Schema := .text "LeanName" leanNamed

def filePath : Schema := .text "Path" fun _ => true

def filled (name : String) : Schema := .text name fun value => !value.isEmpty

def branch : Schema := .text "Branch" fun value => value.startsWith "refs/heads/" && value.length > 11

def domains : List String :=
  ["mathematical-research", "lean-formalization", "mathematical-computation", "qual-corpus", "lattice-records",
   "research-contract"]

def assignmentInputs : List String :=
  ["work_unit", "feature_directory", "task_ids", "plan_revision", "domain", "plan_authority", "allocation"]

def permittedAxioms : List String := ["propext", "Quot.sound", "Classical.choice"]

def distinct (items : List String) : Bool := items.eraseDups.length == items.length

def taskIds : Schema := .text "TaskIds" fun value =>
  let ids := value.splitOn ","
  ids.all taskId && distinct ids

def relativeFeature (value : String) : Bool :=
  !value.startsWith "/" && value != "." && !value.isEmpty && !(value.splitOn "/").contains ".."
    && Stage.normal value == value

def budgetText (value : String) : Bool :=
  value.all Char.isDigit && !value.startsWith "0" && (value.toNat?.any fun count => 1 ≤ count && count ≤ 20)

def several (item : Schema) : Schema := .refine (.list item) fun value =>
  if (rows value).isEmpty then some "At least one item is required" else none

def assignmentFields : List (String × Schema × Option Json) :=
  [need "work_unit" (filled "work_unit"), need "feature_directory" (.text "feature_directory" relativeFeature),
   need "task_ids" taskIds, need "plan_revision" revision, need "domain" (among domains),
   need "plan_authority" (filled "plan_authority"), need "allocation" (filled "allocation")]

def mathAssignment : Schema := .record "MathAssignment" true assignmentFields

def proofAssignment : Schema :=
  .record "ProofAssignment" true [need "solution_module" leanName, need "budget" (.text "budget" budgetText)]

def statementDefinition : Schema :=
  .record "StatementDefinition" true (assignmentFields ++
    [need "lean_project" filePath, need "statement_module" leanName, need "proposition" leanName])

def statementBinding : Schema :=
  .record "StatementBinding" true [need "project" filePath, need "statement_module" leanName,
    need "proposition" leanName, need "binding" mathAssignment]

def publicationContract : Schema :=
  .record "PublicationContract" true [need "kind" (among ["git", "independent"]), need "ref" branch]

def challengeArtifacts : Schema :=
  .record "ChallengeArtifacts" true [need "challenge_module" leanName, need "challenge_source" filePath,
    need "challenge_export" filePath, need "config" filePath]

def statementOutcomes : Schema :=
  .record "StatementOutcomes" true [need "proved" challengeArtifacts, need "refuted" challengeArtifacts]

def artifactFields : List (String × Schema × Option Json) :=
  [need "project" filePath, need "statement_module" leanName, need "proposition" leanName,
   need "lake" (among ["lake"]), need "lean_version" string, need "theorem_name" (among ["result"]),
   need "statement_export" filePath, need "statement_check" filePath, need "statement_source" filePath,
   need "proposition_print" filePath, need "project_inputs" (.map filePath),
   need "export_targets" (several leanName), need "outcomes" statementOutcomes]

def statementArtifacts : Schema := .record "StatementArtifacts" true artifactFields

def proofBinding : Schema :=
  .record "ProofBinding" true (artifactFields ++ [need "statement_run" runId, need "solution_module" leanName,
    need "binding" mathAssignment, need "publication" publicationContract])

def preparedReview : Schema :=
  .record "PreparedReview" true [need "directory" filePath, need "request_sha256" sha]

def acceptedReview : Schema :=
  .record "AcceptedStatementReview" false [need "verdict" (among ["accepted"]), need "publication" publicationContract]

def localName (name : String) : Bool := !name.contains '/' && !["", ".", ".."].contains name

def reviewRecord : Schema :=
  .record "StatementReviewRecord" false [need "run_id" runId, need "phase" (among ["statement"]),
    need "files" (.refine (.map sha) fun value =>
      if (entries value).all fun pair => localName pair.1 then none
      else some "Reviewed artifacts must remain in the existing review directory."),
    need "statement" statementArtifacts]

def reviewedRecord : Schema :=
  .record "ReviewedStatement" true [need "statement" statementArtifacts, need "publication" publicationContract]

def readyResult : Schema := .record "ReadyResult" true [need "ready" .flag, need "reason" string]

def outcome : Schema := among ["proved", "refuted"]

def comparatorFields : List (String × Schema × Option Json) :=
  [need "project" filePath, need "config" filePath, need "challenge_export" filePath, need "outcome" outcome,
   need "solution_module" leanName, need "solution_export" filePath, need "export_targets" (.list leanName)]

def proofExported : Schema := .record "ProofExport" true (comparatorFields ++ [need "source_revision" revision])

def child : Schema := .union
  [.record "FormalChild" true [need "basis" (among ["formal"]), need "proposition" leanName],
   .record "CitedChild" true [need "basis" (among ["citation"]), need "proposition" leanName,
     need "source" (filled "source"), need "locator" (filled "locator"), need "quote" (filled "quote")],
   .record "CertifiedChild" true [need "basis" (among ["certificate"]), need "proposition" leanName,
     need "command" (several string), need "sha256" sha]]

def decomposition : Schema :=
  .record "Decomposition" true [need "reduction" leanName, need "children" (several child)]

def checkedProof : Schema :=
  .record "CheckedProofResult" true [need "exit_code" (.literal [toJson (0 : Nat)]), need "source_revision" revision]

def publicationResult : Schema :=
  .record "PublicationResult" true [need "verified" (.literal [.bool true]), need "project" filePath,
    need "revision" revision, need "ref" branch, need "remote_revision" revision]

def comparatorConfiguration : Schema :=
  .record "ComparatorConfiguration" true [need "challenge_module" leanName, need "solution_module" leanName,
    need "theorem_names" (several leanName), need "definition_names" (.list leanName),
    need "permitted_axioms" (.list leanName)]

def gateChoice : Schema := .record "GateChoice" false [need "choice" outcome]

structure Step where
  kind : String
  status : String
  output : Json

structure Native where
  id : String
  workflow : String
  status : String
  inputs : List (String × String)
  steps : List (String × Step)
  record : Json

def runDirectory (run : String) : IO System.FilePath := do
  let base := ".specify/workflows/runs"
  let found ← Driver.resolved base
  let here := (← IO.currentDir).toString
  let root := if found == base then here ++ "/" ++ base else found
  return (root : System.FilePath) / run

def stringField (record : Json) (name : String) : Except String String :=
  match get record name with
  | .str value => .ok value
  | _ => .error s!"NativeRun: {name} needs a string"

def native (record : Json) : Except String Native := do
  let id ← stringField record "run_id"
  if !Stage.currentRun id then throw s!"Invalid RunId: {id}"
  let inputs ← (entries (get record "inputs")).mapM fun (key, value) =>
    match value with
    | .str found => pure (key, found)
    | _ => throw s!"NativeRun.inputs.{key} needs a string"
  let steps ← (entries (get record "step_results")).mapM fun (key, value) => do
    if !Reap.has value "output" then throw s!"NativeRun.step_results.{key}: output is required"
    return (key, { kind := ← stringField value "type", status := ← stringField value "status",
                   output := get value "output" : Step })
  if !(get record "inputs" matches .obj _) || !(get record "step_results" matches .obj _) then
    throw "NativeRun needs inputs and step_results"
  return { id, workflow := ← stringField record "workflow_id", status := ← stringField record "status",
           inputs, steps, record }

def runState (run : String) : IO Native := do
  if !Stage.currentRun run then refused "Use an actual native workflow run ID."
  let content ← IO.FS.readFile ((← runDirectory run) / "state.json")
  IO.ofExcept (native (← IO.ofExcept (Json.parse content)))

def Native.given (state : Native) (key : String) : String := (state.inputs.lookup key).getD ""

def Native.input (state : Native) (key : String) : IO String :=
  match state.inputs.lookup key with
  | some value => pure value
  | none => refused s!"'{key}'"

def Native.step (state : Native) (id : String) : IO Step :=
  match state.steps.lookup id with
  | some found => pure found
  | none => refused s!"'{id}'"

def shellData (output : Json) : Except String (Int × Json) := do
  let fields := (entries output).map (·.1)
  if let some extra := fields.find? fun key => !["exit_code", "stdout", "stderr", "data"].contains key then
    throw s!"ShellOutput: unknown field {extra}"
  if !(get output "stdout" matches .str _) || !(get output "stderr" matches .str _) || !fields.contains "data" then
    throw "ShellOutput: stdout, stderr and data are required"
  match get output "exit_code" with
  | .num code => if code.exponent == 0 then return (code.mantissa, get output "data") else throw "ShellOutput: exit_code"
  | _ => throw "ShellOutput: exit_code is required"

def completedShell (state : Native) (id : String) (schema : Schema) : IO Json := do
  let step ← state.step id
  if step.kind != "shell" || step.status != "completed" then
    refused s!"Native workflow {state.id} has no successful {id} output."
  let (code, data) ← IO.ofExcept (shellData step.output)
  if code != 0 then refused s!"Native workflow {state.id} failed at {id}."
  IO.ofExcept (check schema data)

def capture (directory : String) (cmd : String) (args : List String) : IO String := do
  let child ← IO.Process.spawn { cmd := cmd, args := args.toArray, cwd := some directory, stdout := .piped, stderr := .inherit, stdin := .null }
  let out ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  let code ← child.wait
  let found ← IO.ofExcept out.get
  if code != 0 then
    let line := " ".intercalate (cmd :: args)
    refused s!"Command '{line}' returned non-zero exit status {code}."
  return found

def passes (directory : String) (cmd : String) (args : List String) : IO Bool := do
  let child ← IO.Process.spawn { cmd := cmd, args := args.toArray, cwd := some directory, stdin := .null }
  return (← child.wait) == 0

def silent (directory : String) (cmd : String) (args : List String) : IO Bool := do
  return (← IO.Process.output { cmd := cmd, args := args.toArray, cwd := some directory }).exitCode == 0

def shown (directory : String) (argv : List String) : IO Unit := do
  let child ← IO.Process.spawn { cmd := "sh", args := (["-c", "exec \"$@\" 1>&2", "sh"] ++ argv).toArray, cwd := some directory, stdin := .null }
  let code ← child.wait
  if code != 0 then
    let line := " ".intercalate argv
    refused s!"Command '{line}' returned non-zero exit status {code}."

def logged (directory : String) (log : String) (argv : List String) : IO UInt32 := do
  let child ← IO.Process.spawn { cmd := "sh", args := (["-c", "log=$1; shift; exec \"$@\" > \"$log\" 2>&1", "sh", log] ++ argv).toArray, cwd := some directory, stdin := .null }
  child.wait

def ownedOrigin (origin : String) : Bool :=
  let rest := ((Stage.after "https://github.com/" origin).orElse fun _ =>
    (Stage.after "ssh://git@github.com/" origin).orElse fun _ => Stage.after "git@github.com:" origin)
  match rest with
  | none => false
  | some tail =>
    let bare := if tail.endsWith "/" then String.ofList tail.toList.dropLast else tail
    let named := if bare.endsWith ".git" then String.ofList (bare.toList.take (bare.length - 4)) else bare
    match named.splitOn "/" with
    | [owner, "lean-categories"] =>
      !owner.isEmpty && owner.all fun (c : Char) => c.isAlphanum && c.toNat < 128 || c == '_' || c == '.' || c == '-'
    | _ => false

def leanProject (value : String) : IO String := do
  if !value.startsWith "/" || !(← System.FilePath.isDir value) then
    refused "Use the absolute path of the owning lean-categories project."
  let project := (← IO.FS.realPath value).toString
  let origin := Orchestrator.strip (← capture project "git" ["config", "--get", "remote.origin.url"])
  if !ownedOrigin origin then refused "Owned mathematical Lean statements and proofs belong to lean-categories."
  return project

def picked (source : Json) (names : List String) : Json :=
  Json.mkObj (names.filterMap fun name => (source.getObjVal? name).toOption.map fun value => (name, value))

def Native.inputRecord (state : Native) (names : List String) : IO Json := do
  let mut found : List (String × Json) := []
  for name in names do
    found := found ++ [(name, Json.str (← state.input name))]
  return Json.mkObj found

def statementInputs (state : Native) : IO Json := do
  if state.workflow != "research-plan" || !domains.contains (state.given "domain") then
    refused "Only the mathematical statement workflow defines the proposition."
  let supplied ← IO.ofExcept (check statementDefinition
    (← state.inputRecord (assignmentInputs ++ ["lean_project", "statement_module", "proposition"])))
  let assignment ← IO.ofExcept (check mathAssignment (picked supplied assignmentInputs))
  return Json.mkObj [("project", .str (← leanProject (text (get supplied "lean_project")))),
    ("statement_module", get supplied "statement_module"), ("proposition", get supplied "proposition"),
    ("binding", assignment)]

def separateConstruction (binding : Json) (module name : String) : Bool :=
  get binding "statement_module" != .str module && get binding "proposition" != .str name

def constructionUnit (unit : String) : Option (String × String × String) :=
  match unit.splitOn ":" with
  | ["construction", parent, module, name] =>
    if Stage.currentRun parent && !module.isEmpty && !name.isEmpty then some (parent, module, name) else none
  | _ => none

def rejectedSelfReference (child : Json) (parents : List (String × Json)) : Bool :=
  let steps := get child "step_results"
  let step := get steps "bind-parent"
  let parsed := constructionUnit (text (get (get child "inputs") "work_unit"))
  get child "workflow_id" == .str "statement-construction" && get child "status" == .str "failed"
    && get child "current_step_id" == .str "bind-parent" && (entries steps).map (·.1) == ["bind-parent"]
    && get step "type" == .str "shell" && get step "status" == .str "failed"
    && match parsed with
      | none => false
      | some (id, module, name) =>
        match parents.lookup id with
        | none => false
        | some parent =>
          get parent "workflow_id" == .str "research-plan" && get parent "run_id" == .str id
            && match native parent with
              | .error _ => false
              | .ok state =>
                match state.steps.lookup "bind-lean-statement" with
                | none => false
                | some bound =>
                  bound.kind == "shell" && bound.status == "completed"
                    && match shellData bound.output with
                      | .ok (0, data) =>
                        match check statementBinding data with
                        | .ok binding => !separateConstruction binding module name
                        | .error _ => false
                      | _ => false

def constructionAssignment (unit : String) : IO Json := do
  let pieces := unit.splitOn ":"
  if pieces.length != 4 || pieces.head? != some "construction" then
    refused "Expected construction:PARENT:Module:Declaration"
  let parent := pieces.getD 1 ""
  let module := pieces.getD 2 ""
  let name := pieces.getD 3 ""
  if !leanNamed module || !leanNamed name then refused s!"Invalid LeanName in {unit}"
  let state ← runState parent
  let binding ← statementInputs state
  let directory ← runDirectory parent
  let steps := (text (get state.record "current_step_id")).splitOn ":"
  let live := (state.status == "paused" && steps.contains "formalize-statement")
    || (state.status == "failed" && steps.contains "check-lean-statement")
  if state.id != parent || !(state.given "block_reason").isEmpty || (← Stage.isFile (directory / "block")) || !live
      || !separateConstruction binding module name then
    refused "A construction belongs to a live statement gate and has its own module and declaration"
  if (← completedShell state "bind-lean-statement" statementBinding) != binding then refused "Parent assignment changed"
  let missing := s!"Missing construction assignment for {name} in {parent}"
  let premises ← match ← (IO.FS.readFile (directory / "premises.json")).toBaseIO with
    | .ok content => match Json.parse content with
      | .ok found => pure found
      | .error _ => refused missing
    | .error _ => refused missing
  let assignment := get (get premises "constructions") name
  if assignment == .null then refused missing
  let stated := fun (key : String) => match get assignment key with
    | .str value => !Orchestrator.strip value == ""
    | _ => false
  if !(assignment matches .obj _) || get assignment "module" != .str module
      || !["source", "type", "consumer"].all stated then
    refused "The statement planner must bind the module, source, Lean type and consuming expression"
  return Json.mkObj [("parent", .str parent), ("module", .str module), ("name", .str name),
    ("target", get binding "proposition"), ("project", get binding "project"), ("assignment", assignment)]

def directoryOf (path : String) : String := Stage.parentOf path

def baseOf (path : String) : String := (path.splitOn "/").getLastD ""

def reviewedStatement (state : Native) : IO Json := do
  let source ← statementInputs state
  if (← completedShell state "bind-lean-statement" statementBinding) != source then
    refused "The statement workflow inputs changed after its statement assignment."
  discard <| completedShell state "check-lean-statement" statementArtifacts
  let review ← completedShell state "review-statement" acceptedReview
  let prepared ← completedShell state "prepare-statement-review" preparedReview
  let directory ← Driver.resolved (text (get prepared "directory"))
  let reviews := ((← runDirectory state.id) / "reviews").toString
  if !(directory == reviews || directory.startsWith (reviews ++ "/")) then
    refused "Use the producer's actual independent statement review."
  let request := directory ++ "/request.json"
  if (← Orchestrator.fileDigest request) != text (get prepared "request_sha256") then
    refused "The independently reviewed statement request changed."
  let record ← IO.ofExcept (check reviewRecord (← IO.ofExcept (Json.parse (← IO.FS.readFile request))))
  if get record "run_id" != .str state.id then refused "The statement review belongs to another workflow occurrence."
  let files := entries (get record "files")
  for (name, digest) in files do
    if (← Orchestrator.fileDigest (directory ++ "/" ++ name)) != text digest then
      refused ("Reviewed artifact changed: " ++ name)
  let statement := get record "statement"
  if picked statement ["project", "statement_module", "proposition"]
      != picked source ["project", "statement_module", "proposition"] then
    refused "The reviewed native statement differs from its assigned declaration."
  let challenges := ["proved", "refuted"].flatMap fun name =>
    let challenge := get (get statement "outcomes") name
    ["config", "challenge_export", "challenge_source"].map fun key => text (get challenge key)
  let paths := (["statement_export", "statement_check", "statement_source", "proposition_print"].map fun key =>
      text (get statement key))
    ++ (entries (get statement "project_inputs")).map (fun pair => text pair.2) ++ challenges
  for path in paths do
    let parent ← Driver.resolved (directoryOf path)
    if !(← Stage.isFile path) || parent != directory || !(files.any fun pair => pair.1 == baseOf path) then
      refused "Use the independently reviewed producer artifacts."
  return Json.mkObj [("statement", statement), ("publication", get review "publication")]

def proofAssigned (state : Native) : IO Json := do
  if state.workflow != "research-plan" || !domains.contains (state.given "domain") then
    refused "Only a mathematical statement producer assigns its proof."
  discard <| completedShell state "verify-statement-publication" publicationResult
  let path := (← runDirectory state.id) / "proof.json"
  let parsed : IO Json := do
    IO.ofExcept (check proofAssignment (← IO.ofExcept (Json.parse (← IO.FS.readFile path))))
  match ← parsed.toBaseIO with
  | .ok found => return found
  | .error problem => refused s!"Invalid proof.json for {state.id}: {problem}"

def recordedAssignment (state : Native) : IO Json := do
  match state.steps.lookup "record-proof-assignment" with
  | none => refused s!"The statement run {state.id} lacks a valid proof assignment."
  | some step =>
    if step.kind != "shell" || step.status != "completed" then
      refused s!"Native workflow {state.id} has no successful record-proof-assignment output."
    match shellData step.output with
    | .ok (0, data) =>
      match check proofAssignment data with
      | .ok found => return found
      | .error _ => refused s!"The statement run {state.id} lacks a valid proof assignment."
    | .ok _ => refused s!"Native workflow {state.id} failed at record-proof-assignment."
    | .error _ => refused s!"The statement run {state.id} lacks a valid proof assignment."

def leanVersion (project : String) : IO String := do
  return Orchestrator.strip (← capture project "lake" ["env", "lean", "--version"])

def statementOutput (run : String) (assignment proof : Json) : IO Json := do
  let state ← runState run
  if state.workflow != "research-plan" || state.status != "completed" then
    refused "Mathematical proof requires a completed statement workflow."
  if state.id != run then refused "The statement run identifier changed."
  let directory ← runDirectory run
  let all := (directory.parent.getD ".")
  for entry in ← all.readDir do
    let path := entry.path / "state.json"
    if ← Stage.isFile path then
      let other ← IO.ofExcept (Json.parse (← IO.FS.readFile path))
      if get (get other "inputs") "supersedes" == .str run then refused "The statement run has been superseded."
  if (← recordedAssignment state) != proof then
    refused "The solution module and budget must equal the completed statement run’s proof assignment."
  let source ← statementInputs state
  let bound := ["feature_directory", "task_ids", "plan_revision", "domain"]
  if picked (get source "binding") bound != picked assignment bound then
    refused "The completed statement workflow belongs to a different assigned task or approved revision."
  let result ← reviewedStatement state
  discard <| completedShell state "verify-statement-publication" publicationResult
  let statement := get result "statement"
  if (← leanVersion (text (get statement "project"))) != text (get statement "lean_version") then
    refused "The proof runtime must use the statement workflow's Lean toolchain."
  return result

def proofInputs (state : Native) : IO Json := do
  if state.workflow != "research-task" || !domains.contains (state.given "domain") then
    refused "Only the mathematical proof workflow consumes a completed statement."
  if ["lean_project", "statement_module", "proposition"].any fun key => !(state.given key).isEmpty then
    refused "The statement workflow supplies the proposition."
  let producer ← state.input "statement_run"
  if producer.isEmpty then refused "Mathematical proof requires --statement-run for a completed statement workflow."
  let ready ← completedShell state "read-mathematical-task" readyResult
  if get ready "ready" != .bool true then
    refused ("The approved task allocation is not ready: " ++ text (get ready "reason"))
  if (state.steps.lookup "check-mathematical-task-authority").isSome then
    let again ← completedShell state "check-mathematical-task-authority" readyResult
    if get again "ready" != .bool true then
      refused ("The approved task allocation changed: " ++ text (get again "reason"))
  let assignment ← IO.ofExcept (check mathAssignment (← state.inputRecord assignmentInputs))
  let module ← state.input "solution_module"
  let wanted ← IO.ofExcept (check proofAssignment
    (Json.mkObj [("solution_module", .str module), ("budget", .str (← state.input "attempt_budget"))]))
  let reviewed ← statementOutput producer assignment wanted
  let result := (get reviewed "statement").mergeObj (Json.mkObj [("statement_run", .str producer),
    ("solution_module", .str module), ("binding", assignment), ("publication", get reviewed "publication")])
  let result ← IO.ofExcept (check proofBinding result)
  if (state.steps.lookup "bind-lean-proof").any fun step => step.status == "completed" then
    if (← completedShell state "bind-lean-proof" proofBinding) != result then
      refused "Consume the original statement output and task assignment unchanged."
  return result

def indented (value : Json) : String := value.pretty 2

def proofConfig (state : Native) : IO Json := do
  let bound ← proofInputs state
  let choice ← IO.ofExcept (check gateChoice (← state.step "solve-mathematical-task").output)
  let chosen := text (get choice "choice")
  let challenge := get (get bound "outcomes") chosen
  let config ← IO.ofExcept (check comparatorConfiguration
    (← IO.ofExcept (Json.parse (← IO.FS.readFile (text (get challenge "config"))))))
  if get config "challenge_module" != get challenge "challenge_module" || get config "theorem_names" != toJson ["result"]
      || get config "definition_names" != Json.arr #[] || get config "permitted_axioms" != toJson permittedAxioms then
    refused "Preserve the native challenge configuration."
  let directory ← runDirectory state.id
  let path := directory / "comparator.json"
  IO.FS.writeFile path (indented (config.mergeObj (Json.mkObj [("solution_module", get bound "solution_module")])) ++ "\n")
  return Json.mkObj [("project", get bound "project"), ("config", .str path.toString),
    ("challenge_export", get challenge "challenge_export"), ("outcome", .str chosen),
    ("solution_module", get bound "solution_module"),
    ("solution_export", .str (directory / "solution.ndjson").toString), ("export_targets", get bound "export_targets")]

def under (root path : String) : Option String :=
  if path == root then some "" else Stage.after (root ++ "/") path

def leanSources (project module : String) : IO (List String) := do
  let imports ← IO.ofExcept (Json.parse (← capture project "lake" ["query", "--json", s!"+{module}:transImports"]))
  let modules := Stage.unique (module :: (rows imports).map text)
  let queried ← capture project "lake" (["query", "--json"] ++ modules.map fun name => s!"+{name}:lean")
  let mut paths : List String := []
  for line in queried.splitOn "\n" do
    if !(Orchestrator.strip line).isEmpty then paths := paths ++ [text (← IO.ofExcept (Json.parse line))]
  let root := Orchestrator.strip (← capture project "git" ["rev-parse", "--show-toplevel"])
  let nativeRoot := Orchestrator.strip (← capture project "lake" ["env", "git", "rev-parse", "--show-toplevel"])
  let mut owned : List String := []
  for path in paths do
    if let some relative := under nativeRoot path then
      if !(relative.splitOn "/").contains ".lake" then
        owned := owned ++ [Orchestrator.strip (← capture project "realpath" ["-e", root ++ "/" ++ relative])]
  if (paths.head?.bind (under nativeRoot)).isNone || owned.isEmpty then
    refused "The submitted Lean module must be source owned by lean-categories."
  for name in ["lakefile.toml", "lakefile.lean", "lake-manifest.json", "lean-toolchain"] do
    if ← Stage.isFile (project ++ "/" ++ name) then owned := owned ++ [project ++ "/" ++ name]
  let mut relative : List String := []
  for path in owned do
    match under root path with
    | some found => relative := relative ++ [found]
    | none => refused s!"'{path}' is not in the subpath of '{root}'"
  discard <| capture root "git" (["ls-files", "--error-unmatch", "--"] ++ relative)
  if !(← capture root "git" (["status", "--porcelain", "--untracked-files=all", "--"] ++ relative)).isEmpty then
    refused "Commit the actual Lean source and its owned dependencies before checking or publishing it."
  return owned

def headOf (project : String) : IO String := do
  return Orchestrator.strip (← capture project "git" ["rev-parse", "HEAD"])

def withoutSuffix (path : String) : String :=
  let parts := path.splitOn "."
  if parts.length ≤ 1 then path else ".".intercalate parts.dropLast

def exportLeanSource (project module : String) (targets : List String) (directory target : String) : IO String := do
  let sources ← leanSources project module
  let root := Orchestrator.strip (← capture project "git" ["rev-parse", "--show-toplevel"])
  let revision ← headOf project
  shown project ["lake", "build", s!"+{module}:olean"]
  let inner := "/".intercalate (module.splitOn ".") ++ ".lean"
  let source := directory ++ "/" ++ inner
  IO.FS.createDirAll (directoryOf source)
  let first := (under root (sources.headD "")).getD ""
  let stored ← IO.Process.output { cmd := "sh", args := #["-c", "git show \"$1\" > \"$2\"", "sh", revision ++ ":" ++ first, source], cwd := some project }
  if stored.exitCode != 0 then refused (Orchestrator.strip stored.stderr)
  let nativeDirectory := Orchestrator.strip (← capture project "lake" ["env", "realpath", "-e", directory])
  let nativeSource := nativeDirectory ++ "/" ++ inner
  shown project ["lake", "env", "lean", "-R", nativeDirectory, "-o", withoutSuffix nativeSource ++ ".olean", nativeSource]
  let leanPath := Orchestrator.strip (← capture project "lake" ["env", "printenv", "LEAN_PATH"])
  let exported ← IO.Process.spawn { cmd := "sh", args := (["-c", "out=$1; shift; exec \"$@\" > \"$out\"", "sh", target, "lake", "env", "env", s!"LEAN_PATH={nativeDirectory}:{leanPath}", "leanexport", module, "--"] ++ targets).toArray, cwd := some project, stdin := .null }
  let code ← exported.wait
  if code != 0 then refused s!"Command 'lake env env leanexport {module}' returned non-zero exit status {code}."
  if (← leanSources project module) != sources || (← headOf project) != revision then
    refused "The owned source changed during native compilation."
  return revision

def proofExport (state : Native) : IO Json := do
  let result ← proofConfig state
  let directory ← runDirectory state.id
  let revision ← exportLeanSource (text (get result "project")) (text (get result "solution_module"))
    (Reap.names (get result "export_targets")) (directory / "compiled-solution").toString
    (text (get result "solution_export"))
  return result.mergeObj (Json.mkObj [("source_revision", .str revision)])

def ownerPublication (project revision : String) : IO Json := do
  let listed ← capture project "git" ["ls-remote", "--exit-code", "origin", "refs/heads/main"]
  let remote := ((Driver.squeezed (Orchestrator.strip listed)).splitOn " ").headD ""
  if !(← silent project "git" ["cat-file", "-e", remote ++ "^{commit}"]) then
    shown project ["git", "fetch", "--no-tags", "--no-write-fetch-head", "--no-auto-maintenance", "origin", "refs/heads/main"]
  if !(← passes project "git" ["merge-base", "--is-ancestor", revision, remote]) then
    refused "The checked Lean source is not published on the owning origin/main."
  IO.ofExcept (check publicationResult (Json.mkObj [("verified", .bool true), ("project", .str project),
    ("revision", .str revision), ("ref", .str "refs/heads/main"), ("remote_revision", .str remote)]))

def statementPublication (state : Native) : IO Json := do
  let statement := get (← reviewedStatement state) "statement"
  let project ← leanProject (text (get statement "project"))
  if (← leanVersion project) != text (get statement "lean_version") then
    refused "Publish with the statement workflow's Lean toolchain."
  let directory ← runDirectory state.id
  let current := (directory / "published-statement.ndjson").toString
  let revision ← exportLeanSource project (text (get statement "statement_module")) [text (get statement "proposition")]
    (directory / "published-statement").toString current
  if (← IO.FS.readBinFile current) != (← IO.FS.readBinFile (text (get statement "statement_export"))) then
    refused "The published statement differs from the reviewed proposition."
  ownerPublication project revision

def proofPublication (state : Native) : IO Json := do
  let bound ← proofInputs state
  let checked ← completedShell state "check-published-lean-result" checkedProof
  let project ← leanProject (text (get bound "project"))
  let sources ← leanSources project (text (get bound "solution_module"))
  let revision ← headOf project
  let source := text (get checked "source_revision")
  if revision != source then
    if !(← passes project "git" ["merge-base", "--is-ancestor", source, revision])
        || !(← passes project "git" (["diff", "--quiet", source, revision, "--"] ++ sources)) then
      refused "The published source differs from the checked source."
  ownerPublication project source

def attempt (run : String) (budget : Int) (used : Nat) : Json :=
  Json.mkObj [("run",.str run),("used",toJson used),("budget",toJson budget),
    ("remaining",toJson (budget - used))]

def countAttempt (state : Native) : IO Json := do
  let some budget := (← state.input "attempt_budget").toNat?
    | refused "Expected a nonnegative integer attempt_budget"
  let ledger := (← runDirectory state.id) / "attempt-count.jsonl"
  let stream ← IO.FS.Handle.mk ledger .append
  stream.lock
  try
    let prior ← Stage.jsonLines ledger
    for (entry,i) in prior.zipIdx do
      unless entry == attempt state.id budget (i+1) do refused s!"Invalid attempt record {i+1} in {ledger}"
    let next := attempt state.id budget (prior.length+1)
    stream.putStrLn next.compress
    stream.flush
    return next
  finally stream.unlock

def reductionAxioms (report : String) : Option (List String) := do
  let rows ← (report.splitOn "\n").filter (!blank ·) |>.mapM fun line => (Json.parse line).toOption
  let [details] := rows.filterMap fun row => do
    guard (get row "severity" == .str "information")
    let value ← (Json.parse (text (get row "data"))).toOption
    guard (get value "declaration" == .str "SpeckitReductionCheck.reduction")
    return value
    | none
  (details.getObjValAs? (List String) "axioms").toOption

/-- The file that checks a reduction. Each child is read as one hypothesis. A child that is the proposition
itself, or `False`, leaves nothing to prove by itself, so the file does not compile with it. -/
def reductionSource (module reduction proposition : String) (children : List String) : String :=
  let chain := " → ".intercalate ((children ++ [proposition]).map fun part => s!"({part})")
  let distinct := children.map fun child =>
    s!"example : True := by\n  fail_if_success (have : ({child}) → ({proposition}) := fun h => h)\n" ++
      s!"  fail_if_success (have : ({child}) → False := fun h => h)\n  trivial\n\n"
  s!"import Lean\nimport {module}\n\ntheorem SpeckitReductionCheck.reduction : {chain} :=\n  @{reduction}\n\n" ++
    String.join distinct ++ "run_cmd do\n" ++
    "  let target := `SpeckitReductionCheck.reduction\n" ++
    "  let names ← Lean.collectAxioms target\n" ++
    "  Lean.logInfo (Lean.Json.mkObj [(\"declaration\", .str target.toString), " ++
    "(\"axioms\", Lean.toJson (names.map (·.toString)))]).compress" ++ "\n"

def checkReduction (project module proposition : String) (plan : Json) (directory : System.FilePath)
    (revision : String) : IO Json := do
  let children := (rows (get plan "children")).map fun entry => text (get entry "proposition")
  let source := directory / "ReductionCheck.lean"
  IO.FS.writeFile source (reductionSource module (text (get plan "reduction")) proposition children)
  let log := directory / "reduction-check.log"
  let code ← logged project log.toString ["lake", "env", "lean", "--json", (← IO.FS.realPath source).toString]
  let report ← IO.FS.readFile log
  IO.eprint report
  let found := reductionAxioms report
  let reported := found.isSome
  let axioms := found.getD []
  return Json.mkObj [("checked", .bool (code == 0 && reported && axioms.all permittedAxioms.contains)),
    ("source_revision", .str revision), ("children", toJson children), ("axioms", toJson axioms)]

theorem checked_permitted {code : UInt32} {reported : Bool} {axioms : List String}
    (ok : (code == 0 && reported && axioms.all permittedAxioms.contains) = true) {name : String}
    (member : name ∈ axioms) : name ∈ permittedAxioms := by
  simp only [Bool.and_eq_true, List.all_eq_true] at ok
  simpa using ok.2 name member

def reduction (state : Native) : IO Json := do
  let bound ← proofInputs state
  let project ← leanProject (text (get bound "project"))
  let module := text (get bound "solution_module")
  discard <| leanSources project module
  let revision ← headOf project
  let directory ← runDirectory state.id
  let plan ← IO.ofExcept (check decomposition
    (← IO.ofExcept (Json.parse (← IO.FS.readFile (directory / "decomposition.json")))))
  shown project ["lake", "build", s!"+{module}:olean"]
  checkReduction project module (text (get bound "proposition")) plan directory revision

def compareProof (proof : Json) (report : String) : IO Json := do
  let log := withoutSuffix report ++ ".log"
  let code ← logged (text (get proof "project")) log ["lake", "comparator", "--config", text (get proof "config"),
    "--challenge-from-export", text (get proof "challenge_export"),
    "--solution-from-export", text (get proof "solution_export"), "--paranoid"]
  IO.eprint (← IO.FS.readFile log)
  if code != 0 then halt code
  let result := Json.mkObj [("exit_code", toJson (0 : Nat)), ("source_revision", get proof "source_revision")]
  IO.FS.writeFile report (result.compress ++ "\n")
  return result

def into (project target : String) (argv : List String) : IO Unit := do
  let child ← IO.Process.spawn { cmd := "sh", args := (["-c", "out=$1; shift; exec \"$@\" > \"$out\"", "sh", target] ++ argv).toArray, cwd := some project, stdin := .null }
  let code ← child.wait
  if code != 0 then
    let line := " ".intercalate argv
    refused s!"Command '{line}' returned non-zero exit status {code}."

def fed (project input : String) (cmd : String) (args : List String) : IO String := do
  let child ← IO.Process.spawn { cmd := cmd, args := args.toArray, cwd := some project, stdin := .piped, stdout := .piped }
  let (stream, child) ← child.takeStdin
  stream.putStr input
  stream.flush
  let out ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  let code ← child.wait
  let found ← IO.ofExcept out.get
  if code != 0 then
    IO.eprint found
    let line := " ".intercalate (cmd :: args)
    refused s!"Command '{line}' returned non-zero exit status {code}."
  return found

def substituted (template module proposition : String) : String :=
  (template.replace "$statement_module" module).replace "$proposition" proposition

def preparedStatement (templates : System.FilePath) (state : Native) : IO Json := do
  let bound ← completedShell state "bind-lean-statement" statementBinding
  let module := text (get bound "statement_module")
  let proposition := text (get bound "proposition")
  let project := (← IO.FS.realPath (text (get bound "project"))).toString
  let directory := (← runDirectory state.id) / "lean-statement"
  IO.FS.createDirAll directory
  let output ← Driver.resolved directory.toString
  let targets := get (← Orchestrator.load (templates / "toolchain.json")) "export_targets"
  let version ← leanVersion project
  shown project ["lake", "build", s!"+{module}:olean"]
  let printed ← fed project (substituted (← IO.FS.readFile (templates / "CheckStatement.lean.in")) module proposition)
    "lake" ["env", "lean", "--stdin"]
  let leanPath := Orchestrator.strip (← capture project "lake" ["env", "printenv", "LEAN_PATH"])
  let exporter := ["lake", "env", "env", s!"LEAN_PATH={output}:{leanPath}", "leanexport"]
  let place := fun (name : String) => output ++ "/" ++ name
  into project (place "statement.ndjson") (exporter ++ [module, "--", proposition])
  into project (place "statement-check.log") ["lake", "check", "--from-export", place "statement.ndjson", "--paranoid"]
  let source := text (← IO.ofExcept (Json.parse (← capture project "lake" ["query", "--json", s!"+{module}:lean"])))
  into project (place "statement-source.lean") ["lake", "env", "cat", source]
  IO.FS.writeFile (place "proposition.txt") printed
  let mut inputs : List (String × Json) := []
  for name in ["lakefile.toml", "lakefile.lean", "lake-manifest.json", "lean-toolchain"] do
    if ← Stage.isFile (project ++ "/" ++ name) then
      IO.FS.writeBinFile (place name) (← IO.FS.readBinFile (project ++ "/" ++ name))
      inputs := inputs ++ [(name, .str (place name))]
  let mut outcomes : List (String × Json) := []
  for result in ["proved", "refuted"] do
    let configuration ← IO.FS.readFile (templates / s!"{result}.json")
    let challenge := text (get (← IO.ofExcept (Json.parse configuration)) "challenge_module")
    IO.FS.writeFile (place s!"{challenge}.lean")
      (substituted (← IO.FS.readFile (templates / s!"{challenge}.lean.in")) module proposition)
    shown project ["lake", "env", "lean", "-R", output, "-o", place s!"{challenge}.olean", place s!"{challenge}.lean"]
    into project (place s!"{result}.ndjson") (exporter ++ [challenge, "--"] ++ Reap.names targets)
    IO.FS.writeFile (place s!"{result}.json") configuration
    outcomes := outcomes ++ [(result, Json.mkObj [("challenge_module", .str challenge),
      ("challenge_source", .str (place s!"{challenge}.lean")), ("challenge_export", .str (place s!"{result}.ndjson")),
      ("config", .str (place s!"{result}.json"))])]
  IO.ofExcept (check statementArtifacts (Json.mkObj [("project", .str project), ("statement_module", .str module),
    ("proposition", .str proposition), ("lake", .str "lake"), ("lean_version", .str version),
    ("theorem_name", .str "result"), ("statement_export", .str (place "statement.ndjson")),
    ("statement_check", .str (place "statement-check.log")), ("statement_source", .str (place "statement-source.lean")),
    ("proposition_print", .str (place "proposition.txt")), ("project_inputs", Json.mkObj inputs),
    ("export_targets", targets), ("outcomes", Json.mkObj outcomes)]))

def constructionPublication (state : Native) : IO Json := do
  let current ← constructionAssignment (state.given "work_unit")
  let directory ← runDirectory state.id
  let frozen := get (get (get (get state.record "step_results") "bind-parent") "output") "data"
  if frozen != current then refused "Construction assignment changed since binding"
  let project := text (get current "project")
  let target := (directory / "construction.ndjson").toString
  let revision ← exportLeanSource project (text (get current "module")) [text (get current "name")]
    (directory / "source").toString target
  shown project ["lake", "check", "--from-export", target, "--paranoid"]
  ownerPublication project revision

def uncovered (assigned required : List String) : List String := assigned.filter fun name => !required.contains name

theorem uncovered_none {assigned required : List String} (ok : uncovered assigned required = []) {name : String}
    (member : name ∈ assigned) : name ∈ required := by
  simp only [uncovered, List.filter_eq_nil_iff] at ok
  simpa using ok name member

def index (value : Json) : Option Nat :=
  match value with
  | .num found => if found.exponent == 0 && found.mantissa ≥ 0 then some found.mantissa.toNat else none
  | _ => none

def exported (names : Std.HashMap Nat String) (row : Json) : Std.HashMap Nat String × List String :=
  let part := get row "str"
  let grown := match index (get row "in"), index (get part "pre") with
    | some own, some before =>
      if !(part matches .obj _) then names else
      match names[before]? with
      | some stem => names.insert own ((if stem.isEmpty then "" else stem ++ ".") ++ text (get part "str"))
      | none => names
    | _, _ => names
  let named := fun (value : Json) => ((index (get value "name")).bind fun found => grown[found]?).toList
  let declared := ["def", "opaque", "thm"].flatMap fun key => named (get row key)
  (grown, declared ++ (rows (get (get row "inductive") "types")).flatMap named)

def unexported (file : System.FilePath) (required : List String) : IO (List String) := do
  let stream ← IO.FS.Handle.mk file .read
  let mut names : Std.HashMap Nat String := (∅ : Std.HashMap Nat String).insert 0 ""
  let mut unused := required
  let mut line ← stream.getLine
  while !line.isEmpty do
    let (grown, found) := exported names (← IO.ofExcept (Json.parse line))
    names := grown
    unused := unused.filter fun name => !found.contains name
    line ← stream.getLine
  return unused

def ordered (names : List String) : List String := names.mergeSort fun a b => !decide (b < a)

def statementConstructions (state : Native) : IO Json := do
  let bound ← completedShell state "bind-lean-statement" statementBinding
  let project := text (get bound "project")
  let directory ← runDirectory state.id
  let assigned := get (← Orchestrator.load (directory / "premises.json")) "constructions"
  if !(assigned matches .obj _) then refused "Expected the constructions keyed by declaration"
  let mut required : List String := []
  for entry in (← Stage.runs.readDir).toList do
    if ← Stage.isFile (entry.path / "state.json") then
      let child ← Orchestrator.load (entry.path / "state.json")
      let unit := text (get (get child "inputs") "work_unit")
      if get child "workflow_id" == .str "statement-construction" && unit.startsWith s!"construction:{state.id}:" then
        if !rejectedSelfReference child [(state.id, state.record)] then
          let run := text (get child "run_id")
          if get child "status" != .str "completed" then refused ("Finish the assigned construction " ++ run)
          let artifact := get (get (get (get child "step_results") "verify-construction") "output") "data"
          if !truthy (get artifact "verified") || get artifact "project" != .str project then
            refused ("Unpublished construction " ++ run)
          if !(← passes project "git" ["merge-base", "--is-ancestor", text (get artifact "revision"), "HEAD"]) then
            refused ("The construction of " ++ run ++ " is not in the checked project")
          let frozen := get (get (get (get child "step_results") "bind-parent") "output") "data"
          let name := text (get frozen "name")
          if get frozen "target" != get bound "proposition" || get frozen "assignment" != get assigned name then
            refused ("Construction does not match the statement assignment: " ++ name)
          required := required ++ [name]
  let names := (entries assigned).map (·.1)
  if !(uncovered names required).isEmpty || !(uncovered required names).isEmpty then
    refused ("Missing checked construction: " ++ ", ".intercalate (ordered (uncovered names required)))
  if !required.isEmpty then
    let unused ← unexported (directory / "lean-statement" / "statement.ndjson") required.eraseDups
    if !unused.isEmpty then
      refused ("Missing from the checked proposition's dependency export: " ++ ", ".intercalate (ordered unused))
  return Json.mkObj [("constructions", toJson (ordered names))]

def actions : List (String × (Native → IO Json)) :=
  [("proof-assignment", proofAssigned), ("statement-inputs", statementInputs), ("proof-inputs", proofInputs),
   ("proof-config", proofConfig), ("proof-export", proofExport), ("statement-publication", statementPublication),
   ("proof-publication", proofPublication), ("construction-publication", constructionPublication),
   ("statement-constructions", statementConstructions)]

def reason (problem : IO.Error) : String :=
  let message := toString problem
  match Stage.after "\x00" message with
  | some code => code
  | none => message

def checkProof (run report : String) (attempt : Bool) : IO Unit := do
  let work : IO Json := do compareProof (← proofExport (← runState run)) report
  if !attempt then
    IO.println (← work).compress
    return
  match ← work.toBaseIO with
  | .ok result => IO.println ((Json.mkObj [("accepted", .bool true)]).mergeObj result).compress
  | .error problem => IO.println (Json.mkObj [("accepted", .bool false), ("reason", .str (reason problem))]).compress

def checkedReduction (run : String) : IO Unit := do
  let work : IO Json := do reduction (← runState run)
  match ← work.toBaseIO with
  | .ok result => IO.println result.compress
  | .error problem => IO.println (Json.mkObj [("checked", .bool false), ("reason", .str (reason problem))]).compress

end OpenMath.Proof
