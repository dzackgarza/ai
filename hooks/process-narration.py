"""For sessions that loaded the old python3 command before the Lean migration."""
import os
import sys
from pathlib import Path

path = Path(__file__).resolve()
stop = path.parents[1] / "spec-kit/workflows/formal/.lake/build/bin/stop"
os.execv(stop, [stop, path.with_suffix(".json"), *sys.argv[1:]])
