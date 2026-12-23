import Author

namespace OpenMath.Definitions.StatementConstruction

def workflow : Workflow := {
  id := "statement-construction",
  name := "Construct a definition for an assigned Lean statement",
  version := "1.1.2",
  description := "Check and publish a prerequisite under the original statement authority.",
  required := [
    ("", ["bind-parent", "construct", "verify-construction"])
  ],
  inputs := [
    .required "work_unit",
    .optional "supersedes",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "construct_result"
  ],
  steps := [
    .shell "bind-parent" {
      json := true,
      timeout := some 600,
      env := [
        ("UNIT", "{{ inputs.work_unit }}"),
        ("CHILD", "{{ context.run_id }}")
      ],
      run := "set -eu\n" ++
        "PYTHONPATH=\"$HOME/ai/scripts\" uv run --no-project --python 3.14 --with 'pydantic>=2' - <<'PYTHON'\n" ++
        "import json, os, runpy, subprocess, sys\n" ++
        "from pathlib import Path\n" ++
        "flow = runpy.run_path(str(Path.home() / \"ai/scripts/speckit-flow\"))\n" ++
        "print(json.dumps(flow[\"construction_assignment\"](os.environ[\"UNIT\"])))\n" ++
        "PYTHON"
    },
    .gate "construct" {
      verdict := "construct_result",
      first := "published",
      recovery := true,
      brief := .text ("Construct {{ steps.bind-parent.output.data.name }} in module {{ steps.bind-parent.output.data.module }} of {{ steps.bind-parent.output.data.project }} for {{ steps.bind-parent.output.data.target }}. Read the bound parent's source and checked assignment. In the actual definition preserve all maps, parameters, hypotheses and base changes. A proposition parameter asserting the desired conclusion cannot supply its construction.\n" ++
          "\n" ++
          "Source: {{ steps.bind-parent.output.data.assignment.source }}\n" ++
          "Required type: {{ steps.bind-parent.output.data.assignment.type }}\n" ++
          "Consuming expression: {{ steps.bind-parent.output.data.assignment.consumer }}\n" ++
          "\n" ++
          "Keep working on an unfinished construction at this gate. Use the actual consumer and installed library to resolve elaboration failures. Reserve a block for a genuine external obstacle.\n" ++
          "\n" ++
          "Give each UltraMath member this assignment including the exact declaration, type, source and consumer before work begins. Require the member to read the whole board with ultramath_board({}), register its approach with ultramath_register and use only returned direction IDs. Inspect the resulting source and use it at that site. An example or a solved board entry alone earns no credit. Use the authorized lean-categories contribution path to check and publish the module on main. Resume the parent after native verification. Only the parent can pass statement fidelity.")
    },
    .shell "verify-construction" {
      json := true,
      timeout := some 600,
      env := [
        ("UNIT", "{{ inputs.work_unit }}"),
        ("CHILD", "{{ context.run_id }}")
      ],
      run := "set -eu\n" ++
        "PYTHONPATH=\"$HOME/ai/scripts\" uv run --no-project --python 3.14 --with 'pydantic>=2' - <<'PYTHON'\n" ++
        "import json, os, runpy, subprocess, sys\n" ++
        "from pathlib import Path\n" ++
        "flow = runpy.run_path(str(Path.home() / \"ai/scripts/speckit-flow\"))\n" ++
        "current = flow[\"construction_assignment\"](os.environ[\"UNIT\"])\n" ++
        "directory = flow[\"run_directory\"](os.environ[\"CHILD\"])\n" ++
        "frozen = json.loads((directory / \"state.json\").read_text())[\"step_results\"][\"bind-parent\"][\"output\"][\"data\"]\n" ++
        "project, module, name = Path(current[\"project\"]), current[\"module\"], current[\"name\"]\n" ++
        "if frozen != current:\n" ++
        "    raise SystemExit(\"Construction assignment changed since binding\")\n" ++
        "export = directory / \"construction.ndjson\"\n" ++
        "revision = flow[\"export_lean_source\"](project, module, [name], directory / \"source\", export)\n" ++
        "subprocess.run([\"lake\",\"check\",\"--from-export\",str(export),\"--paranoid\"], cwd=project, stdout=sys.stderr, check=True)\n" ++
        "published = flow[\"owner_publication\"](project, revision)\n" ++
        "print(published.model_dump_json())\n" ++
        "PYTHON"
    }
  ]
}

end OpenMath.Definitions.StatementConstruction
