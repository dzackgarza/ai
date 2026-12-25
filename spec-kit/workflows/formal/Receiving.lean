import Collect

open Lean

namespace OpenMath.Receiving

open Wire Orchestrator Collect

/-! What the step that receives a return requires of it. `Research.check` applies these conditions
before it freezes a return, while its author can still correct it. The receiving step applies the
same functions. Before this module only the receiving step tested them: it refused a frozen return,
and each resume of the run ended at the same refusal. -/

/-- A step that starts work from the items of a return. The packet names it in `returns_to`. -/
inductive Step where
  | lanes
  | successor
  | examinations
  | units (least most : Nat)
deriving DecidableEq, Repr

def step : String → Option Step
  | "lanes" => some .lanes
  | "successor" => some .successor
  | "examinations" => some .examinations
  | "one-unit" => some (.units 1 1)
  | "pilot-units" => some (.units 0 2)
  | _ => none

def repeated : List Json → Bool
  | [] => false
  | first :: rest => rest.contains first || repeated rest

def stated (value : Json) (key : String) : Bool :=
  match get value key with
  | .str found => !blank found
  | _ => false

def object : Json → Bool
  | .obj _ => true
  | _ => false

def materialKinds (item : Json) : List Json := (rows (get item "materials")).map (get · "kind")

/-- Each item starts a job under a scope that ends with its scope_id. -/
def scopes (items : List Json) : List (Bool × String) := [
  (!repeated (items.map (get · "scope_id")), "Two items have the same scope_id. Give each item its own")]

def lanes (limit : Nat) (items : List Json) : List (Bool × String) := [
  (decide (items.length ≤ limit),
    s!"The configured bound permits {limit} initial items. Keep further ideas in the report"),
  (items.all (stated · "task"), "Each initial item needs the task that its lane starts with")]

def successor (items : List Json) (next : Json) : List (Bool × String) := [
  (decide (items.length ≤ 1), "A bounded lane may commission at most one immediate successor"),
  (if items.isEmpty then next == .str "none" else next == .str "explore",
    "The lane must either commission one explore item or stop with none"),
  (items.all fun item => get item "action" == .str "explore" && stated item "task",
    "The successor needs a concrete exploratory question"),
  (items.all fun item => object (get item "subject"), "Select the successor mathematical subject explicitly")]

/-- The number of units that the phase of an exposition starts. -/
def units (least most : Nat) (items : List Json) : List (Bool × String) := [
  (decide (least ≤ items.length ∧ items.length ≤ most),
    if least == most then s!"This phase starts {most} unit. The plan has {items.length} items"
    else s!"This phase starts at most {most} units. The plan has {items.length} items")]

def blindKinds : List Json := ["target", "statement", "definition", "background", "source", "control"]

def openKinds : List Json :=
  blindKinds ++ (["candidate_proof", "construction", "formal_target", "formal_proof", "statement_surface"] : List Json)

theorem blind_open (kind : Json) (member : kind ∈ blindKinds) : kind ∈ openKinds := by
  simp only [openKinds, List.mem_append]
  exact Or.inl member

def questions : List (String × String) := [
  ("mathematical_hinge", "Exact inference and location"),
  ("relevant_hypotheses", "Hypotheses and quantitative scope"),
  ("discriminating_construction", "Discriminating mathematical investigation"),
  ("outcome_interpretation", "Interpret the possible outcomes")]

def reviews (item : Json) : Bool := get item "action" == .str "review"

def reconstructs (item : Json) : Bool := get item "action" == .str "reconstruct"

def examinations (items : List Json) : List (Bool × String) := [
  (!items.isEmpty, "The examination design must supply substantive work items"),
  (items.all fun item => reviews item || reconstructs item,
    "This round permits only review and reconstruct examinations"),
  (items.all fun item => (materialKinds item).all
      (if reconstructs item then blindKinds else openKinds).contains,
    "An examination was assigned material outside its information boundary"),
  (items.all fun item => !reviews item || questions.all fun (key, _) => stated (get item "constraints") key,
    "A reviewer needs a mathematical hinge, hypotheses, discriminating construction and outcome interpretation"),
  (decide ((items.filter reconstructs).length ≤ 1) && items.any reviews,
    "The round permits at most one new reconstruction and requires at least one candidate-specific proof examination")]

/-- The subject of an examination round. -/
def examinable (subject : Json) : List (Bool × String) := [
  (stated subject "statement" && stated subject "proof" && has subject "dependencies",
    "Examinations require the exact statement, proof and dependency binding")]

/-- The action after an assessment that investigation can continue. -/
def continuation (next : Json) : List (Bool × String) := [
  (![Json.null, .str "", .str "stop", .str "none", .str "close"].contains next,
    "A continuation requires a concrete permitted research action")]

/-- The items of a concept design are the definitions that a job starts to construct. -/
def designs (decision : Json) (items : List Json) : List (Bool × String) := [
  (items.isEmpty || decision == .str "candidate",
    "Only a design with the decision candidate commissions definitions. Return no items with another decision")]

/-- The conditions on a return: its stage, decision, items, next action, and the subject that the
next step receives. -/
def received (receiver : Option Step) (limit : Nat) (stage : String) (decision next : Json)
    (items : List Json) (subject : Json) : List (Bool × String) :=
  scopes items
    ++ (match receiver with
      | some .lanes => lanes limit items
      | some .successor => successor items next
      | some .examinations => examinations items
      | some (.units least most) => units least most items
      | none => [])
    ++ (if stage == "concept" then designs decision items else [])
    ++ (if stage == "saturation" && decision == .str "continue" then continuation next else [])
    ++ (if ["integrate", "saturation"].contains stage && next == .str "review" then examinable subject else [])

theorem refusal_append {a b : List (Bool × String)} :
    refusal (a ++ b) = none ↔ refusal a = none ∧ refusal b = none := by
  simp only [refusal, Option.map_eq_none_iff, List.find?_eq_none, List.mem_append]
  constructor
  · intro all
    exact ⟨fun x member => all x (.inl member), fun x member => all x (.inr member)⟩
  · rintro ⟨left, right⟩ x (member | member)
    · exact left x member
    · exact right x member

end OpenMath.Receiving
