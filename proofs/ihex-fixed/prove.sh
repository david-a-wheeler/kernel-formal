#!/bin/sh
# Prove ihex.c (Greg's usb-next ihex.h code, without our proposed fix) against
# its ACSL spec with Frama-C/WP: SMT solvers and WP's tactics, plus Rocq
# for the lemma with a script in wp-session/interactive/. Uses WP's
# experimental Bytes model, on the char-variant.sh copy (see that script
# for why). Unlike hex2bin, the spec and code share one file, so we can't
# use check_acsl_trust; we refuse axioms and admits, and the only
# unproved contract is the trusted be16_to_cpu stub. The align_mask Rocq
# proof checks 65,542 cases by computation: about 3 minutes and 450 MB.
# EXPECTED RESULT: this version has two known defects (images of 1 to 5
# bytes, and a lone 6-byte end marker; see the lab notebook), so the
# functions run doesn't reach 100% and this script exits 1. The lemmas
# run should still prove everything. proofs/ihex-fixed2 adds the fix.
set -euo pipefail
cd "$(dirname "$0")"
root="$(cd ../.. && pwd)"
# shellcheck source=../../tools/setup.sh
. "$root/tools/setup.sh"

timeout=30  # seconds per SMT attempt
./char-variant.sh
if grep -n -E '\<(axiom|axiomatic|admit)\>' ihex.c >&2; then
  echo "ihex-fixed: ACSL that would be assumed, not proved" >&2
  exit 1
fi
# Two WP runs: the functions (skipping the kf_* wrappers, which exist
# only to give WP entry points and have no contracts), then the lemmas.
# They must be separate: -wp-skip-fct, like -wp-fct, leaves lemmas out.
# (WP still assumes lemmas in the first run; the second proves them.)
wp() {
  report="$1"; shift
  "$root/tools/memwatch.py" frama-c ,ihex-char.c -machdep gcc_x86_64 \
    -wp -wp-rte -wp-model Bytes \
    -wp-prover alt-ergo,z3,cvc5,coq \
    -wp-auto wp:bitrange,wp:bitshift,wp:bittestrange,wp:bitwised,wp:congruence,wp:range,wp:replace,wp:split \
    -wp-interactive batch -wp-session wp-session \
    -wp-why3-extra-config "$WP_COQ_CONF" -wp-interactive-timeout 600 \
    -wp-timeout "$timeout" -wp-memlimit 1000 -wp-par "${KF_WP_PAR:-1}" -wp-cache none -wp-status \
    -wp-report-json "$report" "$@" 2>&1
}
failed=0
for part in functions lemmas; do
  case "$part" in
    functions) out="$(wp ,report-functions.json -wp-smoke-tests -wp-skip-fct=kf_validate,kf_next "$@")" ;;
    lemmas) out="$(wp ,report-lemmas.json -wp-prop=@lemma "$@")" ;;
  esac
  echo "== $part"
  echo "$out"
  "$root/tools/proof-times.py" ",report-$part.json" "$timeout"
  all_proved "$out" || { echo "ihex-fixed: not all $part goals proved" >&2; failed=1; }
done
"$root/tools/memwatch.py" "$root/rocq/tools/check-assumptions.sh" wp-session ||
  { echo "ihex-fixed: a Rocq proof relies on unexpected assumptions" >&2; exit 1; }
[ "$failed" = 0 ] || exit 1
echo "ihex-fixed: OK"
