import sys
from pathlib import Path

from ai_review_ci import timing

work, name, *hold = sys.argv[1:]
run = timing.Run(Path(work))
with run.span(name, timing.command_operation(["true", name], Path(work), {})):
    if hold:
        print(run.recorder.run, flush=True)
        sys.stdin.read()
run.close()
print(run.recorder.run)
