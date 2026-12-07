#!/bin/sh
# Run WP on one test file and summarize its P_/N_ pairs.
# Usage: bytes-model/run-wp.sh FILE.c MODEL [extra frama-c args...]
# MODEL is Bytes or Typed. Writes ,FILE.MODEL.json and ,FILE.MODEL.txt
# next to FILE.c. Runs $KF_FRAMAC (default: frama-c), so you can compare
# with a patched build. (Changing PATH doesn't work: tools/setup.sh
# reloads the opam environment.)
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
# shellcheck source=../tools/setup.sh
. "$root/tools/setup.sh"
file="$1"; model="$2"; shift 2
dir="$(cd "$(dirname "$file")" && pwd)"; base="$(basename "$file" .c)"
json="$dir/,$base.$model.json"; txt="$dir/,$base.$model.txt"
"$root/tools/memwatch.py" "${KF_FRAMAC:-frama-c}" -machdep gcc_x86_64 "$dir/$base.c" \
  -wp -wp-rte -wp-model "$model" -wp-smoke-tests \
  -wp-prover alt-ergo,z3,cvc5 -wp-timeout "${KF_TIMEOUT:-10}" -wp-memlimit 1000 \
  -wp-par "${KF_WP_PAR:-1}" -wp-cache none -wp-report-json "$json" "$@" \
  >"$txt" 2>&1 || true
grep -E 'Warning|Proved goals|error' "$txt" || true
python3 -I "$here/pairs.py" "$json"
