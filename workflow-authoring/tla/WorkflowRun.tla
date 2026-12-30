----------------------------- MODULE WorkflowRun -----------------------------
(* What a run of a workflow is. An exported file supplies only the constants. *)
(* Every step of this system is one event. Tests and loop counters are        *)
(* followed inside it by Rest.                                                *)
EXTENDS Property, TLC

CONSTANTS
  Roles,    \* the names of the roles, in order
  Apart,    \* pairs of roles that are different parties
  Steps,    \* for each step: kind, role, doc, results, and what they mean     
  Nodes,    \* what comes after what; 0 is the end
  First,    \* the node where a run starts
  Loops     \* the number of loops

VARIABLES at, round, last, who, event, owed
vars == <<at, round, last, who, event, owed>>

RECURSIVE Holds(_, _)
Holds(c, l) ==
  CASE c.op = "is"  -> l[c.step] = c.result
    [] c.op = "not" -> ~Holds(c.arg, l)
    [] c.op = "and" -> Holds(c.left, l) /\ Holds(c.right, l)
    [] c.op = "or"  -> Holds(c.left, l) \/ Holds(c.right, l)

(* The next event at or after node n, and the rounds that the loops are in. *)
RECURSIVE Rest(_, _, _)
Rest(n, rd, l) ==
  IF n = 0 THEN <<0, rd>> ELSE
  LET x == Nodes[n] IN
  CASE x.op = "event" -> <<n, rd>>
    [] x.op = "test"  -> Rest(IF Holds(x.cond, l) THEN x.yes ELSE x.no, rd, l)
    [] x.op = "enter" -> Rest(x.body, [rd EXCEPT ![x.loop] = 1], l)
    [] x.op = "again" ->
         IF Holds(x.until, l) THEN Rest(x.done, [rd EXCEPT ![x.loop] = 0], l)
         ELSE IF rd[x.loop] < x.max THEN Rest(x.body, [rd EXCEPT ![x.loop] = @ + 1], l)
         ELSE Rest(x.limit, [rd EXCEPT ![x.loop] = 0], l)

(* The party behind each role is named by the first of its roles. *)
Seatings == {w \in [1..Len(Roles) -> 1..Len(Roles)] : \A i \in 1..Len(Roles) : w[i] <= i /\ w[w[i]] = w[i]}
Party(w, role) == w[CHOOSE i \in 1..Len(Roles) : Roles[i] = role]

EventOf(s, r) ==
  LET x == Steps[s] IN
  [kind |-> x.kind, step |-> s, doc |-> x.doc,
   persons |-> IF x.role = "none" THEN {}
               ELSE {Roles[i] : i \in {i \in 1..Len(Roles) : Party(who, Roles[i]) = Party(who, x.role)}},
   means |-> IF r \in x.accepts THEN "accepts" ELSE IF r \in x.rejects THEN "rejects"
             ELSE IF r \in x.fails THEN "failed" ELSE "plain"]

(* Start with one of the members of a property still owed. *)
Ask(members) ==
  /\ owed \in members
  /\ who \in {w \in Seatings : \A pair \in Apart : Party(w, pair[1]) # Party(w, pair[2])}
  /\ last = [s \in DOMAIN Steps |-> "none"]
  /\ event = <<"start", "none">>
  /\ LET n == Rest(First, [i \in 1..Loops |-> 0], last) IN at = n[1] /\ round = n[2]

Next ==
  /\ at # 0
  /\ LET s == Nodes[at].step IN
     \E i \in 1..Len(Steps[s].results) :
       LET r == Steps[s].results[i]
           l == [last EXCEPT ![s] = r]
           n == IF Steps[s].kind \in {"finish", "give_up"} THEN <<0, round>> ELSE Rest(Nodes[at].next, round, l)
       IN /\ event' = <<s, r>>
          /\ last' = l
          /\ at' = n[1] /\ round' = n[2]
          /\ owed' = Owes(owed, EventOf(s, r))
          /\ who' = who

(* A run that has ended satisfies what it still owes. Every run ends, because the loops have maxima. *)
Satisfied == at = 0 => Idle(owed)
=============================================================================
