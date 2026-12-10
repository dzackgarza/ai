from __future__ import annotations

import argparse
import importlib.util
import json
import os
import re
import shutil
import sys
from pathlib import Path
from typing import TypeAlias

Json: TypeAlias = str | int | float | bool | None | list["Json"] | dict[str, "Json"]
Record: TypeAlias = dict[str, Json]
ROOT = Path(__file__).resolve().parents[1]


def native_interpreter() -> None:
    if importlib.util.find_spec("specify_cli") is not None:
        return
    command = shutil.which("specify")
    if command:
        header = Path(command).resolve().read_text().splitlines()[0]
        interpreter = Path(header.removeprefix("#!"))
        if header.startswith("#!/") and interpreter.is_file() and interpreter.resolve() != Path(sys.executable).resolve():
            os.execv(str(interpreter), [str(interpreter), str(Path(__file__).resolve()), *sys.argv[1:]])
    raise SystemExit("Run this script with the Python environment containing the installed native specify_cli package.")


def step_records(value: Json) -> list[Record]:
    if isinstance(value, list):
        return [step for child in value for step in step_records(child)]
    if not isinstance(value, dict):
        return []
    current = [value] if "id" in value and "type" in value else []
    return current + [step for child in value.values() for step in step_records(child)]


def texts(value: Json) -> list[str]:
    if isinstance(value, str):
        return [value]
    if isinstance(value, list):
        return [text for child in value for text in texts(child)]
    if isinstance(value, dict):
        return [text for child in value.values() for text in texts(child)]
    return []


def quote(value: str) -> str:
    return json.dumps(value)


def diagram(workflow_id: str, steps: list[Record]) -> str:
    lines = ["digraph workflow {", '  rankdir=TB;', '  node [shape=box];', f"  label={quote(workflow_id)};"]
    end = workflow_id + "/end"
    lines.append(f"  {quote(end)} [label=\"Native return\",shape=doublecircle];")

    def edge(source: str, destination: str, label: str = "") -> None:
        lines.append(f"  {quote(source)} -> {quote(destination)} [label={quote(label)}];")

    def sequence(items: list[Record], following: str, prefix: str) -> str:
        entry = following
        for item in reversed(items):
            identifier = prefix + "/" + str(item["id"])
            kind = str(item["type"])
            label = str(item["id"]) + "\n" + kind
            if kind == "workflow":
                label += "\n" + str(item["workflow"])
            if kind in ["while", "do-while"]:
                label += "\nmax " + str(item["max_iterations"])
            shape = "diamond" if kind in ["if", "switch", "while", "do-while"] else "box"
            lines.append(f"  {quote(identifier)} [label={quote(label)},shape={shape}];")
            if kind == "if":
                yes = sequence(item.get("then", []), entry, identifier + "/then")
                no = sequence(item.get("else", []), entry, identifier + "/else")
                edge(identifier, yes, str(item.get("condition", "true")))
                edge(identifier, no, "otherwise")
            elif kind == "switch":
                for case, branch in item.get("cases", {}).items():
                    edge(identifier, sequence(branch, entry, identifier + "/" + case), case)
                edge(identifier, sequence(item.get("default", []), entry, identifier + "/default"), "default")
            elif kind in ["while", "do-while"]:
                body = sequence(item["steps"], identifier, identifier + "/body")
                edge(identifier, body, str(item["condition"]))
                edge(identifier, entry, "false or native limit")
                if kind == "do-while":
                    entry = body
                    continue
            elif kind == "fan-out":
                branch = sequence([item["step"]], entry, identifier + "/item")
                edge(identifier, branch, "each item; concurrency " + str(item["max_concurrency"]))
                edge(identifier, entry, "empty collection")
            else:
                edge(identifier, entry)
            entry = identifier
        return entry

    start = sequence(steps, end, workflow_id)
    lines.append('  start [shape=circle,label="Start"];')
    edge("start", start)
    return "\n".join([*lines, "}", ""])


def main() -> None:
    parser = argparse.ArgumentParser(description="Check research graphs with the installed native Spec Kit validator and derive DOT views.")
    parser.add_argument("--dot-directory", type=Path)
    args = parser.parse_args()
    native_interpreter()
    import yaml
    from specify_cli.workflows.engine import WorkflowDefinition, validate_workflow

    files = sorted((ROOT / "workflows").glob("*.yml"))
    definitions = {path: WorkflowDefinition.from_yaml(path) for path in files}
    errors = [f"{path.name}: {error}" for path, definition in definitions.items() for error in validate_workflow(definition)]
    documents = {definition.id: yaml.safe_load(path.read_text()) for path, definition in definitions.items()}
    if len(documents) != len(files):
        errors.append("Workflow identifiers are not unique.")
    calls: dict[str, set[str]] = {}
    for workflow_id, document in documents.items():
        steps = step_records(document["steps"])
        by_id = {str(step["id"]): step for step in steps}
        calls[workflow_id] = set()
        for step in steps:
            if step["type"] == "workflow":
                target = str(step["workflow"])
                calls[workflow_id].add(target)
                if target not in documents:
                    errors.append(f"{workflow_id}/{step['id']}: missing child {target}")
        for text in texts(document):
            for step_id, field in re.findall(r"steps\.([A-Za-z0-9_-]+)\.output\.([A-Za-z0-9_-]+)", text):
                step = by_id.get(step_id)
                if step and step["type"] == "workflow" and str(step["workflow"]) in documents:
                    exports = documents[str(step["workflow"])].get("outputs", {})
                    if field not in exports:
                        errors.append(f"{workflow_id}: {step_id} has no child export {field}")

    def depth(workflow_id: str, chain: tuple[str, ...] = ()) -> int:
        if workflow_id in chain:
            errors.append("Recursive workflow call: " + " -> ".join((*chain, workflow_id)))
            return 0
        return 1 + max((depth(child, (*chain, workflow_id)) for child in calls[workflow_id] if child in calls), default=0)

    maximum_depth = max((depth(workflow_id) for workflow_id in calls), default=0)
    if maximum_depth > 16:
        errors.append(f"Workflow call depth {maximum_depth} exceeds native limit 16.")
    if errors:
        raise SystemExit("\n".join(dict.fromkeys(errors)))
    if args.dot_directory:
        args.dot_directory.mkdir(parents=True, exist_ok=True)
        for workflow_id, document in documents.items():
            (args.dot_directory / (workflow_id + ".dot")).write_text(diagram(workflow_id, document["steps"]))
        lines = ['digraph calls {', '  rankdir=TB;']
        for parent, children in calls.items():
            lines.append(f"  {quote(parent)};")
            lines.extend(f"  {quote(parent)} -> {quote(child)};" for child in sorted(children))
        (args.dot_directory / "workflow-calls.dot").write_text("\n".join([*lines, "}", ""]))
    print(json.dumps({"native_definitions_valid": len(files), "maximum_workflow_call_depth": maximum_depth, "cross_workflow_exports_valid": True}))


if __name__ == "__main__":
    main()
