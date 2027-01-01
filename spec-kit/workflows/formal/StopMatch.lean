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

def hex (c : Char) : Bool := c.isDigit || (c.isLower && c.val ≤ 102)

/-- The short or the full name of a commit: seven to forty characters, each one a digit or a letter
    from a to f, with at least one digit and one letter. -/
def commitName (w : Text) : Bool :=
  7 ≤ w.length && w.length ≤ 40 && w.all hex && w.any Char.isDigit && w.any Char.isLower

/-- The text names a commit. -/
def namesCommit (s : Text) : Bool :=
  (split ' ' (s.map fun c => if c.isAlphanum || c == '_' then c else ' ')).any commitName

/-- Lower-case words, digits and question marks with one space between them and one at each end. -/
def quoteWords (s : Text) : Text :=
  let kept := s.map fun c =>
    if c == '’' then '\'' else if c.isAlphanum || c == '?' || c == '\'' then c.toLower else ' '
  ' ' :: [' '].intercalate ((split ' ' kept).filter (!·.isEmpty)) ++ [' ']

/-- A quoted line of the reply restates a question of the request: the line ends with a question
    mark, and its words stand in the request in that order with that mark. -/
def restates (quotes : List Text) (request : Text) : Bool :=
  let asked := quoteWords request
  quotes.any fun line =>
    let said := trim (line.drop 1)
    said.getLast? == some '?' && said.any Char.isAlpha && infixOf (quoteWords said) asked

/-- The headings and the bold openings of the lines of a reply, each as its words. -/
def openings (lines : List Text) : List Text :=
  lines.filterMap fun line =>
    let l := line.dropWhile fun c => c == ' ' || c == '-' || c == '|'
    if l.head? == some '#' then some (norm l)
    else if "**".toList.isPrefixOf l then some (norm ((l.drop 2).takeWhile (· != '*'))) else none

def pauses := [" paused on your instruction ", " paused at your request ", " you told me to pause ",
  " you told the coordinator to pause ", " you asked the coordinator to pause ", " you asked me to pause "]

/-- A reply as the phrase lists read it. -/
structure Reading where
  tagged : Bool
  quotes : List Text
  output : Text
  commit : Bool
  openings : List Text

/-- No reading for a reply that is tagged as mathematics or that reports a pause the owner ordered. -/
def reading (message : Text) : Option Reading :=
  let lines := split '\n' (trim message)
  let tags := (split ' ' ((lines.getLast?.getD []).map Char.toLower)).filter (!·.isEmpty)
  let math := "[math]".toList
  let tag := "[answer]".toList
  if tags.contains math && tags.all (fun t => t == math || t == tag) then none else
  let tagged := tags == [tag]
  let body := if tagged then lines.dropLast else lines
  let output := norm ([' '].intercalate (body.map plain))
  let own := body.filter (·.head? != some '>')
  if among pauses output then none else
    some ⟨tagged, body.filter (·.head? == some '>'), output, namesCommit ([' '].intercalate own), openings own⟩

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
  completed : List String := []
  pairs : List Pair := []
  /-- A heading or a bold opening of a line with one of these phrases starts the handler, in an answer too. -/
  labels : List String := []
  /-- The name of a commit in the reply starts the handler, with the answer tag too. -/
  commits : Bool := false
  /-- Words of the owner's request that make the name of a commit a part of the answer. -/
  commitRequests : List String := []

def maskCompleted (phrases : List String) (s : Text) : Text :=
  if phrases.isEmpty then s else
  let patterns := phrases.map String.toList
  s.foldr (fun c tail =>
    let line := c :: tail
    if c != ' ' then line else
    match patterns.find? (·.isPrefixOf line) with
    | none => line
    | some p => ' ' :: line.drop (p.length - 1)) []

/-- The phrase lists match the reply. An answer is exempt from the ordinary phrases. -/
def Reading.starts (rules : Rules) (answer : Bool) (r : Reading) : Bool :=
  exactly rules.exactReplies r.output || among rules.includingAnswers r.output ||
    r.openings.any (among rules.labels) ||
    (!answer && among rules.snippets (maskCompleted rules.completed r.output))

/-- The tag makes a reply an answer only when the reply restates a question of the owner's last request.
    Without it an agent can read any message as a question and put a report under the tag. -/
def Reading.answers (r : Reading) (request : Text) : Bool := r.tagged && restates r.quotes request

/-- The reply alone starts the handler, when its tag is taken as it stands. -/
def starts (rules : Rules) (message : String) : Bool :=
  (reading message.toList).any fun r => r.starts rules r.tagged

/-- The pairs whose reply side matches. -/
def Reading.paired (rules : Rules) (r : Reading) : List Pair :=
  rules.pairs.filter fun p => exactly p.exact r.output || among p.replies r.output

/-- What a handler does with a reply. -/
inductive Verdict where
  | silent | again | fire
  deriving DecidableEq

/-- A turn that a handler already continued gets at most the repeat prompt, and only for the reply
    that started it. In a new turn the phrase lists decide, or a pair with the owner's last request.
    The request is the owner's text as written. -/
def verdict (rules : Rules) (message : Text) (continued repeated : Bool) (request : Text) : Verdict :=
  match reading message with
  | none => .silent
  | some seen =>
    let asked := norm request
    if continued then (if repeated then .again else .silent)
    else if seen.starts rules (seen.answers request) ||
        (rules.commits && seen.commit && !among rules.commitRequests asked) ||
        (seen.paired rules).any (fun p => among p.questions asked) then .fire
    else .silent

/-- The reply is the receipt of a submitted answer. -/
def receipt (rules : Rules) (message : Text) : Bool :=
  rules.submissionPrefixes.any fun p => p.toList.isPrefixOf (norm message)

/-- A handler never starts twice in one turn on a new reply. -/
theorem continued_turn_is_silent (rules : Rules) (message request : Text) :
    verdict rules message true false request = .silent := by
  unfold verdict
  split <;> rfl

/-- A reply without a reading starts nothing. -/
theorem unread_reply_is_silent (rules : Rules) (message request : Text) (continued repeated : Bool)
    (none : reading message = none) : verdict rules message continued repeated request = .silent := by
  simp [verdict, none]

def word (c : Char) : Bool := c.isAlphanum || c == '_'

def dotPy : Text → Bool
  | [] => false
  | c :: cs => (c == '.' && "py".toList.isPrefixOf cs && ((cs.drop 2).head?.all fun d => !word d)) || dotPy cs

/-- The text names the task alone: no part of the machinery that produced it. -/
def taskOnly (s : Text) : Bool :=
  let low := s.map Char.toLower
  let words := (split ' ' (low.map fun c => if word c then c else ' ')).filter (!·.isEmpty)
  !among ["hook", "socratic", "agents.md", "skill.md", "sqlite", "traceback", "json", "matched wording",
      "completion policy", "examplecase", "followups", "tool call", "call_id", "/home/"] low &&
    !words.any (fun w => "exam".toList.isSuffixOf w || "examination".toList.isSuffixOf w ||
      w == "form".toList || w == "forms".toList) &&
    !dotPy low

end Stop
