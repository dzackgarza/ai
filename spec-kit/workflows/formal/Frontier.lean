import PlanGit
import SpeckitOrder

open Lean

namespace OpenMath.Frontier

abbrev Files := Std.HashSet String

structure FileSize where
  path : String
  lines : Option Nat

structure Change where
  revision : String
  date : String
  step : String
  paths : List String

/-- The first two fields of a Git numstat row are counts. The rest is one
    unquoted filename, which can itself contain tabs and newlines. -/
def fileSize (row : String) : Except String FileSize := do
  let added :: _ :: files@(_ :: _) := row.splitOn "\t" | throw "Invalid Git numstat record"
  let path := "\t".intercalate files
  if added == "-" then return ⟨path, none⟩
  let some n := added.toNat? | throw "Invalid line count"
  return ⟨path, some n⟩

/-- Compare the committed tree with the empty tree. This also works from a
    subdirectory and never counts an uncommitted edit or opens a worktree file. -/
def sizes (head : String) : IO (List FileSize) := do
  let empty := Plan.strip (← Plan.git "." ["hash-object","-t","tree","--stdin"])
  let data ← Plan.git "." ["diff","--no-ext-diff","--no-textconv","--no-renames",
    "--numstat","-z",empty,head]
  IO.ofExcept (((data.splitOn "\x00").filter (· != "")).mapM fileSize)

def change (raw : String) : Except String Change := do
  let header :: paths := raw.splitOn "\x00" | throw "Missing commit metadata"
  let revision :: date :: steps := header.splitOn "\t" | throw "Invalid commit metadata"
  let files := match paths with
    | [] => []
    | first :: more => (first.dropPrefix "\n").toString :: more
  return ⟨revision,date,"\t".intercalate steps,files⟩

/-- Git emits an empty field between commits. Its own trailer reader supplies
    the recorded step. No subject or body is requested. -/
def history (head : String) (options : List String) : IO (List Change) := do
  let format := "--format=%x00%H%x09%as%x09%(trailers:key=Spec-Kit-Step,valueonly,separator=%x2c)"
  let log ← Plan.git "." (["log",format,"--name-only","--no-renames","--no-ext-diff","--no-textconv",
    "--no-color","--no-show-signature","--no-notes","-z"] ++ options ++ [head,"--"])
  if log.isEmpty then return []
  let records := ((log.dropPrefix "\x00").dropSuffix "\x00").toString
  IO.ofExcept ((records.splitOn "\x00\x00").mapM change)

/-- The two path expressions retain the extension's POSIX ERE interface.
    The matcher receives only the NUL-delimited set of Git path names. -/
def select (files : Files) (pattern : String) : IO Files := do
  if pattern.isEmpty then throw (IO.userError "Expected a nonempty path expression")
  let data := "\x00".intercalate files.toList
  let result ← Speckit.fed none "grep" ["-zE","--",pattern] data
  if result.exitCode > 1 then throw (IO.userError (Plan.strip result.stderr))
  return Std.HashSet.ofList ((result.stdout.splitOn "\x00").filter (· != ""))

def supportOnly (support : Files) (c : Change) : Bool :=
  !c.paths.isEmpty && c.paths.all support.contains

theorem support_only_iff (support : Files) (c : Change) :
    supportOnly support c = true ↔ c.paths ≠ [] ∧ ∀ p ∈ c.paths, p ∈ support := by
  simp [supportOnly]

def lines (files : List FileSize) (group : Files) : Nat :=
  files.foldl (fun acc f => if group.contains f.path then acc + f.lines.getD 0 else acc) 0

def frequent (keys : List String) (limit : Nat) : List Json :=
  let counts := keys.foldl (fun (m : Std.HashMap String Nat) k => m.insert k (m.getD k 0 + 1)) {}
  let sorted := counts.toList.mergeSort fun a b => a.2 > b.2 || (a.2 == b.2 && a.1 < b.1)
  (sorted.take limit).map fun (key,n) => Json.mkObj [("key",.str key),("count",toJson n)]

def repair (c : Change) : Bool :=
  ["git-commit-plan-repair","git-commit-repair-artifacts"].contains ((c.step.splitOn ":").getLast?.getD "")

def summary (changes : List Change) (support : Files) : Json :=
  let alone := changes.filter (supportOnly support)
  let total := changes.length
  let tenths := if total == 0 then none else some ((alone.length * 1000 + total / 2) / total)
  Json.mkObj [("commits",toJson total),("support_only",toJson alone.length),
    ("support_only_percent_tenths",toJson tenths),
    ("support_only_days",toJson (frequent (alone.map (·.date)) 3)),
    ("support_only_examples",toJson ((alone.take 10).map (·.revision))),
    ("recorded_repairs",toJson (changes.countP repair))]

def measure (supportPattern productPattern : String) : IO Json := do
  let head ← Plan.rev "." "HEAD^{commit}"
  let files ← sizes head
  let changes ← history head []
  let recent ← history head ["--first-parent","--since=24 hours ago"]
  let paths := changes.flatMap (·.paths)
  let names := Std.HashSet.ofList (files.map (·.path) ++ paths ++ recent.flatMap (·.paths))
  let support ← select names supportPattern
  let product ← select names productPattern
  if let some both := support.toList.find? product.contains then
    throw (IO.userError s!"Overlapping support and product expressions at {both}")
  return Json.mkObj [("revision",.str head),("support",.str supportPattern),("product",.str productPattern),
    ("support_lines",toJson (lines files support)),("product_lines",toJson (lines files product)),
    ("binary_files",toJson (files.countP (·.lines.isNone))),
    ("history",summary changes support),("first_parent_24h",summary recent support),
    ("churn",toJson (frequent paths 20))]

end OpenMath.Frontier
