#!/usr/bin/env python3
# SPDX-License-Identifier: CC0-1.0
import fcntl
import os
from pathlib import Path
import subprocess
import tempfile


def check() -> None:
    with tempfile.TemporaryDirectory() as home:
        share = Path(home) / ".local/share/rex-kanban"
        web = share / "web"
        web.mkdir(mode=0o700, parents=True)
        env = dict(os.environ, HOME=home)
        with (web / "server.lock").open("xb") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            run = subprocess.run(["sh", "install.sh"], env=env, capture_output=True, timeout=30)
            assert run.returncode != 0 and b"Stop kanban web" in run.stderr, (run.stdout, run.stderr)
            assert not (share / "evidence").exists()
            assert not (Path(home) / ".local/bin/kanban").exists()
            print("PASS active web lock prevents installation before replacement")


if __name__ == "__main__":
    check()
