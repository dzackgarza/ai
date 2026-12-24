------------------------------ MODULE DeadHold ------------------------------
EXTENDS Naturals

CONSTANTS SuppressedDisk, ExhaustionOnly, Bound, Faults

VARIABLES low, repair, repairAge, lane, laneAge, faults, turn

vars == <<low, repair, repairAge, lane, laneAge, faults, turn>>

RepairStates == {"none", "moving", "blocked"}
LaneStates == {"moving", "blocked", "exhausted", "done"}

Init ==
  /\ low = TRUE
  /\ repair \in RepairStates
  /\ repairAge = 0
  /\ lane \in LaneStates \ {"done"}
  /\ laneAge = 0
  /\ faults = Faults
  /\ turn = 0

StartRepair ==
  /\ low
  /\ \/ repair = "none"
     \/ ~SuppressedDisk /\ repair = "blocked" /\ repairAge = Bound

Supersedes ==
  \/ lane = "exhausted"
  \/ ~ExhaustionOnly /\ lane = "blocked" /\ laneAge = Bound

Older(age, held) == IF held /\ age < Bound THEN age + 1 ELSE age

Cycle ==
  /\ turn' = 1 - turn
  /\ repair' = IF StartRepair THEN "moving" ELSE repair
  /\ repairAge' = IF StartRepair THEN 0 ELSE Older(repairAge, repair = "blocked")
  /\ laneAge' = Older(laneAge, lane = "blocked")
  /\ UNCHANGED <<low, lane, faults>>

Reassign ==
  /\ Supersedes
  /\ lane' = "moving"
  /\ laneAge' = 0
  /\ UNCHANGED <<low, repair, repairAge, faults, turn>>

RepairWork ==
  /\ repair = "moving"
  /\ \/ /\ low' = FALSE
        /\ repair' = "none"
        /\ UNCHANGED faults
     \/ /\ faults > 0
        /\ faults' = faults - 1
        /\ repair' = "blocked"
        /\ UNCHANGED low
  /\ repairAge' = 0
  /\ UNCHANGED <<lane, laneAge, turn>>

LaneWork ==
  /\ lane = "moving"
  /\ ~low
  /\ \/ /\ lane' = "done"
        /\ UNCHANGED faults
     \/ /\ faults > 0
        /\ faults' = faults - 1
        /\ lane' \in {"blocked", "exhausted"}
  /\ laneAge' = 0
  /\ UNCHANGED <<low, repair, repairAge, turn>>

Next == Cycle \/ Reassign \/ RepairWork \/ LaneWork

Spec == Init /\ [][Next]_vars /\ WF_vars(Cycle) /\ WF_vars(Reassign) /\ WF_vars(RepairWork) /\ WF_vars(LaneWork)

TypeOK ==
  /\ low \in BOOLEAN
  /\ repair \in RepairStates
  /\ repairAge \in 0..Bound
  /\ lane \in LaneStates
  /\ laneAge \in 0..Bound
  /\ faults \in 0..Faults
  /\ turn \in 0..1

CyclesComplete == []<><<Cycle>>_vars
DiskProgress == low ~> ~low
RepairMoves == (repair = "blocked" /\ low) ~> (repair = "moving")
LaneMoves == (lane = "blocked") ~> (lane = "moving")
LaneProgress == (lane = "blocked") ~> (lane = "done")
=============================================================================
