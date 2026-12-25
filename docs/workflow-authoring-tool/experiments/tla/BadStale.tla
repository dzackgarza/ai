---- MODULE BadStale ----
EXTENDS Naturals, Sequences, Properties
VARIABLES at, record
Code == << [kind |-> "make", party |-> "author", art |-> "design", next |-> 2], [kind |-> "judge", party |-> "reviewer", art |-> "design", standard |-> "request", next |-> 3], [kind |-> "branch", step |-> 2, value |-> "approve", yes |-> 4, no |-> 1], [kind |-> "make", party |-> "author", art |-> "design", next |-> 5], [kind |-> "deliver", art |-> "design", next |-> 6], [kind |-> "finish"] >>
Given == << [kind |-> "made", party |-> "owner", art |-> "request", version |-> 0] >>
Goals == {"design"}
INSTANCE Workflow WITH MaxRecord <- 9
Done == at = 0
P1 == Done => Sat(record, VerdictCovers("design"), 1)
P2 == Done => \A p \in {"author","reviewer"} : Sat(record, NoSelfJudge(p, "design"), 1)
P3 == Done => Sat(record, Ends, 1)
====
