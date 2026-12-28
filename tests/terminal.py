#!/usr/bin/env python3
# SPDX-License-Identifier: CC0-1.0
# /// script
# requires-python = ">=3.11"
# dependencies = []
# ///
# Run: python3 -B tests/terminal.py /path/to/kanban [output-directory]
"""Observe the writer's output on a fresh, private PTY. No Rex instance is used."""
import fcntl
import hashlib
import os
import pty
import re
import select
import signal
import struct
import subprocess
import sys
import termios
import time
import unicodedata
from pathlib import Path
from tempfile import TemporaryDirectory


def frame(fd: int, needle: bytes) -> bytes:
    data = bytearray()
    end = time.monotonic() + 15
    while needle not in data:
        if not select.select([fd], [], [], max(0, end - time.monotonic()))[0]:
            raise TimeoutError(needle, data[-400:])
        chunk = os.read(fd, 65536)
        if not chunk:
            raise EOFError(data[-400:])
        data.extend(chunk)
    return bytes(data)


def preview(args: list[str], env: dict[str, str], cols: int) -> bytes:
    master, slave = pty.openpty()
    try:
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 24, cols, 0, 0))
        with subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=slave, env=env) as proc:
            data = frame(master, b"[END]")
            assert proc.wait(timeout=5) == 0
        return data.replace(b"\r\n", b"\n")
    finally:
        os.close(slave)
        os.close(master)


def check_selection(binary: Path) -> None:
    with TemporaryDirectory() as folder:
        board = Path(folder)
        env = {"HOME": folder, "PATH": "/usr/bin:/bin", "TERM": "xterm", "KANBAN_LANG": "en"}
        args = [str(binary), "--dir", folder]

        def post(*fields: str) -> None:
            subprocess.run([*args, *fields], env=env, check=True, capture_output=True, timeout=10)

        for cmd in ("ask", "replace", "done", "job", "dismiss", "withdraw", "answer", "sign-text"):
            for fields in ([cmd], [cmd, ""]):
                bad = subprocess.run([*args, *fields], env=env, capture_output=True, timeout=10)
                assert bad.returncode == 2 and not (board / "inbox").exists(), fields
        post("job", "first", "--name", "First", "--state", "running")
        pid, fd = pty.fork()
        if not pid:
            fcntl.ioctl(1, termios.TIOCSWINSZ, struct.pack("HHHH", 28, 80, 0, 0))
            os.execve(binary, args, env)
        try:
            frame(fd, "▸ First".encode())
            post("job", "other", "--name", "Second", "--state", "running")
            post("ask", "other", "--kind", "local", "--title", "Review the second card?")
            update = frame(fd, b"Review the second card?")
            if "▸ First".encode() not in update:
                update += frame(fd, "▸ First".encode())
            assert b"List changed." in update
            os.write(fd, b"\r")
            settled = frame(fd, b"rex-kanban")
            assert b"Back" not in settled
            os.write(fd, b"\r")
            frame(fd, b"First [first]")
            os.write(fd, b"q")
            frame(fd, b"\x1b[?1049l")
            print("PASS missing targets rejected before write; selection by key, timed Enter guard, q exits card")
        finally:
            if not os.waitpid(pid, os.WNOHANG)[0]:
                os.kill(pid, signal.SIGTERM)
                os.waitpid(pid, 0)
            os.close(fd)


def check_hold(binary: Path, output: Path | None, rows: int) -> None:
    with TemporaryDirectory() as folder:
        pid, fd = pty.fork()
        if not pid:
            os.chdir(folder)
            fcntl.ioctl(1, termios.TIOCSWINSZ, struct.pack("HHHH", rows, 48, 0, 0))
            os.execve(binary, [str(binary)], {"HOME": folder, "PATH": "/usr/bin:/bin", "TERM": "xterm"})
        wire = bytearray()
        try:
            ledger = Path(folder) / "ledger"
            wire.extend(frame(fd, b"PENDING WEB"))
            if rows < 20:
                os.write(fd, b"H")
            deadline = time.monotonic() + 0.4
            while (left := deadline - time.monotonic()) > 0 and select.select([fd], [], [], left)[0]:
                wire.extend(os.read(fd, 65536))
            assert b"hold_shown" not in ledger.read_bytes()
            for _ in range(10):
                if b"[END]" in wire:
                    break
                os.write(fd, b"G")
                wire.extend(frame(fd, b"\x1b[0m"))
                while select.select([fd], [], [], 0.08)[0]:
                    wire.extend(os.read(fd, 65536))
            assert all(s in wire for s in (b"[BEGIN]", b"[END]", b"look-alike", b"~s2;", b"~n3;", b"> "))
            assert b"hold_shown" not in ledger.read_bytes()
            os.write(fd, b"H")
            wire.extend(frame(fd, b"\x1b[0m"))
            assert ledger.read_bytes().count(b"hold_shown\t") == 1
            os.write(fd, b"x")
            wire.extend(frame(fd, b"Needs you"))
            assert b"hold_cancel\t" in ledger.read_bytes() and b"hold_commit\t" not in ledger.read_bytes()
            os.write(fd, b"q")
            wire.extend(frame(fd, b"\x1b[?1049l"))
            print(f"PASS hold 48x{rows}: no auto-start, full display, explicit H, x cancelled")
        finally:
            if output:
                (output / f"hold-{rows}.ansi").write_bytes(wire)
            if not os.waitpid(pid, os.WNOHANG)[0]:
                os.kill(pid, signal.SIGTERM)
                os.waitpid(pid, 0)
            os.close(fd)


def exercise(binary: Path, board: Path, output: Path | None) -> None:
    env = {"HOME": str(board), "PATH": "/usr/bin:/bin", "TERM": "xterm-256color", "KANBAN_LANG": "en"}
    args = [str(binary), "--dir", str(board)]

    def command(*options: str) -> str:
        return subprocess.check_output([*args, *options], env=env, timeout=15, text=True)

    (board / "context").mkdir(mode=0o700)
    lines = [f"Row-{i:03d}" for i in range(72)]
    attachment = "### Details\n- [ ] First\n\n```\n" + (" " * 260) + "TAIL\n```\n" + "\n".join(lines)
    (board / "context/draft.md").write_text(attachment, encoding="utf-8")
    command("job", "draft", "--name", "Sample", "--state", "running", "--report", "Preview Εxample")
    command("ask", "draft", "--kind", "local", "--title", "Continue?", "--details", "Last field")
    pid, fd = pty.fork()
    if not pid:
        fcntl.ioctl(1, termios.TIOCSWINSZ, struct.pack("HHHH", 20, 64, 0, 0))
        os.execve(binary, args, env)
    frames = []
    try:
        frames.append(frame(fd, b"Sample"))
        status = command("status")
        qid = status.split("open=")[1].strip().split()[0]
        text = command("sign-text", qid, "yes")
        assert "context: " + attachment.replace("\n", "\\n") + "\n" in text, "missing attachment"
        assert hashlib.sha256(attachment.encode()).hexdigest() in text
        with (board / "words").open("wb") as file:
            subprocess.run([*args, "sign-text", qid, "yes"], stdout=file, env=env, check=True, timeout=10)
        assert (board / "words").read_bytes() == text.encode()
        for name, ms, date in (("renew", "951782400001", "2000-02-29T00:00:00.001Z"),
                               ("reset-clock", "1704067200999", "2024-01-01T00:00:00.999Z")):
            readable = preview([*args, "sign-text", name, ms], env, 80)
            assert date.encode() in readable.split(b"[BEGIN]")[0], readable
            signed = command("sign-text", name, ms)
            assert ms in signed and date not in signed
        for width in (16, 40, 64, 80, 200):
            data = preview([*args, "sign-text", qid, "yes"], env, width)
            body = data.split(b"[BEGIN]\n", 1)[1].split(b"\n[END]")[0].splitlines()
            assert all(r.startswith((b"| ", b"> ")) and r.endswith(b"|") and len(r) < width for r in body)
            assert b"~s260;" in b"".join(r[2:-1] for r in body) and b"look-alike" in data
        for data in (b"a" * 1048577, b"before\x00after", b"invalid\xff"):
            (board / "context/draft.md").write_bytes(data)
            result = subprocess.run([*args, "sign-text", qid, "yes"], env=env, capture_output=True, timeout=10)
            assert result.returncode != 0 and b"unreadable context" in result.stderr, result.stderr
        controls = "".join(chr(i) for i in range(1, 0x110000) if unicodedata.category(chr(i)) in ("Cc", "Cf"))
        (board / "context/draft.md").write_text(controls)
        safe = preview([*args, "sign-text", qid, "yes"], env, 80).decode()
        assert all(c == "\n" or unicodedata.category(c) not in ("Cc", "Cf") for c in safe)
        assert "~u8;" in safe and "~u127;" in safe and "~u155;" in safe
        (board / "context/draft.md").write_text(attachment)
        print(f"PASS file == pipe; five PTY widths; {len(controls)} Unicode Cc/Cf characters")
        os.write(fd, b"\r")
        frames.append(frame(fd, b"Row-001"))
        assert b"TAIL" in frames[-1] and b"### Details" in frames[-1] and b"~s260;" in frames[-1]
        assert b"look-alike" in frames[-1] and b"[BEGIN]" in frames[-1]
        os.write(fd, b"G")
        frames.append(frame(fd, b"Row-019"))
        assert b"expires:" not in frames[-1], "jump skipped unread rows"
        for row in (37, 55, 71):
            os.write(fd, b"G")
            frames.append(frame(fd, lines[row].encode()))
        os.write(fd, b"G")
        frames.append(frame(fd, b"expires: 0"))
        if b"Dismiss" not in frames[-1]:
            os.write(fd, b"G")
            frames.append(frame(fd, b"Dismiss"))
        wire = b"".join(frames)
        assert all(line.encode() in wire for line in lines)
        assert b"Last field" in wire and b"expires: 0" in wire and b"[END]" in wire
        assert b"\nanswer\t" not in (board / "ledger").read_bytes()
        os.write(fd, b"y")
        frames.append(frame(fd, b"Answered: yes"))
        assert "running=1" in command("status")
        rows = (board / "ledger").read_text().splitlines()
        ids = [r.split("\t")[2] for r in rows if r.split("\t")[0] in {"answer", "board", "setup"}]
        assert len(ids) == len(set(ids)) == 3
        assert all(re.fullmatch(r"wr_[a-f0-9]{64}", value) for value in ids)
        os.write(fd, b"b")
        frames.append(frame(fd, b"Needs you"))
        rule = board / "allowed_signers"
        rule.touch(mode=0o600)
        rule.write_text("test-rule\n")
        digest = hashlib.sha256(b"test-rule").hexdigest()
        frames.append(frame(fd, digest[:16].encode()))
        assert digest in (board / "ledger").read_text()
        os.write(fd, b"q")
        frames.append(frame(fd, b"\x1b[?1049l"))
        result = subprocess.run([*args, "sign-text", qid, "yes"], env=env, capture_output=True, timeout=10)
        assert result.returncode != 0 and not result.stdout and b"question is not open" in result.stderr
        print("PASS PTY 64x20: 72/72 rows, long line, full v4 text, bounded G, local decision, writer IDs, signer notice")
        print("PASS partial, NUL and invalid UTF-8 attachments refused")
    finally:
        if output:
            output.mkdir(parents=True, exist_ok=True)
            (output / "terminal.ansi").write_bytes(b"".join(frames))
        if not os.waitpid(pid, os.WNOHANG)[0]:
            os.kill(pid, signal.SIGTERM)
            os.waitpid(pid, 0)
        os.close(fd)


if __name__ == "__main__":
    check_selection(Path(sys.argv[1]).resolve())
    with TemporaryDirectory() as folder:
        exercise(Path(sys.argv[1]).resolve(), Path(folder), Path(sys.argv[2]) if len(sys.argv) > 2 else None)
    if len(sys.argv) > 3:
        for height in (40, 8):
            check_hold(Path(sys.argv[3]).resolve(), Path(sys.argv[2]), height)
