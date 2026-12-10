# Lab notebook: formally verifying small Linux kernel functions

## Purpose

This is a small experiment. We hope it'll provide a small piece of evidence
that AI systems make formal methods much more economical, and thus that it's
worth trying further. The long-term goal (with many others) is to formally
prove large parts of the Linux kernel; the goal here is just a tiny working
example.

## Prior work: VerKer

The closest prior work is **VerKer** from ISP RAS, which wrote ACSL
specifications for Linux kernel library functions (mostly `lib/string.c`) and
proved them with Frama-C:

- D. Efremov, M. Mandrykin, and A. Khoroshilov, "Deductive Verification of
  Unmodified Linux Kernel Library Functions", in *Proc. ISoLA 2018*, LNCS
  11245, Springer, 2018. <https://doi.org/10.1007/978-3-030-03421-4_15>,
  preprint <https://arxiv.org/abs/1809.00626>.
- Repository: <https://github.com/evdenis/verker> (we use commit
  `8d2757738390fd5ab66b6d39335cc71466bb9d16`, committed 2026-09-21).

VerKer originally used the AstraVer (Jessie) plugin. It's since moved to stock
Frama-C/WP, and its README reports 36 of 40 functions proved with WP. Its
sources are copies of kernel functions with small edits marked
`/*CODE_CHANGE:*/` (e.g., its `memchr` uses `char` where the kernel uses
`unsigned char`). VerKer's papers and README list other related work.

## Setup

Installation is fully scripted in [`install.sh`](install.sh); see it for
the exact steps so the setup can be reproduced. It's safe to rerun: steps
that are already done are skipped.

### Machine

- Ubuntu 26.04.1 LTS VM (kernel 7.0.0-44-generic) under UTM on a macOS host,
  2 vCPUs, 5 GiB RAM, running inside a constrained compartment.

### AI

- Claude Code with Claude Opus 5.5 (model `claude-opus-5-5`), as recorded
  2026-12-05. Its training data ends around **June 2026**. That matters
  when judging what the AI found versus remembered: anything published
  after that (e.g., the September 2026 ihex truncation fix in experiment
  C) can't have come from training, only from a search, and we log
  searches. It also explains gaps: the AI doesn't know about later tool
  releases, patches, or papers unless it looks them up.

### Linux kernel source

- Linux **7.3.7** (the latest stable release on 2026-11-30; mainline was
  7.4-rc5), commit `c75c928bb4af01748aa107d9fb254e7ac79c49a9`.
- Shallow clone (depth 1, no history) of tag `v7.3.7` from the stable mirror
  <https://github.com/gregkh/linux.git>. git.kernel.org refused our clone
  (HTTP 403) from this environment.

### Why Why3 (and Frama-C/WP)

(Recorded 2026-12-01 to state the original rationale explicitly.) David
chose **Why3** as the core of the toolchain. Why3 is a platform that sends
proof goals to many automated provers (here Alt-Ergo, Z3, and CVC5) and to
interactive provers such as Rocq, and it has front ends for both of the
kernel's languages: Frama-C's WP plugin for C (with ACSL specifications),
and Creusot for Rust (with Pearlite specifications). So the back end we set
up and learn (Why3, the solvers, Rocq, and techniques such as breaking goals
into pieces the solvers can prove) should carry over to kernel Rust. We
then added **Frama-C/WP** as the way to handle C so that it can use Why3;
it's the established deductive verifier for C, and VerKer used it.

Limits: Frama-C/WP proves sequential C. (Conc2Seq, an experimental Frama-C
plugin for concurrent code, isn't actively developed and assumes a
sequentially consistent memory model, which the kernel doesn't have.)
Creusot is also aimed at sequential code. Specs, proofs, and WP-specific
work (e.g., our realization of WP's bit theories) wouldn't carry over to
Rust; the back end and the experience would.

### Limits: concurrent code

(Added 2026-12-01; sources checked on the web that day.) Proving
concurrent code is much harder than proving sequential code, and that
matters for the kernel:

- *Interleavings.* Every interleaving of threads' steps is a possible
  execution, so proofs must account for what other threads may change
  between any two steps. That takes heavier techniques (e.g.,
  rely-guarantee reasoning or concurrent separation logic) that are
  harder to automate than WP's sequential reasoning.
- *Weak memory.* CPUs and compilers reorder memory accesses, so threads
  can see each other's writes out of order. The kernel has its own formal
  model of what's allowed, the Linux Kernel Memory Model (LKMM, in
  `tools/memory-model/`), which the `herd7` tool uses to exhaustively
  check small "litmus tests" (our tree has 36). That checks small
  patterns, not whole programs; proving whole programs under weak memory
  is still largely research.
- *Kernel specifics:* interrupts, preemption, RCU, per-CPU data, and
  lock-free code.

Tools exist, mostly needing more expertise than WP:
[VerCors](https://vercors.ewi.utwente.nl/) (Java, C, OpenCL, and
OpenMP, using permission-based separation logic, built on Viper and Z3);
[VeriFast](https://arxiv.org/abs/2505.04500) (single- and multithreaded
C, Java, and Rust, including fine-grained concurrency, but it needs an
experienced user); and [Iris](https://iris-project.org/) (a higher-order
concurrent separation logic framework in Rocq, powerful but demanding).
Model checkers can find concurrency bugs within bounds, but don't prove
their absence.

seL4 shows the difficulty: its verification is limited to single-core
configurations, with the kernel running with interrupts mostly disabled
([Klein et al.](https://read.seas.harvard.edu/~kohler/class/cs260r-17/klein10sel4.pdf)).
As of the most recent sources found (2022 to 2024), only single-core
configurations are verified, and the multicore verification project is
[on hold](https://trustworthy.systems/projects/OLD/multicore-sel4) for
lack of funding; a 2024 paper verifies the
[lock used on multicore](https://arxiv.org/abs/2407.20559), not the
whole multicore kernel. I couldn't confirm its status in late 2026.

So I think the practical path for the kernel is to prove the large
sequential parts with tools like WP, and isolate concurrency behind a
small number of primitives (locks, atomics, RCU) with trusted contracts,
verifying those primitives separately (e.g., with LKMM litmus tests).
Whether AI helps with concurrent proofs themselves is untested here.

### Tools

| Tool | Version | Source | License |
|------|---------|--------|---------|
| Frama-C (with WP plugin) | 34.0~beta (Selenium) plus our `void *` patch, pinned; 33.0 (Arsenic) until 2026-12-09 | opam (34.0~beta: release tarball, patched) | LGPL-2.1 |
| Why3 | 1.8.2 (Frama-C 33 and 34 need ≥1.8.2, <1.9) | opam | LGPL-2.1 |
| Alt-Ergo (free version) | 2.4.3 (opam `alt-ergo-free`) | opam | CeCILL-C |
| Z3 | 4.13.3 | Ubuntu apt | MIT |
| CVC5 | 1.3.2 | Ubuntu apt | BSD-3-Clause |
| Coq (via `why3-coq` 1.8.2) | 8.20.1 (`coq-core`, `coq-stdlib`; Why3 1.8.2 needs Coq < 9.1) | opam | LGPL-2.1 |
| OCaml compiler | 5.4.1 (chosen by opam's solver) | opam | LGPL-2.1 |
| opam | 2.5.0 | Ubuntu apt | LGPL-2.1 |

**Frama-C version.** Experiments A, B, and C (2026-12-01 to 12-05) and
everything logged through 2026-12-09 used Frama-C 33.0. On 2026-12-09
we moved to 34.0~beta with our fix for WP's `void *` arithmetic
(`bytes-model/void-arith/`), because 34.0 fixes two Bytes-model
problems 33.0 has (`bytes-model/hunt/`). All our proofs pass on it, with
small changes to our Rocq files; see the 2026-12-09 entries. Goal
counts differ (e.g., `hex2bin` 97 on 33.0, 145 on 34.0~beta) because
34.0 copies `assigns` into each behavior, giving extra goals that WP's
simplifier proves. Results in the log are for the version in use when
they were logged.

Frama-C isn't packaged in Ubuntu 26.04, so it and its OCaml dependencies come
from opam, in a private opam root (`.opam/`) inside this directory. The SMT
solvers come from apt. Why3's prover configuration is kept in the project
(`.why3.conf`, via `WHY3CONFIG`) rather than in `~/.why3.conf`.

Why3 1.8.2 doesn't recognize two of our prover versions:

- `alt-ergo-free` reports its version as `2.4.3-free`, which Why3's version
  pattern doesn't match. Why3 then recorded an empty version and fell back to
  its Alt-Ergo 2.6 driver, which is wrong. Why3 does support Alt-Ergo 2.4.x
  and has a driver for it; it picks the driver from the version string
  recorded in its config, so `install.sh` records `2.4.3` there and Why3
  then uses its 2.4 driver.
- CVC5 1.3.2 is newer than the versions Why3 1.8.2 knows (1.0 to 1.2). Why3
  uses its generic `cvc5` driver for it, which seems to work.

`install.sh` checks that each prover proves a trivial goal through Why3.

### Why only OSS

We use only open source software. Many OSS projects, including the Linux
kernel, would reject a mandatory dependency on closed source software, so a
proof approach that needs it wouldn't be adopted. The kernel learned this the
hard way: it used the proprietary BitKeeper for version control until 2005,
when BitMover withdrew the free license and kernel developers lost access;
that's why Git was created.

This affects one tool. Alt-Ergo, WP's traditional default prover, switched to
the OCamlPro Non-Commercial License as of version 2.5 (opam package
`alt-ergo`), which isn't OSS. We use the older `alt-ergo-free` package
(CeCILL-C) instead; `install.sh` fails if the non-OSS package gets installed.
We rely mostly on Z3 and CVC5.

### Why not CBMC (for now)

CBMC is easy to install (it's in apt) and works on unmodified C, but by
default it's a *bounded* model checker: it unrolls loops a fixed number of
times. That shows absence of errors up to a bound, not for all inputs, which
isn't practical for many real-world loops. (CBMC has added loop and function
contracts, but deductive verification with ACSL is the more established way
to get full functional correctness of C code.) So we're using deductive
verification through Why3, with Frama-C/WP as its C front end (see "Why
Why3 (and Frama-C/WP)" above).

## Plan

1. **Redo a VerKer proof to check the tooling.** We'll prove `memchr` from
   Linux 7.3.7 against an ACSL contract adapted from VerKer's. Unlike VerKer,
   we prove the kernel's code exactly as it is (it uses `unsigned char`);
   the only additions are ACSL comments. The files are in `proofs/memchr/`;
   `check-unmodified.sh` confirms that stripping the annotations gives back
   the kernel's text byte-for-byte, and `prove.sh` runs Frama-C/WP.
2. **Use an AI to create an interactive proof.** We'll pick a simple leaf
   function that has at least one verification condition SMT solvers can't
   discharge, and have an AI write the interactive proof (e.g., in Rocq via
   Why3). Candidates: functional correctness of `int_sqrt` (VerKer has
   only memory safety and termination for it), or the inductive lemmas behind
   `strlen`/`strnlen`. If this works, it's evidence that AI systems can
   create interactive proofs for programs, which should make it much easier to
   handle "real" programs where SMT solvers can't resolve some verification
   conditions.

   Chosen targets (both in current Linux 7.3.7, both unmodified):

   - **Experiment A: `hex_to_bin` + `hex2bin`** (`lib/hexdump.c:47-80`).
     `hex_to_bin` is now branch-free bit arithmetic, and `hex2bin` packs
     with `(hi << 4) | lo`, which we've already shown the SMT solvers and
     WP's automatic strategies can't prove (see the log).
   - **Experiment B: `int_sqrt`** (`lib/math/int_sqrt.c`), with the full
     functional spec `y*y <= x < (y+1)*(y+1)`. It needs a contract for the
     architecture-specific `__fls`, which becomes a trusted assumption.

   **Fairness caveat for experiment A:** the SMT solvers fail on its bit
   operations because of how WP encodes them (uninterpreted functions on
   unbounded integers), not because the facts are hard. With a bit-vector
   encoding, Z3 and CVC5 prove the packing step in about 0.01 s (see the
   log). So the honest claim for A is "the automatic tools *as shipped*
   can't prove it; an AI with Rocq can". A critic could fairly say a better
   encoding would let SMT do A. I believe experiment B is the stronger
   demonstration: 64-bit multiplication (`y*y <= x`) is notoriously hard
   for bit-vector solvers, and the loop invariant still has to come from
   somewhere.

   So the two experiments show different things. A shows that an
   interactive prover lets you **work around a limitation of the toolchain**
   (here, WP's encoding of bit operations) without waiting for the tool to
   be fixed; that matters in practice, because real verification efforts
   hit tool limitations all the time. B is closer to showing that it
   handles facts that are **hard for automation itself**. Caveat for A: the
   Rocq proof still depends on WP's bit-operation axioms (see the log), so
   the workaround inherits whatever trust those axioms deserve.

### Protocol for a fair demonstration

We're arguing economics. The claim isn't that the AI is faster than a human
expert; it's that if an AI can produce the proof, a human doesn't have to,
so humans can do something else. To support that, each experiment must show
both that the automatic tools can't do it alone and what it cost the AI.

**Before starting an experiment** (all of this is preparation and may be
done in advance):

- The toolchain, including the Rocq path, has passed the tool checks below,
  on goals unrelated to the experiments.
- The code is current, unmodified kernel code; `check-unmodified.sh` passes.
- The spec (ACSL contract) is written and reviewed by a human *before* the
  proof attempt, and frozen. The spec is the trusted part: a proof of the
  wrong spec proves nothing useful. Any later spec change is logged with its
  reason, and the clock keeps running.
- Record versions: tools, kernel commit, AI model and version.

**Baseline (automatic tools alone):** run WP with every OSS prover (Alt-Ergo,
Z3, CVC5) and WP's automatic strategies (`-wp-auto`), with stated timeouts
(10 s; and once with a longer timeout that fits in memory, see the Z3
out-of-memory note), with the cache off. Record every goal's status. The
goals the AI must prove interactively are exactly those left unproved here.
Don't state facts as ACSL `lemma`s for this baseline: WP lets other goals
assume them, which can make goals look proved when they aren't.

**AI attempt:** for each experiment, log:

- Start and end wall-clock time, and the AI's active time if different
  (e.g., excluding waits for the human).
- Every attempt: what the AI tried (loop invariants, intermediate
  assertions, Rocq tactics, helper lemmas), the tool's response, and what
  the AI changed next. A numbered list is fine. Count attempts.
- Every human intervention, however small (hints, corrections, restarts,
  permission prompts), with what was said. Ideally there are none beyond
  "go" and the spec review. Interventions don't invalidate the result, but
  they must be visible.
- Dead ends and abandoned approaches, not just the final successful path.
- Machine cost where measurable: prover CPU time and peak memory.

**What counts as success:**

- Every goal is proved: by Qed, an SMT solver, or a Rocq proof checked by
  `coqc` (via WP's `-wp-interactive=batch`).
- No `Admitted`, `admit`, or new `Axiom` in the AI's proofs; `Print
  Assumptions` on each Rocq proof shows only the expected base axioms
  (e.g., functional extensionality, and WP's own library axioms). Check
  this with `rocq/tools/check-assumptions.sh SESSION`, not just WP's
  report: **WP's batch mode counts a proof ending in `Admitted.` as
  proved** (tested), and it can't see unproved lemmas in our realization.
- The code still passes `check-unmodified.sh`.
- A negative test: plant a bug in a copy and confirm the proof fails, as we
  did for `memchr`.

**Contamination notes:** the AI already knows a lot (it was trained on public
proofs, possibly including VerKer's and WP's libraries); that's fine, since
reuse is part of the economic argument, but note it. During tool checks the
AI has seen the toy goals in `proofs/toolcheck/` and the structure of WP's
Rocq files; we keep tool-check goals unrelated to the experiments' functions.

### Possible later steps

- **Check whether VerKer's workarounds are still needed.** 9 of VerKer's 44
  source files have `CODE_CHANGE` edits. Most switch between `char` and
  `unsigned char`, which I believe is due to WP's Typed memory model and
  VerKer's `char`-based string predicates rather than to ACSL itself. One,
  in `hex2bin`, rewrites `(hi << 4) | lo` as `hi * 16 + lo` because (per
  VerKer's README) the provers stalled on the bitwise form. Solvers and WP
  have improved since then, so first we should see whether current SMT
  solvers (any of Alt-Ergo, Z3, or CVC5) can prove the original bitwise code.
  If they can, the workaround is no longer needed. If they can't, `hex2bin`
  is a good candidate for an AI-written interactive proof that removes a
  code change.
- **Use the kernel's real build.** We currently extract functions into
  separate files (fine for an experiment, and `check-unmodified.sh` confirms
  the code is unchanged). A stronger test is to run Frama-C on the kernel's
  own preprocessed output (e.g., `make lib/string.i` with a real config), so
  the headers, config, and compiler flags are exactly what the kernel uses.
  Expected obstacles: inline assembly, GCC builtins, and type punning (e.g.,
  word-at-a-time string code), which may need stub specs or a different WP
  memory model. Untested.

## Log

### 2026-11-30

- Cloned Linux 7.3.7 and VerKer as described above.
- Wrote `install.sh`; switched it to `alt-ergo-free` after confirming the
  current Alt-Ergo license isn't OSS.
- Wrote `proofs/memchr/` (contract, annotated kernel copy, and scripts).
  Checks so far: `check-unmodified.sh` passes against v7.3.7 and detects a
  one-cast change (negative test); a gcc test of the code on concrete inputs
  passes; shellcheck is clean on all scripts. The proof itself hasn't been
  run yet.
- Ran `install.sh` (it took a while; the opam build dominates). It worked,
  but its Why3 config went to `~/.why3.conf` (not visible inside our
  compartment) and Alt-Ergo got the wrong driver (see Tools above). Fixed
  both in `install.sh`.

**First `memchr` proof attempt** (default Typed memory model, provers
Alt-Ergo, Z3, and CVC5, 10 s timeout): 17 of 27 goals proved, 10 timeouts,
2.5 minutes. WP warned `Cast with incompatible pointers types (source:
sint8*) (target: uint8*)`. Frama-C treats `void *` as `char *` (signed), and
the Typed model treats memory read through `char *` and through `unsigned
char *` as different, so the kernel's `const unsigned char *p = s;` breaks
it. I believe this is why most of VerKer's `CODE_CHANGE` edits switch
between `char` and `unsigned char`. WP's `+cast` model option would accept
the cast, but WP documents it as unsafe, so we didn't use it.

**Second attempt, Bytes memory model** (`-wp-model Bytes`, which WP marks
experimental; it's a low-level byte-addressed model meant for code like
this): **27 of 27 goals proved, in about 14 s, on the kernel's code exactly
as it is** (`check-unmodified.sh` passes). That includes `-wp-rte`
absence-of-runtime-error goals. WP's simplifier (Qed) proved 16 goals and
Alt-Ergo proved the other 9. So we didn't need any of VerKer's code changes
for `memchr`.

Each prover alone (Bytes model, 10 s timeout, cache off):

| Prover | Goals proved | Notes |
|--------|--------------|-------|
| Alt-Ergo 2.4.3 (free) | 27 / 27 | 21 to 28 ms per goal |
| CVC5 1.3.2 | 26 / 27 | ~0.5 to 0.8 s per goal; `found_ensures_first` timed out even at 30 s |
| Z3 4.13.3 | 25 / 27 | `nomatch_preserved` and `rte_mem_access` timed out (Why3 reports them as "Failed"), using ~1.4 GB of memory in 10 s |

A follow-up run giving Z3 120 s on one goal used up memory: the kernel's
out-of-memory killer killed Z3 and the AI agent's session (the VM has 5 GiB).
We won't give Z3 longer timeouts on this machine. I think Alt-Ergo does well
because it's designed for the kind of goals Why3 and WP generate (e.g., lots
of quantifiers), while the Bytes model's goal files are large (about 400 KB
of SMT-LIB each), which may be hard for Z3.

We only need each verification condition proved by at least one prover, so
Z3 missing 2 goals is fine.

WP also warned that there was no `assigns \result \from ...` clause, so
callers' assumptions about the returned pointer might be imprecise. We added
one (with a comment explaining it) and the warning went away; still 27 of
27. WP doesn't check `\from` dependencies, though: a deliberately wrong
`\from c` also "proved" 27 of 27. So `\from` clauses are trusted
documentation, not verified claims.

**Negative test:** we planted a bug in a copy of the code (`return (void
*)p;` instead of `return (void *)(p - 1);`). WP failed to prove the 3
postconditions of the `found` behavior (reported as timeouts, as usual for
SMT solvers; they don't report "false"), and proved the other 24. So the
toolchain rejects at least this wrong code; it doesn't just accept
everything.

**Conclusion of step 1:** the toolchain (Frama-C/WP with Alt-Ergo, CVC5, and
Z3, all OSS) basically works on a known-valid input: VerKer's `memchr`
contract, updated to `unsigned char` and to state "first occurrence"
explicitly, proved against Linux 7.3.7's unmodified `memchr`. Caveats: we
depend on WP's experimental Bytes model, we used an extracted copy of the
function rather than the kernel's real build, and Why3 doesn't officially
recognize our Alt-Ergo and CVC5 versions.

Renamed `,install.sh` to `install.sh`, since it's no longer temporary.

**Can current SMT solvers prove `hex2bin`'s bitwise packing?** VerKer
rewrote `(hi << 4) | lo` as `hi * 16 + lo` because provers stalled. That
expression is still in Linux 7.3.7 (`lib/hexdump.c:76`). We tested the core
fact in isolation (`proofs/hex2bin/bitor-test.c`: `int pack(int hi, int lo)
{ return (hi << 4) | lo; }` with `0 <= hi, lo < 16` and `ensures \result
== hi * 16 + lo`), 10 s timeout:

- Alt-Ergo, Z3, and CVC5 each failed the postcondition and also the
  `-wp-rte` "no signed overflow in `hi << 4`" goal.
- WP's automatic bit strategies (`-wp-auto` `wp:bitshift`, `wp:bitwised`,
  `wp:bitrange`, `wp:range`, and all of them together) proved the overflow
  goal (bitshift, range) but not the postcondition.
- Pitfall: our first try stated the fact as an ACSL `lemma`. WP lets other
  goals use lemmas as assumptions, so the postcondition "proved" while the
  lemma itself failed. Unproved lemmas can make other results meaningless.

Why: WP doesn't give solvers bit-vectors. It encodes `|` and `<<` as
uninterpreted functions over unbounded integers (`lor`, `lsl`) with a few
axioms, so solvers' bit-vector procedures aren't used, and solver
improvements wouldn't help. So this is still an open obligation in current
code. WP ships Coq definitions of these operations (`coqwp/Zbits.v`), so an
interactive proof should be possible; that's untested.

### 2026-11-30 (later): tool check of the WP to Why3 to Rocq path

Goal: make sure the interactive path works before any experiment, using toy
goals unrelated to the experiments (`proofs/toolcheck/toolcheck.c`; it uses
xor, which neither experiment uses).

- **How WP drives Rocq:** `-wp-prover coq -wp-interactive=update` writes one
  Rocq script per unproved goal into the session directory
  (`<session>/interactive/<goal>.v`), without launching an editor. You edit
  that file and rerun with `-wp-interactive=batch`, which checks it with
  `coqc`. (The `edit` and `fix` modes launch an editor; we don't use them.)
- The toy `flip` goal (`(x ^ 255) == 255 - x` for `x <= 255`) isn't proved
  by Alt-Ergo, so it's a handy test case.
- **Blocker found:** in the generated Rocq file, WP's bit operations
  (`land`, `lor`, `lxor`, `lsl`, `lsr`) are abstract `Parameter`s with WP's
  axioms, not real definitions. So Rocq starts with exactly the facts the
  SMT solvers had. In particular there's no bit-extensionality fact (equal
  bits imply equal numbers), so something like `(hi << 4) | lo == hi*16 +
  lo` looks *unprovable* in Rocq as set up. Running an experiment like this
  would have failed because of the tools, not the AI.
- WP ships Rocq files that define these operations and prove its axioms
  (`share/wp/coqwp/`: `Zbits.v`, `Cint.v`, `Cbits.v`, ...), but nothing uses
  them, and they no longer compile: they predate current Coq (e.g., they
  use the removed `omega` tactic).
- **Porting (in progress, `rocq/wpcoq/`):** we copied only the WP-specific
  files (`Qed`, `Qedlib`, `Bits`, `Zbits`, `Cint`, `Cbits`, and
  `int/ComputerOfEuclideanDivision`) and built them against Why3's own
  maintained Rocq library with Coq 8.20.1. Changes, all to proof scripts or
  compatibility, never to statements: `omega` to `lia`; a `Compat.v` that
  re-proves removed standard-library lemmas under their old names (nothing
  assumed); `Hypothesis` outside sections to `Axiom` (Coq says these mean
  the same); two `Map` lemmas re-proved because Why3's `Map.set` is now a
  definition; `#[global]` on hints (the old default); several tactics that
  became redundant because Coq 8.20's automation closes goals sooner
  (wrapped in `all: try (...)`, logged in `rocq/wpcoq/port-log.txt`); and
  one proof (`lxor_0`) that cited an unrelated lemma and now uses case
  analysis. Result: all of them compile; no `Admitted`; `Print Assumptions`
  on key lemmas (`lor_addition`, `land_extraction`, `lsl_extraction_sup`)
  shows only functional extensionality plus two parameters naming the
  unspecified result of out-of-range shifts.
- **But the old files don't match WP 33.0's current theories.** We used
  `why3 realize` with a small driver (`rocq/wpcoq/wp-realized.drv`) that
  declares WP's `Qed`, `Cint`, and `Cbits` theories realized, merging WP
  33.0's current statements into the ported files. Many old lemmas are no
  longer stated (fine), but **81 current statements have no proof**: 6 in
  `Qed`, 26 in `Cint`, 49 in `Cbits`. They're new or reworded (e.g.,
  `eqb1` became `eqb'def`); many look mechanical (associativity,
  commutativity, range closures).

Status: the Rocq path isn't ready. Not yet done: prove those 81 statements;
wire the driver into Why3's Coq prover config so WP's goals import the real
definitions; confirm the toy `flip` goal can be proved in Rocq that way and
that a wrong proof is rejected; and record the trusted axioms.

**Upstream check (same day).** Frama-C's GitLab API refused us (HTTP 403)
and there's no public GitHub repo (the old `Frama-C-snapshot` mirror is an
archive), so we checked the newest release, Frama-C 34.0~beta "Selenium"
(published 2026-11-16, tarball sha256 matches opam's). Findings:

- It ships the same stale `share/coqwp/` files (still 101 `omega`s in
  `Zbits.v`), and nothing in its source refers to them; they look like
  dead files.
- WP's Changelog explains the history: Coq support via Why3 was added in
  2020 (Frama-C 22), the "native:coq" prover was deprecated in 2019 and
  removed 2022-01-25. The `coqwp` files belonged to the native Coq path.
  The manual's description of `-wp-interactive` says nothing about
  realizations (and says other interactive provers are untested).
- WP's bit theory keeps changing without Rocq proofs: 34.0~beta adds new
  axioms (`land_mask`, `land_uint8_mask`, ...). In 34.0~beta, `cbits.mlw`
  has 119 `axiom`s and 36 `lemma`s; the lemmas are proved from the axioms
  with Alt-Ergo (`cbits/proof.json`), but nothing checks the axioms
  themselves against a model. The old Rocq realizations were that check.

Why wasn't this noticed? I believe because nothing visibly breaks: WP's
generated Rocq goals compile fine with the abstract axioms; you only hit the
problem when a proof needs a fact the axioms don't give (like bit
extensionality). I suspect few people do interactive Rocq proofs of
bitwise C code through WP; most use SMT and WP's own tactics. We couldn't
check WP's issue tracker because of the 403.

So no upstream fix exists. Finishing our port (for WP 33.0) would both
unblock our experiments and restore a machine check of WP's bit axioms,
which seems worth offering upstream.

**How WP reaches provers.** In Frama-C 33, WP sends *every* external prover
through Why3: Alt-Ergo, Z3, CVC5, and Rocq (its direct "native:alt-ergo"
and "native:coq" backends were removed 2022-01-25). Only WP's internal
engines run without Why3: Qed (its simplifier) and `tip`/`script` (its
tactic engine, including `-wp-auto`). WP describes its bit operations to
Why3 abstractly (functions plus axioms), and Why3 passes that faithfully to
every prover: as uninterpreted functions to SMT solvers and as `Parameter`s
plus `Axiom`s to Rocq. Why3's standard remedy is a driver that declares a
theory "realized" in Rocq, so goals import real definitions; that's how
Why3's own integer and real libraries reach Rocq. Such a driver affects
only Rocq output, not the SMT solvers. WP's `-wp-why3-extra-config` option
(added 2023) looks like the natural way to attach our
`rocq/wpcoq/wp-realized.drv` without changing Frama-C; untested.

**Could SMT solvers prove the bit facts with a better encoding?** The real
Rocq definitions wouldn't help SMT solvers (they're recursive functions over
bit lists, meant for interactive proof). What would help is SMT-LIB's
bit-vector theory, which solvers decide by bit-blasting. Why3 maps its own
bit-vector library to it, but WP models C integers as unbounded integers
with range facts (e.g., `is_uint8 x`), and `&` on unbounded integers has no
direct SMT-LIB counterpart; as far as I know neither WP nor Why3 provides
a translation. Quick check, done directly in SMT-LIB without WP
(`proofs/bv-check/`): `(hi << 4) | lo == hi*16 + lo` for 32-bit `hi, lo
< 16`.

| File | Claim | Z3 4.13.3 | CVC5 1.3.2 |
|------|-------|-----------|------------|
| `pack.smt2` | true fact (negation asserted) | `unsat` (proved), 0.01 s, 28 MB | `unsat` (proved), 0.00 s, 17 MB |
| `pack-wrong.smt2` | false variant (`+ 1`), negative control | `sat`, counterexample hi = lo = 0 | `sat`, same counterexample |

So with bit-vectors this fact is trivial for both solvers; the failure
through WP is due to the encoding. I expect the same for `hex_to_bin`
(one `unsigned char` input, 256 cases), but haven't tested it.

**Can WP use bounded (machine) integers instead?** Not in the sense that
would help. WP's `-wp-model` has `+int` ("machine integers") and `+nat`, but
per the WP manual the machine-integer model still uses unbounded
mathematical integers; it only inserts modular wraparound (e.g.,
`to_uint32(...)`) where C allows overflow, plus range facts. It isn't a
bit-vector model, so `|` and `<<` stay uninterpreted functions. Confirmed on
the isolated packing test (`proofs/hex2bin/bitor-test.c`), 10 s timeout, all
three provers: `Typed+int` and `Typed+nat` both leave the postcondition and
the `hi << 4` overflow check unproved (4 of 6 goals), same as before. The
manual and `-wp-help` mention bit-vectors only for `z3-nobv`, which concerns
Why3's own bit-vector library, not WP's goals. WP's integer model isn't
*less accurate* than bit-vectors for this code: unbounded integers plus
wraparound and range facts is a faithful model of C integers. The problem
is automation, not accuracy. A Why3 driver could map WP's bit functions to
SMT-LIB bit-vectors via `int2bv`/`bv2nat`, but that's only correct for
values in range (negative values need care), so it would need guards to be
sound. Possible future work, not something to improvise for this experiment.

**Other bounded-integer mappings.** I'd been thinking of a mapping that
supported limited-range integers. Two exist, but neither helps WP today:

- **Jessie**, Frama-C's older deductive plugin, translated C to Why (later
  Why3) and had `-jessie-int-model` with `exact`, `bounded` (the default),
  and `modulo`. It's no longer maintained and isn't in opam (`opam search
  jessie` finds nothing); WP replaced it.
- **Why3's own libraries** have `mach.int` (bounded machine integers, still
  mathematical integers plus range checks) and `bv.mlw` (true bit-vectors
  `BV8` to `BV64`, with `to_uint`/`to_int` conversions). Why3's SMT drivers
  send `bv.mlw` types to Z3 and CVC5 as native bit-vectors; SPARK relies on
  this. Both are present in our Why3 1.8.2 stdlib.

WP uses neither for C integers. Its only integer choice is `+nat` versus
`+int`, both integer-based. `-wp-weak-int-model` exists but is marked
"(possibly unsound)" and doesn't add bit-vectors. To be precise about the
note above: WP's C integers *are* bounded (via range facts like
`is_uint32 x` and wraparound like `to_uint32`); what's missing is a
bit-vector *encoding*. A Why3 driver mapping WP's `lor`/`lsl`/etc. onto
`bv.mlw` looks feasible since Why3 has the pieces, but conversions need
range guards to stay sound. Worth asking the Frama-C community whether
someone has done this before we build it.

### 2026-11-30 (later): plan to finish the Rocq path

Reviewed before starting. Changes from the first version: check the wiring
before writing 81 proofs; add a toy goal that should only prove through the
real definitions; watch for contamination.

1. **Wiring with stubs** (time-box about 2 hours). Stub the 81 open
   statements with `Admitted` so the port compiles; configure a Coq prover
   variant (via `-wp-why3-extra-config` or the project `.why3.conf`) that
   uses `wp-realized.drv` and a Rocq load path to `rocq/wpcoq`; run
   `toolcheck.c` through `-wp-interactive=update` and confirm the generated
   `.v` imports our `Cbits` instead of declaring `Parameter`s; prove `flip`
   and a goal that needs bit extensionality (which I believe the abstract
   axioms can't give), check them with `-wp-interactive=batch`, and confirm a
   wrong proof is rejected. If the wiring can't work, stop and report.
2. **Prove the 81 statements** (Qed 6, Cint 26, Cbits 49). First prove the
   port's `land`/`lor`/`lxor` equal Rocq's `Z.land`/`Z.lor`/`Z.lxor`, so the
   standard library's lemmas apply. Change proof scripts only, never
   statements.
3. **Record the trust base:** no `Admitted` left; `Print Assumptions` on
   representative lemmas and the toy goals; list what's still trusted. The
   realization is tied to WP 33.0's statements, so a Frama-C upgrade means
   redoing the merge.
4. **Optional cross-check:** test some `Cbits` axioms at 64 bits with Z3 or
   CVC5. Not a proof of the axioms as stated (they're over unbounded
   integers), but cheap.

**Contamination:** WP's library already has lemmas like `lor_addition`
(`land x y = 0` implies `lor x y = x + y`), which is most of `hex2bin`'s
packing step. I think using it in experiment A is fair (it's WP's public
library), but it means some of A's work happens during tool preparation.
We won't add library lemmas just because experiment A needs them, and we
won't touch experiment A or B code or specs during this work.

**Prep log** (separate from the experiments' logs). Started 21:42 EST.

**Step 1 result: the wiring works** (21:42 to 21:51 by the clock, one
session; I didn't track attempts separately for the build plumbing, but the
dead ends are below).

- `rocq/wpreal/` is the realization: Why3's merge output plus the old
  port's proofs. `rocq/tools/build-realization.sh` rebuilds it from
  `rocq/wpcoq-merge` and `rocq/wpcoq`, except for the 15 failing-proof
  stubs, which `rocq/tools/stub-at.py` added one at a time (listed in
  `rocq/wpreal/stub-log.txt`). Step 2 replaces all stubs anyway, after
  which `rocq/wpreal/` is the source of truth, not the script.
- **Dead end:** Why3's merge turned lemmas that are no longer WP statements
  into "Unused content" comments, keeping only their proofs. Other proofs
  (and one `Ltac`) still use them, so my first loop "stubbed" many proofs
  that weren't actually broken. I reverted and wrote
  `rocq/tools/restore-helpers.py`, which copies each such lemma (statement
  and proof) from the old port to just before its first use. 27 restored;
  they're ordinary proved lemmas, so they add no assumptions. It also
  renames `Cint.land` etc. to the `Cbits` versions in proof scripts (WP 33.0
  moved the bit operations from `Cint` to `Cbits`).
- WP 33.0 added `to_uint128` and `to_sint128`; Why3 left them undefined, so
  I defined them like the 64-bit ones (`to_range` with 2^128 and 2^127).
  These are definitions WP's statements then constrain, not assumptions.
- WP 33.0 now defines `lnot x` as `-x - 1` directly, so some old proofs no
  longer fit.
- Stubs (marked `(* STUB ... *)`, ending in `Admitted.`): 73 empty proofs
  from the merge, plus 15 old proofs that fail on the new statements (4 of
  them restored helpers). Step 2 must prove all 88. `stub-log.txt` in
  `rocq/wpreal/` lists the 15 with their errors.
- `rocq/wp-coq-realized.conf` is a Why3 extra config (`[prover_modifiers]`
  for Coq) adding `-R rocq/wpreal ""` and our driver. Use it with
  `-wp-why3-extra-config rocq/wp-coq-realized.conf`. With it, the `flip`
  goal file shrinks from 976 lines (238 `Parameter`s and `Axiom`s) to 26
  lines that `Require` our `Qed`, `Cint`, and `Cbits`.
- **`flip` proved through WP** (`-wp-interactive=batch`, Coq 8.20.1,
  221 ms): since `0 <= x <= 255`, check all 256 cases by computation
  (`vm_compute`, 2 ms). `Print Assumptions` says "Closed under the global
  context": no axioms at all. This is the "needs real definitions" goal.
- **Negative checks**, each on a copy of the session:
  - Same proof, wrong spec (`254 - x`): WP updates the statement, keeps
    the script, and Rocq rejects it. Failed, as it should.
  - Same proof without our config (abstract axioms): fails. After removing
    the `Cint.`/`Cbits.` qualifiers so the test is fair, computation gets
    stuck on `match to_uint32 (lxor 255 0)`, since `lxor` is a
    `Parameter`. So the proof really depends on the realization.
  - Proof ending in `Admitted.`: **WP reports it proved.**
    `check-assumptions.sh` lists `wp_goal` as an axiom.
  - Proof that uses a stubbed realization lemma (`Cbits.Comm1`): WP reports
    it proved; `check-assumptions.sh` lists `Cbits.Comm1`.
- Practical notes for writing proofs in WP's generated files (tool
  knowledge, fine to give the AI before an experiment): the file doesn't
  import `lia`, so write `Coq.micromega.Lia.lia`; `List` resolves to Why3's
  `list` library, so use `Coq.Lists.List.forallb` etc.; only the text
  between `Proof.` and `Qed.` is kept across regenerations.
- Open question (answered below): does WP honor our `WHY3CONFIG`?

### 2026-11-30 (later): do we run the tools we think we run?

**WP honors `WHY3CONFIG`.** With it, `frama-c -wp-list-provers` shows
Alt-Ergo 2.4.3; without it, WP's own detection can't parse "2.4.3-free",
lists Alt-Ergo with no version, and picks a driver for a newer Alt-Ergo.
Tracing the processes WP starts (`strace -e trace=execve`) on memchr and
`toolcheck.c` confirmed, with the config:

- Alt-Ergo gets native `.ae` input with `--timelimit` (Why3's `alt_ergo`
  driver, right for 2.4.x). Z3 gets the standard `z3_487` command line;
  CVC5 gets the plain `cvc5` driver. All binaries are the ones in our
  config (`.opam/frama/bin/alt-ergo`, `/usr/bin/z3`, `/usr/bin/cvc5`).
- WP's temporary files go to `$TMPDIR` (here the project's `.tmp/`), not
  `/tmp`. On a machine without `TMPDIR` set, they'd go to `/tmp`.

**Without the config, Alt-Ergo fails loudly, not unsoundly:** on memchr, the
goals Alt-Ergo normally proves report "Failure". But in a baseline run that
would look like "Alt-Ergo can't prove this", which would taint an
experiment. So:

- `tools/check-tools.sh` checks the pinned versions (Frama-C 33.0,
  Why3 1.8.2, Alt-Ergo 2.4.3-free, Z3 4.13.3, CVC5 1.3.2, Coq 8.20.1) of the
  binaries named in the Why3 config (what WP actually runs, not whatever's
  first on `$PATH`), that `WHY3CONFIG` is set, that only the OSS
  `alt-ergo-free` is installed, what WP lists, and that Alt-Ergo gets the
  `alt_ergo` driver. Tested: passes normally; fails without `WHY3CONFIG`;
  fails if Z3's version changes (simulated); ignores a decoy `z3` on
  `$PATH`, correctly, since WP doesn't use it.
- Every proof script sources `tools/setup.sh`, which loads `,env.sh` and
  stops unless `check-tools.sh` passes, and then fails unless WP reports
  every goal proved. Proof scripts pass `-wp-cache none` so a run never
  reuses an old result.
- The top-level `Makefile` records what to run, in order: `make all` runs
  the tool check, memchr, and the Rocq tool check (which first rebuilds
  `rocq/wpreal`). The Rocq tool check also requires `Print Assumptions` to
  report no axioms. Checked: `make all` passes; a planted memchr bug makes
  `prove.sh` fail (24 of 27 goals).
- The Makefile is POSIX make (the generated `Makefile.coq` needs GNU make),
  and all scripts are POSIX `sh` (Ubuntu's `/bin/sh` is dash). Verified with
  `shellcheck -s sh` and `dash -n`, and by running them. We use `set -o
  pipefail`, which is in POSIX.1-2024 and supported by dash 0.5.12;
  `.shellcheckrc` silences shellcheck's older warning about it. Because
  POSIX `sh` can't find a sourced file's path, proof scripts set `root`
  before sourcing `tools/setup.sh`. `install.sh` now runs under `sh` too; it
  passes the same checks, but I haven't rerun it.
- More `check-tools.sh` tests after the POSIX rewrite: fails without
  `WHY3CONFIG`; fails when the config's Z3 binary reports 4.15.0 (a fake);
  passes with a decoy `z3` first on `$PATH`. Run from a bare environment,
  `proofs/memchr/prove.sh` loads `,env.sh` itself and uses the right tools.
- WP's default prover memory limit is 1000 MB (`-wp-memlimit`), relevant to
  the earlier Z3 out-of-memory crash; I haven't checked whether Why3
  enforces it.

### 2026-11-30 (later): restructured for upstream submission

We'll do a lot of proof work that belongs in Frama-C, so it should be easy
for them to take. Frama-C's `CONTRIBUTING.md` asks for an issue first for
significant contributions, then a merge request against `master`, and a
signed CLA for non-trivial contributions. The CLA is a non-exclusive
license (you keep copyright; CEA may relicense), and it says that if you
don't own the copyright in part of a contribution, you should contact them
first. Since an AI wrote most of these proofs, the first issue should say
so and ask how they want to handle it.

What changed:

- `contrib/frama-c/` mirrors Frama-C's source tree. The realization now
  lives at `contrib/frama-c/plugins/wp/share/coqwp/` (where WP keeps it) and
  evolves there as a commit series that touches only `contrib/`:
  1. remove 21 stale copies of Why3's own Coq library (`BuiltIn.v`,
     `int/`, `real/`, ...); they shadow Why3's maintained versions and
     broke the build once in this directory;
  2. port to Coq 8.20, now using current standard-library names instead of
     our `Compat.v` shim (about 50 sites; `le_plus_minus` has no direct
     replacement, so those became explicit `replace ... by lia`);
  3. re-sync with WP 33.0's statements and add `wp-realized.drv` (same 88
     stubs as before);
  4. a `README.md` on building, using, and updating the realization.
- `git format-patch --relative=contrib/frama-c` turns that into patches for
  a Frama-C checkout. `make upstream-check` (`rocq/tools/
  check-upstream-series.sh`) applies them with `git am` to Frama-C
  34.0~beta's `coqwp` and confirms the result matches ours and `git diff
  --check` is clean. Passes. (I fixed trailing whitespace on added lines
  with `git rebase --whitespace=fix`.)
- `rocq/tools/resync-realization.sh` redoes the re-sync in place (why3
  realize, restore helpers, define new conversions, stub failures). It
  reproduced exactly the same 15 failing-proof stubs, so the process is
  repeatable; it's also how we'll update for WP 34.
- **Dead end:** the first resync run "stubbed" a working proof, because
  Why3 regenerates each file's leading `Require` block and dropped our
  `Require Import Lia.` (`Compat.v` used to supply it). Now `Require Import
  Lia.` sits next to `Require Import Qedlib.`, which Why3 keeps.
- `rocq/wpcoq`, `rocq/wpcoq-merge`, and `rocq/wpreal` are gone (they're in
  git history); paths in earlier entries refer to them.
- For WP 34 (needed for a merge request against `master`): 34.0~beta drops
  `qed.mlw`, adds `cdiv.mlw`, and changes `cbits.mlw` (drops
  `bit_testb`/`bit_test_def`, adds 10 mask axioms). The `coqwp` sources are
  identical in 33.0 and 34.0~beta.

### 2026-11-30 (later): the realization is complete (step 2 done)

All 88 stubs are proved; no statement in `Qed.v`, `Cint.v`, or `Cbits.v` is
`Admitted`. `Print Assumptions` on all 257 lemmas (255 reachable; two
tactic examples in `Cint.v` can't be referenced) shows only
`functional_extensionality_dep`, `sig_forall_dec` (Coq's reals), and three
`Zbits` `Parameter`s (`lsl_undef`, `lsr_undef`, `zbit_test_undef`) that name
unspecified results of out-of-range operations and make no claims. `make
all` passes (the `flip` proof now goes through a stub-free realization),
and `make upstream-check` passes with 9 patches.

How the 88 got proved (prep work, not an experiment; 22:17 to 23:04 by the
clock, including the restructure's tail and an out-of-memory crash):

- **73 by a deterministic tool, `rocq/tools/autoprove.py`,** with no
  per-proof AI work. It tries a fixed portfolio of tactic templates on
  every stub (one discovery build, with each candidate guarded by a
  timeout), then writes each winner as a plain `Qed` proof (no timeout) and
  rebuilds. Run 1 proved 37 (conversions via unfolding plus
  `Z.div_mod_to_equations; lia`, which handles `mod` by constants; `Assoc`/
  `Comm` via `Zbits`; Qed's boolean `'def` lemmas by case analysis). Run 2,
  after I added templates for the range closures (via `Zbits`' range
  lemmas) and `lnot` conversions, proved 36 more. Log:
  `rocq/autoprove-log.txt`.
- **15 by hand** (me): Qed's `zlt'def`/`zleq'def` and `to_bool'def`; six
  `lxor`/shift-composition lemmas; and six old proofs adapted to renamed
  lemmas (`Qed.eqb1` is now half of `eqb'def`, `Cint.id_sint` is now
  `id_to_range`) or to `lnot` now being `-x - 1`. `proj_su_sint` just needed
  its helpers moved before it.
- **Out-of-memory crash:** the first run-2 attempt exhausted the VM's
  memory and killed the session. I believe the culprit was a `vm_compute`
  candidate (it can build huge unary numbers, e.g., `Z.abs_nat` of a 64-bit
  value); it never proved anything and made discovery take 850 s instead
  of 7 s, so I removed it. The runner now has a memory watchdog (kills any
  `coqc` over 1.2 GB, then drops the running candidate; tested with a
  100 MB limit) and restores the source files on any exit. `ulimit -v`
  doesn't work (OCaml 5 reserves address space up front), and the sandbox
  blocks `systemd-run`.
- Bugs found and fixed in our tooling along the way: `restore-helpers.py`
  could place a helper after a later-restored lemma that uses it (now it
  moves such helpers until stable); and the stub regexes missed a `Proof.`
  followed by a space.

Economics note: the deterministic runner did 83% of the stubs. I wrote
about a dozen tactic templates instead of 73 proofs, which I think is the
cheaper split for library work like this. This doesn't affect experiments
A and B, which remain AI-written proofs without the runner.

### 2026-11-30 (later): draft specifications (not yet reviewed or frozen)

Drafted ACSL contracts for experiment A (`proofs/hex2bin/hex2bin.h`:
`hex_to_bin`, `hex2bin`) and B (`proofs/int_sqrt/int_sqrt.h`: `int_sqrt`,
plus a trusted contract for `__fls`), written to be readable by people new
to formal methods. The code files are extracted verbatim from the kernel;
`tools/check-unmodified.sh` (now shared) confirms it, and checks
`EINVAL`.

Checks done without running any prover (so the specs aren't shaped by
what's easy to prove): Frama-C parses them; and a **spec test**
(`spec-test.sh` in each directory) runs the real kernel code on many
inputs and checks each contract clause, restated by hand in C:
`hex_to_bin` on all 256 bytes; `hex2bin` on every 2-byte input plus
targeted cases (including bad characters in each position, for the
partial-write clause); `int_sqrt` on 0 to 1,000,000, powers of 2,
neighbors of the largest perfect squares, `ULONG_MAX`, and 2,000,000
pseudo-random values; and `__fls`'s contract against the kernel's generic
`__fls`. All pass with both signed and unsigned `char`, under UBSan and
ASan. Planted bugs (swapped nibbles, a wrong letter value, an off-by-one
square root) are each caught.

Dead end: I first tried Frama-C's E-ACSL, which checks the ACSL text
itself at run time (better than a hand restatement), but it assumes x86:
`e-acsl-gcc` always passes `-m64`, its default memory model needs
`asm/prctl.h`, and with the "bittree" model the instrumented program
crashed in E-ACSL's own allocator on arm64. So the C restatement must be
compared with the ACSL by a reviewer.

Open questions for review: the `no_overlap` precondition (the code also
works in place); requiring all 2*count characters readable (the code stops
at the first bad one); and whether the baseline should include the AI's
loop invariants (I think it should, so leftover goals reflect solver
limits, not missing annotations).

### 2026-12-01 09:31: hex2bin spec frozen; experiment A baseline

David reviewed `proofs/hex2bin/hex2bin.h` and approved it as drafted in
98fe42b, keeping `no_overlap`, `src_readable`, and `partly_converted`.
It's now frozen: changing it from here on would need his approval and a
note here. (The `int_sqrt` spec is still under review.)

Q: do unguarded predicates (e.g., `all_hex_digits` with n <= 0) matter?
No: they're formulas, so n <= 0 just makes them vacuously true (and
`count == 0` should succeed). Guards matter for *recursive* logic
functions, which WP turns into axioms; an unguarded one can be
inconsistent. `pow2` has its guard. Added `-wp-smoke-tests` to the
baseline to catch contradictory preconditions or invariants.

Baseline script: `proofs/hex2bin/baseline.sh`, reports in
`proofs/hex2bin/baseline/`. Run 0 is the code with no loop invariants
(no AI help at all).

### 2026-12-01 09:42: int_sqrt spec frozen

David approved `proofs/int_sqrt/int_sqrt.h` as drafted in 98fe42b
(including the trusted `__fls` contract and the 64-bit `long`
assumption). It's now frozen too.

hex2bin baseline run 0 (no loop invariants; 10 s timeout; 12 min wall
clock for both runs, on this 4-core VM):

| Run | Proved | Unproved |
|---|---|---|
| Alt-Ergo, Z3, CVC5 | 47 / 71 | all 4 `hex_to_bin` behaviors; 20 `hex2bin` |
| same + `-wp-auto` (split, bitrange, bitwised, range, mod) | 50 / 71 | `hex_to_bin` `not_hex_digit`; 20 `hex2bin` |

Smoke tests: 16 / 16 (no contradictory preconditions). WP's bit tactics
prove 3 of the 4 `hex_to_bin` cases. The `hex2bin` failures are expected
without loop invariants. Reports: `proofs/hex2bin/baseline/`.

int_sqrt baseline run 0 (no loop invariants; 3.3 min): solvers 18 / 22;
plus `-wp-auto` 19 / 22; smoke tests 9 / 9. Z3 ran out of memory on some
goals (reported as "Failed").

Process notes:

- The `-wp-auto` runs above used only 5 strategies, one of them a
  misspelling WP ignored (`wp:mod`). WP 33 has 8 (`frama-c -wp-auto ?`),
  so I'm rerunning with all of them (`noinv-auto`); the 5-strategy
  reports are kept as `noinv-auto5.txt`.
- The baseline is now one shared script, `tools/baseline.sh DIR FILE
  noinv|inv`: `noinv` strips all ACSL from the C file (so it's the frozen
  spec alone), and `inv` uses the file with the AI's loop invariants.
  I'm running both, so we can report either.
- `tools/check-unmodified.sh` treated a one-line `/*@ ... */` as the start
  of a multi-line block, and so deleted code after a one-line ghost
  statement (it reported a mismatch, so no false "OK"). Fixed.
- I edited `int_sqrt.c` while its baseline was running. Both runs had
  already parsed it (09:45:09, vs. the edit at 09:45:23), so the reports
  are of the original file, but I won't edit a file while a run uses it.

### 2026-12-01 09:44: experiment A and B, attempt 1 (loop annotations)

Experiment effort starts with writing loop annotations, at 09:44 for
`hex2bin` (A) and 09:45 for `int_sqrt` (B); each took a few minutes of
my reasoning, no tool runs.

- `hex2bin`: invariants relating `dst`, `src`, and `count` to the number
  of pairs done, plus "the first i pairs are hex digits and converted"
  and "the rest of `dst` is unchanged", with `loop assigns` and `loop
  variant count`.
- `int_sqrt`: the classic invariant for this digit-by-digit square root.
  With a ghost variable `s` (the root so far): while `m != 0`, `m` is a
  power of 4, `y == 4*s*m`, and `s*s*4m <= X < (s+1)*(s+1)*4m`, where `X`
  is the original `x` and `x == X - s*s*4m`; when `m == 0`, `y == s`
  and `s*s <= X < (s+1)*(s+1)`. Variant `m`.

Baseline with the AI's loop invariants (`inv`), and the rest of `noinv`
with all 8 WP strategies:

| | noinv solvers | noinv auto | inv solvers | inv auto |
|---|---|---|---|---|
| hex2bin | 47 / 71 | 51 / 71 | 86 / 92 | 90 / 92 |
| int_sqrt | 18 / 22 | 19 / 22 | 26 / 32 | 28 / 32 |

(`hex2bin` `inv` is after attempt 2 below; attempt 1's invariants gave
84 / 92 and 88 / 92.) Smoke tests passed in every run.

**What the AI contributed (the point of the experiment).** Each item is
something I (the AI) wrote; the deterministic tools (WP, SMT solvers,
Rocq's checker) then did or checked the work. I think this is the key
result if it holds up: the AI's job is often to make the automatic tools
effective (by supplying invariants, lemmas, and proof structure), not to
replace them.

1. **Loop invariants** (attempt 1, 09:44 to 09:47): for both functions.
   Without them neither loop is provable at all.
2. **Invariant fix** (hex2bin attempt 2, 10:02): reading WP's unproved
   goals, I saw that `dst - \at(dst, Pre)` doesn't tell WP the pointer
   stays in the same memory block, so the solvers couldn't show `*dst`
   is valid. Restating progress via `count` fixed two goals.
3. **Ghost variable type fix** (int_sqrt, 10:02): Frama-C rejected a
   ghost of logic type `integer`; changed to `unsigned long`.
4. **The `nibbles` lemma** (hex2bin, 10:22): I added an ACSL lemma,
   `0 <= hi, lo < 16 ==> ((hi << 4) | lo) == 16*hi + lo`, so the one bit
   fact the solvers can't do is isolated in a small, readable statement
   (to be proved in Rocq), and the solvers can use it for the
   memory-heavy invariant goal.
5. **A Rocq proof of int_sqrt's `finished_preserved`** (10:30 to 10:33,
   3 compile attempts: a beta-reduction issue, `-1` parsed as
   `Z.opp 1`, and Lia not imported in goal files). It uses helper facts
   (`L_pow2 n = 2^n` by induction; `lsr`/`lsl` as division and
   multiplication; `to_uint64 v = v` in range), a 32-case enumeration to
   show `m == 1` on the last iteration, and `nia`.
6. **Dead end** (10:33 to 10:44): one big Rocq proof of
   `scaled_preserved` by splitting into 32 values of `m` and running
   `nia` on each. It took about 80 s per attempt and some case failed,
   probably the no-wraparound bound for `b = y + m`, which `nia`
   finds hard inside a goal with ~30 hypotheses. When David asked if I
   was stuck, I proposed proving a general helper (the no-wraparound
   bound) first; he agreed and pushed further: add any other helpers
   likely to help, and break the work into smaller pieces generally.
7. **int_sqrt helper lemmas** (10:46): I added five ACSL lemmas in
   `int_sqrt.c`: `pow4_step`, `pow4_range`, `shift_pow4` (`m >> 2` for a
   power of 4), `no_wrap` (`y + m` can't wrap), and `root_small` (the
   ghost `s` fits). Each is a small, pure math fact, proved separately
   (SMT if it can, Rocq if not), so the solvers can then handle the
   loop goals. This also makes the proof easier to read and review.

**Guiding principle (David, 2026-12-01).** The AI's job is to verify that
the code meets its requirements, *or* reveal the code's shortcomings. As
much as possible it should offload work to deterministic programs (SMT
solvers, WP's tactics, computation inside Rocq) for efficiency. Using an
interactive prover is fine when it's needed, but we try to limit it,
since proving a claim with a fully automated tool is faster and less
effort.

### 2026-12-01 10:59 to 11:47: experiment B (int_sqrt) proved

Result: **50 / 50 goals proved** (11:47), smoke tests 9 / 9: Qed 16,
Alt-Ergo 12, CVC5 9, Z3 10, Rocq 3. All five helper lemmas from 10:46
were proved by SMT (Alt-Ergo 3, CVC5 2, each under 1 s), but they
weren't enough on their own: the solvers still couldn't do the loop
goals, because each goal mixed shifts, WP's `land` form of `m >> 2 ==
0`, `to_uint64` wrappers, and nonlinear algebra.

What I (the AI) did, in order, each followed by a solvers-only WP run
(about 2 to 4 min each):

1. 11:01: **step assertions** in the loop body (`no_wrap`, `halved`,
   `step`, `quartered`), splitting the iteration into small facts, plus
   lemma `init_pow4` (the initial `m` is a power of 4). SMT then proved
   `scaled_preserved`, `finished_preserved`, and
   `m_power_of_4_established`; 28 / 33.
2. 11:03 to 11:07: split `step` into three assertions (two syntax
   errors on the way: ACSL allows one assertion per comment, and a
   comment-only `//@` is an error; `check-unmodified.sh` rightly
   rejected a plain `//` comment I'd added among the code), plus lemmas
   `quarter` and `pow4_next` stated in WP's own form of the shift test.
   31 / 37.
3. 11:11 to 11:21: per-branch remainder facts (`halved_rest`,
   `taken_rest`), restated `quarter` exactly as WP's goal, strengthened
   `init_pow4` with `pow2(f+1) <= 4*m`, and added `y_fits` and `s_small`.
   38 / 41: left were `step_y` (all three solvers fail even at 60 s,
   though it's simple once the `to_uint64` wrappers are gone) and the
   lemmas `init_pow4` and `quarter`.
4. 11:22 to 11:24: **Rocq for those three**, each small: `quarter` and
   `init_pow4` by computing all 32 or 64 cases (`vm_compute`), `step_y`
   by removing the wrappers and `ring`. Each checks in under 1 s; about
   6 compile attempts in all (scope and parenthesis slips). The earlier
   Rocq proof of `finished_preserved` became unnecessary (SMT now proves
   it) and was dropped.
5. A full run at 10 s timeouts gave 49 / 50 (`scaled_preserved` needs
   more than 10 s), so the prove scripts now use 30 s.

So, I think the division of labor for B came out as intended: the AI
wrote 6 lemmas and 10 assertions (all small and readable), the solvers
did almost all of the proving, and Rocq handled 3 goals by computation
or `ring`.

Tooling: `rocq/tools/check-assumptions.sh` now allows only what WP
itself declares in a goal file (translations of ACSL definitions, and
earlier ACSL lemmas, which WP proves as their own goals) plus the
realization's base axioms, and fails otherwise (a planted `Admitted`
is caught). Since ACSL *axioms* would also appear as goal-file axioms,
the prove scripts refuse sources that contain them.

hex2bin (A), meanwhile: Rocq proofs of the `nibbles` lemma (all 256
cases, under 1 s) and `hex_to_bin`'s `not_hex_digit` (all 256 bytes,
under 1 s), first try apart from a scope slip. Full run pending.

### 2026-12-01 11:47 to 12:16: both experiments fully proved

Final runs with `proofs/*/prove.sh` (30 s timeouts; every goal, RTE
goals and smoke tests included; Rocq proofs pass the assumption check):

| | Goals | Qed | Alt-Ergo | Z3 | CVC5 | WP tactics | Rocq | Smoke | Run time |
|---|---|---|---|---|---|---|---|---|---|
| hex2bin (A) | 97 / 97 | 48 | 25 | 13 | 3 | 4 | 2 | 16 / 16 | 8 min |
| int_sqrt (B) | 50 / 50 | 16 | 13 | 8 | 10 | 0 | 3 | 9 / 9 | 13 min |

hex2bin's last goal (`converted_so_far` preserved) still failed at 11:52
even with the `nibbles` lemma: WP stores the byte as
`lor(to_uint8(lo), to_uint8(lsl(hi, 4)))`, and the solvers didn't know
`lsl(hi, 4) == 16*hi` (needed to drop the cast), nor how `hi` and `lo`
relate to `hex_value` of the two source characters. I (the AI) added
four assertions before the store (12:05 to 12:07): `digits` (both are
0..15), `shifted` (`hi << 4 == 16*hi`), `byte` (the `nibbles` fact), and
`value` (`16*hi + lo` in terms of `hex_value` of `src[-2]` and
`src[-1]`). The solvers then proved the invariant; `shifted` itself was
proved by WP's tactics (`-wp-auto`) in the full run, so no more Rocq.

AI-written annotations, final count:

- hex2bin: 6 loop invariants (plus `loop assigns` and `loop variant`),
  1 lemma, 4 assertions; Rocq proofs for the lemma and for
  `hex_to_bin`'s `not_hex_digit` (both by computing all 256 cases).
- int_sqrt: 1 ghost variable with 2 ghost updates, 4 invariants (plus
  `loop assigns`/`loop variant`), 8 lemmas, 10 assertions; Rocq proofs
  for 2 lemmas (by computing all cases) and 1 assertion (`ring`).

Wall-clock time for the experiments, from the first loop annotation
(09:44) to both proved (12:16): about 2.5 hours, shared between A and B
and including baseline runs, tooling fixes, and waiting on runs; the
proof runs themselves take 8 and 13 minutes.

Not yet done: a clean rerun of both from scratch (e.g., `make`
targets), deleting the unused helper lemmas if any (e.g., `pow4_step`
and `shift_pow4` may no longer be needed; I haven't checked), and a
review of the added annotations by David.

### 2026-12-01 12:16: summary of experiments A and B, and the human's role

**Time.** About 2.5 hours of wall-clock time from the first loop
annotation (09:44) to both functions fully proved (12:16), for A and B
together. That includes the baselines (about 35 min of runs, partly
overlapping my work), tooling fixes, and waiting on proof runs (the
final runs take 8 and 13 min). Spec drafting and review came before
this and aren't included.

**How it went.** A went smoothly: one invariant fix (pointer
arithmetic WP couldn't use), one lemma, and four assertions; Rocq only
for two facts about bytes, each proved by computing all 256 cases. B
was harder. My first plan, one large Rocq proof per hard loop goal, did
work for one goal, but the next took about 80 s per attempt and kept
failing. The approach that worked was to break the loop body into small
assertions and lemmas, each easy for an SMT solver, and use Rocq only
for the few pure facts left (computation over at most 64 cases, or
`ring`). I think the lesson is that the AI's most valuable output was
the *decomposition*, not the interactive proofs; the decomposition is
what let the deterministic tools do the work.

**The human's role.** David reviewed and froze the specs (he made no
changes) and gave process direction: e.g., log effort, prefer automated
tools over interactive proof, record AI contributions. He gave
essentially no guidance on the proofs themselves. The one exception:
when I proposed proving a general helper lemma for B, he agreed and
encouraged going further (more helpers, smaller pieces). The invariants,
lemmas, assertions, and Rocq proofs were all written by the AI.

**Helper lemmas stay.** Some lemmas (e.g., `pow4_step`, `shift_pow4`) may
no longer be needed for the current proof, but we're keeping them: they
document facts about the algorithm and may help re-prove the code after
it changes, and they cost little (each is proved by SMT in under 1 s).

### 2026-12-01 12:20 to 12:45: repeatability, timing margins, and memory

David asked for `make` targets that let anyone repeat everything,
including a rerun from a fresh checkout, and asked two good questions:
can't we *see* how close each proof is to the timeout, and how do we
avoid out-of-memory crashes?

- **Timing margins.** WP's summary already shows per-prover
  min/mean/max times; in the final runs the slowest successful proof
  took about 10 s (CVC5), against a 30 s timeout. The prove scripts now
  also write WP's JSON report and run `tools/proof-times.py`, which
  lists the slowest *successful* goals and warns if any took over a
  third of the timeout.
- **Memory.** WP limits each prover (`-wp-memlimit`, default 1000 MB)
  and runs 2 at a time by default, but that doesn't cover Frama-C
  itself or `coqc`, and I haven't verified every prover honors it.
  `tools/memwatch.py` now wraps every WP and Rocq run: it sums the
  memory of all processes in the run and kills them if the total passes
  `KF_MEM_MB` (default 3000 MB), and reports the peak. My first version
  watched the process group, but checking a live run showed Why3's
  server puts each prover in its own process group (I saw an Alt-Ergo
  at 469 MB it would have missed), so it now tracks the session. Tested
  by killing a 500 MB allocation, including from a child in its own
  process group.
- **Sequential provers.** At David's suggestion, proof runs now use one
  prover at a time (`-wp-par 1`, override with `KF_WP_PAR`): it
  prevents memory problems instead of recovering from them (a killed
  run would report false "unproved" goals), and timings aren't inflated
  by two provers competing for this 2-core VM. The cost is wall-clock
  time.
- **Hidden dependencies found.** The tracked
  `rocq/wp-coq-realized.conf` had absolute paths into this checkout, so
  a clone would silently use *this* tree's realization. It's now a
  template (`.conf.in`) that `tools/setup.sh` fills in per checkout. My
  first try wrote it to `,wp-coq-realized.conf`, which broke: Frama-C
  splits `-wp-why3-extra-config` at commas, so the path became two
  entries, one of them a directory ("Sys_error: Is a directory"). It's
  now `rocq/.wp-coq-realized.conf` (gitignored).
- **Makefile.** New targets: `spec-tests`, `hex2bin`, `int_sqrt` (all
  part of `make all`), `baseline` (slow; not in `all`), and
  `fresh-check`, which clones the last commit into `,fresh/` and runs
  `make all` there, reusing this checkout's installed tools and kernel
  tree. (For a fully independent check: clone, `./install.sh`, `make
  all`.)

### 2026-12-01 12:38 to 13:30: fresh-checkout check passes; a false alarm

`make fresh-check` (clone the last commit, `make all` there) found three
more hidden dependencies before passing, each fixed and committed:
the clone's path contains a comma (`,fresh/`), which Frama-C splits
again, so the Rocq config is now passed by a relative path; the
Makefile's summary was skipped (an `exit` inside `{ }`); and
`check-unmodified.sh` needs `.tmp/`, which a clone lacks. The fourth run
passed (commit bc72e66, 12:38 to 13:14, 35.5 min with one prover at a
time): memchr 27 / 27, toolcheck 8 / 8, spec tests, hex2bin 97 / 97,
int_sqrt 50 / 50. Peak memory (all processes of a run, now counted
correctly): hex2bin 1136 MB, int_sqrt 1282 MB, others under 450 MB.

The timing report flagged hex2bin's `shifted` assertion: Alt-Ergo took
28.4 s of the 30 s timeout. I (the AI) reacted by adding a general
lemma, `shl4: (x << 4) == 16*x`, with a Rocq proof (a few minutes, 2
attempts). David questioned that: raising a timeout is much less effort
than a Rocq proof. Checking WP's JSON report showed it wasn't needed at
all: in the earlier run, when the solvers didn't prove `shifted` in time,
WP's own tactics (`-wp-auto`) proved it in 0.06 s, so the goal is proved
either way. The lemma and proof are in `archive/` (work started but not
used). Lesson, as an order of preference: check for an existing
automatic fallback; then raise the timeout; then add an assertion or
lemma the solvers can use; and only then write a Rocq proof.

Why tactics come second: by WP's design, `-wp-auto` is a fallback, tried
only on goals the solvers don't prove, since a tactic splits a goal into
subgoals that each need solver calls. WP can replay saved tactic scripts
first (the `tip` prover with `-wp-script`), and ACSL `@strategy`
annotations can attach strategies to specific goals; I haven't tried
either. `-wp-steps` (limits in prover steps, not seconds) might make
results independent of machine speed and load; also untried.

`tools/proof-times.py` now explains that a goal near the timeout may
still be covered by WP's tactics. It also notes that WP's report only
records the prover that succeeded; to audit every prover's margin on
every goal, run with `-wp-run-all-provers`.

Note on timeouts (David): for reruns of known-good proofs we could use a
generous default timeout (e.g., 600 s), since every goal is expected to
prove; a longer timeout costs nothing then and only guards against slow
machines. Short timeouts matter while iterating, when most failing
goals are genuinely unprovable. Caveats if we do it: a broken goal
(e.g., after a tool upgrade) would take that long to report; if WP tries
provers on a goal one after another (unverified), a goal only the last
prover proves waits out the others first; and longer runs use more
memory (memwatch guards that). Not done; recorded for later. Limiting
provers by steps (`-wp-steps`) instead of time is another option for
reproducibility, also untried.

## Conclusions from experiments A and B (2026-12-01)

**Bottom line.** AI can make formally proving programs much easier,
measured in human time: functions that automated tools could only
partly prove can now be *entirely* proved without any human time spent
creating the proofs. For two Linux kernel functions, automated tools
alone proved 51 of 71 (`hex2bin`/`hex_to_bin`) and 19 of 22
(`int_sqrt`) goals from the specs; with AI-written annotations and a few
small AI-written Rocq proofs, they proved all 97 and all 50, all
machine-checked, with the kernel code unmodified.

**What "easier" means here.** We measure human time. The human spent no
time creating the proofs: David reviewed and froze the specs (with no
changes) and gave process direction, but no proof guidance. Zero human
proof time is easier than any human proof time. Humans still have to
review the specs, since a proof only shows the code meets its spec, and
a wrong spec gets proved just as easily; but that's true of any use of
formal methods, and since the AI can draft the specs (it did here), the
remaining human work is review, not authoring.

**Where the AI helped most.** Our starting hypothesis was that AI would
write the interactive (Rocq) proofs that automated tools can't. In the
*final* proofs that happened for only 5 goals, each small (mostly
computing every case). But the AI's first instinct was interactive
proof, and it took a while to find the more efficient approach: for
`int_sqrt` it first wrote a complete Rocq proof of one loop goal (later
unnecessary, and dropped) and spent about 11 minutes on a brute-force
Rocq proof of another that never worked, before switching to breaking
the loop into small steps the solvers could prove (it proposed a
general helper lemma; David encouraged going further). Later it wrote
another Rocq proof (`shl4`, now in `archive/`) that wasn't needed. And
the one-time realization of WP's bit theories took 15 hand-written Rocq
proofs plus the tactic templates for the other 73. So the approach was
learned during the experiment; I think a future run could start with it.
The bigger contribution was the AI writing what makes the
automated tools succeed: loop invariants, assertions that break a hard
step into small ones, and lemmas stated in the form the tools need. I
think that's the more important finding: AI makes the cheap,
deterministic tools go much further, and the interactive prover is
needed only at the edges (and for one-time library work, like our
realization of WP's bit theories, mostly proved by a deterministic
tactic runner).

**Caveats.**

1. *Small sample.* Two small functions (plus `memchr` earlier), chosen
   partly because they seemed tractable. This shows it can be done, not
   how often it works; more functions, including ones picked without
   regard to difficulty, would make it a general claim.
2. *Spec review is still needed* (see above), and it's the step that
   gives the proofs their meaning.
3. *No human-expert comparison.* We know the AI's time (about 2.5 hours
   of wall-clock time, much of it waiting on proof runs) but not how
   long a human expert would take. The human-time claim doesn't need
   that comparison (zero is zero), but claims about overall cost or
   speed would.
4. *Trusted base.* The proofs rely on Frama-C/WP, Why3, the SMT solvers
   (Alt-Ergo, Z3, CVC5), and Rocq; our realization of WP's theories and
   its few base axioms (functional extensionality, a classical-reals
   axiom, and parameters naming the results of out-of-range shifts);
   the trusted contract for `__fls`; the assumption that `long` is 64
   bits; and the specs' preconditions (e.g., `dst` and `src` don't
   overlap). This is normal for formal verification, but a report
   should list it.
5. *Formal methods in practice are not a perfect guarantee.* A proof
   covers every execution within its spec, under its assumptions, with
   the tools it was built with; in practice, tools have bugs, specs can
   be wrong, and assumptions (e.g., that the hardware behaves as
   modeled) can be wrong. That doesn't make formal methods useless;
   they greatly improve correctness, but only within their constraints.
   [formalverification.fail](https://formalverification.fail/) collects
   real examples where verification went wrong (tool soundness bugs,
   wrong specs, broken assumptions, and proofs whose scope didn't
   cover what failed); I'd read it as a list of the failure modes to
   plan for. Every approach has limits (tests miss what you didn't
   try, review misses what you didn't think to look for), so the
   solution is to combine approaches, since each one's weakness is
   another's strength. The math for bridges has the same problems:
   bridges still collapse even with math, but much more rarely, and we
   require the use of structural analysis for large bridges *because*
   it helps.

**In one sentence:** for these kernel functions, AI turned partial
automated proofs into complete machine-checked ones with zero human time
spent on the proofs; the human's role was reviewing the specifications.

### 2026-12-01: review checklist, and closing two gaps

David asked what to review to be sure these functions are really
proved. The AI's annotations (invariants, assertions, lemmas, Rocq
proofs) don't need review for soundness, since WP proves all of them;
review should target what's *assumed*: the specs (preconditions, the
trusted `__fls` contract, 64-bit `long`), that nothing else is assumed,
that the proved code is the kernel's, WP's memory model, and our
realization's definitions of the bit operations (5 goals rely on them).

I'd flagged that WP's Typed memory model assumes `char` and `unsigned
char` memory never alias; David pointed out that's no problem, since
`no_overlap` is a stated precondition every caller must prove. Agreed.

Two gaps closed:

- **Hidden code.** `tools/check-unmodified.sh` deleted any line starting
  with an ACSL comment, so C code after the comment's `*/` on the same
  line would have been hidden from the comparison. It now fails if any
  text follows an ACSL comment's closing `*/`. Tested with three plants
  (one-line and multi-line comments followed by code, and code followed
  by a comment); all are caught. `proofs/memchr/check-unmodified.sh` had
  its own older copy (with the same weakness, and the one-line bug fixed
  earlier for the shared tool); it now uses the shared tool.
- **Assumed ACSL.** The prove scripts call `check_acsl_trust` (in
  `tools/setup.sh`), which refuses `axiom`/`axiomatic` and `admit`
  anywhere, and `requires`/`assumes` in the `.c` files, so the only
  contracts are the reviewed ones in the `.h` files. (I'm not sure WP
  leaves a statement contract's `requires` unproved, but banning it is
  cheap.) Tested with a planted `admit`, statement `requires`, and
  `axiom`; all are caught.

### 2026-12-01: loose ends, open items, and status

**VerKer's `hex2bin` workaround is no longer needed.** Earlier (see "Can
current SMT solvers prove `hex2bin`'s bitwise packing?") we found that
no SMT solver or WP tactic proves `(hi << 4) | lo == hi * 16 + lo`, which
is why VerKer changed the kernel code to `hi * 16 + lo`. We've now proved
the kernel's *original* bitwise code, unchanged: the bit fact is the
`nibbles` lemma, proved in Rocq through our realization of WP's bit
theories by computing all 256 cases. So an AI-written interactive proof
(plus the realization) removed the need for a code change, as the plan
hoped.

**Rocq stubs and `-wp-auto`.** WP tries Coq only on goals that reach it;
with `-wp-auto`, WP's tactics take a goal the solvers fail on before Coq
does, so `-wp-interactive update` created no Rocq stubs for those goals.
Workaround: create stubs for specific goals with `-wp-prover coq
-wp-interactive update -wp-prop NAME` (or `-wp-fct`/`-wp-bhv`). In the
final runs, goals with a Rocq script were checked by Coq as expected.

**How far are the tools from processing kernel source directly?** (David
asked; we decided not to test it now.) My assessment, mostly from
memory, not tested here:

- Preprocessing is the easy part: Kbuild can produce a preprocessed file
  (e.g., `make lib/hexdump.i`) with the kernel's real flags and config,
  or Frama-C can use a compilation database; ACSL comments need cpp's
  `-C` (or Frama-C doing the preprocessing). Specs can live in headers,
  as ours do; only loop annotations must be in the code.
- GCC extensions: Frama-C handles most of what the kernel uses; expect
  some breakage at the edges (newer attributes and builtins).
- Silently wrong semantics are the bigger worry: I believe Frama-C ignores
  `__attribute__((cleanup))` (used by `guard()`, `scoped_guard()`, and
  `__free()`), and the kernel isn't ISO C (`-fno-strict-overflow`,
  `-fno-strict-aliasing`).
- WP's memory model: `container_of`, `void *`/`char *` reinterpretation,
  unions, and type punning are common; I think this, not `asm`, is the
  biggest barrier.
- `asm`: needs a contract per helper (atomics, barriers, per-cpu); or use
  `asm-generic` versions where they exist, trusting they match.
- Concurrency (`READ_ONCE`, locks, RCU) is outside WP's sequential model,
  except as trusted contracts.
- Every callee needs a contract; contracts for core kernel APIs would be
  a large, reusable investment.
- Prior work: ISP RAS (VerKer, above) did this for library functions.

**Open review items** (from the review checklist): Frama-C's default
target machine is x86_64 (`char` signed), while the kernel builds with
`-funsigned-char` and we also care about arm64; the specs handle both
`char` signednesses and `long` is 64 bits on both, but passing
`-machdep` explicitly would record the target instead of defaulting.
WP's log also says some RTE guards are skipped (alignment, calls through
function pointers); neither applies to these functions. Our
realization's definitions of the bit operations haven't been reviewed by
anyone but the AI.

**Status of verification.** The last full `make fresh-check` passed at
commit bc72e66. Later commits changed checks and scripts (not proofs):
the unused-lemma archive, `proof-times.py`, `check-unmodified.sh`'s
stricter stripping, and `check_acsl_trust`. After those, `make memchr
toolcheck` passed and the new checks were tested directly on hex2bin and
int_sqrt's files, but hex2bin and int_sqrt weren't rerun in full. David
decided that's enough for now.

**Possible next steps** (none started):

- More functions, including some picked without regard to difficulty,
  to see how often this works; and a repeat of the experiment in a fresh
  AI session (specs and tools only, no notebook or proofs) to check
  repeatability, starting with the decomposition approach.
- An expert estimate (or published comparison) of the human time these
  proofs would take, for cost or speed claims.
- Reproducibility: generous timeouts for reruns, step limits
  (`-wp-steps`), saved tactic scripts (`tip` prover, `-wp-script`) or
  `@strategy` annotations, and an explicit `-machdep`.
- Try processing kernel source directly (`make lib/hexdump.i`).
- Upstream: update the realization for WP 34 before offering it; David
  decides whether to post the two issue drafts (in the outbox): the
  realization offer, and WP counting `Admitted` proofs as proved.

### 2026-12-05: experiment C, GregKH's `ihex_validate_fw()` challenge

Greg Kroah-Hartman pointed us at `include/linux/ihex.h`, said
`ihex_validate_fw()` (and what it calls) has a bug fixed in one of his
development trees, and asked whether proving it finds the bug. We
didn't look at his trees or the mailing lists. (I can't rule out that
the fix is in my training data, but I don't recall it.) Correction
(2026-12-05 21:00): my training data ends around June 2026, and the
fix was first posted 2026-09-02 (syzbot's small-image RFC, 2026-08-03),
so neither can be in my training data. The bug dates from 2019
(9fb4ab4d3dd6), but I don't recall any public report of it before the
fix. So the proof found it without help from memory; my first search
for Greg's fix (15:49) came after the proof had already failed.

Addendum (2026-12-08, from the Claude Code session transcript, whose
timestamps are UTC; EST is UTC-5). After pasting Greg's challenge,
David asked (2026-12-05 15:29:43 EST), verbatim:

> If you can, avoid reading the hint. Of course if it's in your
> training set that's not possible. So let's examine ihex_validate_fw()
> to see if we can derive its correct spec, then try to prove it; if
> that fails, see if you can identify why. I don't know if the bug is
> due to concurrency; if it is, then the tools we're using can't find
> it.

The key words are "derive its *correct* spec", i.e., what the code
should do, not a description of what it does. The AI's plan (15:33:47)
was "I'll write the intended spec, put the kernel code verbatim below
it, and let WP report which goals fail." The first two attempts
(15:29, 15:30) failed with an API connection error ("SSL certificate
has expired"), so work began at 15:32:08, and the AI reported the bug
at 15:38:04: about 6 minutes of working time. The "about 20 minutes"
below runs from the request to David's next request (15:49:08), which
asked to log time and look for Greg's fix.

Setup (`proofs/ihex/ihex.c`): the kernel code verbatim, plus stubs for
`be16_to_cpu` (trusted: byte swap on little-endian), `ALIGN` (the
kernel's macros), and `struct firmware`. Specs say what the functions
are *meant* to do: `ihex_binrec_size()` returns the 6-byte header size
plus the record's data length; `__ihex_next_binrec()` returns the next
4-byte-aligned record; `ihex_validate_fw()` returns 0 only if the image
is a chain of complete records (header *and* data inside the image)
ending with a zero-length record exactly at the end, and must not read
outside the image or loop forever, for any image. Two tool notes:
Frama-C needs `-machdep gcc_x86_64` to accept GNU C's `void *`
arithmetic, and we used WP's experimental `Bytes` memory model, since
the code reinterprets a byte buffer as a packed struct.

Result, in about 20 minutes of AI time and no human proof effort:

- WP couldn't prove `ihex_binrec_size()`: its goal reduces to
  `6 + len == to_uint16(6 + len)`. The function returns `uint16_t`, so
  for `len >= 65530` the size wraps to 0 to 5. With an added
  precondition `len <= 65529` it proves; with the return type widened to
  `unsigned int` (a scratch copy, not the kernel) it proves 8 of 8 with
  no extra precondition. So the failure is the bug, not prover weakness.
- Running the unmodified code under ASan (`,test.c`, not committed)
  confirms the effects. A 10-byte image whose first record has len
  `0xFFFB` passes validation (size wraps to 1, aligned to 4, so the
  "next record" is the zero-length one at the end), and a driver reading
  that record's data then overflows the buffer (heap-buffer-overflow
  read). With len `0xFFFA` the size wraps to 0, the loop never advances,
  and validation never returns (a hang).
- For images under 6 bytes, `fw->size - sizeof(*end)` underflows;
  that's undefined pointer arithmetic in C. With a real buffer the
  pointer wraps below `rec` and the function returns `-EINVAL`, but
  with `size == 0` and `data == NULL` (see below) `end` lands far above
  `rec`, so the loop reads `rec->len` through a NULL pointer. Our spec
  allows that input (its `\valid_read` precondition is empty when
  `size == 0`), so a full proof would have to flag it; I missed the NULL
  case when reasoning by hand.
- Not a concurrency bug: it's ordinary sequential integer truncation.
- Still open: one goal in `__ihex_next_binrec()`, that the kernel's
  `ALIGN` mask equals rounding up to a multiple of 4. That's true, and
  a bit fact like `nibbles` (a small Rocq lemma would do). We haven't
  yet written loop invariants for `ihex_validate_fw()` itself.

Then (15:49 to 15:51 EST, after the above) we looked for the fix Greg
meant. git.kernel.org and lore.kernel.org refuse us (HTTP 403), so we
couldn't read his development trees directly; we used a mailing-list
mirror (ratatoskr.run) and GitHub's API instead.

- "ihex: Fix 16 bit truncation in ihex_binrec_size()" by Vasileios
  Almpanis, 2026-09-02: exactly the bug we found (same cause, same
  65530 threshold, the same hang and accepted-bad-image effects; their
  reproducer hit a KASAN out-of-bounds read in the emi26 USB driver).
  Greg reviewed v1 (which returned `size_t`), questioned whether it was
  a real issue since it needs root and a fake firmware image, and asked
  for a fixed-width type; v2 returns `uint32_t`. Fixes 9fb4ab4d3dd6
  ("ihex: Simplify next record offset calculation", 2019).
- "[PATCH RFC] ihex: Fix integer underflow and out-of-bounds read",
  syzbot, 2026-08-03 (AI-assisted, no replies): the `size == 0`
  underflow and NULL dereference, fixed by rejecting images smaller
  than one record header. A related patch, "firmware_loader: Reject
  0-size firmware in batched requests" (2026-08-05, driver core, where
  Greg is a maintainer), stops the firmware loader from passing such
  an image in the first place.
- Neither ihex fix is in mainline yet (GitHub's history for
  `include/linux/ihex.h` ends in 2020), and we found no "applied to
  tree" notice, so we can't confirm which one Greg applied. Greg's
  engagement with the truncation patch suggests that's the one he
  meant; if so, our spec and proof attempt found it independently.

Sources: <https://ratatoskr.run/lkml/2026/09/17497201/t>,
<https://ratatoskr.run/lkml/2026/09/17498601>,
<https://ratatoskr.run/syzbot/2026/08/17356770>,
<https://ratatoskr.run/syzbot/2026/08/17369115>.

David then ran `,gregkh-ihex.sh` outside the VM (git.kernel.org refuses
the VM); it fetched Greg's `driver-core`, `usb`, and `char-misc` trees
since 2026-07-01. Result: the fix Greg meant is the truncation fix, the
same bug we found. Commit `a874e67c09c4f`, "ihex: Fix 16 bit truncation
in ihex_binrec_size()" (v2, by Vasileios Almpanis, committed by Greg on
2026-12-03), is on `usb-next` and `usb-testing`. It changes only the
return type of `ihex_binrec_size()` from `uint16_t` to `uint32_t`, the
same fix our scratch copy checked (`unsigned int`, 32 bits here), which
made WP prove that function's spec. (The other commits the script's log
listed were "grafted" shallow-fetch boundaries, not real changes.)

Neither the syzbot underflow RFC nor the firmware-loader 0-size patch
is in those trees, so the `size < 6` underflow (undefined behavior; a
NULL dereference when `size == 0` and `data == NULL`) appears to remain
in `ihex.h` itself.

### 2026-12-05 16:48 to 17:31: experiment C, Greg's *fixed* `ihex.h`

`proofs/ihex-fixed/ihex.c` holds the record functions from Greg's
usb-next `ihex.h` (commit `a874e67c09c4f`; only `ihex_binrec_size()`
changed, to return `uint32_t`), verbatim, with a spec of what they're
*meant* to do. `proofs/ihex/` keeps the original code where the
truncation bug was found.

**Intended spec**, from the header's comments ("Check that
ihex_next_binrec() won't take us off the end of the image"; "validate it
so that we can trust we won't run off the end while reading records")
and from all nine in-tree callers, which all walk records the same way:
start at `fw->data`, use the record (addr, len, data), then call
`ihex_next_binrec()`, which reads the next header and returns NULL if
its len is 0. So `ihex_validate_fw()` must terminate and stay inside
the image for any (non-empty) image, return 0 or `-EINVAL`, and return
0 only if (`checks`) there's a chain of complete records from offset 0
to a zero-length record exactly at the end, and (`callers_safe`) the
callers' walk stays inside the image. `ihex_next_binrec()` and the
helpers get matching contracts. We require `fw->size > 0`, since the
firmware loader is meant to guarantee it (`kernel_read_file()` rejects
empty files; syzbot found one fallback path that doesn't, with a
pending loader-side fix). No caller checks the size or the first record.

**A WP soundness bug.** WP's `Bytes` model treats `void *` arithmetic as
if `sizeof(void)` were 4 (the machdep says 1): for `void *p`, it proves
`(char *)(p + 1) == (char *)p + 4`, i.e., that adding 1 moves 4 bytes;
the `Typed` model is right. Draft
report: `frama-c-issue-3-bytes-void-arith.md`. It affects
`__ihex_next_binrec()` (`p + ALIGN(...)` on a `const void *`), so we
prove a copy made by `char-variant.sh`, which changes only that
declaration to `const char *` (the same meaning in GNU C) and checks
that nothing else differs. It doesn't affect the truncation finding.

**Results** (Bytes model, all OSS solvers plus `-wp-auto`, 30 s):

- 59 of 63 function goals proved: every goal of `ihex_binrec_size()`,
  `__ihex_next_binrec()`, and `ihex_next_binrec()`, and termination of
  `ihex_validate_fw()`. So Greg's fix is correct for the truncation bug,
  *assuming* two proof-aid lemmas (record length fits 16 bits;
  `ALIGN(x, 4)`'s mask is rounding up). Correction (18:40): I first
  wrote that these lemmas were proved too. They weren't: `-wp-fct`
  leaves lemmas out of a run, but WP still uses them as assumptions. A
  separate run (see the `ihex-fixed2` entry) shows SMT doesn't prove
  them. Correction (19:30): `align_mask` is true (proved in Rocq for
  `ihex-fixed2`), but `rec_len_range`, as stated about memory, is
  *false* in WP's Bytes model, so this run's results for the next-record
  functions rest on a false assumption. `ihex-fixed2` replaces it with a
  proved postcondition, and its code for those functions is identical,
  so I believe those results hold. (Rerun with the same fix at 20:06;
  see the end of the `ihex-fixed2` entry: they do.)
  `ihex_binrec_size()` doesn't use either lemma, so its result stands.
- With a scratch precondition `fw->size >= 6`, 31 of 32 goals of
  `ihex_validate_fw()` prove. So three of the four failures are images
  of 1 to 5 bytes: `&fw->data[fw->size - 6]` underflows. In practice the
  function then returns `-EINVAL`, but it's undefined behavior in C.
  (These runs predate adding `requires nonempty: fw->size > 0`; before
  it, the same goals also covered syzbot's `size == 0`, `data == NULL`
  NULL dereference. Sizes 1 to 5 still fail with it, so I expect the
  same counts, but we haven't rerun.)
- The last failure, `callers_safe`, is a real defect: a 6-byte image
  holding only the zero-length end marker passes validation, and every
  caller then uses that record and calls `ihex_next_binrec()` on it,
  which reads a header 8 bytes in, past the end. ASan on the fixed code
  (`,test.c`) confirms a heap-buffer-overflow read. No caller prevents
  it, and the file system accepts a 6-byte firmware file. Same threat
  model as Greg's fix (a crafted firmware file), but a much smaller read
  (2 bytes, 6 past the end).
- With `fw->size > 6` (which rules out that image), `callers_safe` still
  isn't proved automatically: it needs induction (the callers' walk
  follows the unique chain validation checked, and stops before the end
  marker), which SMT solvers don't do. By hand the argument is short, so
  I believe that image is the only remaining problem, but that's not yet
  machine-checked; a small Rocq lemma would do it.

Effort: about 45 minutes of AI time (including about 30 minutes waiting
on WP runs); David asked whether the spec or the code was wrong, which
led to checking what callers and the firmware loader guarantee.

### 2026-12-05 18:16 to 20:35: experiment C, the proposed fix (`ihex-fixed2`)

`proofs/ihex-fixed2/ihex.c` is Greg's usb-next code plus the fix we
proposed to him: one `if` statement (on two lines) at the start of
`ihex_validate_fw()`:

```c
	if (fw->size <= sizeof(*end))
		return -EINVAL;
```

A valid image of exactly 6 bytes can only be the lone end marker, so
this rejects both leftover problems (images of 1 to 5 bytes, and the
end-marker-only image). Before proposing it, we checked it with the ASan
harness (`proofs/ihex-fixed/,test.c` with a patched copy of the code):
it rejects the 6-byte end marker, a 3-byte image, and the empty
NULL-data image, and still accepts a normal image whose records then
walk cleanly. With the fix, the spec no longer needs `fw->size > 0`;
it holds for any image, even empty with NULL data. We also checked
whether to test `fw == NULL`: no, every caller guarantees `fw` is
non-NULL (`request_ihex_firmware()` calls it only after
`request_firmware()` succeeds; `ims-pcu` checks `!fw` first), and our
spec states that as a precondition.

**Spec restated for automation.** The intended meaning is the same as
in `ihex-fixed`, but the chain of records is now `off(d, k)`, the
offset of the k-th record (`off(0) = 0`, `off(k+1) = next_off(off(k))`),
instead of inductive predicates. A ghost counter `k` in the loop tracks
which record `rec` is, and loop invariants carry the facts callers need
(each earlier record is complete; offsets never decrease). That lets
SMT prove the callers' safety without induction, which it can't do.
`callers_safe` says: for each record j a caller visits (records 1 .. j
all have nonzero length), record j is complete and the next header is
inside the image. Proof aids: an assertion `k_fits` (the ghost counter
can't wrap) and four lemmas: `rec_len_range` (later replaced; see
below), `align_mask`, `off_succ` (one step along the chain), and
`chain_witness` (a witness for the `\exists` in `checks`; later
replaced by an assertion). The `void *` workaround (`char-variant.sh`)
applies here too.

**Results** (Bytes model, all OSS solvers plus `-wp-auto`, 30 s,
`-wp-smoke-tests`):

- First run: 92 of 94 function goals, including `callers_safe`; the
  two failures (the ghost counter's invariant, and the `\exists`) were
  proof-engineering gaps, fixed by `k_fits`, `off_succ`, and
  `chain_witness`.
- Second run: **95 of 95 function goals proved, smoke tests 24 of 24**
  (no contradictory preconditions or invariants). Qed 50, Alt-Ergo 41,
  Z3 4; slowest 2.7 s.
- Lemmas, run separately (`-wp-prop=@lemma`): only `off_succ` proves.
  `rec_len_range` (0 <= swab16(len) <= 65535), `align_mask` (the
  `ALIGN` mask is rounding up, for sizes up to 65541), and
  `chain_witness` (an `\exists` with an obvious witness) time out. I
  thought all three were true; `rec_len_range` turned out not to be
  (see below).

So, as of 18:45: with the proposed fix, every goal about the code is
proved, *conditional on three lemmas not yet machine-checked*. Next:
prove them.

**18:45 to 20:06: the lemmas.** David said he didn't care whether
proofs came from Rocq or SMT, or how many goals we added, as long as we
reach 100%.

- `rec_len_range` turned out to be *false* in WP's model. In the Bytes
  model, memory maps addresses to arbitrary integers, and only goals
  about code get a hypothesis (`bytes(mem)`) that each cell holds a
  byte; lemmas don't. So "every record's length read from memory is
  0 .. 65535" isn't provable, and assuming it was unsound (though true
  of real memory). Fix: a lemma about values instead, `swab16_range`
  (byte-swapping a 16-bit value gives a 16-bit value; SMT proves it),
  plus a new proved postcondition `len16: 0 <= rec_len(p) <= 65535` on
  `ihex_binrec_size()` and `__ihex_next_binrec()` (provable there,
  since `be16_to_cpu()` returns a `u16`). Without `rec_len_range`,
  several function goals stopped proving until we added `len16`;
  that's how we confirmed they had relied on it. Lesson: in the Bytes
  model, state lemmas about values, never about memory reads.
- `chain_witness`: a 6-line Rocq proof (the witness is the record count
  `k`; each conjunct is a hypothesis). First try failed because `lia`
  can't instantiate a `forall` conjunct; giving each conjunct explicitly
  fixed it. Checks in 0.4 s. (Later replaced by an assertion; see
  below.)
- `align_mask` (`(x + 3) & 0xFFFFFFFC == align4(x)` for 0 <= x <= 65541):
  WP's realization of `&` (`Z_bitwise` over bit lists) has no handy
  lemmas linking it to `mod`, so the Rocq proof checks all 65,542 cases
  by computation (`vm_compute` on a `forallb` over the range). First
  try failed: Rocq's `lia` can't handle a large `nat` literal (65542
  becomes `Nat.of_num_uint ...`), so we state the bound as
  `Z.to_nat 65542`. It's slow: about 3 minutes and 450 MB (174 s
  standalone; 2 min 38 s inside WP), so `prove.sh` raises WP's Rocq
  timeout to 600 s. An algebraic proof would check faster, but would
  take more effort to write; this one took two tries.
- `proofs/ihex-fixed2/prove.sh` now scripts the whole thing (memory
  watchdog, refuses ACSL `axiom`/`admit`, checks what each Rocq proof
  assumes, as for hex2bin). It needs two WP runs: one for the functions
  (with smoke tests, skipping the `kf_*` wrappers, which have no
  contracts and exist only as WP entry points), and one for the lemmas,
  because `-wp-skip-fct`, like `-wp-fct`, leaves lemmas out. I first
  ran everything in one WP run (18:50 to 19:15); that gave 102 of 111,
  where the failures were the wrappers' preconditions, the goals that
  had leaned on `rec_len_range`, and `chain_witness` (Rocq reported an
  "unrecognized prover answer" while Z3 ran out of memory; it proves
  alone, and under `prove.sh`'s memory limits).
- Functions run (19:18 to 19:26): **97 of 97 goals proved** (73 plus
  24 smoke tests, none contradictory); Qed 51, Alt-Ergo 46; slowest
  2.7 s; peak memory 1.4 GB. Both Rocq proofs pass the assumption
  check (`align_mask` is closed; `chain_witness` uses only WP's
  definition of `off`).
- Lemmas run, first try (19:26 to 19:36): 3 of 4. `align_mask` proved
  in Rocq (158 s), `off_succ` and `swab16_range` by Alt-Ergo, but
  `chain_witness` failed again with Rocq reporting "unrecognized prover
  answer" (Z3 ran out of memory on the same goal). Bisecting options on
  that one goal (19:36 to 19:43), it seemed to fail only with WP's
  tactics (`-wp-auto`) and the SMT solvers both on and the cache off,
  so I dropped `-wp-auto` from the lemma run; but the full rerun (19:44
  to 19:54) failed the same way. The same Rocq script always proves the
  lemma when it's run alone (0.4 s). I didn't find the root cause; I
  suspect an interaction in WP or Why3 after the long `align_mask` job
  or Z3's out-of-memory failure.
- So, instead of more debugging, I removed the need for the lemma
  (19:55): an assertion `witness: chain_to_end(fw->data, fw->size, k)`
  just before `return 0` names the witness (the ghost record count),
  so SMT proves both it and the `\exists` in `checks` directly
  (`ihex_validate_fw()`: 41 of 41). `chain_witness` and its Rocq script
  are gone. Fewer Rocq proofs is better anyway.
- **Final run, `prove.sh` (19:54 to 20:06): everything proved.**
  Functions: **98 of 98** (74 goals plus 24 smoke tests, none
  contradictory); Qed 51, Alt-Ergo 46, Z3 1; slowest 2.6 s; peak memory
  1.4 GB. Lemmas: **3 of 3** (`swab16_range` and `off_succ` by
  Alt-Ergo, `align_mask` in Rocq, 165 s). The assumption check passes
  (`align_mask` is closed under the global context, so it's not
  `Admitted`). Total about 12 minutes.

**Result.** With the proposed fix, `ihex_validate_fw()` and the
functions it calls meet the intended spec, with no unproved lemmas:
for any image (even empty with NULL data) it terminates without reading
outside the image, and returns 0 only if the image is a chain of
complete records ending in a zero-length record exactly at its end
(`checks`), and if the callers' walk (use each record, then call
`ihex_next_binrec()`) stays inside the image (`callers_safe`).

**Size of the spec versus the proof aids** (counted 2026-12-05 21:15,
`proofs/ihex-fixed2/ihex.c`; ACSL lines, not counting comment lines).
This matters because only the spec needs human review; the tools check
the proof aids, so a wrong proof aid can make a proof fail but can't
make a false claim pass.

| Part | ACSL lines | Contents |
|---|---|---|
| Helper definitions (spec) | 18 (+14 comment lines) | `swab16`, `rec_len`, `blen`, `align4`, `next_off`, `off`, `complete`, `chain_to_end`, `walk_safe` |
| Function contracts (spec) | 32 | `requires`/`assigns`/`ensures` for the four functions (`ihex_next_binrec()`'s two behaviors are 15 of these), plus 2 for the trusted `be16_to_cpu` stub |
| Proof aids (not spec) | 24 (+6 comment lines) | 3 lemmas (6), the two `len16` postconditions (2), ghost counter, loop invariants, loop assigns and variant (13), two assertions and the ghost `k++` (3) |

So the spec is about 50 lines for about 30 non-blank lines of kernel C,
and the proof aids about 24 more. The `len16` postconditions are
`ensures` clauses but count as proof aids: they were added only so
other goals could prove, and a spec reviewer can skip them. (One
caveat: the trusted `be16_to_cpu` stub's contract is assumed, not
proved, so a reviewer must check it too.) In the first draft of the
reply to Greg, I'd lumped all of this together as "about 100 lines"
(counting comments); David pointed out that proof aids aren't spec.

Lesson for future runs: `-wp-fct` and `-wp-skip-fct` silently leave
lemmas out while still assuming them, so any run using them needs a
companion `-wp-prop=@lemma` run before claiming 100%. And in the Bytes
model, state lemmas about values, not memory reads (a lemma about
memory can be false in the model even if it's true of real memory).

Effort for the lemma work (18:45 to 20:06): about 80 minutes of AI time,
mostly waiting on WP runs (each full run is about 10 minutes, and the
`align_mask` proof alone about 3). Human time: a few minutes of
direction from David.

**20:06 to 20:35: rerunning `ihex-fixed` (Greg's code, no fix) without
the false lemma.** David pointed out that proved function goals only
count if the lemmas they rely on are proved too. So `ihex-fixed` got the
same proof-aid changes (`swab16_range` instead of `rec_len_range`, the
`len16` postconditions, and the same `align_mask` Rocq script; the
generated goal is identical), and a `prove.sh` like `ihex-fixed2`'s,
documented to exit 1 because of the known defects. Results (20:06 to
20:24):

- Lemmas: **2 of 2** (`swab16_range` by Alt-Ergo, `align_mask` in Rocq,
  158 s; assumption check passes).
- Functions: 83 of 87 (63 goals plus 22 smoke tests, all smoke tests
  pass). Every goal of `ihex_binrec_size()`, `__ihex_next_binrec()`, and
  `ihex_next_binrec()` proves, so the truncation fix is now proved with
  no unproved lemmas. The four failures are all in `ihex_validate_fw()`:
  `checks`, `callers_safe`, a memory-access RTE goal, and the
  precondition of its `__ihex_next_binrec()` call.
- With a scratch precondition `fw->size >= 6`, 31 of 32 goals of
  `ihex_validate_fw()` prove, and only `callers_safe` fails, as before.
  So three failures are the 1-to-5-byte images and the fourth is the
  lone 6-byte end marker: the same two defects, with no new failure
  from dropping the false lemma.

Caveats for any claim that this is "fully proved": WP's `Bytes` memory
model is experimental (we found one soundness bug in it already); the
`void *` to `char *` change is mechanical but rests on GNU C semantics;
`be16_to_cpu` is a trusted stub (byte swap, little-endian); and the
spec restated with `off(k)` should get human review, since that's what
the proof means. `prove.sh` isn't in `make all`, since the
`align_mask` proof alone takes about 3 minutes.

### 2026-12-05 21:30: related work, verified zlib

The kernel includes a copy of zlib, so we asked whether anyone has
verified zlib. David asked me to look for a proof of zlib's C code (he
thought that unlikely) or a Lean implementation (slightly more
likely). I searched the web and read the primary sources (the
repositories' READMEs and one blog post), treating page contents as
data. Findings:

- **lean-zip** (<https://github.com/kim-em/lean-zip>; fork
  <https://github.com/ejgallego/lean-zip>). A pure-Lean 4 DEFLATE
  encoder and decoder supporting zlib (RFC 1950), gzip (RFC 1952), and
  raw DEFLATE (RFC 1951), Apache-2.0. It's a *reimplementation*, not
  zlib's C code. Main theorem `zlib_decompressSingle_compress`:
  decompressing `compress`'s output returns the original data for every
  input and level; underneath, `inflate (deflateRaw data level) = .ok
  data`. The README claims over 1,100 theorems in about 32k lines under
  `Zip/Spec/`, no `sorry`, and CI that rechecks proofs on every change;
  CRC-32 and Adler-32 implementations are also proved equal to their
  specs. It says: "both the implementation, and the verification, are
  written entirely by loosely supervised AIs" (agents opened PRs that
  couldn't merge unless the round-trip proof passed; history kept at
  tag `pre-split`). VeriLib describes it as autoformalized from zlib by a
  general-purpose AI. The trusted base is the Lean runtime plus four
  small C primitives (each with a pure-Lean reference body the proofs
  cover; "the C is trusted to match them"). System zlib is used only in
  a dev-only conformance package (via <https://github.com/kim-em/lean-zlib>,
  thin FFI bindings) for differential testing. Self-reported speed is
  competitive with miniz_oxide (e.g., level 6 on the 212 MB Silesia
  corpus: 4.57 s versus 5.77 s, smaller output) but behind C+SIMD
  libdeflate; decoding trails C decoders by about 1.45x. Limits it
  states: whole-buffer only (no streaming), compressed output isn't a
  stable API, more memory than miniz_oxide, levels above 10 act as 10,
  1 GiB default output bound. The README names the owner only as
  `kim-em`; I believe that's Kim Morrison (Lean FRO), but didn't
  verify it.
- **Independent fuzzing of lean-zip**: Kiran, "Lean proved this program
  was correct; then I found a bug", 2026-04-13
  (<https://kirancodes.me/posts/log-who-watches-the-watchers.html>).
  Fuzzing a copy with proofs and C bindings removed (about 105 million
  executions) found no memory errors in the proved code. It found a
  heap buffer overflow in the Lean runtime (`lean_alloc_sarray`: a size
  near the integer maximum wraps, triggered by a 156-byte crafted ZIP
  via `lean_io_prim_handle_read`; affects all Lean 4 versions then, fix
  pending), and an out-of-memory denial of service in the *unproved*
  ZIP archive parser (`readExact` in `Archive.lean` trusts the header's
  size field). Conclusion: "Verification works where it is applied."
  The same lesson as ours: proofs cover what the spec asks and nothing
  more, and the trusted base matters.
- **fvzlib** (<https://github.com/peterallenwebb/fvzlib>), the only
  effort I found on zlib's actual C code. Targets zlib 1.4 (tag `v1.4`,
  commit `99623ef7...`), x86-64 Linux, using VST in Rocq against
  CompCert Clight semantics (Rocq 9.2.0, CompCert 3.18, VST 2.17). Status
  dated 2026-12-02 (very new; 0 stars). Done: `adler32.c`, one of 15
  library files; its five functions are proved memory-safe and to
  return what the manual promises (`adler32_z` only after a patch), with
  cost bounds. Finding F0001: `adler32` with a NULL buffer and length 1
  reads through NULL, against the manual. Mutation testing: of 525
  mutants, 521 break a proof and 4 are explained. Not done: the other
  14 files; termination of the shipped code; other undefined behavior;
  the compiled library. Milestone 2 (an inflate reference model) has
  begun: a decoder proved to match a DEFLATE format relation from RFC
  1951, but nothing yet about `uncompr.c`. `inflate.c`, `infback.c`, and
  `inffast.c` use `goto`, which VST can't verify directly; the plan is a
  transformation with an unproved equivalence. No outside review yet.
- **Older or partial work.** Frama-C blog, "Formally verifying zlib"
  (2012-12-06, <https://www.frama-c.com/2012/12/06/Formally-verifying-zlib.html>):
  a plan to show zlib's decompressor resists malicious input (safety),
  not full correctness. Senjak and Hofmann (LMU Munich), an
  implementation of Deflate in Coq. Rust crates with partial Lean
  proofs: <https://github.com/conjectures-io/conjectures-deflate> (LZ77
  parsers proved in Lean; Huffman and framing only tested) and
  `dmytro-yemelianov/deflated` (a Lean model of decoding, no refinement
  proof to the Rust). I only read search summaries of these, not the
  sources.

So: I found no complete proof of zlib's C code. The best-known "Lean
proof of zlib" is lean-zip, which proves a Lean reimplementation, not
the kernel's C. For kernel
work, a proved model like lean-zip's could serve as the spec for
proving the C (as fvzlib plans with its own model). Search time: about
10 minutes.

### 2026-12-06 05:20: related work, a later find on zlib

While surveying tools for [`tool-alternatives.md`](formal-methods-tools.md),
a web search for Lean-based C verifiers turned up a zlib C proof I
missed on 2026-12-05. (David had already told Greg that fvzlib was the
only effort on zlib's C code we'd found, which was true then.) I read
the blog post and checked the repositories' metadata with `gh`:

- **Certora, "Formally Verifying zlib Memory Safety with Lean"**, by
  Pamina Georgiou and Emanuele Civini, 2026-09-10
  (<https://www.certora.com/blog/formally-verifying-zlib-memory-safety-with-lean>).
  - Target: `inflate_table()` in zlib's `inftrees.c` (266 lines), at
    zlib commit `e3dc0a85` (2026-06-01, README says zlib 1.3.2), in
    <https://github.com/Certora/zlib-inflate-table-fv>.
  - Proved: memory safety, termination, frame preservation, and no I/O,
    under five caller preconditions. One of them, A5, was an unwritten
    contract the proof surfaced. The caller (`inflate.c`) isn't proved
    to meet them.
  - Not proved: functional correctness. The post says "We cannot infer
    from the proof that the decoding tables are correct".
  - Tool: CLean (<https://github.com/Certora/clean>), a fork of
    CompCert whose `clightgen` emits Lean 4 instead of Rocq, plus a
    Lean port of CompCert's Clight semantics and a separation logic.
    The port was checked against CompCert by differential testing
    (which caught three bugs); it isn't connected to CompCert's Rocq
    proofs. Its LICENSE is CompCert's (non-commercial, with some files
    dual-licensed LGPL), so it's not fully OSS.
  - Effort: about two weeks. LLMs wrote almost all of about 20,000
    lines of proof; humans reviewed the theorem, assumptions, and main
    memory-safety proof. The seven loops needed invariants (the main
    one has 32 clauses) and the sort loop a separate model of about
    1,600 lines.
- **Kernel relevance.** The kernel's version is
  `zlib_inflate_table()` in `lib/zlib_inflate/inftrees.c` (315 lines,
  copyright 1995-2005, based on zlib 1.2.3), so the proof doesn't
  apply directly, though the function is a close relative. It's
  another data point that AI-written proofs of real C are now
  practical, at a cost of weeks for one hard function.

So the corrected summary: no complete proof of zlib's C code exists;
partial ones are fvzlib (`adler32.c`, VST/Rocq, memory safety and the
results the manual promises) and Certora's (`inflate_table()`, Lean,
memory safety and termination only). Search and checking time: about
5 minutes.

### 2026-12-06 05:40 to 06:05: proof certificates for `hex2bin()`

David asked about tool bugs, caching proof results, and certificate
sizes, for [`tool-alternatives.md`](formal-methods-tools.md). To get real
sizes rather than only published ones, I generated and checked solver
certificates for our own goals (in the scratch directory `,cert/`):

1. Ran WP on a copy of `proofs/hex2bin/hex2bin.c` with only cvc5 and Z3
   (no tactics or Rocq), keeping the SMT-LIB files Why3 sends:
   `TMPDIR=$PWD/tmp frama-c -cpp-extra-args=-I. hex2bin.c -wp -wp-rte
   -wp-prover cvc5,z3 -wp-cache none -wp-timeout 10
   -wp-why3-opt=--debug=call_prover`. Result: 75 of 81 goals (48 by WP's
   own simplifier), as expected without our tactics; 47 `.smt2` files.
2. cvc5 1.3.2 alone proved (`unsat`) 33 of those files.
3. For each, wrote certificates: CPC (`cvc5 --dump-proofs
   --dag-thresh=0`), Alethe (`--proof-format-mode=alethe
   --proof-granularity=dsl-rewrite`), LFSC (`--proof-format-mode=lfsc`),
   and Z3 4.13.3 legacy proofs (`z3 proof=true` with `(get-proof)`).
4. Checked the CPC certificates with Ethos, the checker version cvc5
   1.3.2 pins (0.2.2, per cvc5's `contrib/get-ethos-checker`; 0.2.5
   didn't match). This VM is aarch64, so it needs the `linux-arm64`
   release binary. Following that script, each file gets
   `(include ".../proofs/eo/cpc/Cpc.eo")` and `CpcExpert.eo` from the
   cvc5 1.3.2 source, then cvc5's output minus its first two lines and
   last line. Two snags: cvc5's default let-sharing produced `let` that
   Ethos rejected ("Could not find symbol let"), fixed by
   `--dag-thresh=0`; and Why3's `(get-info :reason-unknown)` makes cvc5
   print an `(error ...)` line that must be removed.

Results (details in the "Our measurements" section of
`tool-alternatives.md`): all 33 CPC certificates had no trust steps and
Ethos said `correct` for each (1.6 s total); they total 4.3 MB (0.8 MB
gzipped), a median 1.7 times the goal file. Alethe failed for 27 of 33
goals ("contains operator DUMMY_SKOLEM") and the other 6 had unchecked
`hole` steps; LFSC certificates all had trusted steps; Z3 gave proofs
for 31 of 33 (not checked). Lesson: with cvc5 and Ethos, complete,
independently checked certificates for our WP goals are already cheap.
We don't yet use them in `prove.sh`; that would be a natural next step.

Also measured: the `ihex-fixed2` WP result cache (from runs before we
set `-wp-cache none`) has 147 entries totaling 9.3 KB of JSON. It's
untracked in git (`proofs/ihex-fixed2/wp-session/cache/`), which I
think is right for a derived artifact.

Time: about 25 minutes, including web research for the document.

### 2026-12-06: maturity assessment of the surveyed tools

Added a "Maturity" section to [`tool-alternatives.md`](formal-methods-tools.md):
my judgment of which tools are most amenable to real-world use with
occasional fixes (Frama-C and CBMC for C; the proof assistants), which are
promising (Verus, Kani, Creusot, Aeneas, ESBMC, CPAchecker/Klever,
VeriFast), which are research tools, and which are inactive (AstraVer,
MIRAI, lean4checker, the LFSC checker; IKOS is slow). Activity numbers
come from the GitHub API on 2026-12-06. Two findings worth noting: AstraVer,
which ISP RAS used for the kernel proofs, is now unmaintained (VerKer's
2026-09-14 PR calls it that when moving to stock WP); and "Verifying
Verified Code" (arXiv 2107.00723) reports that rerunning AWS's CBMC proofs
with other tools found a bug that led AWS to review all its CBMC proofs,
a concrete case for cross-checking with a second tool.

### 2026-12-06 06:35: source check and reorganization of `tool-alternatives.md`

Checked every non-trivial claim in [`tool-alternatives.md`](formal-methods-tools.md)
against its cited source (papers read in full where available), then
reorganized it: a summary up front, and tools grouped by technique within
each language, each with the same template (links and status, what it
does, pros, cons, kernel use). Corrections:

- **Correction to the previous entry:** "Verifying Verified Code" found no
  new bugs in the AWS code. It found errors in the *specifications* (e.g.,
  how `malloc` was modeled), and reporting them triggered AWS's review of
  its CBMC proofs.
- The tnum paper's new multiplication is upstream since Linux 6.18, and
  its Rocq proofs cover a modified C implementation; the
  OpenSourceVerif repository proves Rocq models, not the C itself.
- SMTCoq checks ZChaff, veriT, and CVC4 witnesses; I'd wrongly implied
  cvc5 Alethe and DRAT support.
- Polyspace Code Prover is C/C++ only. Ultimate Automizer's six SV-COMP
  overall wins come from its site.
- Removed unverified claims: Mathlib build time and size, LeanCP, and a
  Zenodo artifact I couldn't confirm.
- Added the 2025 TOPLAS race-verification study (most sound race
  verifiers produced no result on real-world C, and some were unsound),
  the RCU/CBMC costs and simplifications, and the Creusot soundness
  caveat from its CPP 2026 paper.

### 2026-12-06 09:20 to 09:45: more sources for `tool-alternatives.md`

David downloaded the papers I couldn't (ACM, IEEE, and Springer) and pages
that block scripts; I fetched the open ones. None are committed. Read in
full and folded in, each with a link:

- Lawall et al., SAS 2024: the best evidence on *maintaining* kernel
  proofs. Small code changes needed minutes of spec work, algorithmic
  changes months; they found a bug (fixed in v6.8); Alt-Ergo 2.5.3 was
  the only solver to prove every goal, which bears on our license choice.
  Their attempts with VeriFast (parse errors, quickly fixed) and CN (not
  mature enough) are noted too.
- Goblint ASE 2016: 26 Linux 4.0 character drivers; about 5% of locations
  flagged; the environment (which threads can run in parallel) is the
  limiting factor.
- Chudnov et al., CAV 2018 (s2n): added SAW, which the survey had missed;
  it's bounded, and s2n needed three manual proof updates in a year.
- Confirmed and extended the semantic fusion (solver bugs), iCoq, Boogie
  caching, veriT reconstruction, VerKer, FSF license, and Polyspace
  claims.

Still unread: the 2025 `select_idle_core()` paper on HAL, RefinedC's
license, and the ISP RAS forge pages (bot checks). `,fetch-blocked.sh`
tries them; otherwise they need a browser.

### 2026-12-06 09:58 to 10:01: remaining sources for `tool-alternatives.md`

David got the pages that block scripts; `,sources/,url-map.tsv` maps
each local file to its real URL. Folded in, with links:

- Lawall, Nishimura, and Lozi, OLIVIERFEST '25 (`select_idle_core()`):
  about one month of work; an earlier attempt got stuck when a loop
  also modified a mask; proof time grew from 28 s to almost 16 minutes
  as the iterator code changed; they found a 2009 ia64 off-by-one in a
  `cpumask_next()` call; and they conclude that a proof of any kernel
  snapshot is quickly out of date.
- Klever's forge page: more than 50% coverage for drivers, false alarm
  rates from 0% to 80% depending on the requirement, and Klever 4.0,
  about two years old, is the latest release.
- RefinedC's LICENSE confirms BSD, and AstraVer's forge page shows no
  dates.

### 2026-12-06 10:05 to 10:12: RustBelt and code-focused surveys

Moved Kulik et al. to a new "Broader background" section; it surveys
security formal methods generally (protocols, hardware), not code
verification tools. Added, each read in full and cited with links:

- RustBelt (POPL 2018), its relaxed-memory extension (POPL 2020, which
  found a data race in `Arc`), and RustHornBelt (PLDI 2022, the
  soundness basis for Creusot's method, with a stated gap to Creusot
  itself).
- Surveys: Hähnle and Huisman (2019); Huang et al. on deployed verified
  systems (re-verification is much cheaper than first verification;
  Ironclad found a verifier bug); Brugger, Denis, and Müller's 2025
  interviews (proof maintenance and instability are major barriers;
  practitioners prefer "frozen" code); Corten's Rust tool comparison
  table; the itp-c-lab C comparison; and the Rust standard library
  effort's own paper (11,970 verified Kani harnesses; manual contracts
  plateaued).
- Infer (MIT, active), which the survey had missed, and the Contiki
  linked-list data point (about 1,700 lines of ACSL for 176 lines of C),
  which matters for kernel code full of lists.

A web search summary claimed arXiv 2410.14835 benchmarks Frama-C,
VeriFast, and RefinedC; the current version doesn't, so I didn't cite it
as a comparison.

### 2026-12-06 10:13 to 10:16: &Atlas and Lean proof validation

Added &Atlas (&Truth's map of an AI-and-Lean campaign proving memory
safety and no undefined behavior across open source C) to
`tool-alternatives.md`. The engine is proprietary and no specs or proofs
are public yet, so I used the press release, Barrett's blog post, the
site's public data, and its JavaScript. As of today it lists 9,298
verified functions out of 5.5 million, and 0 for the Linux kernel and
curl. Lessons: narrow properties scale, work bottom-up over the call
graph, prefer separation logic for memory, and check AI-written proofs
independently.

That led to two additions on trust: 2026 Lean kernel soundness bugs
(4.32.1, 4.32.2, and 4.33.1, one also fooling the independent nanoda
checker) plus Trail of Bits' `native_decide` "proof" of Fermat's Last
Theorem; and Lean's own validation guidance, which treats unreviewed
AI-generated proofs as potentially malicious and recommends
`lake comparator --paranoid` with several independent kernels. That
guidance is worth adapting to our Rocq proofs.

### 2026-12-06 10:17 to 10:24: tool bugs, and the &Atlas lock-in risk

Added an &Atlas lesson: even if &Truth publishes its proofs, its proof
engine is proprietary, so a project may not be able to re-prove changed
code without it.

Rewrote the "Tool bugs" section of `tool-alternatives.md` as "Tool bugs
and how to counter them". It now says plainly that proof tools have
bugs, explains why they're still worth using, and gives countermeasures
with examples. New sources: Pollack's "How to Believe a Machine-Checked
Proof"; Rocq's critical-bugs list (109 entries, 15 crediting AI tools;
about a third didn't affect `rocqchk`); Fonseca et al. (EuroSys 2017:
IronFleet's build tool and Dafny could report false programs as
verified, but no bugs were found in the verified protocols); Csmith
(PLDI 2011: no wrong-code bugs found in CompCert's verified parts); and
Metamath's CI, which runs six independent verifiers.

Two gaps in our own setup turned up. `install.sh` checks that each prover
proves a true goal, but not that a false goal fails. And we don't yet run
`Print Assumptions` or `rocqchk` routinely on our Rocq proofs.

### 2026-12-06 10:25 to 10:28: reorganizing tool-alternatives.md

Reorganized `tool-alternatives.md` for clarity, moving text rather than
rewriting it (the set of URLs and bold-labeled items is unchanged):

- Split "Trusting and reusing proofs" into "Trusting proofs" (tool bugs,
  certificates, our measurements, sizes) and "Maintaining proofs"
  (kinds of records, caches, sessions, hints, build files, proofs and
  the repository).
- Moved &Atlas into a new "Large-scale efforts" section, with a pointer
  from the C proof-assistant list.
- Renamed "Documents comparing tools" to "Related documents" and grouped
  it into hands-on comparisons, competitions and shared challenges,
  surveys and comparison tables, experience reports, and broader
  background (Kulik).
- Moved "How this was checked" to an "About this document" section at
  the end.

Frama-C's kernel evidence was already a labeled "Kernel uses" group, so
I left it alone.

### 2026-12-06 10:28 to 11:03: making tool-alternatives.md more general

Per David's request, made `tool-alternatives.md` less centered on this
repository's tool choice. The intro now says "we" and "our" mean this
repository's experiments, which it reports where relevant without
treating them as a reason to prefer those tools. Phrases like "our
core", "shares our back end", and "not one of our provers" now describe
the tools neutrally (e.g., "shares Frama-C/WP's Why3 back end"). I also
added a one- or two-sentence introduction to each category and grouping
section, for readers new to formal methods. Individual tool entries
already open with a "What it does" bullet, so I didn't add leads to them.

### 2026-12-06 11:09 to 11:17: more kinds of automatic provers

David pointed out that "Back ends" listed only SMT solvers as automatic
provers. Added "Automated theorem provers" (Vampire, E, Zipperposition,
and the others Why3 can call, plus Isabelle's Sledgehammer, which
reconstructs ATP proofs so its kernel checks them) and "SAT, Horn-clause,
and specialized solvers" (CaDiCaL and Kissat via Kani/CBMC; Spacer,
Eldarica, and Golem for invariant inference; Gappa for floating point).
Also renamed "Proof assistants" to "Interactive proof assistants", at
David's suggestion, to stress that they're for creating proofs
interactively, and grouped the back ends by kind in the intro.

### 2026-12-06 11:18 to 11:19: correcting the ATP introduction

David caught that the new "Automated theorem provers" introduction
implied ATPs can't do arithmetic (Gappa is an automatic prover for
arithmetic) and said "first-order" before admitting exceptions. Rewrote
it: "ATP" broadly covers any automatic prover; the section covers those
whose core strength is quantified reasoning in a general logic
(typically first-order), many of which also handle theories. Vampire's
site says it reasons with arithmetic, arrays, and datatypes and accepts
SMT-LIB input.

### 2026-12-06 11:20 to 11:21: ATPs aren't a superset of SMT solvers

David objected that calling SMT solvers a kind of ATP is confusing,
since SMT solvers decide satisfiability. Rewrote both introductions: ATPs
search for proofs in a general logic and are strongest with quantifiers;
SMT solvers use theory decision procedures and prove a goal by showing
its negation unsatisfiable. I noted that many ATPs also work by
refutation, and that usage varies (Sledgehammer separates the two; Why3's
configuration labels all 80 of its automatic-prover entries "ATP").

### 2026-12-06 11:22 to 11:24: plainer ATP and SMT introductions

Rewrote the "Automated theorem provers" and "SMT solvers" introductions
for programmers without a formal methods background: plain descriptions
of what each is good at, a separate, clearly labeled paragraph on the
terminology split (Why3 calls every automatic prover an "ATP";
Sledgehammer separates ATPs and SMT solvers), and the practical upshot.

### 2026-12-06 11:25: moving &Atlas next to closed source tools

Moved "Large-scale efforts" (&Atlas) to just after "Closed source tools",
since in both cases we can't see the details, and said so in its
introduction.

### 2026-12-06 11:26 to 11:29: formal terms, explained in place

Per David's guidance (use the formal terms, but explain them as you go),
revised the ATP and SMT introductions to name and explain satisfiability,
theories, decision procedures, bit vectors, unsatisfiable,
counterexample, axioms, conjecture, quantifiers, first-order and
higher-order logic (Zipperposition's README confirms higher-order
support), and refutation. Did the same for the C model checker
(state space, bounded, abstraction), abstract interpreter (abstract
domains, sound, false alarms), symbolic execution (symbolic inputs, path
conditions), and proof-assistant (kernel) introductions.

### 2026-12-06 11:30 to 11:32: explaining formal terms on first use

Went through `tool-alternatives.md` for the less obvious formal terms and
added a brief explanation where each first appears, keeping the term
itself: e.g., specifications, loop invariants, contracts, sound and
unsound, soundness bugs, proof certificates and scripts, preconditions
and postconditions, semantics, trusted base, k-induction, loop
contracts, false alarms, RCU, weak memory model, Iris, stubs, LLVM IR,
ACSL, separation logic, aliasing, lemma functions, ownership, unwinding,
MIR, WhyML, Pearlite, ghost code, axioms, extraction, harnesses, unsat
cores, `Admitted`, vacuous proofs, tactics, and SMT-LIB. Rewrapped the
affected paragraphs; the number of list items is unchanged.

### 2026-12-06 11:33 to 11:37: design-level tools

Added a "Design-level tools" section to `tool-alternatives.md`: TLA+
(MIT; TLC and TLAPS; AWS's CACM 2015 experience, including its stated
limit that nothing checks code against the spec), SPIN (BSD-3-Clause;
embedded `c_code` and the old, unlicensed Modex extractor; McKenney's
2007 LWN article on verifying QRCU with Promela), and the Linux kernel
memory model with herd7 (in-tree; litmus tests in a small C fragment;
its documented limits, starting with compiler optimizations). Linked it
from the Summary's concurrency bullet and the concurrency paragraph.

### 2026-12-06 11:38 to 11:51: weak-memory checkers, machine-code proofs, more tools

Added to `tool-alternatives.md`, checking each claim against its source:

- GenMC and Dartagnan, under C model checkers. Correction to what I told
  David from memory: GenMC removed its experimental kernel memory model
  support in v0.10.0 (2023). The kernel result is Dartagnan's: Paolillo
  et al. found qspinlock incorrect under LKMM (but correct under ARMv8
  and Power), with Dartagnan unable to handle its mixed-size accesses.
- P, Alloy, Apalache, and Quint in the design-level section.
- A "Proving compiled code" section, prompted by David's question about
  Signal: DeepMind's AArch64 proofs of libsignal (Lean; compiler not
  trusted), Anthropic and Theorem's RISC-V proofs of 123 OSS-Fuzz
  libraries and x86 proof of the kernel's zlib (Rocq), Kaashoek and
  Zeldovich's xv6-on-RISC-V proof (Iris, Lean), seL4's translation
  validation, s2n-bignum (HOL Light), and ACL2's x86 model.
- A "Generating verified code" section: the kernel already ships
  machine-generated, formally verified Curve25519 code from HACL\* and
  fiat-crypto, though tweaked for the kernel.
- UPPAAL, nuXmv, and FDR under closed source tools, and an "Other tools,
  briefly" section (ACL2, PVS, Event-B/Rodin, mCRL2, Ivy).

I couldn't fetch the 2025 CACM P article or a 2025 LKML thread about
qspinlock and mixed-size accesses (bot blocks), so neither is used for
any claim.

### 2026-12-06 11:52 to 11:56: working around blocked fetches

The CACM article on P at AWS was available from the Internet Archive
(snapshot 2026-12-03), so I read it there and used it: AWS adopted P
because engineers struggled with TLA+'s mathematical notation; P was used
for S3's move to strong consistency; PObserve checks production logs
against P specs; HOL Light proved RSA optimizations for Graviton 2; and
Firecracker used Kani. The LKML qspinlock thread is behind Anubis on
both lkml.org and lore.kernel.org, with no archived copy, so it still
needs a human with a browser.

### 2026-12-06 11:56: keeping source copies

At David's request, moved the downloaded copies of cited sources from
`,sources/` (temporary by our comma convention) to `sources/`, so we can
recheck claims later without working around bot blocks again. The map
from each URL to its local file is now `sources/url-map.tsv`. The
directory is git-ignored for now, since several files are paywalled
papers we may read but not redistribute.

### 2026-12-06 11:57 to 11:59: the qspinlock mixed-size thread

David downloaded the lore.kernel.org thread (as an mbox of search
results) into `sources/`. It confirms the story: in June 2025 Thomas Haas
reported that Dartagnan, extended for mixed-size accesses, found
liveness, synchronization, and mutual-exclusion problems in qspinlock
under Arm's model; Will Deacon suggested tightening Arm's model; Arm did
(herdtools7 commit 2b7921a, 2025-11-06, citing Linux kernel feedback);
and in December 2025 Haas reported Dartagnan no longer finds violations,
"No patches needed". Added this to the Dartagnan entry, citing lore
links by Message-ID.

### 2026-12-06 12:00 to 12:10: leads from David's formal methods lecture

David downloaded his 2023 lecture "Formal Methods (with an emphasis on
tools you can freely use & improve on)" into `sources/`. LibreOffice
crashed converting the `.ppt`, so I extracted its text with a small
olefile script (`,scripts/ppt2txt.py`). I cited the lecture under
"Broader background" and followed the leads relevant to choosing tools,
saving each source in `sources/background/`:

- Rushby's 1993 levels of rigor (0 to 3; the PDF link in the lecture is
  dead, but SRI still serves the PostScript), now a short "how much
  rigor, and where" paragraph in "What kind of tool is it?". The
  lecture's own Level 0 to 2 grouping is a different scheme, so I cited
  Rushby only for his.
- The empty-set (vacuous "for all") specification trap, citing David's
  allsome essay, under "Have someone review the specs".
- Open proofs (openproofs.org) and Biere's LIMMAT/NANOSAT lesson that
  important details "can only be extracted from source code", as the
  reason for preferring OSS tools, in "Closed source tools".
- SPARK, at David's suggestion, under "Other tools, briefly": it's Ada,
  but GNATprove sits on Why3 with the same solvers, and AdaCore and
  Thales's Stone to Platinum adoption levels are a reusable way to set
  per-module goals.
- NISTIR 8151 and Wiedijk's "Seventeen Provers of the World" under
  "Broader background".

I skipped leads that are dated or off-topic here: MOPS (its 2005
Linux distribution study is interesting, but the tool is inactive),
Prover9, Satallax, Mizar, hs-to-coq, and the proprietary CodeHawk and
CodeSonar.

While adding this entry, I found that the times on the previous 13
entries (from "making tool-alternatives.md more general" on) had
drifted up to an hour ahead of the clock. I corrected them to match
the commit times.

### 2026-12-06 12:14 to 12:45: CodeHawk, and bug finders out of scope

David asked whether CodeHawk and CodeSonar belong under closed source
tools. Neither does. CodeHawk, which his 2023 lecture listed as
proprietary, is now MIT-licensed on GitHub
(`static-analysis-engineering/codehawk` and `CodeHawk-C`), so I added it
as a C abstract interpreter. It parses with goblint-cil (most GNU C
extensions) and gives inline assembly outputs opaque values; I found no
kernel use. Its community is small: one developer wrote nearly all
recent commits, though an Aarno Labs paper (PTSan, 2026) uses it as
"our abstract-interpretation framework". Kestrel's 2015 slides report
discharging only about 30 to 40% of memory-safety obligations on six
open source programs; I found nothing newer.

CodeSonar is a commercial bug finder, which led to David's broader
point: this document is about proof. The intro now says so, citing
Rushby's 2009 slides that bug-finding vendors "give up soundness" (he
names Coverity and CodeSonar among others), notes OSS bug finders make
the same trade, and points readers wanting bug finders to the OWASP,
NIST, and analysis-tools.dev lists.

### 2026-12-06 12:45 to 15:12: local sources, claim re-check (partial), zlib, Alt-Ergo

David asked that every cited URL have a local copy, so re-checking
claims doesn't depend on the network. All 311 external URLs in
tool-alternatives.md now map to files under `sources/` (git-ignored,
since some papers aren't ours to share; the document never links into
it). ACM and IEEE DOIs that block scripts map to the open copies we
already cite; I deleted bot-check pages instead of scripting around them.

With sources local, I've re-checked claims from the top through the
back ends so far, adding short quotes and section or table numbers so
anyone can re-verify. Real errors I fixed include: Prusti's last full
release date, Aeneas's release count, VerKer's proved-function count
(35, not 36), "Should We Balance?" timeouts and wording, Goblint
statistics, the Contiki attribution, VeriFast "USB", Dartagnan's "up to
16 hours", Verus's README (it plans to *expand* its Rust subset, not
avoid full support), the Binder "extraction" stage (I think it's
Charon's, not Aeneas's, since Aeneas rejects unions), Kani's share of
the Rust std challenge (unsourced; replaced with the paper's own
words), RefinedRust's license (couldn't confirm; now says so), Vampire's
license ("(modified) BSD 3-Clause"), and the Crux-MIR quote (from the
crux-mir README, not crucible's).

Greg asked about proofs of zlib. I added a section separating proofs
about zlib's C source (fvzlib's `adler32.c`, Certora's
`inflate_table()`, &Atlas's unverifiable claim), about compiled zlib
(Anthropic's kernel zlib on x86, Theorem's 13 OSS-Fuzz zlib entry
points on RISC-V), and about separate implementations (lean-zip,
Senjak and Hofmann's Coq Deflate), plus the 2016 tis-interpreter audit
as not a proof. No one has publicly proved functional correctness of
all of zlib's C code.

David asked whether free Alt-Ergo is maintained. Only as delayed
re-releases: `v2.4.3-free` came out 2026-02-05, nearly three years
after 2.4.3, while the non-free line is at 2.6.5. I found no maintained
community fork.

### 2026-12-06 15:12 to 15:19: claim re-check finished

I finished re-checking tool-alternatives.md against the local sources,
from the proof assistants through the end. More errors fixed: TLA+
v1.8.0 is a prerelease (last full release 2024-08-05); the kernel's
`tools/memory-model/litmus-tests/` has 35 tests, not 36; the
"small fragment of the full C language" quote is from
`litmus-tests.txt`, not the README; Metamath's CI runs five verifiers,
not six (no Python job); the cvc5 docs don't say CI forbids trust steps
in safe builds (replaced with what they do say about Logos); Yin-Yang's
page date (2022-12-12 per its HTTP header); a SAT certificate citation
that a sed edit of mine had broken (now Table 1); nuXmv's and FDR's
license quotes and where they're from; Ivy's quote is its GitHub
description; and "several interviewees" expecting AI is 8 of 29. I could
now source Kani's share of the Rust std challenge: the README table
lists Kani for 7 of 10 resolved challenges. "About this document" now
mentions the local source copies.

### 2026-12-06 15:20 to 15:25: intro reordering

David noted that the document didn't define "formal methods" until
"What kind of tool is it?", and that the intro spent too long on bug
finders, which aren't its focus. The intro now opens with a short
definition, backed by Rushby's 1993 report ("analyzed in their
totality, rather than merely sampled as by testing"). The bug-finder
discussion is now one short paragraph in the intro that links to a new
"Bug finders" section near the end, which holds the Rushby 2009 and
cppcheck quotes and the lists of bug finders.

### 2026-12-06 15:26 to 15:40: HOL4, HOL Light, and F\* entries

David asked why HOL4 and F\* had no links. They'd only been mentioned in
passing (as Aeneas, hax, and HACL\* back ends). I added short entries
under interactive proof assistants for HOL4 and HOL Light (HOL Light is
what s2n-bignum uses) and for F\*, with license, release, and quoted
descriptions from local copies, and linked the earlier mentions to them.

### 2026-12-06 15:41 to 15:55: CBMC loop contracts

David asked whether CBMC supports written loop invariants; if so,
"bounded" doesn't distinguish it, since every tool here needs
invariants for unbounded proofs. It does: CBMC's loop contracts
(invariant, assigns, and decreases clauses) give unbounded proofs, and
mlkem-native uses them. What does distinguish it is that bounded
checking is the default and the common practice: a 2026 study of 2,005
CBMC and Kani artifacts in 24 projects found loop invariants in only
three projects. I reworded the maturity bullet and the CBMC entry to
say that, with quotes.

### 2026-12-06 15:56 to 16:05: CBMC loop contracts, hands-on

David asked whether installed CBMC includes unbounded loop support,
whether it's weaker, and whether enabling it turns off CBMC's other
checks. I downloaded the official CBMC 6.11.0 arm64 `.deb`, extracted it
(no install, no sudo), and ran it on small test files in a scratch
directory (since deleted).

- The package includes `goto-cc` and `goto-instrument`, and
  `goto-instrument --help` lists `--apply-loop-contracts`, `--dfcc`, and
  two options marked unsound (`--disable-loop-contracts-side-effect-check`
  and `--dfcc-simple-invalid-pointer-model`), both opt-in.
- A loop zeroing `buf[i]` for `i < n` with `n` up to 10^9, with
  `__CPROVER_assigns(i, __CPROVER_object_whole(buf))`,
  `__CPROVER_loop_invariant(i <= n)`, and `__CPROVER_decreases(n - i)`,
  verified in 0.08 s with `--pointer-check --bounds-check`. Plain `cbmc`
  without contracts hadn't finished after 20 s. Changing `buf[i]` to
  `buf[i+1]` gave assignability and out-of-bounds failures; a wrong
  invariant (`i < 5`) gave "Check that loop invariant is preserved:
  FAILURE".
- A loop with invariant `0 <= i && i <= n && s == i` proved the
  assertion `s == n` after the loop, and `--signed-overflow-check` still
  caught `s * 70000` overflowing inside the loop, which only happens
  after 30,678 iterations. So enabling loop contracts kept the usual
  checks and added invariant, decreases, and assigns checks.
- I tried the example from open issue #7208 (an assigns clause
  `a[i]` that doesn't summarize all the loop's writes). Both the default
  and `--dfcc` modes reported the write as not assignable, so the run
  failed. Under `--dfcc`, though, a false assertion after the loop was
  reported as SUCCESS; the overall result was still a failure.

Conclusion: unbounded proof is a supported, opt-in mode of the standard
release, with an extra `goto-instrument` step. It doesn't disable the
other checks. It's younger and rougher than WP's loop invariant
support. I updated the CBMC entry and recorded the package contents and
the 6.11.0 man page and `contracts.h` in `sources/`.

### 2026-12-06 16:06 to about 16:23: top candidates and contract languages

David pointed out that being weaker in practice *is* being weaker, and
asked for VeriFast and the foundational routes to be listed with
strengths and weaknesses among the top candidates, plus whether their
contract languages are compatible, and how hard converting between them
would be.

- I added "Top candidates for large existing code" after the Summary:
  for C, Frama-C/WP, VeriFast, and the foundational routes (VST,
  RefinedC, AutoCorres2, and CLean, with &Atlas noted), with CN to watch;
  for Rust, Verus, Aeneas with Lean, and Creusot.
- The contract languages are incompatible. I checked real examples:
  ACSL (our `ihex.c`), VeriFast (its usbkbd proof), CN (tutorial),
  RefinedC (README), CBMC (docs), VST (fvzlib's `Contract.v`), Verus,
  Creusot, and Kani. ACSL, VeriFast, and CN all use `/*@` comments but
  different logics. Rust's unstable `contracts` feature aims at a shared
  spec form, but its tool interface isn't done.
- I added "Converting between C contract languages". I found no
  converter and no cost measurement. Evidence: SV-COMP witnesses use
  ACSL-style expressions to exchange contracts (arXiv 2501.12313); the
  CN team hand-ported a subset of the VeriFast tutorial (Fulminate,
  §5.2); LLMs reached 31.4% verification success writing VeriFast specs
  (arXiv 2606.26490). My conclusion: ACSL to CBMC looks easy, ACSL to
  separation logic hard (ownership must be added), so starting with ACSL
  is fine for sequential, value-oriented code but riskier for
  pointer-heavy or concurrent code. A cheap experiment would be to have
  an AI convert our `ihex` specs and record the effort.

### 2026-12-06 about 16:23 (approximate): CBMC and Kani back in the top candidates

David noted that I'd wrongly left CBMC out of the top candidates: it can
do unbounded proofs, so it belongs there, with its less-tested unbounded
mode noted as a weakness rather than a disqualification. I added CBMC to
the C candidates and Kani (whose loop contracts are unstable) to the
Rust ones, and updated the Summary.

### 2026-12-06 about 16:24 to 16:25 (approximate): drop "needs expertise" as a weakness

David noted that needing Rocq, Iris, or Isabelle expertise isn't a
differentiator: every foundational route needs expertise from whoever
writes the proofs, human or AI. I removed those weaknesses from the top
candidates and from the RefinedC, AutoCorres2, VeriFast, and RustBelt
entries.

### 2026-12-06 about 16:26 to 16:39 (approximate): what goes in the main repository

David pointed out that "Maintaining proofs" took the usual
formal-methods view (everything in the code's repository) without the
viewpoint of normal OSS projects, and didn't separate what must be
declared (specs, loop invariants, and their definitions) from proof aids
and generated records.

- I replaced "Kinds of proof records" with a table of nine kinds of
  information, with who produces each, sizes from our proofs, and
  whether each is needed to recheck. In `ihex.c`: 34 lines of contracts,
  4 of definitions, 12 of loop annotations, and 52 of lemmas, plus a
  48-line Rocq proof, for about 100 lines of C.
- Practice: AWS C Common, s2n-tls, and mlkem-native keep proofs in
  their repositories; seL4 (l4v), Rust std (a fork), every kernel-code
  proof I found, and all the zlib proofs keep them outside. Chong et al.
  (§4.4.1) give AWS's reasons for in-repository proofs.
- Test with Frama-C 33.0 (in a scratch directory, since deleted):
  contracts on prototypes plus a lemma in a separate `spec.c`, with
  unmodified `impl.c`, proved 7 of 7 goals. A loop function proved 9 of
  13 without an invariant, and 18 of 18 once I put an invariant inside its
  body. So contracts and lemmas can live outside the code, but loop
  invariants can't for annotation-based tools.
- I rewrote "Proofs and the source repository" as "What goes in the
  main repository": practice, who recommends what, trade-offs by kind,
  and a hedged middle ground. I updated the Summary's "Plan for change"
  bullet and the links.

### 2026-12-06 16:41 to 16:48: certificate timing, and CLean's license

David asked whether we discuss storing SMT proof details for fast
rechecking or conversion to another proof system, and then what
CLean's license is and whether other options combine C and Lean.

- Certificates: the document already covers CPC, Alethe, LFSC, Z3,
  DRAT/LRAT, checkers (Ethos, Logos, Carcara), and replay in Isabelle,
  Rocq (SMTCoq), and Lean (lean-smt). New measurement, reusing `,cert/`
  from 05:40: cvc5 1.3.2 took 18.8 s to solve the 33 `hex2bin()` goals,
  and Ethos 0.2.2 took 1.4 s to check their CPC certificates (all 33
  `correct`). Per goal the median was 37 ms to solve and 40 ms to check;
  the hard goal took 9.5 s to solve and about 0.1 s to check. So checking
  is much faster only for hard goals.
- CLean's LICENSE is CompCert's. Its Lean parts are in `export/`, which
  CompCert dual-licenses as LGPL, but its `clightgen` driver
  (`export/ExportDriver.ml`) calls `SimplExpr` and `SimplLocals`, which
  aren't on the LGPL list; upstream CompCert's driver does the same. VST's
  own CLIGHTGEN-LICENSE says "CompCert clightgen is not open-source", so
  this affects VST too; the VST entry had said the front-end files it
  needs are LGPL, which was true of the proofs' dependencies but not of
  the translator. I corrected both entries, the top candidates, and the
  Summary.
- Other C and Lean options: cerberus-lean (BSD 2-clause, Lean port of
  the Cerberus semantics, research prototype, no program logic yet),
  lean-c-semantics (archived, no license), c2lean (GPL-3.0, days old,
  LLVM IR fragment), circe (no license, memory-free Aeneas-style),
  CompCert4Lean (a compiler port, non-commercial combined), &Atlas and
  QCP (proprietary parts), and binary-level Lean proofs.

### 2026-12-06 16:52 to 16:58: VST and CLean out of the top candidates

David asked to drop the non-OSS options from the top candidates, note
the omission, list them under closed source tools with ways out, and
keep their details. VST and CLean weren't in the Maturity "more
amenable" list; they were in "Top candidates" (and the Summary), so I
removed them there, with a note that VST, CLean, and &Atlas are omitted
because they aren't OSS. Their entries keep the details. The closed
source list now has a VST and CLean entry with two ways out: an AbsInt
license (VST says possibly "as low as zero" for OSS proofs of OSS), or
independent OSS replacements for `clightgen`'s non-free passes, as BSD
did for its last six AT&T-derived kernel files (McKusick, "Twenty Years
of Berkeley Unix").

### 2026-12-06 17:00 to 17:02: completeness follow-ups

David asked whether the document is complete. I listed gaps; he chose
to: acknowledge we haven't compared tools hands-on (added to "Top
candidates" and "About this document"), update "Next steps", check Rust
toolchain licenses, check Gillian-C, add guidance on which candidate
fits which code, git-ignore WP caches, and not publish `sources/`.

- Rust licenses: Verus MIT (Z3 MIT; optional Singular GPL), Aeneas and
  Charon Apache-2.0, Kani MIT/Apache with CBMC (4-clause BSD), VeriFast
  and Flux MIT. Creusot is LGPL-2.1, but its installer downloads
  Alt-Ergo 2.6.4 (OCamlPro Non-Commercial; opam lists
  `LicenseRef-OCamlpro-Non-Commercial`) and its default Why3 strategy
  tries Alt-Ergo first. You can skip the prover step or substitute a
  binary with `--external`; untested.
- Gillian-C depends on a CompCert fork and calls
  `SimplExpr.transl_program`, so it has the same license problem as VST;
  Gillian-C2 uses CBMC as its front end instead.
- Added "Which candidate for which code" (a table by kind of code) and
  rewrote "Next steps" with the smaller experiments the document
  suggests.
- `.gitignore` now has `proofs/*/wp-session/cache/`.

### 2026-12-06 17:05 to 17:10: renamed the tool survey

Retitled the survey "Formal methods tools for existing large C and Rust
open source software" and renamed it from `tool-alternatives.md` to
[`formal-methods-tools.md`](formal-methods-tools.md) with `git mv`
(`git log --follow` shows its history). The Makefile target is now
`make survey`. Earlier notebook entries still say `tool-alternatives.md`
in their text; their links now point to the new name.

### 2026-12-06 17:40 to 17:48: WP and recursion

David asked whether it's only Eva, not WP, that lacks recursion support.
Correct: Eva's page says "Recursive calls are currently not supported",
but the WP manual (Frama-C 33.0) generates "1 VC for each recursive
call" from a `decreases` clause (§2.1) and requires that clause for
recursive functions that must terminate (§2.4.4). Test (scratch
directory, since deleted): a recursive `count(n)` returning `n`, with
`decreases n`, proved 12 of 12 goals, including "Recursion variant";
with the wrong `decreases n - 5`, the variant goal timed out (11 of 12).
I clarified the Frama-C entry and saved the WP manual to `sources/`.

### 2026-12-06 17:48 to 17:51: deep links into the notebook

David found "(see the notebook)" with no link. I replaced every such
mention in [`formal-methods-tools.md`](formal-methods-tools.md) with
links to the specific notebook entries (checked against pandoc's
GitHub-style heading IDs), and linked its mentions of this repository's
files (`install.sh`, `tools/check-tools.sh`, `proofs/hex2bin/`, and
others). I also made the nine 2026-12-06 log entries after 16:05
level-3 headings like the rest of the log; they'd been level 2.

### 2026-12-06 18:39 to 18:46: Infer is a bug finder

David asked whether Infer is really a prover. It isn't, in practice.
Infer's home page calls it "A tool to detect bugs"; its Pulse analysis
"replaces the original biabduction analysis" and reports errors "only
... when all conditions on the erroneous path are true regardless of
input", with documented false negatives. Le et al. (OOPSLA 2022, with
Meta authors) say Infer's separation-logic analysis "is used as a
bug-catcher" with heuristics, and that Pulse is built on under-approximate
incorrectness logic. Hähnle and Huisman's 2019 description of it as
deductive verification reflects the older biabduction design. I moved
the Infer entry from "C: abstract interpreters" to "Bug finders", with
this evidence, and saved the sources.

### 2026-12-06 19:30 to 19:36: record proofs instead of freezing provers

David pointed out that pinning prover versions so "things proven stay
proven" locks you out of prover improvements. I rewrote the "Pin tool
versions" practice as "Record what the prover did, rather than freezing
the prover": keep certificates, proof-assistant replays, or hints that
can be checked without the prover that found the proof, use the newest
prover for search, and fall back to the record. Limits noted:
certificates cover only the exact goal, and checkers are versioned too
(cvc5 pins its Ethos version), so you may still pin the small checker.
Added a sentence to the Summary.

### 2026-12-06 19:37 to 19:42: are separation-logic specs harder at all?

David asked whether LLMs' trouble with ownership predicates means specs
are harder to write for separation-logic tools in general. I don't think
the evidence shows that: Tran et al. (arXiv 2606.26490) assert SL
verifiers need many auxiliary specs (34 lines for a 16-line list append,
§II) but don't compare with a non-SL tool, and WP needed about 1,700
lines for Contiki's 176-line list module. I softened "exactly what LLMs
have found hardest" to "where LLMs made most of their mistakes in the
one study I found", and added my view: SL adds overhead for
value-oriented code, likely saves work for pointer-heavy code, and LLM
errors may partly reflect how little VeriFast code they've seen.

### 2026-12-06 about 19:50 to 20:56: root cause and fix for the Bytes `void *` bug

David asked to make the Bytes model more trustworthy for kernel code,
starting with a really good report on the known `void *` bug (draft
`frama-c-issue-3-bytes-void-arith.md`): obviously right about the
problem, with an obviously right fix. Files: `bytes-model/void-arith/`.

**Cause.** `Ctypes.object_of` maps `void` to `int` (with the "void
object" warning), and all six places WP translates pointer arithmetic
(`p + i`, `p - i`, `p - q`, in C code and in ACSL) call it on the
pointed type. `object_of` on the pointer type already maps `void *` to
`char *`; the arithmetic just bypassed that. Typed counts cells, where
`int` and `char` are both one cell, so it gets the right answer by
accident. Still the same in 34.0~beta.

**Fix.** Use WP's existing `object_of_pointed` and
`object_of_logic_pointed` at the six sites (9 lines replacing 12). For
any other pointed type they return what the old code did. 1 byte is
what every machdep that accepts `void *` arithmetic says (`sizeof_void:
1`; the others reject it). Patches against 33.0 and 34.0~beta, each with
a test for WP's `tests/wp_bytes/`.

**Results** (patched 33.0 built in `,build/`, about 3 minutes since the
copied tree kept opam's `_build/`):

- Pairs of a claim and its negation on identical code, one pair per
  site, checked against gcc and ASan: unpatched Bytes proves all six
  negations and none of the claims; patched Bytes and Typed (either
  way) prove all six claims and no negation.
- An out-of-bounds read (`q = p + 1; q[-3]`) that unpatched Bytes
  proves safe; patched, it's not proved. ASan confirms the overflow.
- `proofs/ihex-fixed2/ihex.c` with the kernel's own `void *` code (no
  `char-variant.sh`): 97 of 98 unpatched, 98 of 98 patched, matching
  the `char *` copy.
- Found along the way: Bytes also steps a function pointer by 8 bytes
  (GNU C: 1), with no warning. Same kind of cause, but a riskier fix,
  so the report mentions it without patching it.
- My guess that Typed's `\block_length` of a `void *` had the same bug
  was wrong: both models get it right, so the patch leaves it alone.
- `\valid`, `\separated`, and `\initialized` on a `void *` are rejected
  by ACSL typing (with an empty "Failure:" message), so they can't hit
  the bug.

Tool note: `tools/setup.sh` reloads the opam environment, so putting a
patched `frama-c` first on `PATH` silently runs the installed one (my
first "patched" run did). The scripts now take `KF_FRAMAC`.

I couldn't check Frama-C's current `master`: their GitLab refuses
anonymous raw and API reads (403), and the GitHub snapshot mirror
stopped in 2020. The 34.0~beta changelog mentions no related fix.

### 2026-12-06 about 21:00 to 2026-12-07 00:30: a smaller, more complete fix for the `void *` bug

Corrections to the previous entry first. The function pointer bug has
the same cause and now has the same fix. And Typed *does* get
`\block_length` of a `void *` wrong (32 for an 8-byte array); my
earlier control used a cast that CIL simplified away, so it never
tested a real `void *`. `blen.c` uses a `void *` variable.

**What I did:**

- Checked GCC 15.2 and Clang 21.1 (`gnu-sizes.c`): both step `void *`
  and function pointers by 1 and give `sizeof` 1. ISO C forbids this
  arithmetic; Frama-C accepts it only on machdeps that define the
  sizes, and all shipped ones that do give 1.
- Built a differential test (`bytes-model/ops/`): 43 types times 15
  operations, each checked against GCC and Clang (692 measurements, 0
  disagreements). Unpatched Bytes is wrong only for `void`,
  `const void`, and function types (44 of 803 checks).
- Tried three fixes: a helper used at the six arithmetic sites,
  hard-coding size 1 (first draft); the same with the machdep's size;
  and changing `Ctypes.object_of` itself to give void and functions a
  `char` array of the machdep's size when `Cil.bytesSizeOf` defines
  it (4 lines, the one we're proposing).
- To show that changing `object_of` is safe, instrumented it to print
  call stacks for void and function types and ran WP's test suite
  (default and gcc machdeps) plus our tests and proofs
  (`bytes-model/object-of-paths/`), then grepped all 98 call sites.
  Besides arithmetic, the callers are `\block_length`,
  `\valid(\null)`, pointer casts, and the allocation size of function
  globals. That found two more symptoms: Bytes gives every function 8
  bytes (so it proves `\block_length((char *)g) >= 8`), and Typed
  rejects casts between function pointers and `void *` or `char *`.
- Added a custom machdep with `sizeof_void: 2` and `sizeof_fun: 4`
  (`bytes-model/machdep-sizes/`).

**Results with the `object_of` fix** (33.0, and the regression test
also on 34.0~beta):

- WP's test suite: identical output on the default machdep. On
  `gcc_x86_64`, the only change is one "void object" warning gone.
- Regression test `void_arith.c` (27 checks): before, Bytes proves 13
  false checks and misses 12 true ones, and Typed proves 1 false and
  misses 8 true. After, both models prove exactly the true ones.
- Differential: 803 of 803 right. Custom machdep: all true checks
  proved, no false ones, in both models.
- ihex with `void *`: 98 of 98. `memchr`, `hex2bin`, `int_sqrt`, and
  `lib/sort.c`: unchanged.

Tool notes: Frama-C's ptests harness breaks if the tree's path has a
comma, so the build is in `.tmp/frama-c-33.0`. Dune doesn't know that
tests depend on `FRAMAC_MACHDEP`, so `compare.sh` appends a unique
string to `ctypes.ml` to force reruns; deleting results inside `_build`
instead broke the harness (my earlier "valid" gcc comparison wasn't).
Linux's `lib/sort.c` has `return f(...);` in a void function, which
Frama-C rejects even with a gcc machdep: a candidate for another
report.

### 2026-12-07 about 10:00 to 11:10: 34.0~beta test suite, and an opam mishap

- `make default-tests` on 34.0~beta (in `.tmp/frama-c-34.0`, since
  the test harness breaks on the comma in `,upstream/`), unpatched and
  patched: 6,734 result files, the same output, and one oracle diff in
  both (`wp_bts/bts_2110.0`, lines in another order). That diff stops
  make before `dune runtest tests`, so I ran that separately: no diffs
  either way. WP's tests with `FRAMAC_MACHDEP=gcc_x86_64`: the only
  change is the "void object" warning for `object_pointer.i` going
  away, as on 33.0. Script: `.tmp/,t34.sh`.
- `ocp-indent` 1.10.0 (the version 34.0's `CONTRIBUTING.md` pins)
  leaves the patched `ctypes.ml` unchanged.
- Installing `ocp-indent.1.10.0` into the `frama` switch started
  downgrading OCaml (5.4.1 to 4.14.5) and Alt-Ergo (2.4.3 to 2.2.0).
  We stopped it. `opam switch import` of opam's backup export didn't
  undo it (import only checks that package names are installed), and I
  also clobbered `.why3.conf` by running `why3 config detect`. Fixed by
  removing ocp-indent, installing every exact version from the backup
  export (after a dry run), and redoing `install.sh`'s Alt-Ergo version
  fix-up in `.why3.conf`. The switch now matches the backup exactly and
  `check-tools.sh` passes. All proof results above predate the mishap.

### 2026-12-07 about 12:00 to 13:10: Frama-C `master`, and a ready merge request

- Frama-C's contribution route is its GitLab (issues, and merge
  requests from a fork against `master`); `frama-c-upstream.md` now
  records what to submit, in what order, and how.
- I first thought their GitLab refused anonymous clones (403s on
  clone, API, and raw files). Wrong: our sandbox's proxy refuses every
  POST (it does so for example.com too), and git fetches by POST. Their
  only real restriction is that commit and file web pages redirect to
  an anti-crawler notice. David cloned `master` outside the sandbox
  into `.tmp/frama-c-master`.
- `master` (35~dev, 438c6df4c2, 2026-12-04) still has the bug;
  `object_of` is unchanged and the patch applies as is. The one new
  caller since 34.0~beta is `\dangling`, built like `\valid`.
- Full tests on `master`, unpatched and patched (script
  `.tmp/,tmaster.sh`, 18 minutes): the same results as on 34.0~beta
  (identical `make default-tests` output with only the `bts_2110.0`
  order diff, `dune runtest tests` clean, gcc WP tests differing only
  in the `object_pointer.i` warning).
- Added `void_arith.c` to `plugins/wp/tests/wp_bytes/` (now using the
  directory's `run.config*` idiom, 4 lines shorter), with its
  default-configuration oracles and a Changelog line, as one commit on
  branch `fix/wp-void-fun-size`. In the oracles every `ok_` check is
  `true` and every `ko_` check `false` after Qed, in both models; with
  `master`'s unpatched `ctypes.ml` the test fails. Saved as
  `bytes-model/void-arith/frama-c-master.patch`. The 33.0 and 34.0~beta
  commits now use Frama-C's `[wp]` subject prefix too.
- Not done: `qualif` oracles, which need Frama-C's `wp-cache`.

### 2026-12-07 evening: set.mm's verifiers, counted precisely

Earlier I wrote that Metamath's CI runs five verifiers. That's true but
incomplete; it runs six:
checkmm, metamath.exe, smetamath-rs, metamath-knife, mmj2, and
mmverify.py. I'd counted only jobs named "Verify using ...", and
mmverify.py's are named "Verify set.mm using ...". Updated in
`formal-methods-tools.md`, which now also describes metamath-knife.

### 2026-12-09 about 13:45 to 14:35: more problems in the Bytes model

David asked for other important problems in WP's Bytes model, to mature
it before Greg asks us to review updated code. I read `MemBytes.ml`,
`MemAddr.ml`, and the Why3 libraries, wrote P/not-P pair tests, and
checked each finding on 33.0, 34.0~beta, and `master`. Details,
evidence, and fixes: `bytes-model/hunt/README.md`. Six problems:

1. The generated float codec axioms are inconsistent
   (`encode_decode` holds for every integer, `encode_bounds` bounds
   every encoding); a 5-line Rocq proof from them proves a false goal.
   Still in `master`.
2. 33.0's Why3 `memcpy` (struct assignment) builds the target block
   from the source block, contradicting its unproved `*_copy_sep`
   lemmas; Alt-Ergo and CVC5 prove a byte is both 0 and 1. Fixed in
   34.0. `membytes_le` has 75 lemmas with no recorded proof, all given
   to provers as axioms.
3. Bit-fields: WP logs "Bitfields not allowed in Bytes model" but
   keeps going and proves false goals (exit 1, but the JSON says
   passed). Still in `master`.
4. Unaliased unions go to Hoare and get false goals proved (documented,
   with a warning); `Bytes+raw` is right.
5. 33.0 assumes string literals are all zero unless `-wp-literals`
   (both models, by Qed alone). Fixed in 34.0.
6. The entry `framed` hypothesis covers integers in Bytes, so WP proves
   no stored `uintptr_t` equals a new local's address; a gcc demo shows
   it can. Still in `master`.

Where #2 and #5 were fixed: in our clone of Frama-C's `master`
(`.tmp/frama-c-master`, 438c6df4c2), `git log -S` finds
`0f3147205d` "[wp] membytes: fix memcpy" (2026-08-25) and `0918fea8b4`
"[wp] fix initialization from literal" (2026-10-29). Both are
ancestors of the `34.0-beta` tag (2026-11-13), and that tag is an
ancestor of `master` (121 commits behind it). So 34.0~beta has both
fixes, and `master` (future 35) keeps them. Neither is in WP's
Changelog. We won't fix or report #2 and #5; we'll just avoid them
until we move to 34.0. (Our clone has only `master`, so I can't see a
34 release branch, if there is one.)

On reflection (David), #4 isn't a bug: it's a documented limitation
with a warning, and `Bytes+raw` handles unions. For kernel work we
should use it as documented: make the warning fatal (`-wp-warn-key
union=abort`, or `unsupported:union=abort` in 34), and use `Bytes+raw`
always or where needed (not yet measured on our proofs). That leaves
#1, #3, and #6 as upstream bug candidates; automatic routing of unions
to Bytes memory would only be a feature request. David's framing:
"Bytes+raw_if_needed". WP already classifies each variable (Hoare or
memory) in `Factory.refusage_param`; a Bytes-only rule sending every
variable whose type contains a union to memory (`ByAddr`) would do it,
ideally as the default `Bytes` behavior. Unions seem to be the only way
to reinterpret a variable's bytes without taking its address.

Mixed-width reads and writes, signedness, byte order, struct copies,
and `\initialized` were right. Lesson: check `master` before drafting
an upstream report; #2 and #5 were already fixed there. Our existing
proofs use none of these features. Next: decide which to report, and
harden `prove.sh` (fail loudly on WP errors, `-wp-warn-key
union=abort`, `-wp-literals`).

### 2026-12-09 about 14:40 to 18:00: trial of Frama-C 34.0~beta

Since 34.0~beta fixes #2 and #5 above and is an ancestor of `master`,
I tried our proofs on it before changing the opam switch. It's the
source tree we'd already built in `.tmp/frama-c-34.0` (34.0~beta plus
our `void *` fix), against the same switch, so Why3, the provers, and
Rocq didn't change. All of this is on branch `trial-frama-c-34`.

Hook: with `KF_FRAMAC_TREE=DIR`, `tools/setup.sh` puts a `frama-c`
wrapper on `$PATH` that runs `dune exec --no-build --root DIR`, and
`KF_WANT_FRAMAC` tells `check-tools.sh` which version to expect. Unset,
nothing changes.

What we had to change:

- WP 34 removed the `Qed` theory (division moved to `cdiv.mlw`, which
  defines it directly), so our driver's line realizing `Qed` made every
  Rocq goal fail ("Library file not found: frama_c_wp.qed"). I removed
  it; `resync-realization.sh` now skips theories the installed WP
  doesn't have, and our `Cbits.v` helper uses `Z.eqb` instead of
  `Qed.eqb` (fine on either version).
- WP 34's `cbits.mlw` adds 10 `land` mask axioms (`land_mask`,
  `land_uint8_mask`, ..., and `bis` variants). Our realization now
  proves all 10 (4 to 6 lines each, with two small helper lemmas), so
  again nothing in WP's bit theory is assumed: the stub build reports 0
  stubs.
- WP 34 names the Rocq goal `wp` instead of `wp_goal`
  (`ExportWhy3.ml`; same in `master`). Why3 matches stored proofs by
  theorem name, so all 7 of our Rocq proofs were ignored, WP fell back
  to its tactics, and those goals timed out. I renamed the theorem in
  our 8 session files (the proofs are unchanged), which means this
  branch's session files no longer work on 33.0. `check-assumptions.sh`
  hardcoded `wp_goal`; it now takes the name after `(* Why3 goal *)`.

Results, run one at a time (`-wp-par 1`), compared with a fresh 33.0
run of `main` in a clean clone (`.tmp/wt33`):

| Proof | 33.0 goals | 34.0~beta goals | 33.0 s | 34.0~beta s |
|---|---|---|---|---|
| toolcheck | 8 / 8 | 8 / 8 | 3 | 3 |
| hex2bin | 97 / 97 | 145 / 145 | 756 | 999 |
| int_sqrt | 50 / 50 | 50 / 50 | 1420 | 1445 |
| ihex-fixed2 | 98 / 98, 3 / 3 | 112 / 112, 3 / 3 | 673 | 671 |
| memchr | 27 / 27 | 41 / 41 | | |

Goal counts aren't comparable: the 34 kernel copies a function's
`assigns` into each named behavior, so WP makes per-behavior assigns
goals. They're identical to the function's after Qed, which proves
them all. By property, the same ones are valid on both, plus the new
per-behavior assigns. The Rocq assumption checks print exactly the same
assumptions on both.

Two timing changes. On 33.0, Alt-Ergo times out on `hex2bin`'s
`assert_shifted` (`16 * hi = lsl(hi, 4)`, the same goal on both), and
then a `-wp-auto` tactic splits it into 18 cases that Qed closes; on 34,
Alt-Ergo proves it in 21.6 s, near the 30 s limit, with the same
fallback if it misses. `int_sqrt`'s `step_bound` went from 1.5 s to 9.4
s (CVC5), just under our 10 s warning line. I didn't find where the
extra 240 s for `hex2bin` went.

WP doesn't need a solver for the duplicate goals, so they cost almost
nothing here. In general, though, the cache only helps once a goal is
solved; identical goals sent to solvers in parallel would both run (I
didn't check whether WP merges them).

Conclusion: our proofs carry over to 34.0~beta with small, mechanical
changes, and we'd get the #2 and #5 fixes. Next (step 2, needs
David's OK): pin `frama-c.34.0~beta` with our `void *` patch in the
existing `frama` switch (dry run first), update `install.sh` and
`check-tools.sh`, and rerun `make all`.

### 2026-12-09 about 18:10 to 19:25: switched to Frama-C 34.0~beta

David approved step 2. I saved the switch's state (`opam switch export`,
in `.tmp/`), unpacked the official 34.0~beta tarball (its SHA-256 matches
opam's), applied `bytes-model/void-arith/frama-c-34.0-beta.patch`, and
pinned `frama-c.34.0~beta` to that tree (`--kind=path`). The switch's
invariant required `frama-c = 33.0`, so the install needed
`--update-invariant`. The dry run's only action was upgrading frama-c
33.0 to 34.0~beta, and the exports before and after differ only in
frama-c, so OCaml (5.4.1), Why3, Alt-Ergo, and Rocq didn't change.
`void-arith.c` then gives 0 bad pairs in Bytes with `oob_read` not
proved, i.e., the installed Frama-C has our fix.

`install.sh` now does the same: it downloads the tarball, checks its
checksum, patches it into `.frama-c-src/` (git-ignored), and pins it;
for a new switch it creates it empty, pins, installs, and sets the
invariant. I tested that path with a throwaway empty switch and a dry
run (same OCaml 5.4.1 and Why3 1.8.2) and then removed it.
`FRAMAC_VERSION=33.0 FRAMAC_PATCH=` gives the old stock install, but our
session files no longer match 33.0. `check-tools.sh` now expects
34.0~beta.

`make all` (18:33 to 19:24, including `ihex-fixed2`) passed on the
installed Frama-C: memchr 41/41, toolcheck 8/8, the spec tests,
hex2bin 145/145, int_sqrt 50/50, and ihex-fixed2 112/112 and 3/3, with
the same Rocq assumptions as before. `assert_shifted` took 19.2 s
(Alt-Ergo), as in the trial.

### 2026-12-09 about 19:30 to 21:00: drafts refreshed for 34.0~beta and `master`

Merged `trial-frama-c-34` into `main` (fast-forward). David asked that
the drafts cover only current problems and current fixes, so I
rechecked each on 34.0~beta and, where I could, `master` 438c6df4c2:

- Issue 1 (realizations): 34.0~beta's WP theories and `coqwp` are
  identical to `master`'s, so our ported realization is current. The
  draft and recipe now target `master`: realize only `Cint` and
  `Cbits` (`Qed` is gone; `Cdiv`'s lemmas have Why3 proofs), delete
  `Qed.v` (the realization builds without it), and prove the 10 mask
  axioms (key steps added). `Print Assumptions` on all 240 lemmas in
  `Cint.v` and `Cbits.v` shows only `functional_extensionality_dep` and
  the three `Zbits` `Parameter`s (`sig_forall_dec` came from `Qed.v`).
- Issue 2 (`Admitted`): still present on 34. The cause is Why3's Coq
  driver (`coq-common.gen`: `valid 0`); `coqtop -batch` exits 0 on a
  false goal ending in `Admitted.`. The draft now says so and uses the
  goal's new name, `wp`.
- Issue 3 (`void *`): reran the tests on a stock 34.0~beta build
  (`.tmp/frama-c-34.0-stock`, a worktree at the release) and on our
  patched install. Stock: the reproducer, regression test (Bytes 13
  false proved and 12 true missed; Typed 1 and 8), custom machdep
  (8 and 4), differential (44 of 803 wrong), and `oob_read` all match
  the earlier 33.0 numbers; ihex with `void *` is 111 of 112. Patched:
  all right, and ihex 112 of 112. The draft now reports 34.0~beta
  numbers, and we no longer attach the 33.0 patch.

Also new: `other-potential-problems.md`, which collects everything
we've found (25 entries). Two checked today: on 34, the 33.0 key in
`-wp-warn-key union=abort` gets only "Unknown warning key" and exit 0,
so that guard silently stops working (34's key is
`unsupported:union`); and WP 34's Changelog mentions none of the
changes that broke us (goal rename, `Qed` removal, key rename).

### 2026-12-09 about 22:15 to 23:50: issue 3 against new `master`, and a related MR

David fetched Frama-C `master` (now b0bfb5b0fe, 20 commits on: E-ACSL
and a reverted feature; nothing in `plugins/wp`). Our branch rebased
cleanly (old tip kept as `fix/wp-void-fun-size-438c6d`); the full test
runs (`.tmp/,tmaster2.sh`) match the earlier ones: only `bts_2110.0`'s
ordering diff in `make default-tests`, both ways; `dune runtest tests`
passes; with the gcc machdep, after normalizing generated variable
numbers, the only change is the dropped "void object" warning.

Duplicate search through GitLab's API (now reachable; rate-limited, and
comments need a login): no issue reports this, but MR !73 (Harvester57,
2026-12-04) maps `void` to `char` in `object_of`. Built `master` with
!73's one line (`.tmp/fcm-73`) and stock (`.tmp/fcm-stock`) and ran
our tests on all three. !73 fixes `void *` on the shipped machdeps but
not function pointers (Bytes still proves 7 false checks, all
function-related; differential 22 of 803 wrong), not the custom
machdep (`sizeof_void: 2`), and keeps the warnings. Ours: all right.
So issue 3 is rewritten as a superset of !73, with a three-way table.

Context: the same contributor opened over 100 AI-assisted merge
requests since 2026-11-15 (none merged) and indexes 255 defects in
#2836, with a public Rocq suite and defect catalog. Of 130 merge
requests ever opened on `pub/frama-c`, 4 show as merged, all from
insiders. So we'll file an issue with the patch attached and a comment
on !73, not a competing merge request (reasons in
`frama-c-upstream.md`). Their catalog also lists a Bytes `memcpy` bug
still in `master` (S12 in `other-potential-problems.md`; confirmed by
reading `membytes_le.mlw`), but none of our other Bytes findings.

### 2026-12-10: added Anneal to the tool survey

David asked for [Anneal](https://github.com/google/anneal), Google's
formal verifier for Rust on Lean 4, in `formal-methods-tools.md`; it
wasn't there. As of 2026-12-10: public since 2026-11-24, 3,550 stars,
1,136 commits on `main`, 4 contributors, latest release
v0.2.0-alpha.17 (2026-12-09). Its README calls it **alpha quality
software in rapid development**, "not yet a trustworthy oracle for
program correctness", so I left it out of the top candidates. I added
a full entry under the Rust proof-assistant based tools (next to
Aeneas, also Rust to Lean), plus its mentions in the TOC, the "what
kind of tool" taxonomy, the "Promising and maintained, but younger or
narrower" maturity list, and the activity snapshot (its row is from
2026-12-10; the rest of that table is from 2026-12-06). Its design
matches the survey's "smallest trusted base" row: four components
under `trusted/`, kernel-checked refinement proofs of its MIR
semantics against pinned lean-miri and MiniRust, and differential
testing against real rustc and Miri, all in CI; the universal
refinement proofs currently cover only the pointer-free scalar
profile (its "Profile v1").
