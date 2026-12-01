# hex2bin: lemma shl4 (not used)

On 2026-12-01, `make fresh-check` showed Alt-Ergo proving hex2bin's
`shifted` assertion (`hi << 4 == 16*hi`) in 28.4 s, against a 30 s
timeout. To give the solvers margin, the AI added an ACSL lemma,
`shl4: \forall integer x; (x << 4) == 16*x;` (`hex2bin.c.diff`), and
proved it in Rocq (`lemma_shl4.v`, 2 attempts, a few minutes).

It wasn't needed, so we didn't keep it. WP's report showed that when the
solvers don't prove `shifted` in time, WP's tactics (`-wp-auto`) prove it
in 0.06 s, so the goal is proved either way; the risk was only some
wasted time. David pointed out that raising a timeout is far cheaper
than writing a Rocq proof, which led to this order of preference:
check for an existing automatic fallback, then raise the timeout, then
add an assertion or lemma the solvers can use, and only then use Rocq.

The Rocq proof was checked against the realization (it compiles) but
never run through WP's full proof script.
