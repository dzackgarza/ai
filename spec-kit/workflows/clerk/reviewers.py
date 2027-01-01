"""Independent subscription clients in disposable review workspaces."""

import hashlib
import json
import os
import pwd
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HOME = Path(pwd.getpwuid(os.getuid()).pw_dir)
PATH = f"{HOME}/.local/bin:{HOME}/.opencode/bin:{HOME}/.bun/bin:/usr/local/bin:/usr/bin:/bin"
ENV = {"HOME": str(HOME), "PATH": PATH, "LANG": "C.UTF-8", "SHELL": "/bin/sh"}
LIMITS = HOME / "gitclones/usage-limits"
PROVIDERS = ("antigravity", "codex", "claude", "openmath")
DIRENV = ["/usr/bin/direnv", "exec", str(HOME)]
PATIENCE = 4 * 3600
SRT = Path(__file__).resolve().parent / "node_modules/@anthropic-ai/sandbox-runtime/dist/cli.js"
CLIENTS = {
    "opencode": (None, ["os.openmathmodel.org"]),
    "codex": (".codex/auth.json", ["chatgpt.com", "auth.openai.com", "api.openai.com"]),
    "claude": (".claude/.credentials.json", ["api.anthropic.com", "claude.ai", "platform.claude.com"]),
    "agy": (".gemini/antigravity-cli/antigravity-oauth-token",
            ["oauth2.googleapis.com", "www.googleapis.com", "cloudcode-pa.googleapis.com",
             "daily-cloudcode-pa.googleapis.com"]),
}


class Unavailable(Exception):
    """Only public reasons can cross from the login account to the caller."""


def digest(value):
    return hashlib.sha256(value.encode()).hexdigest()


def now():
    return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())


def call(argv, *, cwd=HOME, text="", timeout=30, env=ENV):
    with subprocess.Popen(argv, cwd=cwd, env=env, start_new_session=True, stdin=subprocess.PIPE,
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
            return call([*DIRENV, "/bin/sh", "-c", 'test -n "$OPENMATH_OS_API_KEY"']).returncode == 0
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
    missing = [name for name in ("bun", "bwrap", "socat", "rg", "rsync") if not installed(name)]
    if not SRT.is_file():
        missing.append("@anthropic-ai/sandbox-runtime")
    if missing:
        raise Unavailable("Missing reviewer sandbox dependencies: " + ", ".join(missing))
    snapshots = usage()
    clients = [c for c in ("agy", "codex", "claude", "opencode") if ready(c)]
    eligible = decide(flow, "reviewers", {"providers": snapshots, "clients": clients, "writers": writers,
                                          "used": used, "exhausted": exhausted})
    if not isinstance(eligible, list):
        raise Unavailable("The workflow returned no reviewer decision.")
    status = {p["provider"]: p["status"] for p in snapshots if isinstance(p, dict)
              and p.get("provider") in PROVIDERS and p.get("status") in ("ok", "error", "rate_limited")}
    return {"eligible": eligible, "clients": clients, "status": status}


def openmath(model, key):
    """Configure just the selected OpenMath OS model, without putting its key on argv."""
    provider = {"npm": "@ai-sdk/openai-compatible", "name": "Open Math OS", "env": ["OPENMATH_OS_API_KEY"],
                "options": {"baseURL": "https://os.openmathmodel.org/v1",
                            "apiKey": key},
                "models": {model: {"name": model, "limit": {"context": 1048576, "output": 1048576}}}}
    config = {"enabled_providers": ["openmathos"], "provider": {"openmathos": provider},
              "snapshot": False, "lsp": False, "formatter": False}
    return {"OPENMATH_OS_API_KEY": key,
            "OPENCODE_CONFIG_CONTENT": json.dumps(config), "OPENCODE_DISABLE_PROJECT_CONFIG": "1",
            "OPENCODE_DISABLE_AUTOUPDATE": "1", "OPENCODE_DISABLE_DEFAULT_PLUGINS": "1",
            "OPENCODE_DISABLE_MODELS_FETCH": "1"}


def command(client, model, prompt):
    """Noninteractive clients. These argv are run only inside Anthropic Sandbox Runtime."""
    if client == "opencode":
        return ["opencode", "--standalone", "run", "--auto", "--format", "json", "-m", "openmathos/" + model], prompt
    if client == "codex":
        return ["codex", "exec", "--ignore-user-config", "--ignore-rules", "--skip-git-repo-check", "--ephemeral",
                "--dangerously-bypass-approvals-and-sandbox", "--json", "-m", model, "-"], prompt
    if client == "claude":
        return ["claude", "-p", "--dangerously-skip-permissions", "--strict-mcp-config",
                "--no-session-persistence", "--output-format", "json", "--model", model], prompt
    if client == "agy":
        return ["agy", "--no-server", "--dangerously-skip-permissions",
                "--output-format", "json", "--model", model + "-high", "-p", prompt], ""
    raise ValueError("Unknown reviewer")


def workspace(source, target, run):
    """Copy filed evidence, or the working tree plus the active run's ignored artifacts."""
    args = ["rsync", "-rltp", "--safe-links", "--chmod=Du+rwx,Fu+rw", "--exclude=.git",
            "--exclude=.env", "--exclude=.env.*", "--exclude=.envrc",
            "--exclude=request.md", "--exclude=original-request.md"]
    paths = None
    if run:
        paths = subprocess.check_output(
            ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard",
             "--", ".", ":(exclude).specify/workflows/runs"],
            cwd=source, env=ENV, stderr=subprocess.PIPE)
        paths += os.fsencode(f".specify/workflows/runs/{run}/") + b"\0"
        args.extend(["--from0", "--files-from=-", "--ignore-missing-args"])
    subprocess.run([*args, "./", str(target)], input=paths, cwd=source, env=ENV, check=True, capture_output=True)


def sandbox(client, folder, argv, body, timeout, *, extra=None, run=None):
    """Give each client its own writable home and working copy. The originals stay outside."""
    login, domains = CLIENTS[client]
    bun = installed("bun")
    if not bun or not SRT.is_file():
        raise Unavailable("Install Bun and the clerk's locked Sandbox Runtime before starting a review.")
    binary = Path(installed(argv[0])).resolve()
    with tempfile.TemporaryDirectory(prefix="reviewer-", dir="/tmp") as directory:
        home = Path(directory) / "home"
        work = Path(directory) / "work"
        scratch = home / "tmp"
        scratch.mkdir(parents=True)
        try:
            workspace(folder, work, run)
        except (OSError, subprocess.CalledProcessError) as error:
            raise Unavailable("Could not copy the review source. Check Git, rsync and space in /tmp.") from error
        env = {**ENV, "HOME": str(home), "TMPDIR": str(scratch), "PATH": "/usr/local/bin:/usr/bin:/bin", **(extra or {})}
        reads = ["/usr", "/etc/ssl", "/etc/ca-certificates", "/etc/resolv.conf", "/etc/hosts",
                 "/etc/nsswitch.conf", "/etc/ld.so.cache", "/etc/passwd", "/etc/group",
                 str(SRT.parents[1] / "vendor/seccomp"), str(binary), str(work), str(home)]
        credentials = {}
        if login and (HOME / login).is_file():
            (home / login).parent.mkdir(parents=True)
            (home / login).symlink_to(HOME / login)
            token = (r'"(?:(?:access_token|refresh_token|accessToken|refreshToken|OPENAI_API_KEY)"\s*:\s*"'
                     r'|id_token"\s*:\s*"[^."]+\.[^."]+\.)([^"]+)"')
            credentials["files"] = [{"path": str(HOME / login), "mode": "mask",
                                     "extract": token, "onExtractNoMatch": "error"}]
        if extra:
            credentials["envVars"] = [{"name": "OPENMATH_OS_API_KEY", "mode": "mask"},
                                      {"name": "OPENCODE_CONFIG_CONTENT", "mode": "mask",
                                       "extract": r'"apiKey"\s*:\s*"([^"]+)"', "onExtractNoMatch": "error"}]
        settings = Path(directory) / "settings.json"
        settings.write_text(json.dumps({
            "network": {"allowedDomains": domains, "deniedDomains": [], "tlsTerminate": {}},
            "credentials": credentials,
            "filesystem": {"denyRead": ["/"], "allowRead": reads,
                           "allowWrite": [str(work), str(home)], "denyWrite": []},
        }))
        return call([bun, SRT, "--settings", settings, "--",
                     "/usr/bin/env", "-C", work, f"TMPDIR={scratch}", binary, *argv[1:]],
                    cwd=home, text=body, timeout=timeout, env=env)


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


def answer(flow, text, policies, owed=()):
    if not isinstance(text, str) or not text.strip():
        raise ValueError
    if policies is None:
        return text
    blocks = re.findall(r"^```json[ \t]*\n(.*?)^```[ \t]*$", text.strip(), re.MULTILINE | re.DOTALL)
    parsed = json.loads(blocks[-1] if blocks else text)
    if not isinstance(parsed, dict) or not parsed.get("policies" if policies else "requirements"):
        raise ValueError
    if not decide(flow, "review-answer", {"policies": policies, "answer": parsed, "owed": list(owed)}):
        raise ValueError
    return parsed


def review(flow, folder, prompt, writers, used, failures, policies=None, *, run=None, kept=None):
    """Recheck capacity before dispatch. A limited provider loses every model in its pool.

    kept receives what each failed client printed. It stays with the login account."""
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
            extra = {}
            if client == "opencode":
                key = call([*DIRENV, "/usr/bin/printenv", "OPENMATH_OS_API_KEY"])
                if key.returncode or not key.stdout.strip():
                    raise OSError("OpenMath login unavailable")
                extra = openmath(model, key.stdout.strip())
            result = sandbox(client, folder, argv, body, max(1, budget), extra=extra, run=run)
            if result.returncode:
                raise ValueError
            handed = Path(folder) / "earlier-findings.json"
            reply = answer(flow, final_text(client, model, result.stdout), policies,
                           json.loads(handed.read_text()) if handed.is_file() else ())
            return {"client": client, "model": model, "started": started, "ended": now(), "answer": reply,
                    "prompt": digest(prompt), "transcript": digest(result.stdout)}
        except Unavailable as error:
            if kept is not None:
                detail = getattr(error.__cause__, "stderr", None)
                detail = detail.decode(errors="replace") if isinstance(detail, bytes) else str(detail or error.__cause__)
                kept.append({"model": model, "reason": str(error), "ended": now(), "detail": detail[-4000:]})
            raise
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
        if kept is not None:
            kept.append({"model": model, "reason": reason, "ended": now(),
                         "detail": (result.stderr + result.stdout)[-4000:] if result else ""})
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
        report = review(flow, Path.cwd(), prompt, writers, [], failures, run=run)
        print(json.dumps({"run_id": run, "occurrence_id": place, **report, "attempts": failures}))
    except Unavailable:
        print(json.dumps({"attempts": failures}), file=sys.stderr)
        raise


if __name__ == "__main__":
    try:
        session(*sys.argv[1:])
    except Unavailable as problem:
        sys.exit(str(problem))
