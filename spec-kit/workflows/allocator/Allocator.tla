---------------------------- MODULE Allocator ----------------------------
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS TaskHold, Prerequisites, RecordRefusal, MarkStarted, StatementGate, StatementSuccessor

Tasks == <<"T1", "T2", "T3">>
Refused == {"T2"}
MathTasks == {"T1", "T2"}
After == [t \in {"T1", "T2", "T3"} |-> IF t = "T3" THEN {"T2"} ELSE {}]

Idx == 1..Len(Tasks)
TaskSet == {Tasks[i] : i \in Idx}
Pos(t) == CHOOSE i \in Idx : Tasks[i] = t
MinOf(S) == CHOOSE i \in S : \A j \in S : i <= j
NoRun == "none"
Open == {"held", "unheld", "ended"}

VARIABLES run, checked, version, refusals, entry, starts, refusedEver, resent, outOfOrder, stmt, early, doubled

vars == <<run, checked, version, refusals, entry, starts, refusedEver, resent, outOfOrder, stmt, early, doubled>>

Idle == [state |-> "none", kind |-> "", task |-> "", started |-> FALSE]

Init ==
  /\ run = [t \in TaskSet |-> NoRun]
  /\ checked = {}
  /\ version = 0
  /\ refusals = {}
  /\ entry = Idle
  /\ starts = 0
  /\ refusedEver = {}
  /\ resent = FALSE
  /\ outOfOrder = FALSE
  /\ stmt \in [TaskSet -> {"none", "open", "retired", "recorded"}]
  /\ \A t \in TaskSet : (t \in MathTasks) = (stmt[t] # "none")
  /\ early = FALSE
  /\ doubled = FALSE

Pending == {i \in Idx : Tasks[i] \notin checked}
First == IF Pending = {} THEN "" ELSE Tasks[MinOf(Pending)]
Prior(t) == {Tasks[i] : i \in {j \in Idx : j < Pos(t)}}
Prefix == \A t \in checked : Prior(t) \subseteq checked
AtHead(t) == t \in TaskSet /\ t \notin checked /\ Prior(t) \subseteq checked
Free(t) == TaskHold => run[t] \notin {"held", "unheld"} /\ stmt[t] # "open"
Met(t) == After[t] \subseteq checked
Candidates == {i \in Pending : Free(Tasks[i]) /\ Met(Tasks[i])}

Admitted(t) ==
  /\ ~RecordRefusal \/ <<t, version>> \notin refusals
  /\ ~StatementGate \/ (stmt[t] # "open" /\ (stmt[t] # "retired" \/ StatementSuccessor))

Eligible == {i \in Candidates : Admitted(Tasks[i])}

NotReady == [state |-> "not_ready", kind |-> "", task |-> "", started |-> FALSE]
Ready(kind, t) == [state |-> "ready", kind |-> kind, task |-> t, started |-> FALSE]

Offer(t) ==
  IF ~AtHead(t) THEN NotReady
  ELSE IF run[t] = "unheld" THEN Ready("hand", t)
  ELSE IF Free(t) /\ Met(t) /\ Admitted(t)
       THEN Ready(IF StatementGate /\ stmt[t] = "retired" THEN "statement" ELSE "start", t)
       ELSE NotReady

\* Disabling Prerequisites deliberately restores the old first-free policy.
Selection ==
  IF Prerequisites \/ Eligible = {} THEN Offer(First)
  ELSE LET t == Tasks[MinOf(Eligible)] IN
       Ready(IF StatementGate /\ stmt[t] = "retired" THEN "statement" ELSE "start", t)

Allocate ==
  /\ entry.state = "none"
  /\ entry' = Selection
  /\ UNCHANGED <<run, checked, version, refusals, starts, refusedEver, resent, outOfOrder, stmt, early, doubled>>

DriverRefuses(t) == t \in Refused /\ version = 0

Awaiting == entry.state = "ready" /\ ~entry.started
Reservation == Awaiting => AtHead(entry.task) /\ entry.task = First

Start ==
  /\ entry.state = "ready"
  /\ ~entry.started
  /\ (Prerequisites => AtHead(entry.task) /\ entry.task = First)
  /\ entry' = [entry EXCEPT !.started = MarkStarted]
  /\ starts' = starts + 1
  /\ LET t == entry.task IN
     IF entry.kind = "hand" THEN
       /\ run' = [run EXCEPT ![t] = "held"]
       /\ UNCHANGED <<checked, version, refusals, refusedEver, resent, outOfOrder, stmt, early, doubled>>
     ELSE IF entry.kind = "statement" THEN
       /\ stmt' = [stmt EXCEPT ![t] = "open"]
       /\ UNCHANGED <<run, checked, version, refusals, refusedEver, resent, outOfOrder, early, doubled>>
     ELSE
       /\ resent' = (resent \/ <<t, version>> \in refusedEver)
       /\ outOfOrder' = (outOfOrder \/ ~AtHead(t))
       /\ doubled' = (doubled \/ run[t] \in {"held", "unheld"})
       /\ early' = (early \/ stmt[t] \notin {"none", "recorded"})
       /\ UNCHANGED stmt
       /\ IF DriverRefuses(t)
            THEN /\ refusedEver' = refusedEver \cup {<<t, version>>}
                 /\ refusals' = IF RecordRefusal THEN refusals \cup {<<t, version>>} ELSE refusals
                 /\ UNCHANGED run
            ELSE /\ run' = [run EXCEPT ![t] = "held"]
                 /\ refusals' = {r \in refusals : r[1] # t}
                 /\ UNCHANGED refusedEver
       /\ UNCHANGED <<checked, version>>

EndCycle ==
  /\ entry.state # "none"
  /\ entry' = Idle
  /\ starts' = 0
  /\ UNCHANGED <<run, checked, version, refusals, refusedEver, resent, outOfOrder, stmt, early, doubled>>

Complete(t) ==
  /\ ~Awaiting
  /\ AtHead(t)
  /\ run[t] = "held"
  /\ run' = [run EXCEPT ![t] = "none"]
  /\ checked' = checked \cup {t}
  /\ UNCHANGED <<version, refusals, entry, starts, refusedEver, resent, outOfOrder, stmt, early, doubled>>

Exhaust(t) ==
  /\ AtHead(t)
  /\ run[t] = "held"
  /\ run' = [run EXCEPT ![t] = "ended"]
  /\ UNCHANGED <<checked, version, refusals, entry, starts, refusedEver, resent, outOfOrder, stmt, early, doubled>>

GoStale(t) ==
  /\ AtHead(t)
  /\ run[t] = "held"
  /\ run' = [run EXCEPT ![t] = "unheld"]
  /\ UNCHANGED <<checked, version, refusals, entry, starts, refusedEver, resent, outOfOrder, stmt, early, doubled>>

Replan ==
  /\ version = 0
  /\ version' = 1
  /\ entry' = IF entry.state = "none" THEN Idle ELSE NotReady
  /\ UNCHANGED <<run, checked, refusals, starts, refusedEver, resent, outOfOrder, stmt, early, doubled>>

RecordStatement(t) ==
  /\ AtHead(t)
  /\ stmt[t] = "open"
  /\ stmt' = [stmt EXCEPT ![t] = "recorded"]
  /\ UNCHANGED <<run, checked, version, refusals, entry, starts, refusedEver, resent, outOfOrder, early, doubled>>

EndStatement(t) ==
  /\ AtHead(t)
  /\ stmt[t] = "open"
  /\ stmt' = [stmt EXCEPT ![t] = "retired"]
  /\ UNCHANGED <<run, checked, version, refusals, entry, starts, refusedEver, resent, outOfOrder, early, doubled>>

Next ==
  \/ Allocate \/ Start \/ EndCycle \/ Replan
  \/ \E t \in TaskSet : Complete(t) \/ Exhaust(t) \/ GoStale(t) \/ RecordStatement(t) \/ EndStatement(t)

Spec ==
  /\ Init /\ [][Next]_vars
  /\ WF_vars(Allocate) /\ SF_vars(Start) /\ WF_vars(EndCycle) /\ WF_vars(Replan)
  /\ \A t \in TaskSet : SF_vars(Complete(t)) /\ SF_vars(RecordStatement(t))

NoSecondRun == ~doubled
OneStartPerCycle == starts <= 1
NoResend == ~resent
InOrder ==
  /\ ~outOfOrder /\ Prefix
  /\ Reservation
  /\ \A t \in TaskSet : run[t] # NoRun => AtHead(t)
StatementFirst == ~early
AllDone == <>(checked = TaskSet)
WorkRemains ==
  /\ AtHead(First)
  /\ \/ run[First] = "unheld"
     \/ /\ run[First] \notin {"held", "unheld"}
        /\ After[First] \subseteq checked
        /\ stmt[First] \in {"none", "retired", "recorded"}
        /\ <<First, version>> \notin refusals

NoIdleWithWork == [][Allocate /\ WorkRemains => entry'.state = "ready"]_vars
NonstutteringStep == ENABLED <<Next>>_vars
=============================================================================
