"""Provider selection and accounting on the private task socket, with offline model responses."""

import json
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

CLERK = Path(__file__).resolve().parents[2] / "spec-kit/workflows/clerk"
sys.path.insert(0, str(CLERK))
import task_worker as worker


def eligible(providers):
    return worker.decision("reviewers", providers=providers, clients=["agy", "claude", "codex", "opencode"])


def pool(name, used=10):
    return dict(provider=name, status="ok", rows=[dict(pct_used=used, is_exhausted=used == 100)])


class Routing(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.work = self.root / "work"
        self.work.mkdir()
        self.meter = worker.Meter(self.root / "usage", 50)

    def dispatch(self, reports, attempt):
        with patch.object(worker, "available_routes", side_effect=map(eligible, reports)), \
                patch.object(worker, "attempt", side_effect=attempt):
            return worker.dispatch(self.work, self.meter, "Do the task.", time.monotonic() + 30)

    def test_reselects_and_drops_failed_edits_but_keeps_consumption(self):
        calls = []

        def launch(work, meter, route, prompt, deadline):
            self.assertFalse((work / "candidate").exists())
            calls.append((route["client"], meter.remaining))
            (work / "candidate").write_text(route["client"])
            meter.reserve()
            if route["client"] == "opencode":
                meter.reject(429)
                return False
            meter.settle(4)
            return route["client"] == "codex"

        reports = [[pool("claude", 95), pool("codex"), pool("openmath", 0)],
                   [pool("codex", 100), pool("openmath", 0)],
                   [pool("codex"), pool("openmath", 0)]]
        self.assertTrue(self.dispatch(reports, launch))
        self.assertEqual(calls, [("claude", 50), ("opencode", 46), ("codex", 46)])
        self.assertEqual((self.work / "candidate").read_text(), "codex")
        self.assertEqual(worker.Meter(self.meter.path, 50).remaining, 42)

    def test_pool_exhaustion_and_ambiguous_result(self):
        calls = []

        def limited(work, meter, route, *args):
            calls.append(route["model"])
            meter.reserve()
            meter.reject(429)
            return False

        self.assertFalse(self.dispatch([[pool("openmath")]] * 2, limited))
        self.assertEqual(len(calls), 1)
        self.assertFalse(self.dispatch([[pool("claude", 100)]], self.fail))

        def interrupted(work, meter, route, *args):
            meter.reserve()
            raise OSError("No completion count")

        self.assertFalse(self.dispatch([[pool("codex"), pool("claude")]], interrupted))
        self.assertTrue(worker.Meter(self.meter.path, 50).stopped.is_set())

    def test_all_routes_share_the_lean_decision(self):
        names = []

        def fail(work, meter, route, *args):
            names.append(route["client"])
            return False

        self.assertFalse(self.dispatch([[pool(p) for p in ("antigravity", "claude", "codex", "openmath")]] * 7, fail))
        self.assertEqual(names, ["agy", "claude", "codex", "agy", "opencode", "opencode"])

    def test_native_requests_are_limited_before_delivery(self):
        gateway = self.root / "task_gateway.mjs"
        gateway.write_text("""
import assert from "node:assert/strict"
const {client} = JSON.parse(process.argv[2])
globalThis.fetch = async (url, init) => {
    const body = JSON.parse(init.body)
    assert.equal(init.headers.authorization, "Bearer fixture-only")
    assert.equal(body.max_tokens ?? body.max_output_tokens ?? body.request.generationConfig.maxOutputTokens, 50)
    const response = {
        claude: [{type:"message_delta",usage:{output_tokens:7}}, {type:"message_stop"}],
        codex: [{type:"response.completed",response:{usage:{output_tokens:7}}}],
        agy: [{response:{usageMetadata:{candidatesTokenCount:4,thoughtsTokenCount:3}}}],
    }[client]
    return new Response(response.map(o => "data: "+JSON.stringify(o)+"\\n\\n").join(""))
}
await import(""" + json.dumps(str(CLERK / "task_gateway.mjs")) + ")\n")
        spawn = subprocess.Popen
        for client in ("claude", "codex", "agy"):
            with self.subTest(client=client):
                route = next(r for r in eligible([pool("antigravity"), pool("codex"), pool("claude")])
                             if r["client"] == client)
                plan = worker.client_plan(route, "Task.")
                login = self.root / plan["login"]
                login.parent.mkdir(parents=True, exist_ok=True)
                login.write_text(json.dumps({"access_token": "fixture-only"}))
                probe = self.root / client
                probe.write_text("""#!/usr/bin/python3
import json, pathlib, urllib.request
client = pathlib.Path(__file__).name
path, url = {
    "claude": (".claude/.credentials.json", "https://api.anthropic.com/v1/messages"),
    "agy": (".gemini/antigravity-cli/antigravity-oauth-token",
            "https://cloudcode-pa.googleapis.com/v1internal:streamGenerateContent"),
    "codex": (".codex/auth.json", "https://chatgpt.com/backend-api/codex/responses"),
}[client]
token = json.loads((pathlib.Path.home()/path).read_text())["access_token"]
assert token != "fixture-only"
body = json.dumps(dict(model="fixture",request={})).encode()
req = urllib.request.Request(url, body, {"Authorization":"Bearer "+token,"Content-Type":"application/json"})
with urllib.request.urlopen(req, timeout=8) as response:
    assert response.read().startswith(b"data:")
""".replace('model="fixture"', 'model=' + repr(route["model"])))
                probe.chmod(0o755)
                meter = worker.Meter(self.root / (client + ".usage"), 50)

                def capture(*args, **kwargs):
                    kwargs["stderr"] = log
                    return spawn(*args, **kwargs)

                with patch.object(worker, "HOME", self.root), patch.object(worker, "CLERK", self.root), \
                        patch.object(subprocess, "Popen", side_effect=capture), \
                        patch.object(worker, "PATH", str(self.root)), tempfile.TemporaryFile() as log:
                    ok = worker.native_session(self.work, meter, route, plan, log,
                                               time.monotonic() + 18, str(self.root / (client + ".sock")))
                    log.seek(0)
                    self.assertTrue(ok, log.read().decode()[-2000:])
                self.assertEqual(meter.remaining, 43)
