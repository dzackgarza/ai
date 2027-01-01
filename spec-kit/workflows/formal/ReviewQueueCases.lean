import ReviewQueue

/-!
The decisions of the review queue on the registers that its Python cases built: a request is read once,
a reading without an answer is repeated after a pause, a later request for the same work replaces an
unread one, a request from before the queue stays unread, and two readings run at most.
-/

namespace OpenMath.ReviewQueue.Cases

open Lean

def start : Nat := 1798675200

def asked (number : Nat) (unit : String) (frozen : Bool := false) : Request := ⟨number, unit, frozen⟩

def answers (request : Nat) : List Review := [⟨request, true, start⟩, ⟨request, true, start⟩]

def unanswered (request : Nat) : Review := ⟨request, false, start⟩

/-- A request is read once. The process that started the reading does not start it again, and a
    process that starts later finds both reviews in the register. -/
theorem each_request_is_read_once_also_after_a_restart :
    turn 0 { requests := [asked 1 "T001"] } [] [] start = ([1], [(1, 1, start)]) ∧
      (turn 0 { requests := [asked 1 "T001"], results := answers 1 } [(1, 1, start)] [] start).1 = [] ∧
      (turn 0 { requests := [asked 1 "T001"] } [(1, 1, start)] [1] start).1 = [] ∧
      (turn 0 { requests := [asked 1 "T001", asked 2 "T002"], results := answers 1 } [] [] start).1 = [2] ∧
      (turn 0 { requests := [asked 1 "T001", asked 2 "T002"], results := answers 1 ++ answers 2 } [] [] start).1 = [] := by
  decide +kernel

/-- A reading that filed no answer is repeated after one minute, then after two, and a restart does
    not shorten the pause. When the quota is back, the request is read and is done. -/
theorem a_reading_without_an_answer_is_repeated_after_a_pause :
    (turn 0 { requests := [asked 1 "T001"], results := [unanswered 1] } [(1, 1, start)] [] (start + 59)).1 = [] ∧
      turn 0 { requests := [asked 1 "T001"], results := [unanswered 1] } [(1, 1, start)] [] (start + 60) =
        ([1], [(1, 2, start + 60)]) ∧
      (turn 0 { requests := [asked 1 "T001"], results := [unanswered 1, unanswered 1] } [(1, 2, start + 60)] []
        (start + 179)).1 = [] ∧
      (turn 0 { requests := [asked 1 "T001"], results := [unanswered 1, unanswered 1] } [(1, 2, start + 60)] []
        (start + 180)).1 = [1] ∧
      (turn 0 { requests := [asked 1 "T001"], results := [unanswered 1, unanswered 1, unanswered 1] } [] []
        (start + 180)).1 = [] ∧
      (turn 0 { requests := [asked 1 "T001"], results := [unanswered 1, unanswered 1, unanswered 1] } [] []
        (start + 86400)).1 = [1] ∧
      (turn 0 { requests := [asked 1 "T001"], results := [unanswered 1, unanswered 1, unanswered 1] ++ answers 1 } [] []
        (start + 2 * 86400)).1 = [] := by
  decide +kernel

def research : List Request := [asked 1 "T001", asked 2 "T001", asked 5 "T002" true, asked 6 "T002" true]

/-- A later request for the same work replaces an unread one. Two research requests for one unit are
    both read, because each names a frozen candidate. -/
theorem a_later_request_for_the_same_work_replaces_an_unread_one :
    (turn 0 { requests := [asked 1 "T001", asked 2 "T001"] } [] [] start).1 = [2] ∧
      (turn 0 { requests := research, results := answers 2 } [] [] start).1 = [5, 6] := by
  decide +kernel

theorem requests_from_before_the_queue_stay_unread :
    (turn 1 { requests := [asked 1 "T001", asked 2 "T002"] } [] [] start).1 = [2] := by decide +kernel

theorem at_most_two_readings_run_at_the_same_time :
    (turn 0 { requests := [asked 1 "T001", asked 2 "T002", asked 3 "T003"] } [] [] start).1 = [1, 2] ∧
      (turn 0 { requests := [asked 1 "T001", asked 2 "T002", asked 3 "T003"] } [(1, 1, start), (2, 1, start)] [1, 2]
        start).1 = [] ∧
      (turn 0 { requests := [asked 1 "T001", asked 2 "T002", asked 3 "T003"] } [(1, 1, start), (2, 1, start)] [2]
        start).1 = [3] := by
  decide +kernel

/-! The times that the clerk writes, read as seconds. -/
#guard seconds "1970-01-01T00:00:00Z" == some 0
#guard seconds "2026-12-31T00:00:00Z" == some start
#guard seconds "2026-12-31T17:12:57Z" == some (start + 17 * 3600 + 12 * 60 + 57)
#guard seconds "2024-02-29T12:00:00Z" == some 1709208000
#guard seconds "yesterday" == none

/-! The entries of the register as the queue reads them. Requests for the same repository, phase, runs
    and unit are the same work. A review without a reviewer is a reading without an answer. -/
def filed : Register := [
  json% {"form": "request", "number": 1, "filed": "2026-12-31T00:00:00Z",
    "facts": {"base": "b", "commits": ["c"], "others": [], "writers": []},
    "subject": {"repository": "o/r", "phase": "contribution", "runs": ["run"], "unit": "T001", "policies": []}},
  json% {"form": "request", "number": 2, "filed": "2026-12-31T00:00:00Z",
    "facts": {"base": "b", "commits": ["c"], "others": [], "writers": []},
    "subject": {"repository": "o/r", "phase": "contribution", "runs": ["run"], "unit": "T001", "policies": []}},
  json% {"form": "request", "number": 3, "filed": "2026-12-31T00:00:00Z",
    "facts": {"base": "b", "commits": ["c"], "others": [], "writers": []},
    "subject": {"repository": "o/r", "phase": "contribution", "runs": ["run"], "unit": "T002", "policies": ["fidelity"]}},
  json% {"form": "review", "number": 4, "request": 2, "filed": "2026-12-31T00:00:00Z", "reviewer": {"model": "one"}},
  json% {"form": "review", "number": 5, "request": 2, "filed": "2026-12-31T00:01:00Z", "unfinished": "No quota."},
  json% {"form": "assignment", "number": 6}].foldl Register.read {}

#guard filed.requests.map (·.number) == [1, 2, 3]

/-! A request that gives a reader neither facts of commits nor files is never read. One with files is. -/
#guard (Register.read {} (json% {"form": "request", "number": 1, "filed": "2026-12-31T00:00:00Z", "facts": null,
  "subject": {"repository": "o/r", "phase": "contribution", "runs": ["run"], "unit": "T001", "policies": [],
    "files": {}}})).requests.isEmpty
#guard ((Register.read {} (json% {"form": "request", "number": 1, "filed": "2026-12-31T00:00:00Z", "facts": null,
  "subject": {"repository": "o/r", "phase": "result", "runs": ["run"], "unit": "T001", "policies": ["fidelity"],
    "files": {"result.md": "d"}}})).requests.map (·.number)) == [1]
#guard (filed.requests.map (·.frozen)) == [false, false, true]
#guard (filed.requests[0]?.map (·.work)) == (filed.requests[1]?.map (·.work))
#guard (filed.requests[1]?.map (·.work)) != (filed.requests[2]?.map (·.work))
#guard filed.results == [⟨2, true, start⟩, ⟨2, false, start + 60⟩]
#guard (turn 0 filed [] [] (start + 60)).1 == [3]
#guard (turn 0 filed [] [] (start + 120)).1 == [2, 3]

#guard padded 7 == "000007" && padded 1056 == "001056"

end OpenMath.ReviewQueue.Cases
