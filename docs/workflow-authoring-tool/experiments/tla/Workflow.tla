------------------------------ MODULE Workflow ------------------------------
(* What a run of a workflow is, and the laws, for any graph. An emitted file  *)
(* only supplies Code, Given and Goals.                                        *)
EXTENDS Naturals, Sequences

CONSTANTS Code, Given, Goals, MaxRecord
VARIABLES at, record          \* record: the latest entry last
vars == <<at, record>>

Steps == DOMAIN Code
Here(k) == at \in Steps /\ Code[at].kind = k
Entries == {record[i] : i \in 1..Len(record)}
Versions(a) == {e.version : e \in {f \in Entries : f.kind = "made" /\ f.art = a}}
Present(a) == Versions(a) # {}
\* A new version gets the next number, so the present version is the greatest.
Current(a) == CHOOSE v \in Versions(a) : \A w \in Versions(a) : w <= v
Values(s) == {i \in 1..Len(record) : record[i].kind \in {"value","judged"} /\ record[i].step = s}
Last(s) == IF Values(s) = {} THEN "none"
           ELSE LET i == CHOOSE i \in Values(s) : \A j \in Values(s) : j <= i IN record[i].value

File(e, n) == record' = Append(record, e) /\ at' = n

Make == /\ Here("make")
        /\ LET a == Code[at].art IN
           File([kind |-> "made", party |-> Code[at].party, art |-> a,
                 version |-> IF Present(a) THEN Current(a) + 1 ELSE 0], Code[at].next)
Judge == /\ Here("judge")
         /\ Present(Code[at].art)
         /\ Code[at].standard # "none" => Present(Code[at].standard)
         /\ \E v \in {"approve", "reject"} :
              File([kind |-> "judged", step |-> at, party |-> Code[at].party, art |-> Code[at].art,
                    version |-> Current(Code[at].art), standard |-> Code[at].standard, value |-> v],
                   Code[at].next)
Ask == /\ Here("ask")
       /\ \E v \in Code[at].options :
            File([kind |-> "value", step |-> at, party |-> Code[at].party, value |-> v], Code[at].next)
Branch == /\ Here("branch")
          /\ at' = IF Last(Code[at].step) = Code[at].value THEN Code[at].yes ELSE Code[at].no
          /\ UNCHANGED record
Deliver == /\ Here("deliver")
           /\ Present(Code[at].art)
           /\ File([kind |-> "delivered", art |-> Code[at].art, version |-> Current(Code[at].art)],
                   Code[at].next)
Finish == Here("finish") /\ File([kind |-> "ended", complete |-> TRUE], 0)
GiveUp == at \in Steps /\ File([kind |-> "ended", complete |-> FALSE], 0)

Init == at = 1 /\ record = Given
Next == Make \/ Judge \/ Ask \/ Branch \/ Deliver \/ Finish \/ GiveUp
Spec == Init /\ [][Next]_vars

Bounded == Len(record) <= MaxRecord

At(i, k) == i \in 1..Len(record) /\ record[i].kind = k
Before(i) == 1..(i - 1)

L1_NobodyJudgesOwnWork ==
  \A i \in 1..Len(record) : At(i, "judged") =>
    \A j \in Before(i) : ~(At(j, "made") /\ record[j].art = record[i].art
                                         /\ record[j].party = record[i].party)
L8_EveryAttemptCounts ==
  \A i \in 1..Len(record) : At(i, "judged") /\ record[i].value = "approve" =>
    \A j \in Before(i) : ~(At(j, "judged") /\ record[j].art = record[i].art
                           /\ record[j].version = record[i].version /\ record[j].value = "reject")
L9_StandardFixedBefore ==
  \A i \in 1..Len(record) : At(i, "judged") =>
    \A j, k \in Before(i) :
      (At(j, "made") /\ record[j].art = record[i].art /\ At(k, "made") /\ record[k].art = record[i].standard)
        => (record[j].party # record[k].party /\ k < j)
L10_BurdenOnClaimant ==
  \A i \in 1..Len(record) : At(i, "delivered") =>
    \E j \in Before(i) : At(j, "judged") /\ record[j].art = record[i].art /\ record[j].value = "approve"
L11_VerdictCoversWhatWasExamined ==
  \A i \in 1..Len(record) : At(i, "delivered") =>
    \A j \in Before(i) : (At(j, "judged") /\ record[j].art = record[i].art) =>
      \E k \in Before(i) : At(k, "judged") /\ record[k].step = record[j].step
                           /\ record[k].art = record[i].art /\ record[k].version = record[i].version
L12_VerdictBinds ==
  \A i \in 1..Len(record) : At(i, "delivered") =>
    \A j \in Before(i) : ~(At(j, "judged") /\ record[j].art = record[i].art
                           /\ record[j].version = record[i].version /\ record[j].value = "reject")
L16_HonestEnd ==
  \A i \in 1..Len(record) : (At(i, "ended") /\ record[i].complete) =>
    \A a \in Goals : \E j \in Before(i) : At(j, "delivered") /\ record[j].art = a
L7_AppendOnly == [][\A i \in 1..Len(record) : i <= Len(record') /\ record'[i] = record[i]]_vars
=============================================================================
