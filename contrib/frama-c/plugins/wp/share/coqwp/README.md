# Rocq realizations of WP's integer and bit theories

WP describes C integer and bit operations to provers through its Why3
theories (`share/wp/why3/frama_c_wp/`): `Qed`, `Cint`, and `Cbits`. There,
operations such as `land`, `lor`, `lxor`, `lsl`, and `lsr` are abstract
functions constrained by axioms. That's fine for SMT solvers, but in Rocq
(Coq) it means a goal like `(hi << 4) | lo == hi * 16 + lo` can't be
proved: the axioms don't determine the operations (e.g., there's no bit
extensionality), and they can't be computed.

The files here *realize* those three theories: they define every operation
and prove every axiom of the theory as a lemma. With them, WP's Rocq goals
import real definitions, and a checked proof of the realization is also a
machine check that WP's axioms are consistent with C semantics.

Status: realizes the theories of Frama-C 34.0~beta with Why3 1.8.2 and
Coq 8.20.1. It's complete: nothing is `Admitted`. WP 34 dropped the
`Qed` theory, so the driver no longer realizes it; `Qed.v` stays only
for 33.0's goals.

## Files

- `Qed.v`, `Cint.v`, `Cbits.v`: the realizations (Why3 "realize" format).
- `Qedlib.v`, `Bits.v`, `Zbits.v`: definitions and lemmas they build on.
- `int/ComputerOfEuclideanDivision.v`: needed by the above.
- `wp-realized.drv`: Why3 driver extension declaring the three theories
  realized by these modules.

This directory holds only the files we changed (plus the driver). Frama-C's
copy of this directory also has realizations of other theories (e.g.,
`Memory.v`, `Cfloat.v`); they're older, unchanged, and not covered by this
work, so they aren't copied here. Frama-C's copy also has 21 old copies of
Why3's Coq library (`BuiltIn.v`, `int/`, `real/`, ...), which we removed:
they shadow the versions Why3 installs.

## Building

```sh
coq_makefile -R "$(why3 --print-libdir)/coq" Why3 -R . "" \
  int/ComputerOfEuclideanDivision.v Qed.v Qedlib.v Bits.v Zbits.v \
  Cint.v Cbits.v -o Makefile.coq
make -f Makefile.coq
```

## Using with WP

Give Why3 a configuration that adds this directory to Coq's load path and
adds the driver, e.g., `wp-coq-realized.conf` (use absolute paths):

```ini
[prover_modifiers]
name = "Coq"
option = "-R /path/to/coqwp \"\""
driver = "/path/to/coqwp/wp-realized.drv"
```

Then, for example:

```sh
frama-c file.c -wp -wp-prover coq -wp-interactive update \
  -wp-session SESSION -wp-why3-extra-config wp-coq-realized.conf
# edit SESSION/interactive/*.v, then check:
frama-c file.c -wp -wp-prover coq -wp-interactive batch \
  -wp-session SESSION -wp-why3-extra-config wp-coq-realized.conf
```

The generated goal files then `Require` `Qed`, `Cint`, and `Cbits`
instead of declaring their contents as `Parameter`s and `Axiom`s.

**Caution:** WP's batch mode reports a goal as proved if its proof ends in
`Admitted.`, and it can't see stubs in these files. To check a proof
really is complete, append `Print Assumptions wp_goal.` to the goal file
and compile it with `coqc` (same load paths as above); it should list no
axioms beyond those you expect.

## Updating for a new WP version

When WP's theories change, merge their current statements into these
files, keeping proofs whose statements still match, and keep the
modification notices at the top of each file (LGPL-2.1 §2(b) requires
them):

```sh
why3 realize -L "$(frama-c -print-share-path)/wp/why3" \
  -D coq-realize -D wp-realized.drv -T frama_c_wp.cbits.Cbits -o .
```

(likewise for `frama_c_wp.qed.Qed` and `frama_c_wp.cint.Cint`). New or
reworded statements come out with empty proofs. Why3 sets aside lemmas
that are no longer WP statements as "Unused content" comments, keeping
only their proofs; if other proofs use them, restore them as ordinary
lemmas before their first use.
