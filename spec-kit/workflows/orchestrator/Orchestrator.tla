---------------------------- MODULE Orchestrator ----------------------------
EXTENDS Naturals, FiniteSets

CONSTANTS Lanes, Chats, Checkouts, WriteKeys,
          KindDomain, StateDomain, HolderDomain,
          RecentDomain, BusyDomain, ReadyDomain, FreeDomain,
          Serialize, OneActionPerCycle, NoStalledAction

Kinds == {"maintenance", "research", "other"}
States == {"paused", "review_pending", "review_running", "review_failed", "review_issued",
           "stalled", "blocked", "failed", "exhausted", "unsettled", "retired_workflow"}
HolderStates == {"none", "idle", "busy", "absent"}
Classes == {"maintenance", "active_writer", "resume_holder", "start_review", "repair_engine",
            "hold", "dependency_wait", "resume_unheld", "restart", "unheld_wait", "planning"}
HolderSends == {"resume_holder", "repair_engine", "hold"}
FreeChatSends == {"start_review", "resume_unheld", "restart", "repair_engine"}
Writers == {"resume_holder", "repair_engine", "hold", "resume_unheld"}
Records == {"maintenance", "active_writer", "dependency_wait", "unheld_wait", "planning"}
Outcomes == {"pending", "sent", "waited", "recorded", "gated"}

ASSUME /\ KindDomain \subseteq Kinds /\ StateDomain \subseteq States /\ HolderDomain \subseteq HolderStates
       /\ RecentDomain \subseteq BOOLEAN /\ BusyDomain \subseteq BOOLEAN
       /\ ReadyDomain \subseteq BOOLEAN /\ FreeDomain \subseteq BOOLEAN
       /\ {Serialize, OneActionPerCycle, NoStalledAction} \subseteq BOOLEAN

Attributes == [kind : KindDomain, state : StateDomain, holder : HolderDomain,
               recent : RecentDomain, projectBusy : BusyDomain, allocReady : ReadyDomain, free : FreeDomain,
               chat : Chats, checkout : Checkouts, writes : WriteKeys \cup {"own"}]

VARIABLES lane, phase, outcome, used, started, answered

vars == <<lane, phase, outcome, used, started, answered>>

Unheld(a) == a.holder \in {"none", "absent"}
Live(a) == a.kind # "maintenance" /\ a.holder # "busy" /\ a.state # "review_running"
Resting(a) == a.state \in {"paused", "review_issued"}
Claimable(a) == a.recent /\ ~a.projectBusy
Ended(a) == a.state \in {"exhausted", "retired_workflow"}
Startable(a) == a.allocReady /\ a.free
Orphan(a) == Unheld(a) /\ (a.state = "stalled" \/ (Resting(a) /\ ~Claimable(a)))
Covered(a) == ~NoStalledAction \/ a.state # "stalled"

Guard(c, a) ==
  CASE c = "maintenance" -> a.kind = "maintenance"
    [] c = "active_writer" -> a.kind # "maintenance" /\ (a.holder = "busy" \/ a.state = "review_running")
    [] c = "resume_holder" -> Live(a) /\ a.holder = "idle"
                              /\ (a.state \in {"review_pending", "review_failed"} \/ (Resting(a) /\ a.kind # "research"))
    [] c = "start_review" -> Live(a) /\ Unheld(a) /\ a.state \in {"review_pending", "review_failed"}
    [] c = "repair_engine" -> Live(a) /\ a.state = "failed"
    [] c = "hold" -> Live(a) /\ a.holder = "idle" /\ Covered(a)
                     /\ (a.state \in {"blocked", "stalled"} \/ (Resting(a) /\ a.kind = "research"))
    [] c = "dependency_wait" -> Live(a) /\ Unheld(a) /\ a.state = "blocked"
    [] c = "resume_unheld" -> Live(a) /\ Unheld(a) /\ Resting(a) /\ Claimable(a)
    [] c = "restart" -> Live(a) /\ Covered(a) /\ (Ended(a) \/ Orphan(a)) /\ Startable(a)
    [] c = "unheld_wait" -> Live(a) /\ Covered(a)
                            /\ ((Ended(a) /\ a.allocReady /\ ~a.free) \/ (Orphan(a) /\ ~Startable(a)))
    [] c = "planning" -> Live(a) /\ (a.state = "unsettled" \/ (Ended(a) /\ ~a.allocReady))

Matches(a) == {c \in Classes : Guard(c, a)}
ClassOf(l) == CHOOSE c \in Matches(lane[l]) : TRUE
Target(l) == lane[l].chat
HeldBy(l) == ClassOf(l) \in HolderSends /\ (ClassOf(l) = "repair_engine" => lane[l].holder = "idle")
ByFreeChat(l) == ClassOf(l) \in FreeChatSends /\ ~HeldBy(l)

Overlap(l, m) == /\ l # m
                 /\ lane[l].checkout = lane[m].checkout
                 /\ lane[l].writes # "own"
                 /\ lane[l].writes = lane[m].writes
Conflict(l, m) == Overlap(l, m) \/ (Serialize /\ l # m /\ lane[l].checkout = lane[m].checkout)
SentWriters == {m \in Lanes : outcome[m] = "sent" /\ ClassOf(m) \in Writers}
WriterFree(l) == ClassOf(l) \notin Writers \/ ~\E m \in SentWriters : Conflict(l, m)
HolderPhaseDone == \A m \in Lanes : HeldBy(m) => outcome[m] # "pending"
Acted == {l \in Lanes : outcome[l] # "pending"}
WithinBudget == ~OneActionPerCycle \/ Acted = {}
Reserved(c) == \E m \in Lanes : lane[m].chat = c /\ lane[m].holder = "busy"
FreeChats == {c \in Chats : c \notin used /\ ~Reserved(c)}

Init ==
  /\ lane \in [Lanes -> Attributes]
  /\ \A l, m \in Lanes : lane[l].holder \in {"idle", "busy"} /\ lane[m].holder \in {"idle", "busy"}
                         /\ lane[l].chat = lane[m].chat => lane[l].holder = lane[m].holder
  /\ phase = "classify"
  /\ outcome = [l \in Lanes |-> "pending"]
  /\ used = {}
  /\ started = FALSE
  /\ answered = [l \in Lanes |-> "none"]

Classify ==
  /\ phase = "classify"
  /\ phase' = "act"
  /\ UNCHANGED <<lane, outcome, used, started, answered>>

Answer(l) ==
  /\ phase = "act" /\ outcome[l] = "pending" /\ ClassOf(l) = "hold" /\ answered[l] = "none"
  /\ \E v \in {"send", "wait"} : answered' = [answered EXCEPT ![l] = v]
  /\ UNCHANGED <<lane, phase, outcome, used, started>>

SendHolder(l) ==
  /\ phase = "act" /\ WithinBudget /\ outcome[l] = "pending" /\ HeldBy(l)
  /\ ClassOf(l) = "hold" => answered[l] # "none"
  /\ IF (ClassOf(l) # "hold" \/ answered[l] = "send") /\ Target(l) \notin used /\ WriterFree(l)
     THEN /\ outcome' = [outcome EXCEPT ![l] = "sent"]
          /\ used' = used \cup {Target(l)}
     ELSE /\ outcome' = [outcome EXCEPT ![l] = "waited"]
          /\ UNCHANGED used
  /\ UNCHANGED <<lane, phase, started, answered>>

SendFree(l) ==
  /\ phase = "act" /\ WithinBudget /\ outcome[l] = "pending" /\ ByFreeChat(l) /\ HolderPhaseDone
  /\ IF WriterFree(l) /\ (ClassOf(l) = "restart" => ~started) /\ FreeChats # {}
     THEN \E c \in FreeChats :
            /\ outcome' = [outcome EXCEPT ![l] = "sent"]
            /\ used' = used \cup {c}
            /\ started' = (started \/ ClassOf(l) = "restart")
     ELSE /\ outcome' = [outcome EXCEPT ![l] = "waited"]
          /\ UNCHANGED <<used, started>>
  /\ UNCHANGED <<lane, phase, answered>>

Record(l) ==
  /\ phase = "act" /\ WithinBudget /\ outcome[l] = "pending" /\ ClassOf(l) \in Records
  /\ outcome' = [outcome EXCEPT ![l] = IF ClassOf(l) \in {"maintenance", "planning"} THEN "gated" ELSE "recorded"]
  /\ UNCHANGED <<lane, phase, used, started, answered>>

Finish ==
  /\ phase = "act" /\ Acted = Lanes
  /\ phase' = "done"
  /\ UNCHANGED <<lane, outcome, used, started, answered>>

Next ==
  \/ Classify \/ Finish
  \/ \E l \in Lanes : Answer(l) \/ SendHolder(l) \/ SendFree(l) \/ Record(l)

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

LaneClassified == \A l \in Lanes : Cardinality(Matches(lane[l])) = 1

TypeOK ==
  /\ phase \in {"classify", "act", "done"}
  /\ outcome \in [Lanes -> Outcomes]
  /\ used \subseteq Chats
  /\ started \in BOOLEAN
  /\ answered \in [Lanes -> {"none", "send", "wait"}]

OneMessagePerChat ==
  \A l, m \in Lanes : l # m /\ outcome[l] = "sent" /\ outcome[m] = "sent" /\ HeldBy(l) /\ HeldBy(m)
    => Target(l) # Target(m)

NoBusySend == \A l \in Lanes : outcome[l] = "sent" /\ HeldBy(l) => lane[l].holder = "idle"

NoConflictingWriters ==
  \A l, m \in Lanes : outcome[l] = "sent" /\ outcome[m] = "sent"
    /\ ClassOf(l) \in Writers /\ ClassOf(m) \in Writers => ~Overlap(l, m)

NoStartWhenFull == \A l \in Lanes : outcome[l] = "sent" /\ ClassOf(l) = "restart" => lane[l].free

HoldSendsOnlyOnAnswer == \A l \in Lanes : outcome[l] = "sent" /\ ClassOf(l) = "hold" => answered[l] = "send"

Eligible(l) ==
  /\ HeldBy(l)
  /\ ClassOf(l) = "hold" => answered[l] = "send"
  /\ ~\E m \in Lanes : m # l /\ outcome[m] = "sent" /\ HeldBy(m) /\ Target(m) = Target(l)
  /\ ClassOf(l) \in Writers => ~\E m \in SentWriters : Overlap(l, m)

EveryEligibleHolderSent == phase = "done" => \A l \in Lanes : Eligible(l) => outcome[l] = "sent"

EveryDueLaneActed == \A l \in Lanes : <>(outcome[l] # "pending")

CycleEnds == <>(phase = "done")
=============================================================================
