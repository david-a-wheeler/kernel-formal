#!/bin/sh
# Run WP's test suite (default and gcc_x86_64 machdeps) and our corpus
# with the Frama-C 33.0 tree as it is (e.g., unpatched or with a
# candidate patch), saving logs in ,cmp/LABEL. Comparing two labels'
# logs shows what the patch changes. Usage: compare.sh LABEL
set -u
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
FC="${FC:-$root/.tmp/frama-c-33.0}"
out="$here/,cmp/$1"; rm -rf "$out"; mkdir -p "$out"
. "$root/,env.sh"
cd "$FC"
build() {
  # A unique string changes the binary, so dune reruns every test (it
  # doesn't know the tests depend on FRAMAC_MACHDEP).
  sed -i '/^let _kf_run_label = /d' src/plugins/wp/ctypes.ml
  echo "let _kf_run_label = \"$1\"" >> src/plugins/wp/ctypes.ml
  KF_MEM_MB=3500 "$root/tools/memwatch.py" dune build -j 2 @install >/dev/null 2>&1 ||
    { echo "build failed" >&2; exit 1; }
}
suite() {
  build "$out-$1"
  ( if [ -n "$2" ]; then export FRAMAC_MACHDEP="$2"; fi
    bin/test.sh src/plugins/wp/tests > "$out/suite-$1.log" 2>&1 )
  echo "suite-$1: $(grep -c '^+++ ' "$out/suite-$1.log") output diffs," \
    "$(grep -c 'No such file\|Error: Alias\|I/O error' "$out/suite-$1.log") harness errors"
}
suite default ""
suite gcc gcc_x86_64
sed -i '/^let _kf_run_label = /d' src/plugins/wp/ctypes.ml
fc() { dune exec --no-build --root "$FC" -- frama-c "$@"; }
run() { # NAME MODEL MACHDEP FILE [ARGS...]
  name="$1"; model="$2"; md="$3"; f="$4"; shift 4
  fc -machdep "$md" "$f" -wp -wp-rte -wp-model "$model" \
    -wp-prover alt-ergo,z3 -wp-timeout 5 -wp-par 2 -wp-status "$@" \
    > "$out/$name-$model.log" 2>&1
  echo "$name-$model: exit $?, $(grep 'Proved goals' "$out/$name-$model.log")"
}
G=gcc_x86_64; B="$root/bytes-model"; P="$root/proofs"
for m in Bytes Typed; do
  run void-arith $m $G "$B/void-arith/void-arith.c"
  run fnptr $m $G "$B/void-arith/fnptr.c"
  run blen $m $G "$B/void-arith/blen.c"
  run regression $m $G "$B/void-arith/void_arith.c"
  run odd-sizes $m "$B/machdep-sizes/odd-sizes.yaml" "$B/machdep-sizes/odd-sizes.c"
  run fncast $m $G "$here/fncast.c"
  run ihex $m $G "$P/ihex-fixed2/ihex.c"
  run memchr $m $G "$P/memchr/memchr.c" -cpp-extra-args="-I$P/memchr"
  run hex2bin $m $G "$P/hex2bin/hex2bin.c" -cpp-extra-args="-I$P/hex2bin"
  run int_sqrt $m $G "$P/int_sqrt/int_sqrt.c" -cpp-extra-args="-I$P/int_sqrt"
  run sort $m $G "$here/,sort.c" -cpp-extra-args="-nostdinc -I$here/kernel-stubs"
done
