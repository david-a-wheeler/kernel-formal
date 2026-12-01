#!/bin/sh
# Verify that memchr.c, minus its ACSL annotation comments, is byte-for-byte
# the memchr() in the kernel tree. Usage: ./check-unmodified.sh [KERNEL_DIR]
set -euo pipefail
cd "$(dirname "$0")"
kernel="${1:-../../linux}"

fn() { sed -n '/^void \*memchr(/,/^}/p' "$1"; }
# Delete whole-line ACSL blocks: from a line starting (after whitespace)
# with "/*@" through the next line containing "*/".
strip_acsl() { sed '/^[[:space:]]*\/\*@/,/\*\//d'; }

tmp=",kernel-memchr.c"
trap 'rm -f "$tmp"' EXIT
fn "$kernel/lib/string.c" > "$tmp"
if fn memchr.c | strip_acsl | diff -u "$tmp" -; then
  echo "OK: memchr.c matches $(git -C "$kernel" describe --tags 2>/dev/null || echo "$kernel") apart from ACSL comments"
else
  echo "MISMATCH: memchr.c differs from the kernel's code (see diff above)" >&2
  exit 1
fi
