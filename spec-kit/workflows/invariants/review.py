"""Check the form of a review table of `specs/051-workflow-invariants/reviews/`.

`review.py decide` checks `decide.tsv` against `Decide.lean`: each function has a row, each cited
invariant exists, and each new property quotes a line of the source. The check does not decide
whether a property is needed. The planner reads each new row before it enters the list.
"""

import csv
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
LIST = REPO / "specs/051-workflow-invariants"
COLUMNS = ["function", "line", "severity", "covered_by", "property"]
SEVERITIES = {"stops-work", "wrong-resource-use", "loses-or-duplicates-work", "false-claim", "minor"}


def table(path: Path) -> list[dict[str, str]]:
    with path.open(newline="") as source:
        return list(csv.DictReader(source, delimiter="\t", quoting=csv.QUOTE_NONE))


def defects(source: str, rows: list[dict[str, str]], known: set[str]) -> list[str]:
    functions = re.findall(r"^(?:private |partial |protected )*def (\S+)", source, re.MULTILINE)
    lines = {line.strip() for line in source.splitlines()} - {""}
    if any(list(row) != COLUMNS or None in row.values() for row in rows):
        return ["Each row must have the columns " + ", ".join(COLUMNS) + ", with a tab between them."]
    found = [f"{name} has no row." for name in functions if name not in {row["function"] for row in rows}]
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
            if row["line"] not in lines:
                found.append(place + "`line` is not a line of the source.")
            if row["severity"] not in SEVERITIES:
                found.append(place + "`severity` must be one of " + ", ".join(sorted(SEVERITIES)) + ".")
    return found


def main(name: str) -> int:
    sources = {
        path.stem.lower(): path for path in (REPO / "spec-kit/workflows/formal").glob("*.lean")
    }
    known = {row["id"] for row in table(LIST / "invariants.tsv")}
    rows = table(LIST / "reviews" / f"{name}.tsv")
    found = defects(sources[name].read_text(), rows, known)
    print("\n".join(found) or f"{len(rows)} rows, {sum(row['covered_by'] == 'new' for row in rows)} new properties")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
