#!/bin/sh
# Prove int_sqrt.c against its ACSL contracts in int_sqrt.h with Frama-C/WP:
# SMT solvers and WP's tactics, plus Rocq for goals with a proof script in
# wp-session/interactive/ (using our realization of WP's bit theories).
# WP counts an "Admitted." proof as proved, so we also check what each
# Rocq proof assumes (rocq/tools/check-assumptions.sh). That check trusts
# ACSL lemmas, which WP proves as separate goals, so we also refuse ACSL
# axioms, which WP doesn't prove. Extra arguments go to frama-c (e.g.,
# -wp-interactive update to create Rocq stubs). tools/memwatch.py stops
# a run that uses too much memory in total (KF_MEM_MB); -wp-memlimit also
# limits each prover, and -wp-par how many run at once.
set -euo pipefail
cd "$(dirname "$0")"
root="$(cd ../.. && pwd)"
# shellcheck source=../../tools/setup.sh
. "$root/tools/setup.sh"

name=int_sqrt
timeout=30  # seconds per prover attempt
./check-unmodified.sh
if grep -n -E '\<(axiom|axiomatic)\>' "$name.c" "$name.h"; then
  echo "$name: ACSL axioms aren't allowed (they're unproved)" >&2; exit 1
fi
out="$("$root/tools/memwatch.py" frama-c -cpp-extra-args="-I." "$name.c" \
  -wp -wp-rte -wp-smoke-tests -wp-prover alt-ergo,z3,cvc5,coq \
  -wp-auto wp:bitrange,wp:bitshift,wp:bittestrange,wp:bitwised,wp:congruence,wp:range,wp:replace,wp:split \
  -wp-interactive batch -wp-session wp-session \
  -wp-why3-extra-config "$WP_COQ_CONF" \
  -wp-timeout "$timeout" -wp-memlimit 1000 -wp-par "${KF_WP_PAR:-1}" -wp-cache none -wp-status \
  -wp-report-json ,report.json "$@" 2>&1)"
echo "$out"
"$root/tools/proof-times.py" ,report.json "$timeout"
all_proved "$out" || { echo "$name: not all goals proved" >&2; exit 1; }
if [ -d wp-session/interactive ]; then
  "$root/tools/memwatch.py" "$root/rocq/tools/check-assumptions.sh" wp-session ||
    { echo "$name: a Rocq proof relies on unexpected assumptions" >&2; exit 1; }
fi
echo "$name: OK"
