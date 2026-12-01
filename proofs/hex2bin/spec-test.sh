#!/bin/sh
# Spec test with E-ACSL; see spec-test.c.
set -eu
cd "$(dirname "$0")"
../../tools/spec-test.sh hex2bin.c spec-test.c
