"""The cleaner of the home Trash finds the module of the installed `trash` command. No file is removed."""
import ast
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "home-clean"
LOOK = "\nadd_trashcli()\nimport trashcli\nprint(trashcli.__file__)\n"


def add_trashcli(path):
    """Run only the imports and the loader to keep cleanup outside the fixture."""
    tree = ast.parse(SCRIPT.read_text())
    tree.body = [
        part for part in tree.body if isinstance(part, (ast.Import, ast.ImportFrom))
        or (isinstance(part, ast.FunctionDef) and part.name == "add_trashcli")
    ]
    return subprocess.run([sys.executable, "-S", "-c", ast.unparse(tree) + LOOK],
                          env={"PATH": str(path)}, capture_output=True, text=True)


class HomeTrashModuleTest(unittest.TestCase):
    def test_the_module_comes_from_the_environment_of_the_command(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            module = root / "tool/lib/trashcli/__init__.py"
            module.parent.mkdir(parents=True)
            module.write_text("")
            tool, path = root / "tool/bin", root / "bin"
            tool.mkdir()
            path.mkdir()
            (tool / "python").write_text(f'#!/bin/sh\nPYTHONPATH={root}/tool/lib exec {sys.executable} "$@"\n')
            (tool / "trash").write_text("#!/bin/sh\nexit 1\n")
            for program in ("python", "trash"):
                os.chmod(tool / program, 0o755)
            (path / "trash").symlink_to(tool / "trash")
            found = add_trashcli(path)
            self.assertEqual(found.returncode, 0, found.stderr)
            self.assertEqual(found.stdout.strip(), str(module))

    def test_a_missing_command_is_named(self):
        with tempfile.TemporaryDirectory() as directory:
            found = add_trashcli(directory)
            self.assertNotEqual(found.returncode, 0)
            self.assertIn("No trash command is on PATH", found.stderr)


if __name__ == "__main__":
    unittest.main()
