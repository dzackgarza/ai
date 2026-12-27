# Author a decision tree

Use [DecisionTree](formal/DecisionTree.lean) for a finite decision from stable
yes/no observations. Use a [workflow](../../docs/workflow-authoring-tool.md)
when an action changes the state or a later answer can change.

The library uses Lean core. From `~/ai/spec-kit/workflows/formal`, run
`lake build DecisionTree` once. Save the following example in a Lean file
and pass its path to `lake env lean`.

```lean
import DecisionTree

inductive Fact where
  | translated | illustrated
  deriving DecidableEq, Repr

inductive Credit where
  | author | translator | illustrator
  deriving DecidableEq, Repr

def credit : DecisionTree Fact Credit :=
  .ask .translated (.leaf .translator)
    (.ask .illustrated (.leaf .illustrator) (.leaf .author))

def edition : Fact → Bool
  | .translated => false
  | .illustrated => true

#eval credit.eval edition
#eval credit.run edition
#eval credit.unreachable
#eval credit.counterexample (fun p => p.result != .illustrator)
```

The arguments of `.ask` are a question, the subtree for yes and the subtree
for no. A leaf holds any value of the result type. Lean checks that both
subtrees exist and have the same result type. Use `tree.bind next` to
substitute a tree for each result. The continuation can change the result
type. The question type stays fixed.

`eval` returns the result. `run` also records each question and answer in
order. The example returns `Credit.illustrator`. The last line asks the
checker to refute a deliberately false property. It returns the path that
produces this credit. For a returned path `p`, evaluate `credit.run p.witness`
to reproduce it.

## What the checks establish

State the requirement independently of the tree. For example, a workflow
that owns a checkpoint must prevent the agent from committing directly.
Check the interpretation against the governing instructions, including
exceptions and cases where several rules apply. Lean proves the stated
property of the model. Apply the [one-time judgment rule](../../docs/operating-constraints.md#one-time-judgments)
when comparing the model with the instructions it implements.

| Operation | General theorem |
| --- | --- |
| Evaluate | `unique_path` proves that exactly one path agrees with any fixed reader. |
| Compose | `eval_bind` proves that evaluating a substitution gives the same result as evaluating the two trees in sequence. |
| Inspect branches | `reachable_iff` and `unreachable_iff` classify paths by whether a reader can realize them. |
| Check a property | `verified_iff` proves that no counterexample exists exactly when the property holds for every reader. |
| Replay a failure | `replay_failure` proves that the witness reproduces the returned path and violates the property. |

The audit enumerates paths. It needs decidable equality on questions and
makes no finiteness assumption on their type. Repeated occurrences of a
question share one answer. Distinct questions are independent. To express
dependent observations, use the same underlying facts or restrict the
property to admissible paths. A witness assigns false to unasked questions.
A property of a trace can depend only on the observations it contains.

The [operating policy](OperatingPolicy.lean) uses this library with native
workflow definitions. A new tree needs only its question and result types
and the tree value. The evaluator, proofs and auditor are shared.

## Use a task as the root

Build `TaskRouting` in the formal package. [`Policy.Task.tree`](formal/TaskRouting.lean)
selects a subtree from the task and the requested operation. Supply observations
with `Assignment.read`. For example, the same interface task can lead to
different decisions depending on the assignment.

```lean
import TaskRouting

open Policy

def prototype : Task := { bucket := .prototypeInterface, operation := .implement }

def experiment : Assignment :=
  { first := prototype, mode := some .spike, continuing := some false,
    drift := some .low, estimate := some ⟨6000, 32000⟩ }

#eval prototype.tree.resolve experiment.read
#eval prototype.tree.resolve { experiment with mode := some .longTail }.read
```

Use `task.tree.bind next` for a further decision over `ScopeFact`. The continuation
receives a `Selection`, including any existing run or need for the original tasks.
For execution, use [`Assignment.dispatch`](../../docs/operating-constraints.md#task-routing)
on all parts together. A single branch cannot decide who owns the commit.

## Decisions with incomplete evidence

Use `DecisionTree.resolve` from the same library. Supply a reader of type
`Q → Option Bool`. Use `none` for an
unobserved question. A result of `.error q` identifies the first question
that needs evidence. Extend the reader with its answer and evaluate again.
An `.ok a` result determines the action for every complete reader that
agrees with the evidence.

## Joint decisions

Use `assess rules tree seen restricts` when independent obligations govern
the same action. Supply a list of rule identifiers, a tree for each identifier,
the observations and a predicate that marks restrictive results. The library
returns a single `Outcome`. Restrictions take precedence over missing facts.
Both withhold the action list.

`ready_iff` proves that the list is available exactly when every selected rule
has a result and every result permits execution. `ready_actions` proves that
the list contains the result of every selected rule in order for every complete
reader that agrees with the evidence.

For example, the following two checks use the same evidence. The first
permits publication. The second requires consent. Add this to the first
example and evaluate it with Lean.

```lean
inductive Check where
  | edited | consent

inductive Verdict where
  | publish | hold
  deriving DecidableEq

def checks (q : Check) : DecisionTree Check Verdict :=
  .ask q (.leaf .publish) (.leaf .hold)

def evidence (consent : Option Bool) : Check → Option Bool
  | .edited => some true
  | .consent => consent

def publication (consent : Option Bool) :=
  DecisionTree.assess [.edited, .consent] checks (evidence consent) (· == .hold)

example : publication none = .pending [(.consent, .consent)] := rfl
example : publication (some false) = .restricted [(.consent, .hold)] := rfl
example : publication (some true) =
    .ready [(.edited, .publish), (.consent, .publish)] := rfl
```

## Adding policy rules

To add an operating procedure, add its name to `Policy.Procedure.Rule`.
Declare observations in `Fact` and outcomes in `Action`. Define one case
of `tree`. Register the rule in `obligations` for each operation that requires it.
Classify restrictive results in `restricts` and test them alongside a permissive rule.
Link any new operation in the [procedure index](../../docs/operating-constraints.md#procedure-index).
The theorem `every_rule_has_trigger` requires a witness for each rule.
`selected_iff` proves that a mixed context retains exactly the rules of its operations.
The exhaustive match checks coverage. `all_paths_reachable` checks each
branch. State the rule's substantive guarantee separately. For example,
`red_before_fix` requires evidence of a failing regression before a fix.
Test the route with an empty reader, then with the evidence for each result.
