<!-- DRAFT for David to review; not posted. See frama-c-upstream.md for where and how to submit. Attach frama-c-issue-1-recipe.md. Proposed title: -->
# WP: the Rocq realizations in `share/coqwp` are stale and don't build, so bit-operation goals can't be proved in Rocq

## The problem

Some WP goals need an interactive proof in Rocq (Coq). On Linux kernel
code, where bit operations are everywhere, I hit goals like
`(hi << 4) | lo == hi * 16 + lo` for `0 <= hi, lo < 16`, which
Alt-Ergo, Z3, CVC5, and `-wp-auto` don't prove (WP 33.0).

They can't be proved in Rocq either. In the Rocq goals WP generates,
`land`, `lor`, `lsl`, etc. are abstract `Parameter`s constrained by
`Cbits`' axioms, and those axioms don't determine the operations
(e.g., there's no bit extensionality). A realization would fix that:
it defines each operation and proves each axiom, so goals can use the
real definitions (and Rocq can compute with them).

`plugins/wp/share/coqwp/` has such realizations, but they're stale:

- They don't compile with current Coq (e.g., they use `omega`, and
  standard library names that have since been removed).
- Their statements don't match WP's current theories, which have
  gained, reworded, and moved statements since (e.g., the bit
  operations moved from `Cint` to `Cbits`, and `lnot x` is now
  `-x - 1`).
- 21 of the files are old copies of Why3's own Coq library, which
  shadow the versions Why3 installs and maintains.
- Nothing in the build refers to the directory, so as far as I can
  tell nothing uses it.

The directory is identical in 33.0, 34.0~beta, and `master`
(438c6df4c2).

## The fix

I've updated them for WP 33.0 (Why3 1.8.2, Coq 8.20.1). The result is
complete: nothing is `Admitted`, and `Print Assumptions` on every
lemma shows only Coq's functional extensionality, `sig_forall_dec`
(from Coq's reals), and `Parameter`s naming the unspecified results of
out-of-range shifts. That's also a machine check that WP's bit axioms
are consistent; I don't see anything checking them now (`master`'s
`cbits.mlw` has 119 axioms).

With them I've fully proved two Linux kernel functions with WP:
`hex2bin` (and `hex_to_bin`; 97 of 97 goals) and `int_sqrt` (50 of 50).
The SMT solvers and `-wp-auto` handle all but 5 goals; those 5 are
small bit facts, including the one above, that Rocq proves by
computing every case (e.g., all 256 values of a `u8`).

Most of the update is mechanical. The attached recipe
(`frama-c-issue-1-recipe.md`) describes every step in enough detail to
carry out without our files:

1. Delete the 21 copies of Why3's library (2,275 lines, all
   deletions).
2. Port the seven remaining integer and bit files to Coq 8.20: about
   310 lines, mostly renames (250 of them `omega` to `lia`).
3. Add a 3-line Why3 driver declaring the theories realized.
4. Merge WP's current statements in with `why3 realize`, restore the
   helper lemmas it sets aside, and mark what's left unproved (88
   statements at 33.0).
5. Prove those: 73 fall to a handful of standard proof patterns; the
   recipe gives the key step for each of the other 15.
6. Check with `Print Assumptions`.
7. Use them from WP with `-wp-why3-extra-config`.

`master`'s theories differ from 33.0's (`Qed` is gone, there's a new
`Cdiv`, and `Cbits` has 10 new mask axioms); the recipe ends with what
to expect there. I haven't carried it out on `master` yet.

Our complete 33.0 version is available under the LGPL-2.1, like the
original files, at
<https://github.com/david-a-wheeler/kernel-formal/tree/main/contrib/frama-c/plugins/wp/share/coqwp>
(its `README.md` explains how to build and use it).

## Questions

- Are you interested in this? Would you rather do the update yourselves
  from the recipe, or have me do it for `master` and send it?
- Would you rather WP enable the realizations itself when using Coq,
  instead of users passing `-wp-why3-extra-config`?
- Is removing the copies of Why3's library OK, or do you need them?

An AI system (Anthropic's Claude) did most of this work, including
writing the proofs and the recipe, under my direction and review.
