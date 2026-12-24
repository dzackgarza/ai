import SpeckitLanes

open Lean
open OpenMath.Wire
open OpenMath.Contract

namespace OpenMath.Speckit

open OpenMath.Proof (refused halt runDirectory)

abbrev Stop := List (String × Json)

abbrev Deciding := ExceptT Stop IO

def stop (reason : String) (fields : Stop := []) : Deciding α :=
  ExceptT.mk (pure (.error (("reason", Json.str reason) :: fields)))

def planning : Stop := [("repair", .str "planning")]

def ended : List String := ["retired_workflow", "exhausted", "stuck"]

def quotedList (values : List String) : String :=
  "[" ++ ", ".intercalate (values.map fun value => "'" ++ value ++ "'") ++ "]"

def named : Option String → String
  | some value => value
  | none => "None"

def fed (directory : Option String) (cmd : String) (args : List String) (input : String) : IO IO.Process.Output := do
  let child ← IO.Process.spawn { cmd := cmd, args := args.toArray, cwd := directory.map fun path => (path : System.FilePath), stdin := .piped, stdout := .piped, stderr := .piped }
  let out ← IO.asTask child.stdout.readToEnd Task.Priority.dedicated
  let err ← IO.asTask child.stderr.readToEnd Task.Priority.dedicated
  let (handle, child) ← child.takeStdin
  handle.putStr input
  handle.flush
  let code ← child.wait
  return { exitCode := code, stdout := ← IO.ofExcept out.get, stderr := ← IO.ofExcept err.get }

def must (directory : String) (cmd : String) (args : List String) : IO Unit := do
  let child ← IO.Process.spawn { cmd := cmd, args := args.toArray, cwd := some directory, stdin := .null }
  let code ← child.wait
  if code != 0 then
    let line := " ".intercalate (cmd :: args)
    refused s!"Command '{line}' returned non-zero exit status {code}."

structure TaskLine where
  lead : Nat
  mark : Char
  id : String

def bounded (rest : List Char) : Bool := rest.head?.all fun c => !Stage.wordy c

def label (chars : List Char) : Option String :=
  match chars with
  | 'T' :: more =>
    let digits := more.takeWhile Char.isDigit
    if digits.isEmpty then none else
    match more.drop digits.length with
    | letter :: beyond =>
      if letter.isLower && bounded beyond then some (String.ofList ('T' :: digits ++ [letter]))
      else if bounded (letter :: beyond) then some (String.ofList ('T' :: digits))
      else none
    | [] => some (String.ofList ('T' :: digits))
  | _ => none

def taskLine (line : String) : Option TaskLine :=
  let chars := line.toList
  let lead := (chars.takeWhile fun c => c == ' ' || c == '\t').length
  match chars.drop lead with
  | '-' :: ' ' :: '[' :: mark :: ']' :: ' ' :: rest =>
    if !(mark == ' ' || mark == 'x' || mark == 'X') then none
    else (label (rest.dropWhile (· == '*'))).map fun id => { lead, mark, id }
  | _ => none

def taskStates (text : String) : IO (List (String × Bool)) := do
  let mut states : List (String × Bool) := []
  for line in text.splitOn "\n" do
    if let some found := taskLine line then
      if (states.lookup found.id).isSome then refused s!"Duplicate task identity {found.id}"
      states := states ++ [(found.id, found.mark != ' ')]
  return states

/-- The kind of agent that a plan names for a task: in the task itself, otherwise in the text of its milestone. -/
def taskAgent (listing task : String) : Option String := Id.run do
  let mut milestone : Option String := none
  let mut within : Option String := none
  let mut found : Option String := none
  for line in listing.splitOn "\n" do
    if line.startsWith "## " then
      milestone := none
      within := none
    else if line.startsWith "### " then within := none
    if let some stated := taskLine line then
      within := some stated.id
      if stated.id == task then found := milestone
    if let some agent := Tasks.agentNamed line then
      match within with
      | some id => if id == task then found := some agent
      | none => milestone := some agent
  return found

/-- The tasks whose own text names an open agent. The text of a milestone does not
count: a task stands apart only when its own record is complete. -/
def apartTasks (listing : String) : List String := Id.run do
  let mut within : Option String := none
  let mut found : List String := []
  for line in listing.splitOn "\n" do
    if line.startsWith "## " || line.startsWith "### " then within := none
    if let some stated := taskLine line then within := some stated.id
    if let some id := within then
      if Tasks.standsApart line && !found.contains id then found := found ++ [id]
  return found

def assignedAgents : String := "\n".intercalate
  ["## Milestone v1", "Role: formalization. Agent: weaker, except one file.", "### Unit 1: T001", "- [ ] T001 id = \"T001\"",
   "### Unit 2: T002", "- [ ] T002 id = \"T002\"", "    description = \"Role: core. Agent: frontier. Proves: it.\"",
   "## Milestone v2", "### Unit 3: T003", "- [ ] T003 id = \"T003\"",
   "## Milestone v3", "Role: formalization. Agent: open-high.", "### Unit 4: T004", "- [ ] T004 id = \"T004\"",
   "### Unit 5: T005", "- [ ] T005 id = \"T005\"", "    description = \"Agent: open-standard. Proves: it.\""]

#guard ["T001", "T002", "T003"].map (taskAgent assignedAgents) == [some "weaker", some "frontier", none]
#guard ["T004", "T005"].map (taskAgent assignedAgents) == [some "open-high", some "open-standard"]
#guard apartTasks assignedAgents == ["T005"]

def normalizeTasks (text : String) : String :=
  "\n".intercalate ((text.splitOn "\n").map fun line =>
    match taskLine line with
    | some found => String.ofList (line.toList.take (found.lead + 3) ++ [' '] ++ line.toList.drop (found.lead + 4))
    | none => line)

def lit (word : String) (chars : List Char) : Option (List Char) :=
  if word.toList.isPrefixOf chars then some (chars.drop word.length) else none

def some1 (ok : Char → Bool) (chars : List Char) : Option (String × List Char) :=
  let found := chars.takeWhile ok
  if found.isEmpty then none else some (String.ofList found, chars.drop found.length)

def firstAt (parse : List Char → Option α) : List Char → Option α
  | [] => parse []
  | c :: rest => (parse (c :: rest)).orElse fun _ => firstAt parse rest

structure Span where
  first : String
  last : Option String
  whole : String

def numbered (chars : List Char) : List (String × List Char) :=
  let digits := chars.takeWhile Char.isDigit
  if digits.isEmpty then [] else
  let rest := chars.drop digits.length
  match rest with
  | letter :: beyond =>
    (if letter.isLower then [(String.ofList (digits ++ [letter]), beyond)] else []) ++ [(String.ofList digits, rest)]
  | [] => [(String.ofList digits, [])]

def dash (c : Char) : Bool := c == '-' || c == '–'

def ranged (rest : List Char) : List (String × List Char) :=
  match rest.dropWhile Char.isWhitespace with
  | mark :: more =>
    if !dash mark then [] else
    let next := more.dropWhile Char.isWhitespace
    numbered (match next with
      | 'T' :: digits => digits
      | other => other)
  | [] => []

def spanAt (chars : List Char) : Option (Span × Nat) :=
  match chars with
  | 'T' :: more =>
    let total := chars.length
    let made := fun (first : String) (last : Option String) (rest : List Char) =>
      let used := total - rest.length
      some (({ first, last, whole := String.ofList (chars.take used) } : Span), used)
    (numbered more).firstM fun (first, rest) =>
      ((ranged rest).firstM fun (last, beyond) =>
        if bounded beyond then made first (some last) beyond else none).orElse fun _ =>
        if bounded rest then made first none rest else none
  | _ => none

partial def scanSpans (previous : Option Char) (chars : List Char) (spans : List Span) (rest : List Char) :
    List Span × String :=
  match chars with
  | [] => (spans.reverse, String.ofList rest.reverse)
  | c :: more =>
    let found := if c == 'T' && previous.all (fun before => !Stage.wordy before) then spanAt chars else none
    match found with
    | some (span, used) => scanSpans ((chars.take used).getLast?) (chars.drop used) (span :: spans) rest
    | none => scanSpans (some c) more spans (c :: rest)

def spans (text : String) : List Span × String := scanSpans none text.toList [] []

def padded (width number : Nat) : String :=
  let digits := toString number
  String.ofList (List.replicate (width - digits.length) '0') ++ digits

def spanIds (span : Span) : Except String (List String) :=
  match span.last with
  | none => .ok ["T" ++ span.first]
  | some last =>
    match span.first.toNat?, last.toNat? with
    | some low, some high =>
      if high < low then .error s!"Invalid task range {span.whole}"
      else .ok ((List.range (high + 1 - low)).map fun offset => "T" ++ padded span.first.length (low + offset))
    | _, _ => .error s!"Invalid task range {span.whole}"

def normpath (path : String) : String :=
  let absolute := path.startsWith "/"
  let parts := (path.splitOn "/").foldl (fun (kept : List String) part =>
    if part == "" || part == "." then kept
    else if part == ".." then
      if !kept.isEmpty && kept.getLast? != some ".." then kept.dropLast else if absolute then kept else kept ++ [".."]
    else kept ++ [part]) []
  let joined := "/".intercalate parts
  if absolute then "/" ++ joined else if joined.isEmpty then "." else joined

def under (base relative : String) : String :=
  normpath (if relative.startsWith "/" then relative else base ++ "/" ++ relative)

def directoryOf (path : String) : String := "/".intercalate (path.splitOn "/").dropLast

def linkTarget (chars : List Char) : Option (String × List Char) :=
  some1 (fun c => c != ')' && c != '#' && !c.isWhitespace) chars

def repositoryOrder (line : String) : Option String := do
  let chars := line.toList.dropWhile Char.isWhitespace
  if (String.ofList (chars.take 9)).toLower != "use the [" then none
  let inner := (chars.drop 9).takeWhile (· != ']')
  if ((String.ofList inner).toLower.splitOn "repository-wide").length < 2 then none
  let after ← lit "](" ((chars.drop 9).drop inner.length)
  (linkTarget after).map (·.1)

def orderRow (line : String) : Option (String × String) := do
  let rest ← lit "|" line.toList
  let rest ← lit "|" (rest.dropWhile (· != '|'))
  let rest ← lit "[" (rest.dropWhile Char.isWhitespace)
  let rest ← lit "](" (rest.dropWhile (· != ']'))
  let (target, rest) ← linkTarget rest
  let rest ← lit ")" rest
  let rest ← lit "|" (rest.dropWhile Char.isWhitespace)
  let cell := rest.takeWhile (· != '|')
  let rest ← lit "|" (rest.drop cell.length)
  if rest.all Char.isWhitespace then some (target, String.ofList cell) else none

def taskListPath (target : String) : Bool :=
  match target.splitOn "/" with
  | ["specs", owner, "tasks.md"] => !owner.isEmpty
  | _ => false

def orderRows (owner listing : String) : IO (List (String × Ordered.Row)) := do
  let apart := apartTasks listing
  return (← taskStates listing).map fun (task, done) => (task, ⟨s!"{owner}:{task}", done, apart.contains task⟩)

def executionOrder (feature taskList : String) (read : String → IO (Option String)) : IO (List Ordered.Row) := do
  let sources := (taskList.splitOn "\n").filterMap repositoryOrder
  let mut boxes : List (String × List (String × Ordered.Row)) := [(feature, ← orderRows feature taskList)]
  if sources.isEmpty then
    return ((boxes.lookup feature).getD []).map (·.2)
  let [stated] := sources | invalid s!"{feature}/tasks.md must name exactly one repository-wide order"
  let source := under feature stated
  if !source.startsWith "specs/" then invalid s!"Invalid repository-wide order path {source}"
  let some text ← read source | invalid s!"{feature}/tasks.md names the missing repository-wide order {source}"
  let mut order : List Ordered.Row := []
  for (link, cell) in (text.splitOn "\n").filterMap orderRow do
    let target := under (directoryOf source) link
    if !taskListPath target then invalid s!"{source} has an invalid owning task list {target}"
    let owner := directoryOf target
    if (boxes.lookup owner).isNone then
      let some listed ← read target | invalid s!"{source} refers to the missing task list {target}"
      boxes := boxes ++ [(owner, ← orderRows owner listed)]
    let states := (boxes.lookup owner).getD []
    let (found, residue) := spans cell
    if found.isEmpty || !residue.all (fun (c : Char) => c == ' ' || c == ',' || c == ';' || c == '`' || c == '\t') then
      invalid s!"{source} has an invalid order row for {owner}: {cell}"
    for span in found do
      let ids ← match spanIds span with
        | .ok ids => pure ids
        | .error problem => invalid problem
      for task in ids do
        match states.lookup task with
        | some row => order := order ++ [row]
        | none => invalid s!"{source} orders {owner}:{task}, absent from {target}"
  if order.isEmpty then invalid s!"{source} has no row of the repository-wide execution order"
  let keys := order.map (·.key)
  let omitted := (boxes.flatMap fun (_, states) =>
    (states.filter (!·.2.done)).map (·.2.key)).filter fun key => !keys.contains key
  if !omitted.isEmpty then
    let sorted := (Stage.unique omitted).mergeSort fun a b => !decide (b < a)
    invalid s!"{source} omits unfinished tasks: {", ".intercalate sorted}"
  return order

def leading (pending expected : List String) : Bool :=
  !expected.isEmpty && pending.take expected.length == expected

theorem leading_first {pending expected : List String} (ok : leading pending expected = true) :
    pending.head? = expected.head? ∧ ∃ rest, pending = expected ++ rest := by
  simp only [leading, Bool.and_eq_true, beq_iff_eq] at ok
  have joined : pending = expected ++ pending.drop expected.length := by
    conv => lhs; rw [← List.take_append_drop expected.length pending, ok.2]
  refine ⟨?_, _, joined⟩
  rw [joined]
  cases expected with
  | nil => simp at ok
  | cons head tail => rfl

def laneHead (rows : List Ordered.Row) : IO (Option String) :=
  match Ordered.laneHead rows with
  | .ok head => pure head
  | .error problem => invalid problem

/-- An assignment may hold unfinished tasks of open agents from any place in the
order. Its other tasks must be the next ones of the lane. -/
def turn (rows : List Ordered.Row) (first : Option String) (expected : List String) : Bool :=
  let others := expected.filter fun key => !Ordered.standing rows key
  let pending := ((Ordered.lane rows).filter (!·.2)).map (·.1)
  !expected.isEmpty && (others.isEmpty || (first == others.head? && leading pending others))

def assignmentError (feature : String) (tasks : List String) (current : String)
    (read : String → IO (Option String)) (completed : Bool := false) : IO String := do
  let work : IO String := do
    let found ← executionOrder feature current read
    discard <| laneHead found
    let expected := tasks.map fun task => s!"{feature}:{task}"
    let prior := found.map fun row => if completed && expected.contains row.key then { row with done := false } else row
    let first ← laneHead prior
    if !turn prior first expected then
      return s!"The first unfinished assignment is {named first}, not {quotedList expected}"
    return ""
  match ← work.toBaseIO with
  | .ok reason => return reason
  | .error problem =>
    match invalidOf problem with
    | some reason => return reason
    | none => throw problem

def shownAt (repository path : String) : IO (Option String) := do
  let found ← IO.Process.output { cmd := "git", args := #["-C", repository, "show", "HEAD:" ++ path] }
  return if found.exitCode == 0 then some found.stdout else none

def fixedPlan (feature : String) : List String :=
  [feature ++ "/spec.md", feature ++ "/plan.md", ".specify/memory/constitution.md", "AGENTS.md"]

def statesPlan (feature file : String) : Bool :=
  (fixedPlan feature).contains file || file.startsWith (feature ++ "/records/")

def planChanges (feature : String) (changed owned : List String) : List String :=
  changed.filter fun file => statesPlan feature file || !(file == feature ++ "/debt.md" || owned.contains file)

theorem fixed_plan_never_excused {feature file : String} {changed : List String} (owned : List String)
    (fixed : statesPlan feature file = true) (present : file ∈ changed) :
    file ∈ planChanges feature changed owned := by
  simp [planChanges, present, fixed]

theorem unowned_never_excused {feature file : String} {changed owned : List String}
    (present : file ∈ changed) (other : file ≠ feature ++ "/debt.md") (foreign : file ∉ owned) :
    file ∈ planChanges feature changed owned := by
  simp [planChanges, present, other, foreign]

theorem plan_changes_changed {feature file : String} {changed owned : List String}
    (found : file ∈ planChanges feature changed owned) : file ∈ changed := by
  simp only [planChanges, List.mem_filter] at found
  exact found.1

def governedPaths (feature : String) : List String :=
  [s!":(top,literal){feature}", ".specify/memory/constitution.md", "AGENTS.md",
    s!":(exclude,top,literal){feature}/tasks.md"]

def ownedPatterns (tasks : String) : List String :=
  match Stage.planned tasks with
  | .ok found => (found.flatMap (·.paths)).map Stage.globbed
  | .error _ => []

def planChangesIn (names : List String → IO (List String)) (feature tasks : String) : IO (List String) := do
  let changed ← names (governedPaths feature)
  let patterns := ownedPatterns tasks
  let owned ← if patterns.isEmpty then pure [] else names patterns
  return planChanges feature changed owned

def planRefusal (found : List String) : String :=
  s!"Governing feature artifacts changed: {", ".intercalate found}. Restore these files to the approved plan "
    ++ "revision, or return the run to planning: advance plan_defect at execute-task, and at await-plan advance "
    ++ "revised with --plan-revision NEW_SHA --authority APPROVAL_LOCATOR --allocation ALLOCATION, which name the "
    ++ "independent approval of the corrected plan."

def planCheck (repository feature plan : String) (tasks : List String) : IO String := do
  let revision := Orchestrator.strip (← Proof.capture repository "git" ["rev-parse", "HEAD"])
  let path := feature ++ "/tasks.md"
  if !(← Proof.silent repository "git" ["merge-base", "--is-ancestor", plan, revision]) then
    return "Approved plan is not in this checkout"
  for name in ["spec.md", "plan.md"] do
    discard <| Proof.capture repository "git" ["show", s!"{plan}:{feature}/{name}"]
  let original ← Proof.capture repository "git" ["show", s!"{plan}:{path}"]
  let states ← taskStates original
  if !tasks.all fun task => states.lookup task == some false then
    return "Assigned tasks are not open in the approved planning revision"
  let current ← Proof.capture repository "git" ["show", s!"{revision}:{path}"]
  if normalizeTasks original != normalizeTasks current then
    return "Task text or execution order changed; obtain actual planning correction or refreshed approval"
  let found ← planChangesIn (fun paths => do
    return Stage.outputLines (← Proof.capture repository "git"
      (["diff", "--name-only", "--no-renames", plan, revision, String.ofList ['-', '-']] ++ paths))) feature original
  if !found.isEmpty then return planRefusal found
  let now ← taskStates current
  if tasks.any fun task => now.lookup task != some false then
    return "Assigned task checkbox is not in the required state"
  assignmentError feature tasks current fun name => do
    return some (← Proof.capture repository "git" ["show", s!"{revision}:{name}"])

def boundsAt (chars : List Char) : Option (String × String × String × String) := do
  let rest ← lit "all " chars
  let (count, rest) ← some1 Char.isDigit rest
  let rest ← lit " public source artifacts under `" rest
  let (root, rest) ← some1 (· != '`') rest
  let rest ← lit "` from `" rest
  let (first, rest) ← some1 (· != '`') rest
  let rest ← lit "` through `" rest
  let (last, rest) ← some1 (· != '`') rest
  let _ ← lit "` inclusive at BASE" rest
  return (count, root, first, last)

def ticked (start line : String) : Option String := do
  let rest ← Stage.after start line
  let value := String.ofList (rest.toList.take 40)
  if Stage.hex40 value && (rest.toList.drop 40).head? == some '`' then some value else none

def extension (chars : List Char) : Option (String × List Char) := do
  let rest ← lit "." chars
  let (name, rest) ← some1 Char.isAlphanum rest
  return ("." ++ name, rest)

partial def moreExtensions (found : List String) (chars : List Char) : List String :=
  match (lit ", " chars).bind extension with
  | some (name, rest) => moreExtensions (found ++ [name]) rest
  | none => found

def extensionsAt (chars : List Char) : Option (List String) := do
  let (first, rest) ← (lit "public source extensions " chars).bind extension
  return moreExtensions [first] rest

def artifactRange (repository taskList task : String) (extensions : List String) : Deciding (List String) := do
  let some line := (taskList.splitOn "\n").find? fun line => (taskLine line).map (·.id) == some task
    | refused s!"{task} is a task of the list that task_states read"
  let some (count, root, first, last) := firstAt boundsAt line.toList | return []
  let some base := (taskList.splitOn "\n").findSome? (ticked "BASE: `")
    | stop s!"{task} names an artifact range at BASE, and its tasks.md has no line BASE: `SHA`"
  let listed ← Proof.capture repository "git" ["ls-tree", "-r", "--name-only", base, String.ofList ['-', '-'], root]
  let paths := (listed.splitOn "\n").filter fun path => path != "" && extensions.any fun extension => path.endsWith extension
  if !paths.contains first || !paths.contains last then
    stop s!"{root} at {base} has no {if paths.contains first then last else first}"
  let selected := ((paths.dropWhile (· != first)).reverse.dropWhile (· != last)).reverse
  if some selected.length != count.toNat? then
    stop s!"{task} names {count} artifacts, and {root} at {base} has {selected.length} from {first} through {last}"
  return selected

def accepting (body : String) : Bool :=
  (body.splitOn "\n").any fun line =>
    ((Stage.after "### Independent planning review — ACCEPT" line).map fun rest => bounded rest.toList).getD false

def acceptance (repository : String) (issue : Json) : Deciding Json := do
  let place := s!"repos/{repository}/issues/{Driver.said (get issue "number")}/comments"
  let listed ← Proof.capture "." "gh" ["api", "--paginate", place, "--jq", ".[] | {html_url, created_at, body}"]
  let mut comments : List Json := []
  for line in Stage.outputLines listed do
    comments := comments ++ [← (IO.ofExcept (Json.parse line) : IO Json)]
  match (comments.filter fun comment => accepting (text (get comment "body"))).getLast? with
  | some found => return found
  | none => stop s!"{Driver.said (get issue "html_url")} has no comment with the heading Independent planning review — ACCEPT"

def instant (value : String) : IO Int := do
  match ← Driver.epoch value with
  | some found => return found
  | none => refused s!"Invalid isoformat string: '{value}'"

def refusedStart (refusals : List Json) (unit : String) (binding : Json) (accepted : Deciding Json) : Deciding Unit := do
  for refusal in refusals do
    let stated := (Json.mkObj [("statement_run", .str "")]).mergeObj (get refusal "binding")
    if get refusal "work_unit" != .str unit || stated != binding then continue
    let comment ← accepted
    if (← instant (text (get refusal "updated"))) ≥ (← instant (text (get comment "created_at"))) then
      stop s!"the driver refused this start of {unit} at {text (get refusal "updated")}: {text (get refusal "block")}"
        [("refused", Json.mkObj [("checkout", get refusal "checkout"), ("work_unit", .str unit),
          ("block", get refusal "block"), ("updated", get refusal "updated")])]

def documentMarker : String := "<!-- itree-task-document:v1:start -->"

def grouped (text : String) : Bool := (text.splitOn documentMarker).length > 1

def taskDocumentsAt (repository feature : String) (candidate : Option String) : IO Json := do
  let request := Json.mkObj [("revision", .str "HEAD"), ("wanted", .str s!"{feature}/tasks.md"),
    ("candidate", (candidate.map Json.str).getD .null)]
  let done ← fed (some repository) (← IO.appPath).toString ["stage", "read", "task-documents"] request.compress
  if done.exitCode != 0 then invalid (Orchestrator.strip done.stderr)
  IO.ofExcept (Json.parse done.stdout)

def readyTasks (repository feature : String) (candidate : Option String := none) : Deciding (List String) := do
  let documents ← match ← (taskDocumentsAt repository feature candidate).toBaseIO with
    | .ok found => pure found
    | .error problem => match invalidOf problem with
      | some reason => stop reason
      | none => (throw problem : IO Json)
  let directory ← IO.FS.createTempDir
  let origin ← IO.Process.output { cmd := "git", args := #["-C", repository, "remote", "get-url", "origin"] }
  let slug := if origin.exitCode == 0 then Json.str (Stage.remoteSlug origin.stdout) else .null
  let request := Json.mkObj [("target", .str s!"{feature}/tasks.md"), ("documents", documents),
    ("output", .str s!"{directory}/dependencies.dot"), ("repository", slug)]
  let result ← (Tasks.answer directory request).toBaseIO
  IO.FS.removeDirAll directory
  match result with
  | .error problem => stop s!"{feature}/tasks.md at HEAD: {problem}"
  | .ok graph =>
    let ready := rows (get graph "ready")
    if ready.isEmpty then
      stop (s!"{feature}/tasks.md at HEAD has no ready unit: " ++ "; ".intercalate (Reap.names (get graph "waiting")))
    return ready.map fun unit => ",".intercalate (Reap.names (get unit "tasks"))

def lapsed (state : String) (holder : Bool) (age : Int) : Bool :=
  ["paused", "review_issued"].contains state && !holder && decide (Monitor.bound * 1000 < age)

theorem abandoned_lapses {state : String} {age : Int} (paused : ["paused", "review_issued"].contains state = true)
    (old : Monitor.bound * 1000 < age) : lapsed state false age = true := by
  simp only [lapsed, paused, old, decide_true, Bool.not_false, Bool.and_self]

theorem held_keeps (state : String) (age : Int) : lapsed state true age = false := by
  simp [lapsed]

def runHolds (openRuns : List (String × Json)) : IO (List (String × Json) × List Json) := do
  let now ← instant "now"
  let mut unheld : List (String × Json) := []
  for (checkout, entry) in openRuns do
    let state := text (get entry "state")
    if ["paused", "review_issued"].contains state then
      if lapsed state (Reap.has entry "holder") (now - (← instant (text (get entry "updated")))) then
        unheld := unheld ++ [(checkout, entry)]
  let held := (openRuns.filter fun pair => !ended.contains (text (get pair.2 "state")) && !unheld.contains pair).map
    fun (checkout, entry) => Json.mkObj (("checkout", Json.str checkout) ::
      (["run_id", "work_unit", "state", "holder", "block"].filterMap fun key =>
        if truthy (get entry key) then some (key, get entry key) else none))
  return (unheld, held)

def sortedNames (values : List String) : List String :=
  (Stage.unique values).mergeSort fun a b => !decide (b < a)

def afterMarker (chars : List Char) : Option (List Char) :=
  (lit "**After:**" chars).orElse fun _ => lit "**After**:" chars

def unmetAfter (taskList : String) (boxes : List (String × Bool)) (task : String) : IO (List String) := do
  let tail := (taskList.splitOn "\n").dropWhile fun line => (taskLine line).map (·.id) != some task
  let first :: rest := tail | refused s!"{task} is a task of the list that task_states read"
  let block := "\n".intercalate (first :: rest.takeWhile fun line => (taskLine line).isNone)
  let some marked := firstAt afterMarker block.toList | return []
  let stated := ((String.ofList (marked.dropWhile Char.isWhitespace)).splitOn "**").headD ""
  let mut required : List String := []
  for span in (spans stated).1 do
    match spanIds span with
    | .ok ids => required := required ++ ids
    | .error problem => invalid problem
  if required.isEmpty then
    return sortedNames (((boxes.takeWhile (·.1 != task)).filter (!·.2)).map (·.1))
  return sortedNames (required.filter fun candidate => boxes.lookup candidate != some true)

def activeRoots (found : List (String × Json)) : List (String × Json) :=
  found.filter fun (_, row) => !ended.contains (text (get row "state")) && (parentRun row).isEmpty

def setHead (head : IO.Ref Json) (fields : List (String × Json)) : IO Unit :=
  head.modify fun known => known.mergeObj (Json.mkObj fields)

def recoverHead (head : IO.Ref Json) (found : List (String × Json)) (lanes : Json) (identity : String) :
    Deciding (Option Json) := do
  let roots := activeRoots found
  if roots.isEmpty then return none
  let [(checkout, root)] := roots | stop s!"Competing assignments for {identity}" planning
  let listed := rows (get lanes checkout)
  let mut branch := [root]
  for _ in [0:listed.length + 1] do
    let last := text (get (branch.getLastD .null) "run_id")
    let children := listed.filter fun row => get row "status" != .str "refused"
      && !ended.contains (text (get row "state")) && parentRun row == last
    let child :: others := children | break
    if !others.isEmpty || (branch.any fun row => get row "run_id" == get child "run_id") then
      stop s!"Conflicting subordinate runs for {identity}" planning
    branch := branch ++ [child]
  let ids := branch.map fun row => text (get row "run_id")
  if (entries lanes).any fun (path, rowsThere) => path != checkout
      && (rows rowsThere).any fun row => ids.contains (text (get row "run_id")) then
    stop s!"Multiple checkouts claim one run of {identity}" planning
  setHead head [("run_ids", toJson (sortedNames ids))]
  if branch.length > 1 then
    setHead head [("parents", Json.mkObj ((branch.drop 1).map fun row => (text (get row "run_id"), Json.str (parentRun row))))]
  let (unheld, held) ← runHolds (branch.map fun row => (checkout, row))
  if !held.isEmpty || branch.length > 1 then
    stop s!"an open run holds {identity}" [("held_by", .arr held.toArray)]
  let run := (unheld.head?.map fun pair => get pair.2 "run_id").getD .null
  return some (Json.mkObj [("action", Json.mkObj [("kind", .str "hand"), ("run_id", run), ("checkout", .str checkout)])])

def latestEnded (openRuns : List (String × Json)) (fits : Json → Bool) : IO (Option (String × Json)) := do
  let updated := fun (pair : String × Json) => text (get pair.2 "updated")
  let finished := (openRuns.filter fun pair => ended.contains (text (get pair.2 "state")) && fits pair.2).mergeSort
    fun a b => !decide (updated b < updated a)
  match finished.reverse with
  | last :: before :: _ =>
    if updated before == updated last then invalid s!"Ambiguous predecessors of {text (get last.2 "work_unit")}"
    return some last
  | [last] => return some last
  | [] => return none

def put (fields : List (String × Json)) (changed : List (String × Json)) : List (String × Json) :=
  (fields.filter fun (key, _) => !(changed.map (·.1)).contains key) ++ changed

def allEntries (lanes : Json) : List (String × Json) :=
  (entries lanes).flatMap fun (checkout, listed) => (rows listed).map fun row => (checkout, row)

def issueAction (issue lanes : Json) (head : IO.Ref Json) : Deciding Json := do
  let identity ← workIdentity (text (get issue "html_url"))
  let mut found : List (String × Json) := []
  for (checkout, entry) in allEntries lanes do
    if get entry "status" != .str "refused" then
      if (← workIdentity (text (get entry "work_unit"))) == identity then found := found ++ [(checkout, entry)]
  if let some recovery ← recoverHead head found lanes identity then return recovery
  if (allEntries lanes).any fun (_, row) => get row "status" != .str "refused"
      && !ended.contains (text (get row "state")) && truthy (get row "tasks") then
    stop s!"Reconcile existing feature work before opening {identity}" planning
  let mut action := [("kind", Json.str "issue"), ("checkout", Json.str ".")]
  if let some (checkout, entry) ← latestEnded found fun entry => get entry "workflow" == .str "owner-sdd" then
    action := put action [("checkout", .str checkout), ("supersede", get entry "run_id")]
  return Json.mkObj [("action", Json.mkObj action)]

structure Owned where
  issue : Json
  repository : String
  feature : String
  taskList : String
  order : List String
  selected : Option String

def authorityLine (line : String) : Option (Nat × String) := do
  let rest ← Stage.after "Authority:" line
  let rest ← lit "[#" (rest.toList.dropWhile Char.isWhitespace)
  let (number, rest) ← some1 Char.isDigit rest
  let rest ← lit "](" rest
  let url := String.ofList (rest.takeWhile fun c => c != ')' && !c.isWhitespace)
  let _ ← lit ")" (rest.drop url.length)
  let path ← Stage.after "https://github.com/" url
  match path.splitOn "/issues/" with
  | first :: more =>
    let last := more.getLastD ""
    if first.isEmpty || more.isEmpty || last.isEmpty || !last.all Char.isDigit then none
    else some (number.toNat!, url)
  | [] => none

def rsplit (key : String) : String × String :=
  let parts := key.splitOn ":"
  (":".intercalate parts.dropLast, parts.getLastD "")

def owningFeature (repository : String) (issue : Json) : Deciding Owned := do
  let url := text (get issue "html_url")
  let repo ← Tasks.mirror repository
  let found ← IO.Process.output { cmd := "git", args := #["-C", repo, "grep", "-F", "-e", s!"]({url})", "HEAD", String.ofList ['-', '-'], "specs/*/spec.md"] }
  if found.exitCode != 0 && found.exitCode != 1 then refused found.stderr
  let features := sortedNames ((Stage.outputLines found.stdout).filterMap fun row =>
    match ((Stage.after "HEAD:" row).getD row).splitOn ":" with
    | path :: line => if (":".intercalate line).startsWith "Authority:" then some (Stage.parentOf path) else none
    | [] => none)
  if features.length > 1 then
    stop s!"{features.length} spec.md files at the head of {repository} have an Authority line for {url}: {quotedList features}"
  let some feature := features.head?
    | return { issue, repository := repo, feature := "", taskList := "", order := [], selected := none }
  let taskList ← Proof.capture repo "git" ["show", s!"HEAD:{feature}/tasks.md"]
  let found ← executionOrder feature taskList (shownAt repo)
  let some key := (← laneHead found).orElse fun _ =>
      (found.find? fun row => Ordered.standing found row.key).map (·.key)
    | stop s!"The governing order of {feature} has no unchecked task for open issue {url}" planning
  let (owner, selected) := rsplit key
  let order := (found.filter fun row => (rsplit row.key).1 == owner).map fun row => (rsplit row.key).2
  if owner == feature then
    return { issue, repository := repo, feature, taskList, order, selected := some selected }
  let specification := (← shownAt repo s!"{owner}/spec.md").getD ""
  let some (number, link) := (specification.splitOn "\n").findSome? authorityLine
    | stop (s!"{owner}/spec.md at the head of {repository} has no Authority line, and {owner} owns {selected}, " ++
        "the first unchecked task of the repository-wide order")
  let owning := Json.mkObj [("number", toJson number), ("html_url", .str link)]
  let listed ← shownAt repo s!"{owner}/tasks.md"
  return { issue := owning, repository := repo, feature := owner, taskList := listed.getD "", order, selected := some selected }

def unavailable (unit revision : String) (producers : List Json) (reason : String) : Deciding α :=
  stop s!"{unit} at {revision}: {reason}" [("statement_runs", .arr producers.toArray)]

def tripleAfter (a b : String × String × String) : Bool :=
  a.1 > b.1 || (a.1 == b.1 && (a.2.1 > b.2.1 || (a.2.1 == b.2.1 && a.2.2 ≥ b.2.2)))

def mathematicalAction (feature task revision domain authority : String) (openRuns : List (String × Json))
    (refusals : List Json) (bindings accepted : Json) : Deciding Json := do
  let unit := s!"{feature}:{task}"
  let mut indexed : List ((String × String) × Json) := []
  for (checkout, records) in entries bindings do
    let replaced := (rows records).filterMap fun row => Stage.filled (text (get row "supersedes"))
    for row in rows records do
      let run := text (get row "run_id")
      if !replaced.contains run && get row "feature" == .str feature && get row "tasks" == .str task
          && get row "domain" == .str domain then
        indexed := (indexed.filter fun known => known.1 != (checkout, run)) ++ [((checkout, run), row)]
  let producers := (indexed.filter fun (_, row) =>
      get row "workflow" == .str "research-plan" && get row "plan_revision" == .str revision).map fun ((checkout, _), row) =>
    Json.mkObj (("checkout", Json.str checkout) :: (entries row).filter fun (key, value) => key != "supersedes" || truthy value)
  let completed := producers.filter fun row => get row "status" == .str "completed"
  if completed.length > 1 then unavailable unit revision producers "ambiguous completed statement producers"
  let mut finished : List (String × Json) := []
  let mut previous : List (String × String × String) := []
  for (checkout, entry) in openRuns do
    let workflow := text (get entry "workflow")
    if get entry "tasks" != .str task || !["research-task", "research-plan"].contains workflow then continue
    let run := text (get entry "run_id")
    let some row := indexed.lookup (checkout, run)
      | unavailable unit revision producers s!"cannot bind {run} in {checkout} to this ordered assignment"
    if get row "workflow" != .str workflow then
      unavailable unit revision producers s!"cannot bind {run} in {checkout} to this ordered assignment"
    let state := text (get entry "state")
    let same := get row "plan_revision" == .str revision
    if workflow == "research-plan" then
      if same && state == "retired_workflow" then
        finished := finished ++ [(text (get entry "updated"), row.mergeObj (Json.mkObj [("checkout", .str checkout)]))]
      continue
    if !((state == "unsettled" && !same) || (state == "retired_workflow" && same)) then
      stop s!"{run} holds {unit} at {revision}" [("held_by", .arr #[entry.mergeObj (Json.mkObj [("checkout", .str checkout)])])]
    previous := previous ++ [(text (get entry "updated"), checkout, text (get row "run_id"))]
  let mut action := [("task", Json.str task), ("plan_revision", Json.str revision), ("domain", Json.str domain),
    ("authority", Json.str authority)]
  let mut named := unit
  let mut workflow := "research-task"
  let direct := completed.head?.filter fun producer => !truthy (get producer "legacy_statement")
  if let some producer := direct then
    let proof ← match check Proof.proofAssignment (Json.mkObj [("solution_module", get producer "solution_module"),
        ("budget", get producer "budget")]) with
      | .ok found => pure found
      | .error _ => unavailable unit revision producers s!"{text (get producer "run_id")} has no valid proof assignment"
    action := put action ([("kind", .str "start"), ("checkout", get producer "checkout"),
      ("statement_run", get producer "run_id")] ++ entries proof)
    if !previous.isEmpty then
      if (Stage.unique (previous.map (·.2.1) ++ [text (get producer "checkout")])).length != 1 then
        unavailable unit revision producers "proof predecessor and statement require different checkouts"
      let sorted := previous.mergeSort tripleAfter
      match sorted with
      | first :: second :: _ =>
        if first.1 == second.1 then unavailable unit revision producers "ambiguous proof predecessors"
        action := put action [("supersede", .str first.2.2)]
      | [first] => action := put action [("supersede", .str first.2.2)]
      | [] => pure ()
  else if !completed.isEmpty || !finished.isEmpty then
    let sorted := finished.mergeSort fun a b => !decide (a.1 < b.1)
    let tied := match sorted with
      | first :: second :: _ => first.1 == second.1
      | _ => false
    if (!completed.isEmpty && !finished.isEmpty) || tied then
      unavailable unit revision producers "ambiguous statement predecessors"
    let producer := (completed.head?.orElse fun _ => sorted.head?.map (·.2)).getD .null
    let required := ["checkout", "work_unit", "authority", "lean_project", "statement_module", "proposition"]
    if !required.all fun key => truthy (get producer key) then
      unavailable unit revision producers s!"missing producer inputs for {text (get producer "run_id")}"
    action := put action ([("kind", .str "statement"), ("supersede", get producer "run_id")]
      ++ required.map fun key => (key, get producer key))
    named := text (get producer "work_unit")
    workflow := "research-plan"
  else
    refusedStart refusals unit (startBinding "research-task" (some revision) (some domain) (some authority) none none)
      (pure accepted)
    unavailable unit revision producers "no eligible statement producer"
  let chosen := Json.mkObj action
  let optional := fun (key : String) => Stage.filled (text (get chosen key))
  refusedStart refusals named (startBinding workflow (some revision) (some domain) (optional "authority")
    (optional "supersede") (optional "statement_run")) (pure accepted)
  return Json.mkObj [("feature", .str feature), ("action", chosen)]

def lineValue (start : String) (body : String) (close : String → Option String) : Option String :=
  (body.splitOn "\n").findSome? fun line => (Stage.after start line).bind close

def domainLine (rest : String) : Option String :=
  match rest.splitOn "`" with
  | [value, ""] => if value.isEmpty then none else some value
  | _ => none

def featureAction (repository : String) (owned : Owned) (lanes bindings : Json) (head : IO.Ref Json)
    (observed : Json := .null) : Deciding Json := do
  let accept : Deciding Json := if Reap.has observed "accepted" then pure (get observed "accepted")
    else acceptance repository owned.issue
  let feature := owned.feature
  if feature.isEmpty then return ← issueAction owned.issue lanes head
  let boxes ← taskStates owned.taskList
  let apart := apartTasks owned.taskList
  let mut ordered : List Ordered.Row := []
  for name in owned.order do
    match boxes.lookup name with
    | some done => ordered := ordered ++ [⟨name, done, apart.contains name⟩]
    | none => refused s!"'{name}'"
  let first := (← laneHead ordered).orElse fun _ =>
    (ordered.find? fun row => Ordered.standing ordered row.key).map (·.key)
  if owned.selected.isNone || first != owned.selected then
    stop s!"Ambiguous first unfinished task in {feature}" planning
  let mut selected := owned.selected.getD ""
  let mut task := selected
  let found := (allEntries lanes).filter fun (_, entry) => get entry "feature" == .str feature
  let frontier := fun (unit : String) =>
    (unit.splitOn ",").find? fun member => taskAgent owned.taskList member == some "frontier"
  -- An open agent's unit does not wait for a turn that belongs to a frontier agent or to a blocked unit.
  let closed := fun (unit : String) => (frontier unit).isSome && !found.any fun (_, entry) =>
    get entry "status" != .str "refused" && get entry "tasks" == .str unit
  if grouped owned.taskList then
    let outcome ← ExceptT.lift (readyTasks owned.repository feature).run
    let ready ← match outcome with
      | .ok found => pure found
      | .error fields => stop (text (get (Json.mkObj fields) "reason")) planning
    let next := ready.find? fun unit => (unit.splitOn ",").headD "" == selected
    let waits := next.all closed
    let free := ready.find? fun unit => (unit.splitOn ",").all apart.contains
    let some chosen := if waits then free.orElse fun _ => next else next
      | stop s!"{feature}:{selected} is not the first ready commit unit" planning
    task := chosen
    selected := (chosen.splitOn ",").headD ""
    setHead head [("task", .str task)]
  else
    let missing ← unmetAfter owned.taskList boxes selected
    if !missing.isEmpty || closed selected then
      for row in ordered do
        if task == selected && Ordered.standing ordered row.key && (← unmetAfter owned.taskList boxes row.key).isEmpty then
          task := row.key
    if task == selected && !missing.isEmpty then
      stop s!"{feature}:{selected} requires {", ".intercalate missing}" planning
    selected := task
    setHead head [("task", .str task)]
  let recorded := ((entries bindings).flatMap fun (_, records) => rows records).filter fun record =>
    get record "feature" == .str feature
  let runs := (sortedNames (recorded.map fun record => text (get record "run_id"))).filterMap fun run =>
    (recorded.reverse.find? fun record => get record "run_id" == .str run).map fun record => (run, record)
  let refusals := (found.filter fun (_, entry) => get entry "status" == .str "refused").map fun (checkout, entry) =>
    (Json.mkObj [("checkout", .str checkout)]).mergeObj entry
  let mut openRuns := found.filter fun (_, entry) => get entry "status" != .str "refused" && get entry "tasks" == .str task
  let mut unit := s!"{feature}:{task}"
  if found.any fun (_, row) =>
      let tasks := text (get row "tasks")
      get row "status" != .str "refused" && !ended.contains (text (get row "state")) && (parentRun row).isEmpty
        && (tasks.isEmpty || ((tasks.splitOn ",").contains selected && tasks != task)) then
    stop s!"Reconcile the existing assignment before admitting {unit}" planning
  if openRuns.isEmpty then
    if let some member := frontier task then
      stop (s!"{feature}:{member} is planned for a frontier agent. The orchestrator writes it or waits for its holder; "
        ++ "OpenMath chats take the units that the plan marks weaker, open-standard or open-high.") [("agent", .str "frontier")]
  let planText ← match get observed "plan" with
    | .str stated => pure stated
    | _ => Proof.capture owned.repository "git" ["show", s!"HEAD:{feature}/plan.md"]
  let proseWorkflows := sortedNames (Table.prose.filter fun workflow =>
    (planText.splitOn s!"`{workflow}` workflow").length > 1)
  if proseWorkflows.length > 1 then
    stop s!"{feature}/plan.md names multiple prose workflows for its artifacts: {", ".intercalate proseWorkflows}"
  let extensions := firstAt extensionsAt planText.toList
  if let some workflow := proseWorkflows.head? then
    let some stated := extensions
      | stop s!"{feature}/plan.md must name public source extensions and one task per artifact range"
    if task != selected then
      stop s!"{feature}/plan.md must name public source extensions and one task per artifact range"
    let artifacts ← if Reap.has observed "artifacts" then pure (Reap.names (get observed "artifacts"))
      else artifactRange owned.repository owned.taskList task stated
    if artifacts.isEmpty then
      stop s!"{feature}/plan.md delivers each artifact with the `{workflow}` workflow, and {task} names no artifact range"
    let (chosen, correction) ← artifactHead artifacts bindings feature task
    let some artifact := chosen
      | stop s!"each artifact of {task} of {feature} has a completed prose run, and {task} is not checked"
    setHead head [("artifact", .str artifact)]
    unit := s!"{unit}:{artifact}"
    let exact := unit
    openRuns := openRuns.filter fun (_, row) => get row "work_unit" == .str exact
    if let some recovery ← recoverHead head openRuns lanes unit then
      return (Json.mkObj [("feature", .str feature)]).mergeObj recovery
    let mut action := [("kind", Json.str workflow), ("checkout", Json.str "."), ("task", Json.str task),
      ("artifact", Json.str artifact)]
    let superseded ← latestEnded openRuns fun entry => Table.prose.contains (text (get entry "workflow"))
    if let some fix := correction then
      action := put action [("kind", get fix "workflow"), ("checkout", get fix "checkout"),
        ("supersede", get fix "run_id"), ("correction", get fix "correction")]
    else if let some (checkout, entry) := superseded then
      action := put action [("kind", get entry "workflow"), ("checkout", .str checkout), ("supersede", get entry "run_id")]
    let chosenAction := Json.mkObj action
    refusedStart refusals unit (startBinding (text (get chosenAction "kind")) none none none
      (Stage.filled (text (get chosenAction "supersede"))) none) accept
    return Json.mkObj [("feature", .str feature), ("action", chosenAction)]
  let accepted ← accept
  let mut domains : List (String × List String) := []
  for (run, record) in runs do
    if !Table.prose.contains (text (get record "workflow")) then
      let domain := text (get record "domain")
      domains := (domains.filter (·.1 != domain)) ++ [(domain, ((domains.lookup domain).getD []) ++ [run])]
  if domains.length > 1 then
    stop s!"the runs of {feature} record {domains.length} domains"
      [("domains", Json.mkObj (domains.map fun (domain, ids) => (domain, toJson ids)))]
  let authority := text (get accepted "html_url")
  let body := text (get accepted "body")
  let mut domain := (domains.head?.map (·.1)).getD ""
  if domain.isEmpty then
    let some stated := lineValue "Domain: `" body domainLine | stop s!"{authority} has no line Domain: `D`"
    domain := stated
  let some revision := (body.splitOn "\n").findSome? (ticked "Reviewed revision: `")
    | stop s!"{authority} has no line Reviewed revision: `SHA`"
  for member in task.splitOn "," do
    if !(← artifactRange owned.repository owned.taskList member []).isEmpty then
      stop s!"{member} of {feature} has an artifact range, and {feature}/plan.md names no prose workflow for its artifacts"
  let refusal ← match get observed "refusal" with
    | .str stated => pure stated
    | _ => planCheck owned.repository feature revision (task.splitOn ",")
  if !refusal.isEmpty then stop s!"plan check of {unit} at {revision}: {refusal}" planning
  let mut recoverable : List (String × Json) := []
  for (checkout, row) in activeRoots openRuns do
    if get row "state" == .str "unsettled" && Proof.domains.contains domain then continue
    let matching := (rows (get bindings checkout)).filter fun record => get record "run_id" == get row "run_id"
    let agrees := match matching with
      | [record] => get record "feature" == .str feature && get record "tasks" == .str task
          && get record "workflow" == get row "workflow" && get record "plan_revision" == .str revision
      | _ => false
    if !agrees then
      stop s!"Reconcile {text (get row "run_id")} with the approved assignment {unit} at {revision}" planning
    recoverable := recoverable ++ [(checkout, row)]
  if let some recovery ← recoverHead head recoverable lanes unit then
    return (Json.mkObj [("feature", .str feature)]).mergeObj recovery
  if Proof.domains.contains domain then
    return ← mathematicalAction feature task revision domain authority openRuns refusals bindings accepted
  let mut action := [("kind", Json.str "start"), ("checkout", Json.str "."), ("task", Json.str task),
    ("plan_revision", Json.str revision), ("domain", Json.str domain), ("authority", Json.str authority)]
  if let some (checkout, entry) ← latestEnded openRuns fun entry => get entry "workflow" == .str "research-task" then
    action := put action [("checkout", .str checkout), ("supersede", get entry "run_id")]
  let chosen := Json.mkObj action
  refusedStart refusals unit (startBinding "research-task" (some revision) (some domain) (some authority)
    (Stage.filled (text (get chosen "supersede"))) none) (pure accepted)
  return Json.mkObj [("feature", .str feature), ("action", chosen)]

end OpenMath.Speckit
