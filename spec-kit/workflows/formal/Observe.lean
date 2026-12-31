import Stage
import Plan
import Concluded
import Contribution
import Product

/-!
Program steps that look at a fact which an agent has just claimed at a gate. The gate takes the word of
the agent, and the step after it reads the repository. A step here prints what it found and fails
where the claim does not hold, so that the run cannot go on with the claim alone.

An observer reads only what a commit or a remote holds. A file that the agent leaves for the
observer proves nothing. The message of the next commit names only the command to run.
-/

namespace OpenMath.Observe

open Lean (Json toJson)
open Wire (dumps get text)
open Orchestrator (strip)
open Stage

/-- What a look at one file finds: the blob at HEAD, and the tracked or untracked changes since. -/
structure Kept where
  blob : Option String
  changes : String

/-- Why the file cannot count as retained. `none` is the only answer that passes. -/
def Kept.refusal (kept : Kept) : Option String :=
  if kept.blob.isNone then some "is not at HEAD, so there was nothing to retain"
  else if !kept.changes.isEmpty then some "differs from the version at HEAD, so it was not retained"
  else none

/-- A retained file exists at HEAD, and the worktree holds that same version. -/
theorem Kept.retained {kept : Kept} (ok : kept.refusal = none) :
    kept.blob.isSome ∧ kept.changes.isEmpty := by
  unfold Kept.refusal at ok
  split at ok
  · cases ok
  · split at ok
    · cases ok
    · simp_all [Option.isSome_iff_ne_none]

def kept (path : String) : IO Kept := do
  let found ← quietly ["rev-parse", "--verify", "--quiet", "HEAD:" ++ path]
  return {
    blob := if found.exitCode == 0 then filled (strip found.stdout) else none
    changes := ← git ["status", "--porcelain", "--untracked-files=all", "--", path] }

/-- The feature that the run names, or else each feature whose task list belongs to the issue of the run. -/
def features (claim : Claim) : IO (List String) := do
  if let some feature := claim.feature then return [normal feature]
  let lists ← git ["ls-tree", "-r", "--name-only", "HEAD", "--", "specs"]
  let paths := (lists.splitOn "\n").filter fun p => p.endsWith "/plan.json" || p.endsWith "/tasks.md"
  (unique (paths.map parentOf)).filterMapM fun feature => do
    return if (← derivedIssue "" (some feature)) == some claim.identity then some feature else none

/-- The run says that the file of its feature stays as it is. -/
def retained (run file : String) : IO Json := do
  let found ← features (← runContext run (← stateOf run))
  if found.isEmpty then
    throw (IO.userError (s!"Run {run} names no feature directory, so no {file} can have been retained. "
      ++ "Start the run again with the input feature_directory, or answer that the file changed."))
  let blobs ← found.mapM fun feature => do
    let path := feature ++ "/" ++ file
    let seen ← kept path
    if let some reason := seen.refusal then
      throw (IO.userError (s!"{path} {reason}. Restore the version at HEAD and resume the run, "
        ++ "or start the run again and answer that the file changed."))
    return (path, Json.str (seen.blob.getD ""))
  return Json.mkObj [("retained", Json.mkObj blobs)]

/-- The run says that its result is delivered: the remote branch holds HEAD, and no tracked change is
left behind. Without an owned remote there is no publication to look at, as for the push steps. -/
def published : IO Json := do
  let some remote ← destination
    | return Json.mkObj [("published", .null), ("skipped", .str "the repository has no owned push remote")]
  let left ← git ["status", "--porcelain", "--untracked-files=no"]
  if !left.isEmpty then
    throw (IO.userError s!"The delivery leaves uncommitted changes:\n{left}")
  let revision ← git ["rev-parse", "HEAD"]
  let url ← git ["remote", "get-url", "--push", remote]
  discard <| git ["fetch", "--quiet", url, "refs/heads/main"]
  if !(← ancestor revision "FETCH_HEAD") then
    throw (IO.userError s!"{revision} is not on main of the remote, so nothing with it is delivered.")
  return Json.mkObj [("published", .str revision)]

/-- One command of an acceptance, with the lines that the plan shows below it. -/
structure Demand where
  command : String
  expected : List String

/-- A literal here-document at the end of a console prompt, as in `python3 - <<'PY'`. -/
private def hereEnd (command : String) : Option String := do
  let [_, tail] := command.splitOn "<<" | none
  let raw := strip tail
  let tag := if ["'", "\""].any (fun q => raw.startsWith q && raw.endsWith q) then
      ((raw.drop 1).dropEnd 1).toString
    else raw
  guard (!tag.isEmpty && tag.toList.all (fun c => c.isAlphanum || c == '_'))
  return tag

/-- A backslash can continue a prompt into a compound command. Let the same shell that
runs it locate the end of that command, without executing the acceptance during planning. -/
private def continues (command : String) : IO Bool := do
  if ((command.toList.reverse.takeWhile (· == '\\')).length % 2) == 1 then return true
  let parsed ← IO.Process.output {
    cmd := "bash"
    args := #["--noprofile", "--norc", "-n", "-c", command]
    env := #[("LC_ALL", some "C"), ("BASH_ENV", none)] }
  if parsed.exitCode == 0 then return false
  if parsed.stderr.contains "unexpected end of file" then return true
  throw (IO.userError parsed.stderr)

/-- Keep input, including blank lines and literal prompts, in the command that reads it.
Only the lines after its closing delimiter describe the expected output. -/
private def consoleBlock (block : String) : IO (List Demand) := do
  let mut found : List Demand := []
  let mut pending := none
  let mut continued := false
  for line in block.splitOn "\n" do
    if continued then
      let last :: earlier := found | throw (IO.userError "Missing console prompt.")
      if line.startsWith "$ " then throw (IO.userError "A continued command ends before the next prompt.")
      let whole := last.command ++ "\n" ++ line
      found := { last with command := whole } :: earlier
      pending := hereEnd whole
      continued ← if pending.isSome then pure false else continues whole
      continue
    match pending, found with
    | some tag, last :: earlier =>
      found := { last with command := last.command ++ "\n" ++ line } :: earlier
      if line == tag then pending := none
    | _, _ =>
      if let some command := after "$ " line then
        found := ⟨command, []⟩ :: found
        pending := hereEnd command
        if command.endsWith "\\" then continued ← continues command
      else if let last :: earlier := found then
        found := { last with expected := last.expected ++ [line] } :: earlier
  if let some tag := pending then throw (IO.userError s!"A console here-document has no closing {tag} line.")
  if continued then throw (IO.userError "Incomplete continued console command.")
  return found.reverse

/-- The commands in the `console` blocks of an acceptance, one list for each block. -/
def demands (acceptance : String) : IO (List (List Demand)) :=
  ((acceptance.splitOn "```console\n").drop 1).mapM fun rest =>
    consoleBlock ((rest.splitOn "\n```").headD "")

/-- A part of a line that the plan shows. -/
inductive Piece where
  | shown (text : List Char)
  | any
  | number

/-- What follows the number that begins the text. `none` when no number begins it. -/
def afterNumber (line : List Char) : Option (List Char) :=
  match line with
  | first :: rest =>
    if !first.isDigit then none else
    match rest.dropWhile Char.isDigit with
    | '.' :: next :: more => some (if next.isDigit then more.dropWhile Char.isDigit else '.' :: next :: more)
    | tail => some tail
  | [] => none

/-- In a line of a plan `...` stands for any text and a name in angle brackets, as `<n>`, for a number. -/
def pieces (line : String) : List Piece :=
  (line.splitOn "...").map cut |>.intersperse [.any] |>.flatten
where
  cut (part : String) : List Piece :=
    match part.splitOn "<" with
    | [] => []
    | first :: rest => .shown first.toList :: (rest.map fun next =>
        match next.splitOn ">" with
        | _ :: tail :: more => [.number, .shown (">".intercalate (tail :: more)).toList]
        | _ => [.shown ('<' :: next.toList)]).flatten

def fits : List Piece → List Char → Bool
  | [], line => line.isEmpty
  | .shown text :: more, line => text.isPrefixOf line && fits more (line.drop text.length)
  | .any :: more, [] => fits more []
  | .any :: more, first :: rest => fits more (first :: rest) || fits (.any :: more) rest
  | .number :: more, line => (afterNumber line).any (fits more)
termination_by found line => (found.length, line.length)

/-- A place that the plan leaves open for a number takes nothing else, so that leaving one open does
not switch the comparison off. -/
theorem number_shown {more : List Piece} {line : List Char} (ok : fits (.number :: more) line = true) :
    ∃ first rest, line = first :: rest ∧ first.isDigit = true := by
  unfold fits at ok
  cases line with
  | nil => simp [afterNumber] at ok
  | cons first rest =>
    refine ⟨first, rest, rfl, ?_⟩
    cases seen : first.isDigit
    · simp [afterNumber, seen] at ok
    · rfl

def reads (expected printed : String) : Bool :=
  strip expected == strip printed || fits (pieces (strip expected)) (strip printed).toList

/-- Every expected line is read among the printed lines, in the order of the plan. -/
def follows (expected printed : List String) : Bool :=
  match expected, printed with
  | [], _ => true
  | _ :: _, [] => false
  | want :: wanted, line :: later =>
    if reads want line then follows wanted later else follows (want :: wanted) later

/-- What the plan shows below a command decides. A command below which the plan shows nothing, or only
`...`, must succeed. -/
def Demand.met (demand : Demand) (code : Nat) (printed : List String) : Bool :=
  let expected := demand.expected.filter fun line => !["", "..."].contains (strip line)
  if expected.isEmpty then code == 0 else follows expected printed

/-- A line that the plan shows is in what the command printed. -/
theorem follows_reads {expected printed : List String} (ok : follows expected printed = true) :
    ∀ want ∈ expected, ∃ line ∈ printed, reads want line = true := by
  induction printed generalizing expected with
  | nil => cases expected <;> simp_all [follows]
  | cons line later step =>
    cases expected with
    | nil => simp
    | cons want wanted =>
      unfold follows at ok
      split at ok
      next seen =>
        intro asked member
        rcases List.mem_cons.mp member with same | member
        · exact ⟨line, by simp, same ▸ seen⟩
        · obtain ⟨found, among, read⟩ := step ok asked member
          exact ⟨found, by simp [among], read⟩
      next =>
        intro asked member
        obtain ⟨found, among, read⟩ := step ok asked member
        exact ⟨found, by simp [among], read⟩

/-- The acceptance of one task in the text of its list. -/
def acceptanceOf (list task : String) : Except String String := do
  if (strip list).startsWith "{" then
    let plan ← OpenMath.Plan.parseText list
    let some found := plan.tasks.find? (·.id == task) | throw s!"Unknown planned task {task}"
    return found.acceptance
  let _ :: body := (lines list).dropWhile fun line => (boxed line).all (·.id != task)
    | throw s!"The planned task list does not hold {task}."
  let own := body.takeWhile fun line => (boxed line).isNone
  let some value := own.findSome? fun line => after "acceptance = " (strip line)
    | throw s!"{task} has no acceptance in the planned task list."
  return text (← Json.parse value)

/-- Runs the commands of one block in one shell, as a person would who follows the plan. -/
def performed (block : List Demand) : IO (List (Nat × List String)) := do
  let mark := s!"speckit-{← IO.rand 0 1000000000}"
  let script := "\n".intercalate (block.map fun demand =>
    "{ " ++ demand.command ++ "\n} 2>&1 </dev/null\nprintf '\\n%s %s\\n' " ++ mark ++ " \"$?\"")
  let out ← IO.Process.output {
    cmd := "bash"
    args := #["-c", script]
    env := #[("SPECKIT_GIT_RUN", none), ("SPECKIT_GIT_STEP", none)] }
  let step := fun (found, held) line =>
    match after (mark ++ " ") line with
    | some code => (found ++ [(code.toNat?.getD 1, held)], [])
    | none => (found, held ++ [line])
  let (found, held) := (out.stdout.splitOn "\n").foldl step ([], ([] : List String))
  return found ++ (if found.length < block.length then [(out.exitCode.toNat, held)] else [])

/-- The command of a defect's failing test, from the message of the commit that brings the test. -/
def regressionOf (message : String) : Option String :=
  (lines message).findSome? fun line => (after "Regression: " (strip line)).bind (filled ∘ strip)

/-- A failing test must have run: the shell answers 126 or 127 for a command that it cannot start, and
`timeout` answers 124 for one that did not finish. -/
def failed (code : Nat) : Bool := code != 0 && ![124, 126, 127].contains code

/-- The regression that the message of the next commit names, or else the newest one that is committed. -/
def regression (run : String) : IO (Option String) := do
  let message := runs / run / "commit-message.txt"
  if ← message.pathExists then
    if let some next := regressionOf (← IO.FS.readFile message) then return some next
  return regressionOf (← git ["log", "-1", "--format=%B", "--grep=^Regression: "])

def witnessed (command : String) (holds : Nat → Bool) (want : String) : IO Json := do
  let some (code, printed) := (← performed [⟨command, []⟩]).head?
    | throw (IO.userError s!"`{command}` did not run.")
  IO.eprintln s!"$ {command}\n{"\n".intercalate printed}\nexit status {code}"
  if !holds code then throw (IO.userError s!"The regression `{command}` ended with exit status {code}. {want}")
  return Json.mkObj [("command", .str command), ("status", toJson code)]

/-- The agent says that a test shows the defect: the program runs it before the correction. -/
def reproduced (run : String) : IO Json := do
  let some command ← regression run
    | throw (IO.userError ("No commit names the failing test. Write the one command that runs it as the line "
        ++ s!"`Regression: COMMAND` in the message of its commit and run speckit-flow resume {run}."))
  return Json.mkObj [("reproduced", ← witnessed command failed
    ("A test that shows the defect runs and fails before the correction. Correct the test or the command, "
      ++ s!"stage the correction and run speckit-flow resume {run}."))]

/-- The agent says that a defect is repaired already: the program runs the test that would show it. Only the
line that this run writes counts, because the newest commit with such a line can belong to another defect. -/
def repaired (run : String) : IO Json := do
  let message := runs / run / "commit-message.txt"
  let written ← if ← message.pathExists then IO.FS.readFile message else pure ""
  let some command := regressionOf written
    | throw (IO.userError ("No command shows that the defect is repaired. Write the one command that runs its test as "
        ++ s!"the line `Regression: COMMAND` in {message} and run speckit-flow resume {run}."))
  return Json.mkObj [("repaired", ← witnessed command (· == 0)
    s!"The test of a repaired defect must succeed. Correct the command and run speckit-flow resume {run}, or stop the run and report the defect as present.")]

def choiceOf (state : Json) (step : String) : Json :=
  get (get (get (get state "step_results") step) "output") "choice"

/-- The whole work of a defect is done only when the test that showed the defect succeeds. -/
def corrected (run : String) (state : Json) : IO Json := do
  if choiceOf state "execute" != .str "executed"
      || !["red_verified", "red_committed"].contains (text (choiceOf state "reproduce")) then return .null
  let some command := regressionOf (← git ["log", "-1", "--format=%B", "--grep=^Regression: "]) | return .null
  witnessed command (· == 0) ("The test that showed the defect must succeed now. Correct the unit, stage the "
    ++ s!"correction and run speckit-flow resume {run}.")

/-- The task list that planned a bound unit: the committed one, or for a returned unit, which its own commit
brings, the addition whose hash the binding holds. -/
def plannedList (binding : Json) : IO String := do
  let path := bindingPlan binding
  let committed ← git ["show", "HEAD:" ++ path]
  if !Reap.has binding "returned" then return committed
  let list := strip (tick (← IO.FS.readFile path) (Reap.names (get binding "tasks")) " ")
  if (← returnedUnit committed list).lookup "returned" != (binding.getObjVal? "returned").toOption then
    throw (IO.userError s!"{path} has changed outside the bound unit. Restore its other lines to HEAD first.")
  return list

/-- The open tasks of a list that are neither done with the bound unit nor outside the work of the run. -/
def remaining (listed claimed owned : List String) : List String :=
  listed.filter fun task => (claimed.isEmpty || claimed.contains task) && !owned.contains task

theorem nothing_remains {listed claimed owned : List String} (ok : remaining listed claimed owned = [])
    {task : String} (open_ : task ∈ listed) (mine : claimed = [] ∨ task ∈ claimed) : task ∈ owned := by
  have none_ := List.filter_eq_nil_iff.mp ok task open_
  rcases mine with rfl | mine <;> simp_all

/-- The tasks that a run may bind: those that it states, or those of its commission. None means the whole list. -/
def assignment (run : String) (state : Json) : IO (List String) := do
  let claim ← runContext run state
  let stated := text (get (get state "inputs") "task_ids")
  let scope := if stated.isEmpty then (exactScope claim.identity).getD "" else stated
  if !scope.isEmpty then return listed scope
  let whole := (← findMatching false { claim with tasks := [] }).closed.getD .null
  return Reap.names (get (get (get whole "commission") "assignment") "tasks")

/-- Why a run with a task list has not finished its work. -/
def unfinished (run : String) (state : Json) : IO (Option String) := do
  if !hasTaskList state then return none
  let bound := (← boundRecord run).getD .null
  let claimed ← assignment run state
  let featureDir ← if Reap.has bound "feature" then pure (text (get bound "feature"))
    else parentOf <$> taskList run state none
  let path := featureDir ++ "/tasks.md"
  let planShow ← quietly ["show", "HEAD:" ++ featureDir ++ "/plan.json"]
  let slug := (← originSlug).getD ""
  let featureSlug := (featureDir.splitOn "/").getLastD featureDir
  let listed ← if planShow.exitCode == 0 && !slug.isEmpty then do
      match ← OpenMath.Plan.openTaskIds slug featureSlug planShow.stdout with
      | some ids => pure ids
      | none =>
        pure ((lines (← git ["show", "HEAD:" ++ path])).filterMap fun line =>
          (Tasks.taskLine line).bind fun found => if found.lead == 0 && found.mark == ' ' then some found.id else none)
    else
      pure ((lines (← git ["show", "HEAD:" ++ path])).filterMap fun line =>
        (Tasks.taskLine line).bind fun found => if found.lead == 0 && found.mark == ' ' then some found.id else none)
  let left := remaining listed claimed (Reap.names (get bound "tasks"))
  return if left.isEmpty then none else some (s!"Use task_done: the work of this run in {path} still has the open tasks "
    ++ s!"{", ".intercalate left}. The commit lands this unit, and the gate then returns for the next one.")

/-- The agent says that the bound unit is done: the acceptance that planning committed is carried out.
A task whose acceptance shows no command is named in the result, so that its reviewer knows. -/
def accepted (run : String) : IO Json := do
  let state ← stateOf run
  let corrected ← corrected run state
  let some binding ← boundRecord run
    | if hasTaskList state then
        return Json.mkObj [("accepted", .null), ("corrected", corrected), ("reason", .str "no unit is bound; the commit step reads the task list")]
      return Json.mkObj [("accepted", .null), ("corrected", corrected), ("reason", .str "the run has no task list; its reviewer judges the work")]
  if let some revision ← releasedRevision run (some binding) then
    return Json.mkObj [("accepted", .null), ("corrected", corrected), ("reason", .str s!"the plan of {revision} released the unit")]
  let list ← plannedList binding
  let mut seen : List (String × Json) := []
  for task in Reap.names (get binding "tasks") do
    let blocks ← demands (← IO.ofExcept (acceptanceOf list task))
    for block in blocks do
      for (demand, code, printed) in block.zip (← performed block) do
        IO.eprintln s!"$ {demand.command}\n{"\n".intercalate printed}\nexit status {code}"
        if !demand.met code printed then
          throw (IO.userError (s!"The acceptance of {task} is not met by `{demand.command}`. The plan shows "
            ++ (if demand.expected.isEmpty then "no output, so the command must succeed" else
              "these lines:\n" ++ "\n".intercalate demand.expected)
            ++ s!"\nThe output is above. Correct the unit, stage the correction and run speckit-flow resume {run}. "
            ++ "When the acceptance itself is wrong, its planner corrects it (runbook, Planning revision)."))
    seen := seen ++ [(task, toJson (blocks.flatten.map (·.command)))]
  return Json.mkObj [("accepted", Json.mkObj seen), ("corrected", corrected)]

/-- A Python fixture can pin a commit that it makes in a temporary repository. Recognize
only the literal chain from TemporaryDirectory to a child path, git -C and rev-parse.
An unknown target, a rebound argument list or a second HEAD still fails planning. -/
private def fixtureRevision (command : String) : Option Unit := do
  let [before, tail] := command.splitOn "HEAD" | none
  guard (tail.startsWith "\"],")
  let first :: body := lines before | none
  let tag ← hereEnd first
  guard (first.endsWith ("python3 - <<'" ++ tag ++ "'"))
  let pin :: earlier := body.reverse | none
  let [result, invocation] := (strip pin).splitOn " = subprocess.run([*" | none
  let [argv, ""] := invocation.splitOn ", \"rev-parse\", \"" | none
  guard (named result && named argv)
  let inside := earlier.takeWhile fun line => line.isEmpty || line.startsWith " "
  let some opening := earlier[inside.length]? | none
  let binder ← after "with tempfile.TemporaryDirectory() as " opening
  let [temp, ""] := binder.splitOn ":" | none
  guard (named temp)
  let used := inside.takeWhile fun line => !(strip line).startsWith (argv ++ " = ")
  guard (used.all fun line => !(line.contains argv) || (strip line).startsWith ("subprocess.run([*" ++ argv ++ ", "))
  let gitLine :: path :: prior := inside.drop used.length | none
  guard (prior.all fun line => !(line.contains temp) || line.contains ("Path(" ++ temp ++ ")"))
  let [dir, child] := (strip path).splitOn (" = Path(" ++ temp ++ ") / \"") | none
  let [name, ""] := child.splitOn "\"" | none
  guard (named dir && named name && name != "." && name != "..")
  let options ← after (argv ++ " = [\"git\", \"-C\", str(" ++ dir ++ ")") (strip gitLine)
  guard (options.endsWith "]")
  let "" :: settings := (options.dropEnd 1).toString.splitOn ", \"-c\", \"" | none
  guard (settings.all fun option =>
    (option.startsWith "user.name=" || option.startsWith "user.email=") &&
      option.endsWith "\"" && (option.dropEnd 1).toString.all (fun c => word c || c == '@' || c == '='))

/-- A command cannot read the pending unit at `HEAD`: it is examined before its commit. -/
def early (list : String) : IO (List String) := do
  let values ← if (strip list).startsWith "{" then do
      let doc ← IO.ofExcept (OpenMath.Plan.parseText list)
      pure (doc.tasks.map fun t => (Json.str t.acceptance).compress)
    else pure ((lines list).filterMap fun line => after "acceptance = " (strip line))
  let blocks ← values.mapM fun value => do demands (text (← IO.ofExcept (Json.parse value)))
  return blocks.flatten.flatten.filterMap fun demand =>
    if demand.command.contains "HEAD" && (fixtureRevision demand.command).isNone then some demand.command else none

/-- The task list that a run has planned, after the checks of `stage validate-tasks`. -/
def planned (run : String) : IO Json := do
  let path ← taskList run (← stateOf run) none
  let list ← if (← destination).isSome then git ["show", "HEAD:" ++ path] else IO.FS.readFile path
  let found ← early list
  if !found.isEmpty then
    throw (IO.userError (s!"{path}: these commands of an acceptance read HEAD, but the unit is examined before its "
      ++ "commit, when HEAD does not hold it. Read the index (git diff --cached, git show :PATH) or the files instead:\n"
      ++ "\n".intercalate found))
  return Json.mkObj [("planned", .str path)]

/-- Without a task list the independent reviewer judges whether the request is met, and the result says so. -/
def finished (run : String) : IO Json := do
  let state ← stateOf run
  if let some reason ← unfinished run state then throw (IO.userError reason)
  return Json.mkObj [("finished", if hasTaskList state then .bool true else .null)]

/-- The reviewed subtasks that a finished decomposition run published for the run that waits for it. -/
def split (run : String) (child : Json) : Option Json :=
  let published := get (get (get (get child "step_results") "git-commit-write-tasks") "output") "data"
  let found := if Reap.has published "skipped" then get published "split" else published
  if get child "workflow_id" == .str "decompose" && get child "status" == .str "completed"
      && get (get child "inputs") "parent_run" == .str run
      && choiceOf child "plan-decomposition" == .str "decomposed"
      && !(Reap.names (get found "replacements")).isEmpty
  then some published else none

/-- The run says that its task is split: the decomposition run that it took is finished, and HEAD holds the
subtasks that this decomposition published. -/
def decomposed (run : String) : IO Json := do
  let taken := text (get (get (← stateOf run) "inputs") "decompositions")
  let some child := filled ((taken.splitOn ",").getLastD "")
    | throw (IO.userError s!"Run {run} has taken no decomposition run, so nothing shows that its task is split.")
  let some published := split run (← stateOf child)
    | throw (IO.userError (s!"{child} is not a completed decomposition of {run} with published subtasks. "
        ++ s!"Complete it and run speckit-flow resume {run}."))
  if let some commit := filled (text (get published "commit")) then
    if !(← ancestor commit "HEAD") then
      throw (IO.userError (s!"The subtasks that {child} published in {commit} are not in HEAD. "
        ++ s!"Bring that commit into the branch and run speckit-flow resume {run}."))
  return Json.mkObj [("decomposed", .str child)]

/-- The gate is one that the program knows as a gate for documents, and their filed review still stands. -/
def reviewed (run gate : String) : IO Json := do
  let some kind := Contribution.documents.find? (·.gate == gate)
    | throw (IO.userError s!"{gate} is no gate for the review of documents.")
  Contribution.confirmed run kind

/-- The last step of a run: its record has to show each promise that the run started with. -/
def concluded (run : String) : IO Json := do
  let promises ← IO.ofExcept (Concluded.parsed (← IO.ofExcept (Json.parse (← setting "GUARANTEES"))))
  if promises.isEmpty then throw (IO.userError "The conclusion of a run needs the guarantees of its workflow.")
  IO.ofExcept (Concluded.judged promises (← stateOf run) (← jsonLines (runs / run / "log.jsonl")))
  return Json.mkObj [("concluded", toJson promises.length)]

def run (arguments : List String) : IO Json := do
  let name ← setting "SPECKIT_GIT_RUN"
  if !currentRun name then throw (IO.userError "An observer needs the current native run.")
  IO.Process.setCurrentDir (← git ["rev-parse", "--show-toplevel"])
  match arguments with
  | ["retained", "spec"] => retained name "spec.md"
  | ["retained", "plan"] => retained name "plan.md"
  | ["published"] => published
  | ["accepted"] => accepted name
  | ["planned"] => planned name
  | ["reproduced"] => reproduced name
  | ["defect"] =>
    if choiceOf (← stateOf name) "reproduce" == .str "already_fixed" then repaired name else reproduced name
  | ["finished"] => finished name
  | ["repaired"] => repaired name
  | ["decomposed"] => decomposed name
  | ["reviewed", gate] => reviewed name gate
  | ["framed"] => Product.observed name false
  | ["proposed"] => Product.observed name true
  | ["conclusion"] => concluded name
  | _ => throw (IO.userError "usage: flow observe retained spec|plan | flow observe published | flow observe accepted | flow observe planned | flow observe reproduced | flow observe finished | flow observe repaired | flow observe defect | flow observe decomposed | flow observe reviewed GATE | flow observe conclusion")

def main (arguments : List String) : IO UInt32 := do
  match ← (run arguments).toBaseIO with
  | .ok found =>
    IO.println (dumps found)
    return 0
  | .error problem =>
    IO.eprintln (toString problem)
    return 1

def reported (work : IO UInt32) : IO UInt32 := do
  match ← work.toBaseIO with
  | .ok code => return code
  | .error problem =>
    IO.eprintln (toString problem)
    return 1

/-- The commit step of the execute gate: no unit is committed whose acceptance is not met. -/
def commit : IO UInt32 := reported do
  IO.eprintln (dumps (← run ["accepted"]))
  Stage.main ["commit"]

/-- The planning step: a task list whose acceptances cannot be carried out before the commit is refused. -/
def validate : IO UInt32 := reported do
  let code ← Stage.main ["validate-tasks"]
  if code == 0 then IO.eprintln (dumps (← run ["planned"]))
  return code

end OpenMath.Observe
