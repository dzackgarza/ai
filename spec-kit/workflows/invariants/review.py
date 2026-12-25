"""Check the form of a review table of `specs/051-workflow-invariants/reviews/`.

`review.py decide` checks `decide.tsv` against `Decide.lean`: each function has a row, each cited
invariant exists, and each new property quotes a line of the source. The check does not decide
whether a property is needed: a second agent reads the rows before the table lands, and
`just record-invariants` then enters the new ones in the list.

`review.py driver unnamed` asks for a row only for the functions that no entry about `Driver.lean`
names, and `review.py stage unnamed FIRST LAST` only for those from FIRST to LAST in the order of
the file. The table of such a part is `stage-FIRST.tsv`.
"""

import csv
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
LIST = REPO / "specs/051-workflow-invariants"
COLUMNS = ["function", "line", "severity", "covered_by", "property"]
LAW = re.compile(r"program|L([1-9]|1[0-8])( L([1-9]|1[0-8]))*")
SEVERITIES = {"stops-work", "wrong-resource-use", "loses-or-duplicates-work", "false-claim", "minor"}


def table(path: Path) -> list[dict[str, str]]:
    with path.open(newline="") as source:
        return list(csv.DictReader(source, delimiter="\t", quoting=csv.QUOTE_NONE))


def functions_of(source: str) -> list[str]:
    return re.findall(r"^(?:private |partial |protected )*def (\S+)", source, re.MULTILINE)


def unnamed(module: str, functions: list[str], entries: list[dict[str, str]]) -> list[str]:
    """The functions of the module that no entry about this module names, in their order.

    An entry that a review table brought does not count, so a table answers for the same functions
    after its new properties are in the list.
    """
    texts = [" ".join(entry.values()) for entry in entries if not entry["merged_from"].startswith("reviews/")]
    named = set(re.findall(r"\w+", " ".join(t for t in texts if re.search(rf"\b{module}\b", t))))
    return [name for name in functions if name.split(".")[-1] not in named]


def part(functions: list[str], first: str, last: str) -> list[str]:
    missing = [name for name in (first, last) if name not in functions]
    if missing:
        raise SystemExit(f"The source defines no function {' and '.join(missing)}.")
    return functions[functions.index(first) : functions.index(last) + 1]


def defects(
    source: str, rows: list[dict[str, str]], known: set[str], wanted: list[str] | None = None
) -> list[str]:
    functions = functions_of(source)
    lines = {line.strip() for line in source.splitlines()} - {""}
    if any(list(row) not in (COLUMNS, [*COLUMNS, "law"]) or None in row.values() for row in rows):
        return [f"Each row must have the columns {', '.join(COLUMNS)} and law, with a tab between them."]
    found = [f"{name} has no row." for name in (functions if wanted is None else wanted)
             if name not in {row["function"] for row in rows}]
    for number, row in enumerate(rows, 2):
        place, cited = f"Line {number}, {row['function']}: ", row["covered_by"].split()
        if row["function"] not in functions:
            found.append(place + "the source defines no such function.")
        if cited in (["new"], ["none"]):
            if len(row["property"].split()) < 5:
                found.append(place + "`property` must be a sentence.")
        elif not cited or any(name not in known for name in cited):
            found.append(place + "`covered_by` must be `new`, `none` or ids of the list, with spaces between.")
        if cited == ["new"]:
            if not LAW.fullmatch(row.get("law", "program")):
                found.append(place + "`law` must be `program` or numbers of docs/workflow-laws.md, for example `L4 L5`.")
            if row["line"] not in lines:
                found.append(place + "`line` is not a line of the source.")
            if row["severity"] not in SEVERITIES:
                found.append(place + "`severity` must be one of " + ", ".join(sorted(SEVERITIES)) + ".")
    return found


def main(name: str, scope: str = "all", first: str = "", last: str = "") -> int:
    if scope not in ("all", "unnamed") or bool(first) != bool(last):
        raise SystemExit("usage: review.py NAME [all | unnamed [FIRST LAST]]")
    sources = {
        path.stem.lower(): path for path in (REPO / "spec-kit/workflows/formal").glob("*.lean")
    }
    entries = table(LIST / "invariants.tsv")
    source = sources[name].read_text()
    wanted = functions = functions_of(source)
    if first:
        wanted = part(functions, first, last)
    if scope == "unnamed":
        wanted = unnamed(sources[name].stem, wanted, entries)
    path = LIST / "reviews" / (f"{name}-{first}.tsv" if first else f"{name}.tsv")
    if not path.is_file():
        print(f"{path.relative_to(REPO)} does not exist. It needs a row for each of these functions:")
        print("\n".join(wanted))
        return 1
    rows = table(path)
    found = defects(source, rows, {entry["id"] for entry in entries}, wanted)
    print("\n".join(found) or f"{len(rows)} rows, {sum(row['covered_by'] == 'new' for row in rows)} new properties")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
