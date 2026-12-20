---- MODULE Orchestrator ----
EXTENDS OrderedSystem

(* Route and hold observations are inputs to a local decision.
   The only fleet transition system here is the generated OrderedSystem. *)
CONSTANTS States, Presences, Workflows, Reviewers, FactSet, AnswerSet,
          HoldFactSet, HoldAnswerSet, OldRules
ASSUME OldRules \in BOOLEAN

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

VARIABLES fact, answer, hold, reply
readings == <<fact,answer,hold,reply>>
allVars == <<readings,vars>>

DecisionSpec ==
    /\ fact \in FactSet /\ answer \in AnswerSet
    /\ hold \in HoldFactSet /\ reply \in HoldAnswerSet
    /\ st = <<>> /\ done = FALSE
    /\ [][UNCHANGED allVars]_allVars

FleetSpec ==
    /\ Init /\ fact = FALSE /\ answer = FALSE /\ hold = FALSE /\ reply = FALSE
    /\ [][Next /\ UNCHANGED readings]_allVars /\ WF_vars(Round)

NoDeadEnd == Decide(fact, answer) \in Actions
PrerequisitePursued == Decide(fact, answer) = "wait_prerequisite" => fact.taken
ResumeRequiresInput ==
    \A a,i,e,u \in BOOLEAN : CanResume(a,i,e,u) <=> a /\ i /\ ~e /\ ~u
ReceiptRequiresService ==
    \A a,s,h,d,m \in BOOLEAN : Delivery(a,s,h,d,m) <=> a /\ s /\ h /\ d /\ m
HeadMatches ==
    \A h,k \in {"", "T001","T002"}, b,q,l,p \in BOOLEAN :
        Authorized(h,k,b,q,l,p) <=> h # "" /\ h = k /\ ~b /\ ~q /\ ~l /\ ~p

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
    "gate" \in DOMAIN fact =>
        LET f == fact
            a == answer
        IN /\ Decide(f, a) = "recover"
           /\ Decide(f, [a EXCEPT !.pause = TRUE]) = "wait_pause"
           /\ Decide(f, [a EXCEPT !.owner = "source-authority"]) = "wait_prerequisite"
           /\ Decide([f EXCEPT !.job = TRUE], a) = "wait_prerequisite"
           /\ Decide([f EXCEPT !.gate = <<"research-plan", "prepare-statement-review">>], a) = "wait_prerequisite"
           /\ Decide([f EXCEPT !.presence = "busy"], a) = "wait_writer"
           /\ Decide([f EXCEPT !.presence = "absent"], a) = "wait_prerequisite"
           /\ Decide([f EXCEPT !.refused = TRUE], a) = "wait_prerequisite"

====
