#!/bin/sh
# SPDX-License-Identifier: CC0-1.0
set -eu
umask 077
cd "$(dirname "$0")"
case $(uname -s) in Linux|Darwin) ;; *) echo "Use Linux or macOS." >&2; exit 1 ;; esac
: "${HOME:?Set HOME}"
bin="$HOME/.local/bin"
share="$HOME/.local/share/rex-kanban"
target="$bin/kanban"
action="$share/rex-kanban.lua"
evidence="$share/evidence"
for dest in "$target" "$action" "$evidence"; do
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    echo "Existing install: $dest. See README.md for upgrades; keep your data." >&2
    exit 1
  fi
done
mkdir -p "$bin" "$share"
tmp=$(mktemp "$bin/kanban.XXXXXXXX")
stage=
claimed=no
cleanup() {
  if [ "$claimed" = yes ] && ! [ "$target" -ef "$tmp" ]; then
    # Roll back only our own links and the directory we exclusively created.
    if [ "$action" -ef "$stage/action" ]; then rm -f "$action"; fi
    rm -rf "$evidence"
  fi
  rm -f "$tmp"
  if [ -n "$stage" ]; then rm -rf "$stage"; fi
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
echo "Building rex-kanban locally with ${CC:-cc}..."
nice "${CC:-cc}" -std=c11 -O1 -pthread kanban.c -lm -o "$tmp"
strip "$tmp"
chmod 755 "$tmp"
stage=$(mktemp -d "$share/.install.XXXXXXXX")
install -m 600 rex-kanban.lua "$stage/action"
mkdir "$evidence"
claimed=yes
cp -R src core rules history flow kanban.bend PROOF.bend LAWS.bend verify.py "$evidence/"
"$tmp" laws "$evidence" >/dev/null
ln "$stage/action" "$action"
ln "$tmp" "$target"
printf '%s\n' 'Installed. Continue with PATH and the one-shot action in README.md.' \
  'Adding the action to init.lua is optional.'
