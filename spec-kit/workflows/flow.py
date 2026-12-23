import json
import subprocess
from pathlib import Path

type Json = None | bool | int | str | list[Json] | dict[str, Json]

FLOW = Path(__file__).resolve().parent / "formal/.lake/build/bin/flow"


def decide(name: str, payload: Json) -> Json:
    done = subprocess.run(
        [str(FLOW), "decide", name],
        input=json.dumps(payload) + "\n",
        capture_output=True,
        text=True,
        check=True,
    )
    result = json.loads(done.stdout)
    if "error" in result:
        raise ValueError(result["error"])
    return result["ok"]


def tasks(payload: Json) -> Json:
    done = subprocess.run(
        [str(FLOW), "tasks"],
        input=json.dumps(payload) + "\n",
        capture_output=True,
        text=True,
    )
    if done.returncode:
        raise ValueError(done.stderr.strip())
    return json.loads(done.stdout)
