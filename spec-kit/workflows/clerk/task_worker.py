"""Host side of a single Spec Kit implementation worker.

The model socket is the only network service in the worker namespace.
Account for each generation before admitting another, even on a retry.
"""

import fcntl
import hashlib
import http.client
import json
import os
import pwd
import re
import select
import shutil
import socketserver
import subprocess
import sys
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler
from pathlib import Path

CLERK = Path(__file__).resolve().parent
FLOW = CLERK.parent / "formal/.lake/build/bin/flow"
HOME = Path(pwd.getpwuid(os.getuid()).pw_dir)
PATH = f"{HOME}/.local/bin:{HOME}/.opencode/bin:{HOME}/.bun/bin:/usr/local/bin:/usr/bin:/bin"
ENV = {"PATH": PATH, "HOME": str(HOME), "LANG": "C.UTF-8", "SHELL": "/bin/sh",
       "SPECKIT_DEFINITIONS": str(CLERK.parent)}


def call(argv, body=""):
    return subprocess.run(argv, cwd=HOME, env=ENV, input=body, text=True, capture_output=True,
                          timeout=240, check=True).stdout


def available_routes():
    return json.loads(call([FLOW, "speckit", "reviewer", "--availability"]))["eligible"]


def decision(name, **facts):
    return json.loads(call([FLOW, "decide", name], json.dumps(facts)))["ok"]


def client_plan(route, prompt):
    return decision("task-client", client=route["client"], model=route["model"], prompt=prompt)


class Refused(Exception):
    """The server rejected a request before generation."""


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
        self.refusal = None
        if self.data.get("pending") or self.remaining <= 0:
            self.stopped.set()

    @property
    def remaining(self):
        return self.limit - self.data["generated"]

    def reserve(self, requested=None):
        if self.stopped.is_set() or self.data.get("pending") or self.refusal:
            raise ValueError("Generation unavailable")
        cap = self.remaining
        if type(requested) is int and requested > 0:
            cap = min(cap, requested)
        self.data.update(pending=cap)
        save(self.path, self.data)
        return cap

    def settle(self, used):
        if type(used) is not int or not 0 < used <= self.data["pending"]:
            raise ValueError("Missing or inconsistent generation count")
        self.data["generated"] += used
        del self.data["pending"]
        save(self.path, self.data)
        if self.remaining <= 0:
            self.stopped.set()

    def reject(self, status):
        if status not in (400, 401, 403, 404, 422, 429):
            raise ValueError("Uncertain generation")
        self.refusal = status
        del self.data["pending"]
        save(self.path, self.data)

    def generate(self, request, send):
        cap = self.reserve(request.get("max_completion_tokens", request.get("max_tokens")))
        try:
            reply = send(request, cap)
            self.settle(reply["usage"]["completion_tokens"])
            return reply
        except Refused as exc:
            self.reject(exc.args[0])
            raise
        finally:
            if self.data.get("pending") or self.remaining <= 0:
                self.stopped.set()


def provider(model):
    if not model.startswith("openmathos/"):
        raise ValueError("No compatible task runner for this model")
    secret = call(["/usr/bin/direnv", "exec", str(HOME), "/usr/bin/printenv", "OPENMATH_OS_API_KEY"]).strip()
    if not secret:
        raise ValueError("OpenMath login unavailable")

    def send(request, cap):
        payload = {k: request[k] for k in ("messages", "tools", "tool_choice", "temperature", "top_p") if k in request}
        payload.update(model=model.split("/", 1)[1], max_tokens=cap, stream=False, n=1)
        connection = http.client.HTTPSConnection("os.openmathmodel.org", timeout=300)
        try:
            connection.request("POST", "/v1/chat/completions", json.dumps(payload), {
                "Authorization": "Bearer " + secret, "Content-Type": "application/json"})
            response = connection.getresponse()
            if response.status in (400, 401, 403, 404, 422, 429):
                raise Refused(response.status)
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
        except (Refused, ValueError, TypeError, KeyError, OSError, http.client.HTTPException):
            self.server.failed = True
            self.send_error(503)


def container(work, endpoint, route, plan, output, native=None):
    client, model = route["client"], route["model"]
    argv, body = plan["argv"], plan["body"]
    binary = shutil.which(client, path=PATH)
    if not binary or argv[0] != client:
        raise ValueError("Client unavailable")
    config = dict(HOME="/home/worker", LANG="C.UTF-8", PATH="/usr/bin:/bin", SHELL="/bin/sh")
    mounts = []
    if client == "opencode":
        config.update(plan["environment"])
        settings = json.loads(config["OPENCODE_CONFIG_CONTENT"])
        settings["provider"]["openmathos"]["options"]["baseURL"] = "http://127.0.0.1:8234/v1"
        settings["model"] = settings["small_model"] = "openmathos/" + model
        settings["permission"] = {"task": "deny", "external_directory": "deny"}
        config.update(OPENCODE_CONFIG_CONTENT=json.dumps(settings), OPENCODE_DISABLE_CLAUDE_CODE="1")
    else:
        login = plan["login"]
        trust = "/run/worker.crt"
        mounts = ["--ro-bind", native["login"], "/home/worker/" + login,
                  "--ro-bind", native["trust"], trust]
        config.update(SSL_CERT_FILE=trust, NODE_EXTRA_CA_CERTS=trust, CODEX_CA_CERTIFICATE=trust,
                      HTTPS_PROXY="http://127.0.0.1:8234", https_proxy="http://127.0.0.1:8234",
                      DISABLE_TELEMETRY="1", DISABLE_AUTOUPDATER="1")
        if client == "codex":
            for name in ("codex-code-mode-host", "codex-exec-server"):
                helper = Path(binary).resolve().with_name(name)
                if helper.is_file():
                    mounts.extend(["--ro-bind", str(helper), "/" + name])
            argv.extend(["-c", "features.enable_request_compression=false",
                         "-c", "features.responses_websockets_v2=false"])
    args = ["bwrap", "--unshare-all", "--unshare-user", "--disable-userns", "--die-with-parent", "--new-session",
            "--ro-bind", "/usr", "/usr", "--symlink", "usr/bin", "/bin",
            "--symlink", "usr/lib", "/lib", "--symlink", "usr/lib64", "/lib64",
            "--proc", "/proc", "--dev", "/dev", "--tmpfs", "/tmp", "--tmpfs", "/home",
            "--dir", "/home/worker", "--bind", str(work), "/workspace", "--chdir", "/workspace",
            "--ro-bind", str(endpoint), "/run/model.sock", "--ro-bind", str(Path(binary).resolve()), "/" + client,
            *mounts, "--clearenv"]
    for key, value in config.items():
        args.extend(["--setenv", key, value])
    args += ["/bin/sh", "-c", "socat TCP-LISTEN:8234,bind=127.0.0.1,reuseaddr,fork UNIX-CONNECT:/run/model.sock & "
             'exec "$@"',
             "worker", "/" + client, *argv[1:]]
    with tempfile.TemporaryFile() as source:
        source.write(body.encode())
        source.seek(0)
        return subprocess.Popen(args, stdin=source, stdout=output, stderr=subprocess.DEVNULL,
                                start_new_session=True, env={"PATH": "/usr/bin:/bin"})


def supervise(child, meter, deadline, poll):
    with child:
        try:
            while child.poll() is None and not meter.stopped.is_set() and time.monotonic() < deadline:
                if not poll() or meter.refusal:
                    return False
            return child.returncode == 0 and not meter.stopped.is_set()
        finally:
            if child.poll() is None:
                child.kill()


def native_session(work, meter, route, plan, output, deadline, address):
    client = route["client"]
    mask = dict(path=str(HOME / plan["login"]), mode="mask", extract=plan["mask"], onExtractNoMatch="error")
    options = dict(client=client, model=route["model"], login=mask, domains=plan["domains"], address=address)
    args = ["/usr/bin/node", str(CLERK / "task_gateway.mjs"), json.dumps(options)]
    with subprocess.Popen(args, env=ENV, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, cwd=Path(address).parent, bufsize=0) as gateway:
        try:
            if not select.select([gateway.stdout], [], [], 15)[0]:
                return False
            native = json.loads(gateway.stdout.readline())

            def poll():
                if not select.select([gateway.stdout], [], [], 0.1)[0]:
                    return True
                event = json.loads(gateway.stdout.readline())
                if "request" in event:
                    result = meter.reserve(event["request"])
                elif "refused" in event:
                    meter.reject(event["refused"])
                    return False
                else:
                    meter.settle(event["generated"])
                    result = True
                gateway.stdin.write((json.dumps(result) + "\n").encode())
                return True

            return supervise(container(work, address, route, plan, output, native), meter, deadline, poll)
        finally:
            gateway.terminate()


def attempt(work, meter, route, prompt, deadline):
    with tempfile.TemporaryDirectory() as tmp, tempfile.TemporaryFile() as log:
        address = str(Path(tmp) / "api")
        client, model = route["client"], route["model"]
        plan = client_plan(route, prompt)
        before = meter.remaining
        if client == "opencode":
            with socketserver.UnixStreamServer(address, Completion) as server:
                server.meter, server.send = meter, provider("openmathos/" + model)
                server.timeout, server.failed = 0.1, False

                def poll():
                    server.handle_request()
                    return not server.failed

                ok = supervise(container(work, address, route, plan, log), meter, deadline, poll)
        else:
            ok = native_session(work, meter, route, plan, log, deadline, address)
        if not ok or meter.data.get("pending") or meter.remaining == before:
            return False
        log.seek(0)
        return decision("task-client", client=client, model=model, output=log.read().decode()) is True


def dispatch(work, meter, brief, deadline):
    tried, exhausted = [], []
    while not (meter.stopped.is_set() or meter.data.get("pending")) and time.monotonic() < deadline:
        route = next((r for r in available_routes() if r["model"] not in tried and r["pool"] not in exhausted), None)
        if route is None or time.monotonic() >= deadline:
            return False
        tried.append(route["model"])
        meter.refusal = None
        with tempfile.TemporaryDirectory(dir=work.parent) as directory:
            candidate = shutil.copytree(work, Path(directory) / "work", symlinks=True)
            try:
                success = attempt(candidate, meter, route, brief, deadline)
            except (OSError, ValueError, KeyError, TypeError, AttributeError, StopIteration, subprocess.SubprocessError):
                success = False
            if meter.refusal == 429:
                exhausted.append(route["pool"])
            if success and not meter.stopped.is_set() and not meter.data.get("pending") and not meter.refusal:
                work.rename(Path(directory) / "previous")
                candidate.rename(work)
                return {"client": route["client"], "model": route["model"]}
    return False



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


def execute(run, binding, report, ledger):
    """A task owns its own session. Results remain candidates until native acceptance."""
    base = binding["base_sha"]
    deadline = time.monotonic() + binding["budget"]["hours"] * 3600
    patterns = [p if p.startswith(":(") else ":(glob)" + p for p in binding["paths"]]
    if not patterns or not re.fullmatch("[0-9a-f]{40,64}", base):
        raise ValueError("Invalid bound checkout")
    with tempfile.TemporaryDirectory() as directory:
        work = Path(directory) / "work"
        work.mkdir()
        baseline = checkout(work, base)
        workers = {}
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
                try:
                    workers[task] = dispatch(work, meter, brief, deadline)
                except (subprocess.SubprocessError, ValueError, KeyError, OSError):
                    workers[task] = None
                if not workers[task]:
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
        save(report, {"state": "finished", "workers": workers})


def identity(binding):
    terms = {k: v for k, v in binding["budget"].items() if k not in ("paused", "stopped")}
    return hashlib.sha256(json.dumps({**binding, "budget": terms}, sort_keys=True).encode()).hexdigest()


def session(action, run):
    binding = json.loads((run / "binding.json").read_text())
    key = identity(binding)
    report = run / ("worker-" + key + ".json")
    if action == "work":
        try:
            ledger = Path(git("rev-parse", "--git-common-dir").decode().strip()) / "task-workers"
            ledger.mkdir(exist_ok=True, mode=0o700)
            execute(run, binding, report, ledger)
        except (OSError, ValueError, KeyError, TypeError, StopIteration,
                subprocess.SubprocessError) as exc:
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
