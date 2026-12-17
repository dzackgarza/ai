---- MODULE Orchestrator ----
EXTENDS Naturals, FiniteSets, Sequences

CONSTANTS States, Presences, Workflows, Reviewers, FactSet, AnswerSet,
          N, Chats, Holder, Checkout, Writes, Priority, PerCheckout, OldRules

ASSUME Priority \in {"served", "fixed"} /\ PerCheckout \in BOOLEAN /\ OldRules \in BOOLEAN

Lanes == 1..N

Facts == [state : States, presence : Presences, workflow : Workflows,
          fresh : BOOLEAN, ready : BOOLEAN, maintenanceFree : BOOLEAN,
          refused : BOOLEAN, routed : BOOLEAN, projectBusy : BOOLEAN]

Answers == [pause : BOOLEAN, resolved : BOOLEAN, current : BOOLEAN,
            named : BOOLEAN, reviewer : Reviewers]

HeldPaused == [state |-> "paused", presence |-> "idle", workflow |-> "task", fresh |-> TRUE, ready |-> FALSE,
               maintenanceFree |-> FALSE, refused |-> FALSE, routed |-> FALSE, projectBusy |-> FALSE]

UnheldFailed == [state |-> "failed", presence |-> "none", workflow |-> "task", fresh |-> FALSE, ready |-> FALSE,
                 maintenanceFree |-> FALSE, refused |-> FALSE, routed |-> FALSE, projectBusy |-> FALSE]

FleetFacts == {HeldPaused, UnheldFailed}

FleetAnswers == {[pause |-> FALSE, resolved |-> FALSE, current |-> TRUE, named |-> FALSE, reviewer |-> "new"]}

FleetHolder == <<1, 1, 2>>

FleetCheckout == <<"a", "a", "a">>

FleetWrites == <<{"f"}, {"g"}, {"f"}>>

OneHolder == <<1>>

OneCheckout == <<"a">>

OneWrites == <<{"f"}>>

Actions == {"send", "recover", "new", "comment", "work",
            "wait_pause", "wait_review", "wait_writer", "wait_maintenance",
            "wait_allocation", "wait_planning", "wait_dependency", "wait_start"}

Planning(a) == IF a.named THEN "wait_planning" ELSE "comment"

Route(f) == IF f.routed THEN "wait_dependency" ELSE "work"

Review(a) == IF a.reviewer = "new" THEN "new" ELSE "send"

Decide(f, a) ==
    CASE f.workflow = "maintenance" /\ f.state \in {"unsettled", "retired_workflow", "exhausted", "failed"} -> Planning(a)
      [] f.workflow = "maintenance" ->
            IF f.state = "blocked" /\ f.presence = "idle" /\ f.maintenanceFree /\ ~f.refused
            THEN "recover" ELSE "wait_maintenance"
      [] f.state = "review_running" -> "wait_review"
      [] f.presence = "busy" -> "wait_writer"
      [] f.state = "blocked" /\ f.refused ->
            IF a.pause THEN "wait_pause"
            ELSE IF a.resolved THEN "wait_allocation" ELSE Route(f)
      [] f.state = "blocked" ->
            IF a.pause THEN "wait_pause"
            ELSE IF f.workflow = "research" /\ f.presence = "idle" THEN "recover"
            ELSE IF a.resolved THEN "send" ELSE Route(f)
      [] f.state \in {"review_pending", "review_failed"} ->
            IF f.presence = "idle" THEN "send" ELSE Review(a)
      [] f.state \in {"paused", "review_issued", "stalled"} /\ f.presence = "idle" ->
            IF f.workflow = "research" \/ f.state = "stalled" THEN "recover" ELSE "send"
      [] f.state \in {"paused", "review_issued", "stalled"} /\ f.workflow = "review" -> Review(a)
      [] f.state \in {"paused", "review_issued", "stalled"} /\ f.presence = "absent" ->
            IF OldRules THEN "none"
            ELSE IF a.current THEN "send" ELSE Planning(a)
      [] f.state = "stalled" /\ OldRules -> "none"
      [] f.state \in {"paused", "review_issued", "stalled"} ->
            IF f.fresh /\ ~f.projectBusy THEN "send" ELSE "wait_allocation"
      [] f.state = "failed" -> "send"
      [] f.state = "unsettled" -> Planning(a)
      [] f.state \in {"retired_workflow", "exhausted"} ->
            IF f.ready THEN "wait_start"
            ELSE IF OldRules /\ f.state = "exhausted" THEN "none"
            ELSE Planning(a)
      [] OTHER -> "none"

VARIABLES fact, answer, phase, chatOf, order, missed

vars == <<fact, answer, phase, chatOf, order, missed>>

Pick(l) == IF fact[l].presence = "idle" THEN "holder" ELSE "idle"

Busy == {chatOf[l] : l \in {m \in Lanes : phase[m] = "busy"}}

Due(l) == phase[l] = "due" /\ Decide(fact[l], answer[l]) \in {"send", "recover"}

Free(l, used) ==
    IF Pick(l) = "holder" THEN {Holder[l]} \ (Busy \cup used) ELSE Chats \ (Busy \cup used)

Key(l) == IF Priority = "served" THEN CHOOSE i \in 1..N : order[i] = l ELSE l

First(S) == CHOOSE l \in S : \A m \in S : Key(l) <= Key(m)

Overlap(l, S) == \E m \in S : Checkout[m] = Checkout[l] /\ Writes[m] \cap Writes[l] # {}

Writers == {m \in Lanes : phase[m] = "busy"}

Conflict(l, taken, sent) ==
    \/ Overlap(l, Writers \cup taken)
    \/ PerCheckout /\ \E m \in sent : Checkout[m] = Checkout[l]

Least(S) == CHOOSE c \in S : \A d \in S : c <= d

Claim(l) == IF Pick(l) = "holder" THEN {Holder[l]} ELSE {}

RECURSIVE Assign(_, _, _, _, _)
Assign(S, used, taken, held, sent) ==
    IF S = {} THEN {}
    ELSE LET l == First(S)
             free == Free(l, used \cup held)
         IN IF free = {} \/ Conflict(l, taken, sent)
            THEN Assign(S \ {l}, used, taken \cup {l}, held \cup Claim(l), sent)
            ELSE {<<l, Least(free)>>} \cup Assign(S \ {l}, used \cup {Least(free)}, taken \cup {l}, held, sent \cup {l})

RECURSIVE Ordered(_)
Ordered(S) == IF S = {} THEN <<>> ELSE <<First(S)>> \o Ordered(S \ {First(S)})

Without(s, S) == SelectSeq(s, LAMBDA l : l \notin S)

Init ==
    /\ fact \in [Lanes -> FactSet]
    /\ answer \in [Lanes -> AnswerSet]
    /\ phase = [l \in Lanes |-> "due"]
    /\ chatOf = [l \in Lanes |-> 0]
    /\ order \in {s \in [Lanes -> Lanes] : \A i, j \in Lanes : i # j => s[i] # s[j]}
    /\ missed = {}

Cycle ==
    \E due \in {{l \in Lanes : Due(l)}} :
    \E pairs \in {Assign(due, {}, {}, {}, {})} :
    \E served \in {{p[1] : p \in pairs}} :
    \E used \in {{p[2] : p \in pairs}} :
       /\ phase' = [l \in Lanes |-> IF l \in served THEN "busy" ELSE phase[l]]
       /\ chatOf' = [l \in Lanes |-> IF l \in served THEN CHOOSE c \in used : <<l, c>> \in pairs ELSE chatOf[l]]
       /\ order' = IF Priority = "served" THEN Without(order, served) \o Ordered(served) ELSE order
       /\ missed' = {l \in due \ served :
                        LET older == {m \in due \ served : Key(m) < Key(l)}
                            claimed == UNION {Claim(m) : m \in older}
                        IN Free(l, used \cup claimed) # {} /\ ~Overlap(l, Writers \cup served \cup older)}
       /\ UNCHANGED <<fact, answer>>

Return(l) ==
    /\ phase[l] = "busy"
    /\ phase' = [phase EXCEPT ![l] = "due"]
    /\ chatOf' = [chatOf EXCEPT ![l] = 0]
    /\ UNCHANGED <<fact, answer, order, missed>>

Next == Cycle \/ \E l \in Lanes : Return(l)

Spec == Init /\ [][Next]_vars /\ WF_vars(Cycle) /\ \A l \in Lanes : WF_vars(Return(l))

DecisionSpec == Init /\ [][UNCHANGED vars]_vars

NoDeadEnd == \A l \in Lanes : Decide(fact[l], answer[l]) \in Actions

OneSendPerChat == \A l, m \in Lanes : l # m /\ phase[l] = "busy" /\ phase[m] = "busy" => chatOf[l] # chatOf[m]

NoConflictingWriters ==
    \A l, m \in Lanes : l # m /\ phase[l] = "busy" /\ phase[m] = "busy" /\ Checkout[l] = Checkout[m]
        => Writes[l] \cap Writes[m] = {}

SameCycle == missed = {}

EveryDueLaneServed == \A l \in Lanes : Due(l) ~> phase[l] = "busy"
====
