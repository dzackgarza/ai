import WorkflowTool.Names
import WorkflowTool.Binding
/-
The Spec Kit output. Each event of the workflow is exactly one step of the file, with the id `Workflow.stepId`. Every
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
def cond : Cond b.workflow.decls → String
  | .last a => s!"steps.{b.workflow.stepId a.1}.output.{choice b a.1} == '{b.workflow.resultWord a}'"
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
  " and ".intercalate (fs.map fun s => s!"not (steps.{b.workflow.stepId s}.output.exit_code == 0)")

def docText (d : b.workflow.decls.Doc) : String := b.workflow.decls.docs.get d ++ match b.file d with | some f => s!" ({f})" | none => ""
/-- What the performer has to do, in words. -/
def task (s : b.workflow.decls.StepRef) : String :=
  let who := match (b.workflow.decls.act s).role with | some r => b.workflow.decls.roles.get r ++ ": " | none => ""
  let what := match b.workflow.decls.act s with
    | .given _ d => s!"supply {docText b d}, which exists before the work starts."
    | .write _ d => s!"write {docText b d}."
    | .judge _ d g .. => s!"judge {docText b d}" ++ (match g with | some g => s!" against {docText b g}" | none => "") ++ "."
    | .deliver _ d => s!"deliver {docText b d}."
    | .another l => s!"is there one more {l}?"
    | _ => "answer."
  let text := (b.workflow.decls.steps.get s).text
  s!"{(b.workflow.decls.steps.get s).name}. {who}{what}" ++ if text.isEmpty then "" else "\n" ++ text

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
def runProgram : String := "OUTPUT=$(sh -c \"$PROGRAM\") || exit $?\nprintf '%s\\n' \"$OUTPUT\" >&2\n" ++ check
def strict (id run : String) (env : List (String × Y)) (more : List (String × Y)) : Y :=
  .map ([("id", .str id), ("type", .str "shell"), ("strict", .yes), ("timeout", .num timeout), ("env", .map env),
    ("run", .str run)] ++ more)
def digest (s : b.workflow.decls.StepRef) (d : Option b.workflow.decls.Doc) (what : String) : List Y := match d.bind b.file with
  | none => []
  | some f => [strict s!"{b.workflow.stepId s}__{what}" "sha256sum -- \"$FILE\" 2>/dev/null || printf 'no file  %s\\n' \"$FILE\""
      [("FILE", .str (plain f))] []]

def event (s : b.workflow.decls.StepRef) : List Y :=
  let id := b.workflow.stepId s
  let results := b.workflow.resultWords s
  match (b.workflow.decls.act s).kind with
  | .finish => [.map [("id", .str id), ("type", .str "shell"), ("run", .str "echo finished")]]
  | .limit => [.map [("id", .str id), ("type", .str "shell"), ("run", .str "echo limit reached")]]
  | .giveUp => [.map [("id", .str id), ("type", .str "shell"), ("run", .str "echo gave up; exit 1")]]
  | kind =>
    let main := match b.performer s with
      | .person => [.map [("id", .str id), ("type", .str "gate"), ("message", .str (plain (task b s))),
          ("options", .list (results.map .str)), ("on_reject", .str "skip"), ("verdict_input", .str id)]]
      | .program p => [strict id runProgram ([("PROGRAM", .str (plain p)), ("RESULTS", .str (" ".intercalate results)),
          -- one program can perform several steps, so it is told which one this is
          ("WORKFLOW_STEP", .str (plain (b.workflow.decls.steps.get s).name))] ++
          (((b.workflow.decls.act s).doc.bind b.file).map fun f => ("WORKFLOW_DOCUMENT", Y.str (plain f))).toList)
          [("output_format", .str "json")]]
      | .agent i m =>
          let ask := task b s ++ if results.length > 1 then
            s!"\nEnd your answer with a line that holds only one of these words: {", ".intercalate results}" else ""
          [.map ([("id", .str s!"{id}__ask"), ("type", .str "prompt"), ("prompt", .str (plain ask)),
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
      return .map [("id", .str s!"{b.workflow.stepId limit}__loop"), ("type", .str "do-while"), ("max_iterations", .num (more + 1)),
          ("condition", expr go), ("steps", .list body')] :: iff (← fresh "limit") go (event b limit) []
where fresh (what : String) : StateM Nat String := do modify (· + 1); return s!"h{← get}__{what}"

def workflowId (b : Binding) : String :=
  let s := "-".intercalate ((b.workflow.name.toLower.map fun c => if c.isAlphanum then c else ' ').splitOn " " |>.filter (· ≠ ""))
  s
/-- Every step that a person performs, with an input by which the answer can be given to a run that is paused. -/
def gates : List b.workflow.decls.StepRef := b.workflow.steps.filter fun s => match b.workflow.decls.act s with
  | .finish | .giveUp | .limit => false
  | _ => b.performer s == .person
def file (b : Binding) : String :=
  let inputs := gates b |>.map fun s => (b.workflow.stepId s, Y.map [("type", .str "string"), ("default", .str "")])
  let top : List (String × Y) := [("schema_version", .str "1.0"),
    ("workflow", .map [("id", .str (workflowId b)), ("name", .str b.workflow.name), ("version", .str "1.0.0"),
      ("author", .str "workflow tool"), ("description", .str s!"Exported from the workflow {b.workflow.name}. Change the source, not this file.")])]
    ++ (if inputs.isEmpty then [] else [("inputs", .map inputs)]) ++ [("steps", .list ((steps b b.workflow.prog).run' 0))]
  "\n".intercalate (Y.map top).lines ++ "\n"

def performerText : Performer → String
  | .person => "a person, who answers a gate"
  | .program p => s!"the program `{p}`"
  | .agent i m => s!"an agent through the integration `{i}`" ++ (match m with | some m => s!", model `{m}`" | none => "")

/-- What the file does not carry over from the workflow. -/
def report (never : List String) : String :=
  let lines (l : List String) := "\n".intercalate (l.map ("- " ++ ·))
  let apart := b.workflow.apart.map fun (r, s) => s!"`{b.workflow.decls.roles.get r}` and `{b.workflow.decls.roles.get s}` have to be different parties. Spec Kit does not check it."
  let noFile := b.workflow.docs.filter fun d => (b.file d).isNone
  let limits := b.workflow.steps.filter fun s => (b.workflow.decls.act s).kind == .limit
  let part (title : String) (l : List String) := if l.isEmpty then "" else s!"\n## {title}\n\n{lines l}\n"
  s!"# Export of `{b.workflow.name}` to Spec Kit\n"
  ++ part "Who performs each role" (b.workflow.roleRefs.map fun r =>
      s!"`{b.workflow.decls.roles.get r}`: {performerText (((b.roles.find? (·.1 == r)).map (·.2)).getD .person)}")
  ++ part "Answers on the command line" ((gates b).map fun s =>
      s!"`--input {b.workflow.stepId s}=…` with {" or ".intercalate ((b.workflow.resultWords s).map (s!"`{·}`"))}")
  ++ part "What Spec Kit does not enforce" (apart ++
    ["Who answers a gate. Spec Kit records the answer and not the person.",
     "That one party stands behind a role for the whole run."] ++
    noFile.map (fun d => s!"The version of `{b.workflow.decls.docs.get d}`. The binding names no file for it, so no digest is recorded."))
  ++ part "What looks different in Spec Kit" (
    (if b.workflow.steps.any (fun s => (b.workflow.decls.act s).kind == .giveUp) then ["A run that gives up ends as `failed`, as a crash does. The step `give_up` in its log tells them apart."] else []) ++
    limits.map (fun s => s!"The loop at line {(b.workflow.decls.steps.get s).line} ends at its maximum without an error in Spec Kit. The step `{b.workflow.stepId s}` records it.") ++
    ["A program or an agent whose answer is not a declared result ends the run as `failed`.",
     s!"A program or an agent that needs more than {timeout / 3600} hours for one step ends the run as `failed`."])
  ++ part "Never happens in any run" never
end WorkflowTool.SpecKit
