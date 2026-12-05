#!/bin/sh
# WP's Bytes memory model (Frama-C 33.0) treats arithmetic on a void *
# as if sizeof(void) were 4: for void *p, it "proves" that p + 1 is the
# same address as (char *)p + 4. GNU C
# (and the kernel) define void * arithmetic as byte arithmetic. So we
# prove a copy of ihex.c with that one declaration changed to char *,
# which means the same thing in GNU C. Everything else is unchanged.
set -eu
cd "$(dirname "$0")"
sed 's|^\tconst void \*p = rec;$|\tconst char *p = (const void *)rec; /* KF: was const void *p = rec; */|' \
	ihex.c > ,ihex-char.c
test "$(diff ihex.c ,ihex-char.c | grep -c '^[<>]')" -eq 2
