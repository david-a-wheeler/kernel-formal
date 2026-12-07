#!/bin/sh
# Make ,sort.c: Linux's lib/sort.c with its two "return f(...);" in void
# functions (a GNU extension that Frama-C rejects even with a gcc machdep)
# changed to "f(...); return;". Checks that nothing else differs.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
src="$here/../../linux/lib/sort.c"
sed 's/^\treturn \(__sort_r(.*);\)$/\t\1 return;/' "$src" > "$here/,sort.c"
test "$(diff "$src" "$here/,sort.c" | grep -c '^[<>]')" -eq 4
