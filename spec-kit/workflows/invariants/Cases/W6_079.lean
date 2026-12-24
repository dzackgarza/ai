import Reap

/-!
W6-079: a session with a shell command that cannot be split into words is judged like a session
with an unknown command. It does not end the judgement of the other sessions.
-/

open Lean OpenMath.Wire OpenMath.Reap

private def shell (command : String) : Json :=
  Json.mkObj [("content", Json.arr #[Json.mkObj [("type", "tool"), ("name", "shell"),
    ("state", Json.mkObj [("input", Json.mkObj [("command", command)])])]])]

private def turn (messages : List Json) : Option Json :=
  (watch messages (Json.mkObj []) "s" "idle").toOption.map (·.1)

private def unbalanced : String := "cat <<EOF\nit's done\nEOF"

#guard (words unbalanced).toOption.isNone
#guard (turn [shell unbalanced]).isSome
#guard turn [shell unbalanced] == turn [shell "echo done"]
#guard turn [shell unbalanced, shell "tree"] == turn [shell "tree"]
