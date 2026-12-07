#!/bin/sh
# Generate the tests (gen.py), run WP's Bytes model on them, summarize.
# Usage: run.sh LABEL [MODEL]  (MODEL defaults to Bytes). Runs $KF_FRAMAC
# (default: frama-c). Writes ,ops.LABEL.json and ,ops.LABEL.txt here.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
# shellcheck source=../../tools/setup.sh
. "$root/tools/setup.sh"
label="$1"; model="${2:-Bytes}"
python3 -I "$here/gen.py" "$here"
"$root/tools/memwatch.py" "${KF_FRAMAC:-frama-c}" -machdep gcc_x86_64 "$here/,ops.c" \
  -wp -wp-model "$model" -wp-prover alt-ergo -wp-timeout "${KF_TIMEOUT:-2}" \
  -wp-par "${KF_WP_PAR:-2}" -wp-cache none \
  -wp-report-json "$here/,ops.$label.json" >"$here/,ops.$label.txt" 2>&1 || true
grep -E 'Proved goals|User Error|fatal' "$here/,ops.$label.txt" || true
python3 -I "$here/summarize.py" "$here/,ops.$label.json"
