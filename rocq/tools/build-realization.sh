#!/bin/sh
# Rebuild rocq/wpreal/*.v from Why3's realize merge (rocq/wpcoq-merge) and
# the old port (rocq/wpcoq). See rocq/tools/restore-helpers.py.
set -eu
here="$(cd "$(dirname "$0")/.." && pwd)"
m="$here/wpcoq-merge"; o="$here/wpcoq"; w="$here/wpreal"
for f in Bits Compat Qedlib Zbits; do cp "$m/$f.v" "$w/$f.v"; done
cp "$m/_CoqProject" "$w/"; mkdir -p "$w/int"; cp "$m/int/"*.v "$w/int/"
for f in Qed Cint Cbits; do python3 -I "$here/tools/restore-helpers.py" "$m/$f.v" "$o/$f.v" "$w/$f.v"; done
# WP 33.0 added 128-bit conversions; define them like the 64-bit ones.
python3 -I - "$w/Cint.v" <<'PY'
import sys
f = sys.argv[1]; s = open(f).read()
for name, a, b in [('to_uint128', '0', '340282366920938463463374607431768211456'),
                   ('to_sint128', '(-170141183460469231731687303715884105728)',
                    '170141183460469231731687303715884105728')]:
    old = f"Definition {name} : Numbers.BinNums.Z -> Numbers.BinNums.Z.\nProof.\n\nDefined."
    new = f"Definition {name} : Numbers.BinNums.Z -> Numbers.BinNums.Z.\nexact (to_range {a} {b}).\nDefined."
    assert s.count(old) == 1, name
    s = s.replace(old, new)
open(f, 'w').write(s)
PY
