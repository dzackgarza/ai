import Lean.Data.Json

namespace OpenMath.Extension
open Lean (Json toJson)

abbrev Fields := List (String × String)

inductive Input where
  | required (key : String)
  | optional (key initial : String) (choices : List String := [])

def Input.key : Input → String
  | .required k | .optional k .. => k

def Input.document (i : Input) : Json :=
  Json.mkObj <| ("type", toJson "string") :: match i with
    | .required _ => [("required", toJson true)]
    | .optional _ v vs =>
      ("default", toJson v) :: (if vs.isEmpty then [] else [("enum", toJson vs)])

structure Shell where
  run : String
  strict : Bool := true
  json : Bool := true
  timeout : Option Nat := some 300
  env : Fields := []

structure Command where
  command : String
  integration : String
  capture : Bool
  timeout : Nat
  continueOnError : Bool
  input : Fields

inductive Items where
  | literal (values : List String)
  | expression (text : String)

def Items.document : Items → Json
  | .literal vs => toJson vs
  | .expression s => toJson s

inductive Node where
  | shell (id : String) (spec : Shell)
  | command (id : String) (spec : Command)
  | call (id target : String) (input : Fields)
  | fanOut (id : String) (items : Items) (concurrency : Nat) (child : Node)
  | fanIn (id : String) (waits : List String)
  | branch (id condition : String) (yes no : List Node)
  | loop (id condition : String) (iterations : Nat) (body : List Node)
  | whileLoop (id condition : String) (iterations : Nat) (body : List Node)
  | switch (id expression : String) (cases : List (String × List Node)) (fallback : List Node)

structure Program where
  id : String
  name : String
  version : String
  description : String
  inputs : List Input
  steps : List Node
  outputs : Fields

def Node.id : Node → String
  | .shell k _ | .command k _ | .call k .. | .fanOut k .. | .fanIn k _
  | .branch k .. | .loop k .. | .whileLoop k .. | .switch k .. => k

mutual
  def Node.nodes (n : Node) : List Node :=
    n :: match n with
      | .branch _ _ a b => forest a ++ forest b
      | .loop _ _ _ a | .whileLoop _ _ _ a => forest a
      | .fanOut _ _ _ s => s.nodes
      | .switch _ _ cs d => arms cs ++ forest d
      | _ => []

  def Node.forest : List Node → List Node
    | [] => []
    | h :: t => h.nodes ++ forest t

  def Node.arms : List (String × List Node) → List Node
    | [] => []
    | (_, a) :: b => forest a ++ arms b
end

def Program.nodes (p : Program) := Node.forest p.steps

private def row (id kind : String) (fields : List (String × Json)) : Json :=
  Json.mkObj (("id", toJson id) :: ("type", toJson kind) :: fields)

private def params (fields : Fields) : Json :=
  Json.mkObj <| fields.map fun (k, v) => (k, toJson v)

mutual
  def Node.document : Node → Json
    | .shell k s => row k "shell" <|
        [("run", toJson s.run), ("strict", toJson s.strict)] ++
        (if s.json then [("output_format", toJson "json")] else []) ++
        (s.timeout.toList.map fun n => ("timeout", toJson n)) ++
        (if s.env.isEmpty then [] else [("env", params s.env)])
    | .command k c => row k "command" [
        ("command", toJson c.command), ("integration", toJson c.integration),
        ("capture", toJson c.capture), ("timeout", toJson c.timeout),
        ("continue_on_error", toJson c.continueOnError), ("input", params c.input)]
    | .call k t args => row k "workflow" [("workflow", toJson t), ("input", params args)]
    | .fanOut k items n s => row k "fan-out" [
        ("items", items.document), ("max_concurrency", toJson n), ("step", s.document)]
    | .fanIn k waits => row k "fan-in" [("wait_for", toJson waits), ("output", Json.mkObj [])]
    | .branch k g a b => row k "if" <| [("condition", toJson g), ("then", toJson (documents a))] ++
        (if b.isEmpty then [] else [("else", toJson (documents b))])
    | .loop k g n a => row k "do-while" [
        ("condition", toJson g), ("max_iterations", toJson n), ("steps", toJson (documents a))]
    | .whileLoop k g n a => row k "while" [
        ("condition", toJson g), ("max_iterations", toJson n), ("steps", toJson (documents a))]
    | .switch k g cs d => row k "switch" [
        ("expression", toJson g), ("cases", Json.mkObj (branches cs)), ("default", toJson (documents d))]

  def Node.documents : List Node → List Json
    | [] => []
    | h :: t => h.document :: documents t

  def Node.branches : List (String × List Node) → List (String × Json)
    | [] => []
    | (k, cs) :: t => (k, toJson (documents cs)) :: branches t
end

def Program.document (p : Program) : Json :=
  Json.mkObj [
    ("schema_version", toJson "1.0"),
    ("workflow", Json.mkObj [("id", toJson p.id), ("version", toJson p.version),
      ("name", toJson p.name), ("description", toJson p.description)]),
    ("requires", Json.mkObj [("speckit_version", toJson ">=1.4.4,<2.0.0")]),
    ("inputs", Json.mkObj (p.inputs.map fun i => (i.key, i.document))),
    ("steps", toJson (Node.documents p.steps)),
    ("outputs", Json.mkObj (p.outputs.map fun (k,v) => (k, Json.mkObj [("value", toJson v)])))]

namespace Runtime

def research (operation : String) : String :=
  "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" research " ++ operation

def helper (operation : String) : String := research (operation ++ " .specify/extensions/mathematical-research")

def packet : String := helper "packet"

def check : String := helper "check"

def decision : String := helper "decision"

def planningContext : String := research "context planning"

def attemptContext : String := research "context attempt"

def directionContext : String := research "context direction"

def auditContext : String := research "context audit"

def allowedContext : String := research "context allowed"

def inspect : String := helper "inspect"

def continuationContext : String := research "context continuation"

def finish : String := helper "finish"

def inputs : List Input := [
  .required "campaign_dir",
  .optional "scope_id" "campaign",
  .optional "input_json" "{}",
  .optional "integration" "auto"
]

end Runtime

end OpenMath.Extension
