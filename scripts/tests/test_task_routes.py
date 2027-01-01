"""Exercise the sandbox SDK and the local relay with offline provider responses."""

import http.client
import json
import socket
import ssl
import subprocess
import tempfile
import unittest
from pathlib import Path

CLERK = Path(__file__).resolve().parents[2] / "spec-kit/workflows/clerk"


class Gateway(unittest.TestCase):
    def test_native_requests_are_limited_before_delivery(self):
        root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        gateway = root / "gateway.mjs"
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
        login = root / "fixture.json"
        login.write_text(json.dumps({"access_token": "fixture-only"}))
        for client, host, route in [
            ("claude", "api.anthropic.com", "/v1/messages"),
            ("agy", "cloudcode-pa.googleapis.com", "/v1internal:streamGenerateContent"),
            ("codex", "chatgpt.com", "/backend-api/codex/responses"),
        ]:
            with self.subTest(client=client):
                address = str(root / f"{client}.sock")
                options = dict(
                    client=client, address=address, model="fixture",
                    domains=[host, "daily-cloudcode-pa.googleapis.com", "www.googleapis.com"],
                    login=dict(path=str(login), mode="mask", extract=r'"access_token": "([^"]+)"', onExtractNoMatch="error"),
                )
                with subprocess.Popen(["node", gateway, json.dumps(options)], stdin=subprocess.PIPE,
                                      stdout=subprocess.PIPE, text=True) as child:
                    try:
                        relay = json.loads(child.stdout.readline())
                        token = json.loads(Path(relay["login"]).read_text())["access_token"]
                        self.assertNotEqual(token, "fixture-only")
                        trust = ssl.create_default_context(cafile=relay["trust"])
                        with socket.socket(socket.AF_UNIX) as sock:
                            sock.settimeout(8)
                            sock.connect(address)
                            sock.sendall(f"CONNECT {host}:443 HTTP/1.1\r\nHost: {host}\r\n\r\n".encode())
                            self.assertIn(b"200 Connection Established", sock.recv(4096))
                            with trust.wrap_socket(sock, server_hostname=host) as channel:
                                body = json.dumps(dict(model="fixture", request={}))
                                channel.sendall((
                                    f"POST {route} HTTP/1.1\r\nHost: {host}\r\nAuthorization: Bearer {token}\r\n"
                                    f"Content-Type: application/json\r\nContent-Length: {len(body)}\r\n\r\n{body}"
                                ).encode())
                                self.assertEqual(json.loads(child.stdout.readline()), {"request": None})
                                print("50", file=child.stdin, flush=True)
                                self.assertEqual(json.loads(child.stdout.readline()), {"generated": 7})
                                print("true", file=child.stdin, flush=True)
                                with http.client.HTTPResponse(channel) as reply:
                                    reply.begin()
                                    self.assertEqual(reply.status, 200)
                                    self.assertTrue(reply.read().startswith(b"data:"))
                    finally:
                        child.terminate()
