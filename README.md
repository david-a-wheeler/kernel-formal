# kernel-formal: can AI make formal proofs of Linux kernel code practical?

This is a small experiment, not a product. I wanted to see whether an AI
system (Claude Code Opus 5.5) 
could take small, unmodified Linux kernel functions
and *completely* prove them correct against a human-reviewed
specification, using only open source software tools and no human proof
effort.

For two functions, it did:

| Function | Kernel source | Goals proved | Needed Rocq |
|----------|---------------|--------------|-------------|
| `hex_to_bin`, `hex2bin` | `lib/hexdump.c` | 97 of 97 | 2 small goals |
| `int_sqrt` | `lib/math/int_sqrt.c` | 50 of 50 | 3 small goals |

These results are from Frama-C 33.0. We've since moved to Frama-C
34.0~beta (with [our fix](bytes-model/void-arith/README.md) for a WP
bug), where the same proofs pass; WP 34 makes more goals (e.g., 145 for
`hex2bin`), but the extras are duplicates its simplifier proves. See the
notebook's 2026-12-09 entries.

The human (me) reviewed and froze the specifications and gave process
direction; the AI wrote the loop invariants, assertions, helper lemmas,
and the few Rocq proofs. It took about 2.5 hours. Two functions are a tiny
sample, and these tools handle sequential code only; see the notebook for
the caveats.

To see the specifications and code:

- `hex2bin`:
  - [`hex2bin.h`](proofs/hex2bin/hex2bin.h): header and specification
  - [`hex2bin.c`](proofs/hex2bin/hex2bin.c): corresponding proof
- `int_sqrt`:
  - [`int_sqrt.h`](proofs/int_sqrt/int_sqrt.h): header and specification
  - [`int_sqrt.c`](proofs/int_sqrt/int_sqrt.c): corresponding proof

## Survey of formal methods tools

[**Formal methods tools for existing large C and Rust open source
software**](formal-methods-tools.md) is a large survey of the formal
methods tools you could use to prove properties of existing code bases
such as the Linux kernel and curl. It covers each tool's maturity,
licensing, strengths, and weaknesses; which candidates fit which kinds
of code; and practical issues such as tool bugs, proof certificates,
and where proof material should live. Start with its Summary and "Top
candidates" sections. To build an HTML version, run `make survey`.

## Documents

- [Lab notebook](lab-notebook.md): the full record (setup, plan,
  protocol, every attempt with times, results, conclusions, caveats, and
  open items). Start with "Conclusions from experiments A and B".
- [Draft article](linkedin-article.md): a summary for people who aren't
  familiar with formal methods.
- Draft Frama-C issues (not yet filed; see
  [how and where to submit them](frama-c-upstream.md)):
  [updated Rocq realizations of WP's theories](frama-c-issue-1-coqwp-realizations.md),
  [WP counts `Admitted` proofs as proved](frama-c-issue-2-admitted.md),
  and [WP's Bytes model steps `void *` arithmetic by 4 bytes](frama-c-issue-3-bytes-void-arith.md)
  (with a tested fix in [`bytes-model/void-arith/`](bytes-model/void-arith/README.md)).
- [More problems in WP's Bytes model](bytes-model/hunt/README.md):
  six more ways it can prove false goals, not yet reported.
- [Other potential problems](other-potential-problems.md): everything
  we've found in Frama-C/WP and the tools around it, with status, what
  we do about each, and what to report upstream.
- [Archive](archive/README.md): work we did but didn't use, and why.
- [Realization README](contrib/frama-c/plugins/wp/share/coqwp/README.md):
  building and using our Rocq realization of WP's `Qed`, `Cint`, and
  `Cbits` theories.

## Tools

Frama-C 34.0~beta with WP (plus our fix for `void *` arithmetic in
WP's Bytes model, which `install.sh` applies; experiments A to C used
33.0), Why3 1.8.2, Alt-Ergo (free version) 2.4.3, Z3,
CVC5, and Rocq (Coq) 8.20.1. Why3 is the core; Frama-C/WP is its C front
end (Creusot is the Rust one). All are OSS. For other options, see
[formal-methods-tools.md](formal-methods-tools.md).

## Layout

- `proofs/NAME/`: each verified function. `NAME.c` is the kernel code
  plus ACSL annotations (`check-unmodified.sh` checks that the C code is
  identical to the kernel's), `NAME.h` is the specification, and
  `prove.sh` runs the proof. `wp-session/` holds the Rocq proofs, and
  `baseline/` what the automated tools prove alone, with and without
  the AI's annotations.
- `contrib/frama-c/`: our update of WP's Rocq realizations, laid out as
  a patch to Frama-C's source tree.
- `rocq/`: scripts used to build and check the realization, including
  `check-assumptions.sh`, which confirms no proof relies on an
  unexpected axiom.
- `tools/`: setup, tool and trust checks, timing, and a memory watchdog.

## Reproducing

On Ubuntu (I used 26.04), run `./install.sh` to fetch the kernel source
(v7.3.7) and install the tools into this directory, then `make all`.
`make help` lists the targets; `make fresh-check` reruns everything from
a clean clone of the last commit. A full run takes about 35 minutes on 2
vCPUs.

There's more that could be done to improve reproducibility.
In particular, when doing this "for real" I would want to record
a proof replay artifact / proof certificate,
which caches of reasoning steps.

At the *least* I would want a fine-grained proof certificate
like Alethe, LFSC, or DRAT/LRAT.
These provide step-by-step logical derivations an indepenent proof
checker can replay deterministically and quickly.
This counters bugs in the automated prover, since the independent proof
checker checks it.
It also eliminates the worry that a later change in the automated prover's
heuristic might suddenly make the proof unfindable, because the
fine-grained proof certificate records the real proof.

I'd also like other artifacts that can help the prover re-derive it,
especially if that artifact can help the prover prove a "slightly changed"
proof. That makes it easier to handle code changes.
Examples include solver-specific proof logs/hints, unsat cores, and
lists of used axioms.

At this time, CVC5 and Z3 can generate detailed proof certificates:

* CVC5: Its `--produce-proofs` and `--proof-format-mode=alethe` or `lfsc` to export a step-by-step derivation of an unsat result. You can feed Alethe certificates into Carcara, a fast, standalone Rust checker, to quickly verify the proof.
* Z3. Its `(set-option :produce-proofs true)` generates an S-expression proof tree detailing every rewrite and deduction step. There's no *trivial* checker for this that I know of, but proof assistants like Isabelle/HOL (via Sledgehammer) can replay and verify the steps inside the assistant's trusted kernel without invoking Z3 again. Z3 can output DRAT for pure Boolean SAT queries but that's a special case.

Unfortunately, alt-ergo can't generate detailed proof certificates at this time. However, it can generate some cached information that simplifies re-generation.

## Other work

* [Proving the Correctness of GNAT Light Runtime Library](https://www.adacore.com/blog/proving-the-correctness-of-gnat-light-runtime-library)
* [&amp;Atlas](https://atlas.andtruth.com/)

## License

Files derived from other projects keep those projects' licenses; the
license texts are in [`LICENSES/`](LICENSES/).

- [GPL-2.0](LICENSES/GPL-2.0) (derived from Linux kernel code):
  - `proofs/hex2bin/hex2bin.c`, `proofs/int_sqrt/int_sqrt.c`, and
    `proofs/memchr/memchr.c` (kernel code plus our annotations);
  - `proofs/int_sqrt/spec-test.c` (includes the kernel's generic
    `__fls`);
  - `proofs/hex2bin/wp-session/` and `proofs/int_sqrt/wp-session/`
    (Rocq goals generated from that code, plus our proofs);
  - `archive/2026-12-01-hex2bin-shl4/` (a diff of `hex2bin.c` and a
    proof of one of its goals).
- [LGPL-2.1](LICENSES/LGPL-2.1) (derived from Frama-C): everything in
  `contrib/frama-c/`.
- [MIT](LICENSES/MIT): everything else, i.e., my own material (the
  specifications, other tests, scripts, notebook, and drafts).
