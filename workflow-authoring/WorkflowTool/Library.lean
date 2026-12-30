import WorkflowTool.Run
open Lasso
/-
The library of properties. An entry is a function of the workflow alone, so it can be asked of any workflow. To add an
entry, define it here and put it into `library`. It needs no proof: `ask_holds` and `ask_fails` cover every formula.
What needs a review is whether the formula says what its sentence says.
-/
namespace WorkflowTool

abbrev F (D : Decls) := Formula (Pat D)
variable {D : Decls}
def ev (p : Pat D) : F D := .atom p
def anyOf (l : List (F D)) : F D := l.foldr .or .ff
/-- No `p` before the first `q`. -/
def notBefore (q p : F D) : F D := .or (.always (.not p)) (.until (.not p) q)
/-- `f` holds from the event after each `p`. -/
def onceAfter (p f : F D) : F D := .always (.implies p (.next f))

/-! Events that the entries speak of. `wrote` includes a document that is given before the run, and a writing that did
not succeed, because it may have changed the document. `changed` and `delivered` say that it succeeded. -/
def wrote (d : D.Doc) : F D := ev {kind := .write, doc := some d}
def changed (d : D.Doc) : F D := ev {kind := .write, doc := some d, means := some .plain}
def delivered (d : D.Doc) : F D := ev {kind := .deliver, doc := some d, means := some .plain}
def said (j : D.StepRef) (m : Meaning) : F D := ev {kind := .judge, step := some j, means := some m}
/-- The judgements of one document. -/
def Workflow.judgesOf (w : Workflow) (d : w.decls.Doc) : List w.decls.StepRef :=
  w.judges.filter fun j => (w.decls.act j).doc == some d
def Workflow.docs (w : Workflow) : List w.decls.Doc := List.finRange w.decls.docs.length

/-- Asked of each judgement and the document that it judges. -/
def Workflow.perJudge (w : Workflow) (f : w.decls.StepRef → w.decls.Doc → F w.decls) : List (F w.decls) :=
  w.judges.filterMap fun j => (w.decls.act j).doc.map (f j)
/-- The document of a judgement, or the standard that it was judged against, may have changed. -/
def Workflow.touches (w : Workflow) (j : w.decls.StepRef) (d : w.decls.Doc) : F w.decls :=
  anyOf ((d :: (w.decls.act j).standard.toList).map wrote)
/-- The end at the maximum and the exit condition of each loop. -/
def Prog.loops {D : Decls} : Prog D → List (D.StepRef × Cond D)
  | .skip | .act _ => []
  | .seq p q | .ite _ p q => p.loops ++ q.loops
  | .loop _ b c l => b.loops ++ [(l, c)]
/-- Asked of each loop and each judgement that its exit condition reads. -/
def Workflow.perLoop (w : Workflow) (f : (limit j : w.decls.StepRef) → w.decls.Doc → F w.decls) : List (F w.decls) :=
  w.prog.loops.flatMap fun (l, c) => (w.judges.filter c.reads).filterMap fun j => (w.decls.act j).doc.map (f l j)

/-- A member of `applies` holds of the runs that the property says something about. If no run satisfies any of them, the
report says "does not apply". The property is the conjunction of `says`. Each member of both lists is asked by itself,
because one automaton for all of them grows exponentially with their number. -/
structure Entry where
  law : String
  name : String
  applies : (w : Workflow) → List (F w.decls)
  says : (w : Workflow) → List (F w.decls)

def L10 : Entry where
  law := "L10"
  name := "nothing is delivered before somebody accepted it as it stands"
  applies w := w.docs.map fun d => .eventually (delivered d)
  says w := w.docs.flatMap fun d =>
    let accepted := anyOf ((w.judgesOf d).map (said · .accepts))
    [notBefore accepted (delivered d), onceAfter (wrote d) (notBefore accepted (delivered d))]

/-- For one judgement: its document was rejected there and is delivered in the same run. -/
def L12 : Entry where
  law := "L12"
  name := "after a rejection, no delivery before a change or a successful appeal"
  applies w := w.docs.flatMap fun d => (w.judgesOf d).map fun j =>
    .and (.eventually (said j .rejects)) (.eventually (delivered d))
  says w := w.docs.flatMap fun d => (w.judgesOf d).map fun j =>
    let appealed := anyOf ((w.appeals.filter (·.2 == j)).map fun a => said a.1 .accepts)
    onceAfter (said j .rejects) (notBefore (.or (changed d) appealed) (delivered d))

/-- Whoever wrote a document once, under any role, does not judge it later in the run. -/
def L1 : Entry where
  law := "L1"
  name := "nobody judges a document that they wrote"
  applies w := w.docs.filterMap fun d =>
    if (w.judgesOf d).isEmpty then none else some (.eventually (ev {kind := .judge, doc := some d}))
  says w := w.docs.flatMap fun d => if (w.judgesOf d).isEmpty then [] else (List.finRange w.decls.roles.length).map fun r =>
    onceAfter (ev {kind := .write, person := some r, doc := some d})
      (.always (.not (ev {kind := .judge, person := some r, doc := some d})))

/-- For each goal by name. A run that gives up or stops elsewhere has no `finish`, and this entry says nothing about it. -/
def L16 : Entry where
  law := "L16"
  name := "a finished run has delivered every goal"
  applies w := if w.goals.isEmpty then [] else [.eventually (ev {kind := .finish})]
  says w := w.goals.map fun d => notBefore (delivered d) (ev {kind := .finish})

/-- The other end that says how the work stands. A run that goes past the last line says nothing. -/
def L16b : Entry where
  law := "L16b"
  name := "every run ends by finishing or by giving up"
  applies _ := [.tt]
  says _ := [.eventually (.or (ev {kind := .finish}) (ev {kind := .giveUp}))]

/-- For one judgement `j` of a document: after `j` accepted it, the document or the standard of `j` may change. Then the
same role has to accept that document again, in this step or in another one. -/
def L11 : Entry where
  law := "L11"
  name := "an acceptance does not cover a later change of the work or of its standard"
  applies w := w.perJudge fun j d => .eventually (.and (said j .accepts)
    (.eventually (.and (w.touches j d) (.eventually (delivered d)))))
  says w := w.perJudge fun j d =>
    let again := anyOf (((w.judgesOf d).filter fun k => (w.decls.act k).role == (w.decls.act j).role).map (said · .accepts))
    onceAfter (said j .accepts) (onceAfter (w.touches j d) (notBefore again (delivered d)))

/-- For one loop and one judgement `j` that its exit condition reads: the loop ends at its maximum, and the latest result
of `j` rejects its document. A finish before an acceptance of that same document hides it. -/
def L17 : Entry where
  law := "L17"
  name := "no finish after a loop gave up on rejected work, unless that work is accepted later"
  applies w := w.perLoop fun limit j _ => .eventually (gaveUpOn limit j .tt)
  says w := w.perLoop fun limit j d =>
    let accepted := anyOf ((w.judgesOf d).map (said · .accepts))
    .not (.eventually (gaveUpOn limit j (.next (.until (.not accepted) (ev {kind := .finish})))))
where
  /-- `j` rejects, is not asked again, the loop ends at its maximum, and `f` holds there. -/
  gaveUpOn {D : Decls} (limit j : D.StepRef) (f : F D) : F D :=
    .and (said j .rejects) (.next (.until (.not (ev {kind := .judge, step := some j}))
      (.and (ev {kind := .limit, step := some limit}) f)))

def library : List Entry := [L1, L10, L11, L12, L16, L16b, L17]
end WorkflowTool
