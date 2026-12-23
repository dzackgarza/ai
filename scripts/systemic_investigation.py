#!/usr/bin/env python3
import os
import sys
from pathlib import Path

flow = Path(__file__).resolve().parents[1] / "spec-kit/workflows/formal/.lake/build/bin/flow"
os.execv(flow, [str(flow), "investigation", *sys.argv[1:]])
