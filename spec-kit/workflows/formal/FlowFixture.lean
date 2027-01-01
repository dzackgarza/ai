import Program

open Lean

/-- A run that a test starts with typed results has passed its gates without a review. Where the test put an
`attendant`, that program prepares the documents and the fixture files the review that the step looks for. -/
def attended (place : System.FilePath) (gate : String) : IO Unit := do
  let attendant := place / "attendant"
  let some run ← IO.getEnv "SPECKIT_GIT_RUN" | return
  let some kind := OpenMath.Contribution.documents.find? (·.gate == gate) | return
  if !(← attendant.pathExists) then return
  discard <| IO.Process.run { cmd := attendant.toString, args := #[run] }
  discard <| OpenMath.Contribution.reviewDocuments run kind

/-- A run that a test starts with typed results has passed the gates of the product design without an author. Where
the test put an `attendant`, that program answers the questions of the design before the step reads the record. -/
def designed (place : System.FilePath) : IO Unit := do
  let attendant := place / "attendant"
  let some run ← IO.getEnv "SPECKIT_GIT_RUN" | return
  if !(← attendant.pathExists) then return
  discard <| IO.Process.run { cmd := attendant.toString, args := #[run, "design"] }

/-- The same program with a register, a key and a reviewer of a test. It is not a default target, and no
workflow step names it. `clerk` and `review` stand in for the two users of the review host. The counter is the clerk of the review host with
its queue: the reviewer of the test reads each request when it is filed. -/
def main (arguments : List String) : IO UInt32 := do
  let home := (← IO.appPath).parent.getD "."
  let place := System.FilePath.mk ((← IO.getEnv "CLERK_FIXTURE").getD "")
  let act := fun (role : String) => [home.toString ++ "/flow-fixture", "fixture", role]
  let trust : OpenMath.Clerk.Trust := {
    register := place / "register", key := ← IO.FS.readFile (place / "key.asc"),
    clerk := act "counter", pause := 50, patience := 30000 }
  OpenMath.Clerk.trusted.set trust
  match arguments with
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
