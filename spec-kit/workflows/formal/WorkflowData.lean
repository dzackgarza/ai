import Lean.Data.Json

open Lean System

namespace OpenMath.Native

/-- Existing snapshots contain YAML. New checkpoints store JSON, a YAML subset. -/
def document (file : FilePath) : IO Json := do
  let content ← IO.FS.readFile file
  if let .ok parsed := Json.parse content then return parsed
  let out ← IO.Process.output {cmd := "yq", args := #["-o=json","-I=0",".",file.toString]}
  if out.exitCode != 0 then throw (IO.userError s!"Cannot read {file}: {out.stderr}")
  IO.ofExcept (Json.parse out.stdout)

end OpenMath.Native
