#!/bin/sh
# Check that functions in one of our files, minus ACSL annotations, are
# byte-for-byte the same as in the kernel tree.
# Usage: tools/check-unmodified.sh KERNEL_FILE OUR_FILE NAME...
#   KERNEL_FILE  path relative to the kernel tree (e.g., lib/hexdump.c)
#   NAME         a function name; its definition must start a line with
#                "<type> NAME(" and end with a line "}".
# KERNEL_DIR overrides the kernel tree (default: linux/ in the project).
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
kernel="${KERNEL_DIR:-$root/linux}"
krel="$1"; kfile="$kernel/$1"; ours="$2"; shift 2
# Delete ACSL: one-line and multi-line /*@ ... */ blocks that start a
# line, and //@ lines.
strip_acsl() { sed -e '/^[[:space:]]*\/\*@.*\*\//d' -e '/^[[:space:]]*\/\*@/,/\*\//d' -e '/^[[:space:]]*\/\/@/d'; }
fn() { sed -n "/^[a-z][a-z0-9_ *]*[ *]$1(/,/^}/p"; }
mkdir -p "$root/.tmp"  # gitignored, so a fresh clone lacks it
tmp="$(mktemp -d "$root/.tmp/check-unmodified.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
status=0
for name in "$@"; do
  fn "$name" < "$kfile" > "$tmp/kernel"
  strip_acsl < "$ours" | fn "$name" > "$tmp/ours"
  if [ ! -s "$tmp/kernel" ]; then
    echo "MISSING: $name not found in $kfile" >&2; status=1
  elif diff -u "$tmp/kernel" "$tmp/ours"; then
    echo "OK: $name matches $krel ($(git -C "$kernel" describe --tags 2>/dev/null || echo "$kernel"))"
  else
    echo "MISMATCH: $name in $ours differs from the kernel (see diff above)" >&2; status=1
  fi
done
exit "$status"
