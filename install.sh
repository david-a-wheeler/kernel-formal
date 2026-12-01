#!/bin/sh
# Install a pinned Linux kernel source tree plus a deductive-verification
# toolchain: Frama-C + WP, Why3, Alt-Ergo, Z3, CVC5, and (optionally) Rocq/Coq.
# Everything installed must be OSS. In particular, Alt-Ergo >= 2.5 (opam
# package "alt-ergo") uses the OCamlPro Non-Commercial License, which isn't
# OSS, so we install "alt-ergo-free" (2.4.x, CeCILL-C) instead. The two
# packages conflict, so asking for alt-ergo-free keeps the other one out.
#
# Everything except the apt packages lives inside this project directory:
#   linux/    shallow clone of the kernel (no history)
#   verker/   VerKer's ACSL specs for lib/string.c (prior work to redo)
#   .opam/    private opam root (OCaml, Frama-C, Why3, Alt-Ergo, Rocq)
#   ,env.sh   source this to put the tools on your PATH
#
# It's idempotent: rerun it and it skips what's already done.
# Override defaults with environment variables, e.g.:
#   KERNEL_TAG=v7.3.7 FRAMAC_VERSION=33.0 INSTALL_ROCQ=0 ./install.sh

# pipefail is POSIX only since POSIX.1-2024, and dash only recently gained
# it (Ubuntu 26.04's dash has it); an older /bin/sh may reject this line.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
KERNEL_TAG="${KERNEL_TAG:-v7.3.7}"
# kernel.org's git server refused us (HTTP 403); the stable mirror on GitHub works.
KERNEL_URL="${KERNEL_URL:-https://github.com/gregkh/linux.git}"
VERKER_URL="${VERKER_URL:-https://github.com/evdenis/verker.git}"
FRAMAC_VERSION="${FRAMAC_VERSION:-33.0}"   # needs why3 >= 1.8.2 & < 1.9
INSTALL_ROCQ="${INSTALL_ROCQ:-1}"
SWITCH="${SWITCH:-frama}"
export OPAMROOT="${OPAMROOT:-$ROOT/.opam}"
export OPAMYES=1
# Keep Why3's prover config in the project, not ~/.why3.conf, so it's
# visible inside the compartment and doesn't affect anything else.
export WHY3CONFIG="${WHY3CONFIG:-$ROOT/.why3.conf}"

log() { printf '\n=== %s\n' "$*"; }

# --- 1. Linux kernel source -------------------------------------------------
if [ -f "$ROOT/linux/Makefile" ]; then
  log "Kernel source already present: $(git -C "$ROOT/linux" describe --tags 2>/dev/null || echo unknown)"
else
  log "Cloning Linux $KERNEL_TAG (depth 1)"
  git clone --depth 1 --single-branch --branch "$KERNEL_TAG" \
    -c advice.detachedHead=false "$KERNEL_URL" "$ROOT/linux"
fi

# --- 2. VerKer specs (prior work: Frama-C proofs of lib/string.c) -----------
if [ -d "$ROOT/verker/.git" ]; then
  log "VerKer already present"
else
  log "Cloning VerKer"
  git clone --depth 1 "$VERKER_URL" "$ROOT/verker"
fi

# --- 3. System packages -----------------------------------------------------
# Frama-C isn't packaged in Ubuntu 26.04, so it comes from opam below.
# Z3 and CVC5 come from apt: they're slow to build and Why3 finds them on PATH.
log "Installing apt packages (needs sudo)"
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
  opam git curl unzip rsync bubblewrap build-essential m4 pkg-config \
  autoconf libgmp-dev zlib1g-dev graphviz z3 cvc5

# --- 4. opam root and switch, kept inside this directory ---------------------
if [ ! -f "$OPAMROOT/config" ]; then
  log "Initializing opam root at $OPAMROOT"
  # Sandboxing uses bwrap, which often can't nest inside a sandboxed compartment.
  # --no-setup: don't edit your shell startup files.
  opam init --bare --no-setup --disable-sandboxing
fi

if ! opam switch list --short | grep -qx "$SWITCH"; then
  log "Creating opam switch '$SWITCH' with Frama-C $FRAMAC_VERSION"
  # One solve: opam picks an OCaml version compatible with everything.
  opam switch create "$SWITCH" --packages="ocaml-base-compiler,frama-c.$FRAMAC_VERSION,alt-ergo-free"
else
  log "Ensuring Frama-C $FRAMAC_VERSION and Alt-Ergo (free) in switch '$SWITCH'"
  opam install --switch="$SWITCH" "frama-c.$FRAMAC_VERSION" alt-ergo-free
fi
# Fail loudly if the non-OSS Alt-Ergo got in anyway.
for pkg in alt-ergo alt-ergo-lib alt-ergo-parsers; do
  if opam list --switch="$SWITCH" --installed --short | grep -qx "$pkg"; then
    echo "ERROR: non-OSS package $pkg is installed; remove it." >&2
    exit 1
  fi
done

# --- 5. Optional: Rocq/Coq for interactive proofs via Why3 -------------------
# Why3's Coq support is the separate why3-coq package; opam must find a
# version that fits our pinned Why3. If it can't, carry on without it.
if [ "$INSTALL_ROCQ" = 1 ]; then
  log "Installing Rocq/Coq support for Why3 (optional)"
  if ! opam install --switch="$SWITCH" why3-coq; then
    echo "WARNING: couldn't install why3-coq for this Why3 version; skipping Rocq." >&2
    echo "         SMT proofs will still work. Try INSTALL_ROCQ=0 to silence this." >&2
  fi
fi

# --- 6. Register provers with Why3 (Frama-C's WP calls them through Why3) ----
log "Detecting provers"
opam exec --switch="$SWITCH" -- why3 config detect
# alt-ergo-free reports its version as "2.4.3-free", which Why3's detection
# pattern doesn't match, so Why3 records an empty version and falls back to
# its Alt-Ergo 2.6 driver. Why3 picks the driver from the recorded version,
# so we record the numeric version; Why3 then uses its own 2.4 driver.
ae_version="$(opam exec --switch="$SWITCH" -- alt-ergo --version | sed -n 's/^\([0-9.]*\)-free$/\1/p')"
if [ -n "$ae_version" ]; then
  sed -i '/^name = "Alt-Ergo"/,/^version/ s/^version = ""/version = "'"$ae_version"'"/' "$WHY3CONFIG"
fi
opam exec --switch="$SWITCH" -- why3 config list-provers

# --- 7. Environment helper --------------------------------------------------
cat > "$ROOT/,env.sh" <<EOF
# Source me: . ,env.sh
export OPAMROOT="$OPAMROOT"
export WHY3CONFIG="$WHY3CONFIG"
eval "\$(opam env --root="$OPAMROOT" --switch="$SWITCH" --set-root --set-switch)"
EOF

# --- 8. Smoke test --------------------------------------------------------
# First, each prover must prove a trivial goal through Why3. WP's own
# simplifier proves the ACSL test below without calling any prover, so that
# test alone wouldn't show the provers work.
log "Smoke test"
smoke_mlw="$ROOT/,smoke.mlw"
cat > "$smoke_mlw" <<'EOF'
theory T
  use int.Int
  goal g: forall x y: int. x < y -> x + 1 <= y
end
EOF
for prover in alt-ergo z3 cvc5; do
  if ! opam exec --switch="$SWITCH" -- why3 prove -P "$prover" "$smoke_mlw" | grep -q Valid; then
    echo "ERROR: prover $prover failed the smoke test" >&2
    exit 1
  fi
  echo "$prover: OK"
done
rm -f "$smoke_mlw"

smoke="$ROOT/,smoke.c"
cat > "$smoke" <<'EOF'
/*@ requires x > -2147483647 - 1;
    ensures \result >= 0;
    ensures \result == x || \result == -x;
    assigns \nothing;
*/
int my_abs(int x) { return x < 0 ? -x : x; }
EOF
opam exec --switch="$SWITCH" -- frama-c -wp -wp-rte -wp-prover alt-ergo,z3,cvc5 "$smoke"
rm -f "$smoke"

log "Done. Run '. ,env.sh' to use frama-c, why3, alt-ergo, z3, and cvc5."
