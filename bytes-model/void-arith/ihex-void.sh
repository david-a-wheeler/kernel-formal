#!/bin/sh
# Prove proofs/ihex-fixed2/ihex.c as is, i.e., with the kernel's own
# "const void *p = rec;" (no char-variant.sh workaround), with the
# frama-c that $KF_FRAMAC names (default: frama-c). Functions only, SMT
# only: the lemmas don't involve void * and are proved separately by
# that directory's prove.sh.
# Usage: ihex-void.sh LABEL   (writes ,ihex-void.LABEL.json and .txt here)
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
# shellcheck source=../../tools/setup.sh
. "$root/tools/setup.sh"
label="$1"
"$root/tools/memwatch.py" "${KF_FRAMAC:-frama-c}" "$root/proofs/ihex-fixed2/ihex.c" -machdep gcc_x86_64 \
  -wp -wp-rte -wp-model Bytes -wp-prover alt-ergo,z3,cvc5 \
  -wp-auto wp:bitrange,wp:bitshift,wp:bittestrange,wp:bitwised,wp:congruence,wp:range,wp:replace,wp:split \
  -wp-timeout 30 -wp-memlimit 1000 -wp-par "${KF_WP_PAR:-1}" -wp-cache none \
  -wp-smoke-tests -wp-skip-fct=kf_validate,kf_next \
  -wp-report-json "$here/,ihex-void.$label.json" >"$here/,ihex-void.$label.txt" 2>&1 || true
grep -E 'void object|Proved goals' "$here/,ihex-void.$label.txt" || true
python3 -I -c '
import json, sys
for g in json.load(open(sys.argv[1])):
    if not g["passed"]:
        print("unproved:" if not g["smoke"] else "SMOKE-FAILED:", g["goal"])
' "$here/,ihex-void.$label.json"
