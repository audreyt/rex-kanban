#!/usr/bin/env python3
# SPDX-License-Identifier: CC0-1.0
"""Check the byte boundary, line resumption and stable CLI fields on local data."""
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time

MAX = 1024 * 1024
REFUSAL = b"\toversize\t.\n"


def run(binary: Path, test: str) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        env = {"HOME": tmp, "PATH": "/usr/bin:/bin", "KANBAN_LANG": "en"}
        args = [str(binary), "--dir", tmp]
        ledger = base / "ledger"
        inbox = base / "inbox"

        def cli(*options: str) -> str:
            return subprocess.check_output([*args, *options], env=env, timeout=10, text=True).strip()

        def wait_for(data: bytes) -> bytes:
            end = time.monotonic() + 12
            while time.monotonic() < end:
                rows = ledger.read_bytes() if ledger.exists() else b""
                if data in rows:
                    return rows
                time.sleep(0.05)
            raise AssertionError(f"no {data!r} in ledger")

        def writer() -> subprocess.Popen:
            return subprocess.Popen(args, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)

        name = "Plan A=B\nreview" if test == "status" else "Before"
        cli("job", "one", "--name", name, "--state", "running")
        with writer() as process:
            try:
                wait_for(b"\tone\t")
                if test == "status":
                    qid = cli("ask", "one", "--kind", "local", "--title", "Review draft?", "--qid", "9")
                    wait_for(qid.encode())
                    status = cli("status")
                    print(status, flush=True)
                    assert "status=blocked:Plan~u32;A~u61;B~u10;review " in status
                    assert len(status.splitlines()) == 1 and status.count("=") == 13
                    print("PASS status: one name token, 13 fields")
                    return
                with inbox.open("ab", buffering=0) as out:
                    out.write(b" " * MAX + b"\n")
                    cli("job", "edge", "--name", "Exactly at limit", "--state", "running")
                    assert REFUSAL not in wait_for(b"\tedge\t")
                    out.write(b" " * (MAX + 1))
                    wait_for(REFUSAL)
                    out.write(b"continued\n")
                    cli("job", "after", "--name", "After", "--state", "running")
                    rows = wait_for(b"\tafter\t")
                    assert rows.count(REFUSAL) == 1
                    print("PASS inbox: 1 MiB accepted, one over-limit refusal, next job recorded")
            finally:
                process.send_signal(signal.SIGTERM)
                process.wait(timeout=10)
        with writer() as process:
            try:
                cli("job", "restart", "--name", "Restart", "--state", "running")
                assert wait_for(b"\trestart\t").count(REFUSAL) == 1
                print("PASS inbox: one refusal after replay")
            finally:
                process.send_signal(signal.SIGTERM)
                process.wait(timeout=10)


if __name__ == "__main__":
    run(Path(sys.argv[1]).resolve(), sys.argv[2])
