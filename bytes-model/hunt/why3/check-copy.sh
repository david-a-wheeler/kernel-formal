#!/bin/sh
# Check WP 33.0's Bytes memcpy definition against its read_*_copy_sep
# lemmas: with the installed library, Alt-Ergo and CVC5 prove both goals of
# copy_clash.mlw (a byte is 0 and also 1). Then make a copy of the library
# with 34.0's fix (the target block, not the source block) in ,fixedlib/
# and check that by_definition no longer proves.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
# shellcheck source=/dev/null
. "$root/,env.sh"
lib="$(opam var share)/frama-c/share/wp/why3"
fixed="$here/,fixedlib"
rm -rf "$fixed"; mkdir -p "$fixed"
cp -r "$lib/frama_c_wp" "$fixed/"; chmod -R u+w "$fixed"
sed -i 's/(bwrite_seq (get msrc psrc.base) ptgt.offset/(bwrite_seq (get mtgt ptgt.base) ptgt.offset/' \
  "$fixed/frama_c_wp/membytes_le.mlw"
for L in "$lib" "$fixed"; do
  echo "== library $L"
  for p in alt-ergo cvc5; do
    why3 prove -L "$L" -P "$p" -t 20 "$here/copy_clash.mlw" 2>&1 |
      grep -E "^Goal|result" | paste - - | sed "s/^/$p: /"
  done
done
