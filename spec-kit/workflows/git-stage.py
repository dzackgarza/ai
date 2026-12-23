import os
import sys
from pathlib import Path

FLOW = Path(__file__).resolve().parent / "formal/.lake/build/bin/flow"

if __name__ == "__main__":
    os.execv(FLOW, [str(FLOW), "stage", *sys.argv[1:]])
