<!-- DRAFT for David to review; not posted. A text recipe for issue 1 (frama-c-issue-1-coqwp-realizations.md), meant to be attached to it. It describes the changes instead of supplying code; see frama-c-upstream.md, "Avoiding a CLA". -->
# Recipe: updating WP's Rocq realizations of its integer and bit theories

This explains, step by step, how to make the Rocq (Coq) realizations
in `plugins/wp/share/coqwp/` build again and realize WP's current
`Cint` and `Cbits` theories with nothing `Admitted`. It's written so a
developer (or an AI system) can carry it out without our code.

**Status.** We carried this out for Frama-C 34.0~beta, whose WP
theories (`plugins/wp/share/why3/frama_c_wp/`) are identical to
`master`'s (b0bfb5b0fe), with Why3 1.8.2 and Coq 8.20.1. The result is
complete: no `Admitted`, and `Print Assumptions` on every realized lemma
shows only the base assumptions listed in step 6. (We actually got
there in two steps, first for 33.0 and then for 34.0~beta; the counts
below are from those runs, so going straight to `master` may differ
slightly.)

**Starting point.** `plugins/wp/share/coqwp/` is the same in
34.0~beta and `master`, and nothing in the build refers to it. It's
from an older Coq and older WP theories: it doesn't compile with Coq
8.20, and its statements no longer match WP's.

## Step 1: remove the stale copies of Why3's Coq library

Delete these 21 files. They're old copies of Why3's own realizations,
which Why3 installs (and maintains) under `$(why3 --print-libdir)/coq`;
the copies shadow the maintained versions and no longer compile:

- `BuiltIn.v`, `HighOrd.v`, `bool/Bool.v`
- `int/Abs.v`, `int/ComputerDivision.v`, `int/EuclideanDivision.v`,
  `int/Exponentiation.v`, `int/Int.v`, `int/MinMax.v`, `int/Power.v`
- `map/Const.v`, `map/Map.v`
- `real/Abs.v`, `real/ExpLog.v`, `real/FromInt.v`, `real/MinMax.v`,
  `real/PowerReal.v`, `real/Real.v`, `real/RealInfix.v`,
  `real/Square.v`, `real/Trigonometry.v`

Also delete `Qed.v`: it realizes the `Qed` theory, which WP no longer
has, and nothing below needs it (the realizations use `Qedlib.v`, not
`Qed.v`). Keep `int/ComputerOfEuclideanDivision.v`: it isn't one of
Why3's, and the realizations need it. Then compile against Why3's library, mapping
it to the `Why3` prefix and this directory to the empty prefix:

```sh
coq_makefile -R "$(why3 --print-libdir)/coq" Why3 -R . "" \
  int/ComputerOfEuclideanDivision.v Qedlib.v Bits.v Zbits.v \
  Cint.v Cbits.v -o Makefile.coq
make -f Makefile.coq
```

The other `.v` files (`Memory.v`, `Cfloat.v`, `Cmath.v`, `Vlist.v`,
`Vset.v`, `ArcTrigo.v`, `ExpLog.v`, `Square.v`) realize other theories
and aren't covered here.

## Step 2: port the six files above to Coq 8.20

Change only proof scripts and library names, not statements:

- Replace every `omega` with `lia` (about 250 places), including in
  the local `omegaContradiction` tactic that `Zbits.v` and `Cbits.v`
  define (it becomes `cut False; [contradiction|lia]`). Add `Require Import Lia.` where
  needed; in `Cint.v` and `Cbits.v`, put it right next to `Require
  Import Qedlib.`, because Why3 regenerates the leading block of
  `Require`s in step 4 and would drop it from there.
- Replace removed standard library names:
  - `beq_nat` → `Nat.eqb`, `beq_nat_false_iff` → `Nat.eqb_neq`,
    `beq_nat_refl` → `Nat.eqb_refl`
  - `Zabs_nat` → `Z.abs_nat`, `Zabs_N` → `Z.abs_N`
  - `Max.*` → the corresponding `Nat.max_*`
  - `plus_0_r` → `Nat.add_0_r`, `minus_n_n` → `Nat.sub_diag`,
    `minus_n_O` → `Nat.sub_0_r`, `minus_Sn_m` → `Nat.sub_succ_l`,
    `plus_Snm_nSm` → `Nat.add_succ_comm`, `le_n_S` →
    `Nat.succ_le_mono`
  - `Z_div_mod_eq` → `Z_div_mod_eq_full`
  - `le_plus_minus` has no direct replacement: state the needed
    equation with `replace ... by lia`.
- Change `Hypothesis` outside a section to `Axiom` (Coq treats them
  the same; this is in `Qedlib.v`).
- Add `#[global]` to `Hint` commands, which was the old default.
- Re-prove the map lemmas in `Qedlib.v`: Why3's `Map.set` is now a
  definition and `Map.set_def` is gone, so unfold `Map.set` and
  simplify instead.
- Where Coq 8.20's automation now closes a goal sooner, a following
  tactic fails because there's no goal left; wrap such tactics as
  `all: try (...)`. This happens in `Zbits.v` (some `discriminate`
  cases and the `land_sign`-style bullets) and once in `Cbits.v`.
- `lxor_0`'s old proof cites an unrelated lemma (`orb_false_r`);
  prove it by case analysis instead.

All six files should now compile, still with the old statements.

## Step 3: add a Why3 driver that declares the theories realized

Create `wp-realized.drv` in the same directory, with one line per
realized theory, each of this form:

```
theory frama_c_wp.cint.Cint meta "realized_theory" "frama_c_wp.cint.Cint", "Cint" end
```

and the same for `frama_c_wp.cbits.Cbits` (module `Cbits`). That's
all: `Qed` is gone, and the new `Cdiv` theory defines division
directly, and its 5 lemmas have Why3 proofs in `cdiv/proof.json`, so we
didn't realize it. The driver serves both step 4 and step 7.

## Step 4: merge WP's current statements into the files

For each theory, run Why3's realization generator; it rewrites the
file with WP's current statements, keeping each existing proof whose
statement is unchanged:

```sh
why3 realize -L "$(frama-c -print-share-path)/wp/why3" \
  -D coq-realize -D wp-realized.drv -T frama_c_wp.cbits.Cbits -o .
```

(likewise `-T frama_c_wp.cint.Cint`). Then fix up the output:

1. **Restore helper lemmas.** Why3 turns lemmas that are no longer WP
   statements into "Unused content" comments, keeping only their
   proofs, but other proofs still use them. Copy each one (statement
   and proof) from the step 2 version and put it before its first use,
   with a comment that it's a helper, not one of WP's statements.
   That's 3 in `Cint.v` (`two_power_abs_is_positive`,
   `two_power_abs_plus_pos`, `two_power_abs_plus_one`) and 24 in
   `Cbits.v` (the `*_extraction*` lemmas, e.g.,
   `lnot_extraction_bool`; `is_uint_*` and `is_sint_*`, e.g.,
   `is_uint_lor`; and `bit_testb`). They're ordinary proved lemmas, so
   they add no assumptions. `bit_test_def` is no longer a WP statement
   and nothing needs it.
2. **Follow moved operations.** WP moved the bit operations
   (`lnot`, `land`, `lor`, `lxor`, `lsl`, `lsr`, `bit_test`,
   `bit_testb`) from `Cint` to `Cbits`, so in `Cbits.v` rename
   `Cint.land` to `land`, etc.
3. **Define new conversions.** Why3 leaves new definitions empty.
   Define `to_uint128` as `to_range 0 (2^128)` and `to_sint128` as
   `to_range (-2^127) (2^127)`, like the existing 64-bit ones.
4. **Mark every unproved statement.** Give each proof that Why3 left
   empty, and each old proof that no longer compiles, a `(* STUB *)`
   comment and end it with `Admitted.`, so the files compile and the
   remaining work is easy to find.

Expect about 100 stubs: we had 88 at 33.0 (73 new or reworded
statements and 15 whose old proofs broke, mostly because WP now
defines `lnot x` as `-x - 1`), and 34.0~beta added the 10 mask axioms.

## Step 5: prove the stubs

Most fall to a small set of proof patterns. Try them in order, on
each stub, and keep the first that works:

- `intros; lia`, or `intros; auto with zarith`, or
  `intros; repeat split; intros; lia`.
- Statements about `Cint` conversions and ranges: unfold the
  conversions (e.g., `to_uint8`, `is_sint32`) and `to_range`, then
  `Z.div_mod_to_equations; lia`. Conversions of `lnot` go the same
  way once you unfold `lnot` to `-x - 1`.
- `Qed`'s boolean reflections (`zlt'def`, etc.): unfold the function,
  case on each `if`, and use `Z.ltb_lt`/`Z.ltb_ge` or
  `Z.leb_le`/`Z.leb_gt`.
- Associativity and commutativity of `land`, `lor`, and `lxor`: the
  `Zbits` lemmas `land_assoc`, `land_commut`, `lor_assoc`,
  `lor_commut`, `lxor_assoc`, `lxor_commut`. Idempotence: reassociate
  and use `Zbits.land_idemp`/`lor_idemp`.
- Other bitwise identities: unfold the operations and use `Zbits`'
  `auto_zbits` tactic.
- Range closures (e.g., `land` of two `uint8` values is a `uint8`):
  `Zbits.Z_bitwise_in_uint_range` and `Z_bitwise_in_sint_range`, and
  for `lsr`, `Zbits.lsr_lower_bound` and `lsr_upper_bound`. You can't
  use the sibling lemma here, since WP states each closure before it.
- Lemmas of the form `to_T (op x y) = op x y` given ranges (e.g.,
  `is_uint8_land`): rewrite the conversion with `Cint`'s lemma for that
  width (e.g., `Cint.to_uint_8`) and apply the matching helper (e.g.,
  `is_uint_land`).

These patterns proved 73 of the 88 stubs we had at 33.0. The others,
with the key step for each:

- `to_bool'def` (`Cint.v`): `split`, then the `Z.eqb` reflection
  lemmas.
- `proj_su_sint` (`Cint.v`): its old proof works again once the three
  `two_power_abs_*` helpers come before it.
- `lxor_nilpotent_bis`: reassociate, then `Zbits.lxor_nilpotent` and
  `Zbits.lxor_0`.
- `lxor_1` (`lxor x (-1) = lnot x`): fold `-x - 1` into `Zbits.lnot`,
  then `Zbits.lnot_zlnot_equiv`. `lxor_1bis`: commute, then `lxor_1`.
- `lsl_add`, `lsr_add`, `lsl_lsr_add`: rewrite the shifts by
  nonnegative amounts into arithmetic (`Zbits.lsl_pos`/`lsr_pos`,
  then `lsl_arithmetic_shift`/`lsr_arithmetic_shift`), turn sums of
  shift amounts into products of powers (`Zabs2Nat.inj_add`,
  `Bits.two_power_nat_plus`), and finish with `ring` or `Z.div_div` /
  `Z.div_mul` (powers of two are positive by
  `Bits.two_power_nat_is_positive`).
- `lnot_extraction_bool`: rewrite `-x - 1` as `Zbits.lnot x`, then the
  `unfold_bit_testb` tactic.
- `lsl1_extraction_bool`, `lsl1_extraction` (now helpers): the old
  statement used `Qed.eqb`, which is gone; use `Z.eqb` instead, and
  `Z.eqb_refl`, `Z.eqb_eq`, and `Z.eqb_neq` where the old proofs used
  `Qed.eqb1` and `Qed.eqb_false`.
- `is_sint_lnot`, `is_sint_lsl1_inf`: unfold `Cint.to_sint` and use
  `Cint.id_to_range` (formerly `Cint.id_sint`), then `lia` with
  `lnot x = -x - 1`.
- The 10 mask axioms (`land_mask`, `land_maskbis`, and `land_uintN_mask`
  and `land_uintN_maskbis` for N = 8, 16, 32, 64): add two helpers,
  `lsl 1 n = two_power_nat (Z.abs_nat n)` for `0 <= n` (via
  `Zbits.lsl_pos` and `Zbits.lsl_arithmetic_shift`) and
  `0 <= x < two_power_nat m -> land (two_power_nat m - 1) x = x` (via
  `Zbits.pos_mod_two_power_nat_land_edge` and `Z.mod_small`). Then
  `land_mask` rewrites with the first and applies the second; the
  fixed-width ones `change` the constant (e.g., `255`) to
  `two_power_nat 8 - 1` and apply the second, using `lia` for the
  range; each `bis` version commutes (`Zbits.land_commut`) and applies
  its sibling.

## Step 6: check that it's complete

- No `Admitted` and no `STUB` left in the realized files.
- Run `Print Assumptions` on every realized lemma (240 in `Cint.v`
  and `Cbits.v`, helpers included). The only assumptions are
  `functional_extensionality_dep` and the `Zbits` `Parameter`s
  `lsl_undef`, `lsr_undef`, and `zbit_test_undef`, which name the
  unspecified results of out-of-range operations and claim nothing. In particular, none of `Qedlib.v`'s own `Axiom`s is used.

This is also a machine check that WP's axioms in these theories are
consistent: each one is proved from definitions of the operations.

## Step 7: use the realization from WP

Give Why3 an extra configuration (absolute paths) that adds this
directory to Coq's load path and adds the driver:

```ini
[prover_modifiers]
name = "Coq"
option = "-R /path/to/coqwp \"\""
driver = "/path/to/coqwp/wp-realized.drv"
```

and pass it to WP with `-wp-why3-extra-config FILE`, along with
`-wp-prover coq -wp-interactive update` (then `batch`). Generated goal
files then `Require` the realized modules instead of declaring the
operations as `Parameter`s with WP's axioms, so goals such as
`(hi << 4) | lo == hi * 16 + lo` (for `0 <= hi, lo < 16`) become
provable in Rocq (e.g., by computing all cases).

Caution: WP's batch mode currently counts a proof ending in
`Admitted.` as proved (we're reporting that separately), so check
goals with `Print Assumptions wp.` too (`wp` is the goal's name).

