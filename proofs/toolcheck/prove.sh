#!/bin/sh
# Tool check for the WP -> Why3 -> Rocq path (see lab-notebook.md).
# succ is proved by WP's simplifier; flip's postcondition is proved in Rocq
# (wp-session/interactive/flip_ensures.v) through our realization of WP's bit
# theories, so this also checks the realization is built and wired in. WP counts
# an "Admitted." proof as proved, so we also check what the Rocq proof
# assumes (rocq/tools/check-assumptions.sh).
set -euo pipefail
cd "$(dirname "$0")"
root="$(cd ../.. && pwd)"
# shellcheck source=../../tools/setup.sh
. "$root/tools/setup.sh"

out="$("$root/tools/memwatch.py" frama-c toolcheck.c -wp -wp-prover qed,coq -wp-interactive batch \
  -wp-session wp-session -wp-cache none -wp-timeout 60 -wp-memlimit 1000 -wp-par "${KF_WP_PAR:-1}" \
  -wp-why3-extra-config "$WP_COQ_CONF" "$@" 2>&1)"
echo "$out"
all_proved "$out" || { echo "toolcheck: not all goals proved" >&2; exit 1; }

"$root/tools/memwatch.py" "$root/rocq/tools/check-assumptions.sh" wp-session ||
  { echo "toolcheck: some Rocq proof relies on unexpected assumptions" >&2; exit 1; }
echo "toolcheck: OK"
