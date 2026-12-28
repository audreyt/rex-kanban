#!/usr/bin/env python3
# SPDX-License-Identifier: CC0-1.0
"""Check the public service worker returned by the installed phone listener."""
import hashlib
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import time


def check(root: Path) -> None:
    web = root / ".local/share/rex-kanban/evidence/web"
    names = (
        "page/phone.html", "page/phone.html", "page/manifest.webmanifest", "page/sw.js",
        "page/icon.svg", "page/icon-192.png", "page/icon-512.png", "page/apple-touch-icon.png",
        "page/style.css", "page/phone.js", "page/i18n.js", "page/view.js", "page/card.js",
        "page/chart.js", "page/context.js", "page/answers.js", "page/signs.js", "page/review.js",
        "page/gen/board.mjs", "../flow/flow.mjs", "../flow/kernel.mjs", "../flow/attention/kernel.mjs",
        "../flow/trace/trace.mjs", "../flow/trace/kernel.mjs",
    )
    edition = hashlib.sha256(b"".join((web / name).read_bytes() for name in names)).hexdigest()[:16]
    with tempfile.TemporaryDirectory(dir="/tmp") as folder:
        board = Path(folder)
        (board / "web.json").write_text('{"phoneOrigin":"https://board.example.com"}\n')
        (board / "web.json").chmod(0o600)
        (board / "ledger").touch(mode=0o600)
        with subprocess.Popen([root / ".local/bin/kanban", "--dir", board, "web"],
                              env=dict(os.environ, HOME=str(root)), stdout=subprocess.DEVNULL) as server:
            try:
                end = time.monotonic() + 20
                while not (board / "web/active-origin").exists():
                    if time.monotonic() > end or server.poll() is not None:
                        raise RuntimeError("phone listener did not start")
                    time.sleep(0.05)
                with socket.socket(socket.AF_UNIX) as connection:
                    connection.settimeout(5)
                    connection.connect(str(board / "web/phone.sock"))
                    connection.sendall(b"GET /sw.js HTTP/1.1\r\nHost: board.example.com\r\nConnection: close\r\n\r\n")
                    with connection.makefile("rb") as stream:
                        headers, body = stream.read().split(b"\r\n\r\n", 1)
                assert headers.startswith(b"HTTP/1.1 200 ") and b"no-cache" in headers
                version = next(line for line in body.splitlines() if line.startswith(b"const VERSION = "))
                print(f"phone edition {edition}; served {version.decode()}", flush=True)
                assert version == f"const VERSION = 'rex-kanban-shell-{edition}';".encode()
                assert b"__PHONE_EDITION__" not in body
                print("PASS served phone edition")
            finally:
                server.terminate()
                server.wait(timeout=10)


if __name__ == "__main__":
    check(Path(sys.argv[1]).resolve())
