import Wire

open Lean OpenMath.Wire

/-! What a reply alone decides about the questions. No file, session or clock enters here,
    so each observed reply can be stated as a case and proved. -/

namespace Stop

def trim (s : String) := s.trimAscii.toString
def field (j : Json) (key : String) := text (get j key)
def flag (j : Json) (key : String) := truthy (get j key)
def strings (j : Json) (key : String) := (rows (get j key)).map text
def parsed (s : String) := (Json.parse s).toOption.getD .null

def norm (s : String) : String :=
  let words := s.toLower.replace "’" "'" |>.split (fun c => !(c.isLower || c == '\''))
  " " ++ " ".intercalate (words.toList.filterMap fun w => if w.isEmpty then none else some w.toString) ++ " "

def plain (line : String) : String := Id.run do
  if line.startsWith ">" then return ""
  let mut result := ""
  let mut closing := none
  let mut quoted := ""
  for c in line.toList do
    if let some endChar := closing then
      if c == endChar then
        if c == '\x60' && !quoted.toList.any Char.isWhitespace then result := result ++ quoted
        result := result.push ' '
        closing := none
      else quoted := quoted.push c
    else if c == '“' || c == '"' || c == '\x60' then
      closing := some (if c == '“' then '”' else c)
      quoted := ""
      result := result.push ' '
    else result := result.push c
  return if closing.isSome then result ++ quoted else result

def snippets (rules : Json) (key s : String) := (strings rules key).any fun part => s.contains part

def pauses := [" paused on your instruction ", " paused at your request ", " you told me to pause ",
  " you told the coordinator to pause ", " you asked the coordinator to pause ", " you asked me to pause "]

/-- A reply as the phrase lists read it. -/
structure Reading where
  answer : Bool
  output : String

/-- No reading for a reply that is tagged as mathematics or that reports a pause the owner ordered. -/
def reading (message : String) : Option Reading :=
  let reply := trim message
  let reply := if reply.endsWith "</oai-mem-citation>" then
    trim ("\n<oai-mem-citation>".intercalate (reply.splitOn "\n<oai-mem-citation>").dropLast) else reply
  let lines := reply.splitOn "\n"
  let tags := ((lines.getLast?.getD "").toLower.splitOn " ").filter (!·.isEmpty)
  if tags.contains "[math]" && tags.all (fun t => t == "[math]" || t == "[answer]") then none else
  let answer := tags == ["[answer]"]
  let body := if answer then lines.dropLast else lines
  let output := norm (" ".intercalate (body.map plain))
  if pauses.any (fun phrase => output.contains phrase) then none else some ⟨answer, output⟩

/-- The phrase lists match the reply without the request that preceded it. -/
def Reading.starts (rules : Json) (r : Reading) : Bool :=
  (strings rules "exact_replies").contains r.output || snippets rules "including_answers" r.output ||
    (!r.answer && snippets rules "snippets" r.output)

/-- The reply alone starts the questions. -/
def starts (rules : Json) (message : String) : Bool := (reading message).any (·.starts rules)

end Stop
