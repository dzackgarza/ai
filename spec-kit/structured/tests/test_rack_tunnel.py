"""The database tunnel to rack opens beside another SSH session.

OpenSSH ends a connection whose reverse port another session holds only when
ExitOnForwardFailure is set. The rack entry of the client requests such a port.
"""

import os

from speckit_structured import cli, history
from speckit_structured.store import SqliteWorkflowStore

SSH_WITH_TAKEN_REVERSE_PORT = """#!/bin/sh
case "$*" in
  *ExitOnForwardFailure=yes*)
    echo "Error: remote port forwarding failed for listen port 2222" >&2
    exit 255 ;;
esac
echo "Warning: remote port forwarding failed for listen port 2222" >&2
echo ready
cat >/dev/null
"""


def test_tunnel_opens_while_another_session_holds_the_reverse_port(tmp_path, monkeypatch, capsys):
    ssh = tmp_path / "ssh"
    ssh.write_text(SSH_WITH_TAKEN_REVERSE_PORT)
    ssh.chmod(0o755)
    monkeypatch.setenv("PATH", f"{tmp_path}{os.pathsep}{os.environ['PATH']}")
    monkeypatch.delenv("SPECKIT_DB", raising=False)
    monkeypatch.setattr(cli, "_local_rack_socket", lambda: None)
    monkeypatch.setattr(cli, "PostgresWorkflowStore", lambda _: SqliteWorkflowStore(tmp_path / "state.db"))
    monkeypatch.setattr(history, "origin", lambda: "owner/repo")
    monkeypatch.setattr(history, "refresh", lambda *_, **__: None)

    assert cli.main(["task-states", "owner/repo", "specs/001-example"]) == 0
    assert capsys.readouterr().out.strip() == "{}"
