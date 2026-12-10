<!-- DRAFT for David to review; not posted. See frama-c-upstream.md for where and how to submit. Proposed title: -->
# WP: `-wp-interactive=batch` reports a Coq proof ending in `Admitted.` as proved

With WP 34.0~beta, Why3 1.8.2, and Coq 8.20.1, a Coq script that ends
in `Admitted.` is reported as a valid proof. Users who rely on WP's
summary can believe a goal is proved when it isn't.

To reproduce, with `t.c`:

```c
/*@ requires x <= 255;
    ensures \result == 255 - x;
    assigns \nothing;
*/
unsigned flip(unsigned x) { return x ^ 255u; }
```

1. `frama-c t.c -wp -wp-prover coq -wp-interactive update -wp-session S`
2. In `S/interactive/flip_ensures.v`, replace the proof with
   `Proof. intros. Admitted.`
3. `frama-c t.c -wp -wp-prover coq -wp-interactive batch -wp-session S`

Expected: the goal is reported as unproved (or at least with a warning).
Actual: `Proved goals: 4 / 4`, with the goal counted under `Coq 8.20.1`.

The same holds if the script relies on an `Admitted` lemma in a library
the goal `Require`s, which is how I noticed (I was using realizations
of WP's theories that still had unproved lemmas).

The cause seems to be in Why3, which WP inherits: Why3's Coq driver
(`drivers/coq-common.gen`) says `valid 0`, i.e., any run where
`coqtop -batch` exits with status 0 is a valid proof, and Coq exits 0
after `Admitted.`. Running Why3's own Coq command on a false goal,
`forall x:int. x + 0 = x + 1`, with `Proof. intros. Admitted.` exits 0.
I'm reporting it here because WP is where users see the result, and WP
could check even if Why3 doesn't; you may want to pass it on to Why3.

A possible fix: after checking the script, have Coq run `Print
Assumptions wp.` (the goal's name) and reject (or flag) any assumption
other than the `Parameter`s and `Axiom`s WP itself generated in the
goal file. Rejecting `Admitted`, `admit`, and new `Axiom`s in the
user's proof section would catch the common case but not the library
case.

Workaround: append `Print Assumptions wp.` to each goal file and
compile it with `coqc` using the same load paths.
