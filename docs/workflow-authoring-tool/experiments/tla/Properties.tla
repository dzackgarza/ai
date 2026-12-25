---- MODULE Properties ----
(* The whole property language as data, evaluated on a finished record. After the last entry nothing *)
(* happens any more, so position Len(r)+1 stands for the whole idle tail.                           *)
EXTENDS Naturals, Sequences
Ev(k, party, art, value) == [op |-> "ev", k |-> k, party |-> party, art |-> art, value |-> value]
Not(p) == [op |-> "not", p |-> p]
And(p, q) == [op |-> "and", p |-> p, q |-> q]
Or(p, q) == Not(And(Not(p), Not(q)))
Always(p) == [op |-> "always", p |-> p]
Until(p, q) == [op |-> "until", p |-> p, q |-> q]
Eventually(p) == Not(Always(Not(p)))
Implies(p, q) == Or(Not(p), q)
NotBefore(q, p) == Or(Always(Not(p)), Until(Not(p), q))
Match(e, field, want) == want = "any" \/ (field \in DOMAIN e /\ e[field] = want)
RECURSIVE Sat(_, _, _)
Sat(r, f, i) ==
  CASE f.op = "ev" -> i <= Len(r) /\ r[i].kind = f.k /\ Match(r[i], "party", f.party)
                      /\ Match(r[i], "art", f.art) /\ Match(r[i], "value", f.value)
    [] f.op = "not" -> ~Sat(r, f.p, i)
    [] f.op = "and" -> Sat(r, f.p, i) /\ Sat(r, f.q, i)
    [] f.op = "always" -> \A j \in i..(Len(r) + 1) : Sat(r, f.p, j)
    [] f.op = "until" -> \E j \in i..(Len(r) + 1) : Sat(r, f.q, j) /\ \A k \in i..(j - 1) : Sat(r, f.p, k)
VerdictCovers(a) == Always(Implies(Ev("made", "any", a, "any"),
                      NotBefore(Ev("judged", "any", a, "approve"), Ev("delivered", "any", a, "any"))))
NoSelfJudge(p, a) == Always(Implies(Ev("made", p, a, "any"), Always(Not(Ev("judged", p, a, "any")))))
Ends == Eventually(Ev("ended", "any", "any", "any"))
====
