#!/usr/bin/env python3
"""Cut the fixed Lean statements of one task into units for the open agents: one record for each statement.

    open_units_cut.py specs/FEATURE/records/MILESTONE.md TASK [--fields FILE] [--limit N] [--write]

Run it at the root of a built checkout. The statements are the Lean blocks of the task's section `### Write` and
the statements that its bullets give as code, `name : statement`. A section without a Lean block has its statements
in the feature's interface.md, under the headings that name the task.

Each statement gets its own file, because two agents cannot write one file at the same time. Definitions that the
section gives in full need no agent: those that rest on no open statement go into FILE/Basic.lean, which this program
writes, and the others stand in the file of the statement that they rest on. A unit's prerequisites are the units
whose declarations its text uses, as Lean reports them, or whose names its hints give.

Without --write nothing changes, and the result is printed. A statement is left out, with the reason, when

- Lean does not accept it on the current main with the current pins, for example because it names a declaration
  that is neither on main nor in a record of the feature;
- it is on main already, or a unit that is still open has it. So a section can be cut again after it got more statements;
- its value is a choice: a definition without a body whose type can have two different values. The program never
  makes that choice. It is made in the section, or in the fields, and then the statement is cut;
- it uses a statement that is left out.

The fields are TOML: `folder` (for a section whose file has the units of another one), `imports`, `open`, `universe`, `variable`, `attributes` (the local attributes that stand before
the statements, as in `attribute [local instance] name`), `namespace`, `agent`, `budget`, `about` (the text of
the module), `noncomputable` (the names of the definitions that the section puts into a noncomputable section), and
the tables `says` (the sentence for a statement), `hints`, `body` and `leave` (the reason why the program leaves out a
statement that it could cut), each by name. The table `reads`
has, for the names that start with a key, what the section's abbreviations stand for, such as
`value = { E = "rankedIntegers" }` where the section says "write `E` for it". What the fields do not give is read from the text of the section.
"""

import argparse
import json
import re
import subprocess
import sys
import textwrap
import tomllib
from dataclasses import dataclass, field
from itertools import pairwise
from pathlib import Path

from open_units_check import FENCE, read_units, wanted_text

GAP = "-- to prove"
HAS_RECORD = "This statement has a record already,"
ON_MAIN = "This statement is on main already, in"
KEYWORD = r"(?:theorem|lemma|def|abbrev|structure|class|inductive|instance)"
MODIFIER = r"(?:@\[[^\]]*\]\s*|noncomputable\s+|protected\s+|private\s+)*"
START = re.compile(rf"^(?:{MODIFIER}{KEYWORD}\b|/--)", re.MULTILINE)
HEAD = re.compile(rf"(?:/--.*?-/\s*)?{MODIFIER}({KEYWORD})\b[ \t]*(?:([^\s:({{\[⦃]+))?", re.DOTALL)
OPEN_FIELD = re.compile(r":=[ \t]*_[ \t]*(--[^\n]*)?$", re.MULTILINE)
ASK = """
open Lean Meta Elab Command in
run_cmd do
  let env ← getEnv
  let own := env.constants.map₂
  let mut lines : Std.HashMap Name Nat := {}
  for (n, _) in own.toList do
    if let some r ← findDeclarationRanges? n then lines := lines.insert n r.range.pos.line
  let direct (i : ConstantInfo) : Array Name :=
    i.type.getUsedConstants ++ ((i.value? (allowOpaque := true)).map (·.getUsedConstants)).getD #[]
  for (n, info) in own.toList do
    let some line := lines[n]? | continue
    let mut seen : NameSet := {}
    let mut left := direct info
    let mut used : Array Nat := #[]
    let mut modules : Array Name := #[]
    while !left.isEmpty do
      let m := left.back!
      left := left.pop
      if seen.contains m then continue
      seen := seen.insert m
      if let some i := own.find? m then
        match lines[m]? with
        | some l => if l != line then used := used.push l else left := left ++ direct i
        | none => left := left ++ direct i
      else if let some i := env.getModuleIdxFor? m then
        let name := env.header.moduleNames[i]!
        if (`LeanCategories).isPrefixOf name && !modules.contains name then modules := modules.push name
    let kind ← liftTermElabM do
      if ← isProp info.type then return "statement"
      forallTelescopeReducing info.type fun _ body => do
        if body.isSort then return "choice"
        let one ← try synthInstance? (← mkAppM ``Subsingleton #[body]) catch _ => return "choice"
        return if one.isSome then "unique" else "choice"
    let same := env.constants.map₁.fold (init := none) fun found m i =>
      if found.isNone && !m.isInternal && i.type == info.type && i.levelParams.length == info.levelParams.length &&
          (env.getModuleIdxFor? m).any (fun k => (`LeanCategories).isPrefixOf env.header.moduleNames[k]!) then some m else found
    let out := Json.mkObj [("line", line), ("name", n.toString), ("kind", kind), ("used", toJson used),
      ("modules", toJson (modules.map (·.toString))), ("same", toJson (same.map (·.toString)))]
    IO.println s!"CUT {out.compress}"
"""


@dataclass
class Declaration:
    text: str
    name: str
    kind: str
    open: bool
    hint: str = ""
    reason: str = ""
    facts: dict = field(default_factory=dict)
    rests: set[str] = field(default_factory=set)

    @property
    def key(self) -> str:
        return self.name or "instance " + " ".join(self.text.partition("instance")[2].partition(" := ")[0].split())


def lean(command: list[str], text: str | None = None) -> tuple[int, str]:
    got = subprocess.run(command, input=text, text=True, check=False, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    return got.returncode, got.stdout


def task_section(record: str, task: str) -> str:
    found = re.search(rf"(?ms)^## {task}: .*?(?=^## T\d|\Z)", record)
    return found[0] if found else sys.exit(f"The record has no section {task}.")


def flush(section: str) -> str:
    """The section with the blocks that stand inside a list moved to the left margin."""
    return re.sub(r"(?ms)^(?P<by> +)(`{3,})[\w-]*\n.*?^(?P=by)\2[ \t]*$", lambda m: re.sub(rf"(?m)^{m['by']}", "", m[0]), section)


def plain(section: str) -> str:
    return FENCE.sub("", section)


def declarations(section: str) -> list[Declaration]:
    """The declarations of the blocks and of the bullets, in the order of the text."""
    found: list[tuple[int, str, str]] = []
    for block in FENCE.finditer(section):
        if block[2] != "lean":
            continue
        space, inner = [], []
        for m in re.finditer(r"(?m)^(namespace|end)\b[ \t]*(\S*).*$", block[3]):
            space = [*space, m[2]] if m[1] == "namespace" else space[:-1]
            inner.append((m.start(), ".".join(space)))
        lean_text = re.sub(r"(?m)^(namespace|end)\b.*$", lambda m: " " * len(m[0]), block[3])
        starts = [m.start() for m in START.finditer(lean_text)]
        starts = [s for n, s in enumerate(starts) if not n or not lean_text.startswith("/--", starts[n - 1])]
        for s, e in pairwise([*starts, len(lean_text)]):
            found.append((block.start(3) + s, lean_text[s:e].rstrip(), next((x for at, x in reversed(inner) if at < s), "")))
    held = FENCE.sub(lambda m: "x" * len(m[0]), section)
    for code in re.finditer(r"`([^`]+)`", held):
        text = re.sub(r"\s*\n\s*", " ", code[1])
        first = re.search(r"(?m)^\s*(?:[-*]|\d+\.) $", held[: code.start()].rsplit("\n", 1)[-1])
        if re.match(rf"{MODIFIER}{KEYWORD} \S+.* : .", text):
            found.append((code.start(), text, ""))
        elif re.match(r"[a-z]\w*(?: [({\[].*?[)}\]])* : \S" if first else r"[a-z]\w*_\w+(?: [({\[].*?[)}\]])* : \S", text):
            found.append((code.start(), "theorem " + text, ""))
    result, names = [], set()
    for _, text, space in sorted(found):
        head = HEAD.match(text)
        if head and space and head[2]:
            text = f"{text[: head.start(2)]}{space}.{text[head.start(2) :]}"
        elif head and space:
            for name in [n.removeprefix(space + ".") for n in names if n and n.startswith(space + ".")]:
                text = re.sub(rf"(?<![\w.]){re.escape(name)}\b", f"{space}.{name}", text)
        head = HEAD.match(text)
        if not head or (head[2] and head[2] in names):
            continue
        names.add(head[2])
        hint = " ".join(re.findall(r"(?<!/)--[ \t]*(?!to prove$)(.*)", text, re.MULTILINE))
        bare = "\n".join(OPEN_FIELD.sub(f":= by\n{' ' * (len(l) - len(l.lstrip()) + 2)}{GAP}", l) for l in text.split("\n"))
        opened = GAP in bare
        bare = "\n".join(l for l in re.sub(rf"[ \t]*(?<!/)--(?! to prove$)[^\n]*", "", bare, flags=re.MULTILINE).split("\n") if l.strip())
        bare = re.sub(r"(?<=\S)[ \t]{2,}(?=\S)", " ", bare)
        stated = re.sub(r"\b(?:let|have)I?\b[^\n:]*:[^\n]*?:=", "", bare)
        body = re.search(r":=|\bwhere\b|^\s*\|", re.sub(r"\([^()]*\)|\{[^{}]*\}", "", stated), re.MULTILINE)
        if not body and head[1] not in ("structure", "class", "inductive"):
            bare, opened = bare + f" := by\n  {GAP}", True
        result.append(Declaration(bare, head[2] or "", head[1], opened, hint))
    return result


def context(record: str, section: str, fields: dict) -> dict:
    text = plain(section)
    write = text.partition("### Write")[2]
    first = write.split("\n\n**", 1)[0]
    modules = re.findall(r"`((?:Mathlib|LeanCategories)\.[\w.]+)`", first)
    own = re.findall(r"namespace `([\w.]+)`", text)
    before = [p for p in re.split(r"(?m)^(?=## T\d)", record.partition(section)[0]) if re.search(r"namespace `[\w.]+`", p)]
    said = write if own or not before else plain(before[-1]) + write
    space = (own or re.findall(r"namespace `([\w.]+)`", said) or [""])[0]
    names = [n for m in re.findall(r"`open ([^`]+)`", said) for n in m.split()]
    levels = [n for m in re.findall(r"`universe ([^`]+)`", said) for n in m.split()]
    local = re.findall(r"`(attribute \[local [^`]+)`", write)
    return {
        "attributes": fields.get("attributes", [*dict.fromkeys(local)]),
        "namespace": fields.get("namespace") or space or sys.exit("The section names no namespace."),
        "imports": fields.get("imports") or [f for m in dict.fromkeys(modules) if m != space for f in module_of(m)],
        "open": fields.get("open") or " ".join(dict.fromkeys(names)),
        "universe": fields.get("universe") or " ".join(dict.fromkeys(levels)),
        "variable": fields.get("variable", ""),
    }


def module_of(name: str) -> list[str]:
    """The module `name`, or the one that declares it. None when it is not on main: its statements then fail in Lean."""
    if name.startswith("Mathlib.") or Path(name.replace(".", "/") + ".lean").is_file():
        return [name]
    space, _, short = name.rpartition(".")
    return [f.removesuffix(".lean").replace("/", ".") for f in [declared_in(space, short)] if f]


def names(text: str, name: str) -> bool:
    """Whether the text names the statement: in full, or as code by the last part of its name."""
    short = re.escape(name.rpartition(".")[2])
    return bool(re.search(rf"\b{re.escape(name)}\b|`[^`]*(?<![\w.]){short}\b[^`]*`", text))


def sentences(section: str, name: str) -> str:
    """What the section says about the statement `name`."""
    if not name:
        return ""
    name = name.rpartition(".")[2]
    said = []
    for paragraph in re.split(r"\n\s*\n|\n(?=\s*[-*] )", plain(section).partition("### Write")[2].partition("### Accept")[0]):
        for sentence in re.split(r"(?<=[.;:])\s+(?=[A-Z`])", " ".join(paragraph.split())):
            if re.search(rf"`[^`]*\b{re.escape(name)}\b[^`]*`", sentence):
                said.append(sentence.lstrip("-* "))
    return " ".join(said)


def preamble(ctx: dict) -> str:
    lines = [f"universe {ctx['universe']}"] if ctx["universe"] else []
    lines += [f"open {ctx['open']}"] if ctx["open"] else []
    lines += ctx["attributes"]
    lines += [f"variable {ctx['variable']}"] if ctx["variable"] else []
    return "\n\n".join(lines)


def ask(ctx: dict, chosen: list[Declaration]) -> bool:
    """Ask Lean about all statements at once. False when some were left out, and the others must be asked again."""
    text = "\n".join(f"import {m}" for m in ["Lean", *ctx["imports"]])
    text += f"\n\nset_option linter.all false\n\nnamespace {ctx['namespace']}\n\n{preamble(ctx)}\n\n"
    lines = {}
    for d in chosen:
        start = text.count("\n") + 1
        text += d.text.replace(GAP, "sorry") + "\n\n"
        lines.update(dict.fromkeys(range(start, text.count("\n") + 1), d))
    text += f"end {ctx['namespace']}\n{ASK}"
    _, output = lean(["lake", "env", "lean", "--stdin"], text)
    fine = True
    for m in re.finditer(r"^<stdin>:(\d+):\d+: error(?:\([^)]*\))?: (.*?)(?=^<stdin>:|^CUT |\Z)", output, re.MULTILINE | re.DOTALL):
        fine, d = False, lines.get(int(m[1]))
        if d is None:
            sys.exit(f"Lean refuses the text around the statements, on line {m[1]}: {m[2]}")
        said = " ".join(m[2].split())
        d.reason = d.reason or "Lean does not accept the statement: " + said[:300]
    if fine:
        for line in re.findall(r"^CUT (.*)$", output, re.MULTILINE):
            facts = json.loads(line)
            d = lines.get(facts["line"])
            if d and (not d.facts or len(facts["name"]) < len(d.facts["name"])):
                d.facts = {**facts, "used": {lines[n].key for n in facts["used"] if n in lines and lines[n] is not d}}
        for d in chosen:
            if not d.facts:
                sys.exit(f"Lean names no declaration for:\n{d.text}\n{output[-2000:]}")
    return fine


def declared_in(space: str, name: str) -> str:
    """The file on main that declares this name in this namespace."""
    inner, _, short = name.rpartition(".")
    if inner:
        full = rf"{re.escape(space)}\.{re.escape(inner)}"
        for path in lean(["git", "grep", "-lE", rf"^[^-]*\b{KEYWORD.replace('?:', '')} {re.escape(short)}\b", "HEAD", "--", "*.lean"])[1].split():
            text = lean(["git", "show", path])[1]
            if re.search(rf"^namespace {full}\s*$", text, re.MULTILINE) or all(
                    re.search(rf"^namespace {re.escape(n)}\s*$", text, re.MULTILINE) for n in (space, inner)):
                return path.removeprefix("HEAD:")
    got = lean(["git", "grep", "-lE", rf"^[^-]*\b{KEYWORD.replace('?:', '')} {re.escape(name)}\b", "HEAD", "--", "*.lean"])[1]
    for path in got.split():
        text = lean(["git", "show", path])[1]
        if re.search(rf"^namespace {re.escape(space)}\s*$", text, re.MULTILINE):
            return path.removeprefix("HEAD:")
    return ""


def words(text: str) -> str:
    """The Lean text without comments, gaps and line breaks."""
    return " ".join(re.sub(r"/--.*?-/|--[^\n]*", "", text.replace(GAP, ""), flags=re.DOTALL).split())


def judge(ctx: dict, every: list[Declaration], known: dict[str, tuple[str, str]]) -> list[Declaration]:
    """Leave out what cannot be cut, and what rests on it, until nothing more goes."""
    held = [(task, words(text)) for task, text in known.values() if f"\nnamespace {ctx['namespace']}\n" in text]
    for d in (d for d in every if not d.reason):
        has = next((task for task, text in held if f"{words(d.text)} " in text), "")
        if has:
            d.reason = f"{HAS_RECORD} {has}."
            continue
        path = d.name and declared_in(ctx["namespace"], d.name)
        if not path:
            continue
        short, own = d.name.rpartition(".")[2], words(d.text).removesuffix(" := by")
        if words(own.replace(d.name, short, 1)) in words(lean(["git", "show", f"HEAD:{path}"])[1]):
            d.reason = f"{ON_MAIN} {path}."
            continue
        d.reason = f"`{d.name}` is on main already, in {path}, with another text. A unit writes a new file and cannot change it."
        for e in every:
            if e is not d and not e.reason and re.search(rf"\b{re.escape(short)}\b", e.text):
                e.reason = f"It uses `{d.name}`, which is left out."
    while True:
        chosen = [d for d in every if not d.reason]
        if not chosen:
            return []
        if not ask(ctx, chosen):
            for d in every:
                unknown = re.search(r"[Uu]nknown identifier `([\w.]+)`|identifier `([\w.]+)` is unknown", d.reason)
                name = unknown and (unknown[1] or unknown[2])
                if any(e is not d and e.name and name in (e.name, e.name.rpartition(".")[2]) and e.reason for e in every):
                    d.reason = f"It uses `{name}`, which is left out."
            continue
        for d in chosen:
            whole = GAP in d.text and not re.search(rf":= by\n  {GAP}$", d.text)
            if d.facts["same"] and d.facts["kind"] != "choice":
                d.reason = f"This statement is on main already, as `{d.facts['same']}`."
            elif d.open and d.facts["kind"] == "choice" and not whole:
                d.reason = "The section does not give the value, and the type can have more than one."
        gone = {d.key for d in chosen if d.reason}
        if not gone:
            return chosen
        for d in chosen:
            missing = d.facts["used"] & gone
            if missing and not d.reason:
                d.reason = "It uses " + ", ".join(f"`{m}`" for m in sorted(missing)) + ", which is left out."


def camel(key: str) -> str:
    return "".join(w[:1].upper() + w[1:] for w in re.split(r"[_\W]+", key) if w)


def folded(text: str) -> str:
    """The text with no line above the 100 characters of the style check. Lean reads a line break as a space."""
    lines = []
    for line in text.split("\n"):
        indent = " " * (len(line) - len(line.lstrip()) + (0 if line.startswith("/--") else 4))
        while len(line) > 100 and " " in line[len(indent): 100].strip():
            place = line.rindex(" ", 0, 101)
            lines.append(line[:place].rstrip())
            line = indent + line[place + 1 :]
        lines.append(line)
    return "\n".join(lines)


def lean_file(ctx: dict, imports: list[str], about: str, body: list[Declaration], says: dict) -> str:
    text = "module\n\n" + "".join(f"public import {m}\n" for m in imports)
    text += f"\n@[expose] public section\n\n/-!\n{about.partition(chr(10))[0]}\n\n{textwrap.fill(about.partition(chr(10))[2].strip(), 98, break_on_hyphens=False)}\n-/\n\nnamespace {ctx['namespace']}\n\n"
    text += preamble(ctx) + "\n\n" if preamble(ctx) else ""
    for d in body:
        said = says.get(d.key)
        text += (f"/-- {said} -/\n" if said and not d.text.startswith("/--") else "") + d.text + "\n\n"
    return folded(text) + f"end {ctx['namespace']}\n"


def record_text(task: str, title: str, says: str, read: list[str], path: str, text: str, hints: list[str], source: str) -> str:
    module = path.removesuffix(".lean").replace("/", ".")
    return f"""# {task}: {title}

## Result

{says}

## Read

{chr(10).join(read)}

## Write

Create `{path}` with exactly this text. Replace each comment `{GAP}` by a proof. Change nothing else: no name, no statement, no import, no attribute. Auxiliary lemmas are `private` or `have` inside a proof.

```lean
{text}```

## Hints

{chr(10).join(hints)}

## Check

Run at the root of the repository:

```sh
just test-file {path}
lake env lean --stdin <<'EOF'
import Lean
import {module}

open Lean Elab Command in
run_cmd do
  let env ← getEnv
  let some place := env.getModuleIdx? `{module} | throwError "The module is not there."
  for name in env.header.moduleData[place]!.constNames do
    let used ← collectAxioms name
    unless used.all [``propext, ``Classical.choice, ``Quot.sound].contains do
      throwError "{{name}} uses {{used}}"
  logInfo "accepted"
EOF
```

Expected: the first command exits 0, and the file has no warning. The second command exits 0 and prints the single line `accepted`. It refuses every axiom except `propext`, `Classical.choice` and `Quot.sound`, which excludes `sorry` and `native_decide`.

Then stage the file and run `just test-commit`; it exits 0.

## Not in this unit

The other statements of {source}. No import in `LeanCategories/All.lean`: the task {source.split()[1]} adds the module that imports the files of its units.
"""


def next_task(tasks: str) -> int:
    return max(int(n) for n in re.findall(r"(?m)^- \[[ xX]\] T(\d+)", tasks)) + 1


def with_units(tasks: str, owner: str, blocks: list[str], ids: list[str]) -> str:
    """The task list with the units before the task that they belong to, which now waits for them."""
    pieces = re.split(r"(?m)^(?=### Unit \d+: )", tasks)
    at = next(n for n, p in enumerate(pieces) if re.search(rf"(?m)^- \[ \] {owner}\b", p))
    waits = json.loads(re.search(r"prerequisites = (\[.*\])", pieces[at])[1])
    pieces[at] = re.sub(r"prerequisites = \[.*\]", lambda _: "prerequisites = " + json.dumps(waits + ids), pieces[at], count=1)
    pieces[at:at] = blocks
    for n, piece in enumerate(pieces[1:], 1):
        piece = re.sub(r"\A### Unit \d+: ", f"### Unit {n}: ", piece)
        pieces[n] = re.sub(r"(?m)^(    order = )\d+$", rf"\g<1>{n - 1}", piece, count=1)
    return "".join(pieces)


def open_files(feature: str) -> dict[str, tuple[str, str]]:
    """The files of the feature's open units: their task and their text."""
    files = {}
    for unit in read_units(Path()).values():
        if unit.feature == feature and not unit.done:
            for path, text in (wanted_text(Path(unit.record).read_text(), {}) or {}).items():
                files[path] = (unit.task.split("/")[1], text)
    return files


def cut(record: Path, owner: str, fields: dict, limit: int, write: bool) -> dict:
    feature = record.parent.parent
    section = flush(task_section(record.read_text(), owner))
    source, shared = section, ""
    here = "```lean" in section and not re.search(r"The (?:sub)?section \"[^\"]*\" of the interface", section)
    if not here and (feature / "interface.md").is_file():
        parts = re.split(r"(?m)^(?=##+ )", (feature / "interface.md").read_text())
        shared = "\n### Write\n" + "\n".join(p for p in parts if f"({owner})" in p.split("\n", 1)[0] or f" {owner})" in p.split("\n", 1)[0])
        source += shared
    target = next((p for p in re.findall(r"[\w/]+\.lean", re.search(r"(?m)^Paths: (.*)$", section)[1]) if not p.endswith("All.lean")), "")
    folder, ctx = fields.get("folder") or target.removesuffix(".lean"), context(record.read_text(), section, fields)
    known = open_files(feature.name)
    made = {Path(p): t.replace(GAP, "sorry") for p, (_, t) in known.items() if not Path(p).is_file()}
    every = declarations(source)
    for d in every:
        for short, full in (x for k, words in fields.get("reads", {}).items() if d.key.startswith(k) for x in words.items()):
            d.text = re.sub(rf"(?<![\w.]){re.escape(short)}(?!\w)", full, d.text)
        if d.key in fields.get("body", {}):
            body = fields["body"][d.key].strip()
            d.text = re.sub(rf" := by\n  {GAP}$", "", d.text) + (" " if body.startswith(("where", "|")) else " :=\n  " if "\n" in body else " := ") + body
            d.open = GAP in body
        if d.key in fields.get("noncomputable", []):
            d.text = re.sub(rf"(?m)^(?={KEYWORD}\b)", "noncomputable ", d.text, count=1)
        d.reason = fields.get("leave", {}).get(d.key, "")
    before = [p for t in re.findall(r"the file of (T\d+)", plain(section)) for p in known_of(record, t, known)]
    units = {p.removesuffix(".lean").replace("/", ".") for p in known}
    ctx["parts"] = [*dict.fromkeys([p.removesuffix(".lean").replace("/", ".") for p in before if not p.endswith("/Basic.lean")]
        + [m for m in ctx["imports"] if m in units])]
    ctx["fixed"] = [*dict.fromkeys([*(m for m in ctx["imports"] if m not in units), *(p.removesuffix(".lean").replace("/", ".") for p in before if p.endswith("/Basic.lean"))])]
    ctx["imports"] = ctx["fixed"] + ctx["parts"]
    try:
        for path, text in made.items():
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text)
        status, output = lean(["lake", "build", "-q", *ctx["imports"]])
        if status:
            sys.exit(f"The imports of the statements do not build:\n{output[-3000:]}")
        chosen = judge(ctx, every, known)
        return lay_out(record, owner, fields, limit, write, ctx, section, shared, folder, known, every, chosen, made)
    finally:
        for path in made:
            path.unlink(missing_ok=True)


def known_of(record: Path, task: str, known: dict) -> list[str]:
    """The files that the units of another task of this milestone write, and its file of definitions."""
    folder = next((p for p in re.findall(r"[\w/]+\.lean", re.search(r"(?m)^Paths: (.*)$", task_section(record.read_text(), task))[1])), "")
    folder = folder.removesuffix(".lean")
    if Path(folder + ".lean").is_file():
        return [folder + ".lean"]
    parts = [p for p in known if p.startswith(folder + "/")] + [str(p) for p in Path(folder).glob("*.lean")]
    return sorted(set(parts)) or sys.exit(f"{task}, which this task uses, has no file on main and no units. Cut it first.")


def lay_out(record, owner, fields, limit, write, ctx, section, shared, folder, known, every, chosen, made) -> dict:
    feature = record.parent.parent
    by, order = {d.key: d for d in chosen}, {d.key: n for n, d in enumerate(chosen)}
    says = {d.key: fields.get("says", {}).get(d.key, "") for d in every}
    notes = {d.key: " ".join(filter(None, [d.hint, sentences(section, d.name), sentences(shared, d.name), fields.get("hints", {}).get(d.key, "")])) for d in chosen}
    home: dict[str, str] = {}
    task_of = {p.removesuffix(".lean").replace("/", "."): t for p, (t, _) in known.items()}
    for d in chosen:
        for used in d.facts["used"]:
            d.rests |= {used} if by[used].open else by[used].rests
        if d.open:
            named = {o.key for o in chosen[: order[d.key]] if o.name and names(notes[d.key], o.name)}
            d.rests |= {n for n in named if by[n].open}
        home[d.key] = d.key if d.open else (max(d.rests, key=order.get) if d.rests else "Basic")
    late: set[str] = set()
    for d in chosen:
        if home[d.key] == "Basic" and (set(d.facts["modules"]) & set(task_of) or any(home[n] != "Basic" or n in late for n in d.facts["used"])):
            late.add(d.key)
    for d in (by[key] for key in sorted(late, key=order.get, reverse=True)):
        users = [home[u.key] for u in chosen if d.key in u.facts["used"] and home[u.key] in by and by[home[u.key]].open]
        home[d.key] = min(users, key=order.get, default=d.key)
        d.reason = "" if users else "It uses a unit that is not on main, and no statement of this section needs it."
    units = [d for d in chosen if d.open][: limit or None]
    basic = [d for d in chosen if home[d.key] == "Basic"]
    parts = lambda held: [m for m in ctx["parts"] if any(m in d.facts["modules"] for d in held)]
    file = {d.key: camel(d.name or d.facts["name"].rsplit(".", 1)[-1]).removesuffix("Stdin") for d in chosen} | {"Basic": "Basic"}
    module = lambda key: f"{folder}/{file[key]}".replace("/", ".")
    first = next_task((feature / "tasks.md").read_text())
    ids = {d.key: f"T{first + n:03d}" for n, d in enumerate(units)}
    files: dict[str, str] = {}
    about = f"# {fields.get('about') or section.split(chr(10), 1)[0].split(': ', 1)[1]}\n\n"
    if basic:
        files[f"{folder}/Basic.lean"] = lean_file(ctx, ctx["fixed"] + parts(basic), about + "The definitions, without the statements about them.", basic, says)
    records, blocks, title_of = {}, [], {}
    for d in units:
        own = [c for c in chosen if home[c.key] == d.key]
        needs = {n for c in own for n in c.facts["used"] | c.rests if home[n] not in ("Basic", d.key)}
        needs = {home[n] for n in needs}
        if any(n not in ids for n in needs):
            d.reason = "Its prerequisite is not among the units of this cut."
            continue
        imports = ([module("Basic")] if basic else ctx["fixed"]) + parts(own) + [module(n) for n in sorted(needs, key=order.get)]
        path = f"{folder}/{file[d.key]}.lean"
        if Path(path).is_file() and Path(path) not in made:
            d.reason = f"{ON_MAIN} {path}."
            continue
        files[path] = lean_file(ctx, imports, about + (says[d.key] or f"The statement `{d.key}`."), own, says)
        earlier = {task_of[m] for c in own for m in c.facts["modules"] if m in task_of}
        waits = sorted(earlier | {ids[n] for n in needs})
        read = [f"- `{folder}/Basic.lean`: the definitions that the statement uses."] if basic else []
        read += [f"- `{module(n).replace('.', '/')}.lean`: `{n}`, proved by {ids[n]}." for n in sorted(needs, key=order.get)]
        read += [f"- [records/{record.name}](../{record.name}), section {owner}: what the statement is for."]
        title = fields.get("titles", {}).get(d.key) or f"Prove `{d.key}`"
        title_of[d.key] = title
        result = says[d.key] or f"The file `{path}` proves `{d.key}`, a statement of the section {owner} of records/{record.name}."
        hints = [f"- {notes[d.key]}"] if notes[d.key] else []
        hints += ["- If the statement is false, do not change it. Report the values for which it fails, and stop."]
        records[ids[d.key]] = record_text(ids[d.key], title, result, read, path, files[path], hints,
            f"section {owner} of records/{record.name}")
        agent, q = fields.get("agent", "open-standard"), lambda s: json.dumps(s, ensure_ascii=False)
        wanted = re.search(r"(?m)^Requirements: (.*)$", section)[1].split(", ")
        blocks.append(f"""### Unit 0: {ids[d.key]}

Paths: `{path}`
Budget: {fields.get("budget", "1h")}

- [ ] {ids[d.key]} id = "{ids[d.key]}"
    order = 0
    prerequisites = {json.dumps(waits)}
    requirements = {json.dumps([] if wanted == ["none"] else wanted)}
    evidence = {{"pending": "the commit that implements {ids[d.key]} and the passing recipes of its acceptance"}}
    goals = []
    description = {q(f"{title}. Role: formalization. Agent: {agent}. {result} It is part of {owner}. Full text: [records/units/{ids[d.key]}.md](records/units/{ids[d.key]}.md).")}
    acceptance = "just test-file on {Path(path).name} passes, and the check command of the record prints `accepted`."

""")
    trial = {Path(p): t.replace(GAP, "sorry") for p, t in files.items()}
    made.update(trial)
    for path, text in trial.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
    refused = {}
    for path in files:
        status, output = lean(["lake", "build", "-q", path.removesuffix(".lean").replace("/", ".")])
        if status or re.search(rf"^warning: {re.escape(path)}:(?!.*(declaration uses|sorry))", output, re.MULTILINE):
            refused[path] = output[max(output.find("error: "), 0) :][:1500]
    left = {d.key: d.reason for d in every if d.reason}
    if write and not refused:
        target = next(p for p in re.findall(r"[\w/]+\.lean", re.search(r"(?m)^Paths: (.*)$", section)[1]) if not p.endswith("All.lean"))
        write_all(record, owner, files, records, blocks, ids, left, folder, target)
        if basic:
            made.pop(Path(f"{folder}/Basic.lean"))
    return {"units": {ids[d.key]: d.key for d in units if d.key in title_of}, "definitions": [d.key for d in basic],
            "left out": left, "refused files": refused, "files": files if not write else list(files)}


def write_all(record, owner, files, records, blocks, ids, left, folder, target) -> None:
    feature = record.parent.parent
    (feature / "records/units").mkdir(exist_ok=True)
    for task, text in records.items():
        (feature / f"records/units/{task}.md").write_text(text)
    tasks = feature / "tasks.md"
    tasks.write_text(with_units(tasks.read_text(), owner, blocks, list(records)))
    said = f"**Units.** The statements of this section have one record each, in [records/units/](units/): {', '.join(records)}. "
    said += f"Each unit writes one file in `{folder}/`. "
    said += f"`{folder}/Basic.lean` has the definitions. " if f"{folder}/Basic.lean" in files else ""
    own = f"{folder}.lean" if Path(target).is_file() else target
    said += "Where the text above puts a statement of a unit into another file, the file of the unit has it. "
    said += f"The units import `{target}`; what this task adds and what uses a unit goes into `{own}`, which imports the files of the units.\n" if own != target else \
        f"This task writes `{target}`, which imports these files, with the examples and with what stands below.\n"
    left = {k: r for k, r in left.items() if not r.startswith((HAS_RECORD, ON_MAIN))}
    said += "".join(f"\n- `{k}` is not cut: {r}" for k, r in left.items()) + ("\n" if left else "")
    text = record.read_text()
    old = task_section(text, owner)
    new = old.replace("### Accept", said + "\n### Accept", 1)
    if own != target:
        paths = [own, *([] if "LeanCategories/All.lean" in old else ["LeanCategories/All.lean"])]
        new = re.sub(r"(?m)^Paths: .*$", lambda m: ", ".join([m[0], *paths]), new, count=1)
        listed = tasks.read_text()
        at = re.search(rf"(?ms)^Paths: [^\n]*(?=(?:(?!^### Unit ).)*?^- \[ \] {owner}\b)", listed)
        tasks.write_text(listed[: at.end()] + "".join(f", `{p}`" for p in paths) + listed[at.end() :])
    record.write_text(text.replace(old, new))


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("record", type=Path)
    ap.add_argument("task")
    ap.add_argument("--fields", type=Path)
    ap.add_argument("--limit", type=int, default=0, help="cut only the first N open statements")
    ap.add_argument("--write", action="store_true")
    args = ap.parse_args()
    fields = tomllib.loads(args.fields.read_text()) if args.fields else {}
    result = cut(args.record, args.task, fields, args.limit, args.write)
    print(json.dumps(result, ensure_ascii=False, indent=1))
    sys.exit(1 if result["refused files"] else 0)


if __name__ == "__main__":
    main()
