#!/bin/sh
# Build and run a spec test: SOURCE... (the kernel code plus a spec-test.c
# that restates the ACSL contracts in C) with gcc and sanitizers. Not a
# proof; it just catches specifications that are obviously wrong.
# Usage (from a proof directory): ../../tools/spec-test.sh SOURCE...
set -eu
out=",spec-test"
# The kernel builds with -funsigned-char; the specs should hold either way.
for sign in unsigned signed; do
  gcc -std=gnu11 -O1 -g -I. "-f$sign-char" -fsanitize=undefined,address \
    -fno-sanitize-recover=undefined -o "$out" "$@"
  if ./"$out"; then
    echo "spec-test: OK with $sign char ($*)"
  else
    echo "spec-test: FAILED with $sign char" >&2; exit 1
  fi
done
