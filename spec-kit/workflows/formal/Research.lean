import Contract
import Collect
import Receiving

open Lean

namespace OpenMath.Research

open Wire Orchestrator Collect

def exposed : String := "Independent review did not preserve its context boundary; preserve the finding and obtain a fresh independent assignment. A retry cannot erase this exposure."

def reject {α : Type} (message : String) : IO α := throw (IO.userError message)

def demand (condition : Bool) (message : String) : IO Unit := do
  unless condition do reject message

def demandAll (checks : List (Bool × String)) : IO Unit := do
  if let some message := refusal checks then reject message

def record (value : Json) (label : String) : IO Json :=
  match value with
  | .obj _ => pure value
  | _ => reject s!"{label} must be a JSON object"

def array (value : Json) (label : String) : IO (List Json) :=
  match value with
  | .arr items => pure items.toList
  | _ => reject s!"{label} must be a JSON array"

def string (value : Json) (label : String) : IO String :=
  match value with
  | .str found => if blank found then reject s!"{label} must be a nonempty string" else pure found
  | _ => reject s!"{label} must be a nonempty string"

def field (value : Json) (key : String) : IO Json :=
  match value.getObjVal? key with
  | .ok found => pure found
  | .error _ => reject s!"'{key}'"

def fetch (value : Json) (key : String) (fallback : Json) : Json :=
  if has value key then get value key else fallback

def nothing : Json := .arr #[]

def without (value : Json) (key : String) : Json :=
  Json.mkObj ((entries value).filter (·.1 != key))

def loadRecord (path : String) : IO Json := do
  record (← load path) path

def valueDigest (value : Json) : IO String := sha256 (Contract.canonical value)

def isFile (path : String) : IO Bool := do
  let file : System.FilePath := path
  return (← file.pathExists) && !(← file.isDir)

def unique : IO String := do
  return (strip (← IO.FS.readFile "/proc/sys/kernel/random/uuid")).replace "-" ""

/-- Write a new record. The record is complete when its name exists, also if the process stops. -/
def saveNew (path : String) (value : Json) : IO Unit := do
  let file : System.FilePath := path
  if let some parent := file.parent then IO.FS.createDirAll parent
  demand (!(← file.pathExists)) s!"File exists: {path}"
  let pending := s!"{path}.{← unique}.pending"
  IO.FS.writeFile pending (value.pretty ++ "\n")
  IO.FS.rename pending file

def now : IO String := do
  let out ← IO.Process.output { cmd := "date", args := #["-u", "+%Y-%m-%dT%H:%M:%S.%6N+00:00"] }
  return strip out.stdout

def resolve (path : String) : IO String := do
  let out ← IO.Process.output { cmd := "realpath", args := #["-m", "--", path] }
  demand (out.exitCode == 0) s!"Cannot resolve {path}"
  return String.ofList (out.stdout.toList.reverse.dropWhile (· == '\n')).reverse

def inside (path : String) (roots : List String) : Bool :=
  roots.any fun root => path == root || path.startsWith (root ++ "/")

theorem inside_root (path : String) (roots : List String) (member : path ∈ roots) :
    inside path roots = true := by
  simp only [inside, List.any_eq_true, Bool.or_eq_true, beq_iff_eq]
  exact ⟨path, member, Or.inl rfl⟩

def existing (value : Json) (base : String) (roots : List String) : IO String := do
  let stated ← string value "artifact path"
  let path ← resolve (if stated.startsWith "/" then stated else base ++ "/" ++ stated)
  demand (inside path roots) s!"Artifact outside the declared roots: {path}"
  demand (← isFile path) s!"Missing artifact: {path}"
  return path

def scopeChars : List Char → Bool
  | first :: rest => first.isAlphanum && decide (rest.length ≤ 159)
    && rest.all fun c => c.isAlphanum || c == '_' || c == '.' || c == '-'
  | [] => false

theorem scopeChars_bounded {name : List Char} (ok : scopeChars name = true) :
    0 < name.length ∧ name.length ≤ 160 := by
  cases name with
  | nil => simp [scopeChars] at ok
  | cons first rest =>
    simp only [scopeChars, Bool.and_eq_true, decide_eq_true_eq] at ok
    simp only [List.length_cons]
    omega

def scopeId (name : String) : Bool := scopeChars name.toList

/-- The workflows compose a scope from the scope of the parent, a scope_id and a run id, so its length
has no bound. A longer one keeps its start and gets the digest of the whole. -/
def bounded (name digest : String) : String :=
  if name.length ≤ 160 then name else String.ofList (name.toList.take 95) ++ "-" ++ digest

def identifier (part : String) : Bool :=
  match part.toList with
  | first :: rest => (first.isAlpha || first == '_')
    && rest.all fun c => c.isAlphanum || c == '_' || c == '\''
  | [] => false

def moduleName (name : String) : Bool := (name.splitOn ".").all identifier

def remaining (used limit : Nat) : Nat := limit - used

def available (used limit : Nat) : Bool := decide (used < limit)

theorem spent_unavailable (used limit : Nat) :
    remaining used limit = 0 ↔ available used limit = false := by
  simp only [remaining, available, decide_eq_false_iff_not]
  omega

structure Scope where
  root : String
  campaign : String
  scope : String
  stage : String
  inputs : Json

structure Bound where
  contract : Json
  project : String
  roots : List String

def setting (name : String) : IO String := do
  let some value ← IO.getEnv name | reject s!"'{name}'"
  return value

def parsed (name fallback : String) : IO Json := do
  IO.ofExcept (Json.parse ((← IO.getEnv name).getD fallback))

def environment (root : String) : IO Scope := do
  let campaign ← resolve (← setting "MR_CAMPAIGN_DIR")
  let composed ← setting "MR_SCOPE_ID"
  let scope := bounded composed (← valueDigest composed)
  let stage ← setting "MR_STAGE"
  demand (scopeId scope) "Invalid scope ID"
  let stated ← record (← parsed "MR_INPUT_JSON" "{}") "MR_INPUT_JSON"
  let inputs := [("subject", empty), ("materials", nothing), ("receipts", nothing)].foldl
    (fun found (key, fallback) => if has found key then found else found.setObjVal! key fallback) stated
  return { root := ← resolve root, campaign, scope, stage, inputs }

def validate (root file schema : String) : IO Unit := do
  let out ← IO.Process.output
    { cmd := "uv", args := #["run", "--quiet", "--project", root, "jsonschema", "--error-format",
        "{error.json_path}: {error.message}; ", "-i", file, root ++ "/schemas/" ++ schema],
      env := #[("PYTHONWARNINGS", some "ignore")] }
  demand (out.exitCode == 0) (strip (out.stderr ++ out.stdout))

def validateValue (root : String) (value : Json) (schema : String) : IO Unit :=
  IO.FS.withTempFile fun handle path => do
    handle.putStr value.compress
    handle.flush
    validate root path.toString schema

/-- A review round needs one integration, and `campaign_rounds` limits the integrations. The rounds that the review
loop admits are limited by `review_rounds` and by one round more than the repairs. -/
def roundsCovered (campaign review repair : Nat) : Bool := min review (repair + 1) ≤ campaign

def contractAt (root campaign : String) : IO Bound := do
  let path := campaign ++ "/contract.json"
  let contract ← loadRecord path
  validate root path "contract.schema.json"
  let limits ← record (← field contract "bounds") "bounds"
  let limit := fun (name : String) => ((get limits name).getNat?.toOption).getD 0
  demand (roundsCovered (limit "campaign_rounds") (limit "review_rounds") (limit "repair_rounds"))
    s!"campaign_rounds is {limit "campaign_rounds"}. Each review round needs one integration: raise it to at least {min (limit "review_rounds") (limit "repair_rounds" + 1)}, or lower review_rounds or repair_rounds"
  let project ← resolve (← string (← field contract "project_root") "project_root")
  demand (← System.FilePath.isDir project) s!"Missing project: {project}"
  let sources ← (← array (← field contract "source_roots") "source_roots").mapM fun value => do
    resolve (← string value "source root")
  let roots := [project, campaign] ++ sources
  let target ← record (← field contract "target") "target"
  let bound ← existing (← field target "path") project roots
  demand (Json.str (← fileDigest bound) == get target "sha256")
    "Target changed. Restore the bound target or create a separately authorized contract; do not weaken this run."
  return { contract, project, roots }

def policyAt (root stage : String) : IO Json := do
  let policies ← loadRecord (root ++ "/schemas/stages.json")
  demand (has policies stage) s!"Unknown research stage: {stage}"
  record (get policies stage) stage

/-- The allowance of a stage that has used some of its iterations, as the packet and the context record it. -/
def granted (used limit : Nat) : Json :=
  Json.mkObj [("iteration", (used + 1 : Nat)), ("iteration_limit", limit),
    ("remaining", remaining used limit), ("available", available used limit)]

/-- Whether an allowance lets the stage start one more iteration. -/
def grants (budget : Json) : Bool := get budget "available" == .bool true

def allowance (root campaign scope stage : String) (bounds : Json) : IO Json := do
  let directory : System.FilePath := campaign ++ "/packets/" ++ scope
  let mut used := 0
  if ← directory.isDir then
    for entry in ← directory.readDir do
      if entry.fileName.startsWith (stage ++ "-") && (← isFile (entry.path / "manifest.json").toString) then
        used := used + 1
  let bound := get (← policyAt root stage) "bound"
  let stated ← if truthy bound then field bounds (text bound) else pure (1 : Json)
  let some limit := stated.getNat?.toOption | reject "The stage allowance must be an integer"
  return granted used limit

def receiptPaths (value : Json) : IO (List String) := do
  (← array value "receipts").mapM fun item => do resolve (← string item "receipt path")

def subjectFields : List String :=
  ["statement", "proof", "formal_target", "formal_proof", "manuscript", "statement_surface"]

def subjectKinds : List (String × String) :=
  [("statement", "statement"), ("proof", "candidate_proof"), ("formal_target", "formal_target"),
    ("formal_proof", "formal_proof"), ("manuscript", "manuscript"), ("statement_surface", "statement_surface")]

/-- The part of the subject that a stage may not read and whose content the given file repeats. A file that the
subject also presents as a part which the stage may read is no copy: a manuscript can be the proof. -/
def withheld (allowed : List String) (fingerprints : Json) (digest : String) : Option String :=
  let repeated := subjectKinds.filter fun part => get fingerprints part.1 == .str digest
  if repeated.any (allowed.contains ·.2) then none else (repeated.head?).map (·.1)

def subjectFingerprints (subject : Json) (base : String) (roots : List String) : IO Json := do
  let mut found : List (String × Json) := []
  for name in subjectFields do
    if has subject name then
      found := found ++ [(name, .str (← fileDigest (← existing (get subject name) base roots)))]
  let dependencies ← array (fetch subject "dependencies" nothing) "subject dependencies"
  let digests ← dependencies.mapM fun path => do fileDigest (← existing path base roots)
  let ordered := digests.mergeSort fun a b => !decide (b < a)
  return Json.mkObj (found ++ [("dependencies", .str (← valueDigest (toJson ordered)))])

partial def rewrite (change : Json → IO String) (result : Json) : IO Json := do
  let mut out := result
  for name in ["evidence", "materials"] do
    let updated ← (← array (fetch result name nothing) name).mapM fun raw => do
      let item ← record raw name
      return item.setObjVal! "path" (.str (← change (← field item "path")))
    if has result name then out := out.setObjVal! name (.arr updated.toArray)
  let subject ← record (fetch result "subject" empty) "subject"
  let mut changed := subject
  for key in subjectFields do
    if has subject key then changed := changed.setObjVal! key (.str (← change (get subject key)))
  if has result "subject" then out := out.setObjVal! "subject" changed
  let deliverables ← record (fetch result "deliverables" empty) "deliverables"
  let delivered ← (entries deliverables).mapM fun (key, value) => do
    return (key, Json.str (← change value))
  if has result "deliverables" then out := out.setObjVal! "deliverables" (Json.mkObj delivered)
  let dispositions ← record (fetch result "dispositions" empty) "dispositions"
  let disposed ← (entries dispositions).mapM fun (key, value) => do
    let disposition ← record value "disposition"
    return (key, disposition.setObjVal! "evidence" (.str (← change (← field disposition "evidence"))))
  if has result "dispositions" then out := out.setObjVal! "dispositions" (Json.mkObj disposed)
  let items ← (← array (fetch result "items" nothing) "items").mapM fun raw => do
    rewrite change (← record raw "item")
  if has result "items" then out := out.setObjVal! "items" (.arr items.toArray)
  return out

partial def subjects (change : Json → IO Json) (result : Json) : IO Json := do
  let updated ← change (← record (fetch result "subject" empty) "subject")
  let mut out := if has result "subject" then result.setObjVal! "subject" updated else result
  let items ← (← array (fetch result "items" nothing) "items").mapM fun raw => do
    subjects change (← record raw "item")
  if has result "items" then out := out.setObjVal! "items" (.arr items.toArray)
  return out

/-- Check a receipt and everything that it depends on. `done` holds the receipts that were checked before.
Each receipt is checked once, so the cost grows with the number of receipts and not with the number of paths. -/
partial def verifiedReceipt (campaign : String) (active : List String) (done : List (String × Json))
    (stated : String) : IO (List (String × Json) × Json) := do
  let path ← resolve stated
  if let some receipt := done.lookup path then return (done, receipt)
  demand (inside path [campaign ++ "/receipts"]) s!"Not a campaign receipt: {path}"
  demand (!active.contains path) "Circular receipt dependency"
  let receipt ← loadRecord path
  let stored ← string (← field receipt "digest") "receipt digest"
  demand ((← valueDigest (without receipt "digest")) == stored) s!"Receipt changed: {path}"
  demand (Json.str (← fileDigest (campaign ++ "/contract.json")) == (← field receipt "contract_digest"))
    "Receipt belongs to a different contract version"
  for entry in ← array (← field receipt "artifacts") "receipt artifacts" do
    let artifact ← record entry "artifact"
    let file ← string (← field artifact "path") "artifact path"
    unless (← isFile file) && Json.str (← fileDigest file) == (← field artifact "sha256") do
      reject s!"Changed or missing evidence: {file}"
  for entry in ← array (← field receipt "inputs") "receipt inputs" do
    let artifact ← record entry "input"
    let original ← string (← field artifact "source") "source"
    unless (← isFile original) && Json.str (← fileDigest original) == (← field artifact "sha256") do
      reject s!"Stale input: {original}. Reopen only its affected uses."
  let mut checked := done
  for dependency in ← receiptPaths (← field receipt "receipts") do
    checked := (← verifiedReceipt campaign (path :: active) checked dependency).1
  return ((path, receipt) :: checked, receipt)

def verifyReceipts (paths : List String) (campaign : String) : IO (List Json) := do
  let mut done : List (String × Json) := []
  let mut receipts : List Json := []
  for path in paths do
    let (checked, receipt) ← verifiedReceipt campaign [] done path
    done := checked
    receipts := receipts ++ [receipt]
  return receipts

def native (project : String) (seconds : Nat) (arguments : Array String) : IO IO.Process.Output := do
  let out ← IO.Process.output
    { cmd := "timeout", args := #[toString seconds, "speckit-flow"] ++ arguments, cwd := some project,
      env := #[("SPECIFY_INIT_DIR", some project)] }
  demand (out.exitCode != 127) "speckit-flow is required for mathematical acceptance"
  return out

def nativeInputs (root : String) (binding : Json) (expected : String) : IO Json := do
  validateValue root binding "proof-binding.schema.json"
  let run ← string (← field binding "run_id") "formal run_id"
  let project ← resolve (← string (← field binding "project_root") "formal project_root")
  demand (← System.FilePath.isDir project) "The formal proof project does not exist"
  let bound ← native project 120 #["proof-inputs", run]
  demand (bound.exitCode == 0) s!"Cannot read the bound native proposition: {bound.stderr}\n{bound.stdout}"
  let actual ← record (← IO.ofExcept (Json.parse bound.stdout)) "native proof inputs"
  demand (Json.str (← valueDigest actual) == (← field binding "inputs_digest"))
    "The native formal statement binding changed"
  demand ((← field binding "target_digest") == .str expected) "Formal binding refers to another intended target"
  return actual

def nativeProof (root : String) (binding : Json) (campaign expected formalTarget : String) : IO Json := do
  let bound ← nativeInputs root binding expected
  demand ((← fileDigest (← string (← field bound "statement_source") "native formal statement")) == formalTarget)
    "The semantic review did not inspect the actual bound native statement"
  let run ← string (← field binding "run_id") "formal run_id"
  let project ← resolve (← string (← field binding "project_root") "formal project_root")
  let configured ← native project 120 #["proof-config", run]
  demand (configured.exitCode == 0) s!"Cannot read native proof polarity: {configured.stderr}"
  let configuration ← record (← IO.ofExcept (Json.parse configured.stdout)) "native proof configuration"
  demand ((← field configuration "outcome") == (← field binding "outcome"))
    "Native proof polarity differs from the claimed conclusion"
  let verification := s!"{campaign}/verification/{← unique}"
  IO.FS.createDirAll verification
  let report := verification ++ "/native-proof-check.json"
  let checked ← native project 600 #["check-proof", run, "--report", report]
  IO.FS.writeFile (verification ++ "/stdout.txt") checked.stdout
  IO.FS.writeFile (verification ++ "/stderr.txt") checked.stderr
  demand (checked.exitCode == 0 && (← isFile report)) s!"Native proof comparison failed; retained logs: {verification}"
  let result ← loadRecord report
  let revision := text (get result "source_revision")
  demand (get result "exit_code" == (0 : Json) && revision.length == 40 && revision.all Contract.lowerHex)
    s!"Native proof comparison did not return its checked source revision: {report}"
  let again ← native project 120 #["proof-config", run]
  demand (again.exitCode == 0 && (Json.parse again.stdout).toOption == some configuration)
    "Native proof configuration changed during verification"
  return Json.mkObj [("report", report), ("sha256", .str (← fileDigest report)),
    ("inputs_digest", get binding "inputs_digest"), ("run_id", run), ("outcome", get configuration "outcome"),
    ("source_revision", revision)]

def padded (index : Nat) : String :=
  let digits := toString index
  String.ofList (List.replicate (3 - digits.length) '0') ++ digits

def baseName (path : String) : String := ((path : System.FilePath).fileName).getD ""

def frozenCopy (source destination : String) : IO Unit := do
  let out ← IO.Process.output { cmd := "install", args := #["-m", "444", "--", source, destination] }
  demand (out.exitCode == 0) (strip out.stderr)

def authoring : List String := ["explore", "repair", "formalize", "write", "simplify", "concept"]

def packet (root : String) : IO Json := do
  let scope ← environment root
  let campaign := scope.campaign
  let stage := scope.stage
  let bound ← contractAt scope.root campaign
  let contract := bound.contract
  let project := bound.project
  let roots := bound.roots
  let policy ← policyAt scope.root stage
  let bounds ← record (← field contract "bounds") "bounds"
  let shelf := s!"{campaign}/packets/{scope.scope}"
  IO.FS.createDirAll shelf
  let turn ← IO.FS.Handle.mk s!"{shelf}/{stage}.lock" .append
  turn.lock
  let budget ← allowance scope.root campaign scope.scope stage bounds
  demand (grants budget) s!"The {stage} iteration exceeds its authorized bound"
  let role ← string (← field policy "role") "role"
  let returnsTo := (← IO.getEnv "MR_RETURNS_TO").getD ""
  let receiver := Receiving.step returnsTo
  demand (returnsTo == "" || receiver.isSome) s!"No step receives a return as '{returnsTo}'"
  let mut inputs := scope.inputs
  if has inputs "role" then demand (get inputs "role" == .str role) s!"Stage {stage} requires {role}"
  let dependencies ← receiptPaths (fetch inputs "receipts" nothing)
  let verified ← verifyReceipts dependencies campaign
  let mut subject ← record (fetch inputs "subject" empty) "subject"
  if receiver == some .examinations then demandAll (Receiving.examinable subject)
  let binding := get inputs "formal_binding"
  if binding != .null then validateValue scope.root binding "proof-binding.schema.json"
  let target ← record (← field contract "target") "target"
  let mut nativeBound : Option Json := none
  if stage == "formalize"
      || (stage == "semantics" && [Json.str "prove", Json.str "settle"].contains (← field contract "goal")) then
    let found ← nativeInputs scope.root (← record binding "formal_binding")
      (← string (← field target "sha256") "target digest")
    let statement ← existing (← field found "statement_source") project roots
    subject := subject.setObjVal! "formal_target" (.str statement)
    inputs := inputs.setObjVal! "subject" subject
    nativeBound := some found
  let hashes ← subjectFingerprints subject project roots
  let allowed := (← array (← field policy "materials") "permitted material kinds").map text
  let mut materials ← array (fetch inputs "materials" nothing) "materials"
  if let some found := nativeBound then
    materials := materials ++ [Json.mkObj [("path", ← field found "proposition_print"), ("kind", "formal_target")]]
  materials := Json.mkObj [("path", ← field target "path"), ("kind", "target")] :: materials
  if has subject "statement" then
    materials := materials ++ [Json.mkObj [("path", get subject "statement"), ("kind", "statement")]]
  for (name, kind) in subjectKinds.drop 1 do
    if has subject name && allowed.contains kind then
      materials := materials ++ [Json.mkObj [("path", get subject name), ("kind", .str kind)]]
  let id ← unique
  let directory := s!"{campaign}/packets/{scope.scope}/{stage}-{id}"
  let inputDirectory := directory ++ "/input"
  let outputDirectory := directory ++ "/output"
  IO.FS.createDirAll inputDirectory
  IO.FS.createDirAll outputDirectory
  let mut listed : List Json := []
  let mut seen : List (String × String) := []
  for (raw, index) in materials.zipIdx do
    let item ← record raw "material"
    let kind ← string (← field item "kind") "material kind"
    demand (allowed.contains kind) s!"{stage} may not read {kind}; independent context was not prepared"
    let source ← existing (← field item "path") project roots
    if seen.contains (source, kind) then continue
    seen := (source, kind) :: seen
    let copy := s!"{inputDirectory}/{padded index}-{baseName source}"
    frozenCopy source copy
    let digest ← fileDigest copy
    if let some part := withheld allowed hashes digest then
      reject s!"{stage} may not read the {part} of its subject, and the {kind} {source} has the same content"
    listed := listed ++ [Json.mkObj [("source", source), ("path", copy), ("kind", kind), ("sha256", .str digest)]]
  let mut authors : List String := []
  for item in verified do
    if authoring.contains (text (get item "stage")) then
      authors := authors ++ [← string (← field item "job_id") "job_id"]
  if truthy (get subject "author_job") then
    authors := authors ++ [← string (get subject "author_job") "author_job"]
  let independent := truthy (← field policy "independent")
  let mut task ← string (← field policy "prompt") "stage prompt"
  if truthy (get inputs "task") && !independent then
    task := task ++ "\n\nAssigned mathematical question:\n" ++ (← string (get inputs "task") "task")
  if truthy (get inputs "attack") then
    task := task ++ "\n\nAssigned mathematical test:\n" ++ (← string (get inputs "attack") "attack")
  let mut writable : List String := []
  if stage == "formalize" then
    let found ← record (nativeBound.getD .null) "native formal binding"
    let lean ← resolve (← string (← field found "project") "bound Lean project")
    let name ← string (← field found "solution_module") "bound solution module"
    demand (moduleName name) "Unsupported Lean module path"
    let destination ← resolve (lean ++ "/" ++ "/".intercalate (name.splitOn ".") ++ ".lean")
    demand (inside destination [lean]) "Native solution module escapes its owning project"
    writable := [destination]
  let mut visible : List (String × Json) := [("version", .str (← valueDigest hashes))]
  for (name, kind) in subjectKinds do
    if has subject name && allowed.contains kind then
      let source ← existing (get subject name) project roots
      let some entry := listed.find? fun item => get item "source" == .str source && get item "kind" == .str kind
        | reject s!"No frozen copy of {source}"
      visible := visible ++ [(name, get entry "path")]
  let contractPath := campaign ++ "/contract.json"
  let targetDigest ← match nativeBound with
    | some found => pure (Json.str (← fileDigest (text (get found "statement_source"))))
    | none => pure Json.null
  let manifest := Json.mkObj [
    ("format", 1), ("packet_id", id), ("job_id", id), ("scope_id", scope.scope), ("stage", stage), ("role", role),
    ("returns_to", returnsTo),
    ("native_run_id", .str ((← IO.getEnv "MR_NATIVE_RUN_ID").getD "")),
    ("contract_path", contractPath), ("contract_digest", .str (← fileDigest contractPath)),
    ("target_digest", ← field target "sha256"), ("created_at", .str (← now)), ("materials", .arr listed.toArray),
    ("receipts", toJson dependencies), ("subject", Json.mkObj visible), ("subject_hashes", hashes),
    ("author_jobs", toJson (authors.eraseDups.mergeSort fun a b => !decide (b < a))),
    ("independent", ← field policy "independent"), ("isolation", ← field contract "isolation"), ("task", task),
    ("bounds", bounds), ("iteration", get budget "iteration"), ("iteration_limit", get budget "iteration_limit"),
    ("constraints", if independent then empty else fetch inputs "constraints" empty),
    ("authorized_write_paths", toJson writable), ("formal_binding", binding),
    ("native_formal_target_digest", targetDigest), ("input_digest", .str (← valueDigest inputs)),
    ("completion_contract", Json.mkObj (← ["campaign_id", "goal", "required_deliverables", "required_examinations"].mapM
      fun key => do return (key, ← field contract key))),
    ("receipt_context", fetch policy "receipt_context" "integrity-only")]
  let manifestDigest ← valueDigest manifest
  saveNew (directory ++ "/manifest.json") (manifest.setObjVal! "digest" (.str manifestDigest))
  turn.unlock
  saveNew s!"{campaign}/assignments/{id}.json" inputs
  let decisions ← array (← field policy "decisions") "decisions"
  saveNew (directory ++ "/result-template.json") (Json.mkObj [
    ("packet_id", id), ("packet_digest", manifestDigest), ("job_id", id), ("target_digest", get target "sha256"),
    ("stage", stage), ("decision", ""), ("report", "report.md"), ("evidence", nothing),
    ("first_unjustified_step", ""), ("dependencies", nothing), ("materials", nothing), ("subject", empty),
    ("items", nothing), ("next_action", ""), ("state", empty),
    ("exposure", Json.mkObj [("read_only_packet", true), ("unexpected_material", nothing)])])
  let lines := "\n".intercalate (listed.map fun item => s!"- {text (get item "kind")}: `{text (get item "path")}`")
  let tick := "`"
  let mut prompt :=
    s!"# {role}\n\nRead {tick}{scope.root}/skills/{role}/SKILL.md{tick} and "
    ++ s!"{tick}{scope.root}/references/protocol.md{tick}. This is the {stage} step of a running native workflow. "
    ++ "Do not launch, advance, or replace the parent workflow.\n\n"
    ++ s!"{task}\n\n## Authorized mathematical context\n\n{lines}\n\n"
    ++ s!"Write reports and returned artifacts under {tick}{outputDirectory}{tick}. Additional authorized source writes: {quoted writable}. "
    ++ "No other project writes are authorized by this packet. The formalize role may execute its bound native research-task run under that run's existing rules; never advance this parent campaign. "
    ++ "Preserve the assigned target. Copy the JSON structure in "
    ++ s!"{tick}{directory}/result-template.json{tick} to {tick}{outputDirectory}/result.json{tick} and complete it. "
    ++ s!"Allowed decisions: {", ".intercalate (decisions.map str)}. "
    ++ "Give each item its own scope_id. A subject with a proof also has its statement and its dependencies: the list of the files that it relies on, or an empty list. "
    ++ "Every decision needs the substantive report and its evidence; no vote, confidence, or subprocess exit establishes mathematics. "
    ++ "Paths in report/evidence refer to files in this output directory. Do not include hidden reasoning; provide the mathematical argument.\n\n"
    ++ "Read only the context authorized for this role; material permitted to another role is not permission for this assignment. "
    ++ "Private dependency fingerprints bind the examined version; they do not supply assumptions or authorize reading excluded files. If a needed definition, lemma or argument is absent from the permitted materials, identify the exact missing input. "
    ++ "If prohibited material was exposed, record it in exposure.unexpected_material; the required independent result must be obtained afresh. "
    ++ "The packet limits supplied context; it is not an operating-system security boundary.\n"
  if independent && !allowed.contains "review" then
    prompt := prompt ++ "\nPreserve verdict blindness: obtain no sibling verdict, claimant commentary or excluded proof. Commit this examination before any comparison.\n"
  else if independent then
    prompt := prompt ++ "\nYou are a fresh adjudicating examiner. The preserved findings supplied to this role are intentionally visible. Judge their arguments and proposed repairs separately; do not adopt the author's or another examiner's verdict as authority. Do not consult active authors or inherit their private conversation.\n"
  if fetch policy "receipt_context" "integrity-only" == "full-dependency-closure" then
    prompt := prompt ++ "\nThis assignment is explicitly authorized to read the verified receipt dependency closure, each frozen result and its bound artifacts. Reconstruct the available mathematics, exact failed routes, adopted constructions, open dependencies and examinations from that record. A summary cannot substitute for its arguments. Select narrower contexts for subsequent workers; this permission does not propagate to them.\n"
  IO.FS.writeFile (directory ++ "/prompt.md") prompt
  let returned := outputDirectory ++ "/result.json"
  return Json.mkObj [
    ("packet_path", directory), ("result_path", returned), ("scope_id", scope.scope), ("stage", stage),
    ("packet_digest", manifestDigest), ("contract_path", contractPath), ("input", inputs), ("subject", subject),
    ("materials", fetch inputs "materials" nothing), ("bounds", bounds), ("iteration", get budget "iteration"),
    ("iteration_limit", get budget "iteration_limit"),
    ("agent_args", Json.mkObj [("packet_path", directory), ("output_path", returned), ("scope_id", scope.scope),
      ("stage", stage), ("task", directory ++ "/prompt.md")])]

def packetManifest (campaign directory : String) : IO Json := do
  demand (inside directory [campaign ++ "/packets"]) "Packet is outside this campaign"
  let manifest ← loadRecord (directory ++ "/manifest.json")
  demand (Json.str (← valueDigest (without manifest "digest")) == (← field manifest "digest")) "Packet manifest changed"
  demand (Json.str (← fileDigest (campaign ++ "/contract.json")) == (← field manifest "contract_digest"))
    "Campaign contract changed after dispatch"
  for raw in ← array (← field manifest "materials") "packet materials" do
    let item ← record raw "material"
    let path ← string (← field item "path") "packet artifact"
    unless (← isFile path) && Json.str (← fileDigest path) == (← field item "sha256") do
      reject s!"Frozen packet changed: {path}"
  return manifest

def reportKinds : List (String × String) := [
  ("sources", "prior_art"), ("formulation", "construction"), ("explore", "candidate_proof"), ("repair", "repair"),
  ("formalize", "formal_proof"), ("semantics", "semantic"), ("write", "manuscript"), ("simplify", "construction"),
  ("concept", "construction"), ("salvage", "failure"), ("statement_draft", "statement_surface"),
  ("statement_reconcile", "statement_surface")]

def outputRecord (root receiptPath : String) (receipt : Json) : IO Json := do
  let result ← loadRecord (← string (← field receipt "result_path") "result_path")
  let stage := str (← field receipt "stage")
  let material := Json.mkObj [("path", ← field result "report"),
    ("kind", .str ((reportKinds.lookup stage).getD "review"))]
  let mut continuation ← record (← field receipt "assignment") "assignment"
  if !truthy (← field (← policyAt root stage) "independent") then
    let returned ← record (fetch result "subject" empty) "subject"
    if subjectFields.any (has returned ·) then continuation := continuation.setObjVal! "subject" returned
    let merged := (← array (fetch continuation "materials" nothing) "materials")
      ++ (← array (fetch result "materials" nothing) "materials") ++ [material]
    continuation := continuation.setObjVal! "materials" (.arr merged.toArray)
    for name in ["formal_binding", "task", "attack", "constraints"] do
      if has result name then continuation := continuation.setObjVal! name (get result name)
  continuation := continuation.setObjVal! "receipts" (toJson [receiptPath])
  let next := continuation.setObjVal! "action" (fetch result "next_action" "none")
  let items ← (← array (fetch result "items" nothing) "items").mapM fun raw => do
    let item ← record raw "item"
    let receipts := ((← array (fetch item "receipts" nothing) "item receipts") ++ [Json.str receiptPath]).eraseDups
    return item.setObjVal! "receipts" (.arr receipts.toArray)
  return Json.mkObj [
    ("decision", ← field result "decision"), ("packet_path", ← field receipt "packet_path"),
    ("result_path", ← field receipt "result_path"), ("receipt_path", receiptPath),
    ("scope_id", ← field receipt "scope_id"), ("state", fetch result "state" empty), ("items", .arr items.toArray),
    ("next_action", fetch result "next_action" ""), ("subject", fetch result "subject" empty),
    ("materials", fetch result "materials" nothing), ("result", result), ("report_material", material),
    ("continuation_json", .str (Contract.canonical continuation)),
    ("next_input_json", .str (Contract.canonical next))]

/-- Checks a return and freezes it with a receipt. A receipt directory without its receipt is what an
interrupted check left; no record refers to it, so it is made again. -/
def check (root : String) (freeze : Bool := true) : IO Json := do
  let scope ← environment root
  let campaign := scope.campaign
  let stage := scope.stage
  let bound ← contractAt scope.root campaign
  let directory ← resolve (← setting "MR_PACKET_PATH")
  let manifest ← packetManifest campaign directory
  let assignment ← loadRecord s!"{campaign}/assignments/{str (← field manifest "packet_id")}.json"
  demand (Json.str (← valueDigest assignment) == (← field manifest "input_digest"))
    "Controller assignment changed after dispatch"
  demand (get manifest "scope_id" == .str scope.scope && get manifest "stage" == .str stage)
    "Result is bound to another stage or scope"
  let out := directory ++ "/output"
  let stated ← loadRecord (out ++ "/result.json")
  validate scope.root (out ++ "/result.json") "result.schema.json"
  let policy ← policyAt scope.root stage
  for name in ["packet_id", "job_id", "target_digest"] do
    demand ((← field stated name) == (← field manifest name)) s!"Result has the wrong {name}"
  demand ((← field stated "packet_digest") == (← field manifest "digest")) "Result belongs to another packet version"
  demand ((← field stated "stage") == .str stage) "Result has the wrong stage"
  let decision ← field stated "decision"
  demand ((← array (← field policy "decisions") "decisions").contains decision)
    s!"Illegal {stage} decision: {str decision}"
  let exposure ← record (← field stated "exposure") "exposure"
  if truthy (← field policy "independent") then
    if (← field exposure "read_only_packet") != .bool true
        || !(← array (← field exposure "unexpected_material") "unexpected exposure").isEmpty then
      reject exposed
    demand (!(← array (← field manifest "author_jobs") "authors").contains (← field stated "job_id"))
      "A claimant may not supply its independent review"
  let dependencies := ((← receiptPaths (← field manifest "receipts"))
    ++ (← receiptPaths (← field stated "dependencies"))).eraseDups
  discard <| verifyReceipts dependencies campaign
  let report ← existing (← field stated "report") out [out]
  demand ((← System.FilePath.metadata report).byteSize > 0) "The mathematical report is empty"
  for raw in ← array (← field stated "evidence") "evidence" do
    discard <| existing (← field (← record raw "evidence") "path") out [out]
  let assigned ← record (fetch assignment "subject" empty) "assigned subject"
  let returned ← record (fetch stated "subject" empty) "returned subject"
  let merged := Json.mkObj ((((entries assigned).filter fun (key, _) => !has returned key) ++ entries returned).filter
    (·.1 != "version"))
  if (← array (fetch policy "statement_required" nothing) "statement_required").contains decision then
    demand (has merged "statement") "This disposition requires the exact statement artifact"
  if (← array (fetch policy "proof_required" nothing) "proof_required").contains decision then
    demand (has merged "proof") "This disposition requires the candidate argument artifact"
  let independent := truthy (← field policy "independent")
  if !independent && has merged "proof" then demandAll (Receiving.examinable merged)
  if stage == "formalize" && decision == "candidate" then
    demand (has merged "formal_target" && has merged "formal_proof")
      "Formalization requires the exact formal statement and formal proof artifacts"
  if ["statement_draft", "statement_reconcile"].contains stage && decision == "ready" then
    demand (has merged "statement_surface")
      "This disposition requires the exact statement surface and its clause correspondence"
  let found ← IO.mkRef ([] : List String)
  let roots := out :: bound.roots
  let mut result ← rewrite (fun value => do
    let path ← existing value out roots
    found.modify (· ++ [path])
    return path) (stated.setObjVal! "subject" merged)
  result ← subjects (fun subject => do
    let paths ← (← array (fetch subject "dependencies" nothing) "subject dependencies").mapM
      fun path => existing path out roots
    if paths.isEmpty then return subject
    found.modify (· ++ paths)
    return subject.setObjVal! "dependencies" (toJson paths)) result
  if !has (get result "subject") "author_job" && has (get result "subject") "proof" then
    result := result.setObjVal! "subject" ((get result "subject").setObjVal! "author_job" (← field manifest "job_id"))
  let items ← array (fetch result "items" nothing) "items"
  let receiver := Receiving.step (str (get manifest "returns_to"))
  let limit := ((get (← field bound.contract "bounds") "parallel_branches").getNat?.toOption).getD 1
  demandAll (Receiving.received receiver limit stage decision (get result "next_action") items
    (if independent then assigned else get result "subject"))
  demand (receiver != some .successor || items.all fun item => (Wire.rows (get item "materials")).all fun material =>
      !inside (str (get material "path")) [campaign ++ "/portfolios"])
    "The controller snapshot is not worker background"
  if !freeze then return Json.mkObj [("valid", true)]
  let receipts := s!"{campaign}/receipts/{← string (← field manifest "packet_id") "packet_id"}"
  let receiptPath := receipts ++ "/receipt.json"
  let returnDigest ← fileDigest (out ++ "/result.json")
  if ← isFile receiptPath then
    let [receipt] ← verifyReceipts [receiptPath] campaign | reject s!"'{receiptPath}'"
    demand (get receipt "return_digest" == .str returnDigest)
      "This packet already has a frozen return; produce a new packet for a new version"
    return ← outputRecord scope.root receiptPath receipt
  if ← System.FilePath.pathExists receipts then IO.FS.removeDirAll receipts
  IO.FS.createDirAll (receipts ++ "/artifacts")
  let mut mapping : List (String × String) := []
  let mut frozen : List Json := []
  for (source, index) in (report :: (← found.get)).eraseDups.zipIdx do
    let destination := s!"{receipts}/artifacts/{padded index}-{baseName source}"
    frozenCopy source destination
    mapping := mapping ++ [(source, destination)]
    frozen := frozen ++ [Json.mkObj [("path", destination), ("sha256", .str (← fileDigest destination))]]
  let moved := fun (value : Json) => match mapping.lookup (str value) with
    | some destination => pure destination
    | none => reject s!"'{str value}'"
  result ← rewrite moved result
  result ← subjects (fun subject => do
    let placed ← if has subject "dependencies" then do
        let paths ← (← array (get subject "dependencies") "subject dependencies").mapM moved
        pure (subject.setObjVal! "dependencies" (toJson paths))
      else pure subject
    return placed.setObjVal! "version" (.str (← valueDigest (← subjectFingerprints placed bound.project bound.roots)))) result
  result := result.setObjVal! "report" (.str (← moved (.str report)))
  let resultPath := receipts ++ "/result.json"
  saveNew resultPath result
  frozen := frozen ++ [Json.mkObj [("path", resultPath), ("sha256", .str (← fileDigest resultPath))]]
  let receipt := Json.mkObj [
    ("format", 1), ("job_id", ← field manifest "job_id"), ("scope_id", scope.scope), ("stage", stage),
    ("packet_path", directory), ("packet_digest", ← field manifest "digest"),
    ("contract_digest", ← field manifest "contract_digest"), ("target_digest", ← field manifest "target_digest"),
    ("result_path", resultPath), ("return_digest", returnDigest), ("artifacts", .arr frozen.toArray), ("inputs", ← field manifest "materials"),
    ("receipts", toJson dependencies), ("examined_subject", ← field manifest "subject_hashes"),
    ("returned_subject", ← subjectFingerprints (get result "subject") bound.project bound.roots),
    ("assignment", assignment), ("created_at", .str (← now)), ("native_run_id", ← field manifest "native_run_id")]
  saveNew receiptPath (receipt.setObjVal! "digest" (.str (← valueDigest receipt)))
  outputRecord scope.root receiptPath receipt

/-- Checks a return without freezing it. A changed contract or packet is told apart from a defect of the
return, because another return cannot repair it. -/
def inspect (root : String) : IO Json := do
  let scope ← environment root
  let directory ← resolve (← setting "MR_PACKET_PATH")
  demand (inside directory [scope.campaign ++ "/packets"]) "Packet is outside this campaign"
  let bound ← (do
    discard <| contractAt scope.root scope.campaign
    discard <| packetManifest scope.campaign directory : IO Unit).toBaseIO
  let intact := bound matches .ok _
  let (valid, retryable, diagnostic) ← match ← (do IO.ofExcept bound; check root false : IO Json).toBaseIO with
    | .ok _ => pure (true, true, "")
    | .error error => do
      IO.FS.createDirAll (directory ++ "/execution")
      let path := s!"{directory}/execution/validation-{← unique}.txt"
      IO.FS.writeFile path s!"The returned representation did not satisfy the assigned artifact contract.\n\n{error}\n\nPreserve the target, context restrictions, exposure record and completed mathematical checkpoints. Repair the representation or finish the actual missing work. A formatting correction cannot establish a theorem or erase prohibited exposure.\n"
      pure (false, intact && toString error != exposed, path)
  return Json.mkObj [("valid", valid), ("retryable", retryable), ("diagnostic_path", diagnostic),
    ("recovery_args", Json.mkObj [("packet_path", directory), ("output_path", directory ++ "/output/result.json"),
      ("scope_id", scope.scope), ("stage", scope.stage), ("task", directory ++ "/prompt.md"),
      ("diagnostic_path", diagnostic)])]

def returnedReceipts : IO (List String) := do
  let values ← parsed "MR_RESULT_JSON" "[]"
  receiptPaths (match values with
    | .obj _ => fetch values "receipts" nothing
    | other => other)

def upsert (pairs : List (String × Json)) (key : String) (value : Json) : List (String × Json) :=
  if pairs.any (·.1 == key) then pairs.map fun pair => if pair.1 == key then (key, value) else pair
  else pairs ++ [(key, value)]

def decision (root : String) : IO Json := do
  let scope ← environment root
  let campaign := scope.campaign
  let inputs := scope.inputs
  let bound ← contractAt scope.root campaign
  let contractDigest := Json.str (← fileDigest (campaign ++ "/contract.json"))
  let mut paths ← returnedReceipts
  let portfolio := (← IO.getEnv "MR_PORTFOLIO_ID").getD ""
  let mut assignments : List (String × Json) := []
  if portfolio != "" then
    demand (scopeId portfolio) "Invalid exploration wave ID"
    let directory := s!"{campaign}/portfolios/{portfolio}"
    let event := (← IO.getEnv "MR_PORTFOLIO_EVENT").getD "snapshot"
    demand (["start", "returned", "snapshot"].contains event) "Unknown exploration publication event"
    if event != "snapshot" then
      let assignment ← string (.str ((← IO.getEnv "MR_PORTFOLIO_ASSIGNMENT").getD "")) "exploration assignment"
      discard <| verifyReceipts paths campaign
      demand (event != "returned" || !paths.isEmpty) "A completed branch must publish its frozen receipt"
      let mut publication := Json.mkObj [("event", event), ("lane", scope.scope), ("assignment_id", assignment),
        ("contract_digest", contractDigest), ("created_at", .str (← now)),
        ("receipts", if event == "returned" then toJson paths else nothing)]
      if event == "start" then
        publication := (publication.setObjVal! "question"
          (.str (← string (fetch inputs "task" "") "assigned mathematical question"))).setObjVal! "subject"
          (fetch inputs "subject" empty)
      let id ← unique
      saveNew s!"{directory}/events/{id}.pending" publication
      IO.FS.rename s!"{directory}/events/{id}.pending" s!"{directory}/events/{id}.json"
    let events : System.FilePath := directory ++ "/events"
    let mut publications : List Json := []
    if ← events.isDir then
      let names := ((← events.readDir).toList.map (·.fileName)).filter (·.endsWith ".json")
      for name in names.mergeSort fun a b => !decide (b < a) do
        publications := publications ++ [← loadRecord (events / name).toString]
    for publication in publications.mergeSort fun a b => !decide (str (get b "created_at") < str (get a "created_at")) do
      demand ((← field publication "contract_digest") == contractDigest) "Exploration event belongs to another contract"
      let lane ← string (← field publication "lane") "exploration lane"
      let assignment ← string (← field publication "assignment_id") "exploration assignment"
      if get publication "event" == "start" then
        assignments := upsert assignments lane (Json.mkObj [("lane", lane), ("assignment_id", assignment),
          ("status", "running"), ("question", ← field publication "question"),
          ("subject", fetch publication "subject" empty)])
      else if get publication "event" == "returned" then
        paths := paths ++ (← receiptPaths (← field publication "receipts"))
        if let some current := assignments.lookup lane then
          if get current "assignment_id" == .str assignment then
            assignments := upsert assignments lane (current.setObjVal! "status" "returned")
    paths := paths.eraseDups
  let mut results : List Json := []
  for (path, receipt) in paths.zip (← verifyReceipts paths campaign) do
    results := results ++ [← outputRecord scope.root path receipt]
  let budget ← allowance scope.root campaign scope.scope scope.stage (← record (← field bound.contract "bounds") "bounds")
  let mut output := Json.mkObj ([("scope_id", Json.str scope.scope), ("stage", .str scope.stage), ("input", inputs),
    ("receipts", toJson paths), ("results", .arr results.toArray)] ++ entries budget)
  if portfolio != "" then
    let snapshot := s!"{campaign}/portfolios/{portfolio}/snapshots/{← unique}.json"
    saveNew snapshot (Json.mkObj [("portfolio_id", portfolio), ("assignments", .arr (assignments.map (·.2)).toArray),
      ("completed", .arr results.toArray), ("created_at", .str (← now))])
    let materials := (← array (fetch inputs "materials" nothing) "materials")
      ++ [Json.mkObj [("path", snapshot), ("kind", "construction")]]
    let receipts := ((← array (fetch inputs "receipts" nothing) "receipts") ++ paths.map Json.str).eraseDups
    let director := (inputs.setObjVal! "materials" (.arr materials.toArray)).setObjVal! "receipts" (.arr receipts.toArray)
    output := (output.setObjVal! "director_input" director).setObjVal! "portfolio_snapshot" (.str snapshot)
  return output

partial def closure (pending : List String) (collected : List (String × Json)) : IO (List (String × Json)) := do
  match pending.reverse with
  | [] => return collected
  | path :: rest =>
    if collected.any (·.1 == path) then closure rest.reverse collected
    else
      let receipt ← loadRecord path
      closure (rest.reverse ++ (← receiptPaths (← field receipt "receipts"))) (collected ++ [(path, receipt)])

def examined (current : Json) : List (String × List String) := [
  ("review", ["statement", "proof", "dependencies"]),
  ("controls", ["statement", "proof", "dependencies"]),
  ("adjudicate", ["statement", "proof", "dependencies"]),
  ("reconstruct", ["statement", "dependencies"]),
  ("semantics", ["formal_target", "dependencies"]),
  ("fresh_read", ["manuscript", "dependencies"]),
  ("sources", ["statement", "dependencies"]),
  ("fidelity", ["statement", "proof", "manuscript", "statement_surface", "dependencies"]),
  ("prose", ["manuscript", "statement_surface", "dependencies"]
    ++ ["proof", "formal_target", "formal_proof"].filter (has current ·)),
  ("ownership", ["statement", "manuscript", "statement_surface", "dependencies"]),
  ("clause_audit", ["statement", "statement_surface", "dependencies"])]

def positive : List (String × String) := [
  ("review", "survives"), ("controls", "survives"), ("adjudicate", "clear"), ("reconstruct", "proved"),
  ("semantics", "matched"), ("fresh_read", "clear"), ("sources", "ready"), ("fidelity", "clear"),
  ("prose", "clear"), ("ownership", "clear"), ("clause_audit", "clear")]

/-- Each decision of an examination other than its favorable one leaves a finding that needs an answer. -/
def unfavorable (examination decision : String) : Bool :=
  (positive.lookup examination).any (· != decision)

def favorable (examination outcome disposition goal : String) : Bool :=
  positive.lookup examination == some outcome
    || (examination == "reconstruct" && disposition == "refuted" && goal == "settle" && outcome == "counterexample")

theorem favorable_listed {examination outcome disposition goal : String}
    (ok : favorable examination outcome disposition goal = true) :
    positive.lookup examination == some outcome ∨ examination = "reconstruct" := by
  simp only [favorable, Bool.or_eq_true, Bool.and_eq_true, beq_iff_eq] at ok
  rcases ok with direct | ⟨⟨⟨same, _⟩, _⟩, _⟩
  · exact Or.inl (by simpa using direct)
  · exact Or.inr same

/-- The required deliverables whose content no standing examination read. -/
def unexamined (delivered : List (String × String)) (read : List String) : List String :=
  (delivered.filter fun (_, digest) => !read.contains digest).map (·.1)

theorem examined_read (delivered : List (String × String)) (read : List String)
    (none : unexamined delivered read = []) (label digest : String) (member : (label, digest) ∈ delivered) :
    digest ∈ read := by
  simp only [unexamined, List.map_eq_nil_iff, List.filter_eq_nil_iff] at none
  simpa using none (label, digest) member

def finish (root : String) : IO Json := do
  let scope ← environment root
  let campaign := scope.campaign
  let bound ← contractAt scope.root campaign
  let contract := bound.contract
  let paths ← returnedReceipts
  demand (!paths.isEmpty) "Completion requires frozen evidence"
  let heads ← verifyReceipts paths campaign
  let collected ← closure paths []
  let judged := fun (receipt : Json) => do loadRecord (← string (← field receipt "result_path") "result path")
  let results ← collected.mapM fun (_, receipt) => judged receipt
  let closing ← (heads.filter fun receipt => get receipt "stage" == "close").mapM judged
  let [conclusion] := closing | reject "Completion needs exactly one current close judgment"
  let disposition ← string (← field conclusion "decision") "completion decision"
  let goal ← string (← field contract "goal") "goal"
  let targetDigest ← field (← record (← field contract "target") "target") "sha256"
  if ["unresolved", "cancelled"].contains disposition then
    return Json.mkObj [("decision", disposition), ("resolved", false), ("completion_path", ""),
      ("target_digest", targetDigest), ("receipts", toJson paths)]
  demand (← array (fetch conclusion "open_obligations" nothing) "open obligations").isEmpty
    "The original goal has unresolved obligations"
  demand (goal != "prove" || disposition == "proved") "A disproof does not fulfill a prove-only assignment"
  let required := (← array (← field contract "required_deliverables") "required deliverables").map str
  let delivered ← record (fetch conclusion "deliverables" empty) "deliverables"
  for label in required do
    demand (has delivered label) s!"Missing required deliverable: {label}"
    discard <| existing (get delivered label) bound.project bound.roots
  let current ← subjectFingerprints (← record (fetch conclusion "subject" empty) "closing subject") bound.project
    bound.roots
  let keys := examined current
  let mut standing : List (String × Json × Json) := []
  for ((_, receipt), result) in collected.zip results do
    let examination := str (← field receipt "stage")
    let some needed := keys.lookup examination | continue
    unless favorable examination (str (← field result "decision")) disposition goal do continue
    let seen ← record (fetch receipt "examined_subject" empty) "examined subject"
    if needed.all fun key => has current key && get seen key == get current key then
      standing := standing ++ [(examination, receipt, result)]
  for stage in ← array (← field contract "required_examinations") "required examinations" do
    demand (standing.any (·.1 == str stage))
      s!"Required favorable examination of the current artifact is absent: {str stage}"
  let addressed ← record (fetch conclusion "dispositions" empty) "dispositions"
  for ((path, receipt), result) in collected.zip results do
    if unfavorable (str (← field receipt "stage")) (str (← field result "decision")) then
      demand (has addressed path) s!"A preserved examination needs an explicit evidence-backed disposition: {path}"
      let stated ← record (get addressed path) "finding disposition"
      demand (["repaired", "objection_rejected", "evidence_for_refutation", "route_not_used"].contains
        (str (get stated "status"))) "Invalid examination disposition"
      discard <| string (get stated "reason") "mathematical reason"
      discard <| existing (get stated "evidence") bound.project bound.roots
  let readers := standing.filter fun (stage, _) => goal != "report" || stage == "fresh_read"
  let mut read : List String := []
  for (_, receipt, _) in readers do
    for item in ← array (← field receipt "inputs") "examined inputs" do
      read := read ++ [str (← field (← record item "examined input") "sha256")]
  let products ← required.mapM fun label => do
    return (label, ← fileDigest (← existing (get delivered label) bound.project bound.roots))
  let target ← string targetDigest "target digest"
  let verified ← if ["prove", "settle"].contains goal then do
      let semantics := (standing.filter (·.1 == "semantics")).map (·.2.2)
      demand (!semantics.isEmpty) "The intended and formal statements have no current independent semantic match"
      let binding ← record (get conclusion "formal_binding") "formal_binding"
      demand (semantics.any fun result => get result "formal_binding" == binding)
        "The semantic review concerns a different formal binding"
      demand ((← field binding "outcome") == .str disposition) "Proof polarity does not match the completion claim"
      nativeProof scope.root binding campaign target (← string (get current "formal_target") "formal target hash")
    else do
      demand (disposition == "delivered") "A report assignment completes by delivery of its requested artifact"
      demand (!readers.isEmpty) "The report needs its independent reader's current result"
      pure (Json.mkObj [("kind", "requested-artifact-delivery")])
  let unread := unexamined products read
  demand unread.isEmpty
    s!"No current examination read the required deliverable {", ".intercalate unread}. Give the file to an independent examination, and close again"
  let receipt := Json.mkObj [("decision", disposition), ("resolved", true), ("target_digest", target),
    ("contract_digest", .str (← fileDigest (campaign ++ "/contract.json"))), ("subject_hashes", current),
    ("deliverables", Json.mkObj (products.map fun (label, digest) => (label, .str digest))),
    ("verification", verified), ("receipts", toJson paths), ("created_at", .str (← now))]
  let path := s!"{campaign}/completion/{← unique}.json"
  saveNew path receipt
  return receipt.setObjVal! "completion_path" (.str path)

def dashed (row : Json) (key : String) : Json :=
  if has row key then get row key else get row (key.replace "_" "-")

def distinct (materials : List Json) : IO (List Json) := do
  let mut found : List ((Json × Json) × Json) := []
  for material in materials do
    let key := (← field material "path", ← field material "kind")
    found := if found.any (·.1 == key) then found.map fun pair => if pair.1 == key then (key, material) else pair
      else found ++ [(key, material)]
  return found.map (·.2)

def gathered (surface : Bool) (extra : List (String × String × Bool)) : IO Json := do
  let mut base ← parsed "MR_BASE_JSON" "null"
  let mut rows := rows (← parsed "MR_ROWS_JSON" "null")
  let anchor ← parsed "MR_ANCHOR_JSON" "null"
  if anchor != .null then
    rows := anchor :: rows
    if truthy (get anchor "subject") then base := base.setObjVal! "subject" (get anchor "subject")
    let binding := get (get anchor "result") "formal_binding"
    if truthy binding then base := base.setObjVal! "formal_binding" binding
  let mut materials := Wire.rows (get base "materials")
  let mut receipts := Wire.rows (get base "receipts")
  for row in rows do
    if row == .null then continue
    if truthy (dashed row "report_material") then materials := materials ++ [dashed row "report_material"]
    materials := materials ++ Wire.rows (get row "materials")
    let subject := get row "subject"
    for (key, kind) in if surface then subjectKinds else subjectKinds.dropLast do
      if truthy (get subject key) then
        materials := materials ++ [Json.mkObj [("path", get subject key), ("kind", .str kind)]]
    if truthy (dashed row "receipt_path") then receipts := receipts ++ [dashed row "receipt_path"]
  base := ((base.setObjVal! "materials" (.arr (← distinct materials).toArray)).setObjVal! "receipts"
    (.arr receipts.eraseDups.toArray)).setObjVal! "task" (.str (← setting "MR_TASK"))
  for (key, name, needed) in extra do
    let value := (← IO.getEnv name).getD ""
    if needed then base := base.setObjVal! key (.str (← setting name))
    else if value != "" then base := base.setObjVal! key (.str value)
  return base

def reading : List Json := ["manuscript", "definition", "background", "source"]

def audited : IO Json := do
  let input ← parsed "MR_INPUT_JSON" "null"
  let kinds := Wire.rows (← parsed "MR_ALLOWED_KINDS" "null")
  let stage ← setting "MR_EXAMINATION"
  let mut subject := if has input "subject" then get input "subject" else empty
  let listed ← (Wire.rows (get input "materials")).filterM fun material => do
    return kinds.contains (← field material "kind")
  if stage == "statement_draft" then subject := without subject "statement_surface"
  let materials ← if ["fresh_read", "prose", "ownership"].contains stage then do
      let mut selected := listed.filter fun material =>
        get material "reader_visible" == .bool true && reading.contains (get material "kind")
      if truthy (get subject "manuscript") then
        selected := selected ++ [Json.mkObj [("path", get subject "manuscript"), ("kind", "manuscript")]]
      if stage != "fresh_read" && truthy (get subject "statement_surface") then
        selected := selected ++ [Json.mkObj [("path", get subject "statement_surface"), ("kind", "statement_surface")]]
      if stage == "prose" then
        selected := selected ++ listed.filter fun material => get material "kind" == "self_check"
      pure selected
    else pure (listed.filter fun material =>
      (get material "kind" != "manuscript" || get material "path" == get subject "manuscript")
        && (get material "kind" != "statement_surface" || get material "path" == get subject "statement_surface"))
  let kept := (input.setObjVal! "materials" (.arr (← distinct materials).toArray)).setObjVal! "subject" subject
  return ["task", "constraints", "attack"].foldl without kept

def permitted : IO Json := do
  let input ← parsed "MR_INPUT_JSON" "null"
  let kinds := Wire.rows (← parsed "MR_ALLOWED_KINDS" "null")
  let listed ← (Wire.rows (get input "materials")).filterM fun material => do
    return kinds.contains (← field material "kind")
  return input.setObjVal! "materials" (.arr listed.toArray)

def loaded (name : String) : IO Json := do
  IO.ofExcept (Json.parse (← setting name))

def integrated : IO Json := do
  let base ← gathered true []
  let checks := fun (name : String) => do
    return (Wire.rows (← loaded name)).filter fun material => get material "kind" == "self_check"
  let editor ← checks "MR_EDITOR_MATERIALS"
  let notes ← if editor.isEmpty then checks "MR_DRAFT_MATERIALS" else pure editor
  let kept := (Wire.rows (get base "materials")).filter fun material => get material "kind" != "self_check"
  return base.setObjVal! "materials" (.arr (kept ++ notes).toArray)

def halted (value : Json) : Bool := get value "action" == "stop" || get value "action" == "none"

def routed : IO Json := do
  let directed ← loaded "MR_DIRECTED_JSON"
  unless halted directed do return directed
  let assessment ← loaded "MR_ASSESSMENT_JSON"
  let next ← IO.ofExcept (Json.parse (str (← field assessment "next_input_json")))
  let judged ← field assessment "decision"
  if judged == "external" then return next.setObjVal! "action" "external"
  if judged == "pause" then return next.setObjVal! "action" "none"
  demandAll (Receiving.continuation (get next "action"))
  return next

theorem halted_action {value : Json} (ok : halted value = true) :
    (get value "action" == "stop") = true ∨ (get value "action" == "none") = true := by
  simpa [halted, Bool.or_eq_true] using ok

def closed : IO Json := do
  let mut chosen ← loaded "MR_DIRECTOR_JSON"
  let route ← loaded "MR_ROUTE_JSON"
  if route != .null && halted route then chosen := route
  let boundary ← loaded "MR_BOUNDARY_JSON"
  let external ← loaded "MR_EXTERNAL_JSON"
  if boundary != .null then chosen ← IO.ofExcept (Json.parse (str (← field boundary "continuation_json")))
  if external != .null then chosen ← IO.ofExcept (Json.parse (str (← field external "input-json")))
  return chosen.setObjVal! "task" (.str (← setting "MR_TASK"))

def examinations : IO Json := do
  let base ← loaded "MR_BASE_JSON"
  let items := Wire.rows (← loaded "MR_ITEMS_JSON")
  let subject := if has base "subject" then get base "subject" else empty
  demandAll (Receiving.examinable subject ++ Receiving.scopes items ++ Receiving.examinations items)
  let mut prepared : List Json := []
  for raw in items do
    let action := get raw "action"
    let name := get raw "scope_id"
    let selected := Wire.rows (get raw "materials")
    let attack := if Receiving.reviews raw then
        "\n\n".intercalate (Receiving.questions.map fun (key, label) =>
          label ++ ":\n" ++ strip (text (get (get raw "constraints") key)))
          ++ "\n\nExamine these claims without adopting a predicted verdict. Preserve the original statement and investigate any actual defect the proposed attack reveals. A failed proposed counterexample is not a proof."
      else "Derive or refute the exact supplied statement from its definitions and permitted background alone. Do not read the candidate proof, planning rationale, proof hints or any reviewer verdict. Preserve a complete independent derivation before comparison. An unresolved derivation does not refute the statement."
    let receipts := (Wire.rows (get base "receipts") ++ Wire.rows (get raw "receipts")).eraseDups
    let item := Json.mkObj [("scope_id", name), ("action", action), ("examination", action), ("attack", .str attack),
      ("subject", subject), ("materials", .arr selected.toArray), ("receipts", .arr receipts.toArray)]
    prepared := prepared ++ [if get base "formal_binding" != .null
      then item.setObjVal! "formal_binding" (get base "formal_binding") else item]
  let (rebuilt, reviewed) := prepared.partition Receiving.reconstructs
  return .arr (rebuilt ++ reviewed).toArray

def returned : IO Json := do
  let assignment ← loaded "MR_ASSIGNMENT_JSON"
  let result ← loaded "MR_RETURN_JSON"
  let mut next := assignment
  if truthy (get result "subject") then next := next.setObjVal! "subject" (get result "subject")
  let binding := get (get result "result") "formal_binding"
  if truthy binding then next := next.setObjVal! "formal_binding" binding
  let receipt := if has result "receipt-path" then get result "receipt-path" else get result "receipt_path"
  demand (truthy receipt) "A returned mathematical assignment needs its frozen receipt"
  let report := if has result "report-material" then get result "report-material" else get result "report_material"
  let materials := Wire.rows (get assignment "materials") ++ (if truthy report then [report] else [])
    ++ Wire.rows (get result "materials")
  return (next.setObjVal! "receipts" (.arr (Wire.rows (get assignment "receipts") ++ [receipt]).eraseDups.toArray)).setObjVal!
    "materials" (.arr (← distinct materials).toArray)

def tasked : IO Json := do
  return (← loaded "MR_DIRECTOR_JSON").setObjVal! "task" (.str (← setting "MR_TASK"))

def count (name : String) : IO Nat := do
  let some value := (strip (← setting name)).toNat? | reject s!"{name} must be a whole number"
  return value

def successor : IO Json := do
  let result ← loaded "MR_DIRECTOR_RETURN_JSON"
  let base ← loaded "MR_DIRECTOR_INPUT_JSON"
  let items ← array (fetch result "items" nothing) "items"
  demandAll (Receiving.successor items (fetch result "next_action" "none"))
  let round ← setting "MR_ROUND"
  let mut item := empty
  if let some chosen := items.head? then
    let materials := Wire.rows (get chosen "materials")
    let controls := Wire.rows (← loaded "MR_CONTROLS_JSON")
    let receipts := (Wire.rows (get base "receipts") ++ Wire.rows (get chosen "receipts")
      ++ [← field result "receipt_path"]).eraseDups
    item := ((chosen.setObjVal! "materials" (.arr (← distinct (controls ++ materials)).toArray)).setObjVal!
      "receipts" (.arr receipts.toArray)).setObjVal! "scope_id" (.str ((← setting "MR_LANE_SCOPE") ++ "-unit-" ++ round))
    if get base "formal_binding" != .null then item := item.setObjVal! "formal_binding" (get base "formal_binding")
  let further := !items.isEmpty && decide ((← count "MR_ROUND") < (← count "MR_LIMIT"))
  return Json.mkObj [("continue", further), ("input_json", .str (Contract.canonical item))]

def prose : IO Json := do
  let input ← loaded "MR_INPUT_JSON"
  let kinds := Wire.rows (← loaded "MR_ALLOWED_KINDS")
  let subject := if has input "subject" then get input "subject" else empty
  let materials ← (Wire.rows (get input "materials")).filterM fun material => do
    return kinds.contains (← field material "kind")
  let background : List Json := ["target", "definition", "background", "source", "self_check"]
  let mut selected := (materials.filter fun material => background.contains (get material "kind"))
    ++ materials.filter fun material => get material "kind" == "manuscript" && get material "reader_visible" == .bool true
  for (name, kind) in subjectKinds do
    let path := get subject name
    if truthy path then
      let entry := materials.find? fun material => get material "path" == path && get material "kind" == .str kind
      selected := selected ++ [match entry with
        | some found => if truthy found then found else Json.mkObj [("path", path), ("kind", .str kind)]
        | none => Json.mkObj [("path", path), ("kind", .str kind)]]
  let kept := (input.setObjVal! "materials" (.arr (← distinct selected).toArray)).setObjVal! "subject" subject
  return ["task", "constraints", "attack"].foldl without kept

def controls : IO Json := do
  let base ← loaded "MR_BASE_JSON"
  let items := Wire.rows (← loaded "MR_ITEMS_JSON")
  let shared := Wire.rows (← loaded "MR_SHARED_MATERIALS_JSON")
  let listed ← (Wire.rows (get base "materials") ++ shared).filterM fun material => do
    return (← field material "kind") == "control"
  let common ← distinct listed
  demandAll (Receiving.scopes items ++ Receiving.lanes (← count "MR_LANE_LIMIT") items)
  let selected ← items.mapM fun item => do
    let placed := item.setObjVal! "materials" (.arr (← distinct (common ++ Wire.rows (get item "materials"))).toArray)
    return if get base "formal_binding" != .null && !has placed "formal_binding"
      then placed.setObjVal! "formal_binding" (get base "formal_binding") else placed
  let receipt : System.FilePath := ← setting "MR_SEED_RECEIPT"
  return Json.mkObj [("portfolio_id", .str ((receipt.parent.bind (·.fileName)).getD "")),
    ("controls", .arr common.toArray), ("items", .arr selected.toArray)]

theorem dropLast_surface : (subjectKinds.dropLast.map (·.1)).contains "statement_surface" = false := by decide

def answered (operation : String) (action : IO Json) : IO UInt32 := do
  match ← action.toBaseIO with
  | .ok result =>
    IO.println result.compress
    return 0
  | .error error =>
    IO.eprintln (Json.mkObj [("error", toString error), ("operation", operation)]).compress
    return 2

def linkChecks (recorded : Bool) (directory path : String) : List (List String) :=
  let source := "git+https://github.com/mathlib-initiative/literature-links@v1.0.2"
  let dashes := String.ofList ['-', '-']
  if recorded then [[dashes ++ "from", source, "literature-links", "validate", dashes ++ "root", directory, path]] else []

theorem links_checked (recorded : Bool) (directory path : String) :
    (linkChecks recorded directory path).isEmpty = !recorded := by
  cases recorded <;> rfl

def links (directory : String) : IO UInt32 := do
  let path := directory ++ "/literature-links.jsonl"
  for arguments in linkChecks (← System.FilePath.pathExists path) directory path do
    let code ← (← IO.Process.spawn { cmd := "uvx", args := arguments.toArray }).wait
    if code != 0 then return code
  return 0

def main : List String → IO UInt32
  | ["links", directory] => links directory
  | ["packet", root] => answered "packet" (packet root)
  | ["inspect", root] => answered "inspect" (inspect root)
  | ["check", root] => answered "check" (check root)
  | ["decision", root] => answered "decision" (decision root)
  | ["finish", root] => answered "finish" (finish root)
  | ["context", "planning"] => answered "context" (gathered true [])
  | ["context", "attempt"] => answered "context" (gathered false [])
  | ["context", "direction"] => answered "context" (gathered false [("attack", "MR_ATTACK", false)])
  | ["context", "continuation"] => answered "context" (gathered true [("action", "MR_NEXT_ACTION", true)])
  | ["context", "audit"] => answered "context" audited
  | ["context", "allowed"] => answered "context" permitted
  | ["context", "findings"] => answered "context" (gathered true [("attack", "MR_ATTACK", true)])
  | ["context", "integrated"] => answered "context" integrated
  | ["context", "route"] => answered "context" routed
  | ["context", "closure"] => answered "context" closed
  | ["context", "examinations"] => answered "context" examinations
  | ["context", "return"] => answered "context" returned
  | ["context", "direction-task"] => answered "context" tasked
  | ["context", "successor"] => answered "context" successor
  | ["context", "prose"] => answered "context" prose
  | ["context", "controls"] => answered "context" controls
  | _ => do
    IO.eprintln "Unknown research operation"
    return 2

end OpenMath.Research
