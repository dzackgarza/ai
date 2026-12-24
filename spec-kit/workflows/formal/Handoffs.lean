import Completion
import Definitions.ResearchPlan
import Definitions.ResearchTask
import Definitions.OwnerSdd
import Definitions.Decompose
import Definitions.Writing
import Definitions.SourceTransfer

/-!
Cross-graph handoffs are checked against the same syntax trees that emit the
native workflows. A successor consumes the original assignment fields and
only the additional fields produced at that stage. Filesystem observations
and authenticity of the publication are checked by the native adapter.
-/
namespace OpenMath.Handoffs

open Definitions

set_option maxRecDepth 16384
set_option maxHeartbeats 6000000

abbrev Fields := List (String × Option (List String))

def signature (inputs : List Input) : Fields :=
  inputs.filterMap fun
    | .required k _ => some (k,none)
    | .choice k vs => some (k,some vs)
    | .optional .. => none

def present (env : Env) (k : String) : Bool :=
  (env ("inputs." ++ k)).toList.any (!·.isWhitespace)

def binds (env : Env) (fields : Fields) : Bool :=
  fields.all fun (k, vs) => match vs with
    | none => present env k
    | some values => values.contains (env ("inputs." ++ k))

theorem admits_iff (env : Env) (inputs : List Input) :
    inputs.all (Completion.validInput env) = binds env (signature inputs) := by
  induction inputs with
  | nil => rfl
  | cons i rest ih =>
    cases i <;> simp only [List.all_cons,ih] <;> rfl

def selected (w : Workflow) (env : Env) : Bool :=
  match w.steps with
  | .branch _ guard _ _ :: _ => guard.tree.eval env
  | _ => false

def route (w : Workflow) : List Instruction :=
  match w.steps with
  | .branch _ _ yes _ :: _ => yes
  | _ => []

def mathDomains : List String := ["mathematical-research", "lean-formalization",
  "mathematical-computation", "qual-corpus", "lattice-records", "research-contract",
  "research-infrastructure", "software"]

private def base : Fields :=
  [("work_unit",none),("feature_directory",none),("domain",some mathDomains)]

private def approval : Fields := [("plan_authority",none),("allocation",none)]

theorem proof_fields :
    signature ResearchPlan.workflow.inputs = base ++ approval ∧
    signature ResearchTask.workflow.inputs =
      base ++ [("task_ids",none),("plan_revision",none)] ++ approval ∧
    ["statement_run","solution_module","attempt_budget"].all
      (ResearchTask.workflow.inputs.map Input.key).contains := by decide +kernel

def published : Bool :=
  match (route ResearchPlan.workflow).reverse with
  | .shell "record-proof-assignment" bind ::
    .shell "verify-statement-publication" verify ::
    .branch "publish-statement-not-done" _ [.halt ..] [] ::
    .gate "publish-statement" _ ::
    .branch "require-reviewed-statement" guard [.halt "statement-not-accepted" _ true ..] [] :: _ =>
    decide (guard.tree = .neg (.eq "steps.review-statement.output.data.verdict" "accepted")) &&
    verify.strict && verify.run == "set -eu\n\"$HOME/ai/scripts/speckit-flow\" statement-publication \"$NATIVE_RUN_ID\"" &&
    bind.strict && bind.run == "\"$HOME/ai/scripts/speckit-flow\" proof-assignment \"$NATIVE_RUN_ID\""
  | _ => false

def consumes : Bool :=
  match route ResearchTask.workflow with
  | .shell "capture-mathematical-task" _ :: .shell "read-mathematical-task" _ ::
    .shell "bind-lean-proof" bind :: _ =>
    bind.strict && bind.requiresRun == [ResearchPlan.workflow.id] &&
      bind.run == "set -eu\n\"$HOME/ai/scripts/speckit-flow\" proof-inputs \"$NATIVE_RUN_ID\""
  | _ => false

/-- The statement route and proof route evaluate identically for every
environment. Filling task and revision suffices for the successor's extra
required fields. Producer-specific fields are accepted by the graph. -/
theorem statement_to_proof (env : Env)
    (started : ResearchPlan.workflow.inputs.all (Completion.validInput env))
    (math : selected ResearchPlan.workflow env)
    (task : present env "task_ids") (revision : present env "plan_revision") :
    published ∧ consumes ∧ selected ResearchTask.workflow env ∧
    ResearchTask.workflow.inputs.all (Completion.validInput env) := by
  refine ⟨by decide +kernel,by decide +kernel,math,?_⟩
  rw [admits_iff,proof_fields.1] at started
  rw [admits_iff,proof_fields.2.1]
  simp only [binds,List.all_append,List.all_cons,task,revision,List.all_nil,Bool.and_true] at *
  exact started

/-- An intake-only reroute preserves the assignment. No new route is legal
under this rule after a downstream gate has run. -/
def intakeOnly (fromW toW : Workflow) (before after status step : String)
    (observed : List String) : Bool :=
  fromW.prose && toW.prose && fromW.id != toW.id && before == after &&
    status == "paused" && step == "intake" && observed.all (· == "intake")

def startsAtIntake (w : Workflow) : Bool :=
  match w.steps with
  | .gate "intake" _ :: _ => true
  | _ => false

theorem intake_transfer (env : Env) (events : List String)
    (fresh : ∀ k ∈ events, k = "intake")
    (started : Writing.workflow.inputs.all (Completion.validInput env)) :
    startsAtIntake Writing.workflow ∧ startsAtIntake SourceTransfer.workflow ∧
    intakeOnly Writing.workflow SourceTransfer.workflow (env "inputs.work_unit")
      (env "inputs.work_unit") "paused" "intake" events ∧
    SourceTransfer.workflow.inputs.all (Completion.validInput env) := by
  refine ⟨by decide +kernel,by decide +kernel,?_,?_⟩
  · have all : events.all (· == "intake") := by simpa using fresh
    simp only [intakeOnly,all,beq_self_eq_true]
    decide +kernel
  · have same : signature SourceTransfer.workflow.inputs = signature Writing.workflow.inputs :=
      by decide +kernel
    rw [admits_iff,same,← admits_iff]
    exact started

theorem past_intake {src dst : Workflow} {before after status step : String}
    {events : List String} {k : String} (ran : k ∈ events) (later : k ≠ "intake") :
    intakeOnly src dst before after status step events = false := by
  have bad : events.all (· == "intake") = false := by
    cases e : events.all (· == "intake")
    · rfl
    · exact False.elim (later (beq_iff_eq.mp (List.all_eq_true.mp e k ran)))
  simp [intakeOnly,bad]

/-- Read the *actual* task loop. The alternate branches before decomposition
must all be disabled on the oversized-unit verdict. -/
def taskBranches : Option (Guard × Guard × Guard × Guard) :=
  OwnerSdd.workflow.nodes.findSome? fun
    | .loop "task-loop" _ _
        (.shell _ _ :: .gate "execute" g ::
         .branch _ prep _ [] :: .branch _ commit _ [] :: .branch _ landed _ [] ::
         .branch "decompose-if-too-large" split (.gate "await-decomposition" await :: _) [] :: _) =>
      if (g.first :: g.alternatives).contains "task_too_large" &&
        await.brief.targets == [Decompose.workflow.id] &&
        (match await.brief with
        | .start _ _ args => args.startsWith " --parent RUN_ID --feature FEATURE_DIRECTORY --tasks TASKS "
        | _ => false)
      then some (prep.tree,commit.tree,landed.tree,split.tree)
      else none
    | _ => none

def callsChild (env : Env) : Bool :=
  match taskBranches with
  | some (prep,commit,landed,split) =>
    !prep.eval env && !commit.eval env && !landed.eval env && split.eval env
  | none => false

private def choice (v : String) := Guard.eq "steps.execute.output.choice" v

theorem task_guards : taskBranches = some
    (choice "prepare_focused", .either (choice "task_done") (choice "executed"),
     choice "task_done", choice "task_too_large") := by decide +kernel

theorem decomposition_callable (env : Env)
    (tooLarge : env "steps.execute.output.choice" = "task_too_large")
    (unit : present env "work_unit") (parent : present env "parent_run")
    (feature : present env "feature_directory") :
    callsChild env ∧ Decompose.workflow.inputs.all (Completion.validInput env) := by
  constructor
  · rw [callsChild,task_guards]
    simp only [choice,Guard.eval,tooLarge]
    decide +kernel
  · have keys : signature Decompose.workflow.inputs =
        [("work_unit",none), ("parent_run",none), ("feature_directory",none)] :=
      by decide +kernel
    rw [admits_iff,keys]
    simp only [binds,List.all_cons,unit,parent,feature,List.all_nil,Bool.and_true]

end OpenMath.Handoffs
