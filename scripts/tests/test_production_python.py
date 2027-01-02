"""The shared host environment: definition, launcher, provisioning, retirement, lock job and pin check.

Each case works in a temporary home directory with throwaway member projects
and the real uv, offline. The projects have no third-party requirement. The
home directories and the cache of uv lie in /dev/shm, so that a busy disk does
not slow the cases. On a machine that has the launcher, PATH finds the
launcher, and the real uv lies in ~/.local/libexec/uv.

The home directory has the same path in every case of a run, because uv writes
absolute paths into a lock and an environment. So the machine that a fixture
prepares is made once, and each case starts from its own copy of it.
"""

import atexit
import functools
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
THIS_HOST = subprocess.run(["hostname"], check=True, capture_output=True, text=True).stdout.strip()
GIT_IDENTITY = "[user]\n\tname = Tester\n\temail = tester@example.invalid\n[core]\n\tfsync = none\n[init]\n\tdefaultBranch = main\n"
PROGRAM = "import sys\n\n\ndef main():\n    print(__file__)\n    sys.exit(0 if '--help' in sys.argv else 3)\n"


@functools.cache
def run_directory():
    """The directory of this run, which goes when the run ends. A module that imports a class from here has one too."""
    directory = Path(tempfile.mkdtemp(prefix="production-python-test-", dir="/dev/shm")).resolve()
    atexit.register(shutil.rmtree, directory)
    return directory


def prepared_once(set_up):
    """The first case runs SET_UP. Each later case gets a copy of the home directory and the attributes that it left."""
    prepared = {}

    @functools.wraps(set_up)
    def start(self):
        if prepared:
            shutil.copytree(prepared["home"], run_directory() / "home", symlinks=True)
            self.addCleanup(shutil.rmtree, run_directory() / "home")
            vars(self).update(prepared["attributes"])
            return
        before = set(vars(self))
        set_up(self)
        home = run_directory() / set_up.__qualname__
        shutil.copytree(self.home, home, symlinks=True)
        prepared["attributes"] = {name: value for name, value in vars(self).items() if name not in before}
        prepared["home"] = home

    return start


@functools.cache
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
        self.home = run_directory() / "home"
        self.home.mkdir()
        self.addCleanup(shutil.rmtree, self.home)
        self.repos = self.home / "Dropbox/repos"
        self.bin = self.home / ".local/bin"
        self.state = self.home / ".local/share/production-python"
        self.sources = self.state / "sources"
        self.host = self.state / "venv"
        self.definition = self.home / "production-python"
        self.members = self.definition / "members"
        for directory in (self.repos, self.bin, self.definition):
            directory.mkdir(parents=True)
        (self.bin / "uv").symlink_to(UV)
        (self.bin / "uvx").symlink_to(UV.with_name("uvx"))
        kept = {key: value for key, value in os.environ.items()
                if not key.startswith(("UV_", "VIRTUAL_ENV", "XDG_DATA_", "XDG_CONFIG_", "GIT_", "PYTHONPATH", "PYTHONHOME", "SPECKIT_"))}
        self.env = kept | {
            "HOME": str(self.home), "PATH": f"{self.bin}:{os.environ['PATH']}",
            "UV_OFFLINE": "1", "UV_NO_PROGRESS": "1",
            "UV_CACHE_DIR": str(run_directory() / "uv-cache"), "UV_PYTHON_INSTALL_DIR": real("python", "dir"),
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

    def write_sources(self):
        return self.run_in(self.home, SCRIPTS / "production-python", "--definition", self.definition, "--sources")

    def generate(self, *arguments):
        self.passed(self.write_sources())
        return self.run_in(self.home, sys.executable, GENERATOR, *arguments, self.members)

    def define(self, members=None):
        """Writes the members file when given, and the definition and its lock, as the lock job does.

        uv locks in a copy beside the environment, because the lock holds paths relative to its directory.
        """
        if members is not None:
            self.members.write_text(members)
        (self.definition / "pyproject.toml").write_text(self.passed(self.generate()))
        copy = self.state / "venv.definition"
        copy.mkdir(parents=True, exist_ok=True)
        for name in ("pyproject.toml", "uv.lock"):
            if (self.definition / name).exists():
                shutil.copy(self.definition / name, copy / name)
        self.passed(self.run_in(copy, UV, "lock"))
        shutil.copy(copy / "uv.lock", self.definition / "uv.lock")
        return (self.definition / "uv.lock").read_text()

    def packages(self, environment=None):
        return self.passed(self.run_in(self.home, UV, "pip", "list", "--python", environment or self.host))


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
alpha = {{ path = "{self.sources}/alpha", editable = true }}
beta = {{ path = "{self.sources}/deep/beta", editable = true }}
gamma = {{ path = "{self.sources}/gamma", editable = true }}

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
        self.assertIn(f'name = "beta"\nversion = "0"\nsource = {{ editable = "{self.sources}/beta" }}', lock)
        self.assertNotIn("source = { git", lock)
        self.assertEqual((alpha / "pyproject.toml").read_text(), before)

    def test_a_member_without_a_build_backend_and_one_that_is_no_package_are_virtual(self):
        self.member("bare", requires=["solid"], backend=None)
        self.member("declared", package=False)
        self.member("solid")
        lock = self.define("bare\ndeclared\nsolid\n")
        text = (self.definition / "pyproject.toml").read_text()
        self.assertIn(f'bare = {{ path = "{self.sources}/bare", package = false }}', text)
        self.assertIn(f'declared = {{ path = "{self.sources}/declared", package = false }}', text)
        self.assertIn(f'solid = {{ path = "{self.sources}/solid", editable = true }}', text)
        self.assertIn(f'source = {{ virtual = "{self.sources}/bare" }}', lock)
        self.assertIn(f'source = {{ virtual = "{self.sources}/declared" }}', lock)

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


PREFIX = "import sys; print(sys.prefix)"


class TestLauncher(Machine):
    """contracts/launcher.md, by its numbered lines and the rows of its table."""

    @prepared_once
    def setUp(self):
        super().setUp()
        self.alpha = self.member("alpha")
        self.member("beta")
        self.bare = self.member("bare", requires=["beta"], backend=None)
        self.other = self.member("other", commands=["other-tool"])
        (self.alpha / "sub").mkdir()
        self.define("alpha\nbare\nbeta after owner/repository#1\n")
        self.provision_by_hand(self.alpha, self.bare)
        self.passed(self.run_in(self.home, "just", "--justfile", REPO / "justfile", "_install-uv-launcher"))
        self.before = self.packages()

    def provision_by_hand(self, *selected):
        """The state that a provisioning leaves: the environment, and the list of the selected checkouts."""
        self.passed(self.run_in(self.state / "venv.definition", UV, "sync", "--locked", UV_PROJECT_ENVIRONMENT=str(self.host)))
        (self.state / "members").write_text("".join(f"{checkout}\n" for checkout in selected))

    def uv(self, where, *arguments):
        return self.run_in(where, "uv", *arguments)

    def prefix(self, where, *arguments):
        return self.passed(self.uv(where, *arguments, "python", "-c", PREFIX)).strip()

    def assert_served(self, where, *arguments):
        """alpha is installed in the shared environment only, so its import shows which environment runs."""
        result = self.uv(where, *arguments, "python", "-c", "import alpha; print(alpha.__file__)")
        self.assertEqual(Path(self.passed(result).strip()).resolve(), self.alpha / "src/alpha/__init__.py")

    def assert_refused(self, result, command, checkout):
        self.assertEqual(result.returncode, 2)
        self.assertEqual(result.stdout, "")
        self.assertEqual(result.stderr, f"uv {command}: {checkout} runs from the shared environment {self.host}. "
                                        "Change it through production-python in ~/ai.\n")
        self.assertFalse((checkout / ".venv").exists())
        self.assertEqual(self.packages(), self.before)

    def test_the_recipe_moves_the_real_uv_once_and_a_second_run_changes_nothing(self):
        library = self.home / ".local/libexec/uv"
        self.assertEqual((library / "uv").resolve(), UV)
        self.assertEqual((self.bin / "uvx").readlink(), library / "uvx")
        self.assertEqual((self.bin / "uv").read_text(), (REPO / "production-python/uv-launcher").read_text())
        options = (library / "value-options").read_text().split()
        for option in ("--project", "--directory", "--with", "-w", "--python", "-p", "--cache-dir"):
            self.assertIn(option, options)
        for flag in ("--offline", "--quiet", "-q", "--no-sync"):
            self.assertNotIn(flag, options)
        state = {path: path.lstat().st_mtime_ns for path in (library / "uv", library / "uvx", self.bin / "uv")}
        self.passed(self.run_in(self.home, "just", "--justfile", REPO / "justfile", "_install-uv-launcher"))
        self.assertEqual((library / "uv").resolve(), UV)
        self.assertEqual({path: path.lstat().st_mtime_ns for path in state} | {self.bin / "uv": 0},
                         state | {self.bin / "uv": 0})
        self.assertEqual(self.prefix(self.alpha, "run"), str(self.host))

    def test_the_recipe_sets_the_install_prefix_of_the_receipt(self):
        receipt = self.home / ".config/uv/uv-receipt.json"
        receipt.parent.mkdir(parents=True)
        receipt.write_text('{"install_prefix": "/somewhere/bin", "version": "1"}')
        self.passed(self.run_in(self.home, "just", "--justfile", REPO / "justfile", "_install-uv-launcher"))
        self.assertEqual(json.loads(receipt.read_text()),
                         {"install_prefix": str(self.home / ".local/libexec/uv"), "version": "1"})

    def test_run_in_a_selected_checkout_uses_the_shared_environment(self):
        result = self.uv(self.alpha, "run", "python", "-c", "import sys, alpha; print(sys.prefix, alpha.__file__)")
        prefix, module = self.passed(result).split()
        self.assertEqual((prefix, Path(module).resolve()), (str(self.host), self.alpha / "src/alpha/__init__.py"))
        self.assertFalse((self.alpha / ".venv").exists())
        self.assertEqual(self.packages(), self.before)

    def test_the_directory_is_found_from_each_form_of_the_two_options(self):
        elsewhere = self.home
        for arguments in (["--directory", self.alpha, "run"], [f"--directory={self.alpha}", "run"],
                          ["--project", self.alpha, "run"], [f"--project={self.alpha}", "run"],
                          ["run", "--project", self.alpha], ["run", "--with-editable", self.other, "--project", self.alpha],
                          ["--color", "never", "run", "--project", self.alpha],
                          ["--directory", self.repos, "--project", "alpha", "run"],
                          ["--directory", self.other, "--project", self.alpha, "run"]):
            with self.subTest(arguments=arguments):
                self.assert_served(elsewhere, *arguments)
        self.assert_served(self.alpha / "sub", "run")
        link = self.home / "link"
        link.symlink_to(self.alpha)
        self.assert_served(link, "run")

    def test_with_both_options_the_project_is_read_from_the_directory_as_uv_reads_it(self):
        self.assertEqual(self.prefix(self.home, "--directory", self.alpha, "--project", self.other, "run"),
                         str(self.other / ".venv"))

    def test_reading_stops_at_the_program_of_run_and_at_two_dashes(self):
        show = "import sys; print(sys.prefix, sys.argv[1:])"
        for arguments in (["run", "python", "-c", show, "--project", self.alpha],
                          ["run", "--", "python", "-c", show, "--project", self.alpha]):
            with self.subTest(arguments=arguments):
                result = self.passed(self.uv(self.other, *arguments))
                self.assertEqual(result.strip(), f"{self.other / '.venv'} ['--project', '{self.alpha}']")

    def test_sync_and_venv_are_refused_in_a_selected_checkout(self):
        self.assert_refused(self.uv(self.alpha, "sync"), "sync", self.alpha)
        self.assert_refused(self.uv(self.alpha, "venv", "--clear"), "venv", self.alpha)
        self.assert_refused(self.uv(self.alpha / "sub", "--quiet", "sync", "--all-groups"), "sync", self.alpha)
        self.assert_refused(self.uv(self.home, "--color", "never", "sync", "--project", self.alpha), "sync", self.alpha)
        self.assert_refused(self.uv(self.home, "venv", "--directory", self.alpha), "venv", self.alpha)

    def test_a_virtual_member_runs_from_the_shared_environment(self):
        result = self.uv(self.bare, "run", "python", "-c", "import sys, beta; print(sys.prefix)")
        self.assertEqual(self.passed(result).strip(), str(self.host))
        self.assert_refused(self.uv(self.bare, "sync"), "sync", self.bare)

    def test_other_directories_keep_their_own_environment(self):
        clone = self.home / "clones/other"
        shutil.copytree(self.other, clone)
        beta = self.repos / "beta"
        for checkout in (self.other, clone, beta):
            with self.subTest(checkout=checkout):
                self.assertEqual(self.prefix(checkout, "run"), str(checkout / ".venv"))
        self.passed(self.uv(beta, "sync"))
        self.assertEqual(self.packages(), self.before)

    def test_a_clone_of_a_member_runs_its_own_code_from_its_own_environment(self):
        clone = self.home / "clones/alpha"
        shutil.copytree(self.alpha, clone)
        result = self.uv(clone, "run", "python", "-c", "import sys, alpha; print(sys.prefix, alpha.__file__)")
        prefix, module = self.passed(result).split()
        self.assertEqual((prefix, Path(module).resolve()), (str(clone / ".venv"), clone / "src/alpha/__init__.py"))
        self.passed(self.uv(clone, "sync"))
        self.assertFalse((self.alpha / ".venv").exists())
        self.assertEqual(self.packages(), self.before)

    def test_without_a_member_list_every_directory_keeps_its_own_environment(self):
        (self.state / "members").unlink()
        self.passed(self.uv(self.other, "sync"))
        self.assertEqual(self.prefix(self.other, "run"), str(self.other / ".venv"))

    def test_a_directory_that_is_absent_goes_to_uv_unchanged(self):
        arguments = ["--directory", self.home / "absent", "sync"]
        result, direct = self.uv(self.home, *arguments), self.run_in(self.home, UV, *arguments)
        self.assertNotEqual(direct.returncode, 0)
        self.assertEqual((result.returncode, result.stdout, result.stderr), (direct.returncode, direct.stdout, direct.stderr))

    def test_the_status_and_both_streams_are_those_of_uv(self):
        result = self.uv(self.alpha, "run", "python", "-c",
                         "import sys; print('out'); print('err', file=sys.stderr); sys.exit(7)")
        self.assertEqual((result.returncode, result.stdout, result.stderr), (7, "out\n", "err\n"))

    def test_run_with_a_package_uses_an_overlay(self):
        result = self.uv(self.alpha, "run", "--with-editable", self.other, "python", "-c", "import alpha, other")
        self.passed(result)
        self.assertFalse((self.alpha / ".venv").exists())
        self.assertEqual(self.packages(), self.before)

    def test_run_of_a_script_with_its_own_requirements_leaves_the_shared_environment(self):
        script = self.alpha / "tool.py"
        script.write_text('# /// script\n# requires-python = ">=3.14"\n# dependencies = []\n# ///\n' + PREFIX + "\n")
        self.assertNotEqual(self.passed(self.uv(self.alpha, "run", "--script", "tool.py")).strip(), str(self.host))
        self.assertFalse((self.alpha / ".venv").exists())
        self.assertEqual(self.packages(), self.before)

    def test_add_and_remove_edit_the_project_and_no_environment(self):
        self.passed(self.uv(self.alpha, "add", "--editable", self.other))
        self.assertIn("other", (self.alpha / "pyproject.toml").read_text().split("dependencies")[1].split("]")[0])
        self.assertIn('name = "other"', (self.alpha / "uv.lock").read_text())
        self.passed(self.uv(self.alpha, "remove", "other"))
        self.assertNotIn('name = "other"', (self.alpha / "uv.lock").read_text())
        self.assertFalse((self.alpha / ".venv").exists())
        self.assertEqual(self.packages(), self.before)

    def test_lock_tree_export_and_build_write_no_environment(self):
        beta = self.repos / "beta"
        (self.state / "members").write_text(f"{beta}\n")
        for arguments in (["lock"], ["tree"], ["export"], ["build"]):
            with self.subTest(arguments=arguments):
                self.passed(self.uv(beta, *arguments))
        self.assertTrue(list((beta / "dist").glob("beta-0*.whl")))
        self.assertFalse((beta / ".venv").exists())
        self.assertEqual(self.packages(), self.before)

    def test_pip_finds_no_environment_in_a_selected_checkout(self):
        for arguments in (["pip", "install", "-e", self.other], ["pip", "uninstall", "beta"]):
            with self.subTest(arguments=arguments):
                result = self.uv(self.alpha, *arguments)
                self.assertEqual(result.returncode, 2)
        self.assertEqual(self.packages(), self.before)

    def test_tool_and_uvx_use_the_tool_directory(self):
        self.assertEqual(self.passed(self.uv(self.alpha, "tool", "dir")).strip(), str(self.home / ".local/share/uv/tools"))
        self.passed(self.uv(self.alpha, "tool", "install", "--editable", self.other))
        self.assertTrue((self.home / ".local/share/uv/tools/other").is_dir())
        self.passed(self.run_in(self.alpha, "uvx", "--version"))
        self.assertEqual(self.packages(), self.before)


class Provisioned(Machine):
    """Members alpha (a package with a command), bare (virtual) and beta (not yet selected), defined and locked.

    bare names beta by a relative path, as ai/opencode names ai/scripts: uv writes such a path into the lock
    relative to the directory of the lock.
    """

    @prepared_once
    def setUp(self):
        super().setUp()
        self.alpha = self.member("alpha", commands=["alpha-tool"])
        self.beta = self.member("beta", commands=["beta-tool"])
        self.bare = self.member("bare", requires=["beta"], backend=None, sources={"beta": {"path": "../beta"}},
                                program="raise RuntimeError('never imported')\n")
        self.define("alpha\nbare\nbeta after owner/repository#1\n")

    def provision(self, *arguments):
        return self.run_in(self.home, SCRIPTS / "production-python", "--definition", self.definition, *arguments)

    def publish(self, *names, definition=None):
        """Moves checkouts to origin repositories and names these in the definition, with this host as the lock host.

        Each has a file:// address and permits a filter on a fetch, as GitHub does.

        Dropbox/repos has no copy of them afterwards, so a member that is found comes from its clone.
        """
        definition = definition or self.definition
        (self.home / ".gitconfig").write_text(GIT_IDENTITY)
        (self.home / "origins").mkdir()
        for name in names:
            origin = self.home / "origins" / name
            (self.repos / name).rename(origin)
            self.passed(self.run_in(origin, "git", "init", "--quiet"))
            self.passed(self.run_in(origin, "git", "config", "uploadpack.allowFilter", "true"))
            self.commit(origin)
        (definition / "lock-host").write_text(THIS_HOST + "\n")
        (definition / "repositories").write_text(
            "".join(f"{name} file://{self.home}/origins/{name} main\n" for name in names))
        return [self.home / "origins" / name for name in names]

    def commit(self, origin):
        self.passed(self.run_in(origin, "git", "add", "--all"))
        self.passed(self.run_in(origin, "git", "commit", "--quiet", "--message", "a commit"))

    def machine_state(self):
        files = {path.name: path.read_text() for path in (self.state / "members", self.state / "validated") if path.exists()}
        links = {path.name: str(path.readlink()) for path in self.bin.iterdir() if path.is_symlink()}
        return files, links

    def assert_fails(self, lines, state):
        """The failure lines, the list and the links as before, and no record of a pass."""
        result = self.provision()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual([line for line in result.stdout.splitlines() if line.startswith("failed: ")], lines)
        files, links = state
        self.assertEqual(self.machine_state(), ({name: text for name, text in files.items() if name != "validated"}, links))

    def assert_alpha_stops_being_a_member(self):
        """alpha leaves the members file: its entry goes at --sources, and the next provisioning has no such project."""
        self.assertTrue((self.sources / "alpha").exists())
        self.members.write_text("bare\nbeta after owner/repository#1\n")
        self.passed(self.write_sources())
        self.assertEqual(sorted(entry.name for entry in self.sources.iterdir()), ["bare", "beta"])
        self.define()
        self.passed(self.provision())
        self.assertEqual((self.state / "members").read_text(), f"{self.bare}\n")
        self.assertNotIn("alpha", self.packages())


class TestProvisioning(Provisioned):
    def test_a_pass_writes_the_list_the_links_and_the_record(self):
        result = self.provision()
        self.assertEqual(self.passed(result).splitlines()[-1],
                         f"production-python: {self.host}, 2 members, 1 commands linked")
        self.assertEqual((self.state / "members").read_text(), f"{self.alpha}\n{self.bare}\n")
        self.assertEqual((self.bin / "alpha-tool").readlink(), self.host / "bin/alpha-tool")
        self.assertFalse((self.bin / "beta-tool").exists())
        self.assertEqual(Path(self.passed(self.run_in(self.home, "alpha-tool", "--help")).strip()).resolve(),
                         self.alpha / "src/alpha/__init__.py")
        self.assertEqual((self.state / "validated").read_text(), self.passed(self.provision("--hash")))

    def test_the_member_list_holds_real_paths(self):
        (self.home / "Dropbox").rename(self.home / "Elsewhere")
        (self.home / "Dropbox").symlink_to(self.home / "Elsewhere")
        self.define()
        self.passed(self.provision())
        self.assertEqual((self.state / "members").read_text(),
                         f"{self.home}/Elsewhere/repos/alpha\n{self.home}/Elsewhere/repos/bare\n")

    def test_the_hash_follows_the_lock_the_members_file_and_each_member(self):
        first = self.passed(self.provision("--hash"))
        self.assertRegex(first, r"^[0-9a-f]{64}\n$")
        with (self.beta / "pyproject.toml").open("a") as file:
            file.write("# a change\n")
        second = self.passed(self.provision("--hash"))
        with self.members.open("a") as file:
            file.write("# a change\n")
        third = self.passed(self.provision("--hash"))
        with (self.definition / "uv.lock").open("a") as file:
            file.write("# a change\n")
        self.assertEqual(len({first, second, third, self.passed(self.provision("--hash"))}), 4)
        self.assertFalse((self.state / "members").exists())
        self.assertFalse(self.host.exists())

    def test_a_first_run_that_fails_leaves_the_machine_not_provisioned(self):
        (self.alpha / "src/alpha/__init__.py").write_text("def main():\n    raise SystemExit(5)\n")
        self.assert_fails(["failed: alpha-tool --help"], ({}, {"uv": str(UV), "uvx": str(UV.with_name("uvx"))}))
        self.assertFalse((self.state / "members").exists())

    def test_a_regular_file_in_the_place_of_a_link(self):
        (self.bin / "alpha-tool").write_text("#!/bin/sh\n")
        state = self.machine_state()
        self.assert_fails(["failed: ~/.local/bin/alpha-tool is not a link"], state)
        self.assertEqual((self.bin / "alpha-tool").read_text(), "#!/bin/sh\n")

    def test_validate_only_installs_elsewhere_and_writes_nothing_else(self):
        candidate = self.state / "venv.next"
        self.passed(self.provision("--environment", candidate, "--validate-only"))
        self.assertTrue((candidate / "bin/alpha-tool").exists())
        self.assertEqual(sorted(path.name for path in self.state.iterdir()),
                         ["sources", "venv.definition", "venv.next", "venv.next.definition"])
        self.assertFalse((self.bin / "alpha-tool").exists())

    def test_the_lock_check_follows_the_members(self):
        self.passed(self.provision("--lock-check"))
        text = (self.alpha / "pyproject.toml").read_text()
        (self.alpha / "pyproject.toml").write_text(text.replace("dependencies = []", 'dependencies = ["beta"]'))
        self.assertNotEqual(self.provision("--lock-check").returncode, 0)
        self.assertFalse(self.host.exists())

    def test_a_lock_provisions_from_a_definition_in_another_directory(self):
        elsewhere = self.home / "deep/er/checkout/production-python"
        shutil.copytree(self.definition, elsewhere)
        result = self.run_in(self.home, SCRIPTS / "production-python", "--definition", elsewhere)
        self.assertEqual(self.passed(result).splitlines()[-1],
                         f"production-python: {self.host}, 2 members, 1 commands linked")


class TestProvisionedMachine(Provisioned):
    """What a further run does on a machine that a first run has provisioned."""

    @prepared_once
    def setUp(self):
        super().setUp()
        self.passed(self.provision())

    def test_a_virtual_member_brings_its_requirements_and_is_not_installed_or_imported(self):
        names = [line.split()[0] for line in self.packages().splitlines()[2:]]
        self.assertEqual(names, ["alpha", "beta"])

    def test_the_link_of_a_project_that_stops_being_a_member_goes_and_its_checkout_stays(self):
        self.assertIn("alpha", self.packages())
        self.assert_alpha_stops_being_a_member()
        self.assertTrue((self.alpha / "pyproject.toml").is_file())
        self.assertFalse((self.home / ".local/share/Trash").exists())

    def test_a_second_run_changes_no_package(self):
        before, state = self.packages(), self.machine_state()
        self.assertEqual(self.passed(self.provision()).splitlines()[-1],
                         f"production-python: {self.host}, 2 members, 1 commands linked")
        self.assertEqual((self.packages(), self.machine_state()), (before, state))

    def test_a_command_that_fails_and_a_module_that_does_not_import(self):
        state = self.machine_state()
        (self.alpha / "src/alpha/__init__.py").write_text("def main():\n    raise SystemExit(5)\n")
        (self.beta / "src/beta/__init__.py").write_text("import absent_module\n")
        self.assert_fails(["failed: alpha-tool --help", "failed: import beta (beta)"], state)

    def test_a_selected_member_that_the_published_lock_lacks(self):
        state = self.machine_state()
        self.member("gamma")
        with self.members.open("a") as file:
            file.write("gamma\n")
        self.assert_fails(["failed: gamma is not in the published lock"], state)

    def test_an_absent_checkout(self):
        state = self.machine_state()
        shutil.rmtree(self.bare)
        result = self.provision()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stderr.strip(), "bare: no pyproject.toml")
        self.assertEqual(self.machine_state(), state)

    def test_a_lock_that_is_behind_a_member(self):
        before, state = self.packages(), self.machine_state()
        text = (self.alpha / "pyproject.toml").read_text()
        (self.alpha / "pyproject.toml").write_text(text.replace("dependencies = []", 'dependencies = ["beta"]'))
        result = self.provision()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual((self.packages(), self.machine_state()), (before, state))


class TestSources(Provisioned):
    """Where the members come from on the lock host and on every other host."""

    def test_on_another_host_each_entry_is_a_link_to_the_checkout(self):
        origin, = self.publish("beta")
        self.passed(self.write_sources())
        origin.rename(self.beta)
        self.assertFalse((self.sources / "beta").is_symlink())
        (self.definition / "lock-host").write_text("another-host\n")
        self.passed(self.provision())
        self.assertEqual({entry.name: entry.readlink() for entry in self.sources.iterdir()},
                         {"alpha": self.alpha, "bare": self.bare, "beta": self.beta})
        self.assertEqual((self.state / "members").read_text(), f"{self.alpha}\n{self.bare}\n")

    def test_on_the_lock_host_a_named_repository_is_a_clone_and_the_environment_imports_from_it(self):
        self.publish("alpha")
        self.passed(self.provision())
        clone = self.sources / "alpha"
        self.assertEqual((self.state / "members").read_text(), f"{clone}\n{self.bare}\n")
        self.assertEqual(self.passed(self.run_in(self.home, "alpha-tool", "--help")).strip(),
                         str(clone / "src/alpha/__init__.py"))
        self.assertEqual((self.sources / "bare").readlink(), self.bare)

    def test_removing_a_former_member_discards_only_its_clean_clone(self):
        origin, = self.publish("alpha")
        self.passed(self.write_sources())
        self.assert_alpha_stops_being_a_member()
        self.assertFalse((self.home / ".local/share/Trash").exists())
        self.assertTrue((origin / "pyproject.toml").is_file())

    def test_a_former_member_with_unpublished_work_needs_reconciliation(self):
        self.publish("alpha")
        self.passed(self.write_sources())
        draft = self.sources / "alpha/draft"
        draft.write_text("unfinished")
        self.members.write_text("bare\nbeta after owner/repository#1\n")
        self.assertNotEqual(self.write_sources().returncode, 0)
        self.assertEqual(draft.read_text(), "unfinished")

    def test_a_clone_follows_its_branch_and_loses_a_local_change(self):
        origin, = self.publish("alpha")
        self.passed(self.write_sources())
        published, local = origin / "src/alpha/__init__.py", self.sources / "alpha/src/alpha/__init__.py"
        for text in ("VERSION = 2\n", "VERSION = 3\n"):
            published.write_text(text)
            self.commit(origin)
            local.write_text("left by a person\n")
            self.passed(self.write_sources())
            self.assertEqual(local.read_text(), text)

    def test_a_repository_that_cannot_be_fetched_is_named_and_the_others_are_still_fetched(self):
        alpha, beta = self.publish("alpha", "beta")
        self.passed(self.write_sources())
        shutil.rmtree(alpha)
        (beta / "src/beta/__init__.py").write_text("VERSION = 2\n")
        self.commit(beta)
        result = self.write_sources()
        self.assertEqual(result.returncode, 1)
        self.assertIn(f"production-python: cannot fetch alpha from file://{alpha}\n", result.stderr)
        self.assertEqual((self.sources / "beta/src/beta/__init__.py").read_text(), "VERSION = 2\n")

    def test_a_new_commit_brings_the_clone_only_the_files_that_it_changes(self):
        """The files are more than fetch.unpackLimit, so Git keeps the pack of a fetch as it came, and no maintenance
        folds the packs together before they are measured."""
        origin, = self.publish("alpha")
        with (self.home / ".gitconfig").open("a") as file:
            file.write("[maintenance]\n\tauto = false\n")
        large = 1_000_000
        (origin / "large").write_bytes(os.urandom(large))
        for number in range(120):
            (origin / f"small-{number}").write_text(f"{number}\n")
        self.commit(origin)
        self.passed(self.write_sources())
        clone = self.sources / "alpha"
        self.assertEqual((clone / "large").read_bytes(), (origin / "large").read_bytes())
        before = self.size_of_the_object_store(clone)
        (origin / "small-0").write_text("changed\n")
        self.commit(origin)
        self.passed(self.write_sources())
        revisions = [self.passed(self.run_in(repository, "git", "rev-parse", "HEAD")) for repository in (clone, origin)]
        self.assertEqual(revisions[0], revisions[1])
        self.assertEqual((clone / "small-0").read_text(), "changed\n")
        self.assertLess(self.size_of_the_object_store(clone) - before, large)

    def size_of_the_object_store(self, clone):
        return sum(path.stat().st_size for path in (clone / ".git/objects").rglob("*") if path.is_file())


class TestCheckoutsThatFollow(Provisioned):
    """A host that is not the lock host brings its checkouts forward to their published branches."""

    def publish_with_checkouts(self, *names):
        origins = self.publish(*names)
        for name, origin in zip(names, origins):
            self.passed(self.run_in(self.home, "git", "clone", "--quiet", origin, self.repos / name))
        (self.definition / "lock-host").write_text("another-host\n")
        return origins

    def publish_a_new_version(self, *origins):
        for origin in origins:
            (origin / "src" / origin.name / "__init__.py").write_text("VERSION = 2\n")
            self.commit(origin)

    def revision(self, repository, name="HEAD"):
        return self.passed(self.run_in(repository, "git", "rev-parse", name)).strip()

    def test_a_checkout_behind_its_branch_is_brought_forward_and_keeps_its_own_work(self):
        alpha, beta = self.publish_with_checkouts("alpha", "beta")
        self.publish_a_new_version(alpha)
        (self.alpha / "pyproject.toml").write_text("a local change\n")
        (self.beta / "own.txt").write_text("not yet published\n")
        self.commit(self.beta)
        own = self.revision(self.beta)
        result = self.write_sources()
        self.assertEqual((result.returncode, result.stderr), (0, ""))
        self.assertEqual(self.revision(self.alpha), self.revision(alpha))
        self.assertEqual((self.sources / "alpha/src/alpha/__init__.py").read_text(), "VERSION = 2\n")
        self.assertEqual((self.alpha / "pyproject.toml").read_text(), "a local change\n")
        self.assertEqual(self.revision(self.beta), own)

    def test_a_checkout_that_cannot_follow_stays_as_it_is_and_is_named_with_the_cause(self):
        origins = self.publish_with_checkouts("alpha", "bare", "beta")
        self.passed(self.run_in(self.alpha, "git", "switch", "--quiet", "--create", "topic"))
        (self.bare / "own.txt").write_text("not yet published\n")
        self.commit(self.bare)
        changed = self.beta / "src/beta/__init__.py"
        changed.write_text("a local change\n")
        checkouts = (self.alpha, self.bare, self.beta)
        before = [self.revision(checkout) for checkout in checkouts]
        self.publish_a_new_version(*origins)
        result = self.write_sources()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([line for line in result.stderr.splitlines() if line.startswith("production-python: ")],
                         ["production-python: alpha stays as it is: on topic, not on main",
                          "production-python: bare stays as it is: 1 commits of its own beside 1 new of origin/main",
                          "production-python: beta stays as it is: local changes stand in the way of origin/main"])
        self.assertEqual([self.revision(checkout) for checkout in checkouts], before)
        self.assertEqual(changed.read_text(), "a local change\n")
        self.assertEqual([self.revision(checkout, "origin/main") for checkout in checkouts],
                         [self.revision(origin) for origin in origins])

    def test_a_checkout_without_a_reachable_repository_is_named_and_the_others_still_follow(self):
        alpha, bare, beta = self.publish_with_checkouts("alpha", "bare", "beta")
        self.publish_a_new_version(beta)
        shutil.rmtree(alpha)
        shutil.rmtree(self.bare / ".git")
        result = self.write_sources()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([line for line in result.stderr.splitlines() if line.startswith("production-python: ")],
                         [f"production-python: alpha stays as it is: cannot fetch main from file://{alpha}",
                          "production-python: bare stays as it is: no Git checkout"])
        self.assertEqual(self.revision(self.beta), self.revision(beta))

    def test_a_checkout_that_the_definition_does_not_name_is_not_fetched(self):
        origin, = self.publish_with_checkouts("alpha")
        (self.definition / "repositories").write_text("")
        before = self.revision(self.alpha)
        self.publish_a_new_version(origin)
        result = self.write_sources()
        self.assertEqual((result.returncode, result.stderr), (0, ""))
        self.assertEqual([self.revision(self.alpha, name) for name in ("HEAD", "origin/main")], [before, before])


class TestRetirement(Provisioned):
    @prepared_once
    def setUp(self):
        super().setUp()
        self.tools = self.home / ".local/share/uv/tools"
        for checkout in (self.alpha, self.beta):
            self.passed(self.run_in(self.home, UV, "tool", "install", "--editable", checkout))
        self.tool_from_an_index("bare")
        for checkout in (self.alpha, self.bare, self.beta):
            self.passed(self.run_in(checkout, UV, "venv"))
        self.passed(self.provision())

    def tool_from_an_index(self, name):
        """A tool that has the name of a member and came from an index: its receipt names no directory."""
        (self.tools / name).mkdir()
        (self.tools / name / "uv-receipt.toml").write_text(
            f'[tool]\nrequirements = [{{ name = "{name}" }}]\nentrypoints = []\n')

    def retire(self):
        return self.run_in(self.home, SCRIPTS / "production-python-retire", "--definition", self.definition)

    def test_selected_members_run_from_the_shared_environment_after_retirement(self):
        result = self.retire()
        self.assertEqual(self.passed(result).splitlines(),
                         [f"retired: {self.tools / 'alpha'}", f"retired: {self.alpha / '.venv'}",
                          f"retired: {self.bare / '.venv'}"])
        self.assertEqual(sorted(path.name for path in self.tools.iterdir() if path.is_dir()), ["bare", "beta"])
        self.assertTrue((self.beta / ".venv").is_dir())
        listed = self.passed(self.run_in(self.home, UV, "tool", "list"))
        self.assertNotIn("alpha", listed)
        self.assertIn("beta", listed)
        self.assertEqual(Path(self.passed(self.run_in(self.home, "alpha-tool", "--help")).strip()).resolve(),
                         self.alpha / "src/alpha/__init__.py")
        again = self.retire()
        self.assertEqual((again.returncode, again.stdout, again.stderr), (0, "", ""))

    def test_without_a_record_of_the_present_state_nothing_moves(self):
        with (self.beta / "pyproject.toml").open("a") as file:
            file.write("# a change after the validation\n")
        result = self.retire()
        self.assertEqual((result.returncode, result.stdout), (1, ""))
        (self.state / "validated").unlink()
        self.assertEqual(self.retire().returncode, 1)
        self.assertFalse((self.home / ".local/share/Trash").exists())
        self.assertTrue((self.alpha / ".venv").is_dir())

    def test_an_environment_that_a_process_uses_stays_and_the_others_go(self):
        user = subprocess.Popen([self.alpha / ".venv/bin/python", "-c", "import time; time.sleep(60)"])
        self.addCleanup(user.wait)
        self.addCleanup(user.kill)
        result = self.retire()
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertEqual(result.stdout.splitlines(),
                         [f"retired: {self.tools / 'alpha'}", f"in use, retry later: {self.alpha / '.venv'} ({user.pid})",
                          f"retired: {self.bare / '.venv'}"])
        self.assertTrue((self.alpha / ".venv").is_dir())
        user.kill()
        user.wait()
        self.assertEqual(self.passed(self.retire()), f"retired: {self.alpha / '.venv'}\n")

    def test_a_command_of_the_tool_that_was_not_linked_anew_is_removed(self):
        (self.bin / "alpha-old").symlink_to(self.tools / "alpha/bin/alpha-tool")
        receipt = self.tools / "alpha/uv-receipt.toml"
        receipt.write_text(receipt.read_text().replace(
            "entrypoints = [", f'entrypoints = [\n    {{ name = "alpha-old", install-path = "{self.bin}/alpha-old", from = "alpha" }},'))
        self.passed(self.retire())
        self.assertFalse((self.bin / "alpha-old").is_symlink())
        self.assertTrue((self.bin / "alpha-tool").exists())

    def test_after_a_validation_that_failed_nothing_moves(self):
        (self.alpha / "src/alpha/__init__.py").write_text("def main():\n    raise SystemExit(5)\n")
        self.assertEqual(self.provision().returncode, 1)
        result = self.retire()
        self.assertEqual((result.returncode, result.stdout), (1, ""))
        self.assertTrue((self.alpha / ".venv").is_dir())
        self.assertFalse((self.home / ".local/share/Trash").exists())


class Published(Provisioned):
    """A machine whose production checkout of this repository is a clone that production-sync keeps.

    Its programs do not reach the systemd manager of the person who runs the cases: the variables that lead to
    its bus are absent, and so is the wrapper of systemctl under /run/user that sets them in an agent's session.
    """

    def setUp(self):
        super().setUp()
        kept = {key: value for key, value in self.env.items() if not key.startswith(("XDG_RUNTIME_", "DBUS_"))}
        programs = [directory for directory in kept["PATH"].split(":") if not directory.startswith("/run/user/")]
        self.env = kept | {"PATH": ":".join(programs)}

    def published_checkout(self, lock_host=None):
        """A clone of a repository that holds the scripts and the definition, as production-sync keeps it.

        It has no spec-kit/workflows/formal, so the sync builds no workflow engine.
        """
        (self.home / ".gitconfig").write_text(GIT_IDENTITY)
        for name in ("ai", "openmath-status"):
            origin = self.home / "origin" / name
            origin.mkdir(parents=True)
            (origin / ".gitignore").write_text(".lake/\n")
            if name == "ai":
                (origin / "scripts").mkdir()
                for script in ("production_python_definition.py", "production-python", "production-python-lock"):
                    shutil.copy(SCRIPTS / script, origin / "scripts" / script)
                shutil.copytree(self.definition, origin / "production-python")
                if lock_host:
                    (origin / "production-python/lock-host").write_text(lock_host + "\n")
            for arguments in (["init", "--quiet"], ["add", "--all"], ["commit", "--quiet", "--message", "first"]):
                self.passed(self.run_in(origin, "git", *arguments))
            self.passed(self.run_in(self.home, "git", "clone", "--quiet", origin, self.repos / name))
        return self.repos / "ai"

    def run_sync(self):
        return self.run_in(self.home, SCRIPTS / "production-sync")

    def sync(self):
        result = self.run_sync()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout

    def tools(self):
        directory = self.home / ".local/share/uv/tools"
        return sorted(path.name for path in directory.iterdir() if path.is_dir()) if directory.exists() else []


class TestInstallAndSync(Published):
    """On a provisioned machine nothing installs the tools of selected members, and the sync provisions."""

    def checkout_with_the_recipes(self):
        """A throwaway checkout with the justfile of this repository and the skill CLI project."""
        checkout = self.home / "checkout"
        for path, name, command in (("opencode/scripts/skill", "skill-cli", "skill-cli"),):
            module = name.replace("-", "_")
            (checkout / path / "src" / module).mkdir(parents=True)
            (checkout / path / "src" / module / "__init__.py").write_text(PROGRAM)
            (checkout / path / "pyproject.toml").write_text(
                f'[project]\nname = "{name}"\nversion = "0"\nrequires-python = ">=3.14"\n'
                f'\n[project.scripts]\n{command} = "{module}:main"\n'
                '\n[build-system]\nrequires = ["uv_build"]\nbuild-backend = "uv_build"\n')
        (checkout / "opencode/scripts/skill/config.toml").write_text("")
        shutil.copy(REPO / "justfile", checkout / "justfile")
        return checkout

    def recipes(self):
        checkout = self.checkout_with_the_recipes()
        for name in ("_install-skill-cli",):
            self.passed(self.run_in(self.home, "just", "--justfile", checkout / "justfile", name, REPO=str(checkout)))

    def test_the_recipes_install_the_skill_cli_on_a_machine_without_a_member_list(self):
        self.recipes()
        self.assertEqual(self.tools(), ["skill-cli"])
        for command in ("skill-cli",):
            self.passed(self.run_in(self.home, command, "--help"))

    def test_the_recipes_install_nothing_on_a_provisioned_machine(self):
        self.passed(self.provision())
        self.recipes()
        self.assertEqual(self.tools(), [])
        self.assertTrue((self.home / ".config/skill/config.toml").is_file())

    def test_the_sync_provisions_nothing_without_a_member_list(self):
        checkout = self.published_checkout()
        lock = (checkout / "production-python/uv.lock").read_text()
        shutil.rmtree(self.sources)
        self.assertEqual(self.sync(), "")
        self.assertFalse(self.sources.exists())
        self.assertEqual(self.tools(), [])
        self.assertFalse((self.state / "members").exists())
        self.assertFalse(self.host.exists())
        self.assertEqual((checkout / "production-python/uv.lock").read_text(), lock)

    def test_the_sync_of_a_provisioned_machine_installs_no_tool_and_provisions_when_the_record_is_behind(self):
        checkout = self.published_checkout()
        lock = (checkout / "production-python/uv.lock").read_text()
        self.passed(self.run_in(self.home, checkout / "scripts/production-python"))
        packages, record = self.packages(), (self.state / "validated").read_text()
        self.assertNotIn("production-python:", self.sync())
        self.assertEqual((self.tools(), self.packages(), (self.state / "validated").read_text()), ([], packages, record))
        with (self.beta / "pyproject.toml").open("a") as file:
            file.write("\n[tool.other]\nkey = 1\n")
        self.assertIn(f"production-python: {self.host}, 2 members, 1 commands linked", self.sync())
        self.assertNotEqual((self.state / "validated").read_text(), record)
        self.assertEqual((self.tools(), self.packages()), ([], packages))
        self.assertEqual((checkout / "production-python/uv.lock").read_text(), lock)

    def test_the_sync_reports_a_provisioning_that_fails_and_tries_again_until_one_passes(self):
        checkout = self.published_checkout()
        self.passed(self.run_in(self.home, checkout / "scripts/production-python"))
        record = (self.state / "validated").read_text()
        (self.alpha / "src/alpha/__init__.py").write_text("def main():\n    raise SystemExit(5)\n")
        with (self.beta / "pyproject.toml").open("a") as file:
            file.write("\n[tool.other]\nkey = 1\n")
        result = self.run_sync()
        self.assertEqual(result.returncode, 1)
        self.assertIn("failed: alpha-tool --help", result.stdout)
        self.assertFalse((self.state / "validated").exists())
        self.assertIn("failed: alpha-tool --help", self.run_sync().stdout)
        (self.alpha / "src/alpha/__init__.py").write_text(PROGRAM)
        self.assertIn(f"production-python: {self.host}, 2 members, 1 commands linked", self.sync())
        self.assertNotEqual((self.state / "validated").read_text(), record)


class TestLockJob(Published):
    """The job runs from a checkout of a repository that holds the scripts and the definition."""

    @prepared_once
    def setUp(self):
        super().setUp()
        (self.home / ".gitconfig").write_text(GIT_IDENTITY)
        self.work = self.home / "work"
        self.origin = self.home / "origin.git"
        (self.work / "scripts").mkdir(parents=True)
        for name in ("production_python_definition.py", "production-python", "production-python-lock"):
            shutil.copy(SCRIPTS / name, self.work / "scripts" / name)
        shutil.copytree(self.definition, self.work / "production-python")
        self.git(self.home, "init", "--quiet", "--bare", self.origin)
        for arguments in (["init", "--quiet"], ["add", "."], ["commit", "--quiet", "--message", "first"],
                          ["remote", "add", "origin", self.origin], ["push", "--quiet", "origin", "main"]):
            self.git(self.work, *arguments)
        self.clone = self.state / "lock-clone"
        self.published = self.git(self.origin, "rev-parse", "main")

    def git(self, where, *arguments):
        return self.passed(self.run_in(where, "git", *arguments)).strip()

    def job(self):
        self.guard_git()
        return self.run_in(self.home, self.work / "scripts/production-python-lock")

    def guard_git(self):
        """The Git guard of this repository in small: it refuses a commit and a push without the flag for direct work."""
        hooks = self.home / "guard-hooks"
        if hooks.exists():
            return
        hooks.mkdir()
        for name in ("pre-commit", "pre-push"):
            (hooks / name).write_text(f'#!/bin/sh\n[ "$SPECKIT_TRIVIAL" = 1 ] && exit 0\necho "guard: {name} outside a workflow step" >&2\nexit 1\n')
            (hooks / name).chmod(0o755)
        with (self.home / ".gitconfig").open("a") as file:
            file.write(f"[core]\n\thooksPath = {hooks}\n")

    def require(self, checkout, *requirements, sources=None):
        text = (checkout / "pyproject.toml").read_text().replace("dependencies = []", f"dependencies = {toml(list(requirements))}")
        if sources:
            text += "\n[tool.uv.sources]\n" + "".join(f"{key} = {toml(value)}\n" for key, value in sources.items())
        (checkout / "pyproject.toml").write_text(text)

    def assert_nothing_published(self):
        self.assertEqual(self.git(self.origin, "rev-parse", "main"), self.published)
        self.assertEqual(self.git(self.clone, "status", "--porcelain"), "")
        self.assertEqual(self.git(self.clone, "rev-parse", "HEAD"), self.published)
        self.assertFalse((self.state / "venv.next").exists())

    def test_no_change_publishes_nothing(self):
        result = self.job()
        self.assertEqual(self.passed(result).splitlines()[-1], "production-python-lock: no change")
        self.assert_nothing_published()

    def test_a_changed_requirement_of_a_member_is_published(self):
        self.require(self.alpha, "beta")
        result = self.job()
        commit = self.git(self.origin, "rev-parse", "--short", "main")
        self.assertEqual(self.passed(result).splitlines()[-1], f"production-python-lock: published {commit}")
        self.assertNotEqual(self.git(self.origin, "rev-parse", "main"), self.published)
        self.assertEqual(self.git(self.origin, "show", "--format=", "--name-only", "main"), "production-python/uv.lock")
        lock = self.git(self.origin, "show", "main:production-python/uv.lock")
        self.assertIn('name = "alpha"\nversion = "0"\nsource = { editable = "' + str(self.sources / "alpha") + '" }\ndependencies = [\n    { name = "beta" },', lock)
        self.assertFalse((self.state / "venv.next").exists())
        self.assertFalse(self.host.exists())
        self.assertEqual(self.passed(self.job()).splitlines()[-1], "production-python-lock: no change")

    def test_a_published_lock_provisions_from_a_checkout_in_another_directory(self):
        self.require(self.alpha, "beta")
        self.passed(self.job())
        self.git(self.work, "pull", "--quiet", "origin", "main")
        self.passed(self.run_in(self.home, self.work / "scripts/production-python", "--lock-check"))
        result = self.run_in(self.home, self.work / "scripts/production-python")
        self.assertEqual(self.passed(result).splitlines()[-1],
                         f"production-python: {self.host}, 2 members, 1 commands linked")

    def test_a_new_member_is_published_with_the_definition(self):
        self.member("gamma")
        with (self.work / "production-python/members").open("a") as file:
            file.write("gamma\n")
        self.git(self.work, "commit", "--quiet", "--all", "--message", "a member")
        self.git(self.work, "push", "--quiet", "origin", "main")
        self.passed(self.job())
        self.assertEqual(self.git(self.origin, "show", "--format=", "--name-only", "main").split(),
                         ["production-python/pyproject.toml", "production-python/uv.lock"])
        self.assertIn(f'gamma = {{ path = "{self.sources}/gamma", editable = true }}',
                      self.git(self.origin, "show", "main:production-python/pyproject.toml"))

    def test_a_conflict_between_two_members_leaves_the_published_lock(self):
        for checkout in (self.alpha, self.beta):
            self.member(f"{checkout.name}/other", "other")
            self.require(checkout, "other", sources={"other": {"path": "other"}})
        result = self.job()
        self.assertNotEqual(result.returncode, 0)
        self.assert_nothing_published()

    def test_a_failed_validation_leaves_the_published_lock(self):
        self.require(self.alpha, "beta")
        (self.alpha / "src/alpha/__init__.py").write_text("def main():\n    raise SystemExit(5)\n")
        result = self.job()
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertEqual(result.stdout.splitlines()[-1], "failed: alpha-tool --help")
        self.assert_nothing_published()

    def test_a_refused_push_leaves_the_clone_at_the_published_commit(self):
        self.require(self.alpha, "beta")
        self.guard_git()
        hook = self.home / "guard-hooks/pre-receive"
        hook.write_text("#!/bin/sh\nexit 1\n")
        hook.chmod(0o755)
        result = self.job()
        self.assertNotEqual(result.returncode, 0)
        self.assert_nothing_published()

    def test_a_clone_with_a_local_change_is_not_used(self):
        self.passed(self.job())
        (self.clone / "note").write_text("left by a person\n")
        result = self.job()
        self.assertEqual((result.returncode, result.stdout), (1, ""))
        self.assertEqual((self.clone / "note").read_text(), "left by a person\n")

    def asked_for_the_lock_job(self):
        return (self.state / "lock-requested").exists()

    def test_the_sync_on_the_lock_host_asks_for_no_job_while_the_lock_fits_the_members(self):
        self.published_checkout(THIS_HOST)
        self.sync()
        self.assertFalse(self.asked_for_the_lock_job())

    def test_the_sync_on_the_lock_host_asks_for_the_job_when_a_member_has_a_new_requirement(self):
        self.published_checkout(THIS_HOST)
        self.require(self.alpha, "beta")
        self.sync()
        self.assertTrue(self.asked_for_the_lock_job())

    def test_the_sync_on_the_lock_host_asks_for_the_job_when_the_definition_is_behind_the_members(self):
        self.published_checkout(THIS_HOST)
        text = (self.beta / "pyproject.toml").read_text()
        (self.beta / "pyproject.toml").write_text(text + "\n[tool.uv]\npackage = false\n")
        self.sync()
        self.assertTrue(self.asked_for_the_lock_job())

    def test_the_sync_on_the_lock_host_names_an_absent_checkout_and_asks_for_nothing(self):
        self.published_checkout(THIS_HOST)
        shutil.rmtree(self.bare)
        result = self.run_sync()
        self.assertEqual(result.returncode, 1)
        self.assertIn("bare: no pyproject.toml", result.stderr)
        self.assertFalse(self.asked_for_the_lock_job())

    def test_the_sync_on_the_lock_host_reads_a_new_requirement_from_the_clone(self):
        origin, = self.publish("alpha")
        self.published_checkout(THIS_HOST)
        self.sync()
        self.assertFalse(self.asked_for_the_lock_job())
        self.require(origin, "beta")
        self.commit(origin)
        self.sync()
        self.assertTrue(self.asked_for_the_lock_job())

    def test_the_job_on_the_lock_host_publishes_a_requirement_that_it_reads_from_the_clone(self):
        origin, = self.publish("alpha", definition=self.work / "production-python")
        self.require(origin, "beta")
        self.commit(origin)
        self.commit(self.work)
        self.git(self.work, "push", "--quiet", "origin", "main")
        self.passed(self.job())
        lock = self.git(self.origin, "show", "main:production-python/uv.lock")
        self.assertIn('name = "alpha"\nversion = "0"\nsource = { editable = "' + str(self.sources / "alpha") + '" }\ndependencies = [\n    { name = "beta" },', lock)

    def test_the_sync_on_another_host_asks_for_no_job(self):
        self.published_checkout("another-host")
        self.require(self.alpha, "beta")
        self.sync()
        self.assertFalse(self.asked_for_the_lock_job())


class TestRackInstall(Machine):
    def install(self, lock_host):
        checkout = self.home / "checkout"
        (checkout / "production-python").mkdir(parents=True)
        (checkout / "production-python/lock-host").write_text(lock_host + "\n")
        shutil.copy(REPO / "justfile", checkout / "justfile")
        self.passed(self.run_in(self.home, "just", "--justfile", checkout / "justfile", "_install-production-python-host",
                                REPO=str(checkout)))

    def test_on_the_lock_host_the_user_manager_gets_local_bin_first_on_its_path(self):
        self.install(THIS_HOST)
        self.assertEqual((self.home / ".config/environment.d/10-local-bin.conf").read_text(),
                         f"PATH={self.home}/.local/bin:$PATH\n")

    def test_on_another_host_nothing_is_written(self):
        self.install("another-host")
        self.assertFalse((self.home / ".config/environment.d").exists())


class TestPinCheck(Machine):
    """Each kind of pin, with and without its entry in [tool.pins]."""

    def check(self, body, tracked="pkg/pyproject.toml"):
        project = self.home / "project"
        (project / "pkg").mkdir(parents=True, exist_ok=True)
        (project / "pkg/pyproject.toml").write_text('[project]\nname = "pkg"\n' + body)
        self.passed(self.run_in(project, "git", "init", "--quiet"))
        if tracked:
            self.passed(self.run_in(project, "git", "add", tracked))
        result = self.run_in(self.home, sys.executable, SCRIPTS / "pin_check.py", project)
        self.assertEqual(result.returncode, 1 if result.stdout else 0, result.stderr)
        return [line.removeprefix("pkg/pyproject.toml:") for line in result.stdout.splitlines()]

    def test_requirements(self):
        self.assertEqual(self.check('''dependencies = [
    "one==1.0",
    "Two_x==2.0",
    "three<3",
    "four>=4",
    "five~=5.1",
    "six>=1,<=2; python_version < '3.15'",
    "seven!=7.1",
]

[tool.pins.two-x]
reason = "two-x 3 drops the interface that pkg calls."
remove-when = "pkg uses the new interface"

[tool.pins.three]
reason = "three 3 is broken on Python 3.14."

[tool.pins.five]
reason = "five 5.2 loses data (five issue 9)."
remove-when = "five 5.3 is out"
'''), ["4: exact version: one==1.0: no reason in [tool.pins.one]",
       "6: upper bound: three<3: no removal condition in [tool.pins.three]",
       "9: upper bound: six>=1,<=2; python_version < '3.15': no reason in [tool.pins.six]"])

    def test_every_table_that_holds_requirements(self):
        self.assertEqual(self.check('''dependencies = ["a==1", "b<2"]

[project.optional-dependencies]
more = ["c==1"]

[dependency-groups]
dev = ["d==1", {include-group = "test"}]
test = ["a==1"]

[build-system]
requires = ["e<2"]

[tool.uv]
constraint-dependencies = ["f==1"]
override-dependencies = ["g==1"]

[tool.pins]
a = { reason = "a 2 needs a newer Python.", remove-when = "pkg needs that Python too" }
'''), ["3: upper bound: b<2: no reason in [tool.pins.b]",
       "6: exact version: c==1: no reason in [tool.pins.c]", "9: exact version: d==1: no reason in [tool.pins.d]",
       "13: upper bound: e<2: no reason in [tool.pins.e]",
       "16: exact version: f==1: no reason in [tool.pins.f]", "17: exact version: g==1: no reason in [tool.pins.g]"])

    def test_requires_python_and_the_release_cooldown(self):
        self.assertEqual(self.check('''requires-python = ">=3.12,<3.15"

[tool.uv]
exclude-newer = "2026-12-01T00:00:00Z"
'''), ["3: requires-python: >=3.12,<3.15: no reason in [tool.pins.requires-python]",
       "6: exclude-newer: 2026-12-01T00:00:00Z: no reason in [tool.pins.exclude-newer]"])
        self.assertEqual(self.check('''requires-python = ">=3.12,<3.15"

[tool.uv]
exclude-newer = "2026-12-01T00:00:00Z"

[tool.pins.requires-python]
reason = "pkg calls an interface that 3.15 removes."
remove-when = "pkg has left that interface"

[tool.pins.exclude-newer]
reason = "The index served a broken release on 2026-12-02."
'''), ["6: exclude-newer: 2026-12-01T00:00:00Z: no removal condition in [tool.pins.exclude-newer]"])
        self.assertEqual(self.check('requires-python = ">=3.14"\n'), [])

    def test_sources(self):
        self.assertEqual(self.check('''dependencies = ["p", "q", "r", "s", "t", "u", "v"]

[tool.uv.sources]
p = { path = "../p", editable = true }
q = { git = "https://example.invalid/q", rev = "abc1234" }
r = { git = "https://example.invalid/r", branch = "main" }
s = { git = "https://example.invalid/s" }
t = { git = "https://example.invalid/t", tag = "v1" }
u = { url = "https://example.invalid/u.whl" }
v = { git = "https://example.invalid/v", rev = "0123abc" }

[tool.pins]
s = { reason = "s has no release on an index." }
t = { reason = "t 2 needs Python 3.15.", remove-when = "pkg runs on Python 3.15" }
u = { reason = "The archive is the only form of u." }
v = { reason = "v 3 is not on the index yet." }
'''), ["7: rev: q abc1234: no reason in [tool.pins.q]",
       "8: direct reference: r https://example.invalid/r: no reason in [tool.pins.r]",
       "12: rev: v 0123abc: no removal condition in [tool.pins.v]"])

    def test_direct_references(self):
        self.assertEqual(self.check('''dependencies = [
    "one @ git+https://example.invalid/one",
    "two @ git+https://example.invalid/two@main",
    "three @ git+https://example.invalid/three@0123456789abcdef",
    "four @ git+https://example.invalid/four@v1.2",
    "five @ https://example.invalid/five-1.0.tar.gz#sha256=00",
]

[tool.pins]
two = { reason = "No release on an index." }
three = { reason = "No release on an index." }
four = { reason = "No release on an index." }
five = { reason = "five 2 is not released." }
'''), ["4: direct reference: one @ git+https://example.invalid/one: no reason in [tool.pins.one]",
       "6: rev: three @ git+https://example.invalid/three@0123456789abcdef: no removal condition in [tool.pins.three]",
       "7: tag: four @ git+https://example.invalid/four@v1.2: no removal condition in [tool.pins.four]"])

    def test_a_reason_without_its_pin_is_printed(self):
        self.assertEqual(self.check('''dependencies = ["one>=1"]

[tool.pins.one]
reason = "one 2 was broken."
remove-when = "one 2.1 is out"
'''), ["5: [tool.pins.one]: no such pin"])

    def test_a_file_that_git_does_not_track_is_not_read(self):
        self.assertEqual(self.check('dependencies = ["one==1.0"]\n', tracked=None), [])

    def test_the_generated_definition_is_not_read(self):
        self.assertEqual(self.check('dependencies = ["one==1.0"]\n\n[tool.production-python]\ngenerated-by = "a generator"\n'), [])


if __name__ == "__main__":
    unittest.main()
