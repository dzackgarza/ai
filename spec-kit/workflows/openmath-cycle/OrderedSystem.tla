---- MODULE OrderedSystem ----
EXTENDS Naturals, Sequences, FiniteSets, TLC

CONSTANT Fault
Repos == {"A", "B", "C"}
Order == [r \in Repos |-> CASE r = "A" -> <<"T001","T002","T003">>
                             [] r = "B" -> <<"T104","T002">>
                             [] OTHER -> <<"T001">>]
Authorized(head, subject, busy, queued, limited, prior_action) ==
    head # "" /\ subject = head /\ ~busy /\ ~queued /\ ~limited /\ ~prior_action

Delivery(eligible, success, exact_holder, delivered, message) ==
    eligible /\ success /\ exact_holder /\ delivered /\ message

CanResume(assigned, own_input, external, unresolved) ==
    assigned /\ own_input /\ ~external /\ ~unresolved

VARIABLES st, done
vars == <<st,done>>
Due(r,x) == Len(x.accepted) < Len(Order[r])
Current(r,x) == IF Due(r,x) THEN Order[r][Len(x.accepted)+1] ELSE ""
Retired(s) == \A r \in Repos : ~Due(r,s[r]) /\ s[r].phase = "free"
Held == {"claimed","received","consumed","checked","reviewed","published","installed"}
Phases == Held \cup {"free","repair"}
Owners(r) == {<<r,1>>,<<r,2>>}
Empty(r,k) == [accepted |-> <<>>, phase |-> "free", outstanding |-> "",
                 holder |-> {}, failure |-> k, served |-> FALSE, receipt |-> FALSE,
                 epoch |-> 0, ticket |-> 0, verified |-> FALSE]
Init == \E errors \in [Repos -> {"none","unknown","wrong","unavailable","stale","review"}] :
    /\ st = [r \in Repos |-> Empty(r,errors[r])]
    /\ done = FALSE

Choose(r,x) == IF Fault = "skip" /\ r = "A" /\ x.accepted = <<>>
               THEN Order[r][2] ELSE Current(r,x)

Start(r,x) ==
  LET subject == Choose(r,x) IN
  IF Authorized(Current(r,x),subject,FALSE,FALSE,x.failure = "unavailable",FALSE)
     \/ (Fault = "skip" /\ r = "A")
  THEN [x EXCEPT !.phase = "claimed", !.outstanding = subject, !.epoch = @ + 1,
         !.ticket = x.epoch + 1,
         !.holder = IF Fault = "duplicate" THEN Owners(r) ELSE {<<r,1>>}]
  ELSE [x EXCEPT !.phase = "repair", !.outstanding = Current(r,x)]

Send(r,x) ==
  LET eligible == Authorized(Current(r,x),x.outstanding,FALSE,FALSE,FALSE,FALSE)
      exact == x.failure # "wrong"
      stable == x.failure # "stale" /\ x.ticket = x.epoch
      identified == x.failure # "unknown"
      valid == Delivery(eligible,stable,exact,identified,identified)
  IN IF valid \/ Fault = "ghost"
     THEN [x EXCEPT !.phase = "received", !.served = TRUE, !.receipt = valid]
     ELSE [x EXCEPT !.phase = "repair", !.holder = {}, !.epoch = @ + 1]

Complete(x) ==
  [x EXCEPT !.accepted = Append(@, x.outstanding), !.holder = {}, !.phase = "free",
    !.outstanding = "", !.failure = "none", !.served = FALSE, !.receipt = FALSE,
    !.verified = x.phase = "installed"]

One(r,x) ==
  CASE ~Due(r,x) -> x
    [] Fault = "suppress" /\ r = "B" -> x
    [] x.phase = "repair" -> [x EXCEPT !.phase = "free", !.failure = "none",
                                        !.outstanding = "", !.holder = {},
                                        !.served = FALSE, !.receipt = FALSE]
    [] x.phase = "free" -> Start(r,x)
    [] x.phase = "claimed" -> Send(r,x)
    [] x.phase = "received" ->
       IF CanResume(x.holder # {},x.receipt,FALSE,FALSE)
       THEN [x EXCEPT !.phase = "consumed"] ELSE x
    [] x.phase = "consumed" -> IF Fault = "unchecked" THEN Complete(x)
                                ELSE [x EXCEPT !.phase = "checked"]
    [] x.phase = "checked" ->
        IF x.failure = "review"
        THEN [x EXCEPT !.phase = "repair", !.epoch = @ + 1, !.holder = {},
                         !.served = FALSE, !.receipt = FALSE]
        ELSE [x EXCEPT !.phase = "reviewed"]
    [] x.phase = "reviewed" -> [x EXCEPT !.phase = "published"]
    [] x.phase = "published" -> [x EXCEPT !.phase = "installed"]
    [] x.phase = "installed" -> Complete(x)

Round == /\ ~done
         /\ st' = [r \in Repos |-> One(r,st[r])]
         /\ done' = IF Fault = "premature" THEN ~Due("C",st'["C"]) ELSE Retired(st')
Next == Round \/ (done /\ UNCHANGED vars)
Spec == Init /\ [][Next]_vars /\ WF_vars(Round)
HeadOnly == \A r \in Repos :
    LET x == st[r] IN
     /\ x.phase \in Phases
     /\ x.accepted = SubSeq(Order[r],1,Len(x.accepted))
     /\ (x.phase # "free" => x.outstanding = Current(r,x))
     /\ (x.phase = "free" => x.outstanding = "")
     /\ (x.phase \in Held <=> Cardinality(x.holder) = 1)
     /\ x.holder \subseteq Owners(r)
     /\ (x.phase \in Held => x.ticket = x.epoch)
     /\ (x.served => x.receipt)
     /\ (x.accepted # <<>> => x.verified)

NoEarlyExit == done <=> Retired(st)
Nonblocking == done \/ ENABLED <<Round>>_vars
EveryRepository == \A r \in Repos : <> (st[r].accepted = Order[r])
Completes == <>done
====
