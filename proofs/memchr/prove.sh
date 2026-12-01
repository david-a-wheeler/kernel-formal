#!/bin/sh
# Prove memchr.c against its ACSL contract in memchr.h with Frama-C/WP.
# -wp-rte also generates and proves absence of runtime errors (C undefined
# behavior such as invalid memory reads). Extra arguments go to frama-c.
#
# We use the (experimental) Bytes memory model. The default Typed model treats
# memory read through char * (which is how Frama-C sees void *) and through
# unsigned char * as different, so the kernel's void * -> unsigned char *
# conversion produces unprovable goals. The "+cast" variant would accept it,
# but WP documents it as unsafe, so we don't use it.
set -euo pipefail
cd "$(dirname "$0")"
root="$(cd ../.. && pwd)"
# shellcheck source=../../tools/setup.sh
. "$root/tools/setup.sh"

./check-unmodified.sh
out="$(frama-c -cpp-extra-args="-I." memchr.c \
  -wp -wp-rte -wp-fct memchr -wp-model Bytes \
  -wp-prover alt-ergo,z3,cvc5 -wp-timeout 10 -wp-cache none "$@" 2>&1)"
echo "$out"
all_proved "$out" || { echo "memchr: not all goals proved" >&2; exit 1; }
echo "memchr: OK"
