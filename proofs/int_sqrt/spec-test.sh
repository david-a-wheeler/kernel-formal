#!/bin/sh
# Spec test with E-ACSL; see spec-test.c.
set -eu
cd "$(dirname "$0")"
../../tools/spec-test.sh int_sqrt.c spec-test.c
