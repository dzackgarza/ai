import WorkflowTool.Names
import WorkflowTool.Binding
/-
The Spec Kit output. Each event of the workflow is exactly one step of the file, with the id `Binding.id`. Every
other step is a helper, and its id contains `__`. A condition is built from typed references only.
-/
namespace WorkflowTool.SpecKit

inductive Y
  | str (s : String) | num (n : Nat) | yes | list (l : List Y) | map (l : List (String × Y))
/-- A double-quoted scalar, which reads back as the same text whatever it contains. -/
def quoted (s : String) : String :=
  "\"" ++ String.join (s.toList.map fun c => match c with
    | '"' => "\\\"" | '\\' => "\\\\" | '\n' => "\\n" | '\t' => "\\t" | '\r' => "\\r"
    | c => if c.toNat < 32 || (127 ≤ c.toNat && c.toNat < 160) then s!"\\u00{String.ofList [Nat.digitChar (c.toNat / 16), Nat.digitChar (c.toNat % 16)]}"
           else c.toString) ++ "\""
partial def Y.lines : Y → List String
  | .str s => [quoted s]
  | .num n => [toString n]
  | .yes => ["true"]
  | .list l => if l.isEmpty then ["[]"] else
      if l.all (fun | .str _ => true | _ => false) then [s!"[{", ".intercalate (l.flatMap Y.lines)}]"] else
        l.flatMap fun y => match y.lines with
          | [] => [] | x :: xs => ("- " ++ x) :: xs.map ("  " ++ ·)
  | .map l => if l.isEmpty then ["{}"] else l.flatMap fun (k, y) => match y with
      | .map (_ :: _) => (k ++ ":") :: y.lines.map ("  " ++ ·)
      | .list l => match y.lines with
          | [x] => if l.all (fun | .str _ => true | _ => false) then [s!"{k}: {x}"] else [k ++ ":", "  " ++ x]
          | xs => (k ++ ":") :: xs.map ("  " ++ ·)
      | _ => [s!"{k}: {" ".intercalate y.lines}"]

/-- Text of the author in a field that Spec Kit reads as a template: braces are passed on and not evaluated. -/
def plain (s : String) : String := "{{ '{{' }}".intercalate (s.splitOn "{{")

variable (b : Binding)

def choice (s : b.workflow.decls.StepRef) : String := match b.performer s with
  | .person => "choice"
  | _ => "data.answer"
/-- A program whose step has one result says nothing by it. Its command is run as it is written. -/
def direct (s : b.workflow.decls.StepRef) : Bool := match b.performer s with
  | .program .. => (b.workflow.resultWords s).length == 1
  | _ => false
/-- Steps that always end with their one result. -/
def silent (s : b.workflow.decls.StepRef) : Bool :=
  [.finish, .giveUp, .limit].contains (b.workflow.decls.act s).kind || (b.input s).isSome || direct b s
def cond : Cond b.workflow.decls → String
  | .last a => if silent b a.1 then s!"steps.{b.id a.1}.output.exit_code == 0"
      else s!"steps.{b.id a.1}.output.{choice b a.1} == '{b.workflow.resultWord a}'"
  | .no c => s!"not ({cond c})"
  | .both c d => s!"({cond c}) and ({cond d})"
  | .either c d => s!"({cond c}) or ({cond d})"
def expr (s : String) : Y := .str ("{{ " ++ s ++ " }}")

/-- The finish steps in a part of the workflow. What follows them runs only if none of them ran. -/
def finishes : Prog b.workflow.decls → List b.workflow.decls.StepRef
  | .skip => []
  | .act s => if (b.workflow.decls.act s).kind == .finish then [s] else []
  | .seq p q | .ite _ p q => finishes p ++ finishes q
  | .loop _ p _ _ => finishes p
def going (fs : List b.workflow.decls.StepRef) : String :=
  " and ".intercalate (fs.map fun s => s!"not (steps.{b.id s}.output.exit_code == 0)")

/-- The value of an input of the run, where Spec Kit reads a template. -/
def value (name : String) : String := "{{ inputs." ++ name ++ " }}"
def docText (d : b.workflow.decls.Doc) : String := b.workflow.decls.docs.get d ++ match b.file d with | some f => s!" ({f})" | none => ""
/-- What the performer has to do, in words. -/
def task (s : b.workflow.decls.StepRef) : String :=
  let who := match (b.workflow.decls.act s).role with | some r => b.workflow.decls.roles.get r ++ ": " | none => ""
  let what := match b.workflow.decls.act s with
    | .given _ d => s!"supply {docText b d}, which exists before the work starts."
    | .write _ d .. => s!"write {docText b d}."
    | .judge _ d g .. => s!"judge {docText b d}" ++ (match g with | some g => s!" against {docText b g}" | none => "") ++ "."
    | .deliver _ d .. => s!"deliver {docText b d}."
    | .another l => s!"is there one more {l}?"
    | _ => "answer."
  let fails := match b.workflow.decls.act s with
    | .write _ _ _ no | .deliver _ _ _ no => no
    | _ => []
  let text := (b.workflow.decls.steps.get s).text
  s!"{(b.workflow.decls.steps.get s).name}. {who}{what}" ++ (if text.isEmpty then "" else "\n" ++ text) ++
    if fails.isEmpty then "" else s!"\nIf this is not finished and you cannot finish it now, for whatever reason, answer {" or ".intercalate fails}. That is a correct answer and needs no evidence."
/-- The task as a template: the inputs of the run stand in front, so that whoever is asked knows which run it is. -/
def message (s : b.workflow.decls.StepRef) (more : String := "") : String :=
  String.join (b.inputs.map fun (d, _) => let n := b.workflow.decls.docs.get d; s!"{n}: {value n}\n") ++ plain (task b s ++ more)

/-- A step may take a day. Spec Kit's own limit of five minutes would end the run. -/
def timeout : Nat := 86400
/-- Takes the last line that is not empty as the answer. An answer that is not declared fails the run. -/
def check : String :=
"set -f
answer=$(printf '%s\\n' \"$OUTPUT\" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | sed '/^$/d' | tail -n 1)
case \"$RESULTS\" in *\" \"*) ;; *) answer=$RESULTS ;; esac
for result in $RESULTS; do
  if [ \"$answer\" = \"$result\" ]; then printf '{\"answer\": \"%s\"}\\n' \"$result\"; exit 0; fi
done
printf 'the answer \"%s\" is none of the declared results: %s\\n' \"$answer\" \"$RESULTS\" >&2
exit 1"
/-- For the answer of a program with more than one result. -/
def runProgram : String := "OUTPUT=$(sh -c \"$PROGRAM\") || exit $?\nprintf '%s\\n' \"$OUTPUT\" >&2\n" ++ check
def strict (id run : String) (env : List (String × Y)) (more : List (String × Y)) (seconds : Option Nat := none) : Y :=
  .map ([("id", .str id), ("type", .str "shell"), ("strict", .yes), ("env", .map env), ("run", .str run)] ++
    (seconds.toList.map fun n => ("timeout", .num n)) ++ more)
def digest (s : b.workflow.decls.StepRef) (d : Option b.workflow.decls.Doc) (what : String) : List Y := match d.bind b.file with
  | none => []
  | some f => [strict s!"{b.id s}__{what}" "sha256sum -- \"$FILE\" 2>/dev/null || printf 'no file  %s\\n' \"$FILE\""
      [("FILE", .str (plain f))] []]

def event (s : b.workflow.decls.StepRef) : List Y :=
  let id := b.id s
  let results := b.workflow.resultWords s
  let text := (b.workflow.decls.steps.get s).text
  if let some name := b.input s then [strict id "printf '%s\n' \"$INPUT\"" [("INPUT", .str (value name))] []] else
  match (b.workflow.decls.act s).kind with
  | .finish => [.map [("id", .str id), ("type", .str "shell"), ("run", .str "echo finished")]]
  | .limit => [.map [("id", .str id), ("type", .str "shell"), ("run", .str "echo limit reached")]]
  | .giveUp => if text.isEmpty then [.map [("id", .str id), ("type", .str "shell"), ("run", .str "echo gave up; exit 1")]]
      else [strict id "printf '%s\n' \"$MESSAGE\" >&2; exit 1" [("MESSAGE", .str (plain text))] []]
  | kind =>
    let main := match b.performer s with
      | .person => [.map [("id", .str id), ("type", .str "gate"), ("message", .str (message b s)),
          ("options", .list ((results ++ if b.openOnReject then ["reject"] else []).map .str)),
          ("on_reject", .str (if b.openOnReject then "retry" else "skip")), ("verdict_input", .str (b.answerInput s))]]
      | .program p json seconds =>
          -- one program can perform several steps and serve several runs, so it is told which ones these are
          let env := [("WORKFLOW_STEP", .str (plain (b.workflow.decls.steps.get s).name)), ("WORKFLOW_RUN", expr "context.run_id")] ++
            (((b.workflow.decls.act s).doc.bind b.file).map fun f => ("WORKFLOW_DOCUMENT", Y.str (plain f))).toList
          if direct b s && (p.splitOn "{{").length == 1 then
            [strict id p env (if json then [("output_format", .str "json")] else []) (seconds.getD timeout)]
          else
            let env := [("PROGRAM", .str (plain p)), ("RESULTS", .str (" ".intercalate results))] ++ env
            if direct b s then [strict id "sh -c \"$PROGRAM\"" env (if json then [("output_format", .str "json")] else []) (seconds.getD timeout)]
            else [strict id runProgram env [("output_format", .str "json")] (seconds.getD timeout)]
      | .agent i m =>
          let ask := message b s <| if results.length > 1 then
            s!"\nEnd your answer with a line that holds only one of these words: {", ".intercalate results}" else ""
          [.map ([("id", .str s!"{id}__ask"), ("type", .str "prompt"), ("prompt", .str ask),
              ("integration", .str (plain i))] ++ (m.map fun m => ("model", Y.str (plain m))).toList ++
              [("capture", .yes), ("timeout", .num timeout)]),
           strict id check [("OUTPUT", expr s!"steps.{id}__ask.output.stdout"), ("RESULTS", .str (" ".intercalate results))]
             [("output_format", .str "json")]]
    let doc := (b.workflow.decls.act s).doc
    if kind == .write then main ++ digest b s doc "digest_after"
    else digest b s doc "digest" ++ digest b s (b.workflow.decls.act s).standard "digest_standard" ++ main

def iff (id : String) (c : String) (yes no : List Y) : List Y :=
  if yes.isEmpty && no.isEmpty then [] else
    [.map ([("id", .str id), ("type", .str "if"), ("condition", expr c), ("then", .list yes)] ++
      if no.isEmpty then [] else [("else", .list no)])]

/-- The steps of `p`. The number counts the helpers, so that each has an id of its own. -/
def steps : Prog b.workflow.decls → StateM Nat (List Y)
  | .skip => return []
  | .act s => return event b s
  | .seq p q => do
      let p' ← steps p; let q' ← steps q
      match finishes b p with
      | [] => return p' ++ q'
      | fs => return p' ++ iff (← fresh "going") (going b fs) q' []
  | .ite c p q => do
      let p' ← steps p; let q' ← steps q
      return iff (← fresh "if") (cond b c) p' q'
  | .loop more body until_ limit => do
      let body' ← steps body
      let go := match finishes b body with
        | [] => s!"not ({cond b until_})"
        | fs => s!"{going b fs} and not ({cond b until_})"
      return .map [("id", .str s!"{b.id limit}__loop"), ("type", .str "do-while"), ("max_iterations", .num (more + 1)),
          ("condition", expr go), ("steps", .list body')] :: iff (← fresh "limit") go (event b limit) []
where fresh (what : String) : StateM Nat String := do modify (· + 1); return s!"h{← get}__{what}"

def workflowId (b : Binding) : String :=
  let s := "-".intercalate ((b.workflow.name.toLower.map fun c => if c.isAlphanum then c else ' ').splitOn " " |>.filter (· ≠ ""))
  s
/-- Every step that a person performs, with an input by which the answer can be given to a run that is paused. -/
def gates : List b.workflow.decls.StepRef := b.workflow.steps.filter fun s => match b.workflow.decls.act s with
  | .finish | .giveUp | .limit => false
  | _ => b.performer s == .person && (b.input s).isNone
/-- The names of the inputs. Two that are the same would be one in the file. -/
def inputNames : List String :=
  b.inputs.map (fun (d, _) => b.workflow.decls.docs.get d) ++ b.more ++ (gates b).map b.answerInput
def file (b : Binding) : String :=
  let given := b.inputs.map fun (d, ask) =>
    (b.workflow.decls.docs.get d, Y.map [("type", .str "string"), ("required", .yes), ("prompt", .str ask)])
  let inputs := given ++ (b.more ++ (gates b).map b.answerInput).map fun n =>
    (n, Y.map [("type", .str "string"), ("default", .str "")])
  let top : List (String × Y) := [("schema_version", .str "1.0"),
    ("workflow", .map [("id", .str (workflowId b)), ("name", .str b.title), ("version", .str b.version),
      ("author", .str "workflow tool"), ("description", .str b.about)]),
    -- the version in which the checks of this package run the exported files
    ("requires", .map [("speckit_version", .str ">=1.4.4")])]
    ++ (if inputs.isEmpty then [] else [("inputs", .map inputs)]) ++ [("steps", .list ((steps b b.workflow.prog).run' 0))]
  "\n".intercalate (Y.map top).lines ++ "\n"

def performerText : Performer → String
  | .person => "a person, who answers a gate"
  | .program p .. => s!"the program `{p}`"
  | .agent i m => s!"an agent through the integration `{i}`" ++ (match m with | some m => s!", model `{m}`" | none => "")

/-- What the file does not carry over from the workflow. -/
def report (never : List String) : String :=
  let lines (l : List String) := "\n".intercalate (l.map ("- " ++ ·))
  let apart := b.workflow.apart.map fun (r, s) => s!"`{b.workflow.decls.roles.get r}` and `{b.workflow.decls.roles.get s}` have to be different parties. Spec Kit does not check it."
  let noFile := b.workflow.docs.filter fun d => (b.file d).isNone && !b.inputs.any (·.1 == d)
  let limits := b.workflow.steps.filter fun s => (b.workflow.decls.act s).kind == .limit
  let part (title : String) (l : List String) := if l.isEmpty then "" else s!"\n## {title}\n\n{lines l}\n"
  s!"# Export of `{b.workflow.name}` to Spec Kit\n"
  ++ part "Who performs each role" (b.workflow.roleRefs.map fun r =>
      s!"`{b.workflow.decls.roles.get r}`: {performerText (((b.roles.find? (·.1 == r)).map (·.2)).getD .person)}")
  ++ part "Steps with a performer of their own" (b.steps.map fun (s, p) => s!"`{(b.workflow.decls.steps.get s).name}`: {performerText p}")
  ++ part "Answers on the command line" ((gates b).map fun s =>
      s!"`--input {b.answerInput s}=…` with {" or ".intercalate ((b.workflow.resultWords s).map (s!"`{·}`"))}")
  ++ part "What Spec Kit does not enforce" (apart ++
    ["Who answers a gate. Spec Kit records the answer and not the person.",
     "That one party stands behind a role for the whole run."] ++
    noFile.map (fun d => s!"The version of `{b.workflow.decls.docs.get d}`. The binding names no file for it, so no digest is recorded."))
  ++ part "What looks different in Spec Kit" (
    (if b.workflow.steps.any (fun s => (b.workflow.decls.act s).kind == .giveUp) then ["A run that gives up ends as `failed`, as a crash does. The step in its log at which the workflow gives up tells them apart."] else []) ++
    limits.map (fun s => s!"The loop at line {(b.workflow.decls.steps.get s).line} ends at its maximum without an error in Spec Kit. The step `{b.id s}` records it.") ++
    ["A program or an agent whose answer is not a declared result ends the run as `failed`.",
     s!"A program or an agent that needs more than {timeout / 3600} hours for one step, or than the binding gives it, ends the run as `failed`."] ++
    (if b.openOnReject then ["A person can also answer `reject`. The question then stays open, and the workflow does not see it."] else []))
  ++ part "Never happens in any run" never
end WorkflowTool.SpecKit
