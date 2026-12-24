import json
import os
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

try:
    from specify_cli.workflows.engine import WorkflowDefinition, validate_workflow
except ModuleNotFoundError:
    interpreter = Path(shutil.which("specify")).read_text().splitlines()[0][2:]
    os.execv(interpreter, [interpreter, *sys.orig_argv[1:]])

REPO = Path(__file__).resolve().parents[2]
FLOW = REPO / "spec-kit/workflows/formal/.lake/build/bin/flow"
SHARED = REPO / "spec-kit/workflows"
PACKAGE = REPO / "spec-kit/extensions/mathematical-research/workflows"
VENDOR = REPO / ".specify/workflows/speckit/workflow.yml"


class NativeParserTest(unittest.TestCase):
    def test_spec_kit_reads_each_generated_definition_as_the_lean_document(self):
        printed = subprocess.run(
            [str(FLOW), "workflows", "documents"],
            capture_output=True,
            text=True,
            timeout=60,
            check=True,
        ).stdout
        documents = json.loads(printed)
        files = [
            (document, SHARED / f"{document['workflow']['id']}.yml")
            for document in documents["shared"]
        ] + [
            (document, PACKAGE / f"{document['workflow']['id'][3:]}.yml")
            for document in documents["extension"]
        ]
        self.assertGreater(len(documents["shared"]), 0)
        self.assertGreater(len(documents["extension"]), 0)
        for document, path in files:
            name = document["workflow"]["id"]
            with self.subTest(workflow=name):
                read = WorkflowDefinition.from_yaml(path)
                self.assertEqual(validate_workflow(read), [])
                self.assertEqual(
                    (read.id, read.inputs, read.steps),
                    (name, document["inputs"], document["steps"]),
                )

    def test_spec_kit_accepts_the_installed_upstream_workflow(self):
        vendor = WorkflowDefinition.from_yaml(VENDOR)
        self.assertEqual(vendor.id, "speckit")
        self.assertEqual(validate_workflow(vendor), [])


if __name__ == "__main__":
    unittest.main()
