#!/bin/sh
# Find every path by which WP calls Ctypes.object_of on a void or a
# function type. Needs a Frama-C 33.0 tree ($FC, default
# .tmp/frama-c-33.0) with instrument.diff applied: that makes those two
# cases of object_of print a tagged call stack to stderr. Runs WP's own
# test suite (default and gcc_x86_64 machdeps) and our tests, keeping
# all output in ,logs/; summarize.py then groups the call stacks.
# The path must not contain a comma (Frama-C splits option values at
# commas), hence .tmp/ rather than ,build/.
set -u
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
FC="${FC:-$root/.tmp/frama-c-33.0}"
logs="$here/,logs"; rm -rf "$logs"; mkdir -p "$logs"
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
  build "$1"
  ( if [ -n "$2" ]; then export FRAMAC_MACHDEP="$2"; fi
    bin/test.sh src/plugins/wp/tests > "$logs/suite-$1.log" 2>&1 )
  echo "suite-$1: $(grep -c '^+++ ' "$logs/suite-$1.log") output diffs," \
    "$(grep -c 'No such file\|Error: Alias\|I/O error' "$logs/suite-$1.log") harness errors"
}
suite default ""
suite gcc gcc_x86_64
sed -i '/^let _kf_run_label = /d' src/plugins/wp/ctypes.ml
fc() { dune exec --no-build --root "$FC" -- frama-c "$@"; }
run() { # NAME MODEL MACHDEP FILE [ARGS...]
  name="$1"; model="$2"; md="$3"; f="$4"; shift 4
  fc -machdep "$md" "$f" -wp -wp-rte -wp-model "$model" -wp-prover none "$@" \
    > "$logs/$name-$model.log" 2>&1
  echo "$name-$model: exit $?"
}
G=gcc_x86_64; B="$root/bytes-model"; P="$root/proofs"
for m in Bytes Typed; do
  run void-arith $m $G "$B/void-arith/void-arith.c"
  run fnptr $m $G "$B/void-arith/fnptr.c"
  run blen $m $G "$B/void-arith/blen.c"
  run regression $m $G "$B/void-arith/void_arith.c"
  run odd-sizes $m "$B/machdep-sizes/odd-sizes.yaml" "$B/machdep-sizes/odd-sizes.c"
  run ihex $m $G "$P/ihex-fixed2/ihex.c"
  run memchr $m $G "$P/memchr/memchr.c" -cpp-extra-args="-I$P/memchr"
  run hex2bin $m $G "$P/hex2bin/hex2bin.c" -cpp-extra-args="-I$P/hex2bin"
  run int_sqrt $m $G "$P/int_sqrt/int_sqrt.c" -cpp-extra-args="-I$P/int_sqrt"
done
# Typed takes over 20 minutes on this file even without provers.
run ops Bytes $G "$B/ops/,ops.c"
python3 -I "$here/summarize.py" "$logs"
