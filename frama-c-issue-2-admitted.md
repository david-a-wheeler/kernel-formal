<!-- DRAFT for David to review; not posted. See frama-c-upstream.md for where and how to submit. Proposed title: -->
# WP: `-wp-interactive=batch` reports a Coq proof ending in `Admitted.` as proved

With WP 33.0, Why3 1.8.2, and Coq 8.20.1, a Coq script that ends in
`Admitted.` is reported as a valid proof. Users who rely on WP's summary
can believe a goal is proved when it isn't.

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
the goal `Require`s, which is how I noticed (I'm using realizations of
WP's theories that still have unproved lemmas).

A possible fix: after checking the script, have Coq run `Print
Assumptions wp_goal.` and reject (or flag) any assumption other than the
`Parameter`s and `Axiom`s WP itself generated in the goal file. Rejecting
`Admitted`, `admit`, and new `Axiom`s in the user's proof section would
catch the common case but not the library case.

Workaround: append `Print Assumptions wp_goal.` to each goal file and
compile it with `coqc` using the same load paths.
