import Wire

open Lean OpenMath.Wire

/-! What a reply alone decides about the questions. Every function here is structural over
    characters, so the kernel evaluates it and each observed reply can be proved as a case. -/

namespace Stop

abbrev Text := List Char

def field (j : Json) (key : String) := text (get j key)
def flag (j : Json) (key : String) := truthy (get j key)

def infixOf : Text → Text → Bool
  | [], _ => true
  | _ :: _, [] => false
  | p, c :: cs => p.isPrefixOf (c :: cs) || infixOf p cs

def trim (s : Text) : Text :=
  ((s.dropWhile Char.isWhitespace).reverse.dropWhile Char.isWhitespace).reverse

def split (sep : Char) : Text → List Text
  | [] => [[]]
  | c :: cs =>
    match split sep cs with
    | [] => [[]]
    | l :: ls => if c == sep then [] :: l :: ls else (c :: l) :: ls

def letter (c : Char) : Bool := c.isLower || c == '\''

def join : Bool → Bool → Text → Text
  | _, _, [] => []
  | started, gap, c :: cs =>
    let c := if c == '’' then '\'' else c.toLower
    if letter c then (if started && gap then [' ', c] else [c]) ++ join true false cs
    else join started true cs

/-- Lower-case words with one space between them and one at each end. -/
def norm (s : Text) : Text := ' ' :: join false false s ++ [' ']

structure Quote where
  result : Text := []
  closing : Option Char := none
  quoted : Text := []

def Quote.step (q : Quote) (c : Char) : Quote :=
  match q.closing with
  | some last =>
    if c == last then
      let kept := if c == '\x60' && !q.quoted.any Char.isWhitespace then q.quoted ++ q.result else q.result
      { result := ' ' :: kept }
    else { q with quoted := c :: q.quoted }
  | none =>
    if c == '“' || c == '"' || c == '\x60' then
      { result := ' ' :: q.result, closing := some (if c == '“' then '”' else c) }
    else { q with result := c :: q.result }

/-- A line without its quotations. A quoted line and quoted words say what someone else said. -/
def plain (line : Text) : Text :=
  if line.head? == some '>' then [] else
  let q := line.foldl Quote.step {}
  (if q.closing.isSome then q.quoted ++ q.result else q.result).reverse

def among (phrases : List String) (s : Text) : Bool := phrases.any fun p => infixOf p.toList s
def exactly (phrases : List String) (s : Text) : Bool := phrases.any fun p => p.toList == s

def pauses := [" paused on your instruction ", " paused at your request ", " you told me to pause ",
  " you told the coordinator to pause ", " you asked the coordinator to pause ", " you asked me to pause "]

/-- A reply as the phrase lists read it. -/
structure Reading where
  answer : Bool
  output : Text

/-- No reading for a reply that is tagged as mathematics or that reports a pause the owner ordered. -/
def reading (message : Text) : Option Reading :=
  let lines := split '\n' (trim message)
  let tags := (split ' ' ((lines.getLast?.getD []).map Char.toLower)).filter (!·.isEmpty)
  let math := "[math]".toList
  let tag := "[answer]".toList
  if tags.contains math && tags.all (fun t => t == math || t == tag) then none else
  let answer := tags == [tag]
  let body := if answer then lines.dropLast else lines
  let output := norm ([' '].intercalate (body.map plain))
  if among pauses output then none else some ⟨answer, output⟩

/-- A reply and the question before it that together start the handler. -/
structure Pair where
  exact : List String := []
  questions : List String
  replies : List String

structure Rules where
  prompt : String
  repeatPrompt : String := ""
  submissionPrefixes : List String := []
  exactReplies : List String := []
  includingAnswers : List String
  snippets : List String
  pairs : List Pair := []

/-- The phrase lists match the reply without the request that preceded it. -/
def Reading.starts (rules : Rules) (r : Reading) : Bool :=
  exactly rules.exactReplies r.output || among rules.includingAnswers r.output ||
    (!r.answer && among rules.snippets r.output)

/-- The reply alone starts the handler. -/
def starts (rules : Rules) (message : String) : Bool := (reading message.toList).any (·.starts rules)

end Stop
