import Monitor

namespace OpenMath.Successor

def limit : Nat := 2

structure Stop where
  status : String
  exhaustion : Bool
  resumes : Nat
  handed : Nat
  blocked : Option Int
  deriving DecidableEq, Repr

inductive Path where
  | finished | running | resume | unblock | supersede
  deriving DecidableEq, Repr

def path (s : Stop) : Path :=
  if s.status = "completed" then .finished
  else if s.status = "aborted" then .supersede
  else if s.status = "failed" then
    if s.exhaustion || decide (limit ≤ s.resumes) then .supersede else .resume
  else match s.blocked with
    | some age => if Monitor.bound < age then .supersede else .unblock
    | none =>
      if limit ≤ s.handed then .supersede
      else if s.status = "running" then .running
      else .resume

def resumed (s : Stop) : Stop :=
  if s.status = "failed" then {s with resumes := s.resumes + 1} else {s with handed := s.handed + 1}

def repeated : Nat → Stop → Stop
  | 0, s => s
  | n + 1, s => repeated n (resumed s)

theorem aborted_supersedes (s : Stop) (stopped : s.status = "aborted") : path s = .supersede := by
  simp [path, stopped]

theorem exhausted_supersedes (s : Stop) (stopped : s.status = "failed") (done : s.exhaustion = true) :
    path s = .supersede := by
  simp [path, stopped, done]

theorem resumed_twice (s : Stop) (offered : path s = .resume) : path (resumed (resumed s)) = .supersede := by
  unfold path at offered
  split at offered
  · contradiction
  split at offered
  · contradiction
  split at offered
  · rename_i failed
    simp [resumed, path, failed, limit]
  · rename_i finished aborted failed
    split at offered
    · split at offered <;> contradiction
    · rename_i free
      simp [resumed, path, finished, aborted, failed, free, limit]

theorem resume_exhausts (s : Stop) (offered : path s = .resume) :
    ∃ n, n ≤ limit ∧ path (repeated n s) = .supersede :=
  ⟨2, by decide, resumed_twice s offered⟩

theorem block_expires (s : Stop) (age : Int) (offered : path s = .unblock) (past : Monitor.bound < age) :
    path {s with blocked := some age} = .supersede := by
  unfold path at offered ⊢
  split at offered
  · contradiction
  split at offered
  · contradiction
  split at offered
  · split at offered <;> contradiction
  · rename_i finished aborted failed
    simp [finished, aborted, failed, past]

theorem reassignment_total (s : Stop) :
    path s = .finished ∨ path s = .running ∨ path s = .supersede
      ∨ (∃ n, n ≤ limit ∧ path (repeated n s) = .supersede)
      ∨ (∀ age, Monitor.bound < age → path {s with blocked := some age} = .supersede) := by
  cases offered : path s with
  | finished => simp
  | running => simp
  | supersede => simp
  | resume => exact .inr (.inr (.inr (.inl (resume_exhausts s offered))))
  | unblock => exact .inr (.inr (.inr (.inr fun age past => block_expires s age offered past)))

theorem halted_not_running (s : Stop) (halted : s.status ∈ ["paused", "failed", "aborted"]) :
    path s = .supersede ∨ path s = .resume ∨ path s = .unblock := by
  simp only [List.mem_cons, List.not_mem_nil, or_false] at halted
  rcases halted with h | h | h <;> cases found : s.blocked <;> simp only [path, h, found] <;> (repeat' split) <;> simp_all

def refusal (run : String) : Path → Option String
  | .supersede => none
  | .finished => some s!"Run {run} is completed. Start new work under its own work-unit identity."
  | .running => some s!"Run {run} is running. Await its current step, then use speckit-flow next {run}."
  | .resume => some s!"Run {run} can continue. Use speckit-flow next {run} --holder SESSION."
  | .unblock => some s!"Run {run} is blocked. Restore its prerequisite and use speckit-flow unblock {run}. It admits a successor {Monitor.bound} seconds after its last change."

theorem refusal_has_path (run : String) (p : Path) : refusal run p = none ↔ p = .supersede := by
  cases p <;> simp [refusal]

end OpenMath.Successor
