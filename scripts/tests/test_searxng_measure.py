import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import subprocess
import threading
import unittest
from urllib.parse import parse_qs, urlsplit

REPO = Path(__file__).resolve().parents[2]
RECORDED = json.loads((REPO / "scripts/tests/fixtures/searxng-measure/responses.json").read_text())
QUERIES = ["OpenAI", "Lean mathlib theorem prover", "SageMath quadratic forms"]


class RecordedInstance(BaseHTTPRequestHandler):
    def do_GET(self):
        parts = urlsplit(self.path)
        params = parse_qs(parts.query)
        if parts.path == "/config":
            self.reply(200, RECORDED["config"])
            return
        key = (params["q"][0], params.get("engines", [""])[0])
        match = [entry for entry in RECORDED["search"] if (entry["q"], entry["engines"]) == key]
        if match:
            self.reply(match[0]["status"], match[0]["body"])
            return
        self.reply(404, {})

    def reply(self, status, body):
        payload = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)


class SearxngMeasureTest(unittest.TestCase):
    def setUp(self):
        server = ThreadingHTTPServer(("127.0.0.1", 0), RecordedInstance)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        self.url = f"http://127.0.0.1:{server.server_port}"

    def measure(self, *engines):
        result = subprocess.run(
            ["just", "--justfile", str(REPO / "justfile"), "searxng-measure", *engines],
            env={**os.environ, "SEARXNG_INSTANCE_URL": self.url},
            capture_output=True, text=True, timeout=60,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        return [json.loads(line) for line in result.stdout.splitlines()]

    def test_engine_that_is_not_loaded_is_reported_and_not_credited_with_default_results(self):
        records = self.measure("notanengine")

        requests = [(r["selection"], r["query"], r["class"]) for r in records if r["kind"] == "request"]
        self.assertEqual(requests, [row for q in QUERIES for row in [("default", q, "relevant"), ("mwmbl", q, "relevant")]])
        self.assertEqual(records[-1]["relevant_engines"], {q: ["mwmbl"] for q in QUERIES})
        self.assertEqual(records[0]["measured"], ["mwmbl"])
        self.assertEqual(records[0]["not_loaded"], ["notanengine"])

    def test_engine_name_with_a_space_is_one_engine(self):
        records = self.measure("duckduckgo browser")

        self.assertEqual(records[0]["measured"], ["mwmbl", "duckduckgo browser"])
        browser = [(r["query"], r["class"], r["unresponsive_engines"]) for r in records if r.get("selection") == "duckduckgo browser"]
        self.assertEqual(browser, [(q, "transport", [["duckduckgo browser", "HTTP connection error"]]) for q in QUERIES])


if __name__ == "__main__":
    unittest.main()
