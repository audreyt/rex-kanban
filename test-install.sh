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

symhome="$home/symhome"
mkdir -p "$symhome/.local/share"
ln -s "$home" "$symhome/.local/share/rex-kanban"
if HOME="$symhome" CC=false sh install.sh > "$home/log2" 2>&1; then
  echo "Installer accepted symlinked share dir" >&2
  exit 1
fi
grep -q 'Refusing symbolic link' "$home/log2" || { echo "Missing symlink refusal" >&2; exit 1; }
echo "PASS symlinked share dir rejected before compilation"

fakebin="$home/fakebin"
cleanhome="$home/cleanhome"
mkdir -p "$fakebin" "$cleanhome"
cat > "$fakebin/cc" <<'EOF'
#!/bin/sh
echo "cc: error: expected identifier or '(' before 'return'" >&2
exit 1
EOF
chmod +x "$fakebin/cc"
for tool in sh dirname uname printf rm mkdir chmod; do
  p=$(command -v "$tool" || true)
  [ -n "$p" ] && ln -s "$p" "$fakebin/$tool" 2>/dev/null || true
done
if HOME="$cleanhome" CC= PATH="$fakebin" sh install.sh > "$home/log3" 2>&1; then
  echo "Installer accepted compiler without musttail" >&2
  exit 1
fi
grep -q 'musttail' "$home/log3" || { echo "Missing musttail guidance: $(cat "$home/log3")" >&2; exit 1; }
grep -q 'Debian/Ubuntu' "$home/log3" || { echo "Missing distro install guidance" >&2; exit 1; }
test ! -e "$cleanhome/.local"
echo "PASS fake old cc rejected before writing anything"

mkdir "$home/checksum"
cp install.sh kanban.c "$home/checksum/"
printf '%s\n' 'not the release digest  kanban.c' > "$home/checksum/KANBAN-C.sha256"
if HOME="$cleanhome" sh "$home/checksum/install.sh" >"$home/digest-log" 2>&1; then
  echo "Installer accepted a mismatched source digest" >&2
  exit 1
fi
grep -q 'does not match KANBAN-C.sha256' "$home/digest-log" || { echo "Unexpected digest diagnostic" >&2; exit 1; }
test ! -e "$cleanhome/.local"
echo "PASS wrong source checksum stops installation before writing"
