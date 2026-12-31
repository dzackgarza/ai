"""The shared host environment: definition, launcher, provisioning, retirement, lock job and pin check.

Each case works in a temporary home directory with throwaway member projects
and the real uv, offline. The projects have no third-party requirement. The
home directories lie in the user's cache directory, because /tmp is a small
tmpfs on the owner's machines. On a machine that has the launcher, PATH finds
the launcher, and the real uv lies in ~/.local/libexec/uv.
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
REPO = SCRIPTS.parent
GENERATOR = SCRIPTS / "production_python_definition.py"
UV_BEHIND_A_LAUNCHER = Path.home() / ".local/libexec/uv/uv"
UV = UV_BEHIND_A_LAUNCHER if UV_BEHIND_A_LAUNCHER.exists() else Path(shutil.which("uv")).resolve()
PROGRAM = "import sys\n\n\ndef main():\n    print(__file__)\n    sys.exit(0 if '--help' in sys.argv else 3)\n"


def real(*arguments):
    return subprocess.run([UV, *arguments], check=True, capture_output=True, text=True).stdout.strip()


def toml(value):
    if isinstance(value, dict):
        return "{ " + ", ".join(f"{key} = {toml(item)}" for key, item in value.items()) + " }"
    if isinstance(value, list):
        return "[" + ", ".join(map(toml, value)) + "]"
    return json.dumps(value)


class Machine(unittest.TestCase):
    """A home directory with member checkouts under Dropbox/repos and the real uv in .local/bin."""

    def setUp(self):
        cache = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
        self.home = Path(tempfile.mkdtemp(prefix="production-python-test-", dir=cache)).resolve()
        self.addCleanup(shutil.rmtree, self.home, True)
        self.repos = self.home / "Dropbox/repos"
        self.bin = self.home / ".local/bin"
        self.state = self.home / ".local/share/production-python"
        self.host = self.state / "venv"
        self.definition = self.home / "production-python"
        self.members = self.definition / "members"
        for directory in (self.repos, self.bin, self.definition):
            directory.mkdir(parents=True)
        (self.bin / "uv").symlink_to(UV)
        (self.bin / "uvx").symlink_to(UV.with_name("uvx"))
        kept = {key: value for key, value in os.environ.items()
                if not key.startswith(("UV_", "VIRTUAL_ENV", "XDG_DATA_", "XDG_CONFIG_", "GIT_"))}
        self.env = kept | {
            "HOME": str(self.home), "PATH": f"{self.bin}:{os.environ['PATH']}",
            "UV_OFFLINE": "1", "UV_NO_PROGRESS": "1",
            "UV_CACHE_DIR": real("cache", "dir"), "UV_PYTHON_INSTALL_DIR": real("python", "dir"),
        }

    def run_in(self, where, *arguments, **changes):
        return subprocess.run(list(map(str, arguments)), cwd=where, env=self.env | changes,
                              capture_output=True, text=True, timeout=120)

    def passed(self, result):
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout

    def member(self, path, name=None, *, requires=(), groups=None, extras=None, commands=(), sources=None,
               backend="uv_build", package=None, program=PROGRAM):
        """A checkout. Its package, when it is one, has the import name of the project."""
        checkout = self.repos / path
        name = name or path
        module = name.replace("-", "_")
        (checkout / "src" / module).mkdir(parents=True)
        (checkout / "src" / module / "__init__.py").write_text(program)
        text = f'[project]\nname = "{name}"\nversion = "0"\nrequires-python = ">=3.14"\n'
        text += f"dependencies = {toml(list(requires))}\n"
        for title, table in (("project.optional-dependencies", extras), ("dependency-groups", groups),
                             ("project.scripts", {command: f"{module}:main" for command in commands}),
                             ("tool.uv.sources", sources)):
            if table:
                text += f"\n[{title}]\n" + "".join(f"{key} = {toml(value)}\n" for key, value in table.items())
        if backend:
            text += f'\n[build-system]\nrequires = ["{backend}"]\nbuild-backend = "{backend}"\n'
        if package is not None:
            text += f"\n[tool.uv]\npackage = {toml(package)}\n"
        (checkout / "pyproject.toml").write_text(text)
        return checkout

    def generate(self, *arguments):
        return self.run_in(self.home, sys.executable, GENERATOR, *arguments, self.members)

    def define(self, members=None):
        """Writes the members file when given, and the definition and its lock, as the lock job does."""
        if members is not None:
            self.members.write_text(members)
        (self.definition / "pyproject.toml").write_text(self.passed(self.generate()))
        self.passed(self.run_in(self.definition, UV, "lock"))
        return (self.definition / "uv.lock").read_text()


class TestDefinition(Machine):
    def test_members_with_groups_an_extra_and_a_git_source_between_them(self):
        self.member("alpha", requires=["beta"], groups={"dev": ["gamma"], "test": [{"include-group": "dev"}]},
                    sources={"beta": {"git": "https://example.invalid/beta"}})
        self.member("deep/beta", "beta", extras={"more": ["gamma"]}, groups={"typing": ["alpha"]})
        self.member("gamma")
        self.members.write_text("alpha\ndeep/beta\ngamma\n")
        generated = self.passed(self.generate())
        self.assertEqual(generated, f"""\
[project]
name = "production-python"
version = "0"
requires-python = ">=3.14"
dependencies = [
    "alpha",
    "beta[more]",
    "gamma",
]

[dependency-groups]
dev = [
    "alpha",
    "gamma",
]

[tool.uv]
package = false
override-dependencies = [
    "alpha",
    "beta[more]",
    "gamma",
]

[tool.uv.sources]
alpha = {{ path = "{self.repos}/alpha", editable = true }}
beta = {{ path = "{self.repos}/deep/beta", editable = true }}
gamma = {{ path = "{self.repos}/gamma", editable = true }}

[tool.production-python]
generated-by = "scripts/production_python_definition.py"
generated-from = "production-python/members"
""")
        self.assertEqual(self.passed(self.generate()), generated)

    def test_the_git_source_between_two_members_is_replaced_by_the_checkout(self):
        alpha = self.member("alpha", requires=["beta"], sources={"beta": {"git": "https://example.invalid/beta"}})
        self.member("beta")
        before = (alpha / "pyproject.toml").read_text()
        lock = self.define("alpha\nbeta\n")
        self.assertIn(f'name = "beta"\nversion = "0"\nsource = {{ editable = "{self.repos}/beta" }}', lock)
        self.assertNotIn("source = { git", lock)
        self.assertEqual((alpha / "pyproject.toml").read_text(), before)

    def test_a_member_without_a_build_backend_and_one_that_is_no_package_are_virtual(self):
        self.member("bare", requires=["solid"], backend=None)
        self.member("declared", package=False)
        self.member("solid")
        lock = self.define("bare\ndeclared\nsolid\n")
        text = (self.definition / "pyproject.toml").read_text()
        self.assertIn(f'bare = {{ path = "{self.repos}/bare", package = false }}', text)
        self.assertIn(f'declared = {{ path = "{self.repos}/declared", package = false }}', text)
        self.assertIn(f'solid = {{ path = "{self.repos}/solid", editable = true }}', text)
        self.assertIn(f'source = {{ virtual = "{self.repos}/bare" }}', lock)
        self.assertIn(f'source = {{ virtual = "{self.repos}/declared" }}', lock)

    def test_a_member_that_waits_for_a_work_unit_is_in_the_definition_and_not_selected(self):
        self.member("alpha", commands=["alpha-tool"])
        self.member("beta")
        self.members.write_text("# the members\n\nalpha\nbeta after owner/repository#12,owner/other#3\n")
        self.assertIn('    "beta",\n', self.passed(self.generate()))
        listed = json.loads(self.passed(self.generate("--list")))
        self.assertEqual([(member["path"], member["selected"], member["package"], member["scripts"]) for member in listed],
                         [("alpha", True, True, ["alpha-tool"]), ("beta", False, True, [])])

    def test_an_absent_checkout_is_named(self):
        self.member("alpha")
        self.members.write_text("alpha\nmissing/project\n")
        generated = self.generate()
        self.assertNotEqual(generated.returncode, 0)
        self.assertEqual(generated.stderr.strip(), "missing/project: no pyproject.toml")
        self.assertEqual(generated.stdout, "")


if __name__ == "__main__":
    unittest.main()
