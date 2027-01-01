import Wire

/-!
The queue of the review host. The service review-queue runs it as agent-reviewer, with no person and no
session. The register holds the whole state: a request is due until it has both reviews, so a restart of
the host neither loses nor repeats a reading. An author can only file a request, and the program that
reads one request chooses the readers.
-/

namespace OpenMath.ReviewQueue

open Lean Wire

def reviews : Nat := 2
def parallel : Nat := 2
def longest : Nat := 6 * 3600

/-- Seconds between a reading that failed and the next one: a spent quota comes back, a missing
    revision may not. -/
def delay (tries : Nat) : Nat := if tries == 0 then 0 else min (60 * 2 ^ min (tries - 1) 10) longest

theorem delay_bounded (tries : Nat) : delay tries ≤ longest := by
  unfold delay
  split
  · exact Nat.zero_le _
  · exact Nat.min_le_right _ _

/-- A request as the queue reads it. work holds the repository, the phase, the runs and the unit. A
    research request names a frozen candidate. -/
structure Request where
  number : Nat
  work : String
  frozen : Bool
  deriving Repr, DecidableEq

/-- A filed result of a reading. One without a reviewer says that the reading had no answer. -/
structure Review where
  request : Nat
  answered : Bool
  filed : Nat
  deriving Repr, DecidableEq

structure Register where
  requests : List Request := []
  results : List Review := []
  deriving Repr

/-- A later request for the same work. A research request names a frozen candidate, so none replaces it. -/
def replaces (new old : Request) : Bool := new.number > old.number && !old.frozen && new.work == old.work

/-- How often this process started a reading of a request, and when it did so last. -/
abbrev Tried := List (Nat × Nat × Nat)

def Tried.of (tried : Tried) (number : Nat) : Nat × Nat := (tried.lookup number).getD (0, 0)

/-- The requests that need a reading now. -/
def due (after : Nat) (register : Register) (tried : Tried) (now : Nat) : List Nat :=
  let requests := register.requests.filter (·.number > after)
  (requests.filter fun entry =>
    let results := register.results.filter (·.request == entry.number)
    let failed := (results.filter (!·.answered)).map (·.filed)
    let (count, last) := tried.of entry.number
    (results.filter (·.answered)).length < reviews && !requests.any (replaces · entry)
      && now ≥ failed.foldl max last + delay (max count failed.length)).map (·.number)

/-- The readings that a turn starts: the due requests that are not being read, as far as places are free. -/
def starts (running : List Nat) (wanted : List Nat) : List Nat :=
  (wanted.filter (!running.contains ·)).take (parallel - running.length)

/-- At most two readings run at the same time. -/
theorem starts_bounded (running wanted : List Nat) :
    (starts running wanted).length ≤ parallel - running.length := List.length_take_le ..

/-- A request with both reviews is not read again, whatever this process remembers and whatever the
    time is. So a restart repeats no reading. -/
theorem answered_is_not_due (after : Nat) (register : Register) (tried : Tried) (now number : Nat)
    (both : reviews ≤ ((register.results.filter (·.request == number)).filter (·.answered)).length) :
    number ∉ due after register tried now := by
  intro member
  simp only [due, List.mem_map, List.mem_filter] at member
  obtain ⟨found, ⟨_, holds⟩, equal⟩ := member
  subst equal
  simp only [Bool.and_eq_true, decide_eq_true_eq] at holds
  exact absurd both (Nat.not_le.mpr holds.1.1)

def tried (state : Tried) (number now : Nat) : Tried :=
  (number, (state.of number).1 + 1, now) :: state.filter (·.1 != number)

/-- One look at the register: the readings to start, and what the process then remembers. -/
def turn (after : Nat) (register : Register) (state : Tried) (running : List Nat) (now : Nat) : List Nat × Tried :=
  let chosen := starts running (due after register state now)
  (chosen, chosen.foldl (fun kept number => tried kept number now) state)

/-- Seconds since 1970 of a time that the clerk wrote, such as 2026-12-31T17:12:57Z. -/
def seconds (stamp : String) : Option Nat := do
  let [day, clock] := stamp.splitOn "T" | none
  let [y, m, d] ← (day.splitOn "-").mapM (·.toNat?) | none
  let [h, min, s] ← (((clock.splitOn "Z").headD "").splitOn ":").mapM (·.toNat?) | none
  if y < 1970 || m < 1 || 12 < m || d < 1 then none
  let years := if m ≤ 2 then y - 1 else y
  let era := years / 400
  let ofEra := years - era * 400
  let ofYear := (153 * (if m > 2 then m - 3 else m + 9) + 2) / 5 + d - 1
  let ofEraDays := ofEra * 365 + ofEra / 4 - ofEra / 100 + ofYear
  return (era * 146097 + ofEraDays - 719468) * 86400 + h * 3600 + min * 60 + s

/-- Whether a request gives a reader anything: the facts of its commits, or files. A request with neither is never
    read, so it takes no place in the queue. -/
def given (entry : Json) : Bool :=
  get entry "facts" != .null || !(entries (get (get entry "subject") "files")).isEmpty

/-- The entry of the register as the queue reads it. -/
def Register.read (register : Register) (entry : Json) : Register :=
  let number := (get entry "number").getNat?.toOption.getD 0
  if get entry "form" == .str "request" && given entry then
    let subject := get entry "subject"
    let work := (Json.arr (["repository", "phase", "runs", "unit"].map (get subject ·)).toArray).compress
    { register with requests := register.requests ++ [⟨number, work, truthy (get subject "policies")⟩] }
  else if get entry "form" == .str "review" then
    { register with results := register.results ++ [⟨(get entry "request").getNat?.toOption.getD 0,
        truthy (get entry "reviewer"), ((seconds (text (get entry "filed")))).getD 0⟩] }
  else register

abbrev Reading := IO.Process.Child { stdin := .null, stdout := .inherit, stderr := .inherit }

def say (line : String) : IO Unit := do
  IO.println line
  (← IO.getStdout).flush

def clock : IO Nat := do
  let out ← IO.Process.output { cmd := "/usr/bin/date", args := #["-u", "+%s"] }
  return out.stdout.trimAscii.toString.toNat?.getD 0

def padded (number : Nat) : String :=
  let digits := toString number
  String.ofList (List.replicate (6 - digits.length) '0') ++ digits

/-- The clerk renames each finished entry into place and never changes it. -/
partial def load (entries : System.FilePath) (count : Nat) (register : Register) : IO (Nat × Register) := do
  let path := entries / (padded (count + 1) ++ ".json")
  if !(← path.pathExists) then return (count, register)
  load entries (count + 1) (register.read (← IO.ofExcept (Json.parse (← IO.FS.readFile path))))

/-- Where the service reads, and the program that reads one request. -/
structure Service where
  entries : System.FilePath
  after : Nat
  reader : String

structure State where
  count : Nat := 0
  register : Register := {}
  tried : Tried := []
  running : List (Nat × Reading) := []

/-- One look at the register: the ended readings leave, and the due ones start. -/
def step (service : Service) (state : State) (now : Nat) : IO State := do
  let mut running := []
  for (number, child) in state.running do
    match ← child.tryWait with
    | some status => say s!"The reading of request {number} ended with status {status}."
    | none => running := running ++ [(number, child)]
  let (count, register) ← load service.entries state.count state.register
  let (chosen, tried) := turn service.after register state.tried (running.map (·.1)) now
  for number in chosen do
    let child ← IO.Process.spawn { cmd := service.reader, args := #[toString number], stdin := .null }
    running := running ++ [(number, child)]
    say s!"The reading of request {number} started."
  return { count, register, tried, running }

partial def serve (service : Service) (state : State) : IO Unit := do
  let next ← step service state (← clock)
  IO.sleep 5000
  serve service next

def main : List String → IO UInt32
  | [] => do
    let after := (← IO.FS.readFile "/usr/local/lib/clerk/review-queue.after").trimAscii.toString.toNat?.getD 0
    serve { entries := "/var/lib/clerk/entries", after, reader := "/usr/local/bin/review-request" } {}
    return 0
  | ["due"] => do
    let after := (← IO.FS.readFile "/usr/local/lib/clerk/review-queue.after").trimAscii.toString.toNat?.getD 0
    let (_, register) ← load "/var/lib/clerk/entries" 0 {}
    IO.println (toJson (due after register [] (← clock))).compress
    return 0
  | _ => do
    IO.eprintln "usage: flow review-queue | flow review-queue due"
    return 2

end OpenMath.ReviewQueue
