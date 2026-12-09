#!/bin/sh
# Replay the Rocq proof (wpsess/) that WP's Bytes float codec axioms are
# inconsistent: it proves float-axioms.c's false ko_bits_f32 from the
# generated axioms alone. Expect "Proved goals: 1 / 1".
set -eu
cd "$(dirname "$0")"
root="$(cd ../.. && pwd)"
# shellcheck source=../../tools/setup.sh
. "$root/tools/setup.sh"
frama-c -machdep gcc_x86_64 float-axioms.c -wp -wp-model Bytes \
  -wp-prover coq -wp-interactive batch -wp-session wpsess \
  -wp-fct store_float -wp-prop ko_bits_f32 -wp-cache none \
  -wp-why3-extra-config "$WP_COQ_CONF"
