------------------------------ MODULE Property ------------------------------
(* The property language. A property is data. An event rewrites it to what the *)
(* rest of the run still owes, so a state holds no history and equal debts     *)
(* are one state.                                                              *)
EXTENDS Naturals, Sequences

True  == [op |-> "true"]
False == [op |-> "false"]
Ev(kind, step, person, doc, means) ==
  [op |-> "ev", kind |-> kind, step |-> step, person |-> person, doc |-> doc, means |-> means]
Next_(f)      == [op |-> "next", arg |-> f]
Always(f)     == [op |-> "always", arg |-> f]
Eventually(f) == [op |-> "eventually", arg |-> f]
Until(f, g)   == [op |-> "until", arg |-> f, goal |-> g]

Not(f) == CASE f.op = "true"  -> False
            [] f.op = "false" -> True
            [] f.op = "not"   -> f.arg
            [] OTHER -> [op |-> "not", arg |-> f]

(* Conjunctions and disjunctions are sets, so order and repetition do not matter. *)
Join(op, unit, zero, S) ==
  LET all == (UNION {IF f.op = op THEN f.args ELSE {f} : f \in S}) \ {unit} IN
  IF zero \in all THEN zero
  ELSE IF all = {} THEN unit
  ELSE IF \E f \in all : all = {f} THEN CHOOSE f \in all : TRUE
  ELSE [op |-> op, args |-> all]
And(S) == Join("and", True, False, S)
Or(S)  == Join("or", False, True, S)

(* An event has a kind, a step, a document, a meaning, and the roles that the party who acted stands behind. *)
Matches(p, e) ==
  /\ p.kind = e.kind
  /\ p.step \in {"any", e.step}
  /\ p.person = "any" \/ p.person \in e.persons
  /\ p.doc \in {"any", e.doc}
  /\ p.means \in {"any", e.means}

(* What the run after the event e owes, if the run from e on owes f. *)
RECURSIVE Owes(_, _)
Owes(f, e) ==
  CASE f.op \in {"true", "false"} -> f
    [] f.op = "ev"         -> IF Matches(f, e) THEN True ELSE False
    [] f.op = "not"        -> Not(Owes(f.arg, e))
    [] f.op = "and"        -> And({Owes(g, e) : g \in f.args})
    [] f.op = "or"         -> Or({Owes(g, e) : g \in f.args})
    [] f.op = "next"       -> f.arg
    [] f.op = "always"     -> And({Owes(f.arg, e), f})
    [] f.op = "eventually" -> Or({Owes(f.arg, e), f})
    [] f.op = "until"      -> Or({Owes(f.goal, e), And({Owes(f.arg, e), f})})

(* Whether a run on which nothing happens any more satisfies f. *)
RECURSIVE Idle(_)
Idle(f) ==
  CASE f.op = "true" -> TRUE
    [] f.op \in {"false", "ev"} -> FALSE
    [] f.op = "not"   -> ~Idle(f.arg)
    [] f.op = "and"   -> \A g \in f.args : Idle(g)
    [] f.op = "or"    -> \E g \in f.args : Idle(g)
    [] f.op = "until" -> Idle(f.goal)
    [] f.op \in {"next", "always", "eventually"} -> Idle(f.arg)
=============================================================================
