#!/usr/bin/env python3
"""Check finished units of open agents and commit the ones that pass, without a model.

The Lean planner supplies a committed unit, its declared paths, the fixed source templates,
its outstanding prerequisites and the commit receipt. This adapter works on GitHub branches
and runs the repository's build and review tools in a disposable checkout.

    open_units_check.py check TASK...           test each branch on the current commit
    open_units_check.py land --gate COMMAND TASK...
                                                also commit each one that passes
    open_units_check.py confirm --base COMMIT
                                                compare the commits since COMMIT with the reviewed ones

A unit passes when all of these hold:

- the branch changes only the files declared by the unit;
- the file is the text of the record, with proofs in its gaps, and what is added beside
  the gaps is a private theorem;
- no added line has `sorry`, an axiom, or another construct that avoids the kernel or runs
  a program while Lean reads the file;
- the plan's execution checks succeed, and `just test-commit` passes;
- the compiled module uses no axiom beyond the three of Lean's library.

Nothing that the writer says is read: a report of an agent about its own work is a claim.

`land` also needs, for each unit, an accepting review of the same commit by a model that did not
write it, and none that refuses it. It takes no word of the caller for this: it reads the answers of
the reviewers on the branch `unit-records`, each with the lines of the change that it read, where openmath_units.py puts them from the reviewers' own
chats. This proves what the branch says, and not that a chat said it. Whoever may push to the
repository can write to that branch, and to main as well, because all agents publish from one
account; openmath_units.py reports a unit on main that it did not land.

It tests the units again, because main has moved since the first check, and runs
the gate on the result. A unit that fails is left out with its output, and the others go
on. `land` commits and does not push: the tests run what an agent wrote, so the caller
keeps the right to push outside of them, and runs `confirm` there first. The results are JSON on standard output:
{TASK: {"status": ..., "output": ..., "sha": ...}}.
"""

import argparse
import json
import os
import re
import shlex
import subprocess
import sys
import tempfile
import time
from dataclasses import dataclass, field
from pathlib import Path

FLOW = Path(os.environ.get("SPECKIT_FLOW_BIN", Path(__file__).resolve().parents[1] / "spec-kit/workflows/formal/.lake/build/bin/flow"))
RECORDS = "origin/unit-records"
UNRECORDED = "an unrecorded agent"
ANEW = "written anew from the record"
MAIN_FAILS = "main fails"
AVOIDS_KERNEL = re.compile(
    r"\b(sorry|admit|axiom|native_decide|unsafe|implemented_by|extern|opaque|csimp|skipKernelTC|run_tac|run_cmd|"
    r"run_meta|by_elab|elab|elab_rules|initialize|builtin_initialize|simproc|dsimproc|IO|sorryAx|ofReduceBool|"
    r"trustCompiler|bv_decide)\b|#eval|\+native\b"
)
AXIOMS = """import Lean
import {module}
open Lean Elab Command
run_cmd do
  let env ← getEnv
  let some module := env.getModuleIdx? `{module} | throwError "The module is not there."
  let mut seen : Std.HashSet Name := {{}}
  let mut left := env.header.moduleData[module]!.constNames
  let mut found : Array Name := #[]
  while !left.isEmpty do
    let name := left.back!
    left := left.pop
    if seen.contains name then continue
    seen := seen.insert name
    if let some info := env.find? name then
      if info.isAxiom && !([``propext, ``Classical.choice, ``Quot.sound].contains name) then found := found.push name
      left := left ++ info.type.getUsedConstants
      if let some value := info.value? (allowOpaque := true) then left := left ++ value.getUsedConstants
      if let .inductInfo type := info then left := left ++ type.ctors.toArray
  unless found.isEmpty do throwError "The module uses these axioms: {{found}}"
"""
COMMAND = re.compile(
    r"^[ \t]*(@\[|((public|protected|noncomputable|scoped|local|meta)\s+)*"
    r"(theorem|lemma|def|abbrev|structure|class|inductive|example|namespace|section|variable|universe|import)\b)"
    r"|^(open|set_option|end)\b|\b(instance|attribute|notation|infix[lr]?|macro|macro_rules|syntax|declare_syntax_cat)\b"
    r"|\bprivate\s+(?!theorem\b|lemma\b)",
    re.MULTILINE,
)
LEAN_COMMENT = re.compile(r"/-.*?-/|--[^\n]*", re.DOTALL)
OUTPUT_KEPT = 6000


@dataclass(frozen=True)
class Unit:
    task: str
    feature: str
    record: str
    agent: str
    prerequisites: tuple[str, ...]
    paths: tuple[str, ...]
    issue: str
    done: bool
    title: str
    commit: str = ""
    contract: dict = field(default_factory=dict)
    trailers: tuple[str, ...] = ()

    def material(self) -> str:
        return json.dumps(self.contract, ensure_ascii=False, sort_keys=True)


def git(*args: str, check: bool = True, **kw) -> subprocess.CompletedProcess:
    """Run git. It writes a path as the task list has it, also when a letter is not in ASCII."""
    got = subprocess.run(["git", "-c", "core.quotepath=off", *args], capture_output=True, text=True, check=False, **kw)
    if check and got.returncode:
        sys.exit(f"git {' '.join(args)}: {got.stderr.strip()}")
    return got


def read_units(root: Path, revision: str = "HEAD") -> dict[str, Unit]:
    """Use the same committed projection as the installed planner and the landing gate."""
    output = subprocess.check_output(
        [FLOW, "structured", "open-units", "--root", root, "--sha", revision], text=True
    )
    units = {}
    for row in json.loads(output):
        for key in ("paths", "prerequisites", "trailers"):
            row[key] = tuple(row[key])
        unit = Unit(**row)
        units[unit.task] = unit
    return units


def branch(task: str) -> str:
    return f"unit/{task}"


def first_difference(want: str, got: str, gap: str) -> str | None:
    """Where `got` leaves the stated text, except for proofs at the gaps and private theorems."""
    pieces: list[tuple[str, str]] = []
    closed, proof, term = r"\s*(private\s|$)", r"\s*:=", ""
    before = closed
    for paragraph in re.split(r"\n[ \t]*\n", want.strip("\n")):
        parts = paragraph.split(gap)
        for n, part in enumerate(parts):
            part = part.strip("\n") if n == 0 else part.strip()
            opens = n < len(parts) - 1
            starts = term
            if opens:
                starts = proof if re.search(r":=\s*by\s*$", part) else term
                part = re.sub(r"\s*(:=)?\s*\bby\s*$", "", part).rstrip()
            if part:
                pieces.append((part, before))
                before = starts if opens else closed
            elif opens:
                before = starts

    def wrong(added: str, start: str) -> bool:
        bare = LEAN_COMMENT.sub("", added)
        return bool(COMMAND.search(bare)) or not re.match(start, bare)

    reached, seen, todo = (0, 0), set(), [(0, 0)]
    while todo:
        n, at = state = todo.pop()
        if state in seen:
            continue
        seen.add(state)
        reached = max(reached, state)
        if n == len(pieces):
            if not wrong(got[at:], before):
                return None
            continue
        part, start = pieces[n]
        place = got.find(part, at)
        while place >= 0 and not wrong(got[at:place], start):
            todo.append((n + 1, place + len(part)))
            place = got.find(part, place + 1)
    n, at = reached
    if n == len(pieces):
        return f"This is after the end of the stated text:\n{got[at:].strip()[:1500]}"
    place = got.find(pieces[n][0], at)
    if place < 0:
        return f"The stated text is missing or changed:\n{pieces[n][0][:1500]}"
    return f"This is not in the record, and it is not a private theorem:\n{got[at:place].strip()[:1500]}"


def run(command: str) -> tuple[int, str]:
    start = time.monotonic()
    got = subprocess.run(
        ["bash", "-eo", "pipefail", "-c", command], check=False, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        env={**os.environ, "LEAN_ADMISSION_BOUNDARY": "delivery", "LEAN_TEST_TIMEOUT": "900s", "LEAN_COMMIT_BUDGET": "900s"},
    )
    print(f"{time.monotonic() - start:6.0f} s  {shown(command)}", file=sys.stderr, flush=True)
    return got.returncode, got.stdout


def shown(command: str) -> str:
    """The commands without the text that they read; the record has it."""
    return re.sub(r"(<<'EOF').*?\nEOF\b", r"\1 …", command.strip(), flags=re.DOTALL)


def failure(unit: Unit, ref: str) -> str | None:
    """Put the unit's change on the current commit and test it. None when it passes.

    Main keeps its own side of a conflict in a file that `.gitattributes` gives to the merge driver `generated`:
    two units that were written side by side both change such a file, and the commands of the record write it again.
    """
    templates = unit.contract["task"]["brief"]["templates"]
    own = git("diff", "--no-renames", "--name-only", "-z", f"{ref}^", ref).stdout.rstrip("\0").split("\0")
    outside = [p for p in own if p not in unit.paths]
    if outside:
        return "The branch changes undeclared files: " + ", ".join(outside)
    if not own or not own[0]:
        return "The branch changes no file of the unit."
    patch = git("diff", "--binary", f"{ref}^", ref, "--", *own).stdout
    applied = git("-c", "merge.generated.driver=true", "apply", "--3way", "--index", "-", input=patch, check=False)
    if applied.returncode:
        return "The change does not apply to the current main:\n" + applied.stderr
    for item in templates:
        path, want, marker = item["path"], item["content"], item["gap"]
        if path not in own or not Path(path).is_file() or Path(path).is_symlink():
            return f"The branch has no regular file at {path}."
        got = Path(path).read_text()
        if not marker and want != got:
            return f"The file {path} differs from its fixed text."
        if marker and (found := first_difference(want, got, marker)):
            return f"{path} differs from the planned template.\n{found}"
    line = unchecked_line(patch, {t["path"]: t["content"] for t in templates})
    if line:
        return f"An added line avoids the kernel's check or runs a program:\n{line}"
    for command in (shlex.join([str(FLOW), "open-check", unit.task]), "just test-commit"):
        if command == "just test-commit":
            stage_generated(ref, own)
        status, output = run(command)
        if status or re.search(r"declaration uses .?sorry", output):
            return f"$ {shown(command)}\n{output[-OUTPUT_KEPT:]}\nexit status {status}"
    for path in own:
        found = path.endswith(".lean") and Path("lakefile.toml").is_file() and Path(path).is_file() and axiom_failure(path)
        if found:
            return found
    left = git("diff", "--name-only").stdout.split()
    if left:
        return "The checks changed tracked files: " + ", ".join(left)
    return None


def stage_generated(ref: str, own: list[str]) -> None:
    """Stage what the record's commands wrote into generated files, because the commit gate reads only what is staged."""
    written = [p for p in generated(ref) if p in own and Path(p).is_file()]
    if written:
        git("add", "--", *written)


def axiom_failure(path: str) -> str | None:
    """Which axioms the compiled module of `path` uses, beyond those of Lean's library."""
    if not Path(".lake/build/lib/lean", path).with_suffix(".olean").is_file():
        return f"The record's checks did not compile {path}, so nothing shows which axioms it uses."
    with tempfile.TemporaryDirectory() as folder:
        script = Path(folder, "Axioms.lean")
        script.write_text(AXIOMS.format(module=path.removesuffix(".lean").replace("/", ".")))
        status, output = run(f"lake env lean {script}")
    return f"The axioms of {path}:\n{output[-OUTPUT_KEPT:]}" if status else None


def unchecked_line(patch: str, templates: dict[str, str]) -> str | None:
    stated = set()
    lean = False
    for line in patch.splitlines():
        if line.startswith("diff --git "):
            lean = False
        elif not lean and line.startswith("+++ b/"):
            path = line[6:]
            lean = path.endswith(".lean")
            stated = {item.strip() for item in templates.get(path, "").splitlines()}
        elif lean and line.startswith("+") and line[1:].strip() not in stated and AVOIDS_KERNEL.search(line[1:].split("--")[0]):
            return line[1:]
    return None


def clean() -> None:
    git("reset", "-q", "--hard", "HEAD")


def in_order(units: dict[str, Unit], names: list[str]) -> list[Unit]:
    batch = [{"task": name, "prerequisites": units[name].prerequisites} for name in names if name in units]
    if not batch:
        return []
    output = subprocess.check_output(
        [FLOW, "structured", "open-order"], input=json.dumps(batch), text=True
    )
    return [units[name] for name in json.loads(output)]


def commit(unit: Unit, review: dict | None) -> None:
    candidate = git("rev-parse", f"origin/{branch(unit.task)}").stdout.strip()
    message = unit.title + (f" (#{unit.issue})" if unit.issue else "")
    if review:
        message += (
            f"\n\nWritten by {' and '.join(review['writers']) or UNRECORDED}, "
            f"reviewed by {' and '.join(review['reviewers'])}.\n"
            f"Evidence is in {unit.task}.jsonl on unit-records."
        )
    trailers = [*unit.trailers, f"Spec-Kit-Run: {candidate}"]
    if review:
        trailers.extend(f"Spec-Kit-Writer: {model}" for model in review["writers"])
        trailers.extend(f"Spec-Kit-Reviewer: {model}" for model in review["reviewers"])
    message += "\n\n" + "\n".join(trailers) + "\n"
    git("-c", "user.name=github-actions[bot]",
        "-c", "user.email=41898282+github-actions[bot]@users.noreply.github.com",
        "-c", "core.hooksPath=/dev/null", "commit", "-q", "-F", "-", input=message)


def attempt(chosen: list[Unit], reviews: dict | None, before: frozenset[str] = frozenset()) -> tuple[dict, list[Unit]]:
    """Test the units one after another, each on top of those that passed, and commit the ones that pass.

    `before` names the units that this run has already committed.
    """
    results, passed = {}, []
    for unit in chosen:
        here = before | {u.task for u in passed}
        missing = [p for p in unit.prerequisites if f"{unit.task.split('/')[0]}/{p}" not in here]
        ref = f"origin/{branch(unit.task)}"
        if unit.done:
            results[unit.task] = {"status": "done", "output": "The task already has a receipt."}
        elif missing:
            results[unit.task] = {"status": "waits", "output": "Open prerequisites: " + ", ".join(missing)}
        elif git("rev-parse", "-q", "--verify", f"{ref}^", check=False).returncode:
            results[unit.task] = {"status": "failed", "output": f"There is no branch {branch(unit.task)} with a parent."}
        else:
            print(f"--- {unit.task}: {unit.title}", file=sys.stderr, flush=True)
            why = failure(unit, ref)
            if why is None:
                commit(unit, reviews and reviews[unit.task])
                passed.append(unit)
            git("reset", "-q", "--hard", "HEAD")
            results[unit.task] = {"status": "failed" if why else "passed", "output": why or "",
                                  "sha": git("rev-parse", ref).stdout.strip()}
            print(why or "passed", file=sys.stderr, flush=True)
    return results, passed


def land(chosen: list[Unit], reviews: dict, gate: str) -> dict:
    """Commit the units that pass, when the gate passes on the result. When it fails, find out what breaks it."""
    base = git("rev-parse", "HEAD").stdout.strip()

    def refusal() -> str | None:
        status, output = run(gate)
        git("reset", "-q", "--hard", "HEAD")
        return f"$ {gate}\n{output[-OUTPUT_KEPT:]}\nexit status {status}" if status else None

    results, passed = attempt(chosen, reviews)
    if not passed or refusal() is None:
        return results
    git("reset", "-q", "--hard", base)
    why = refusal()
    if why:
        return results | {unit.task: {**results[unit.task], "status": MAIN_FAILS, "output": why} for unit in passed}
    before: frozenset[str] = frozenset()
    for unit in passed:
        base = git("rev-parse", "HEAD").stdout.strip()
        one, good = attempt([unit], reviews, before)
        results |= one
        if good and (why := refusal()):
            git("reset", "-q", "--hard", base)
            results[unit.task].update(status="failed", output=why)
        elif good:
            before |= {unit.task}
    return results


def answer_object(text: str) -> dict:
    """A response consists entirely of one JSON object."""
    try:
        answer = json.loads(text)
    except (TypeError, ValueError):
        return {}
    return answer if isinstance(answer, dict) else {}


def generated(sha: str, git=lambda *args: git(*args).stdout) -> list[str]:
    """The files of the commit that a program writes from the others.

    A person or an agent has nothing to judge in them, because the check of the unit writes them again and
    compares. Their change can be longer than one message to a reviewer. Main says which files these are, in its
    `.gitattributes`, so the commit cannot take a file out of its own review.
    """
    paths = git("diff", "--name-only", "--no-renames", f"{sha}^", sha).split("\n")
    marks = git("check-attr", "--source=origin/main", "linguist-generated", "--", *filter(None, paths))
    return [line.rsplit(": ", 2)[0] for line in marks.splitlines() if line.endswith(": set")]


def reviewed_change(sha: str, git=lambda *args: git(*args).stdout) -> str:
    """What a reviewer reads of a commit: its change without the generated files."""
    left_out = [f":(exclude,top,literal){path}" for path in generated(sha, git)]
    return git("diff", "--no-ext-diff", f"{sha}^", sha, "--", ".", *left_out)


def unread(answer: dict, change: str) -> str | None:
    """Why an acceptance does not show that the change was read: it must quote a changed line of each file."""
    def plain(line: object) -> str:
        return " ".join(str(line).strip().lstrip("+-").split())

    quotes = [plain(one.get("line")) for one in answer.get("read") or [] if isinstance(one, dict) and one.get("means")]
    for part in re.split(r"(?m)^diff --git ", change)[1:]:
        lines = {plain(line) for line in part.splitlines() if line[:1] in "+-" and not line.startswith(("+++ ", "--- "))}
        if not {q for q in quotes if q} & lines:
            return f"The acceptance quotes no changed line of {part.split()[0].removeprefix('a/')}."
    return None


def recorded_review(unit: Unit) -> dict:
    """Who wrote the tip of the unit's branch and what each reviewer answered about it, from the branch of records."""
    sha = git("rev-parse", "-q", "--verify", f"origin/{branch(unit.task)}", check=False).stdout.strip()
    lines = git("show", f"{RECORDS}:{unit.task}.jsonl", check=False).stdout.splitlines()
    events = [json.loads(line) for line in lines]
    change = reviewed_change(sha) if sha else ""
    answers = [(e["model"], answer_object(e["text"]).get(unit.task) or {})
               for e in events if e["what"] == "answer of the reviewer" and e.get("sha") == sha]
    anew = max((n for n, e in enumerate(events) if e["what"] == ANEW), default=0)
    return {"sha": sha, "writers": sorted({w for e in events[anew:] for w in e.get("writers", [])}),
            "reviewers": sorted({m for m, a in answers if a.get("verdict") == "accept" and not unread(a, change)}),
            "refused": sorted({m for m, a in answers if a.get("verdict") == "reject" and a.get("findings")})}


def reviewers_needed(writers: list[str]) -> int:
    """When it is not recorded who wrote a part of the unit, one of two different reviewers is not that writer."""
    return 1 if writers and UNRECORDED not in writers else 2


def review_failure(review: dict) -> str | None:
    if review["refused"]:
        return f"{' and '.join(review['refused'])} refused this commit."
    if len(review["reviewers"]) < reviewers_needed(review["writers"]) or set(review["reviewers"]) & set(review["writers"]):
        return f"{RECORDS} has no review of this commit by a model that did not write the unit."
    return None


def changed_lines(commit: str, git=lambda *args: git(*args).stdout) -> list[str]:
    """Compare every changed line and mode, including files under specs/."""
    lines = []
    path = ""
    in_hunk = False
    binary = False
    for line in git("diff", "--binary", "--unified=0", "--no-renames", "--no-ext-diff", "--full-index", f"{commit}^", commit).splitlines():
        if line.startswith("diff --git "):
            path, in_hunk, binary = line, False, False
        elif line.startswith("@@ "):
            in_hunk = True
        elif line == "GIT binary patch":
            binary = True
        elif binary or (in_hunk and line[:1] in "+-\\") or line.startswith(("new file", "new mode", "old mode", "deleted")):
            lines.append(f"{path}: {line}")
    return lines


def landing_failure(unit: Unit, reviewed: str, landed: str, git=lambda *args: git(*args).stdout) -> str | None:
    if unit.commit != landed:
        return f"The plan has no execution receipt for {unit.task} at {landed}."
    if changed_lines(landed, git) != changed_lines(reviewed, git):
        return f"The commit {landed} changes other lines than the reviewed commit {reviewed}."
    return None


def confirm(units: dict[str, Unit], base: str) -> str | None:
    """Require an exact reviewed change and a unique new receipt for every landing."""
    base = git("rev-parse", "--verify", "--end-of-options", f"{base}^{{commit}}").stdout.strip()
    original = read_units(Path("."), base)
    commits = git("rev-list", "--reverse", f"{base}..HEAD").stdout.split()
    for landed in commits:
        matches = [u for u in units.values() if u.commit == landed]
        if len(matches) != 1 or matches[0].task not in original:
            return f"The commit {landed} belongs to no unique planned unit."
        unit = matches[0]
        prior = original[unit.task]
        if prior.done or prior.contract != unit.contract:
            return f"Unit {unit.task} was already completed or its contract changed."
        review = recorded_review(unit)
        why = review_failure(review) or landing_failure(unit, review["sha"], landed)
        if why:
            return f"{unit.task}: {why}"
    return None


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", choices=["check", "land", "confirm"])
    parser.add_argument("tasks", nargs="*", metavar="TASK", help="NUMBER/TASK, such as 005/T693")
    parser.add_argument("--gate", help="the repository's complete check")
    parser.add_argument("--base", help="the commit of main that the landing started from")
    args = parser.parse_intermixed_args()
    if git("status", "--porcelain", "--untracked-files=no").stdout:
        sys.exit("The checkout has changes; run this in a clean one.")
    units = read_units(Path("."))
    if args.action == "confirm":
        if not args.base:
            parser.error("confirm needs --base")
        sys.exit(confirm(units, args.base))
    results = {t: {"status": "failed", "output": "No unit has this name on main."} for t in args.tasks if t not in units}
    chosen = in_order(units, [t for t in args.tasks if t in units])
    reviews = None
    if args.action == "land":
        if not args.gate:
            parser.error("land needs --gate")
        reviews = {unit.task: recorded_review(unit) for unit in chosen}
        for unit in list(chosen):
            why = review_failure(reviews[unit.task])
            if why and not unit.done:
                results[unit.task] = {"status": "failed", "output": why}
                chosen.remove(unit)
    json.dump(results | (attempt(chosen, None)[0] if reviews is None else land(chosen, reviews, args.gate)), sys.stdout, indent=1)
    print()


if __name__ == "__main__":
    main()
