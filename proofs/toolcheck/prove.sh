#!/bin/sh
# Tool check for the WP -> Why3 -> Rocq path (see lab-notebook.md).
# succ is proved by WP's simplifier; flip's postcondition is proved in Rocq
# (wp-session/interactive/flip_ensures.v) through our realization of WP's bit
# theories, so this also checks the realization is built and wired in. WP counts
# an "Admitted." proof as proved, so we also require Print Assumptions to
# report no axioms at all.
set -euo pipefail
cd "$(dirname "$0")"
root="$(cd ../.. && pwd)"
# shellcheck source=../../tools/setup.sh
. "$root/tools/setup.sh"

out="$(frama-c toolcheck.c -wp -wp-prover qed,coq -wp-interactive batch \
  -wp-session wp-session -wp-cache none -wp-timeout 60 \
  -wp-why3-extra-config "$root/rocq/wp-coq-realized.conf" "$@" 2>&1)"
echo "$out"
all_proved "$out" || { echo "toolcheck: not all goals proved" >&2; exit 1; }

asm="$("$root/rocq/tools/check-assumptions.sh" wp-session)"
echo "$asm"
if [ "$(printf '%s\n' "$asm" | grep -c '^== ')" -ne \
     "$(printf '%s\n' "$asm" | grep -c '^Closed under the global context')" ]; then
  echo "toolcheck: some Rocq proof relies on axioms or stubs" >&2; exit 1
fi
echo "toolcheck: OK"
