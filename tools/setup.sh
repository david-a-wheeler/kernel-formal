# Source me from proof scripts after setting $root to the project root:
# loads the tool environment and stops unless tools/check-tools.sh passes,
# so a script can't run with the wrong tools or Why3 config.
# The proof scripts run one prover at a time (-wp-par "${KF_WP_PAR:-1}") to
# limit memory use on small machines and keep timings clean; set
# KF_WP_PAR=2 or more to run provers in parallel.
# shellcheck shell=sh
: "${root:?set root before sourcing tools/setup.sh}"
if [ ! -f "$root/,env.sh" ]; then
  echo "setup: $root/,env.sh is missing; run install.sh first" >&2
  exit 1
fi
# shellcheck source=/dev/null
. "$root/,env.sh"
# Trial hook: KF_FRAMAC_TREE=DIR runs the Frama-C built in source tree DIR
# (dune build @install) instead of the switch's, and KF_WANT_FRAMAC tells
# check-tools.sh which version to expect. The tree must be built against
# this switch. A wrapper on $PATH covers scripts that call frama-c directly.
if [ -n "${KF_FRAMAC_TREE:-}" ]; then
  kf_bin="$root/.tmp/framac-tree-bin"
  mkdir -p "$kf_bin"
  printf '#!/bin/sh\nexec dune exec --no-build --root "%s" -- frama-c "$@"\n' \
    "$KF_FRAMAC_TREE" > "$kf_bin/frama-c"
  chmod +x "$kf_bin/frama-c"
  PATH="$kf_bin:$PATH"; export PATH
  : "${KF_WANT_FRAMAC:?set KF_WANT_FRAMAC with KF_FRAMAC_TREE}"
  export KF_WANT_FRAMAC
fi
"$root/tools/check-tools.sh" || exit 1

# all_proved TEXT: succeed only if WP's summary in TEXT says every goal is
# proved ("Proved goals: N / N").
all_proved() {
  ap_line="$(printf '%s\n' "$1" | grep -E 'Proved goals: *[0-9]+ / [0-9]+' | tail -n 1)"
  [ -n "$ap_line" ] || return 1
  ap_n="$(printf '%s\n' "$ap_line" | sed -E 's/.*Proved goals: *([0-9]+) \/ ([0-9]+).*/\1/')"
  ap_m="$(printf '%s\n' "$ap_line" | sed -E 's/.*Proved goals: *([0-9]+) \/ ([0-9]+).*/\2/')"
  [ "$ap_n" = "$ap_m" ]
}

# Why3 needs absolute paths in the config that makes WP's Rocq goals use
# our realization, so generate it for this checkout. Frama-C splits the
# value of -wp-why3-extra-config at commas, so $WP_COQ_CONF is relative to
# the current directory (the checkout's own path may contain a comma,
# e.g., ,fresh/ from "make fresh-check").
sed "s|@COQWP@|$root/contrib/frama-c/plugins/wp/share/coqwp|g" \
  "$root/rocq/wp-coq-realized.conf.in" > "$root/rocq/.wp-coq-realized.conf"
WP_COQ_CONF="$(python3 -I -c 'import os, sys; print(os.path.relpath(sys.argv[1]))' \
  "$root/rocq/.wp-coq-realized.conf")"
case "$WP_COQ_CONF" in
  *,*) echo "setup: can't use $WP_COQ_CONF: Frama-C splits it at the comma" >&2
       exit 1 ;;
esac
export WP_COQ_CONF

# check_acsl_trust C_FILE H_FILE: refuse ACSL that's assumed rather than
# proved. Anywhere: "axiom"/"axiomatic" (WP doesn't prove axioms, and our
# Rocq assumption check trusts what WP declares) and "admit" (Frama-C
# assumes an admit annotation without proof). In C_FILE, which holds the
# kernel code plus proof aids (loop annotations, assertions, ghost code,
# lemmas), also "requires" and "assumes", so the only contracts are the
# reviewed ones in H_FILE. (This matches words anywhere in the files,
# comments included; rename a comment if it trips this.)
check_acsl_trust() {
  bad_lines="$(grep -n -E '\<(axiom|axiomatic|admit)\>' "$1" "$2" || true)
$(grep -n -E '\<(requires|assumes)\>' "$1" | sed "s|^|$1:|" || true)"
  if [ -n "$(printf '%s' "$bad_lines" | tr -d '[:space:]')" ]; then
    printf '%s\n' "$bad_lines" | sed '/^$/d' >&2
    echo "check_acsl_trust: ACSL that would be assumed, not proved (see above)" >&2
    return 1
  fi
}
