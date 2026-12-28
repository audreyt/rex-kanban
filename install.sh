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
for dir in "$bin" "$share"; do
  if [ -L "$dir" ]; then
    echo "Refusing symbolic link: $dir" >&2
    exit 1
  fi
done
for dest in "$target" "$action" "$evidence"; do
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    echo "Existing install: $dest. See README.md for upgrades; keep your data." >&2
    exit 1
  fi
done
if [ -d "$share" ]; then
  writer_busy() {
    echo "An existing kanban writer is still running in $share. Quit it (press q) before installing or upgrading." >&2
    exit 1
  }
  web_busy() {
    echo "Cannot take web/server.lock. Stop kanban web before installing or upgrading." >&2
    exit 1
  }
  web_lock="$share/web/server.lock"
  if [ -L "$share/web" ] || [ -L "$web_lock" ] || { [ -e "$web_lock" ] && [ ! -f "$web_lock" ]; }; then
    web_busy
  fi
  if command -v flock >/dev/null 2>&1; then
    if ! flock -n "$share" true 2>/dev/null; then
      writer_busy
    fi
    if [ -f "$web_lock" ] && ! flock -n "$web_lock" true 2>/dev/null; then
      web_busy
    fi
  fi
fi
try_cc() {
  cand="$1"
  [ -n "$cand" ] || return 1
  command -v "$cand" >/dev/null 2>&1 || return 1
  printf '%s\n' \
    'int b(int x);' \
    'int a(int x) { __attribute__((musttail)) return b(x); }' \
    'int main(void) { return a(0); }' \
    | "$cand" -std=c11 -O1 -Werror -x c - -c -o /dev/null >/dev/null 2>&1
}
compiler=
for cand in "${CC:-}" cc clang gcc-15 gcc-16; do
  if try_cc "$cand"; then
    compiler="$cand"
    break
  fi
done
if [ -z "$compiler" ]; then
  echo "Need Clang 13+ or GCC 15+ (musttail): install clang (Debian/Ubuntu: sudo apt install clang; Fedora: sudo dnf install clang; Arch: sudo pacman -S clang)." >&2
  exit 1
fi
if command -v sha256sum >/dev/null 2>&1; then
  hash_line=$(sha256sum kanban.c)
elif command -v shasum >/dev/null 2>&1; then
  hash_line=$(shasum -a 256 kanban.c)
else
  echo "Need sha256sum or shasum to verify kanban.c." >&2
  exit 1
fi
printf 'kanban.c SHA-256: %s\n' "${hash_line%% *}"
IFS= read -r expected < KANBAN-C.sha256
if [ "$hash_line" != "$expected" ]; then
  echo "kanban.c does not match KANBAN-C.sha256; check the release archive." >&2
  exit 1
fi
if [ -d "$share" ] && ! command -v flock >/dev/null 2>&1; then
  probe_dir=$(mktemp -d "${TMPDIR:-/tmp}/rk-lock-probe.XXXXXXXX")
  probe_rc=0
  if printf '%s\n' \
    '#define _DEFAULT_SOURCE' \
    '#define _POSIX_C_SOURCE 200809L' \
    '#define _DARWIN_C_SOURCE' \
    '#include <errno.h>' \
    '#include <fcntl.h>' \
    '#include <sys/file.h>' \
    'int main(int argc, char **argv) {' \
    '  if (argc < 2) return 2;' \
    '  int fd = open(argv[1], O_RDONLY | O_NOFOLLOW | O_NONBLOCK);' \
    '  if (fd < 0) return errno == ENOENT ? 0 : 2;' \
    '  if (flock(fd, LOCK_EX | LOCK_NB) < 0) return (errno == EWOULDBLOCK || errno == EAGAIN) ? 1 : 2;' \
    '  return 0;' \
    '}' | "$compiler" -std=c11 -O1 -x c - -o "$probe_dir/probe" >/dev/null 2>&1; then
    "$probe_dir/probe" "$share" || probe_rc=$?
    if [ "$probe_rc" -eq 0 ] && [ -f "$web_lock" ]; then
      "$probe_dir/probe" "$web_lock" || probe_rc=3
    fi
  else
    probe_rc=2
  fi
  rm -rf "$probe_dir"
  if [ "$probe_rc" -eq 1 ]; then
    echo "An existing kanban writer is still running in $share. Quit it (press q) before installing or upgrading." >&2
    exit 1
  elif [ "$probe_rc" -eq 3 ]; then
    web_busy
  elif [ "$probe_rc" -ne 0 ]; then
    echo "Cannot verify whether a kanban writer is running in $share; quit any running kanban writer and retry." >&2
    exit 1
  fi
fi
mkdir -p "$bin" "$share"
chmod 700 "$share"
tmp=$(mktemp "$bin/kanban.XXXXXXXX")
stage=
claimed=no
cleanup() {
  if [ "$claimed" = yes ] && ! [ "$target" -ef "$tmp" ]; then
    if [ "$action" -ef "$stage/action" ]; then rm -f "$action"; fi
    rm -rf "$evidence"
  fi
  rm -f "$tmp"
  if [ -n "$stage" ]; then rm -rf "$stage"; fi
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
echo "Building rex-kanban locally with $compiler..."
nice "$compiler" -std=c11 -O1 -pthread kanban.c -lm -o "$tmp"
strip "$tmp"
chmod 700 "$tmp"
stage=$(mktemp -d "$share/.install.XXXXXXXX")
install -m 600 rex-kanban.lua "$stage/action"
mkdir "$evidence"
claimed=yes
cp -R src core rules history flow web kanban.bend PROOF.bend LAWS.bend verify.py adapter-mutants.json adapter-check.bend adapter-check.mjs "$evidence/"
chmod -R u+rwX,go-rwx "$evidence"
"$tmp" laws "$evidence" >/dev/null
ln "$stage/action" "$action"
ln "$tmp" "$target"
printf '%s\n' 'Installed. Continue with PATH and the one-shot action in README.md.' \
  'Adding the action to init.lua is optional. Run `kanban web` (needs Bun) for the optional local web board.'
