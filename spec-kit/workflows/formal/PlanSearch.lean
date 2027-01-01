import Std.Time
import Wire

open Lean OpenMath.Wire

namespace OpenMath.Plan

def taskId (name : String) : Bool :=
  match name.toList with
  | 'T' :: d :: rest => d.isDigit && match rest.dropWhile Char.isDigit with
    | [] => true
    | [c] => c.isLower
    | _ => false
  | _ => false

def issueRef (name : String) : Bool :=
  match name.splitOn "#" with
  | [repo, number] =>
    match repo.splitOn "/" with
    | [owner, project] => owner != "" && project != "" && !repo.contains '#' && !repo.toList.any space &&
      number != "" && !number.startsWith "0" && number.all Char.isDigit
    | _ => false
  | _ => false

def exactFields (row : Json) (required optional : List String) : Bool :=
  required.all (fun k => (row.getObjVal? k).isOk) &&
    (entries row).all fun (k, _) => required.contains k || optional.contains k

def field (row : Json) (k : String) := text (get row k)
def texts (row : Json) (k : String) := (rows (get row k)).map text

structure Search where
  sources : List Json
  records : List Json
  deriving BEq, ToJson, FromJson

instance : Repr Search where reprPrec s _ := repr (toJson s).compress

def Search.validate (search : Search) (ids : List String) : Except String Unit := do
  let mut known := []
  for src in search.sources do
    let keys := ["id", "repository", "revision", "license", "toolchain", "use", "compiles"]
    unless exactFields src keys [] && keys.all (fun k => field src k != "") do
      throw "Each search source needs an id, repository, revision, license, toolchain, use and compiles"
    let id := field src "id"
    unless ["mathlib", "require", "port"].contains (field src "use") &&
        ["yes", "no", "unknown"].contains (field src "compiles") do
      throw s!"Invalid use or compiles for source {id}"
    if known.contains id then throw s!"Duplicate source {id}"
    known := id :: known
  let mut covered := []
  for r in search.records do
    let keys := ["tasks", "searched_on", "sources", "queries", "result", "matches"]
    unless exactFields r keys ["note"] &&
        ["tasks","sources","queries","matches"].all (fun k => (get r k).getArr?.isOk) &&
        ["tasks","sources","queries"].all (fun k => (texts r k).all (· != "")) &&
        (!(r.getObjVal? "note").isOk || (get r "note").getStr?.isOk) do
      throw "Malformed search record"
    if (texts r "tasks").isEmpty then throw "A search record names its tasks"
    for tid in texts r "tasks" do
      unless ids.contains tid do throw s!"Search record of unknown task {tid}"
      if covered.contains tid then throw s!"{tid} has two search records"
      covered := tid :: covered
    let date := field r "searched_on"
    unless date.length == 10 && !date.startsWith "0000" &&
        (Std.Time.PlainDate.fromLeanDateString date).isOk do
      throw "searched_on is an ISO date"
    let result := field r "result"
    let matches_ := rows (get r "matches")
    let sources := texts r "sources"
    let queries := texts r "queries"
    unless ["internal","recorded","found","partial","none"].contains result do
      throw "Unknown search result"
    if result == "internal" || result == "recorded" then
      unless sources.isEmpty && queries.isEmpty do
        throw s!"The result {result} has no sources, queries or matches"
    else if sources.isEmpty || queries.isEmpty then
      throw "State the sources that were searched and the queries"
    if ["internal","recorded","partial"].contains result && field r "note" == "" then
      throw s!"The result {result} requires a note"
    unless !matches_.isEmpty == (result == "found" || result == "partial") do
      throw "Matches are listed exactly for found and partial"
    for id in sources do
      unless known.contains id do throw s!"Unknown source {id}"
    for item in matches_ do
      unless exactFields item ["source","path","declaration"] ["differences"] &&
          (entries item).all (fun (_, v) => text v != "") &&
          sources.contains (field item "source") do
        throw "A match needs a searched source, path, declaration and optional differences"

def Search.forTasks (search : Search) (ids : List String) : List Json :=
  search.records.filterMap fun r =>
    let selected := (texts r "tasks").filter ids.contains
    let matches_ := (rows (get r "matches")).map fun m =>
      let src := search.sources.find? fun s => field s "id" == field m "source"
      m.mergeObj (Json.mkObj [("source", toJson src)])
    if selected.isEmpty then none else
      some <| Json.mkObj ([("tasks", toJson selected), ("searched_on", get r "searched_on"),
        ("result", get r "result"), ("matches", toJson matches_)] ++
        if field r "note" == "" then [] else [("note", get r "note")])

def Search.gaps (search : Search) (paths ids completed : List String) : List String :=
  let covered := search.records.flatMap (texts · "tasks")
  if paths.any (·.endsWith ".lean") then
    ids.filter fun tid => !completed.contains tid && !covered.contains tid
  else []

theorem Search.coverage {s : Search} {paths ids done : List String}
    (writes : paths.any (·.endsWith ".lean") = true) (ok : s.gaps paths ids done = [])
    {id : String} (member : id ∈ ids) (unfinished : id ∉ done) :
    ∃ record ∈ s.records, id ∈ texts record "tasks" := by
  apply Classical.byContradiction
  intro missing
  have gap : id ∈ s.gaps paths ids done := by
    simpa [gaps, writes, member, unfinished] using missing
  simp [ok] at gap

def searchRefusal (feature : String) (ids : List String) :=
  s!"{feature}: no recorded search for existing formalizations for {", ".intercalate ids}. " ++
  "Search first and add the result to formalization_search in plan.json " ++
  "(spec-kit/workflows/README.md, Search before proving)"

end OpenMath.Plan
