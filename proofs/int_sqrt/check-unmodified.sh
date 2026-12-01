#!/bin/sh
# int_sqrt.c's int_sqrt must match the kernel's.
set -eu
cd "$(dirname "$0")"
../../tools/check-unmodified.sh lib/math/int_sqrt.c int_sqrt.c int_sqrt
