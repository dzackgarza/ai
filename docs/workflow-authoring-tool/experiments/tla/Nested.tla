---- MODULE Nested ----
EXTENDS Naturals
CONSTANTS M, N
VARIABLES pc, m, n, owed
v == <<pc, m, n, owed>>
Init == pc = "write" /\ m = 0 /\ n = 0 /\ owed = FALSE
Next == \/ pc = "write" /\ pc' = "judge" /\ owed' = TRUE /\ UNCHANGED <<m, n>>
        \/ pc = "judge" /\ pc' = "ok" /\ owed' = FALSE /\ n' = 0 /\ m' = m
        \/ pc = "judge" /\ m' = m /\ owed' = owed /\ IF n + 1 < N THEN n' = n + 1 /\ pc' = "write" ELSE n' = 0 /\ pc' = "stop"
        \/ pc = "ok" /\ pc' = "deliver" /\ UNCHANGED <<m, n, owed>>
        \/ pc = "ok" /\ m + 1 < M /\ m' = m + 1 /\ pc' = "write" /\ UNCHANGED <<n, owed>>
Spec == Init /\ [][Next]_v
NoStale == pc = "deliver" => ~owed
====
