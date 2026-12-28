#!/bin/sh
# SPDX-License-Identifier: CC0-1.0
# In a disposable extraction with proof tools, Clang, Bun, omowright and Chromium:
# sh tests/check.sh /absolute/new/output-directory
set -eu
umask 077
cd "$(dirname "$0")/.."
case ${1:-} in /*) out=$1 ;; *) echo "Need a fresh absolute output directory" >&2; exit 2;; esac
mkdir "$out" "$out/shots" "$out/clock" "$out/user"
unset KANBAN_DIR KANBAN_KEYS REX_BLOCK REX_SERVER
export CC=clang KANBAN_LANG=en
bend version
b2r --version
rustc --version
bun --version
python3 --version
clang --version
python3 -B verify.py check
sha256sum kanban.c KANBAN-C.sha256 src/evidence.bend web/page/gen/board.mjs \
  flow/kernel.mjs flow/attention/kernel.mjs flow/trace/kernel.mjs \
  web/gate/compiled/wasm/*.js web/gate/compiled/wasm/index.wasm > "$out/generated"
python3 -B rebuild.py
sha256sum -c "$out/generated"
sh test-install.sh
python3 -B tests/install-lock.py
HOME="$out/user" sh install.sh
bin=$out/user/.local/bin/kanban
python3 -B tests/edition.py "$out/user"
python3 -B tests/inbox.py "$bin" status
python3 -B tests/inbox.py "$bin" size
(
  export HOME="$out/user"
  cd "$HOME"
  "$bin" laws > "$out/laws"
  head -1 "$out/laws"
  "$bin" demo no
  "$bin" status
)
bend tests/hold.bend -o "$out/hold.c"
clang -std=c11 -O0 -pthread "$out/hold.c" -lm -o "$out/hold-test"
python3 -B tests/terminal.py "$bin" "$out" "$out/hold-test"
bend tests/clock.bend -o "$out/clock.c"
clang -std=c11 -O0 -pthread "$out/clock.c" -lm -o "$out/clock-test"
(cd "$out/clock" && "$out/clock-test")
bend tests/due.bend -o "$out/due.c"
clang -std=c11 -O0 -pthread "$out/due.c" -lm -o "$out/due-test"
mkdir "$out/due"
(cd "$out/due" && "$out/due-test")
bend tests/records.bend -o "$out/records.c"
clang -std=c11 -O0 -pthread "$out/records.c" -lm -o "$out/records"
(cd "$out" && printf 'start\none\000two\n\377\n結尾\npartial' > lines.txt && ./records)
bun tests/browser.mjs "$out/shots"
python3 -B verify.py adapter
python3 -B verify.py change
python3 -B verify.py mutant
python3 -B verify.py replay
echo "PASS: all archive checks"
