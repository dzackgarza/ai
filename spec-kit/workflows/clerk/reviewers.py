"""Fresh read-only reviews from the subscription clients of the executing account."""

import hashlib
import json
import os
import pwd
import re
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

HOME = Path(pwd.getpwuid(os.getuid()).pw_dir)
PATH = f"{HOME}/.local/bin:{HOME}/.opencode/bin:/usr/local/bin:/usr/bin:/bin"
ENV = {"HOME": str(HOME), "PATH": PATH, "LANG": "C.UTF-8", "SHELL": "/bin/sh"}
LIMITS = HOME / "gitclones/usage-limits"
PROVIDERS = ("antigravity", "codex", "claude", "openmath")
DIRENV = ["/usr/bin/direnv", "exec", str(HOME)]
PATIENCE = 4 * 3600


class Unavailable(Exception):
    """Only public reasons can cross from the login account to the caller."""


def digest(value):
    return hashlib.sha256(value.encode()).hexdigest()


def now():
    return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())


def call(argv, *, cwd=HOME, text="", timeout=30):
    with subprocess.Popen(argv, cwd=cwd, env=ENV, start_new_session=True, stdin=subprocess.PIPE,
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, errors="replace") as process:
        try:
            output, error = process.communicate(text, timeout=timeout)
        except BaseException:
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            raise
        return subprocess.CompletedProcess(argv, process.returncode, output, error)


def installed(client):
    return shutil.which(client, path=PATH)


def ready(client):
    if not installed(client):
        return False
    try:
        if client == "codex":
            login = call(["codex", "login", "status"])
            return login.returncode == 0 and "Logged in using ChatGPT" in login.stdout + login.stderr
        if client == "claude":
            auth = json.loads(call(["claude", "auth", "status", "--json"]).stdout)
            return (auth.get("loggedIn") is True and auth.get("authMethod") == "claude.ai"
                    and auth.get("apiProvider") == "firstParty" and bool(auth.get("subscriptionType")))
        if client == "opencode":
            return bool(installed("bwrap")) and call([*DIRENV, "/bin/sh", "-c",
                                                       'test -n "$OPENMATH_OS_API_KEY"']).returncode == 0
        return client == "agy"
    except (OSError, AttributeError, ValueError, subprocess.TimeoutExpired):
        return False


def usage():
    flags = [arg for provider in PROVIDERS for arg in ("-p", provider)]
    try:
        if LIMITS.is_dir():
            result = call(["uv", "run", "--offline", "--frozen", "usage-limits", *flags, "--json"],
                          cwd=LIMITS, timeout=90)
        else:
            result = call(["usage-limits", *flags, "--json"], timeout=90)
        providers = json.loads(result.stdout)["providers"]
        if isinstance(providers, list) and all(isinstance(p, dict) for p in providers):
            return [{key: p.get(key) for key in ("provider", "status", "rows")} for p in providers]
    except (KeyError, TypeError, ValueError, OSError, subprocess.TimeoutExpired):
        pass
    raise Unavailable("usage-limits returned no provider report.")


def decide(flow, name, facts):
    try:
        reply = call([flow, "decide", name], text=json.dumps(facts))
        if reply.returncode == 0:
            return json.loads(reply.stdout).get("ok")
    except (OSError, ValueError, subprocess.TimeoutExpired):
        pass
    raise Unavailable("The workflow could not check the reviewer decision.")


def capacity(flow, writers, used, exhausted):
    snapshots = usage()
    clients = [c for c in ("agy", "codex", "claude", "opencode") if ready(c)]
    eligible = decide(flow, "reviewers", {"providers": snapshots, "clients": clients, "writers": writers,
                                          "used": used, "exhausted": exhausted})
    if not isinstance(eligible, list):
        raise Unavailable("The workflow returned no reviewer decision.")
    status = {p["provider"]: p["status"] for p in snapshots if isinstance(p, dict)
              and p.get("provider") in PROVIDERS and p.get("status") in ("ok", "error", "rate_limited")}
    return {"eligible": eligible, "clients": clients, "status": status}


def openmath(model):
    """Run only the requested OpenMath OS model in an empty OpenCode home."""
    provider = {"npm": "@ai-sdk/openai-compatible", "name": "Open Math OS", "env": ["OPENMATH_OS_API_KEY"],
                "options": {"baseURL": "https://os.openmathmodel.org/v1"},
                "models": {model: {"name": model, "limit": {"context": 1048576, "output": 1048576}}}}
    config = {"enabled_providers": ["openmathos"], "provider": {"openmathos": provider},
              "snapshot": False, "lsp": False, "formatter": False,
              "permission": {"*": "deny", "read": "allow", "glob": "allow", "grep": "allow",
                             "external_directory": "deny"}}
    env = {"HOME": "/home/reviewer", "LANG": "C.UTF-8", "PATH": "/usr/bin:/bin", "SHELL": "/bin/sh",
           "OPENMATH_OS_API_KEY": os.environ["OPENMATH_OS_API_KEY"],
           "OPENCODE_CONFIG_CONTENT": json.dumps(config), "OPENCODE_DISABLE_PROJECT_CONFIG": "1",
           "OPENCODE_DISABLE_AUTOUPDATE": "1", "OPENCODE_DISABLE_DEFAULT_PLUGINS": "1",
           "OPENCODE_DISABLE_MODELS_FETCH": "1"}
    sandbox = ["/usr/bin/bwrap", "--die-with-parent", "--new-session", "--unshare-pid", "--unshare-ipc",
               "--unshare-uts", "--proc", "/proc", "--dev", "/dev", "--tmpfs", "/tmp", "--tmpfs", "/home",
               "--dir", env["HOME"]]
    for path in ("/usr", "/bin", "/lib", "/lib64", "/etc/ssl", "/etc/ca-certificates", "/etc/resolv.conf",
                 "/etc/hosts", "/etc/nsswitch.conf", "/etc/ld.so.cache"):
        sandbox.extend(["--ro-bind-try", path, path])
    sandbox.extend(["--ro-bind", installed("opencode"), "/opencode", "--ro-bind", str(Path.cwd()), "/review",
                    "--chdir", "/review", "/opencode", "--standalone", "run", "--format", "json",
                    "-m", "openmathos/" + model])
    os.execve(sandbox[0], sandbox, env)


def command(client, model, prompt):
    if client == "opencode":
        return [*DIRENV, "/usr/bin/python3", "-I", str(Path(__file__).resolve()), "openmath", model], prompt
    if client == "codex":
        binary = Path(installed(client)).resolve()
        scope = 'permissions.reviewer.filesystem={":minimal"="read",":project_roots"="read",'
        return [binary, "exec", "--ignore-user-config", "--ignore-rules", "--skip-git-repo-check", "--ephemeral",
                "-c", 'default_permissions="reviewer"', "-c", scope + json.dumps(str(binary)) + '="read"}',
                "--disable", "apps", "--disable", "multi_agent", "--disable", "plugins", "--json", "-m", model, "-"], prompt
    if client == "claude":
        return ["claude", "-p", "--restricted", "--strict-mcp-config", "--tools", "Read,Glob,Grep",
                "--no-session-persistence", "--output-format", "json", "--model", model], prompt
    if client == "agy":
        rules = {"permissions": {"allow": ["read_file(*)"], "deny": ["command(*)"]}}
        return ["agy", "--no-server", "--sandbox", "--mode", "plan", "--settings", json.dumps(rules),
                "--output-format", "json", "--model", model + "-high", "-p", prompt], ""
    raise ValueError("Unknown reviewer")


def final_text(client, model, output):
    if client in ("agy", "claude"):
        reply = json.loads(output)
        if client == "agy" and reply["status"] == "SUCCESS":
            return reply["response"]
        if (client == "claude" and reply["subtype"] == "success" and not reply["is_error"]
                and set(reply.get("modelUsage", {model: None})) == {model}):
            return reply["result"]
    else:
        events = [json.loads(line) for line in output.splitlines() if line.strip()]
        if not events or any(e["type"] in ("error", "turn.failed") for e in events):
            raise ValueError
        if client == "opencode" and events[-1]["type"] == "step_finish" and events[-1]["part"]["reason"] == "stop":
            message = events[-1]["part"]["messageID"]
            return "\n".join(e["part"]["text"] for e in events if e["type"] == "text"
                             and e["part"]["messageID"] == message)
        if client == "codex" and events[-1]["type"] == "turn.completed":
            return next(e["item"]["text"] for e in reversed(events) if e["type"] == "item.completed"
                        and e["item"]["type"] == "agent_message" and e["item"].get("phase") != "commentary")
    raise ValueError


def answer(flow, text, policies):
    if not isinstance(text, str) or not text.strip():
        raise ValueError
    if policies is None:
        return text
    blocks = re.findall(r"^```json[ \t]*\n(.*?)^```[ \t]*$", text.strip(), re.MULTILINE | re.DOTALL)
    parsed = json.loads(blocks[-1] if blocks else text)
    if not isinstance(parsed, dict) or not parsed.get("policies" if policies else "requirements"):
        raise ValueError
    if not decide(flow, "review-answer", {"policies": policies, "answer": parsed}):
        raise ValueError
    return parsed


def review(flow, folder, prompt, writers, used, failures, policies=None):
    """Recheck capacity before dispatch. A limited provider loses every model in its pool."""
    exhausted = [f["pool"] for f in failures if f["reason"] == "quota exhausted"]
    tried = list(used) + [f["model"] for f in failures]
    until = time.monotonic() + PATIENCE
    while time.monotonic() < until:
        choices = capacity(flow, writers, tried, exhausted)["eligible"]
        if not choices:
            break
        route = choices[0]
        client, model = route["client"], route["model"]
        tried.append(model)
        started = now()
        result = None
        try:
            argv, body = command(client, model, prompt)
            budget = (until - time.monotonic()) / len(choices)
            result = call(argv, cwd=folder, text=body, timeout=max(1, budget))
            if result.returncode:
                raise ValueError
            reply = answer(flow, final_text(client, model, result.stdout), policies)
            return {"client": client, "model": model, "started": started, "ended": now(), "answer": reply,
                    "prompt": digest(prompt), "transcript": digest(result.stdout)}
        except subprocess.TimeoutExpired:
            reason = "timeout"
        except OSError:
            reason = "could not start"
        except (ValueError, TypeError, AttributeError, KeyError, StopIteration):
            reason = "incomplete report"
            detail = result.stderr + result.stdout if result else ""
            if re.search(r"rate.limit|quota exceeded|resource.?exhausted|\b429\b", detail, re.I):
                reason = "quota exhausted"
                exhausted.append(route["pool"])
            elif result and result.returncode:
                reason = f"client exited {result.returncode}"
        failures.append({"client": client, "model": model, "pool": route["pool"], "reason": reason})
    raise Unavailable("No eligible reviewer completed the report.")


def session(flow, run, place, *writers):
    if not run:
        print(json.dumps(capacity(flow, writers, [], [])))
        return
    prompt = sys.stdin.read()
    if not prompt.strip():
        raise Unavailable("Supply the fixed review prompt and evidence locations on stdin.")
    failures = []
    try:
        report = review(flow, Path.cwd(), prompt, writers, [], failures)
        print(json.dumps({"run_id": run, "occurrence_id": place, **report, "attempts": failures}))
    except Unavailable:
        print(json.dumps({"attempts": failures}), file=sys.stderr)
        raise


if __name__ == "__main__":
    try:
        if sys.argv[1] == "openmath":
            openmath(sys.argv[2])
        else:
            session(*sys.argv[1:])
    except Unavailable as problem:
        sys.exit(str(problem))
