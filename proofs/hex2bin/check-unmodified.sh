#!/bin/sh
# hex2bin.c's functions must match the kernel's, and hex2bin.h's EINVAL
# must be the kernel's value.
set -eu
cd "$(dirname "$0")"
../../tools/check-unmodified.sh lib/hexdump.c hex2bin.c hex_to_bin hex2bin
f="${KERNEL_DIR:-../../linux}/include/uapi/asm-generic/errno-base.h"
if grep -q '^#define[[:space:]]*EINVAL[[:space:]]*22[[:space:]]' "$f"; then
  echo "OK: EINVAL is 22, as in the kernel"
else
  echo "MISMATCH: EINVAL in $f isn't 22" >&2; exit 1
fi
