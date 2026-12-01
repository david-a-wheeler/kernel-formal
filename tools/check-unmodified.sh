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
# Delete ACSL: //@ lines, and /*@ ... */ comments (one line or several)
# that start a line. Fail if any text follows an ACSL comment's closing
# */ on the same line, since deleting that line would hide C code from
# this comparison. (A line with C code *before* /*@ isn't deleted, so it
# shows up as a mismatch.)
strip_acsl() {
  awk '
    function after_close(s) { return substr(s, index(s, "*/") + 2) }
    function check(s) {
      if (after_close(s) ~ /[^ \t]/) {
        printf "check-unmodified: %s:%d: text after an ACSL comment'"'"'s */\n", FILENAME, NR > "/dev/stderr"
        bad = 1
      }
    }
    inblock { if (index($0, "*/")) { check($0); inblock = 0 }; next }
    /^[ \t]*\/\*@/ {
      rest = substr($0, index($0, "/*@") + 3)
      if (index(rest, "*/")) check(rest); else inblock = 1
      next
    }
    /^[ \t]*\/\/@/ { next }
    { print }
    END { if (inblock) { printf "check-unmodified: %s: unclosed /*@\n", FILENAME > "/dev/stderr"; bad = 1 }
          exit bad }
  ' "$1"
}
fn() { sed -n "/^[a-z][a-z0-9_ *]*[ *]$1(/,/^}/p"; }
mkdir -p "$root/.tmp"  # gitignored, so a fresh clone lacks it
tmp="$(mktemp -d "$root/.tmp/check-unmodified.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
strip_acsl "$ours" > "$tmp/stripped" || exit 1
status=0
for name in "$@"; do
  fn "$name" < "$kfile" > "$tmp/kernel"
  fn "$name" < "$tmp/stripped" > "$tmp/ours"
  if [ ! -s "$tmp/kernel" ]; then
    echo "MISSING: $name not found in $kfile" >&2; status=1
  elif diff -u "$tmp/kernel" "$tmp/ours"; then
    echo "OK: $name matches $krel ($(git -C "$kernel" describe --tags 2>/dev/null || echo "$kernel"))"
  else
    echo "MISMATCH: $name in $ours differs from the kernel (see diff above)" >&2; status=1
  fi
done
exit "$status"
