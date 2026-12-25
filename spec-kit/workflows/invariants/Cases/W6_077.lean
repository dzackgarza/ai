import Reap

/-!
W6-077: the time that an attempt has used is the time of the job that the attempt names. Another job of the session
gives no time.
-/

open Lean OpenMath.Reap

private def job (id : String) : Json := Json.mkObj [("id", .str id)]

#guard running (some "attempt") [job "watcher", job "attempt"] == some (job "attempt")
#guard running (some "attempt") [job "watcher"] == none
#guard running none [job "watcher"] == none
