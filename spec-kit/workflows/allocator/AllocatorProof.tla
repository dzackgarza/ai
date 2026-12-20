---- MODULE AllocatorProof ----
EXTENDS Allocator, TLAPS

LEMMA SelectionChanges == Selection.state # "none"
  BY SMT DEF Selection, Ready, NotReady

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

THEOREM Admission ==
  StatementSuccessor /\ WorkRemains => Selection.state = "ready"
<1>1. StatementSuccessor /\ WorkRemains => Unheld # {} \/ Eligible # {}
  BY SMT DEF WorkRemains, Eligible, Candidates, Admitted, Free, Met
<1> QED BY <1>1, SMT DEF Selection, Ready

THEOREM IndependentWork ==
  ASSUME StatementSuccessor
  PROVE NoIdleWithWork
<1>1. Allocate /\ WorkRemains => entry'.state = "ready"
  BY Admission DEF Allocate
<1> QED BY <1>1, PTL DEF NoIdleWithWork

THEOREM PersistentWorkOffered ==
  ASSUME StatementSuccessor
  PROVE [][Next]_vars /\ WF_vars(Allocate) /\ WF_vars(EndCycle)
       /\ <>[]WorkRemains => []<>(entry.state = "ready")
<1>1. (entry.state = "none") /\ WorkRemains /\ [Next]_vars =>
       (entry.state = "none")' \/ (entry.state = "ready")'
  BY Admission DEF Next, Allocate, Start, EndCycle, Replan, Complete,
    Exhaust, GoStale, RecordStatement, EndStatement, vars
<1> QED BY <1>1, Recurrence, PTL

====
