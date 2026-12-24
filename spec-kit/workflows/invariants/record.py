"""Record the proofs of `Invariants/` and the cases of `Cases/` in the list of invariants.

A case is a computed example that a repair must satisfy. An entry with a counterexample whose
cases now hold is no longer false: it stays open until its statement is proved.

Run it after `just check-invariants` accepts the proofs. A proof unit does not run it, so that
units which land at the same time do not edit one table.
"""

import csv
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


def record() -> None:
    table = LIST / "invariants.tsv"
    with table.open(newline="") as source:
        reader = csv.DictReader(source, delimiter="\t", quoting=csv.QUOTE_NONE)
        fields = list(reader.fieldnames or [])
        rows = list(reader)
    for row in rows:
        name = row["id"].replace("-", "_")
        if (HERE / "Invariants" / f"{name}.lean").is_file():
            row["mark"], row["reason"] = "proved", ""
            theorem = f"OpenMath.Invariants.{name}"
            if theorem not in row["proofs"].split():
                row["proofs"] = f"{row['proofs']} {theorem}".strip()
        elif row["reason"] == "false" and (HERE / "Cases" / f"{name}.lean").is_file():
            row["reason"] = "not-stated"
    table.write_text(
        "".join("\t".join(line) + "\n" for line in [fields, *([row[f] for f in fields] for row in rows)])
    )

    def kind(row: dict[str, str]) -> str:
        return "general" if row["kind"] == "class" else "program"

    marks = Counter((row["mark"], row["reason"], kind(row)) for row in rows)
    lines = [
        "| Mark | Reason | Program entries | General entries |",
        "| --- | --- | --- | --- |",
        f"| proved | A theorem states the whole entry about a function that the running program calls "
        f"| {marks['proved', '', 'program']} | {marks['proved', '', 'general']} |",
    ]
    lines += [
        f"| open | {reason}: {text} | {marks['open', reason, 'program']} | {marks['open', reason, 'general']} |"
        for reason, text in REASONS.items()
    ]
    total = Counter(kind(row) for row in rows)
    done = sum(row["mark"] == "proved" for row in rows)
    lines += [
        f"| **Total** | | **{total['program']}** | **{total['general']}** |",
        "",
        f"Together: {len(rows)} entries, {done} proved, {len(rows) - done} open.",
    ]
    page = LIST / "invariants.md"
    before, rest = page.read_text().split("<!-- counts -->\n", 1)
    _, after = rest.split("<!-- end counts -->\n", 1)
    page.write_text(f"{before}<!-- counts -->\n" + "\n".join(lines) + f"\n<!-- end counts -->\n{after}")
    print(lines[-1])


if __name__ == "__main__":
    record()
