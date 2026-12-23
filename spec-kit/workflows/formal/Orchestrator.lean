import Wire

open Lean

namespace OpenMath.Orchestrator

open Wire

def archived (agents : List Json) : List String :=
  (agents.filter fun agent => truthy (get agent "archived")).map fun agent => text (get agent "chat")

theorem archived_only {agents : List Json} {chat : String} (member : chat ∈ archived agents) :
    ∃ agent ∈ agents, truthy (get agent "archived") = true ∧ text (get agent "chat") = chat := by
  simp only [archived, List.mem_map, List.mem_filter] at member
  obtain ⟨agent, ⟨inside, flag⟩, name⟩ := member
  exact ⟨agent, inside, flag, name⟩

theorem archived_all {agents : List Json} {agent : Json} (inside : agent ∈ agents)
    (flag : truthy (get agent "archived") = true) : text (get agent "chat") ∈ archived agents := by
  simp only [archived, List.mem_map, List.mem_filter]
  exact ⟨agent, ⟨inside, flag⟩, rfl⟩

def provider (args : Array String) : IO String := do
  let out ← IO.Process.output { cmd := "openmath-status", args }
  if out.exitCode != 0 then
    throw (IO.userError s!"openmath-status {" ".intercalate args.toList} exited {out.exitCode}: {out.stderr.trimAscii}")
  return out.stdout

def stop : IO Unit := do
  let chats := archived (rows (← IO.ofExcept (Json.parse (← provider #["vm", "agents", "--json"]))))
  for chat in chats do
    discard <| provider #["stop", chat]
  IO.println (Json.mkObj [("stopped", Json.arr (chats.map Json.str).toArray)]).compress

def main : List String → IO UInt32
  | ["stop"] => do
    try
      stop
      return 0
    catch error =>
      IO.eprintln error
      return 1
  | _ => do
    IO.eprintln "usage: flow orchestrator stop"
    return 2

end OpenMath.Orchestrator
