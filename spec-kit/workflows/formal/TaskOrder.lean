import Std.Data.HashSet

namespace OpenMath.Tasks

def sweep (nodes : List String) (edges : List (String × String)) :
    Nat → Std.HashSet String → List String → List String
  | 0, _, out => out
  | fuel + 1, done, out =>
    let blocked : Std.HashSet String :=
      edges.foldl (fun held edge => if done.contains edge.1 then held else held.insert edge.2) {}
    let next := nodes.filter fun node => !done.contains node && !blocked.contains node
    if next.isEmpty then out
    else sweep nodes edges fuel (next.foldl (fun held node => held.insert node) done) (out ++ next)

def arrange (nodes : List String) (edges : List (String × String)) : List String :=
  sweep nodes edges nodes.length {} []

def ranked (order : List String) (edges : List (String × String)) : Bool :=
  edges.all fun edge => decide (order.idxOf edge.1 < order.idxOf edge.2)

inductive Path (edges : List (String × String)) : String → String → Prop where
  | edge {a b : String} : (a, b) ∈ edges → Path edges a b
  | step {a b c : String} : (a, b) ∈ edges → Path edges b c → Path edges a c

theorem path_rank {order : List String} {edges : List (String × String)} {a b : String}
    (ok : ranked order edges = true) (path : Path edges a b) : order.idxOf a < order.idxOf b := by
  have each : ∀ edge ∈ edges, order.idxOf edge.1 < order.idxOf edge.2 := by
    simpa [ranked] using ok
  induction path with
  | edge member => exact each _ member
  | step member _ rest => exact Nat.lt_trans (each _ member) rest

theorem acyclic {order : List String} {edges : List (String × String)}
    (ok : ranked order edges = true) (node : String) : ¬ Path edges node node :=
  fun path => Nat.lt_irrefl _ (path_rank ok path)

def sorted (kind : String) (nodes : List String) (edges : List (String × String)) :
    Except String Unit :=
  let order := arrange nodes edges
  if ranked order edges then .ok ()
  else .error (s!"{kind} cycle involving "
    ++ ", ".intercalate (nodes.filter fun node => !order.contains node))

theorem sorted_acyclic {kind : String} {nodes : List String} {edges : List (String × String)}
    (ok : sorted kind nodes edges = .ok ()) (node : String) : ¬ Path edges node node := by
  by_cases holds : ranked (arrange nodes edges) edges = true
  · exact acyclic holds node
  · simp [sorted, holds] at ok

end OpenMath.Tasks
