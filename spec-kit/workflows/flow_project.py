from __future__ import annotations

import json
import os
import subprocess
import tempfile
from collections.abc import Iterator
from contextlib import contextmanager
from pathlib import Path
from typing import Protocol

COMMAND = Path(__file__).resolve().parents[2] / "scripts/speckit-flow"


class Invoke(Protocol):
    def __call__(
        self,
        *args: str,
        succeeds: bool = True,
        error: str = "Stale or invalid stage occurrence",
    ) -> dict: ...


@contextmanager
def project(prefix: str) -> Iterator[Invoke]:
    with tempfile.TemporaryDirectory(prefix=prefix) as temp:
        root = Path(temp)
        subprocess.run(["git", "init", "-q", str(root)], check=True, timeout=30)
        spec = root / ".specify"
        spec.mkdir()
        (spec / "integration.json").write_text(
            json.dumps(
                {
                    "version": "1.4.4",
                    "integration_state_schema": 1,
                    "installed_integrations": ["claude"],
                    "integration_settings": {
                        "claude": {"script": "sh", "invoke_separator": "-"}
                    },
                    "integration": "claude",
                    "default_integration": "claude",
                }
            )
        )
        env = {**os.environ, "SPECIFY_INIT_DIR": str(root)}

        def invoke(
            *args: str,
            succeeds: bool = True,
            error: str = "Stale or invalid stage occurrence",
        ) -> dict:
            proc = subprocess.run(
                [str(COMMAND), *args],
                cwd=root,
                env=env,
                text=True,
                capture_output=True,
                check=False,
                timeout=30,
            )
            assert (proc.returncode == 0) == succeeds, (
                args,
                proc.returncode,
                proc.stdout,
                proc.stderr,
            )
            if not succeeds:
                assert error in proc.stderr, proc.stderr
                return {}
            data = json.loads(proc.stdout)
            print(data.get("status"), data.get("occurrence_id"), flush=True)
            return data

        yield invoke
