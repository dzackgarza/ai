import Program

open Lean

/-- The same program with a register, a key and a reviewer of a test. It is not a default target, and no
workflow step names it. `clerk` and `review` stand in for the two users of the review host. -/
def main (arguments : List String) : IO UInt32 := do
  let home := (← IO.appPath).parent.getD "."
  let place := System.FilePath.mk ((← IO.getEnv "CLERK_FIXTURE").getD "")
  let act := fun (role : String) => [home.toString ++ "/flow-fixture", "fixture", role]
  let trust : OpenMath.Clerk.Trust := {
    register := place / "register", key := ← IO.FS.readFile (place / "key.asc"),
    clerk := act "worker", reviewer := [(place / "reviewer").toString], pause := 50 }
  OpenMath.Clerk.trusted.set trust
  match arguments with
  | ["laptop"] =>
    OpenMath.Clerk.trusted.set { OpenMath.Clerk.laptop with key := trust.key, pause := 50 }
    OpenMath.Clerk.checkConnection
    OpenMath.Clerk.obtain (← IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd)))
    return 0
  | "fixture" :: role :: rest =>
    try
      let duty := if role == "reviewer" then OpenMath.Clerk.Role.reviewer else .worker
      let source := (place / "github").toString ++ "/"
      OpenMath.Clerk.serve { trust, home := place / "home", source, api := s!"file://{place}/api/", filer := role, role := duty } rest
      return 0
    catch problem =>
      IO.eprintln problem
      return 1
  | _ => OpenMath.Flow.run arguments
