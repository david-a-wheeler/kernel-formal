#!/bin/sh
# memchr.c's memchr() must match the kernel's (lib/string.c), apart from
# ACSL annotations. Usage: ./check-unmodified.sh [KERNEL_DIR]
set -eu
cd "$(dirname "$0")"
if [ $# -gt 0 ]; then KERNEL_DIR="$1"; export KERNEL_DIR; fi
../../tools/check-unmodified.sh lib/string.c memchr.c memchr
