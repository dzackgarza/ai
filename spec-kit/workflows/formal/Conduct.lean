import Contract

/-!
Who does what at a gate, stated so that `Laws.lean` can judge it. The laws are in
`docs/workflow-laws.md`. Every gate declares here what each of its results states and what the
next step relies on when that result is chosen. An agent is an arbitrary choice among those
results: nothing here says that it does what its brief asks.
-/

namespace OpenMath.Laws

open Contract (Schema)

/-- `orchestrator` runs the workflow and engages the others. `worker` is an agent that it engaged.
`clerk` is the program that checks, signs and files. It is no agent and has no interest. -/
inductive Party where
  | owner | orchestrator | worker | reviewer | clerk
  deriving DecidableEq, Repr

/-- These gain when a run goes on or ends well. -/
def Party.gains : Party → Bool
  | .orchestrator | .worker => true
  | _ => false

/-- What an answer states. The kind decides who can know it. -/
inductive Fact where
  /-- What the filer did, where no program can see it. -/
  | deed
  /-- What the filer saw, where no program can see it. -/
  | sight
  /-- What the filer thinks of a work. -/
  | judgement
  /-- Why the filer chose something. -/
  | reason
  /-- What the filer knows to be missing, failed or doubtful. -/
  | shortfall
  /-- The name of a thing that the clerk fetches: a message, an issue, a run, a revision. -/
  | reference
  | commit | exitCode | time | run | status | contents
  /-- The verdict of another party. Its author files it, and the clerk looks it up. -/
  | verdict
  deriving DecidableEq, Repr

/-- A program can look these up, so no party is asked for them. -/
def Fact.fetched : Fact → Bool
  | .commit | .exitCode | .time | .run | .status | .contents | .verdict => true
  | _ => false

structure Field where
  key : String
  fact : Fact
  schema : Schema

/-- What a party is asked at one step. `looked` names what the clerk adds by itself. -/
structure Form where
  id : String
  filer : Party
  fields : List Field
  looked : List (String × Fact) := []

def Form.keys (f : Form) : List String := f.fields.map Field.key ++ f.looked.map Prod.fst

/-- A form asks its filer only for what no program can look up, and names what the clerk adds. -/
def Form.sound (f : Form) : Bool :=
  !f.id.isEmpty && f.filer != .clerk && !f.fields.isEmpty
    && f.fields.all (fun field => !field.fact.fetched && !field.key.isEmpty)
    && f.looked.all (fun (key, fact) => fact.fetched && !key.isEmpty)
    && f.keys.eraseDups == f.keys

def Form.asks (f : Form) (fact : Fact) : Bool := f.fields.any (·.fact == fact)

/-- The answers have exactly these fields. The refusal names the field that failed. -/
def Form.schema (f : Form) : Schema :=
  .record f.id true (f.fields.map fun field => (field.key, field.schema, none))

/-- What a result of a gate does. -/
inductive Act where
  /-- Chooses what comes next and states nothing about the work. -/
  | route
  /-- States that a piece of work is done or has some property. -/
  | report
  /-- Admits that something is not done, failed or needs more work. -/
  | setback
  /-- Accepts a work. -/
  | approval
  /-- Continues against a verdict, or without the review that a correction would need. -/
  | overrule
  /-- Takes a route on which a review or a check is left out. -/
  | exempt
  /-- States what the owner has authorised. -/
  | authority
  deriving DecidableEq, Repr

/-- What the next step relies on. -/
inductive Basis where
  /-- The word that was chosen at the gate. -/
  | word
  /-- A program step that reads files which an agent wrote. -/
  | reads (step : String) (files : List String)
  /-- An entry that the clerk made from the answers to this form. -/
  | filed (form : Form)
  /-- A program step that observes the fact itself. -/
  | observed (step : String)

/-- How much work an agent has to do before the result is accepted. Only the order matters. -/
def Basis.burden : Basis → Nat
  | .word => 0
  | .filed _ => 1
  | .reads .. => 2
  | .observed _ => 3

structure Outcome where
  choice : String
  act : Act
  basis : Basis := .word
  /-- The party that did, saw or judged what is stated, where it is not the one that answers. -/
  source : Option Party := none

/-- The result claims success. -/
def Outcome.succeeds (o : Outcome) : Bool :=
  match o.act with
  | .report | .approval | .overrule => true
  | _ => false

/-- How a review at a gate comes about. The defaults are what happens where nothing is built. -/
structure Review where
  starts : Party := .orchestrator
  briefs : Party := .orchestrator
  /-- States the request that the work is judged against. -/
  standard : Party := .orchestrator
  /-- The step that fixes that request before the work. -/
  frozen : Option String := none
  /-- The step that refuses a verdict without the reviewer's own examination. -/
  examined : Option String := none
  /-- The step that compares what was reviewed with what is delivered. -/
  bound : Option String := none
  /-- Enters each review that was opened, also the adverse and the abandoned one. -/
  attempts : Party := .orchestrator
  /-- What author and reviewer exchanged is on the record. -/
  recorded : Bool := false

/-- What a gate does with its results. -/
structure Conduct where
  outcomes : List Outcome
  /-- The party that answers the gate. -/
  answers : Party := .orchestrator
  /-- The files that the brief has an agent write into the run's records. -/
  writes : List String := []
  review : Option Review := none

/-! Short names for the common results. -/

def route (choice : String) : Outcome := { choice, act := .route }
def claim (choice : String) : Outcome := { choice, act := .report }
def setback (choice : String) : Outcome := { choice, act := .setback }
def shown (choice step : String) : Outcome := { choice, act := .report, basis := .observed step }
def noted (choice step : String) (files : List String) : Outcome :=
  { choice, act := .report, basis := .reads step files }
/-- A verdict of the reviewer that the orchestrator types. -/
def relayed (choice : String) (act : Act := .approval) : Outcome :=
  { choice, act, source := some .reviewer }

end OpenMath.Laws
