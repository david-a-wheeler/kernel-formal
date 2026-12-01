#!/bin/sh
# Print what each WP interactive Rocq proof in SESSION/interactive relies on.
# WP's batch mode counts a proof ending in "Admitted." as proved, so check
# with this too. A clean proof prints only "Closed under the global context"
# or a list of expected base axioms; anything else (e.g., wp_goal itself, or a
# STUB lemma from the realization) means the proof isn't complete.
# Usage: rocq/tools/check-assumptions.sh SESSION [realized]
set -eu
session="$1"; mode="${2:-realized}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
why3lib="$(why3 --print-libdir)/coq"
work="$root/rocq/,check"; rm -rf "$work"; mkdir -p "$work"
for f in "$session"/interactive/*.v; do
  [ -e "$f" ] || continue
  b="$(basename "$f" .v)"
  m="g_$(printf '%s' "$b" | tr -c 'A-Za-z0-9_\n' _)"
  { cat "$f"; printf '\nPrint Assumptions wp_goal.\n'; } > "$work/$m.v"
  echo "== $b"
  if [ "$mode" = realized ]; then
    (cd "$work" && coqc -R "$why3lib" Why3 -R "$root/contrib/frama-c/plugins/wp/share/coqwp" "" "$m.v" 2>&1)
  else
    (cd "$work" && coqc -R "$why3lib" Why3 "$m.v" 2>&1)
  fi | grep -v '^Warning\|^\[\|^File .*line.*characters' | sed -n '/^Axioms:\|^Closed under\|Error/,$p'
done
