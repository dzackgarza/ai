import TaskFixture

open Lean

/-- The attendant marker opts a test into filing document reviews at the gate. -/
def attended (place : System.FilePath) (gate : String) : IO Unit := do
  let attendant := place / "attendant"
  let some run ← IO.getEnv "SPECKIT_GIT_RUN" | return
  let some kind := OpenMath.Contribution.documents.find? (·.gate == gate) | return
  if !(← attendant.pathExists) then return
  Fixture.prepare place run "aligned" none
  Fixture.serviceEvidence run kind.phase
  discard <| OpenMath.Contribution.reviewDocuments run kind

/-- A run started with typed results needs the matching product record before observation. -/
def designed (place : System.FilePath) : IO Unit := do
  let attendant := place / "attendant"
  let some run ← IO.getEnv "SPECKIT_GIT_RUN" | return
  if !(← attendant.pathExists) then return
  Fixture.designProduct run

/-- The same program with a register, a key and a reviewer of a test. It is not a default target, and no
workflow step names it. `clerk` and `review` stand in for the two users of the review host. The counter is the clerk of the review host with
its queue: the reviewer of the test reads each request when it is filed. -/
def main (arguments : List String) : IO UInt32 := do
  if let "exercise" :: rest := arguments then
    let out ← Fixture.runCommand rest
    IO.print out.stdout
    IO.eprint out.stderr
    return out.exitCode
  if let "setup" :: rest := arguments then
    IO.println (← Fixture.setup rest).compress
    return 0
  let home := (← IO.appPath).parent.getD "."
  let place := System.FilePath.mk ((← IO.getEnv "CLERK_FIXTURE").getD "")
  let act := fun (role : String) => [home.toString ++ "/flow-fixture", "fixture", role]
  let trust : OpenMath.Clerk.Trust := {
    register := place / "register", key := ← IO.FS.readFile (place / "key.asc"),
    clerk := act "counter", pause := 50, patience := 30000 }
  OpenMath.Clerk.trusted.set trust
  match arguments with
  | ["refusal", run, result] =>
    let state ← OpenMath.Stage.stateOf run
    let step := OpenMath.Wire.text (OpenMath.Wire.get state "current_step_id")
    let gate := (step.splitOn ":").getLast?.getD ""
    let some kind := OpenMath.Contribution.documents.find? (·.gate == gate)
      | throw (IO.userError s!"Expected a document review gate, found {step}")
    match ← (OpenMath.Contribution.requireDocuments run kind result).toBaseIO with
    | .ok _ => throw (IO.userError s!"The register allowed {result} at {gate}")
    | .error err =>
      IO.println (toJson (toString err)).compress
      return 0
  | ["respond", number] =>
    let some n := number.toNat? | throw (IO.userError "Expected a request number")
    Fixture.respond place n
  | ["laptop"] =>
    OpenMath.Clerk.trusted.set { OpenMath.Clerk.laptop with key := trust.key, pause := 50 }
    OpenMath.Clerk.checkConnection
    let form ← IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd))
    OpenMath.Clerk.obtain form "speckit-flow review RUN_ID"
    if (← OpenMath.Contribution.standingText (form.getObjValD "subject")).isNone then
      throw (IO.userError "The laptop does not find the review that rack filed.")
    return 0
  | "fixture" :: "counter" :: rest =>
    let filed ← IO.Process.output { cmd := home.toString ++ "/flow-fixture", args := (["fixture", "worker"] ++ rest).toArray }
      (← (← IO.getStdin).readToEnd)
    if filed.exitCode == 0 && rest == ["request"] then
      discard <| IO.Process.output { cmd := (place / "reviewer").toString, args := #[filed.stdout.trimAscii.toString] }
    IO.print filed.stdout
    IO.eprint filed.stderr
    return filed.exitCode
  | "fixture" :: role :: rest =>
    try
      let duty := if role == "reviewer" then OpenMath.Clerk.Role.reviewer else .worker
      let source := (place / "github").toString ++ "/"
      OpenMath.Clerk.serve { trust, home := place / "home", source, api := s!"file://{place}/api/", filer := role, role := duty } rest
      return 0
    catch problem =>
      IO.eprintln problem
      return 1
  | ["judged", pages, name, file] =>
    IO.print (← OpenMath.Generate.judgedText pages [(name, file)])
    return 0
  | ["observe", "reviewed", gate] =>
    attended place gate
    OpenMath.Flow.run arguments
  | ["observe", "framed"] | ["observe", "proposed"] =>
    designed place
    OpenMath.Flow.run arguments
  | _ => OpenMath.Flow.run arguments
