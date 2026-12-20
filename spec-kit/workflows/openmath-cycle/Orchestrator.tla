---- MODULE Orchestrator ----
EXTENDS Naturals, FiniteSets, Sequences, TLC

(* Historical decision and shared-capacity counterexamples. The former
   assignment scheduler below is retained only to replay those fixtures.
   The active repository round is generated in OrderedSystem.tla and
   certified by System.lean and Discharge.lean. *)

CONSTANTS States, Presences, Workflows, Reviewers, FactSet, AnswerSet, HoldFactSet, HoldAnswerSet,
          N, Chats, Holder, Checkout, Writes, Priority, PerCheckout, OldRules

ASSUME Priority \in {"served", "fixed"} /\ PerCheckout \in BOOLEAN /\ OldRules \in BOOLEAN

Lanes == 1..N

Facts == [state : States, presence : Presences, workflow : Workflows,
          fresh : BOOLEAN, ready : BOOLEAN, maintenanceFree : BOOLEAN,
          refused : BOOLEAN, taken : BOOLEAN, projectBusy : BOOLEAN]

Answers == [pause : BOOLEAN, resolved : BOOLEAN, current : BOOLEAN, reviewer : Reviewers]

HeldPaused == [state |-> "paused", presence |-> "idle", workflow |-> "task", fresh |-> TRUE, ready |-> FALSE,
               maintenanceFree |-> FALSE, refused |-> FALSE, taken |-> FALSE, projectBusy |-> FALSE]

UnheldFailed == [state |-> "failed", presence |-> "none", workflow |-> "task", fresh |-> FALSE, ready |-> FALSE,
                 maintenanceFree |-> FALSE, refused |-> FALSE, taken |-> FALSE, projectBusy |-> FALSE]

BlockedUnmet == [state |-> "blocked", presence |-> "none", workflow |-> "task", fresh |-> FALSE, ready |-> FALSE,
                 maintenanceFree |-> FALSE, refused |-> FALSE, taken |-> FALSE, projectBusy |-> FALSE]

FleetFacts == {HeldPaused, UnheldFailed}

Ready == [HeldPaused EXCEPT !.state = "ready", !.presence = "none"]

PrerequisiteFacts == {HeldPaused, BlockedUnmet, Ready}

OneFact == {HeldPaused}

FleetAnswers == {[pause |-> FALSE, resolved |-> FALSE, current |-> TRUE, reviewer |-> "new"]}

ResearchGates == {<<"research-plan", "formalize-statement">>,
                  <<"research-task", "solve-mathematical-task">>,
                  <<"research-task", "execute-task">>,
                  <<"statement-construction", "construct">>}

ResearchFact(g) ==
    [BlockedUnmet EXCEPT !.workflow = "research", !.presence = "idle", !.taken = TRUE]
    @@ [gate |-> g, job |-> FALSE]

ResearchFacts == {ResearchFact(g) : g \in ResearchGates} \cup {HeldPaused}

ResearchAnswers == {a @@ [owner |-> "assigned-researcher"] : a \in FleetAnswers}

OwnWork(f, a) ==
    /\ f.state = "blocked" /\ f.presence = "idle" /\ ~f.refused
    /\ "gate" \in DOMAIN f /\ f.gate \in ResearchGates /\ ~f.job
    /\ ~a.pause /\ ~a.resolved /\ a.owner = "assigned-researcher"

FleetHolder == <<1, 1, 2>>

FleetCheckout == <<"a", "a", "a">>

FleetWrites == <<{"f"}, {"g"}, {"f"}>>

PairHolder == <<1, 1>>

PairCheckout == <<"a", "a">>

PairWrites == <<{"f"}, {"g"}>>

OneHolder == <<1>>

OneCheckout == <<"a">>

OneWrites == <<{"f"}>>

Actions == {"send", "recover", "new", "prerequisite", "start",
            "wait_pause", "wait_review", "wait_writer", "wait_maintenance",
            "wait_allocation", "wait_prerequisite", "wait_start"}

Route(f) == IF f.taken THEN "wait_prerequisite" ELSE "prerequisite"

Review(a) == IF a.reviewer = "new" THEN "new" ELSE "send"

Decide(f, a) ==
    CASE f.state = "ready" -> "start"
      [] f.workflow = "maintenance" /\ f.state \in {"unsettled", "retired_workflow", "exhausted", "failed"} -> Route(f)
      [] f.workflow = "maintenance" /\ f.state = "blocked" /\ f.presence # "busy" ->
            IF a.pause THEN "wait_pause"
            ELSE IF ~a.resolved THEN Route(f)
            ELSE IF ~f.maintenanceFree \/ f.refused THEN "wait_maintenance"
            ELSE IF f.presence = "idle" THEN "recover" ELSE "send"
      [] f.workflow = "maintenance" -> "wait_maintenance"
      [] f.state = "review_running" -> "wait_review"
      [] f.presence = "busy" -> "wait_writer"
      [] f.state = "stuck" -> "recover"
      [] f.state = "blocked" /\ f.refused ->
            IF a.pause THEN "wait_pause"
            ELSE IF a.resolved THEN "wait_allocation" ELSE Route(f)
      [] f.state = "blocked" ->
            IF a.pause THEN "wait_pause"
            ELSE IF ~OldRules /\ OwnWork(f, a) THEN "recover"
            ELSE IF ~a.resolved THEN Route(f)
            ELSE IF f.workflow = "research" /\ f.presence = "idle" THEN "recover" ELSE "send"
      [] f.state \in {"review_pending", "review_failed"} ->
            IF f.presence = "idle" THEN "send" ELSE Review(a)
      [] f.state \in {"paused", "review_issued", "stalled"} /\ f.presence = "idle" ->
            IF f.state = "review_issued" /\ ~OldRules THEN "send"
            ELSE IF f.workflow = "research" \/ f.state = "stalled" THEN "recover" ELSE "send"
      [] f.state \in {"paused", "review_issued", "stalled"} /\ f.workflow = "review" -> Review(a)
      [] f.state \in {"paused", "review_issued", "stalled"} /\ f.presence = "absent" ->
            IF OldRules THEN "none"
            ELSE IF a.current THEN "send" ELSE Route(f)
      [] f.state = "stalled" /\ OldRules -> "none"
      [] f.state \in {"paused", "review_issued", "stalled"} ->
            IF f.fresh /\ ~f.projectBusy THEN "send" ELSE "wait_allocation"
      [] f.state = "failed" -> "send"
      [] f.state = "unsettled" -> Route(f)
      [] f.state \in {"retired_workflow", "exhausted"} ->
            IF f.ready THEN "wait_start"
            ELSE IF OldRules /\ f.state = "exhausted" THEN "none"
            ELSE Route(f)
      [] OTHER -> "none"

ResearchHolds == [state : {"blocked"}, maintenance : {FALSE}, job : {FALSE}, unchanged : {FALSE},
                  limited : BOOLEAN, noAgent : BOOLEAN, conflict : BOOLEAN, repeated : BOOLEAN,
                  retestTaken : {FALSE}, research : {TRUE}]

ResearchHold(h) == "research" \in DOMAIN h /\ h.research

HoldFacts == ResearchHolds \cup [state : {"blocked", "stalled", "paused"}, maintenance : BOOLEAN, job : BOOLEAN,
              unchanged : BOOLEAN, limited : BOOLEAN, noAgent : BOOLEAN, conflict : BOOLEAN,
              repeated : BOOLEAN, retestTaken : BOOLEAN]

HoldAnswers == [achieved : {"changed-source", "relevant-check", "exact-obstacle", "status-only", "none"},
                obstacle : {"construction", "premise", "review", "tool", "job", "pause", "capacity"},
                job : {"pending", "failed", "succeeded"}, available : BOOLEAN, prepare : BOOLEAN,
                fits : BOOLEAN, requiredFits : BOOLEAN]

OneHoldFact == {[state |-> "stalled", maintenance |-> FALSE, job |-> FALSE, unchanged |-> FALSE, limited |-> FALSE,
                 noAgent |-> FALSE, conflict |-> FALSE, repeated |-> FALSE, retestTaken |-> FALSE]}

AvailableHold == {h \in ResearchHolds : ~h.limited /\ ~h.noAgent /\ ~h.conflict /\ ~h.repeated}

OneHoldAnswer == {[achieved |-> "status-only", obstacle |-> "pause", job |-> "pending", available |-> FALSE,
                   prepare |-> FALSE, fits |-> TRUE, requiredFits |-> FALSE]}

AvailableReply == {[a EXCEPT !.available = TRUE] : a \in OneHoldAnswer}

HoldActions == {"send", "prepare", "unchanged", "reject", "wait_pause", "wait_dependency",
                "wait_space", "wait_quota", "wait_agents", "wait_writer"}

Cause(a) == IF a.achieved \in {"changed-source", "relevant-check"} THEN "partial"
            ELSE IF a.achieved = "exact-obstacle" THEN a.obstacle ELSE "status"

Released(h, a) == Cause(a) = "job" /\ h.job /\ a.job = "succeeded"

DecideHold(h, a) ==
    CASE h.unchanged -> "unchanged"
      [] Cause(a) = "pause" -> "wait_pause"
      [] Cause(a) = "job" /\ ~Released(h, a) -> "wait_dependency"
      [] Cause(a) = "tool" -> IF h.maintenance /\ a.prepare THEN "prepare" ELSE "wait_dependency"
      [] ResearchHold(h) /\ Cause(a) \notin {"partial", "status"} -> "wait_dependency"
      [] h.state = "blocked" /\ ~Released(h, a) /\ ~a.available -> "wait_dependency"
      [] ~a.fits -> IF a.requiredFits THEN "reject" ELSE "wait_space"
      [] h.limited -> "wait_quota"
      [] h.noAgent -> "wait_agents"
      [] Cause(a) = "capacity" -> "reject"
      [] h.conflict -> "wait_writer"
      [] h.repeated -> "wait_dependency"
      [] h.maintenance /\ h.retestTaken -> "wait_dependency"
      [] OTHER -> "send"

VARIABLES fact, answer, phase, chatOf, order, missed, hold, reply

vars == <<fact, answer, phase, chatOf, order, missed, hold, reply>>

Pick(l) == IF fact[l].presence = "idle" /\ Decide(fact[l], answer[l]) # "prerequisite" THEN "holder" ELSE "idle"

Busy == {chatOf[l] : l \in {m \in Lanes : phase[m] = "busy"}}

Due(l) == phase[l] = "due" /\ Decide(fact[l], answer[l]) \in {"send", "recover", "prerequisite", "start", "new"}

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

Candidates(l, used) ==
    LET action == Decide(fact[l], answer[l])
        free == Free(l, used)
    IN IF action = "new" \/ (action = "prerequisite" /\ free = {})
       THEN {Cardinality(Chats) + l} ELSE free

RECURSIVE Assign(_, _, _, _, _, _)
Assign(S, used, taken, held, sent, budget) ==
    IF S = {} \/ budget.limited THEN {}
    ELSE LET l == First(S)
             rest == S \ {l}
             free == Candidates(l, used \cup held)
             live == free \cap budget.live
             pool == IF live # {} THEN live ELSE free
             spare == pool \ UNION {Claim(m) : m \in rest}
             chat == Least(IF spare # {} THEN spare ELSE pool)
         IN IF free = {} \/ Conflict(l, taken, sent)
            THEN Assign(rest, used, taken \cup {l}, held \cup Claim(l), sent, budget)
            ELSE IF live = {} /\ Cardinality(used \ budget.live) >= budget.room
            THEN Assign(rest, used, taken, held, sent, budget)
            ELSE {<<l, chat>>} \cup Assign(rest, used \cup {chat}, taken \cup {l}, held, sent \cup {l}, budget)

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
    /\ hold \in HoldFactSet
    /\ reply \in HoldAnswerSet

AtCeiling == [live |-> Chats, room |-> 0, limited |-> FALSE]

Cycle ==
    \E due \in {{l \in Lanes : Due(l)}} :
    \E pairs \in {Assign(due, {}, {}, {}, {}, AtCeiling)} :
    \E served \in {{p[1] : p \in {q \in pairs : ~OwnWork(fact[q[1]], answer[q[1]]) \/ DecideHold(hold, reply) = "send"}}} :
    \E used \in {{p[2] : p \in pairs}} :
       /\ phase' = [l \in Lanes |-> IF l \in served THEN "busy" ELSE phase[l]]
       /\ chatOf' = [l \in Lanes |-> IF l \in served THEN CHOOSE c \in used : <<l, c>> \in pairs ELSE chatOf[l]]
       /\ order' = IF Priority = "served" THEN Without(order, served) \o Ordered(served) ELSE order
       /\ missed' = {l \in due \ served :
                        LET older == {m \in due \ served : Key(m) < Key(l)}
                            claimed == UNION {Claim(m) : m \in older}
                        IN Free(l, used \cup claimed) # {} /\ ~Overlap(l, Writers \cup served \cup older)}
       /\ UNCHANGED <<fact, answer, hold, reply>>

Return(l) ==
    /\ phase[l] = "busy"
    /\ phase' = [phase EXCEPT ![l] = "due"]
    /\ chatOf' = [chatOf EXCEPT ![l] = 0]
    /\ UNCHANGED <<fact, answer, order, missed, hold, reply>>

Next == Cycle \/ \E l \in Lanes : Return(l)

Spec == Init /\ [][Next]_vars /\ WF_vars(Cycle) /\ \A l \in Lanes : WF_vars(Return(l))

DecisionSpec == Init /\ [][UNCHANGED vars]_vars

NoDeadEnd == \A l \in Lanes : Decide(fact[l], answer[l]) \in Actions

PrerequisitePursued ==
    \A l \in Lanes : Decide(fact[l], answer[l]) = "wait_prerequisite" => fact[l].taken

OneSendPerChat == \A l, m \in Lanes : l # m /\ phase[l] = "busy" /\ phase[m] = "busy" => chatOf[l] # chatOf[m]

NoConflictingWriters ==
    \A l, m \in Lanes : l # m /\ phase[l] = "busy" /\ phase[m] = "busy" /\ Checkout[l] = Checkout[m]
        => Writes[l] \cap Writes[m] = {}

SameCycle == missed = {}

CapacitySafe ==
    \A b \in [live : SUBSET Chats, room : 0..N, limited : BOOLEAN] :
        LET due == {l \in Lanes : Due(l)}
            pairs == Assign(due, {}, {}, {}, {}, b)
            used == {p[2] : p \in pairs}
        IN /\ Cardinality(used \ b.live) <= b.room
           /\ Cardinality(used) = Cardinality(pairs)
           /\ IF b.limited THEN pairs = {}
              ELSE \A l \in due :
                  LET older == {m \in due : Key(m) < Key(l)}
                      prior == {p[2] : p \in {q \in pairs : q[1] \in older}}
                      claimed == UNION {Claim(m) : m \in older}
                      free == Candidates(l, prior \cup claimed)
                      live == free \cap b.live
                      later == UNION {Claim(m) : m \in due \ (older \cup {l})}
                      spare == (IF live # {} THEN live ELSE free) \ later
                      sent == {p[2] : p \in {q \in pairs : q[1] = l}}
                  IN /\ sent \subseteq free
                     /\ (live # {} => sent \subseteq live)
                     /\ (spare # {} => sent \subseteq spare)
                     /\ (sent # {} => ~Overlap(l, Writers \cup ({p[1] : p \in pairs} \ {l})))
                     /\ (~Overlap(l, Writers \cup older) /\ free # {} /\
                         (live # {} \/ Cardinality(prior \ b.live) < b.room) => sent # {})

HoldNoDeadEnd == DecideHold(hold, reply) \in HoldActions

SendOnlyWhenAdmitted ==
    DecideHold(hold, reply) = "send" =>
        /\ reply.fits /\ ~hold.limited /\ ~hold.noAgent /\ ~hold.conflict /\ ~hold.repeated
        /\ Cause(reply) \notin {"pause", "tool", "capacity"}
        /\ (hold.state = "blocked" => reply.available \/ Released(hold, reply))
        /\ (ResearchHold(hold) => reply.available /\ Cause(reply) \in {"partial", "status"})

ResearchAdmitted ==
    ResearchHold(hold) =>
        (DecideHold(hold, reply) = "send" <=>
            /\ reply.available /\ reply.fits /\ Cause(reply) \in {"partial", "status"}
            /\ ~hold.limited /\ ~hold.noAgent /\ ~hold.conflict /\ ~hold.repeated)

PauseKept == Cause(reply) = "pause" /\ ~hold.unchanged => DecideHold(hold, reply) = "wait_pause"

ResearchRouting ==
    \A g \in ResearchGates, a \in ResearchAnswers :
        LET f == ResearchFact(g)
        IN /\ Decide(f, a) = "recover"
           /\ Decide(f, [a EXCEPT !.pause = TRUE]) = "wait_pause"
           /\ Decide(f, [a EXCEPT !.owner = "source-authority"]) = "wait_prerequisite"
           /\ Decide([f EXCEPT !.job = TRUE], a) = "wait_prerequisite"
           /\ Decide([f EXCEPT !.gate = <<"research-plan", "prepare-statement-review">>], a) = "wait_prerequisite"
           /\ Decide([f EXCEPT !.presence = "busy"], a) = "wait_writer"
           /\ Decide([f EXCEPT !.presence = "absent"], a) = "wait_prerequisite"
           /\ Decide([f EXCEPT !.refused = TRUE], a) = "wait_prerequisite"

NoSilentDeadlock == ENABLED <<Next>>_vars

ResearchReturnsToHolder ==
    \A l \in Lanes :
        (OwnWork(fact[l], answer[l]) /\ phase[l] = "due")
            ~> (phase[l] = "busy" /\ chatOf[l] = Holder[l])

EveryDueLaneServed == \A l \in Lanes : Due(l) ~> phase[l] = "busy"
====
