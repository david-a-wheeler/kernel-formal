<!-- DRAFT for David to review; not posted. A text recipe for issue 1 (frama-c-issue-1-coqwp-realizations.md), meant to be attached to it. It describes the changes instead of supplying code; see frama-c-upstream.md, "Avoiding a CLA". -->
# Recipe: updating WP's Rocq realizations of its integer and bit theories

This explains, step by step, how to make the Rocq (Coq) realizations
in `plugins/wp/share/coqwp/` build again and realize WP's current
`Cint` and `Cbits` theories with nothing `Admitted`. It's written so a
developer (or an AI system) can carry it out without our code.

**Status.** We carried this out for Frama-C 33.0 with Why3 1.8.2 and
Coq 8.20.1, and the result is complete: no `Admitted`, and `Print
Assumptions` on every realized lemma shows only the base assumptions
listed in step 6. `master` changed WP's theories since then (see "What
differs on `master`"); we haven't carried the recipe out there yet.

**Starting point.** `plugins/wp/share/coqwp/` is identical in 33.0,
34.0~beta, and `master` (438c6df4c2), and nothing in the build refers
to it. It's from an older Coq and older WP theories: it doesn't compile
with Coq 8.20, and its statements no longer match WP's.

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

Keep `int/ComputerOfEuclideanDivision.v`: it isn't one of Why3's, and
the realizations need it. Then compile against Why3's library, mapping
it to the `Why3` prefix and this directory to the empty prefix:

```sh
coq_makefile -R "$(why3 --print-libdir)/coq" Why3 -R . "" \
  int/ComputerOfEuclideanDivision.v Qed.v Qedlib.v Bits.v Zbits.v \
  Cint.v Cbits.v -o Makefile.coq
make -f Makefile.coq
```

The other `.v` files (`Memory.v`, `Cfloat.v`, `Cmath.v`, `Vlist.v`,
`Vset.v`, `ArcTrigo.v`, `ExpLog.v`, `Square.v`) realize other theories
and aren't covered here.

## Step 2: port the seven files above to Coq 8.20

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

All seven files should now compile, still with the old statements.

## Step 3: add a Why3 driver that declares the theories realized

Create `wp-realized.drv` in the same directory, with one line per
realized theory, each of this form:

```
theory frama_c_wp.cint.Cint meta "realized_theory" "frama_c_wp.cint.Cint", "Cint" end
```

For 33.0 the theories are `frama_c_wp.qed.Qed`, `frama_c_wp.cint.Cint`,
and `frama_c_wp.cbits.Cbits` (modules `Qed`, `Cint`, `Cbits`). For
`master`, see below. The driver serves both step 4 and step 7.

## Step 4: merge WP's current statements into the files

For each theory, run Why3's realization generator; it rewrites the
file with WP's current statements, keeping each existing proof whose
statement is unchanged:

```sh
why3 realize -L "$(frama-c -print-share-path)/wp/why3" \
  -D coq-realize -D wp-realized.drv -T frama_c_wp.cbits.Cbits -o .
```

(likewise `-T frama_c_wp.cint.Cint`, and the others for your
version). Then fix up the output:

1. **Restore helper lemmas.** Why3 turns lemmas that are no longer WP
   statements into "Unused content" comments, keeping only their
   proofs, but other proofs still use them. Copy each one (statement
   and proof) from the step 2 version and put it before its first use,
   with a comment that it's a helper, not one of WP's statements. For
   33.0, that's 3 in `Cint.v` (`two_power_abs_is_positive`,
   `two_power_abs_plus_pos`, `two_power_abs_plus_one`) and 23 in
   `Cbits.v` (the `*_extraction*` lemmas, e.g.,
   `lnot_extraction_bool`, and `is_uint_*` and `is_sint_*`, e.g.,
   `is_uint_lor`). They're ordinary proved lemmas, so they add no
   assumptions.
2. **Follow moved operations.** WP 33.0 moved the bit operations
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

For 33.0 this left 88 stubs: 73 new or reworded statements and 15
whose old proofs broke, mostly because WP now defines `lnot x` as
`-x - 1`.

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

At 33.0 these patterns proved 73 of the 88 stubs. The other 15, with
the key step for each:

- `zlt'def`, `zleq'def`, `to_bool'def` (`Qed.v`, `Cint.v`): `split`,
  then the `Z.ltb`/`Z.leb`/`Z.eqb` reflection lemmas.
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
- `lsl1_extraction_bool`, `lsl1_extraction`: the old scripts work
  after renaming: `Qed.eqb1` and `Qed.eqb_false` are now the two
  halves of `Qed.eqb'def`.
- `is_sint_lnot`, `is_sint_lsl1_inf`: unfold `Cint.to_sint` and use
  `Cint.id_to_range` (formerly `Cint.id_sint`), then `lia` with
  `lnot x = -x - 1`.

## Step 6: check that it's complete

- No `Admitted` and no `STUB` left in the realized files.
- Run `Print Assumptions` on every realized lemma. At 33.0 the only
  assumptions are `functional_extensionality_dep`, `sig_forall_dec`
  (from Coq's real numbers), and the `Zbits`
  `Parameter`s `lsl_undef`, `lsr_undef`, and `zbit_test_undef`, which
  name the unspecified results of out-of-range operations and claim
  nothing. In particular, none of `Qedlib.v`'s own `Axiom`s is used.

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
goals with `Print Assumptions wp_goal.` too.

## What differs on `master`

We compared `master`'s theories (`plugins/wp/share/why3/frama_c_wp/`)
with 33.0's. Expect these changes when you carry out the recipe there:

- `qed.mlw` is gone, so drop `Qed` from the driver; its division
  lemmas moved to a new `Cdiv` theory (`cdiv.mlw`: 5 lemmas, no
  axioms). Check which of `Qed.v`'s helpers the other files still
  need.
- `Cint` now has 22 lemmas and no axioms, and `cint/`, `cdiv/`, and
  `cbits/` come with Why3 proof sessions (`proof.json`). Realizing
  `Cint` and `Cdiv` is still worthwhile: otherwise their lemmas appear
  as `Axiom`s in Rocq goal files.
- `Cbits` (119 axioms, 36 lemmas) dropped `bit_test_def` and added 10
  mask axioms: `land_mask`, `land_maskbis`, and the `uint8`, `uint16`,
  `uint32`, and `uint64` versions of each, e.g., `0 <= n -> is_uint n
  x -> land ((lsl 1 n) - 1) x = x`. These are new stubs. We haven't
  proved them; I expect them to follow from `Zbits`' lemmas about
  `land` with a mask of low ones bits, i.e., `x mod 2^n`.
