#!/usr/bin/env python3
"""Check finished units of open agents and commit the ones that pass, without a model.

A unit is a task whose description says `Agent: open-standard` or `Agent: open-high`,
with the complete statement in specs/FEATURE/records/units/TASK.md. Its finished text is
the one commit of the branch `unit/NUMBER/TASK` of the same repository.

    open_units_check.py check TASK...           test each branch on the current commit
    open_units_check.py land --gate COMMAND TASK...
                                                also commit each one that passes
    open_units_check.py confirm --base COMMIT
                                                compare the commits since COMMIT with the reviewed ones

A unit passes when all of these hold:

- the branch changes only the files under `Paths:` of the unit;
- the file is the text of the record, with proofs in its gaps, and what is added beside
  the gaps is a private theorem;
- no added line has `sorry`, an axiom, or another construct that avoids the kernel or runs
  a program while Lean reads the file;
- every command of the record's `## Check` exits 0, and `just test-commit` passes;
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
import subprocess
import sys
import tempfile
import time
from dataclasses import dataclass, replace
from pathlib import Path

FENCE = re.compile(r"^(`{3,}|~{3,})([\w-]*)\n(.*?)^\1[ \t]*$", re.DOTALL | re.MULTILINE)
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


def git(*args: str, check: bool = True, **kw) -> subprocess.CompletedProcess:
    """Run git. It writes a path as the task list has it, also when a letter is not in ASCII."""
    got = subprocess.run(["git", "-c", "core.quotepath=off", *args], capture_output=True, text=True, check=False, **kw)
    if check and got.returncode:
        sys.exit(f"git {' '.join(args)}: {got.stderr.strip()}")
    return got


def section(record: str, name: str) -> str:
    held = FENCE.sub(lambda m: re.sub(r"[^\n]", "x", m[0]), record)
    start = re.search(rf"^## {name}\s*$", held, re.MULTILINE)
    if not start:
        return ""
    end = re.search(r"^## ", held[start.end():], re.MULTILINE)
    return record[start.end(): start.end() + end.start() if end else len(record)]


def read_units(root: Path) -> dict[str, Unit]:
    """Every unit by `FEATURE-NUMBER/TASK`, with uniquely completed local prerequisites discharged."""
    units = {}
    qualified: dict[str, list[bool]] = {}
    owners: dict[str, str] = {}
    for tasks in sorted(root.glob("specs/*/tasks.md")):
        text, feature = tasks.read_text(), tasks.parent.name
        paths: tuple[str, ...] = ()
        blocks = re.split(r"(?m)^(?=### |- \[[ xX]\] )", text)
        issue = re.search(r"issues/(\d+)", text) or re.search(r"issues/(\d+)", (tasks.parent / "spec.md").read_text())
        checked = {m[1] for m in re.finditer(r"^- \[[xX]\] (T\d+\w*)", text, re.MULTILINE)}
        authority = re.search(r"https://github\.com/([\w.-]+/[\w.-]+)/issues/(\d+)\b", text.partition("\n")[0])
        if authority:
            repo, number = authority.groups()
            owners[feature] = repo
            for mark, task in re.findall(r"^- \[([ xX])\] (T\d+\w*)\b", text, re.MULTILINE):
                qualified.setdefault(f"{repo}#{number}:{task}", []).append(mark.lower() == "x")
        for block in blocks:
            if block.startswith("### "):
                found = re.search(r"^Paths: (.*)$", block, re.MULTILINE)
                named = [p.strip(" `") for p in found[1].split(",")] if found else []
                paths = tuple(p for p in named if p != f"specs/{feature}/tasks.md")
                continue
            head = re.match(r"- \[([ xX])\] (T\d+\w*)", block)
            agent = re.search(r"Agent: (open-standard|open-high)\b", block)
            record = tasks.parent / "records" / "units" / f"{head[2]}.md" if head else None
            if not head or not agent or not record.is_file():
                continue
            wanted = re.search(r"^\s*prerequisites = (\[.*?\])\s*$", block, re.MULTILINE)
            title = record.read_text().split("\n", 1)[0].lstrip("# ").split(": ", 1)[-1].strip()
            key = f"{feature.split('-')[0]}/{head[2]}"
            units[key] = Unit(
                key, feature, str(record.relative_to(root)), agent[1],
                tuple(p for p in json.loads(wanted[1]) if p not in checked) if wanted else (),
                paths, issue[1] if issue else "", head[2] in checked, title,
            )
    return {key: replace(unit, prerequisites=tuple(
        p for p in unit.prerequisites
        if not (unit.feature in owners and p.startswith(owners[unit.feature] + "#")
                and qualified.get(p) == [True]))) for key, unit in units.items()}


def branch(task: str) -> str:
    return f"unit/{task}"


def wanted_text(record: str, before: dict[str, str]) -> dict[str, str] | None:
    """The files that the record states, with its gaps. None when its form is not one of these."""
    write = section(record, "Write")
    pieces = FENCE.split(write)
    prose, blocks = pieces[0::4], pieces[3::4]
    create = re.search(r"Create `([^`]+)` with (?:this content|exactly this text)", prose[0])
    if create:
        return {create[1]: blocks[0]} if len(blocks) == 1 else None
    change = re.search(r"Change `([^`]+)`\.|In `([^`]+)`(?:, section [\w-]+,)? (?:insert|replace)\b", prose[0])
    path = change and (change[1] or change[2])
    if path not in before:
        return None
    text, i = before[path], 0
    while i < len(blocks):
        say, block = prose[i].strip().split("\n\n")[-1], blocks[i]
        after = re.search(r"[Ii]nsert directly after the line `(.*)`:$", say)
        ahead = re.search(r"[Ii]nsert directly before the line `(.*)`, with one empty line between:$", say)
        if after or ahead:
            line = (after or ahead)[1] + "\n"
            if text.count(line) != 1:
                return None
            text = text.replace(line, line + block if after else block.rstrip("\n") + "\n\n" + line)
        elif re.search(r"replace$", say) and i + 1 < len(blocks) and prose[i + 1].strip() == "by":
            places = [m.start() for m in re.finditer(re.escape(block), text)]
            line = re.search(r"line (\d+)", say)
            if not places or (len(places) > 1 and not line):
                return None
            line = int(line[1]) if line else 0
            place = min(places, key=lambda p: abs(text.count("\n", 0, p) + 1 - line))
            text = text[:place] + blocks[i + 1] + text[place + len(block):]
            i += 1
        elif say == "Delete these lines and one empty line after them:":
            if text.count(block + "\n") != 1:
                return None
            text = text.replace(block + "\n", "")
        else:
            return None
        i += 1
    return {path: text}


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


def record_commands(record: str) -> list[str]:
    """The commands of `## Check`: its shell blocks, or the commands of its numbered points."""
    check = section(record, "Check")
    shell = [m[3] for m in FENCE.finditer(check) if m[2] in ("sh", "bash")]
    if shell:
        return shell
    commands = []
    for point in re.split(r"(?m)^(?=\d+\. )", check):
        text = FENCE.sub("", point)
        file = re.search(r"Write the text below to `([^`]+)`", text)
        block = FENCE.search(point)
        if file and block:
            Path(file[1]).parent.mkdir(parents=True, exist_ok=True)
            Path(file[1]).write_text(block[3])
        commands += re.findall(r"`((?:just test-file|python3 -m) [^`]+)`", text)
    return commands


def failure(unit: Unit, ref: str) -> str | None:
    """Put the unit's change on the current commit and test it. None when it passes.

    Main keeps its own side of a conflict in a file that `.gitattributes` gives to the merge driver `generated`:
    two units that were written side by side both change such a file, and the commands of the record write it again.
    """
    record = Path(unit.record).read_text()
    changed = git("diff", "--name-only", f"{ref}^", ref).stdout.split()
    tasks = f"specs/{unit.feature}/tasks.md"
    outside = [p for p in changed if p not in unit.paths and p != tasks]
    if outside:
        return "The branch changes files that are not under `Paths:` of the unit: " + ", ".join(outside)
    own = [p for p in changed if p != tasks]
    if not own:
        return "The branch changes no file of the unit."
    before = {p: Path(p).read_text() for p in own if Path(p).is_file()}
    patch = git("diff", "--binary", f"{ref}^", ref, "--", *own).stdout
    applied = git("-c", "merge.generated.driver=true", "apply", "--3way", "--index", "-", input=patch, check=False)
    if applied.returncode:
        return "The change does not apply to the current main:\n" + applied.stderr
    gap = re.search(r"Replace each comment `([^`]+)`", record)
    marker = gap[1] if gap else "-- to prove"
    want = wanted_text(record, before) or {}
    for path, text in want.items():
        if not Path(path).is_file():
            return f"The branch does not have the file {path}."
        found = first_difference(text, Path(path).read_text(), marker)
        if found:
            return f"{path} differs from the record.\n{found}"
    line = unchecked_line(patch, record)
    if line:
        return f"An added line avoids the kernel's check or runs a program:\n{line}"
    commands = record_commands(record)
    exact = set(want) == set(own) and not any(marker in text for text in want.values())
    if not commands and not exact:
        return "The record has no command under `## Check`, so nothing decides whether the unit is right."
    for command in commands + ["just test-commit"]:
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


def unchecked_line(patch: str, record: str) -> str | None:
    stated = {line.strip() for line in record.splitlines()}
    change = record.partition("\n## Change\n")[2].partition("\n## ")[0]
    named = {word for code in re.findall(r"`([^`\n]+)`", change) for word in AVOIDS_KERNEL.findall(code)}
    lean = False
    for line in patch.splitlines():
        if line.startswith("+++ "):
            lean = line.endswith(".lean")
        elif (
            lean
            and line.startswith("+")
            and line[1:].strip() not in stated
            and set(AVOIDS_KERNEL.findall(line[1:].split("--")[0])) - named
        ):
            return line[1:]
    return None


def clean() -> None:
    git("reset", "-q", "--hard", "HEAD")


def in_order(units: dict[str, Unit], names: list[str]) -> list[Unit]:
    chosen, left = [], [units[n] for n in names if n in units]
    while left:
        waiting = {(u.feature, u.task.split("/")[1]) for u in left}
        ready = [u for u in left if not any((u.feature, p) in waiting for p in u.prerequisites)]
        ready = ready or left
        chosen += ready
        left = [u for u in left if u not in ready]
    return chosen


def commit(unit: Unit, review: dict | None) -> None:
    task = unit.task.split("/")[1]
    message = unit.title
    if review:
        tasks = Path(f"specs/{unit.feature}/tasks.md")
        text, count = re.subn(rf"(?m)^- \[ \] {task}\b", f"- [x] {task}", tasks.read_text())
        if count != 1:
            sys.exit(f"{tasks} has {count} open entries {task}")
        tasks.write_text(text)
        git("add", str(tasks))
        message += (f" (#{unit.issue})" if unit.issue else "") + (
            f"\n\n{task} of specs/{unit.feature}. Written by {' and '.join(review['writers']) or UNRECORDED}, "
            f"reviewed by {' and '.join(review['reviewers'])}.\n"
            f"The record of each attempt and review is {unit.task}.jsonl on the branch unit-records.\n"
            f"Its stated text and the checks of {unit.record}\nwere tested by open_units_check.py.\n"
        )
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
            results[unit.task] = {"status": "done", "output": "The task is already checked."}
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


def last_json(text: str) -> dict:
    """The last fenced JSON object or a message consisting entirely of a JSON object.

    The end of a block in another language looks like the start of one without a language. So each fence is
    tried as a start, because a finished unit with a Lean block in its report was read as not finished."""
    blocks = re.findall(r"(?=```(?:json)?[ \t]*\n(.*?)\n[ \t]*```)", text, re.DOTALL)
    for block in reversed(blocks or [text]):
        try:
            found = json.loads(block)
        except ValueError:
            found = entries(block) if blocks else {}
        if found and isinstance(found, dict):
            return found
    return {}


def entries(block: str) -> dict:
    """The entry of each unit in a block with a forgotten bracket at the end of an entry.

    Two models left one out in a long block, and eight finished reviews were asked for again. Each entry is
    read alone, up to the next one, so that a forgotten bracket changes nothing in what the entry says."""
    found = {}
    parts = re.split(r'"(\d+/T\d+)"\s*:\s*(?=\{)', block)
    for task, text in zip(parts[1::2], parts[2::2]):
        open_ones, end = [], len(text)
        for token in re.finditer(r'"(?:[^"\\]|\\.)*"|[][{}]', text):
            if token[0] in "[{":
                open_ones.append("]" if token[0] == "[" else "}")
            elif token[0] in "]}":
                if open_ones.pop() != token[0]:
                    break
                if not open_ones:
                    end = token.end()
                    break
        try:
            found[task] = json.loads(text[:end].rstrip().rstrip(",") + "".join(reversed(open_ones)))
        except ValueError:
            continue
    return found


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
    answers = [(e["model"], last_json(e["text"]).get(unit.task) or {})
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


def changed_lines(commit: str, tasks: str, git=lambda *args: git(*args).stdout) -> tuple[list[str], list[str]]:
    """The lines that a commit adds and removes, with their files: those of the task list apart."""
    lines: tuple[list[str], list[str]] = ([], [])
    path = ""
    for line in git("diff", "--unified=0", "--no-renames", "--no-ext-diff", "--full-index", f"{commit}^", commit).splitlines():
        if line.startswith("diff --git "):
            path = line
        elif line[:1] in "+-" and not line.startswith(("+++ ", "--- ")) or line.startswith(("new file", "new mode", "deleted", "Binary")):
            lines[path.endswith(f" b/{tasks}")].append(f"{path}: {line}")
    return lines


def landing_failure(unit: Unit, reviewed: str, landed: str, git=lambda *args: git(*args).stdout) -> str | None:
    """Why `landed` is not the reviewed change with the task checked off, and nothing else."""
    tasks, task = f"specs/{unit.feature}/tasks.md", unit.task.split("/")[1]
    if changed_lines(landed, tasks, git)[0] != changed_lines(reviewed, tasks, git)[0]:
        return f"The commit {landed} changes other lines than the reviewed commit {reviewed}."
    marks = [line.split(": ", 1)[1] for line in changed_lines(landed, tasks, git)[1]]
    if len(marks) != 2 or not marks[0].startswith(f"-- [ ] {task}") or marks[1] != marks[0].replace("-- [ ]", "+- [x]", 1):
        return f"The commit {landed} changes more in {tasks} than the mark of {task}."
    return None


def confirm(units: dict[str, Unit], base: str) -> str | None:
    """Compare the new commits with the reviewed ones. The tests ran what agents wrote, so their result is a claim too."""
    commits = git("rev-list", "--reverse", f"{base}..HEAD").stdout.split()
    seen = set()
    for landed in commits:
        subject = git("show", "-s", "--format=%b", landed).stdout
        named = re.search(r"^(T\d+\w*) of specs/(\d+)", subject, re.MULTILINE)
        task = named and f"{named[2]}/{named[1]}"
        if task not in units or task in seen:
            return f"The commit {landed} belongs to no reviewed unit."
        seen.add(task)
        review = recorded_review(units[task])
        why = review_failure(review) or landing_failure(units[task], review["sha"], landed)
        if why:
            return f"{task}: {why}"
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
