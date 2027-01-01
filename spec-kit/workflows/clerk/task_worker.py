"""Host side of a single Spec Kit implementation worker.

The model socket is the only network service in the worker namespace.
Account for each generation before admitting another, even on a retry.
"""

import fcntl
import hashlib
import http.client
import json
import os
import re
import shutil
import socketserver
import subprocess
import sys
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import reviewers


def save(path, data):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as file:
        file.write(json.dumps(data, sort_keys=True).encode())
        file.flush()
        os.fsync(file.fileno())
    os.replace(file.name, path)


class Meter:
    """One owner per task across bindings. An interrupted request stays reserved."""

    def __init__(self, path, limit):
        self.path = path
        self.limit = limit
        self.data = json.loads(path.read_text()) if path.exists() else {"generated": 0}
        self.stopped = threading.Event()
        if self.data.get("pending") or self.remaining <= 0:
            self.stopped.set()

    @property
    def remaining(self):
        return self.limit - self.data["generated"]

    def generate(self, request, send):
        if self.stopped.is_set():
            raise ValueError("Generation unavailable")
        cap = self.remaining
        for key in ("max_tokens", "max_completion_tokens"):
            requested = request.get(key)
            if type(requested) is int and requested > 0:
                cap = min(cap, requested)
        self.data.update(pending=cap)
        save(self.path, self.data)
        try:
            reply = send(request, cap)
            used = reply["usage"]["completion_tokens"]
            if type(used) is not int or not 0 < used <= cap:
                raise ValueError("Missing or inconsistent generation count")
            self.data["generated"] += used
            del self.data["pending"]
            save(self.path, self.data)
            return reply
        finally:
            if self.data.get("pending") or self.remaining <= 0:
                self.stopped.set()


def provider(model):
    if not model.startswith("openmathos/"):
        raise ValueError("No compatible task runner for this model")
    secret = reviewers.call([*reviewers.DIRENV, "/usr/bin/printenv", "OPENMATH_OS_API_KEY"])
    if secret.returncode or not secret.stdout.strip():
        raise ValueError("OpenMath login unavailable")

    def send(request, cap):
        payload = {k: request[k] for k in ("messages", "tools", "tool_choice", "temperature", "top_p") if k in request}
        payload.update(model=model.split("/", 1)[1], max_tokens=cap, stream=False, n=1)
        connection = http.client.HTTPSConnection("os.openmathmodel.org", timeout=300)
        try:
            connection.request("POST", "/v1/chat/completions", json.dumps(payload), {
                "Authorization": "Bearer " + secret.stdout.strip(), "Content-Type": "application/json"})
            response = connection.getresponse()
            if response.status != 200:
                raise ValueError("Provider refused generation")
            return json.load(response)
        finally:
            connection.close()

    return send


def events(reply):
    """OpenCode expects chat completion chunks. Release only accounted results."""
    choice, = reply["choices"]
    delta = dict(choice["message"])
    if delta.get("tool_calls"):
        delta["tool_calls"] = [dict(call, index=i) for i, call in enumerate(delta["tool_calls"])]
    for body in ({"delta": delta, "finish_reason": None},
                 {"delta": {}, "finish_reason": choice["finish_reason"]}):
        yield "data: " + json.dumps({"id": reply["id"], "model": reply["model"],
                                     "object": "chat.completion.chunk", "created": int(time.time()),
                                     "choices": [dict(body, index=0)]}) + "\n\n"
    yield "data: [DONE]\n\n"


class Completion(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        self.connection.settimeout(30)
        try:
            size = int(self.headers["Content-Length"])
            if self.path != "/v1/chat/completions" or not 0 < size <= 64 << 20:
                return self.send_error(400)
            request = json.loads(self.rfile.read(size))
            reply = self.server.meter.generate(request, self.server.send)
            if request.get("stream"):
                content = "".join(events(reply))
                kind = "text/event-stream"
            else:
                content = json.dumps({k: v for k, v in reply.items() if k != "usage"})
                kind = "application/json"
            self.send_response(200)
            self.send_header("Content-Type", kind)
            self.end_headers()
            self.wfile.write(content.encode())
        except (ValueError, TypeError, KeyError, OSError, http.client.HTTPException):
            self.server.meter.stopped.set()
            self.send_error(503)


def container(work, endpoint, model, prompt, output):
    config = reviewers.openmath(model.split("/", 1)[1], "local")
    settings = json.loads(config["OPENCODE_CONFIG_CONTENT"])
    settings["provider"]["openmathos"]["options"]["baseURL"] = "http://127.0.0.1:8234/v1"
    settings["model"] = settings["small_model"] = model
    settings["permission"] = {"task": "deny", "external_directory": "deny"}
    config["OPENCODE_CONFIG_CONTENT"] = json.dumps(settings)
    config.update(HOME="/home/worker", LANG="C.UTF-8", PATH="/usr/bin:/bin", SHELL="/bin/sh",
                  OPENCODE_DISABLE_CLAUDE_CODE="1", OPENCODE_DISABLE_PROJECT_CONFIG="1")
    binary = shutil.which("opencode", path=reviewers.PATH)
    if not binary:
        raise ValueError("OpenCode unavailable")
    args = ["bwrap", "--unshare-all", "--unshare-user", "--disable-userns", "--die-with-parent", "--new-session",
            "--ro-bind", "/usr", "/usr", "--symlink", "usr/bin", "/bin",
            "--symlink", "usr/lib", "/lib", "--symlink", "usr/lib64", "/lib64",
            "--proc", "/proc", "--dev", "/dev", "--tmpfs", "/tmp", "--tmpfs", "/home",
            "--dir", "/home/worker", "--bind", str(work), "/workspace", "--chdir", "/workspace",
            "--ro-bind", str(endpoint), "/run/model.sock", "--ro-bind", binary, "/opencode",
            "--clearenv"]
    for key, value in config.items():
        args.extend(["--setenv", key, value])
    args += ["/bin/sh", "-c", "socat TCP-LISTEN:8234,bind=127.0.0.1,reuseaddr,fork UNIX-CONNECT:/run/model.sock & "
             'exec /opencode --standalone run --auto --format json -m "$1"', "worker", model]
    with tempfile.TemporaryFile() as body:
        body.write(prompt.encode())
        body.seek(0)
        return subprocess.Popen(args, stdin=body, stdout=output, stderr=output,
                                start_new_session=True, env={"PATH": "/usr/bin:/bin"})


def supervise(work, meter, model, send, prompt, output, seconds):
    if meter.stopped.is_set():
        return False
    with tempfile.TemporaryDirectory() as tmp:
        address = str(Path(tmp) / "api")
        with socketserver.UnixStreamServer(address, Completion) as server:
            server.meter, server.send = meter, send
            server.timeout = 0.1
            deadline = time.monotonic() + seconds
            with container(work, address, model, prompt, output) as child:
                try:
                    while child.poll() is None and not meter.stopped.is_set() and time.monotonic() < deadline:
                        server.handle_request()
                    return child.returncode == 0 and not meter.stopped.is_set()
                finally:
                    if child.poll() is None:
                        child.kill()



def git(*args, cwd=None, data=None):
    return subprocess.run(["git", *args], cwd=cwd, input=data, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE, check=True).stdout


def checkout(work, base):
    """Export committed files. The scratch Git index is outside the namespace."""
    paths = git("ls-tree", "-rz", "--name-only", base).split(b"\0")
    excluded = {".specify", ".git", ".envrc", "request.md", "original-request.md",
                "plan.json", "tasks.md", "node_modules"}
    allowed = [p for p in paths if p and not any(
        part in excluded or part.startswith(".env") for part in Path(os.fsdecode(p)).parts)]
    index = work.parent / "source.index"
    env = {**os.environ, "GIT_INDEX_FILE": str(index)}
    subprocess.run(["git", "read-tree", base], env=env, check=True)
    if allowed:
        subprocess.run(["git", "checkout-index", "--prefix=" + str(work) + "/", "--stdin", "-z"],
                       input=b"\0".join(allowed) + b"\0", env=env, check=True)
    git("init", "-q", "--bare", str(work.parent / "snapshot"))
    snapshot(work, "add", "-f", "--", ".")
    return snapshot(work, "write-tree").decode().strip()


def snapshot(work, *args):
    return git("--git-dir=" + str(work.parent / "snapshot"), "--work-tree=" + str(work), *args, cwd=work)


def instructions(binding, task):
    feature = binding["feature"]
    if "workflow_run_id" in binding:
        document = json.loads(git("show", binding["base_sha"] + ":" + feature + "/plan.json"))
        row = next(t for t in document["tasks"] if t["id"] == task)
        fields = [row[k] for k in ("description", "acceptance", "expected_evidence")]
    else:
        text = git("show", binding["base_sha"] + ":" + feature + "/tasks.md").decode()
        match = re.search(r"(?ms)^- \[[ xX]\] \**" + re.escape(task) + r"\b.*?(?=^- \[|^##|^<!--|\Z)", text)
        if not match:
            raise ValueError("Missing task")
        fields = ["\n".join(line for line in match.group().splitlines()
                            if not line.strip().startswith("Token budget"))]
    return "\n".join([f"Implement {task} in this workspace. Leave changes for native review.",
                      "Allowed paths: " + ", ".join(binding["paths"]), *fields])


def execute(run, binding, report, model, send, ledger):
    """A task owns its own session. Results remain candidates until native acceptance."""
    base = binding["base_sha"]
    patterns = [p if p.startswith(":(") else ":(glob)" + p for p in binding["paths"]]
    if not patterns or not re.fullmatch("[0-9a-f]{40,64}", base):
        raise ValueError("Invalid bound checkout")
    with tempfile.TemporaryDirectory() as directory:
        work = Path(directory) / "work"
        work.mkdir()
        baseline = checkout(work, base)
        limits = binding["budget"]["token_limits"]
        if not limits or set(limits) != set(binding["tasks"]):
            raise ValueError("Incomplete task allocation")
        for task in binding["tasks"]:
            limit = limits[task]
            brief = instructions(binding, task)
            key = hashlib.sha256(json.dumps([binding["feature"], task]).encode()).hexdigest()
            with (ledger / (key + ".lock")).open("a") as lock:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                meter = Meter(ledger / (key + ".json"), limit)
                with tempfile.TemporaryFile() as log:
                    success = supervise(work, meter, model, send, brief, log,
                                        binding["budget"]["hours"] * 3600)
                    log.seek(0)
                    completed = False
                    for line in log:
                        if not line.startswith(b"{"):
                            continue
                        event = json.loads(line)
                        if event.get("type") == "error":
                            success = False
                        if event.get("type") == "step_finish":
                            completed = event["part"].get("reason") == "stop"
                if not success or not completed or meter.stopped.is_set():
                    save(report, {"state": "incomplete", "task": task, "outstanding": brief})
                    return
        snapshot(work, "add", "-f", "--", ".")
        patch = snapshot(work, "diff", "--cached", "--binary", "--no-renames", baseline, "--", *patterns)
        if patch:
            report.with_suffix(".patch").write_bytes(patch)
            current = json.loads((run / "binding.json").read_text())
            if (identity(current) != identity(binding) or git("rev-parse", "HEAD").decode().strip() != base
                    or git("status", "--porcelain", "--untracked-files=all", "--", *patterns)):
                raise ValueError("The bound checkout changed during the session")
            git("apply", "--check", "-", data=patch)
            git("apply", "-", data=patch)
        save(report, {"state": "finished"})


def identity(binding):
    terms = {k: v for k, v in binding["budget"].items() if k not in ("paused", "stopped")}
    return hashlib.sha256(json.dumps({**binding, "budget": terms}, sort_keys=True).encode()).hexdigest()


def session(action, run):
    binding = json.loads((run / "binding.json").read_text())
    key = identity(binding)
    report = run / ("worker-" + key + ".json")
    if action == "work":
        try:
            config = json.loads((reviewers.HOME / ".config/opencode/opencode.json").read_text())
            model = config["model"]
            ledger = Path(git("rev-parse", "--git-common-dir").decode().strip()) / "task-workers"
            ledger.mkdir(exist_ok=True, mode=0o700)
            execute(run, binding, report, model, provider(model), ledger)
        except (OSError, ValueError, KeyError, TypeError, StopIteration, subprocess.SubprocessError) as exc:
            save(report, {"state": "incomplete", "reason": type(exc).__name__, "tasks": binding["tasks"]})
        return
    with report.with_suffix(".lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return "running"
        if report.exists():
            return json.loads(report.read_text())["state"]
        if action != "start":
            return "inactive"
        subprocess.Popen([sys.executable, "-I", sys.argv[0], "work", run.name],
                         start_new_session=True, pass_fds=(lock.fileno(),), stdin=subprocess.DEVNULL,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return "running"


if __name__ == "__main__":
    action, name = sys.argv[1:]
    if action not in ("work", "start", "status") or not re.fullmatch(r"[a-zA-Z0-9_-]+", name):
        sys.exit("Invalid task worker invocation")
    result = session(action, Path(".specify/workflows/runs") / name)
    if result:
        print(result)
