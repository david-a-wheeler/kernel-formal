#!/bin/sh
# Check that our changes under contrib/frama-c form a clean patch series
# for Frama-C: export them with git format-patch, apply them with git am to
# a fresh git repo holding the given Frama-C source's coqwp directory, and
# confirm the result matches ours and "git diff --check" is clean.
# Usage: rocq/tools/check-upstream-series.sh [FRAMA_C_SOURCE_DIR]
# Leaves the patches in rocq/,patches (ready for "git am" in a Frama-C
# checkout's root).
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"
src="${1:-$(find "$root/,upstream/src" -maxdepth 1 -name "frama-c-*" -type d | sort | tail -n 1)}"
sub=plugins/wp/share/coqwp
# The series starts after the commit that imported the pristine files.
base="$(git log --format=%h --diff-filter=A -- "contrib/frama-c/$sub/Bits.v" | tail -n 1)"
pdir="$root/rocq/,patches"; adir="$root/rocq/,apply-test"
rm -rf "$pdir" "$adir"
git format-patch -q --relative=contrib/frama-c -o "$pdir" "$base..HEAD" -- contrib/frama-c
git diff --check "$base" HEAD -- contrib/frama-c
mkdir -p "$adir/$(dirname "$sub")"
cp -r "$src/$sub" "$adir/$sub"
cd "$adir"
id='-c user.name=check -c user.email=check@invalid'
# shellcheck disable=SC2086
git init -q && git add -A && git $id commit -q -m "upstream coqwp"
# shellcheck disable=SC2086
git $id am -q --whitespace=error "$pdir"/*.patch
diff -r -x .git -x '*.vo*' -x '*.glob' -x '.*' -x 'Makefile.coq*' \
  "$adir/$sub" "$root/contrib/frama-c/$sub"
echo "check-upstream-series: OK: $(find "$pdir" -name "*.patch" | wc -l) patches apply to $(basename "$src") and match"
