#!/bin/sh
# SPDX-License-Identifier: CC0-1.0
set -eu
cd "$(dirname "$0")"
umask 077
home=$(mktemp -d "$PWD/test home.XXXXXXXX")
trap 'rm -rf "$home"' EXIT
share="$home/.local/share/rex-kanban"
mkdir -p "$share"
for path in "$share/rex-kanban.lua" "$share/evidence" "$home/.local/bin/kanban"; do
  mkdir -p "$(dirname "$path")"
  ln -s missing "$path"
  if HOME="$home" CC=false sh install.sh > "$home/log" 2>&1; then
    echo "Installer accepted an existing link" >&2
    exit 1
  fi
  grep -q 'Existing install' "$home/log" || { echo "Guard missed $path" >&2; exit 1; }
  test "$(readlink "$path")" = missing
  rm "$path"
done
test ! -e "$home/.local/bin/kanban"
test ! -e "$share/rex-kanban.lua"
test ! -e "$share/evidence"
echo "PASS existing links preserved before compilation"
