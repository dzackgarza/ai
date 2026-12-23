---- MODULE AllocatorProof ----
EXTENDS Allocator, TLAPS

LEMMA SelectionChanges == Selection.state # "none"
  BY SMT DEF Selection, Offer, Ready, NotReady

LEMMA IdleState == Idle.state = "none"
  BY SMT DEF Idle

LEMMA CanEnd == ~(entry.state = "none") => ENABLED <<EndCycle>>_vars
  BY IdleState, ExpandENABLED DEF EndCycle, vars

LEMMA CanAllocate == entry.state = "none" => ENABLED <<Allocate>>_vars
  BY SelectionChanges, ExpandENABLED DEF Allocate, vars

THEOREM Nonstuttering == ENABLED <<Next>>_vars
<1>1. <<EndCycle>>_vars => <<Next>>_vars
  BY DEF Next
<1>2. <<Allocate>>_vars => <<Next>>_vars
  BY DEF Next
<1>3. ENABLED <<EndCycle>>_vars => ENABLED <<Next>>_vars
  BY <1>1, ENABLEDrules
<1>4. ENABLED <<Allocate>>_vars => ENABLED <<Next>>_vars
  BY <1>2, ENABLEDrules
<1> QED BY CanEnd, CanAllocate, <1>3, <1>4

THEOREM DeadlockFreedom == []NonstutteringStep
  BY Nonstuttering, PTL DEF NonstutteringStep

THEOREM Recurrence ==
  WF_vars(Allocate) /\ WF_vars(EndCycle) =>
    []<>(entry.state = "none") /\ []<>(~(entry.state = "none"))
<1>1. <<EndCycle>>_vars => (entry.state = "none")'
  BY IdleState DEF EndCycle
<1>2. <<Allocate>>_vars => (~(entry.state = "none"))'
  BY SelectionChanges DEF Allocate
<1> QED BY CanEnd, CanAllocate, <1>1, <1>2, PTL

THEOREM OfferOnlyHead ==
  Prerequisites /\ Selection.state = "ready" =>
  Selection.task = First /\ AtHead(Selection.task)
<1>1. Prerequisites => Selection = Offer(First)
  BY DEF Selection
<1>2. Offer(First).state = "ready" => Offer(First).task = First /\ AtHead(First)
  BY DEF Offer, Ready, NotReady
<1> QED BY <1>1, <1>2

THEOREM AllocateOnlyHead ==
  Prerequisites /\ Allocate /\ entry'.state = "ready" =>
  entry'.task = First /\ AtHead(entry'.task)
  BY OfferOnlyHead DEF Allocate

THEOREM ReservationPreserved ==
  Prerequisites /\ MarkStarted /\ Reservation /\ [Next]_vars => Reservation'
<1>1. Prerequisites /\ Allocate => Reservation'
  BY AllocateOnlyHead DEF Allocate, Reservation, Awaiting, AtHead, First, Pending
<1>2. MarkStarted /\ Start => ~Awaiting'
  BY DEF Start, Awaiting
<1>3. EndCycle \/ Replan => ~Awaiting'
<2>1. EndCycle \/ Replan => entry' = Idle \/ entry' = NotReady
  BY DEF EndCycle, Replan
<2>2. Idle.state # "ready" /\ NotReady.state # "ready"
  BY DEF Idle, NotReady
<2> QED BY <2>1, <2>2 DEF Awaiting
<1>4. \A t \in TaskSet : Complete(t) => ~Awaiting'
  BY DEF Complete, Awaiting
<1>5. Reservation /\ UNCHANGED <<checked, entry>> => Reservation'
  BY DEF Reservation, Awaiting, AtHead, First, Pending
<1> QED BY <1>1, <1>2, <1>3, <1>4, <1>5 DEF Next, vars, Exhaust,
   GoStale, RecordStatement, EndStatement, Reservation

THEOREM ReservationSafety ==
  ASSUME Prerequisites, MarkStarted
  PROVE Init /\ [][Next]_vars => []Reservation
<1>1. Init => Reservation
  BY DEF Init, Idle, Reservation, Awaiting
<1>2. Reservation /\ [Next]_vars => Reservation'
  BY ReservationPreserved
<1> QED BY <1>1, <1>2, PTL

THEOREM StartOnlyHead ==
  Reservation /\ Start => entry.task = First /\ AtHead(entry.task)
  BY DEF Start, Reservation, Awaiting

THEOREM CompleteOnlyHead ==
  \A t \in TaskSet : Complete(t) => AtHead(t)
  BY DEF Complete

LEMMA PrefixStep ==
  \A t \in TaskSet : Prefix /\ Complete(t) => Prefix'
  BY SMT DEF Prefix, Complete, AtHead

THEOREM PrefixPreserved ==
  Prefix /\ [Next]_vars => Prefix'
  BY PrefixStep DEF Next, Allocate, Start, EndCycle, Replan, Exhaust, GoStale,
    RecordStatement, EndStatement, vars, Prefix

THEOREM CompletionInOrder ==
  Init /\ [][Next]_vars => []Prefix
<1>1. Init => Prefix
  BY DEF Init, Prefix
<1> QED BY <1>1, PrefixPreserved, PTL

THEOREM Admission ==
  Prerequisites /\ StatementSuccessor /\ WorkRemains => Selection.state = "ready"
  BY SMT DEF Selection, Offer, Ready, WorkRemains, Admitted, Free, Met

THEOREM HeadWork ==
  ASSUME Prerequisites, StatementSuccessor
  PROVE NoIdleWithWork
<1>1. Allocate /\ WorkRemains => entry'.state = "ready"
  BY Admission DEF Allocate
<1> QED BY <1>1, PTL DEF NoIdleWithWork

THEOREM PersistentWorkOffered ==
  ASSUME Prerequisites, StatementSuccessor
  PROVE [][Next]_vars /\ WF_vars(Allocate) /\ WF_vars(EndCycle)
       /\ <>[]WorkRemains => []<>(entry.state = "ready")
<1>1. (entry.state = "none") /\ WorkRemains /\ [Next]_vars =>
       (entry.state = "none")' \/ (entry.state = "ready")'
  BY Admission, IdleState DEF Next, Allocate, Start, EndCycle, Replan, Complete,
    Exhaust, GoStale, RecordStatement, EndStatement, vars
<1> QED BY <1>1, Recurrence, PTL

====
