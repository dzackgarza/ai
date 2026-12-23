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

def packet : String :=
  "uv run --project .specify/extensions/mathematical-research python .specify/extensions/mathematical-research/scripts/research.py packet"

def check : String :=
  "uv run --project .specify/extensions/mathematical-research python .specify/extensions/mathematical-research/scripts/research.py check"

def decision : String :=
  "uv run --project .specify/extensions/mathematical-research python .specify/extensions/mathematical-research/scripts/research.py decision"

def planningContext : String :=
  "uv run --project .specify/extensions/mathematical-research python -c 'import json,os\n" ++
  "x=json.loads(os.environ[\"MR_BASE_JSON\"])\n" ++
  "rows=json.loads(os.environ[\"MR_ROWS_JSON\"])\n" ++
  "anchor=json.loads(os.environ[\"MR_ANCHOR_JSON\"])\n" ++
  "if anchor is not None:\n" ++
  "    rows=[anchor,*rows]\n" ++
  "    if anchor.get(\"subject\"): x[\"subject\"]=anchor[\"subject\"]\n" ++
  "    binding=anchor.get(\"result\",{}).get(\"formal_binding\")\n" ++
  "    if binding: x[\"formal_binding\"]=binding\n" ++
  "def field(r,k): return r.get(k,r.get(k.replace(\"_\",\"-\")))\n" ++
  "materials=list(x.get(\"materials\",[])); receipts=list(x.get(\"receipts\",[]))\n" ++
  "for r in rows:\n" ++
  "    if r is None: continue\n" ++
  "    material=field(r,\"report_material\")\n" ++
  "    if material: materials.append(material)\n" ++
  "    materials.extend(r.get(\"materials\",[]))\n" ++
  "    subject=r.get(\"subject\",{})\n" ++
  "    for key,kind in [(\"statement\",\"statement\"),(\"proof\",\"candidate_proof\"),(\"formal_target\",\"formal_target\"),(\"formal_proof\",\"formal_proof\"),(\"manuscript\",\"manuscript\"),(\"statement_surface\",\"statement_surface\")]:\n" ++
  "        if subject.get(key): materials.append({\"path\":subject[key],\"kind\":kind})\n" ++
  "    receipt=field(r,\"receipt_path\")\n" ++
  "    if receipt: receipts.append(receipt)\n" ++
  "x[\"materials\"]=list({(m[\"path\"],m[\"kind\"]):m for m in materials}.values())\n" ++
  "x[\"receipts\"]=list(dict.fromkeys(receipts))\n" ++
  "x[\"task\"]=os.environ[\"MR_TASK\"]\n" ++
  "print(json.dumps(x,ensure_ascii=False))'"

def attemptContext : String :=
  "uv run --project .specify/extensions/mathematical-research python -c 'import json,os\n" ++
  "x=json.loads(os.environ[\"MR_BASE_JSON\"])\n" ++
  "rows=json.loads(os.environ[\"MR_ROWS_JSON\"])\n" ++
  "anchor=json.loads(os.environ[\"MR_ANCHOR_JSON\"])\n" ++
  "if anchor is not None:\n" ++
  "    rows=[anchor,*rows]\n" ++
  "    if anchor.get(\"subject\"): x[\"subject\"]=anchor[\"subject\"]\n" ++
  "    binding=anchor.get(\"result\",{}).get(\"formal_binding\")\n" ++
  "    if binding: x[\"formal_binding\"]=binding\n" ++
  "def field(r,k): return r.get(k,r.get(k.replace(\"_\",\"-\")))\n" ++
  "materials=list(x.get(\"materials\",[])); receipts=list(x.get(\"receipts\",[]))\n" ++
  "for r in rows:\n" ++
  "    if r is None: continue\n" ++
  "    material=field(r,\"report_material\")\n" ++
  "    if material: materials.append(material)\n" ++
  "    materials.extend(r.get(\"materials\",[]))\n" ++
  "    subject=r.get(\"subject\",{})\n" ++
  "    for key,kind in [(\"statement\",\"statement\"),(\"proof\",\"candidate_proof\"),(\"formal_target\",\"formal_target\"),(\"formal_proof\",\"formal_proof\"),(\"manuscript\",\"manuscript\")]:\n" ++
  "        if subject.get(key): materials.append({\"path\":subject[key],\"kind\":kind})\n" ++
  "    receipt=field(r,\"receipt_path\")\n" ++
  "    if receipt: receipts.append(receipt)\n" ++
  "x[\"materials\"]=list({(m[\"path\"],m[\"kind\"]):m for m in materials}.values())\n" ++
  "x[\"receipts\"]=list(dict.fromkeys(receipts))\n" ++
  "x[\"task\"]=os.environ[\"MR_TASK\"]\n" ++
  "print(json.dumps(x,ensure_ascii=False))'"

def directionContext : String :=
  "uv run --project .specify/extensions/mathematical-research python -c 'import json,os\n" ++
  "x=json.loads(os.environ[\"MR_BASE_JSON\"])\n" ++
  "rows=json.loads(os.environ[\"MR_ROWS_JSON\"])\n" ++
  "anchor=json.loads(os.environ[\"MR_ANCHOR_JSON\"])\n" ++
  "if anchor is not None:\n" ++
  "    rows=[anchor,*rows]\n" ++
  "    if anchor.get(\"subject\"): x[\"subject\"]=anchor[\"subject\"]\n" ++
  "    binding=anchor.get(\"result\",{}).get(\"formal_binding\")\n" ++
  "    if binding: x[\"formal_binding\"]=binding\n" ++
  "def field(r,k): return r.get(k,r.get(k.replace(\"_\",\"-\")))\n" ++
  "materials=list(x.get(\"materials\",[])); receipts=list(x.get(\"receipts\",[]))\n" ++
  "for r in rows:\n" ++
  "    if r is None: continue\n" ++
  "    material=field(r,\"report_material\")\n" ++
  "    if material: materials.append(material)\n" ++
  "    materials.extend(r.get(\"materials\",[]))\n" ++
  "    subject=r.get(\"subject\",{})\n" ++
  "    for key,kind in [(\"statement\",\"statement\"),(\"proof\",\"candidate_proof\"),(\"formal_target\",\"formal_target\"),(\"formal_proof\",\"formal_proof\"),(\"manuscript\",\"manuscript\")]:\n" ++
  "        if subject.get(key): materials.append({\"path\":subject[key],\"kind\":kind})\n" ++
  "    receipt=field(r,\"receipt_path\")\n" ++
  "    if receipt: receipts.append(receipt)\n" ++
  "x[\"materials\"]=list({(m[\"path\"],m[\"kind\"]):m for m in materials}.values())\n" ++
  "x[\"receipts\"]=list(dict.fromkeys(receipts))\n" ++
  "x[\"task\"]=os.environ[\"MR_TASK\"]\n" ++
  "if os.environ.get(\"MR_ATTACK\"): x[\"attack\"]=os.environ[\"MR_ATTACK\"]\n" ++
  "print(json.dumps(x,ensure_ascii=False))'"

def auditContext : String :=
  "uv run --project .specify/extensions/mathematical-research python -c 'import json,os\n" ++
  "x=json.loads(os.environ[\"MR_INPUT_JSON\"])\n" ++
  "kinds=set(json.loads(os.environ[\"MR_ALLOWED_KINDS\"]))\n" ++
  "stage=os.environ[\"MR_EXAMINATION\"]\n" ++
  "subject=x.get(\"subject\",{})\n" ++
  "materials=[m for m in x.get(\"materials\",[]) if m[\"kind\"] in kinds]\n" ++
  "if stage == \"statement_draft\":\n" ++
  "    subject.pop(\"statement_surface\",None)\n" ++
  "if stage in [\"fresh_read\",\"prose\",\"ownership\"]:\n" ++
  "    selected=[m for m in materials if m.get(\"reader_visible\") is True and m[\"kind\"] in [\"manuscript\",\"definition\",\"background\",\"source\"]]\n" ++
  "    if subject.get(\"manuscript\"):\n" ++
  "        selected.append({\"path\":subject[\"manuscript\"],\"kind\":\"manuscript\"})\n" ++
  "    if stage != \"fresh_read\" and subject.get(\"statement_surface\"):\n" ++
  "        selected.append({\"path\":subject[\"statement_surface\"],\"kind\":\"statement_surface\"})\n" ++
  "    if stage == \"prose\":\n" ++
  "        selected.extend(m for m in materials if m[\"kind\"] == \"self_check\")\n" ++
  "    materials=selected\n" ++
  "else:\n" ++
  "    materials=[m for m in materials if (m[\"kind\"] != \"manuscript\" or m[\"path\"] == subject.get(\"manuscript\")) and (m[\"kind\"] != \"statement_surface\" or m[\"path\"] == subject.get(\"statement_surface\"))]\n" ++
  "x[\"materials\"]=list({(m[\"path\"],m[\"kind\"]):m for m in materials}.values())\n" ++
  "x[\"subject\"]=subject\n" ++
  "x.pop(\"task\",None)\n" ++
  "x.pop(\"constraints\",None)\n" ++
  "x.pop(\"attack\",None)\n" ++
  "print(json.dumps(x,ensure_ascii=False))'"

def allowedContext : String :=
  "uv run --project .specify/extensions/mathematical-research python -c 'import json,os; x=json.loads(os.environ[\"MR_INPUT_JSON\"]); allowed=set(json.loads(os.environ[\"MR_ALLOWED_KINDS\"])); x[\"materials\"]=[m for m in x.get(\"materials\",[]) if m[\"kind\"] in allowed]; print(json.dumps(x,ensure_ascii=False))'"

def inspect : String :=
  "uv run --project .specify/extensions/mathematical-research python .specify/extensions/mathematical-research/scripts/research.py inspect"

def continuationContext : String :=
  "uv run --project .specify/extensions/mathematical-research python -c 'import json,os\n" ++
  "x=json.loads(os.environ[\"MR_BASE_JSON\"])\n" ++
  "rows=json.loads(os.environ[\"MR_ROWS_JSON\"])\n" ++
  "anchor=json.loads(os.environ[\"MR_ANCHOR_JSON\"])\n" ++
  "if anchor is not None:\n" ++
  "    rows=[anchor,*rows]\n" ++
  "    if anchor.get(\"subject\"): x[\"subject\"]=anchor[\"subject\"]\n" ++
  "    binding=anchor.get(\"result\",{}).get(\"formal_binding\")\n" ++
  "    if binding: x[\"formal_binding\"]=binding\n" ++
  "def field(r,k): return r.get(k,r.get(k.replace(\"_\",\"-\")))\n" ++
  "materials=list(x.get(\"materials\",[])); receipts=list(x.get(\"receipts\",[]))\n" ++
  "for r in rows:\n" ++
  "    if r is None: continue\n" ++
  "    material=field(r,\"report_material\")\n" ++
  "    if material: materials.append(material)\n" ++
  "    materials.extend(r.get(\"materials\",[]))\n" ++
  "    subject=r.get(\"subject\",{})\n" ++
  "    for key,kind in [(\"statement\",\"statement\"),(\"proof\",\"candidate_proof\"),(\"formal_target\",\"formal_target\"),(\"formal_proof\",\"formal_proof\"),(\"manuscript\",\"manuscript\"),(\"statement_surface\",\"statement_surface\")]:\n" ++
  "        if subject.get(key): materials.append({\"path\":subject[key],\"kind\":kind})\n" ++
  "    receipt=field(r,\"receipt_path\")\n" ++
  "    if receipt: receipts.append(receipt)\n" ++
  "x[\"materials\"]=list({(m[\"path\"],m[\"kind\"]):m for m in materials}.values())\n" ++
  "x[\"receipts\"]=list(dict.fromkeys(receipts))\n" ++
  "x[\"task\"]=os.environ[\"MR_TASK\"]\n" ++
  "x[\"action\"]=os.environ[\"MR_NEXT_ACTION\"]\n" ++
  "print(json.dumps(x,ensure_ascii=False))'"

def finish : String :=
  "uv run --project .specify/extensions/mathematical-research python .specify/extensions/mathematical-research/scripts/research.py finish"

def inputs : List Input := [
  .required "campaign_dir",
  .optional "scope_id" "campaign",
  .optional "input_json" "{}",
  .optional "integration" "auto"
]

end Runtime

end OpenMath.Extension
