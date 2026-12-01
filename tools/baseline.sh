#!/bin/sh
# Baseline: what Frama-C/WP proves with only automatic tools (no Rocq).
# Usage: tools/baseline.sh DIR FILE MODE [frama-c args...]
#   DIR   a proof directory, e.g., proofs/hex2bin
#   FILE  its C file, e.g., hex2bin.c (the specs are in its header)
#   MODE  noinv: strip all ACSL from FILE first (loop invariants, ghost
#         code), so it's the specs alone; inv: use FILE as it is.
# Runs WP with all our OSS SMT solvers ("solvers"), then again adding all
# of WP's proof-search strategies ("auto"); BASELINE_RUNS selects runs
# (default "solvers auto"). Reports go in DIR/baseline/MODE-RUN.txt.
# -wp-rte adds goals for C undefined behavior; -wp-smoke-tests checks that
# no precondition or loop invariant is contradictory (a contradiction
# would make everything "provable"). tools/memwatch.py stops a run that
# uses too much memory in total (KF_MEM_MB).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
dir="$1"; file="$2"; mode="$3"; shift 3
cd "$dir"
# shellcheck source=setup.sh
. "$root/tools/setup.sh"
./check-unmodified.sh
case "$mode" in
  noinv) src=",noinv-$file"
         sed -e '/^[[:space:]]*\/\*@.*\*\//d' -e '/^[[:space:]]*\/\*@/,/\*\//d' \
             -e '/^[[:space:]]*\/\/@/d' "$file" > "$src" ;;
  inv) src="$file" ;;
  *) echo "baseline: MODE must be noinv or inv" >&2; exit 2 ;;
esac
mkdir -p baseline
strategies=wp:bitrange,wp:bitshift,wp:bittestrange,wp:bitwised
strategies=$strategies,wp:congruence,wp:range,wp:replace,wp:split
run() {
  name="$mode-$1"; shift
  "$root/tools/memwatch.py" frama-c -cpp-extra-args="-I." "$src" \
    -wp -wp-rte -wp-smoke-tests -wp-prover alt-ergo,z3,cvc5 \
    -wp-timeout 10 -wp-memlimit 1000 -wp-par "${KF_WP_PAR:-1}" -wp-cache none -wp-status "$@" \
    >"baseline/$name.txt" 2>&1 || true
  grep -E -i '^\[wp\] \[(timeout|unknown|failed)|proved goals|smoke|error|abort' \
    "baseline/$name.txt" | sed "s/^/$name: /" || true
}
runs="${BASELINE_RUNS:-solvers auto}"
case " $runs " in *" solvers "*) run solvers "$@" ;; esac
case " $runs " in *" auto "*) run auto -wp-auto "$strategies" "$@" ;; esac
