from pathlib import Path
import os
import subprocess
import tempfile


with tempfile.TemporaryDirectory(prefix="owner-sdd-validation-") as temp:
    root = Path(temp)
    (root / ".specify").mkdir()
    subprocess.run(
        ["specify", "workflow", "add", str(Path(__file__).with_name("owner-sdd.yml").resolve()), "--dev"],
        cwd=root,
        env={**os.environ, "SPECIFY_INIT_DIR": str(root)},
        check=True,
        timeout=30,
    )
