# Source me from proof scripts after setting $root to the project root:
# loads the tool environment and stops unless tools/check-tools.sh passes,
# so a script can't run with the wrong tools or Why3 config.
# shellcheck shell=sh
: "${root:?set root before sourcing tools/setup.sh}"
if [ ! -f "$root/,env.sh" ]; then
  echo "setup: $root/,env.sh is missing; run install.sh first" >&2
  exit 1
fi
# shellcheck source=/dev/null
. "$root/,env.sh"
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
