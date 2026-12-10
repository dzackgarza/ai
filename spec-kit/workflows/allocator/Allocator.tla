---------------------------- MODULE Allocator ----------------------------
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS FeatureHold, RecordRefusal, MarkStarted

Tasks == <<"T1", "T2", "T3">>
Refused == {"T2"}

Idx == 1..Len(Tasks)
TaskSet == {Tasks[i] : i \in Idx}
Pos(t) == CHOOSE i \in Idx : Tasks[i] = t
MinOf(S) == CHOOSE i \in S : \A j \in S : i <= j
NoRun == "none"
Open == {"held", "unheld", "ended"}

VARIABLES run, checked, version, refusals, entry, starts, refusedEver, resent, outOfOrder

vars == <<run, checked, version, refusals, entry, starts, refusedEver, resent, outOfOrder>>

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

Holders == {t \in TaskSet : run[t] = "held"}
Unheld == {t \in TaskSet : run[t] = "unheld"}
Pending == {i \in Idx : Tasks[i] \notin checked}
Candidates ==
  IF FeatureHold THEN Pending
  ELSE {i \in Pending : run[Tasks[i]] \notin {"held", "unheld"}}

NotReady == [Idle EXCEPT !.state = "not_ready"]
Ready(kind, t) == [state |-> "ready", kind |-> kind, task |-> t, started |-> FALSE]

Allocate ==
  /\ entry.state = "none"
  /\ entry' =
       IF FeatureHold /\ Holders # {} THEN NotReady
       ELSE IF FeatureHold /\ Unheld # {} THEN Ready("hand", Tasks[MinOf({Pos(t) : t \in Unheld})])
       ELSE IF Candidates = {} THEN NotReady
       ELSE LET t == Tasks[MinOf(Candidates)] IN
            IF RecordRefusal /\ <<t, version>> \in refusals THEN NotReady
            ELSE Ready("start", t)
  /\ UNCHANGED <<run, checked, version, refusals, starts, refusedEver, resent, outOfOrder>>

DriverRefuses(t) == t \in Refused /\ version = 0

Start ==
  /\ entry.state = "ready"
  /\ ~entry.started
  /\ entry' = [entry EXCEPT !.started = MarkStarted]
  /\ starts' = starts + 1
  /\ LET t == entry.task IN
     IF entry.kind = "hand" THEN
       /\ run' = [run EXCEPT ![t] = "held"]
       /\ UNCHANGED <<checked, version, refusals, refusedEver, resent, outOfOrder>>
     ELSE
       /\ resent' = (resent \/ <<t, version>> \in refusedEver)
       /\ outOfOrder' = (outOfOrder \/ \E i \in Idx : i < Pos(t) /\ Tasks[i] \notin checked)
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
  /\ UNCHANGED <<run, checked, version, refusals, refusedEver, resent, outOfOrder>>

Complete(t) ==
  /\ run[t] = "held"
  /\ run' = [run EXCEPT ![t] = "none"]
  /\ checked' = checked \cup {t}
  /\ UNCHANGED <<version, refusals, entry, starts, refusedEver, resent, outOfOrder>>

Exhaust(t) ==
  /\ run[t] = "held"
  /\ run' = [run EXCEPT ![t] = "ended"]
  /\ UNCHANGED <<checked, version, refusals, entry, starts, refusedEver, resent, outOfOrder>>

GoStale(t) ==
  /\ run[t] = "held"
  /\ run' = [run EXCEPT ![t] = "unheld"]
  /\ UNCHANGED <<checked, version, refusals, entry, starts, refusedEver, resent, outOfOrder>>

Replan ==
  /\ version = 0
  /\ version' = 1
  /\ UNCHANGED <<run, checked, refusals, entry, starts, refusedEver, resent, outOfOrder>>

Next ==
  \/ Allocate \/ Start \/ EndCycle \/ Replan
  \/ \E t \in TaskSet : Complete(t) \/ Exhaust(t) \/ GoStale(t)

Spec ==
  /\ Init /\ [][Next]_vars
  /\ WF_vars(Allocate) /\ SF_vars(Start) /\ WF_vars(EndCycle) /\ WF_vars(Replan)
  /\ \A t \in TaskSet : SF_vars(Complete(t))

OneOpenRun == Cardinality({t \in TaskSet : run[t] \in {"held", "unheld"}}) <= 1
OneStartPerCycle == starts <= 1
NoResend == ~resent
InOrder == ~outOfOrder
AllDone == <>(checked = TaskSet)
=============================================================================
