#!/bin/sh
# Check that the proof tools are the versions we've recorded and that WP will
# drive them correctly. Run after ". ,env.sh"; proof scripts call it first
# (via tools/setup.sh) so a drifted or misconfigured tool can't quietly
# change a result.
#
# Why: without our project Why3 config (WHY3CONFIG), WP's own detection
# can't parse Alt-Ergo's "2.4.3-free" version string, picks a driver for a
# newer Alt-Ergo, and Alt-Ergo then reports "Failure" on goals it can prove
# (we tested this on memchr). apt upgrades can also silently change Z3/CVC5.
#
# Note: we use "grep ... >/dev/null", not "grep -q", in pipelines: grep -q
# can exit before the writer finishes, and with pipefail the writer's
# SIGPIPE makes the pipeline fail.
set -u
set -o pipefail
want_framac="${KF_WANT_FRAMAC:-34.0~beta (Selenium)}"
want_why3="1.8.2"
want_altergo="2.4.3-free"
want_z3="4.13.3"
want_cvc5="1.3.2"
want_coq="8.20.1"

bad=0
fail() { echo "check-tools: $*" >&2; bad=1; }
same() { [ "$2" = "$3" ] || fail "$1 is '$2', expected '$3'"; }
has() { printf '%s\n' "$1" | grep "$2" "$3" >/dev/null; } # has TEXT GREPFLAGS PATTERN
ver() { "$@" 2>/dev/null | sed -n 's/.*[Vv]ersion \([0-9][0-9.]*\).*/\1/p' | head -n 1; }

{ [ -n "${WHY3CONFIG:-}" ] && [ -f "$WHY3CONFIG" ]; } ||
  fail "WHY3CONFIG isn't set to an existing file; source ,env.sh"
same frama-c "$(frama-c -version 2>/dev/null)" "$want_framac"
same why3 "$(ver why3 --version)" "$want_why3"

# Check the binaries Why3 (and so WP) actually runs: the absolute paths in
# its config, not whatever is first on $PATH.
w3conf="$(why3 config show 2>/dev/null)"
# field PROVER-NAME KEY: KEY's value in the prover's main (non-alternative)
# entry. For "command", that's the program path.
field() {
  printf '%s\n' "$w3conf" | awk -v want="$1" -v key="$2" '
    function emit() { if (alt == "" && name == want && val != "") print val }
    /^\[/ { emit(); name = ""; alt = ""; val = "" }
    /^name = /        { name = $0; sub(/^name = "/, "", name); sub(/"$/, "", name) }
    /^alternative = / { alt = $3 }
    $1 == key && $2 == "=" {
      val = $0; sub(/^[a-z_]+ = "/, "", val); sub(/"$/, "", val)
      if (key == "command") { sub(/^'"'"'/, "", val); sub(/'"'"'.*/, "", val) }
    }
    END { emit() }' | head -n 1
}
ae="$(field Alt-Ergo command)"; z3="$(field Z3 command)"
cvc5="$(field CVC5 command)"; coqtop="$(field Coq command)"
same "alt-ergo ($ae)" "$("${ae:-false}" --version 2>/dev/null)" "$want_altergo"
same "z3 ($z3)" "$(ver "${z3:-false}" -version)" "$want_z3"
same "cvc5 ($cvc5)" "$(ver "${cvc5:-false}" --version)" "$want_cvc5"
same "coqtop ($coqtop)" "$(ver "${coqtop:-false}" --version)" "$want_coq"
# coqc checks interactive proofs outside WP (e.g., check-assumptions.sh).
same "coqc ($(command -v coqc))" "$(ver coqc --version)" "$want_coq"
# Alt-Ergo 2.4 needs Why3's "alt_ergo" driver (native .ae input).
same "Why3 driver for Alt-Ergo" "$(field Alt-Ergo driver)" "alt_ergo"

# OSS only: Alt-Ergo >= 2.5 isn't OSS (see lab-notebook.md).
pkgs="$(opam list --installed --short 2>/dev/null)"
has "$pkgs" -x alt-ergo-free || fail "opam package alt-ergo-free isn't installed"
if has "$pkgs" -xE 'alt-ergo|alt-ergo-lib|alt-ergo-parsers'; then
  fail "a non-OSS Alt-Ergo package is installed"
fi

# What WP itself sees (it reads WHY3CONFIG).
provers="$(frama-c -wp-list-provers 2>/dev/null)"
for p in "Alt-Ergo   ${want_altergo%-free}" "CVC5       $want_cvc5" \
         "Coq        $want_coq" "Z3         $want_z3"; do
  has "$provers" -F "Prover $p " || fail "WP doesn't list prover '$p'"
done

if [ "$bad" -ne 0 ]; then
  echo "check-tools: FAILED; see above" >&2
  exit 1
fi
echo "check-tools: OK (Frama-C $want_framac, Why3 $want_why3, Alt-Ergo $want_altergo, Z3 $want_z3, CVC5 $want_cvc5, Coq $want_coq)"
