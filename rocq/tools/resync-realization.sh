#!/bin/sh
# Re-sync the realization (contrib/.../coqwp Qed.v, Cint.v, Cbits.v) with
# the statements of the installed WP's Why3 theories, in place:
#  1. "why3 realize" merges WP's current statements into the files, keeping
#     proofs whose statements still match;
#  2. restore-helpers.py restores helper lemmas Why3 set aside, renames
#     moved operations, and stubs proofs Why3 left empty;
#  3. define conversions WP added (to_uint128, to_sint128) if undefined;
#  4. stub-failures.sh stubs remaining proofs that no longer compile.
# Every stub says "STUB" and ends in Admitted; they must all be proved
# before the realization is trustworthy (check with "grep -c STUB").
set -eu
set -o pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
c="$root/contrib/frama-c/plugins/wp/share/coqwp"
wpw="$(frama-c -print-share-path)/wp/why3"
work="$root/rocq/,resync"
rm -rf "$work"; mkdir -p "$work/merge" "$work/old"
# Only the theories the installed WP has (WP 34 dropped qed.mlw).
files=""
for f in Qed Cint Cbits; do
  t="$(echo "$f" | tr 'A-Z' 'a-z')"
  [ -f "$wpw/frama_c_wp/$t.mlw" ] || { echo "skipping $f: WP has no $t.mlw"; continue; }
  files="$files $f"
  cp "$c/$f.v" "$work/old/$f.v"; cp "$c/$f.v" "$work/merge/$f.v"
  why3 realize -L "$wpw" -D coq-realize -D "$c/wp-realized.drv" \
    -T "frama_c_wp.$t.$f" -o "$work/merge"
done
for f in $files; do
  python3 -I "$root/rocq/tools/restore-helpers.py" \
    "$work/merge/$f.v" "$work/old/$f.v" "$c/$f.v"
done
python3 -I - "$c/Cint.v" <<'PY'
import sys
f = sys.argv[1]; s = open(f).read()
for name, a, b in [('to_uint128', '0', '340282366920938463463374607431768211456'),
                   ('to_sint128', '(-170141183460469231731687303715884105728)',
                    '170141183460469231731687303715884105728')]:
    old = f"Definition {name} : Numbers.BinNums.Z -> Numbers.BinNums.Z.\nProof.\n\nDefined."
    new = f"Definition {name} : Numbers.BinNums.Z -> Numbers.BinNums.Z.\nexact (to_range {a} {b}).\nDefined."
    if old in s:
        s = s.replace(old, new)
        print(f"defined {name}")
open(f, 'w').write(s)
PY
# Why3 regenerates each file's leading Require block, dropping our
# "Require Import Lia.", but keeps text after the first generated item.
# So keep Lia next to the first "Require Import Qedlib." (which survives).
for f in $files; do
  if ! grep -qx 'Require Import Lia.' "$c/$f.v" &&
     grep -qx 'Require Import Qedlib.' "$c/$f.v"; then
    sed -i '0,/^Require Import Qedlib\.$/s//Require Import Lia.\nRequire Import Qedlib./' "$c/$f.v"
    echo "added Require Import Lia to $f.v"
  fi
done
"$root/rocq/tools/stub-failures.sh"
