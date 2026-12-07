<!-- DRAFT for David to review; not posted. See frama-c-upstream.md for where and how to submit. Proposed title: -->
# WP: Rocq/Coq realizations of Qed/Cint/Cbits are stale; offer to update them

I'm working on using Frama-C/WP on Linux kernel code, where bit operations
are everywhere. Some goals need an interactive proof in Rocq (Coq), e.g.,
`(hi << 4) | lo == hi * 16 + lo` for `0 <= hi, lo < 16`, which Alt-Ergo,
Z3, CVC5, and WP's own tactics (`-wp-auto`) don't prove with WP 33.0.

In the Rocq goals WP generates, `land`, `lor`, `lsl`, etc. are abstract
`Parameter`s constrained by `Cbits`' axioms. Those axioms don't determine
the operations (e.g., there's no bit extensionality), so goals like the
one above aren't provable in Rocq either.

`plugins/wp/share/coqwp/` used to supply realizations (real definitions,
with WP's axioms proved), but as far as I can tell nothing uses them now,
and they no longer build: they predate current Coq (e.g., `omega`), and
WP's theories have changed since (statements added, reworded, or moved,
e.g., the bit operations moved from `Cint` to `Cbits`). The files are
identical in 33.0 and 34.0~beta.

I've updated them (realizing the `Qed`, `Cint`, and `Cbits` theories of
WP 33.0, with Why3 1.8.2 and Coq 8.20.1), plus a small Why3 driver and
`prover_modifiers` config so WP's Coq goals `Require` them. With that, a
small test goal (`(x ^ 255) == 255 - x` for `x <= 255`) proves through
`-wp-interactive=batch`, and `Print Assumptions` reports no axioms.

I've since used them to fully prove two Linux kernel functions with WP:
`hex2bin` (and `hex_to_bin`; 97 of 97 goals) and `int_sqrt` (50 of 50).
The SMT solvers and `-wp-auto` handle all but 5 goals; those 5 are small
bit facts, including the one above, that Rocq proves by computing every
case (e.g., all 256 values of a `u8`). That only works because the
realized `land`, `lor`, `lsl`, and `lsr` are real definitions that Rocq
can evaluate. `Print Assumptions` on each of the 5 shows only the
realization's base axioms listed below.

It's a patch series against `plugins/wp/share/coqwp/`:

1. remove the 21 stale copies of Why3's own Coq library (`BuiltIn.v`,
   `int/`, `real/`, ...), which shadow Why3's maintained versions;
2. port to Coq 8.20 (proof scripts and library names only);
3. re-sync with WP's current statements (`why3 realize`) and add the
   driver;
4. a README on building and using them;
5. proofs of the 88 statements that were new, reworded, or whose old
   proofs no longer worked.

Status: complete for WP 33.0: nothing is `Admitted`, and `Print
Assumptions` on every lemma shows only Coq's standard axioms (functional
extensionality, and `sig_forall_dec` from the reals) plus `Parameter`s
naming the unspecified results of out-of-range shifts. I'd also update
it for 34 (which drops `qed.mlw` and adds mask axioms to `cbits.mlw`)
before a merge request.

Questions:

- Are you interested in this? A side benefit: checked realizations are a
  machine check that WP's bit axioms are consistent (in 34.0~beta,
  `cbits.mlw` has 119 axioms; I don't see anything checking them now).
- Would you rather WP enable the realizations itself when using Coq,
  instead of users passing `-wp-why3-extra-config`?
- Is removing the copies of Why3's library OK, or do you need them?
- Provenance: an AI system (Anthropic's Claude) wrote most of the proofs,
  under my direction and review. Your CLA asks contributors to contact
  you first if they don't own the copyright in part of a contribution;
  since the copyright status of AI-generated material is unsettled, I'm
  raising it now. How would you like to handle that?
