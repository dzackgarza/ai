import Publish

namespace OpenMath.Publish

theorem few_moves (s : State) : remaining s ≤ 3 := by
  rcases s with ⟨held, replacing, correction, others, question, answered, remote⟩
  cases replacing <;> cases question <;> cases correction <;> cases remote <;> simp [remaining]

theorem moves_end (s found : State) (going : last (next s) = false) :
    remaining (after (next s) s found) < remaining s := by
  rcases s with ⟨held, replacing, correction, others, question, answered, remote⟩
  rcases found with ⟨held', replacing', correction', others', question', answered', remote'⟩
  cases held <;> cases replacing <;> cases question <;> cases correction <;> cases others <;> cases answered <;>
    cases remote <;> simp_all [next, last, after, remaining, incoming] <;>
    cases question' <;> cases correction' <;> cases remote' <;> simp_all

/-- The push happens only when the branch holds the remote main, and neither a staged correction, nor an
unfinished replacement, nor a question to the author is left. -/
theorem push_complete (s : State) (pushed : next s = .push) :
    s.held = false ∧ s.replacing = .no ∧ s.question = .none ∧ s.correction = false ∧ s.remote = .contained := by
  rcases s with ⟨held, replacing, correction, others, question, answered, remote⟩
  cases held <;> cases replacing <;> cases question <;> cases correction <;> cases others <;> cases answered <;>
    cases remote <;> simp_all [next, incoming]

/-- A commit that another writer put above the unit is never taken off the branch. -/
theorem others_kept (s : State) (replaced : next s = .replace) : s.others = false := by
  rcases s with ⟨held, replacing, correction, others, question, answered, remote⟩
  cases held <;> cases replacing <;> cases question <;> cases correction <;> cases others <;> cases answered <;>
    cases remote <;> simp_all [next, incoming]

/-- A staged correction becomes a commit before anything else moves the branch. -/
theorem correction_first (s : State) (free : s.held = false) (whole : s.replacing = .no) (asked : s.question = .none)
    (staged : s.correction = true) : next s = if s.others then .follow else .replace := by
  simp [next, free, whole, asked, staged]

/-- The author is asked only about a pair of revisions that no record names yet, so an answer is asked for once. -/
theorem asked_once (s : State) (asking : next s = .ask) : s.question = .none := by
  rcases s with ⟨held, replacing, correction, others, question, answered, remote⟩
  cases held <;> cases replacing <;> cases question <;> cases correction <;> cases others <;> cases answered <;>
    cases remote <;> simp_all [next, incoming]

/-- A staged answer to the recorded question is used, whether or not the remote main moved since. -/
theorem answer_used (s : State) (free : s.held = false) (whole : s.replacing = .no) (answered : s.answered = true)
    (open_ : s.question = .present ∨ s.question = .earlier) : next s = .resolve ∨ next s = .settle := by
  rcases open_ with asked | asked <;> simp [next, free, whole, answered, asked]

/-- A replacement that stopped between its writes is finished or taken back first. -/
theorem interrupted_replacement (s : State) (free : s.held = false) (stopped : s.replacing ≠ .no) :
    next s = .restore ∨ next s = .record := by
  rcases s with ⟨held, replacing, correction, others, question, answered, remote⟩
  cases replacing <;> simp_all [next]

/-- The guard of a push never asks for the commission without tasks when a unit landed. -/
theorem push_names_tasks {stated bound landed : List String} (unit : landed ≠ []) :
    scope true stated bound landed ≠ [] := by
  cases stated <;> cases bound <;> simp_all [scope]

/-- The tasks of the landed unit are the ones asked for when the run states none and its binding is gone. -/
theorem push_names_landed (landed : List String) : scope true [] [] landed = landed := by
  simp [scope]

end OpenMath.Publish
