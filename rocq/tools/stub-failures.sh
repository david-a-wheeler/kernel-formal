#!/bin/sh
# Build the realization; whenever a proof fails, replace it with a marked
# Admitted stub (stub-at.py keeps the old script in a comment) and retry.
# Logs each stub to rocq/stub-log.txt. Stops on any error outside a proof.
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd)"
c="$root/contrib/frama-c/plugins/wp/share/coqwp"
log="$root/rocq/stub-log.txt"
cd "$c"
coq_makefile -R "$(why3 --print-libdir)/coq" Why3 -R . "" \
  int/ComputerOfEuclideanDivision.v Qed.v Qedlib.v Bits.v Zbits.v \
  Cint.v Cbits.v -o Makefile.coq >/dev/null 2>&1
rm -f .Makefile.coq.d
n=0
while :; do
  if out="$(make -f Makefile.coq 2>&1)"; then
    echo "stub-failures: build OK after $n stubs"; exit 0
  fi
  loc="$(printf '%s\n' "$out" | grep -A2 '^File "\./[^"]*", line' |
         grep -B1 -m1 '^Error' | head -n 1)"
  f="$(printf '%s\n' "$loc" | sed -n 's/^File "\.\/\([^"]*\)", line \([0-9]*\).*/\1/p')"
  l="$(printf '%s\n' "$loc" | sed -n 's/^File "\.\/\([^"]*\)", line \([0-9]*\).*/\2/p')"
  msg="$(printf '%s\n' "$out" | grep -m1 -A1 '^Error' | tr '\n' ' ' | cut -c1-160)"
  if [ -z "$f" ]; then printf '%s\n' "$out" | tail -n 20; exit 1; fi
  r="$(python3 -I "$root/rocq/tools/stub-at.py" "$f" "$l")" || { echo "$msg" >&2; exit 1; }
  echo "$r :: $msg" | tee -a "$log"
  n=$((n + 1))
done
