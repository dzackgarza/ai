from pathlib import Path
import os
import subprocess
import tempfile


with tempfile.TemporaryDirectory(prefix="owner-sdd-validation-") as temp:
    root = Path(temp)
    (root / ".specify").mkdir()
    for workflow in sorted(Path(__file__).resolve().parent.glob("*.yml")):
        subprocess.run(
            ["specify", "workflow", "add", str(workflow), "--dev"],
            cwd=root,
            env={**os.environ, "SPECIFY_INIT_DIR": str(root)},
            check=True,
            timeout=30,
        )
