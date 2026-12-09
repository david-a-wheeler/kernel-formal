#!/bin/sh
# Check what each WP interactive Rocq proof in SESSION/interactive relies on.
# WP's batch mode counts a proof ending in "Admitted." as proved, so check
# with this too. Allowed assumptions:
#   - names the goal file itself declares (WP's translations of ACSL logic
#     definitions, e.g., L_pow2_def, and earlier ACSL lemmas, Q_*, which WP
#     proves as their own goals; callers must make sure the sources have
#     no ACSL "axiom", which would also show up here);
#   - base axioms our realization uses (Rocq's functional extensionality
#     and classical reals, and Parameters naming the unspecified results
#     of out-of-range shifts).
# Anything else (e.g., the goal itself, from "Admitted.") is reported, and
# the exit status is 1. The goal is the theorem after "(* Why3 goal *)":
# WP 33 names it wp_goal and WP 34 names it wp.
# Usage: rocq/tools/check-assumptions.sh SESSION [realized]
set -eu
session="$1"; mode="${2:-realized}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
why3lib="$(why3 --print-libdir)/coq"
work="$root/rocq/,check"; rm -rf "$work"; mkdir -p "$work"
base='functional_extensionality_dep sig_forall_dec lsl_undef lsr_undef zbit_test_undef'
status=0
for f in "$session"/interactive/*.v; do
  [ -e "$f" ] || continue
  b="$(basename "$f" .v)"
  m="g_$(printf '%s' "$b" | tr -c 'A-Za-z0-9_\n' _)"
  goal="$(sed -n '/^(\* Why3 goal \*)$/{n;s/^\(Theorem\|Lemma\) \([A-Za-z0-9_]*\).*/\2/p;}' "$f" | tail -n 1)"
  [ -n "$goal" ] || { echo "== $b: no Why3 goal found"; status=1; continue; }
  { cat "$f"; printf '\nPrint Assumptions %s.\n' "$goal"; } > "$work/$m.v"
  if [ "$mode" = realized ]; then
    out="$(cd "$work" && coqc -R "$why3lib" Why3 -R "$root/contrib/frama-c/plugins/wp/share/coqwp" "" "$m.v" 2>&1)" || {
      echo "== $b: FAILED to compile"; printf '%s\n' "$out" | tail -5; status=1; continue; }
  else
    out="$(cd "$work" && coqc -R "$why3lib" Why3 "$m.v" 2>&1)" || {
      echo "== $b: FAILED to compile"; printf '%s\n' "$out" | tail -5; status=1; continue; }
  fi
  declared="$(sed -n 's/^\(Axiom\|Parameter\) \([A-Za-z0-9_'"'"']*\).*/\2/p' "$f")"
  used="$(printf '%s\n' "$out" | sed -n '/^Axioms:/,$p' | sed -n 's/^\([A-Za-z_][A-Za-z0-9_.'"'"']*\) :.*/\1/p' | sed 's/.*\.//')"
  bad=""
  for a in $used; do
    case " $base $(echo $declared) " in *" $a "*) ;; *) bad="$bad $a" ;; esac
  done
  if [ -n "$bad" ]; then
    echo "== $b: NOT OK, unexpected assumptions:$bad"; status=1
  elif [ -n "$used" ]; then
    echo "== $b: OK (assumes only:$(echo $used | tr '\n' ' '))"
  else
    echo "== $b: OK (closed under the global context)"
  fi
done
exit "$status"
