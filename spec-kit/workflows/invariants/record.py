"""Record the proofs of `Invariants/` and the cases of `Cases/` in the list of invariants.

A case is a computed example that a repair must satisfy. An entry with a counterexample whose
cases now hold is no longer false: it stays open until its statement is proved. The same holds
after its repair unit has landed: the unit names only entries whose counterexample it removes, and
its own test shows it.

A property that a landed review table in `reviews/` marks `new` becomes an entry. Its column
`merged_from` names the row of the table, so that it enters only once.

Run it after `just check-invariants` accepts the proofs. A proof unit does not run it, so that
units which land at the same time do not edit one table.
"""

import csv
import json
import re
import subprocess
from collections import Counter
from pathlib import Path

HERE = Path(__file__).parent
LIST = HERE.parents[2] / "specs/051-workflow-invariants"
REASONS = {
    "false": "a counterexample is given",
    "not-stated": "no theorem and no known counterexample",
    "model only": "the theorem is about a definition that no running program evaluates, "
    "or it has a hypothesis that the program does not test",
    "part proved": "a theorem about a running function covers only a part of the entry",
    "assumption": "a fact about the world outside the program, for which no check is proved",
}


def entered(rows: list[dict[str, str]], fields: list[str], name: str, module: str, found: list[dict[str, str]]) -> None:
    """Append the new properties of one landed review table."""
    present = {row["merged_from"] for row in rows}
    last = max((int(row["id"][2:]) for row in rows if re.fullmatch(r"R-\d+", row["id"])), default=0)
    for number, row in enumerate(found, 2):
        origin = f"reviews/{name}.tsv line {number}"
        if row["covered_by"] == "new" and origin not in present:
            last += 1
            rows.append(
                dict.fromkeys(fields, "")
                | {
                    "id": f"R-{last:03d}",
                    "law": row.get("law") or "program",
                    "mark": "open",
                    "reason": "not-stated",
                    "kind": "program",
                    "program": f"{module}.{row['function']}",
                    "severity": row["severity"],
                    "statement": row["property"],
                    "evidence": f"{module}.lean: `{row['line']}`",
                    "sources_read": f"{module}.lean",
                    "merged_from": origin,
                }
            )


def record() -> None:
    table = LIST / "invariants.tsv"
    with table.open(newline="") as source:
        reader = csv.DictReader(source, delimiter="\t", quoting=csv.QUOTE_NONE)
        fields = list(reader.fieldnames or [])
        rows = list(reader)
    catalog = subprocess.check_output(
        [HERE.parent / "formal/.lake/build/bin/flow", "structured", "open-units", "--root", LIST.parents[1]], text=True
    )
    repaired = {
        record["task"] for record in json.loads(catalog)
        if record["done"] and record["contract"]["task"].get("brief", {}).get("kind") == "repair"
    }
    modules = {path.stem.lower(): path.stem for path in (HERE.parent / "formal").glob("*.lean")}
    for path in sorted((LIST / "reviews").glob("*.tsv")):
        with path.open(newline="") as source:
            found = list(csv.DictReader(source, delimiter="\t", quoting=csv.QUOTE_NONE))
        entered(rows, fields, path.stem, modules[path.stem.split("-")[0]], found)
    for row in rows:
        name = row["id"].replace("-", "_")
        if (HERE / "Invariants" / f"{name}.lean").is_file():
            row["mark"], row["reason"] = "proved", ""
            theorem = f"OpenMath.Invariants.{name}"
            if theorem not in row["proofs"].split():
                row["proofs"] = f"{row['proofs']} {theorem}".strip()
        elif row["reason"] == "false" and (
            row["unit"] in repaired or (HERE / "Cases" / f"{name}.lean").is_file()
        ):
            row["reason"] = "not-stated"
    table.write_text(
        "".join("\t".join(line) + "\n" for line in [fields, *([row[f] for f in fields] for row in rows)])
    )

    def kind(row: dict[str, str]) -> str:
        return {"class": "general", "law": "law"}.get(row["kind"], "program")

    marks = Counter((row["mark"], row["reason"], kind(row)) for row in rows)
    lines = [
        "| Mark | Reason | Program entries | General entries | Law entries |",
        "| --- | --- | --- | --- | --- |",
        f"| proved | A theorem states the whole entry about a function that the running program calls "
        f"| {marks['proved', '', 'program']} | {marks['proved', '', 'general']} | {marks['proved', '', 'law']} |",
    ]
    lines += [
        f"| open | {reason}: {text} | {marks['open', reason, 'program']} | {marks['open', reason, 'general']} "
        f"| {marks['open', reason, 'law']} |"
        for reason, text in REASONS.items()
    ]
    total = Counter(kind(row) for row in rows)
    proved = sum(row["mark"] == "proved" for row in rows)
    lines += [
        f"| **Total** | | **{total['program']}** | **{total['general']}** | **{total['law']}** |",
        "",
        f"Together: {len(rows)} entries, {proved} proved, {len(rows) - proved} open.",
        "",
        "Entries that serve each law. An entry can serve several.",
        "",
        "| Law | Entries | Proved | Of the open ones, false |",
        "| --- | --- | --- | --- |",
    ]
    laws = sorted({law for row in rows for law in row["law"].split()}, key=lambda law: (law == "program", len(law), law))
    for law in laws:
        serving = [row for row in rows if law in row["law"].split()]
        name = "none: correctness of one program" if law == "program" else law
        lines += [
            f"| {name} | {len(serving)} | {sum(row['mark'] == 'proved' for row in serving)} "
            f"| {sum(row['reason'] == 'false' for row in serving)} |"
        ]
    page = LIST / "invariants.md"
    before, rest = page.read_text().split("<!-- counts -->\n", 1)
    _, after = rest.split("<!-- end counts -->\n", 1)
    page.write_text(f"{before}<!-- counts -->\n" + "\n".join(lines) + f"\n<!-- end counts -->\n{after}")
    print(f"{len(rows)} entries, {proved} proved")


if __name__ == "__main__":
    record()
