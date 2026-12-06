# Alternative formal methods tools for C and Rust

This lists formal methods tools that could plausibly be applied to C and
Rust code, with the eventual goal of analyzing real programs such as the
Linux kernel and curl. It's a first step: it identifies the tools and
their obvious pros and cons, but it's *not* a real evaluation. That would
need running each candidate on the same code.

I chose the Why3 collection because it was familiar to me and because it
handles both of the kernel's languages: Frama-C/WP for C and Creusot for
Rust, sharing Why3, the SMT solvers, and Rocq underneath. That's what
this repository uses (see the [lab notebook](lab-notebook.md)).

I emphasize open source software (OSS) tools. Many OSS projects won't
accept a proprietary tool as a required dependency, so closed source tools
get only a short section at the end. Some "open" tools have licensing
catches (e.g., a non-commercial component), and I note those.

How this was checked (2026-12-06): Claude Code (Opus 5.5) drafted it. It
checked licenses against each repository's LICENSE file (via `gh api`) or
package metadata, checked maintenance status by the date of the latest
push or release, and checked capability claims against each tool's own
README or documentation, or a paper about it. Where a claim comes only
from a secondary source, the text says so. For kernel work, each tool's
section cites especially relevant uses on Linux kernel code, as evidence
that the tool *can* work there (and of the problems people hit), not as
a complete list. Tools change quickly; recheck
before relying on any detail.

## Contents

- [What kind of tool is it?](#what-kind-of-tool-is-it)
- [Maturity](#maturity): [more amenable](#more-amenable-to-real-world-use),
  [promising](#promising-and-maintained-but-younger-or-narrower),
  [research](#research-tools-i-wouldnt-build-on-them-yet),
  [inactive](#inactive-or-archived), [activity](#activity-snapshot)
- [C tools](#c-tools): [Frama-C](#frama-c), [CBMC](#cbmc),
  [ESBMC](#esbmc), [CPAchecker and Klever](#cpachecker-and-klever),
  [Ultimate](#ultimate), [SeaHorn and SMACK](#seahorn-and-smack),
  [IKOS, MOPSA, and Goblint](#ikos-mopsa-and-goblint),
  [VeriFast](#verifast), [VST](#vst), [CN](#cn), [RefinedC](#refinedc),
  [AutoCorres2](#autocorres2), [CLean and LeanCP](#clean-and-leancp),
  [KLEE](#klee)
- [Rust tools](#rust-tools): [Creusot](#creusot), [Verus](#verus),
  [Kani](#kani), [Prusti](#prusti), [Aeneas](#aeneas), [hax](#hax),
  [Flux](#flux), [others](#other-rust-tools)
- [Back ends](#back-ends): [Why3](#why3), [Viper](#viper),
  [Boogie](#boogie), [Z3](#z3), [cvc5](#cvc5), [Alt-Ergo](#alt-ergo),
  [veriT](#verit), [Rocq](#rocq), [Lean](#lean), [Isabelle](#isabelle)
- [Trusting and reusing proofs](#trusting-and-reusing-proofs):
  [tool bugs](#tool-bugs), [kinds of records](#kinds-of-proof-records),
  [result caches](#result-caches),
  [sessions and scripts](#proof-sessions-and-scripts), [hints](#hints),
  [build files](#proof-assistant-build-files),
  [certificates](#proof-certificates) ([CPC](#cpc), [Alethe](#alethe),
  [LFSC](#lfsc), [Z3 proofs](#z3-proofs), [DRAT and LRAT](#drat-and-lrat);
  checkers [Ethos](#ethos), [Logos](#logos), [Carcara](#carcara), and
  [proof assistants](#reconstruction-in-proof-assistants);
  [summary](#format-support-summary)),
  [our measurements](#our-measurements), [sizes](#certificate-sizes),
  [proofs and the repository](#proofs-and-the-source-repository)
- [Closed source tools](#closed-source-tools)
- [Documents comparing tools](#documents-comparing-tools)
- [Observations for an eventual evaluation](#observations-for-an-eventual-evaluation)

## What kind of tool is it?

Formal methods tools use mathematics to show that a program has a
property for *every* possible input and execution, not just the ones a
test happened to try. They use very different techniques, and the
technique largely determines the serious limits.

The first two kinds are the ones I'm most interested in, because they
can prove *arbitrary* properties (including "it computes the right
answer") of code with loops:

- **Deductive verification** ([Frama-C](#frama-c)/WP, [Creusot](#creusot),
  [Verus](#verus), [VeriFast](#verifast), [Prusti](#prusti), [CN](#cn),
  and others). You write a specification (preconditions and
  postconditions, usually as special comments or attributes), and the tool
  turns the code plus spec into logical formulas ("proof goals") for
  automated solvers or a proof assistant. It proves results for *all*
  inputs and any number of loop iterations, but *every loop needs a loop
  invariant* (a fact that holds on every iteration), which is often the
  hardest part. AI help with specs and invariants is a big part of what
  this repository is testing.
- **Translation to a proof assistant** ([VST](#vst),
  [AutoCorres2](#autocorres2), [RefinedC](#refinedc), [Aeneas](#aeneas),
  [hax](#hax), [rocq-of-rust](#other-rust-tools), [CLean](#clean-and-leancp)).
  The code becomes a model in a proof assistant ([Rocq](#rocq),
  [Lean](#lean), [Isabelle](#isabelle), HOL4, or F\*), where you can prove
  anything you can state, with each step checked by a small trusted
  kernel. It's the most expressive, with the smallest trusted base for
  some (foundational) tools, but historically the most expensive in human
  time. AI may change that; the Binder and zlib `inflate_table()` proofs
  cited below were largely AI-written.

The other kinds can't prove arbitrary properties (or can't handle
unbounded loops), but they're often far more automatic, and many
functions only need what they offer (e.g., "no buffer overflows"). It may
well be most effective to combine them: e.g., use abstract interpretation
or a model checker to show the absence of runtime errors broadly, and
deductive proofs where functional correctness matters.

- **Bounded model checking** ([CBMC](#cbmc), [ESBMC](#esbmc),
  [Kani](#kani), and [SMACK](#seahorn-and-smack) by default).
  Mostly automatic; it unrolls loops and recursion up to a bound, then
  asks a SAT or SMT solver whether any execution can violate a check.
  *Serious limit:* by itself, it only checks executions within the bound.
  That's a complete proof only when the bound covers every possible
  iteration (e.g., a loop over a fixed-size buffer); otherwise, it's very
  thorough bug hunting, not a proof. Some of these tools add k-induction
  or loop contracts to get unbounded proofs. Also, large unrolled
  programs can be too big for the solver.
- **Software model checking with abstraction**
  ([CPAchecker](#cpachecker-and-klever), [Ultimate](#ultimate),
  [SeaHorn](#seahorn-and-smack)). Automatic. It can prove properties without a loop bound by
  finding invariants itself, but on hard programs it may time out or
  answer "unknown". It usually checks simple properties (reachability of
  an error, memory safety), not full functional specs.
- **Abstract interpretation** ([Frama-C](#frama-c) Eva,
  [IKOS, MOPSA, and Goblint](#ikos-mopsa-and-goblint), and the closed
  [Astrée](#closed-source-tools)). Automatic, and it scales to large code. It runs the
  program on approximate values (e.g., "an integer between 0 and 255")
  and is designed to report *every* possible runtime error of the kinds it
  checks, so a clean result proves their absence. *Limits:* false alarms
  (sometimes many) that someone must triage, and it proves the absence of
  runtime errors, not that the code does the right thing.
- **Symbolic execution for testing** ([KLEE](#klee),
  [Crux-MIR](#other-rust-tools)). It explores many
  paths automatically with symbolic inputs, but it's bug finding, not
  proof, unless every path is covered.

**Concurrency is a limit almost everywhere.** Most tools below handle only
sequential code. The kernel is heavily concurrent (interrupts, RCU,
per-CPU data, lock-free code) and has its own weak memory model, so
practical kernel work means picking sequential pieces (as this repository
does) or using one of the few concurrency-capable tools
([VeriFast](#verifast), [VST](#vst), [Verus](#verus), and the Iris-based
tools; [ESBMC](#esbmc) and [Goblint](#ikos-mopsa-and-goblint) for bug
finding and races). See the notebook's "Limits: concurrent code" section.

**Kernel and curl specifics.** The kernel is GNU C (statement expressions,
`typeof`, inline assembly, attributes) and huge, so a tool must parse GNU C
and work one function or module at a time with stubs for the rest. curl is
portable C, which is easier to parse, but it's also large and full of
callbacks and I/O. Every tool below needs a human (or AI) to decide what
the environment of the code under test looks like.

## Maturity

None of these tools is mature the way a compiler is, but some are much
closer than others. This section is my judgment of which are most
amenable to real-world use today, if you're willing to make occasional
fixes or workarounds (as we've done with [Frama-C](#frama-c) and
[Why3](#why3); see the [lab notebook](lab-notebook.md)). It's a judgment
from this survey, not a measurement.

The signals I weighed:

- years of continuous development and releases;
- an institution or company that depends on the tool, not just a research
  group;
- real users on real code, ideally kernel-like C or Rust;
- whether it parses real-world code (e.g., GNU C extensions);
- whether results can be rechecked (see
  [trusting and reusing proofs](#trusting-and-reusing-proofs)).

Maturity is per feature, not per tool. For example, Frama-C/WP's default
memory models are long-used, but its `Bytes` model (which `ihex.h`
needed) is labeled "(experimental)" in `frama-c -wp-help`, and that's
where we found a soundness bug.

### More amenable to real-world use

- **[Frama-C](#frama-c)** (WP, plus Eva).
  - CEA's own tutorial slides give the history: first public release
    (Hydrogen) in 2008, WP and E-ACSL in 2012, and the CEA spin-off
    TrustInSoft (a commercial analyzer based on Frama-C technology) in 2013
    ([Kosmatov et al., FM 2019 tutorial](https://nikolai-kosmatov.eu/publications/tutorial_2019_10_10_fm2019.pdf)).
  - It's on version 33, with 34 in beta
    ([versions](https://frama-c.com/html/framac-versions.html)).
  - It parses GNU C, and it offers both deductive proof (WP) and automatic
    runtime-error analysis (Eva) under one spec language.
  - It has the best Linux kernel record of any proof tool (AstraVer,
    VerKer, Lawall's scheduler work, and this repository; see
    [Frama-C](#frama-c)).
  - We hit two real bugs, diagnosed them, and worked around them, which I
    think is the realistic expectation.
- **[CBMC](#cbmc)**.
  - Its license file's copyright runs from 2001
    ([LICENSE](https://github.com/diffblue/cbmc/blob/develop/LICENSE)); its
    latest release is 6.11.0 (2026-08-21)
    ([releases](https://github.com/diffblue/cbmc/releases)).
  - AWS uses it in production development: Chong et al., "Code-Level Model
    Checking in the Software Development Workflow", ICSE-SEIP 2020
    ([PDF](https://nchong.github.io/papers/icse-seip20.pdf)), describes
    proofs kept in the code's own repository and checked in CI; e.g.,
    [aws-c-common's CBMC proofs](https://github.com/awslabs/aws-c-common/tree/main/verification/cbmc)
    (190 proof directories as of 2026-12-06).
  - A caution that applies to every tool: Priya et al., "Verifying
    Verified Code" ([arXiv 2107.00723](https://arxiv.org/abs/2107.00723)),
    reran those proofs with other tools (SeaHorn, SMACK, and KLEE), found a
    bug, and report that this led AWS to review all its CBMC proofs, with
    numerous issues found and fixed. Using two tools caught problems
    one didn't.
  - Its limit is the technique (bounded unless you add contracts), not
    immaturity.
- **The proof assistants** ([Rocq](#rocq), [Lean](#lean), and
  [Isabelle](#isabelle)) are mature in themselves. What's less mature is
  the C and Rust front ends built on them.

### Promising and maintained, but younger or narrower

- **[Verus](#verus)**: the most active Rust verifier (54 GitHub releases
  in the 12 months before 2026-12-06, latest 2026-11-30;
  [releases](https://github.com/verus-lang/verus/releases)), with users at
  AWS and Microsoft
  ([projects list](https://verus-lang.github.io/verus/publications-and-projects/)).
  You write code in its dialect.
- **[Kani](#kani)**: backed by AWS and the main tool of the
  [Rust standard library challenge](https://github.com/model-checking/verify-rust-std);
  latest release 0.68.0 (2026-09-16,
  [releases](https://github.com/model-checking/kani/releases)). Bounded,
  and no concurrency.
- **[Creusot](#creusot)**: active (v0.16.0, 2026-12-02,
  [releases](https://github.com/creusot-rs/creusot/releases)), and it
  shares our [Why3](#why3) back end, but it has a smaller user base.
- **[Aeneas](#aeneas)**: very active (nightly builds,
  [releases](https://github.com/AeneasVerif/aeneas/releases)) and the only
  tool with a Linux kernel Rust proof (Binder), but it covers only a
  subset of safe Rust.
- **[ESBMC](#esbmc)**: active, with frequent releases (v8.8, 2026-11-23,
  [releases](https://github.com/esbmc/esbmc/releases)); bounded, and its
  solver licensing needs care.
- **[CPAchecker and Klever](#cpachecker-and-klever)**: CPAchecker is
  actively released (4.3, November 2026,
  [download](https://cpachecker.sosy-lab.org/download.php)), and Klever has
  the longest kernel record, but for API-rule and memory-safety checking,
  not functional correctness. Klever's GitHub mirror shows its last commit
  on 2026-04-27 and no GitHub releases.
- **[VeriFast](#verifast)**: regular releases (26.10, 2026-10-05,
  [releases](https://github.com/verifast/verifast/releases)) and it
  handles concurrency in both languages, but its README calls it a
  "research prototype", and it needs heavy annotation.

### Research tools (I wouldn't build on them yet)

- [CN](#cn), [RefinedC](#refinedc), [SeaHorn and SMACK](#seahorn-and-smack),
  [Ultimate](#ultimate) (built mainly for the SV-COMP competition),
  [CLean and LeanCP](#clean-and-leancp), [Flux](#flux), and
  [Prusti](#prusti) (its last full release was 2023-08-22, though it
  publishes frequent prerelease builds;
  [releases](https://github.com/prusti/prusti/releases)).
- [VST](#vst) and [AutoCorres2](#autocorres2) are mature research but
  very labor-intensive; AI may change that more for them than for anyone.

### Inactive or archived

- **AstraVer** (ISP RAS's Frama-C/Jessie toolset; see [Frama-C](#frama-c)):
  its GitHub mirror's last push was 2022-03-29
  ([mirror](https://github.com/ldv-klever/framac)), and VerKer's
  2026-09-14 move to stock WP calls it "the unmaintained AstraVer (Jessie)
  plugin" ([VerKer PR #18](https://github.com/evdenis/verker/pull/18)).
- **MIRAI**: archived on GitHub; last push 2024-08-22
  ([repository](https://github.com/facebookexperimental/MIRAI)).
- **lean4checker**: archived; newer Lean toolchains have a `leanchecker`
  command ([repository](https://github.com/leanprover/lean4checker)).
- **LFSC checker** (`lfscc`): last updated 2023-09-14
  ([repository](https://github.com/cvc5/LFSC)); cvc5 now emphasizes
  [CPC](#cpc).
- **IKOS**: last release v3.5 (2024-12-31) and last push 2026-05-31
  ([repository](https://github.com/NASA-SW-VnV/ikos)); not archived, but
  slow.

### Activity snapshot

From the GitHub API on 2026-12-06. "Contributors" counts GitHub accounts
plus anonymous committers; "Releases, 12 months" includes prereleases
(e.g., nightly builds). Several repositories are mirrors or were moved, so
GitHub's numbers understate their age, and CPAchecker and Frama-C release
outside GitHub. Treat these as rough signals.

| Tool | Contributors | Releases, 12 months | Latest release (date) |
| --- | --- | --- | --- |
| [CBMC](#cbmc) | 192 | 3 | 6.11.0 (2026-08-21) |
| [ESBMC](#esbmc) | 114 | 21 | v8.8 (2026-11-23) |
| [CPAchecker](#cpachecker-and-klever) | 152 | 0 on GitHub | 4.3 (2026-11, own site) |
| [Klever](#cpachecker-and-klever) | 15 | 0 | none on GitHub |
| [Ultimate](#ultimate) | 125 | 1 | v0.3.2 (2026-11-18) |
| [SeaHorn](#seahorn-and-smack) | 34 | 0 | v0.1.0 (2015-11-01) |
| [SMACK](#seahorn-and-smack) | 36 | 2 | v2.10.0 (2026-07-08) |
| [Goblint](#ikos-mopsa-and-goblint) | 95 | 6 | v2.9.0 (2026-11-20) |
| [VeriFast](#verifast) | 51 | 4 | 26.10 (2026-10-05) |
| [VST](#vst) | 73 | 2 | v2.17 (2026-09-22) |
| [CN](#cn) | 49 | 0 | none on GitHub |
| [Creusot](#creusot) | 60 | 9 | v0.16.0 (2026-12-02) |
| [Verus](#verus) | 129 | 54 | 2026-11-30 build |
| [Kani](#kani) | 95 | 2 | 0.68.0 (2026-09-16) |
| [Prusti](#prusti) | 74 | 5 (prereleases) | 2023-08-22 (full release) |
| [Aeneas](#aeneas) | 56 | 100 (nightlies) | nightly builds only |
| [Flux](#flux) | 39 | 5 (nightlies) | nightly builds only |

The contributor and release counts come from each repository's
`contributors` and `releases` API endpoints; e.g., for CBMC,
<https://github.com/diffblue/cbmc/graphs/contributors> and
<https://github.com/diffblue/cbmc/releases>.

## C tools

These are front ends that read C source (or the LLVM IR a C compiler
produces) and check it with one or more of the techniques above; VeriFast
handles Rust too, so it's here with a pointer from the Rust section.

### Frama-C

This is what we used in this repository as a demonstration.

- <https://frama-c.com/>. LGPL-2.1 (opam metadata). Actively maintained;
  we use Frama-C 33.0.
- A platform of plug-ins over one C front end, with specifications in
  ACSL (special comments). The main analyzers:
  - **WP**: deductive proof of ACSL contracts, sending goals to
    [Why3](#why3) (and hence [Alt-Ergo](#alt-ergo), [Z3](#z3),
    [cvc5](#cvc5), [Rocq](#rocq), and others). It has a
    [result cache](#result-caches).
  - **Eva**: abstract interpretation. Its page says "alarms are emitted
    for all the operations that could lead to a run-time error", so no
    alarms means no runtime errors of those kinds.
  - **E-ACSL**: turns ACSL specs into runtime checks.
- Pros: mature and widely used; ACSL is a reasonable spec language;
  handles GNU C with `-machdep gcc_x86_64`; WP and Eva can share specs;
  prior Linux kernel work (VerKer proved kernel `lib/string.c` functions).
- Cons: WP and Eva are sequential only (Eva's page: "Only sequential
  code can be analyzed at this time", and Eva doesn't support recursive
  calls). WP needs loop invariants. We hit real bugs: WP's experimental
  byte-level memory model has a `void *` arithmetic soundness bug, and
  its Rocq support needed repair (see the notebook).
- Kernel uses (good starting points):
  - The Ivannikov Institute for System Programming of the Russian Academy
    of Sciences (ISP RAS, Moscow) did the most sustained work. Because
    WP then couldn't handle kernel idioms such as `container_of` and
    pointer type reinterpretation, they built **AstraVer**, a
    Frama-C/Jessie/Why3 toolset for deductive verification of kernel code
    ([project](https://forge.ispras.ru/projects/astraver)). **AstraVer is
    now inactive** (see [inactive](#inactive-or-archived)), but the
    results stand. Their 2018
    [slides](https://linuxtesting.org/downloads/20180628-ssas-khoroshilov-astraver.pdf)
    describe proving Astra Linux's custom Linux Security Module (parsec,
    about 3,000 lines) free of runtime errors and compliant with its
    formal security policy model, assuming the rest of the kernel meets
    its specs and no concurrent access to data; they also show a kernel
    bug their work found (`clean_sort_range()` in `kernel/range.c`, fixed
    in 2010). Mandrykin and Khoroshilov,
    ["Towards Deductive Verification of Concurrent Linux Kernel Code with Jessie"](https://www.ispras.ru/en/publications/towards_deductive_verification_of_concurrent_linux_kernel_code_with_jessie.pdf),
    discusses extending this to concurrent code, which neither Frama-C
    nor Why3 then supported.
  - VerKer (also ISP RAS): ACSL specs and proofs for kernel library
    functions, mostly `lib/string.c`
    ([repository](https://github.com/evdenis/verker);
    [Efremov, Mandrykin, and Khoroshilov, ISoLA 2018](https://arxiv.org/abs/1809.00626)).
    The paper fully proved 23 of 26 functions with AstraVer; VerKer has
    since moved to stock WP, and its README reports 36 of 40 functions
    proved.
  - Lawall, Nishimura, and Lozi, "Should We Balance? Towards Formal
    Verification of the Linux Kernel Scheduler", SAS 2024
    ([DOI](https://doi.org/10.1007/978-3-031-74776-2_8)): WP on the
    scheduler's `should_we_balance()`, and whether specs can be maintained
    as the kernel evolves. A follow-up on `select_idle_core()` and its
    complex iterators
    ([2025, HAL](https://inria.hal.science/hal-05337063v1/document)).
    Their method, stubbing external functions with dummy C definitions, is
    summarized in a
    [Frama-C Days 2024 talk](https://frama-c.com/download/publications/frama-c-days-2024/07-linux.pdf).
  - This repository: `hex2bin()`, `int_sqrt()`, and `ihex.h` (see the
    notebook).

### CBMC

- <https://github.com/diffblue/cbmc>, <https://www.cprover.org/cbmc/>.
  BSD 4-clause (note: the advertising clause makes it GPL-incompatible).
  Active.
- Bounded model checker for C and C++ (C89 through C23 and most GCC
  extensions). It checks array bounds, pointer safety, undefined behavior
  variants, and user assertions by unwinding loops and passing the result
  to a solver.
- Pros: highly automatic; bit-precise; strong for memory safety of small
  units; used industrially (e.g., AWS); [Kani](#kani) builds on it.
- Cons: **bounded**: loops are unwound, so a result covers only that
  depth unless the bound covers every iteration. It supports function and
  loop contracts (invariants and decreases clauses) to go beyond that,
  but its documentation page doesn't state their maturity. Large code
  can overwhelm the solver.
- Kernel use: Liang, McKenney, Kroening, and Melham, "Verification of
  the Tree-Based Hierarchical Read-Copy Update in the Linux Kernel", DATE
  2018 ([arXiv 1610.03052](https://arxiv.org/abs/1610.03052)). CBMC on a
  model built from Tree RCU's C source (Linux 4.3.6). It shows both sides:
  it worked on real concurrent kernel code, but the authors had to remove
  irrelevant functionality and trivialize the tree-traversal loops, and
  one check took CBMC over 9 hours (I took these details from a search
  summary of the paper, not the paper itself).

### ESBMC

- <https://github.com/esbmc/esbmc>, <https://esbmc.org/>. Its own code is
  Apache-2.0, but it's based on CBMC (BSD 4-clause), and its COPYING warns
  that several optional SMT solvers it can link against (e.g., MathSAT,
  Yices builds) are non-commercial. Active.
- Context-bounded model checker for single- and multithreaded C, C++,
  CUDA, Python, Rust, Solidity, and more. It implements incremental BMC and
  k-induction, and explores thread interleavings for pthread programs.
- Pros: k-induction can give unbounded proofs for some loops; handles
  some concurrency; accepted as a tool for the Rust standard library
  verification challenge.
- Cons: still fundamentally bounded for most programs; the interleaving
  exploration is also bounded; license needs care if you pick a solver.
- Kernel use: an ICCE 2026 paper from ESBMC's group checks memory safety
  of Linux device drivers (kernels 4.19, 5.10, and 6.1) with an
  ESBMC-based framework, leaving interrupt-driven execution and driver
  life cycles to future work
  ([PDF](https://ssvlab.github.io/lucasccordeiro/papers/icce2026.pdf));
  an artifact applies ESBMC to two Linux CXL driver functions
  ([Zenodo](https://zenodo.org/records/13692742)). I only read search
  summaries of these.

### CPAchecker and Klever

- CPAchecker: <https://github.com/sosy-lab/cpachecker>,
  <https://cpachecker.sosy-lab.org/>. Apache-2.0. Active.
  - Configurable software model checker for C: predicate abstraction,
    CEGAR, interpolation, and more.
- Klever: <https://github.com/ldv-klever/klever> (read-only mirror). It
  runs CPAchecker.
  Apache-2.0. **Low recent activity: the mirror's last commit was
  2026-04-27, and it has no GitHub releases** (its primary repository is
  on ISP RAS's forge, which I didn't check). Developed by ISP RAS (the same Moscow
  institute behind AstraVer and VerKer) as part of its Linux Driver
  Verification work (<http://linuxtesting.org/>).
  - A framework for applying software model checkers to large industrial
    GNU C code; it supports Linux kernel loadable modules and subsystems,
    generating environment models (how the kernel calls a driver).
  - Its README says it has found "several hundred" acknowledged Linux
    kernel bugs. The Linux Driver Verification project page lists bugs
    found by CPAchecker: <http://linuxtesting.org/results/ldv-cpachecker>.
    The [Klever paper](https://arxiv.org/abs/2309.16427) describes the
    approach and its problems at kernel scale (environment modeling,
    many versions and configurations, expert triage of results).
- Pros: the only tool family here with a long record on the kernel
  itself; automatic; handles the environment problem.
- Cons: checks rule-style properties (correct use of kernel APIs, memory
  safety), not functional correctness; results can be "unknown" or time
  out; Klever is a substantial installation.

### Ultimate

- <https://github.com/ultimate-pa/ultimate>. LGPLv3 with a linking
  exception. Active.
- A program analysis framework whose toolchains verify C programs against
  specifications (automata-based software model checking). It regularly
  competes in SV-COMP.
- Pros: automatic, unbounded when it succeeds.
- Cons: aimed at verification-competition-style properties; Java-based
  and research-oriented.

### SeaHorn and SMACK

- SeaHorn: <https://github.com/seahorn/seahorn>. BSD-style (CMU). Commits
  continue (last push 2026-11-30), but **its only GitHub release is from
  2015**, and it builds on LLVM 14. Abstract interpretation, SMT-based BMC, and
  CHC-based model checking (invariant inference). Its README says it's a
  research framework, not an out-of-the-box tool.
- SMACK: <https://github.com/smackers/smack>. MIT. Active. Translates
  LLVM IR into [Boogie](#boogie). **By default, verification is bounded** in loop
  iterations and recursion depth; unbounded support is "experimental".
- Pros: working on LLVM IR sidesteps C parsing issues.
- Cons: research tools; analyzing IR rather than source makes specs and
  results harder to relate to the source.

### IKOS, MOPSA, and Goblint

- IKOS: <https://github.com/NASA-SW-VnV/ikos>. NASA Open Source Agreement
  1.3 (OSI-approved, but the FSF considers it non-free; some projects may
  object). **Slow: last release v3.5 (2024-12-31), last push
  2026-05-31.** C and C++ via LLVM; proves the absence of
  runtime errors.
- MOPSA: <https://gitlab.com/mopsa/mopsa-analyzer>, <https://mopsa.lip6.fr/>.
  LGPL-3.0-or-later. Research platform for sound static analyzers for C and
  Python, with relational domains (octagons, polyhedra).
- Goblint: <https://github.com/goblint/analyzer>. MIT. Active. Static
  analysis framework for C; its documentation notes it ranked first in
  SV-COMP 2023's race detection category, which makes it one of the few
  OSS options aimed at multithreaded C.
- Pros: automatic; scale better than deductive tools.
- Cons: false alarms; prove only the absence of certain errors, not
  functional correctness.
- Kernel use: Vojdani et al., "Static race detection for device drivers:
  the Goblint approach", ASE 2016
  ([DOI](https://doi.org/10.1145/2970276.2970337)), a long effort on
  Linux driver locking idioms. A critique: the LR-Miner paper (USENIX
  Security 2024,
  [PDF](https://www.usenix.org/system/files/usenixsecurity24-li-tuo.pdf))
  says Goblint's assumption that all driver interface functions can run
  concurrently causes many false results, and that it hit many parse
  errors on Linux 5.17. (Search summaries; I didn't read these papers.)

### VeriFast

- <https://github.com/verifast/verifast>. MIT. Active.
- Modular verification of single- and **multithreaded** C, Rust, and Java
  using separation logic. You write predicates, lemma functions, and loop
  invariants; the README says verification time is "predictable and low"
  because the tool does little search.
- Pros: handles concurrency and fine-grained sharing; covers both
  languages; its README lists a proof of memory safety and thread safety
  of the Linux USB boot protocol keyboard driver
  ([example](https://github.com/verifast/verifast/tree/master/examples/usbkbd));
  used to solve Rust
  standard library verification challenges (`linked_list`, `RawVec`).
- Cons: heavy annotation burden; the README calls it a "research
  prototype"; needs an experienced user (or a good AI).

### VST

- <https://github.com/PrincetonUniversity/VST>. BSD 2-clause for VST
  itself. It uses CompCert's C front end and Clight semantics. CompCert as
  a whole is non-commercial (INRIA license), but the front-end files VST
  needs (including `cparser/`, `export/`, and the Clight semantics) are
  dual-licensed LGPL; the repository warns that its `compcert_new`
  subdirectory isn't.
- Separation logic in [Rocq](#rocq), connected to CompCert's semantics, so proofs
  are foundational (checked by Rocq's kernel).
- Pros: very small trusted base; handles concurrency; fvzlib uses it on
  zlib's `adler32.c`.
- Cons: the most labor-intensive option here; `goto` isn't directly
  supported (fvzlib plans a transformation for zlib's inflate).

### CN

- <https://github.com/rems-project/cn>. BSD 2-clause. Active.
- Verifies that C code is free of undefined behavior and meets
  separation-logic specifications of ownership and functional
  correctness, built on the Cerberus C semantics. It can also turn specs
  into runtime assertions to test them (Fulminate).
- Pros: designed for systems C; its POPL 2023 paper verified pKVM's buddy
  allocator (pre-existing code in the Linux kernel's arm64 hypervisor),
  and compares CN with Frama-C, RefinedC, and VeriFast.
- Cons: the 2023 paper says CN doesn't support concurrency (locks were
  commented out); research tool.

### RefinedC

- <https://gitlab.mpi-sws.org/iris/refinedc>. BSD 3-clause (per the
  RefinedRust README, which reuses it; I didn't read RefinedC's own file).
- Foundational, semi-automated verification of C via refined ownership
  types, implemented in [Rocq](#rocq) on Iris.
- Pros: foundational yet more automated than VST.
- Cons: research tool; requires Rocq/Iris expertise.

### AutoCorres2

- <https://www.isa-afp.org/entries/AutoCorres2.html>. BSD. Fork of the
  AutoCorres tool from the seL4 project, now in the Archive of Formal
  Proofs (Isabelle2025-1 release 2025-12-19).
- Parses C into [Isabelle](#isabelle)/HOL and produces simpler, proved-equivalent
  abstractions to reason about.
- Pros: seL4's verified-kernel heritage; foundational.
- Cons: supports a C subset (expanding); Isabelle expertise needed.

### CLean and LeanCP

These are very new Lean-based tools for C.

- **CLean** (<https://github.com/Certora/clean>): a CompCert fork that
  emits [Lean](#lean) 4 instead of Rocq, with a Lean port of Clight semantics and a
  separation logic. Certora used it (with LLMs writing most of about
  20,000 lines of proof) to prove memory safety and termination of zlib's
  `inflate_table()`
  ([blog, 2026-09-10](https://www.certora.com/blog/formally-verifying-zlib-memory-safety-with-lean)).
  Its LICENSE is CompCert's, so it's **not fully OSS**.
- **LeanCP**: a progress report (2026) on native C verification in Lean 4;
  I only saw a search summary.
- Why it matters: Lean has strong AI tooling momentum, and Rust tools
  (Aeneas, hax) also target Lean.

### KLEE

- <https://github.com/klee/klee>, NCSA license. Symbolic execution that
  generates tests; a bug-finding neighbor, useful alongside proofs, but
  not a proof tool.

## Rust tools

These are front ends that read Rust (usually via the compiler's internal
MIR representation, so they see code after type and borrow checking) and
check it with one of the techniques above; Rust's ownership rules often
make proofs easier than for equivalent C.

The Rust standard library verification challenge
(<https://github.com/model-checking/verify-rust-std>) currently accepts
Flux, ESBMC, Kani, KMIR, and VeriFast, so those have public evidence on
real, unsafe-heavy library code.

### Creusot

This is the Why3-based path we planned for Rust.

- <https://github.com/creusot-rs/creusot>. LGPL-2.1. Active (v0.16.0,
  2026-12-02).
- Deductive verifier: translates Rust to Coma, a [Why3](#why3)
  intermediate language, so it uses the same solvers and Rocq as our C work. By
  default it proves absence of panics, overflows, and assertion failures;
  with Pearlite specs, functional correctness.
- Pros: shares our back end; uses Rust's ownership to simplify proofs;
  used for a verified SAT solver (CreuSAT).
- Cons: originally safe Rust only; it now handles some raw-pointer code
  via ghost permission tokens, but the CPP 2026 paper describing them says
  their soundness isn't yet proved. Needs loop invariants. No concurrency
  that I found documented.

### Verus

- <https://github.com/verus-lang/verus>. MIT. Very active.
- SMT-based ([Z3](#z3)) verification of a subset of Rust, aimed at low-level
  systems code. Its feature list marks `loop`/`while` supported, `for`
  partial, unsafe blocks supported, raw pointers partial, thread spawn
  and join supported (via its own library), std `Mutex` not supported
  (verified locks instead), and async not supported.
- Pros: the most systems-oriented Rust verifier; used for verified OS
  components (Atmosphere, Asterinas's vostd, page tables, a memory
  allocator) and at AWS and Microsoft.
- Cons: you write code in Verus's dialect and use its library in place of
  some std types; only a subset of Rust. I found no use on Linux kernel
  code.

### Kani

- <https://github.com/model-checking/kani>. MIT or Apache-2.0. Active
  (0.68.0, 2026-09).
- Bit-precise model checker for Rust built on [CBMC](#cbmc). Checks undefined
  behavior, panics, overflows, assertions, and function contracts using
  harnesses much like tests.
- Pros: very easy to start; good for unsafe code; most solved Rust
  standard library challenges used it.
- Cons: **bounded**: loops are unwound unless you use loop contracts,
  which are unstable (`-Z loop-contracts`) and have documented soundness
  caveats (e.g., side effects in contracts aren't checked). **No
  concurrency**: its docs say concurrent code is compiled "as if it was
  sequential code". No inline assembly.

### Prusti

- <https://github.com/prusti/prusti>. MPL-2.0. Development continues (its
  toolchain is nightly-2026-08-15, and it publishes prerelease builds,
  most recently 2026-11-27), but **its last full release was 2023-08-22**.
- Deductive verifier built on ETH's [Viper](#viper) infrastructure; proves absence
  of panics and overflows, and contracts with loop invariants.
- Pros: good IDE integration; mature research.
- Cons: aimed at safe Rust (per the AWS blog listed below); one 2026
  comparison couldn't use it because it lacked support for Rust edition
  2024.

### Aeneas

- <https://github.com/AeneasVerif/aeneas>. Apache-2.0. Active.
- Translates Rust (via Charon) into pure functional code for
  [Lean](#lean), HOL4, F\*, or [Rocq](#rocq), where you prove properties. The README says Lean and HOL4
  are the most mature back ends.
- Pros: proofs in a full proof assistant (Lean); no memory reasoning
  needed for supported code.
- Cons: only "a subset of safe Rust"; **no unsafe code or concurrency
  yet**; some loop forms (`break` to an outer loop, `return` in nested
  loops) aren't supported yet.
- Kernel use: Runtime Verification,
  ["Verifying Linux's Rust Code: From Binder To Lean 4"](https://runtimeverification.com/blog/verifying-linux-rust-code-from-binder-to-lean4)
  (2026-08-05). Charon and Aeneas into Lean 4, with AI provers: proved
  that the deserializer of Binder (Android's IPC driver, in mainline
  Linux) returns a valid object or `EINVAL` and never panics, for all
  userspace input. Problems they hit: Aeneas lacks union support, so the
  union was re-modeled as a byte array pinned to the real layout by
  compile-time assertions, and `size_of` is an axiom. They also ran
  extraction over all 92k lines of kernel Rust; most whole-crate failures
  came from the unstubbed `kernel` crate. Repositories:
  [proofs](https://github.com/runtimeverification/kernel-rust-verification-spike),
  [coverage map](https://github.com/runtimeverification/kernel-rust-coverage-map).
  This is the most direct starting point I found for kernel Rust.

### hax

- <https://github.com/cryspen/hax> (now redirects to
  <https://github.com/pereq-dev/hax>). Apache-2.0. Active.
- Translates a large subset of Rust into [Lean](#lean), F\*, or
  [Rocq](#rocq) (and
  cryptography-specific tools).
- Pros: aimed at high-assurance (e.g., cryptographic) code.
- Cons: subset of Rust; translation-based, so you trust the translation.

### Flux

- <https://github.com/flux-rs/flux>. MIT. Active.
- Refinement type checker for Rust (refinements discharged by
  liquid-fixpoint and [Z3](#z3), per one comparison).
- Pros: lightweight; accepted for the Rust standard library challenge.
- Cons: refinement types express less than full contracts.

### Other Rust tools

- **[VeriFast](#verifast)**: see the C section; it handles Rust too, including unsafe
  code.
- **[ESBMC](#esbmc)**: see the C section; its README lists Rust.
- **RefinedRust** (<https://gitlab.mpi-sws.org/lgaeher/refinedrust-dev>,
  BSD 3-clause): foundational verification of safe and unsafe Rust in
  [Rocq](#rocq)/Iris.
- **rocq-of-rust** (<https://github.com/formal-land/rocq-of-rust>):
  translates Rust to [Rocq](#rocq). Rocq libraries are MIT, but the translator is
  **AGPL-3.0**, which some users avoid.
- **KMIR** (<https://github.com/runtimeverification/mir-semantics>,
  BSD 3-clause): a formal semantics of Rust's Stable MIR in the K
  Framework; accepted for the Rust standard library challenge.
- **Crux-MIR** (part of <https://github.com/GaloisInc/crucible>,
  BSD 3-clause): symbolic testing and verification of Rust via Galois's
  Crucible.
- **Gillian** (<https://github.com/GillianPlatform/Gillian>, BSD
  3-clause): a symbolic-execution platform; its main repository has a C
  instantiation (via CompCert C), and Gillian-Rust is a research
  extension described in
  [arXiv 2403.15122](https://arxiv.org/abs/2403.15122).
- **MIRAI**: abstract interpreter for Rust MIR. **Inactive: archived on
  GitHub (last push 2024-08-22)**; see [inactive](#inactive-or-archived).

## Back ends

Most front ends above don't prove anything themselves: they turn code
and specs into logical formulas and hand those to the general-purpose
provers below. Their licenses matter because a tool's whole chain must be
acceptable.

### Verification platforms

An intermediate verification language is a simple programming language
with specs, designed to be a translation target: a C or Rust front end
translates into it, and the platform generates the proof goals and sends
them to many solvers, so each front end doesn't have to.

#### Why3

- <https://www.why3.org/>. LGPL-2.1 (opam metadata). This is our core.
- Sends goals to many automatic provers ([Alt-Ergo](#alt-ergo),
  [cvc5](#cvc5), [Z3](#z3), Vampire, E, and more) and interactive ones
  ([Rocq](#rocq), [Isabelle](#isabelle), PVS). Front ends include
  [Frama-C](#frama-c)/WP, SPARK (Ada), and [Creusot](#creusot).
- Records what proved each goal in a [session](#proof-sessions-and-scripts).

#### Viper

- <https://github.com/viperproject> (e.g., the Silicon verifier, MPL-2.0).
  Built around separation-logic-style permissions. Used by
  [Prusti](#prusti) and by VerCors (C, Java, OpenCL, OpenMP).

#### Boogie

- <https://github.com/boogie-org/boogie>. MIT. Used by
  [SMACK](#seahorn-and-smack) and Dafny; it has
  [fine-grained result caching](#result-caches).

### SMT solvers

An SMT (satisfiability modulo theories) solver is an automatic prover:
given a logical formula over integers, bit vectors, arrays, and so on, it
either finds a counterexample or shows there's none, with no human help
(but it can time out).

#### Z3

- <https://github.com/Z3Prover/z3>. MIT. We use 4.13.3.
- Writes [Z3 proofs](#z3-proofs) in two forms (legacy proof terms and
  newer proof logs).

#### cvc5

- <https://github.com/cvc5/cvc5>. Modified BSD. We use 1.3.2 (1.4.2 is
  current).
- The most complete [proof certificate](#proof-certificates) support I
  found: writes [CPC](#cpc), [Alethe](#alethe), and [LFSC](#lfsc).

#### Alt-Ergo

- <https://github.com/OCamlPro/alt-ergo>. **Current versions are under
  the OCamlPro Non-Commercial License**. Version 2.4.x is available as
  `alt-ergo-free` under CeCILL-C, which is what we use.
- Doesn't write proof certificates, but can save
  [hints](#hints) for replay (unsat cores and the axioms it used).

#### veriT

- <https://www.verit-solver.org/>. BSD. Not one of our provers, but it's
  the original producer of [Alethe](#alethe) proofs, and Isabelle can
  replay them.

### Proof assistants

A proof assistant (or interactive theorem prover) checks proofs that a
human or AI writes step by step; it can prove things automated solvers
can't, and every proof is checked by a small, trusted kernel.

#### Rocq

- Formerly Coq, <https://github.com/rocq-prover/rocq>. LGPL-2.1. Used by
  [Frama-C](#frama-c)/WP (interactive goals), [VST](#vst),
  [RefinedC](#refinedc), RefinedRust, and the [Aeneas](#aeneas) and
  [hax](#hax) back ends. [SMTCoq](#reconstruction-in-proof-assistants)
  replays solver proofs in it.
- Kernel-adjacent use: proofs about the eBPF verifier's tracked numbers
  (tnums)
  ([repository](https://github.com/OpenSourceVerif/linux-ebpf-verifier-proofs));
  a related paper says its improved tnum multiplication replaced the
  kernel's in Linux 6.18
  ([arXiv 2609.39009](https://arxiv.org/abs/2609.39009); search summary
  only). As I understand it, these prove properties of a Rocq model of
  the algorithms, not of the kernel's C directly.

#### Lean

- Lean 4, <https://github.com/leanprover/lean4>. Apache-2.0. Back end for
  [Aeneas](#aeneas), [hax](#hax), and [CLean](#clean-and-leancp).
  [Logos](#logos) and [lean-smt](#reconstruction-in-proof-assistants)
  check or replay [CPC](#cpc) proofs in it.

#### Isabelle

- Isabelle/HOL, <https://isabelle.in.tum.de/>. BSD-style. Used by seL4 and
  [AutoCorres2](#autocorres2); its `smt` method
  [replays](#reconstruction-in-proof-assistants) Z3 and Alethe proofs.

## Trusting and reusing proofs

A proof is only as trustworthy as the tools that produced it, and code
changes, so practical use needs ways to recheck proofs independently and
to avoid redoing work. This section covers both, because the same records
serve both purposes.

### Tool bugs

Every tool in the chain can have bugs, and some bugs make false claims
"prove":

- SMT solvers: Winterer, Zhang, and Su, "Validating SMT Solvers via
  Semantic Fusion", PLDI 2020
  ([DOI](https://doi.org/10.1145/3385412.3385985)), found 45 confirmed
  bugs in Z3 and CVC4 in four months, 29 of them soundness bugs (wrong
  answers). Their project page (last modified 2022-09-29) counts 1,199
  Z3 bugs and 465 CVC4/cvc5 bugs found by their fuzzers, including 386
  and 77 soundness bugs, most since fixed
  ([Project Yin-Yang](https://testsmt.github.io/)).
- Front ends: we found a soundness bug in Frama-C/WP's byte-level memory
  model (`void *` arithmetic), and WP's Rocq support needed repair (see
  the [lab notebook](lab-notebook.md)).
- Checkers too: a 2026 Z3 pull request fixed a soundness gap in Z3's own
  proof-log checker
  ([#11248](https://github.com/Z3Prover/z3/pull/11248)).

Ways to reduce the risk, roughly from cheapest to strongest:

- Use several solvers (we use [Alt-Ergo](#alt-ergo), [Z3](#z3), and
  [cvc5](#cvc5)) and, ideally, require more than one to agree. That
  helps against solver bugs, not front-end bugs.
- Run "smoke tests" that check the assumptions aren't contradictory (WP's
  `-wp-smoke-tests`), so a proof can't be vacuous.
- Keep [proof certificates](#proof-certificates) and check them with an
  independent checker, ideally one that is itself verified
  ([Logos](#logos), [cake_lpr](#drat-and-lrat)) or a proof assistant
  kernel. This removes the solver from the trusted base, but not the
  front end that generated the goal.
- Use foundational tools (e.g., [VST](#vst), [RefinedC](#refinedc), and
  [AutoCorres2](#autocorres2)), where the program semantics and the whole
  proof are checked by a proof assistant kernel.

### Kinds of proof records

From coarsest to finest, these are the kinds of records tools keep. The
coarse ones are tiny and make rechecking fast but trust the tool; the fine
ones are larger but can be checked independently.

1. [Result caches](#result-caches): "goal with this hash was proved by
   this prover in this time". Tens of bytes per goal.
2. [Proof sessions and scripts](#proof-sessions-and-scripts): which
   prover, options, and proof steps (tactics) proved each goal, so you can
   replay it and reattach it to a changed goal. Small, and meant to be
   kept in version control.
3. [Hints](#hints): unsat cores and lists of the axioms used, which help a
   solver re-find a proof quickly, including for a slightly changed goal.
4. [Proof-assistant build files](#proof-assistant-build-files): compiled,
   kernel-checked proofs (Rocq `.vo`, Lean `.olean`).
5. [Proof certificates](#proof-certificates): every reasoning step, so a
   separate checker can confirm the proof without trusting the solver.

### Result caches

A result cache maps a hash of each proof goal to the outcome, so an
unchanged goal isn't sent to a prover again:

- **Frama-C/WP** has a built-in cache (`-wp-cache` with modes `none`,
  `update` (the default), `replay`, `rebuild`, `offline`, and `cleanup`,
  stored in the session directory or `-wp-cache-dir`). Each entry is a
  small JSON file, e.g., `{ "prover": "Alt-Ergo:2.4.3", "verdict":
  "timeout", "time": 30 }`. Our `ihex-fixed2` run left 147 entries
  totaling 9.3 KB. We currently run with `-wp-cache none` so every check
  really reruns the provers; the `offline` mode would instead let you
  confirm results quickly without any prover installed, trusting the
  cache.
- **Boogie and Dafny**: Leino and Wüstholz, "Fine-Grained Caching of
  Verification Results", CAV 2015
  ([DOI](https://doi.org/10.1007/978-3-319-21690-4_22)), reuse results for
  the parts of a procedure an edit didn't affect, not just unchanged whole
  goals.
- **Proof-assistant projects** do the same at file or declaration level;
  iCoq (Celik, Palmskog, and Gligoric, ASE 2017,
  [ACM](https://dl.acm.org/doi/10.5555/3155562.3155588)) tracks
  fine-grained dependencies to recheck only affected Rocq proofs (for
  use in CI), and reported up to 10 times faster checking than from
  scratch.

A result cache is only as trustworthy as whoever wrote it, so it's for
speed, not assurance.

### Proof sessions and scripts

These record *how* each goal was proved, so it can be replayed (and
re-found when the code changes slightly):

- **[Why3](#why3) sessions** (`why3session.xml` plus a shapes file):
  the transformations and provers used for each goal, with limits and
  results. `why3 replay` reruns them and exits nonzero if anything
  changed. When the source changes, Why3 *merges* the old session with the
  new goals, matching goals by their "shape", so proofs attach to goals
  that only moved or changed slightly; attempts on changed goals are
  marked obsolete and rerun
  ([manual](https://www.why3.org/doc/manpages.html)).
- **Frama-C/WP** keeps scripts of its interactive tactics and Rocq proofs
  in its session directory; ours are in
  `proofs/*/wp-session/interactive/`. WP's `-wp-prover script` and `tip`
  modes replay them.
- **Proof assistant sources** (Rocq `.v`, Lean `.lean`, Isabelle `.thy`)
  are themselves the scripts.

### Hints

Hints don't prove anything by themselves, but they make re-proving fast
and robust:

- **Unsat cores**: the subset of hypotheses a solver actually needed. If
  you keep the core, a later run can give the solver only those, which is
  often much faster, and still works if unrelated hypotheses change. cvc5
  and Z3 support them through standard SMT-LIB commands.
- **[Alt-Ergo](#alt-ergo)** 2.4.3 can save the axioms and predicates it
  used in a `.used` file (`--save-used-context`) and later replay with
  just those (`--replay-used-context`). Its unsat-core support is marked
  "experimental", and per its online documentation works only with its
  default Tableaux SAT solver.

### Proof-assistant build files

Proof assistants compile proof sources into checked binary files: Rocq
`.vo` files and Lean `.olean` files. Large projects share these as a
download cache keyed by version; e.g., Lean's Mathlib provides `lake exe
cache get` so users needn't spend about an hour rebuilding it (one user
reported about 8 GB of disk for Mathlib and its build cache; I didn't
verify that). Lean's `lean4checker` (**archived on GitHub in 2026**;
newer Lean toolchains have a `leanchecker` command) replays the declarations in
`.olean` files through the kernel to detect tampering (its documentation
says it's "not an external verifier").

### Proof certificates

A proof certificate records every reasoning step of a solver's proof in a
documented format, so a much simpler, separate *checker* can confirm it
without trusting (or even running) the solver. These terms vary: "proof
certificate", "proof object", "proof log", and "proof trace" all appear.

#### CPC

- The Cooperating Proof Calculus, cvc5's native, most complete format
  ([docs](https://cvc5.github.io/docs/latest/proofs/output_cpc.html)). Its
  rules are formally defined in Eunoia, a logical framework (`Cpc.eo` in
  the cvc5 repository).
- Written by: [cvc5](#cvc5) (`--dump-proofs --proof-format-mode=cpc`;
  `--proof-granularity=dsl-rewrite` for full detail).
- Read by: [Ethos](#ethos) and [Logos](#logos); lean-smt
  [replays](#reconstruction-in-proof-assistants) it in Lean.
- Unsupported steps appear as explicit `trust` steps, which checkers
  report (Ethos says `incomplete` rather than `correct`). cvc5's CI
  requires proofs from its "safe" builds to have none.
- In our test, this was the only format that was both complete and
  independently checked on all our goals; see
  [our measurements](#our-measurements).

#### Alethe

- A solver-independent proof format based on SMT-LIB, mixing coarse and
  fine-grained steps; first implemented in veriT
  ([specification](https://github.com/alethe-proofs/specification);
  [extended abstract, arXiv 2107.02354](https://arxiv.org/abs/2107.02354)).
- Written by: [veriT](#verit) and [cvc5](#cvc5)
  (`--proof-format-mode=alethe`). cvc5's Alethe output supports
  uninterpreted functions, linear arithmetic, bit-vectors, and parts of
  strings; steps it can't translate become `hole` steps, which aren't
  checked
  ([docs](https://cvc5.github.io/docs/latest/proofs/output_alethe.html)).
- Read by: [Carcara](#carcara);
  [Isabelle and SMTCoq](#reconstruction-in-proof-assistants) replay it.
- In our test, cvc5 couldn't produce Alethe for 27 of 33 goals, and the
  other 6 all had holes.

#### LFSC

- The Logical Framework with Side Conditions, an older cvc5 (and CVC4)
  format, checked by the `lfscc` checker
  ([repository](https://github.com/cvc5/LFSC), BSD). **Inactive: the
  checker was last updated 2023-09-14.**
  cvc5's documentation now lists [CPC](#cpc) and [Alethe](#alethe) as its
  proof formats, so I think LFSC is legacy. In our test, cvc5 wrote LFSC
  for 32 of 33 goals, but all contained trusted steps.

#### Z3 proofs

- [Z3](#z3) has two kinds
  ([proof logs guide](https://microsoft.github.io/z3guide/programming/Proof%20Logs/)):
  - **Legacy proof terms** (`proof=true`, then `(get-proof)`): a tree of
    inference steps, supported since 2008, which [Isabelle](#isabelle)
    can replay. Some steps are coarse, and I know of no standalone
    checker. In our test Z3 produced them for 31 of 33 goals.
  - **Proof logs** (Z3 4.12 and later, with its newer `sat.euf` core):
    a sequence of `assume`, `infer`, and `del` clauses with hints. Z3
    checks them itself (`solver.proof.check`), partly by calling the SMT
    solver again, so that isn't independent. A 2026 pull request adds
    clause-proof checking in F\* with verified elaboration
    ([#11264](https://github.com/Z3Prover/z3/pull/11264)), and there's a
    small third-party Lean checker
    ([z3-to-lean](https://github.com/pmatos/z3-to-lean)).

#### DRAT and LRAT

- The standard certificate formats for pure SAT (Boolean) solvers; DRAT
  lists derived clauses, and LRAT adds hints that make checking fast and
  simple. The SAT Competition has long required DRAT proofs for
  "unsatisfiable" answers.
- Written by: SAT solvers such as CaDiCaL (and [Z3](#z3) for pure SAT
  problems).
- Read by: [drat-trim](https://github.com/marijnheule/drat-trim) (MIT;
  checks DRAT and converts it to LRAT) and
  [cake_lpr](https://github.com/tanyongkiam/cake_lpr), a checker verified
  down to machine code in CakeML (Tan, Heule, and Myreen, TACAS 2021,
  [PDF](https://www.cs.cmu.edu/~mheule/publications/LPR-TACAS.pdf)).
- They matter to us indirectly: bounded model checkers such as
  [CBMC](#cbmc) and [Kani](#kani) reduce to SAT, so a SAT certificate could
  back their results. They can be huge (see [sizes](#certificate-sizes)).

#### Ethos

- <https://github.com/cvc5/ethos>. BSD. A C++ checker for proofs in any
  calculus defined in Eunoia, including [CPC](#cpc). Use the Ethos version
  your cvc5 version pins (`contrib/get-ethos-checker`); for cvc5 1.3.2
  that's Ethos 0.2.2. We used it in [our measurements](#our-measurements).

#### Logos

- <https://github.com/cvc5/logos>. BSD. A [CPC](#cpc) checker written in
  [Lean](#lean) whose soundness is *proved* in Lean against a Lean
  formalization of SMT-LIB semantics. It covers proofs from cvc5's "safe"
  builds (cvc5 1.4 or later), with documented differences from full
  SMT-LIB (e.g., arrays). This is the strongest assurance for SMT results
  I found.

#### Carcara

- <https://github.com/ufmg-smite/carcara>. Apache-2.0. A fast checker and
  elaborator (it can fill in coarse steps) for [Alethe](#alethe) proofs,
  written in Rust (TACAS 2023).

#### Reconstruction in proof assistants

Instead of a standalone checker, a proof assistant can *replay* a
solver's proof inside its own kernel:

- [Isabelle](#isabelle)'s `smt` method replays [Z3 proofs](#z3-proofs)
  and veriT's [Alethe](#alethe) proofs (Schurr, Fleury, and Desharnais,
  CADE 2021).
- [SMTCoq](https://github.com/smtcoq/smtcoq) (CeCILL-C) does this in
  [Rocq](#rocq) for SAT and SMT certificates, including Alethe from veriT
  and cvc5 per later work.
- [lean-smt](https://github.com/ufmg-smite/lean-smt) (Apache-2.0) does it
  in [Lean](#lean) for [CPC](#cpc). Its CAV 2025 paper reports replaying
  71% of the cvc5 proofs in its benchmark set, versus 98% checked by
  [Ethos](#ethos)
  ([arXiv 2505.15796](https://arxiv.org/abs/2505.15796); I took these
  numbers from a search summary of the paper, not its abstract).

#### Format support summary

| Format | Written by | Read (checked or replayed) by |
| --- | --- | --- |
| [CPC](#cpc) | [cvc5](#cvc5) | [Ethos](#ethos), [Logos](#logos), lean-smt |
| [Alethe](#alethe) | [veriT](#verit), [cvc5](#cvc5) (partial) | [Carcara](#carcara), Isabelle, SMTCoq |
| [LFSC](#lfsc) | [cvc5](#cvc5), CVC4 | lfscc |
| [Z3 proof terms](#z3-proofs) | [Z3](#z3) | Isabelle |
| [Z3 proof logs](#z3-proofs) | [Z3](#z3) 4.12+ | Z3 itself, z3-to-lean, F\* (new) |
| [DRAT, LRAT](#drat-and-lrat) | SAT solvers, [Z3](#z3) (SAT only) | drat-trim, cake_lpr |
| Unsat cores, `.used` | [cvc5](#cvc5), [Z3](#z3), [Alt-Ergo](#alt-ergo) | the same solvers (as [hints](#hints)) |

### Our measurements

On 2026-12-06 I (Claude) ran this on `hex2bin()` (81 WP goals; WP itself
proved 48, leaving the rest for solvers), keeping the SMT-LIB files Why3
sent to the solvers (`-wp-why3-opt=--debug=call_prover`). cvc5 1.3.2
alone proved 33 of them, and for those:

- Goal files: 38 to 75 KB each (median 68 KB), mostly WP's library of
  definitions, not the goal itself.
- [CPC](#cpc): 33 of 33 certificates, none with trust steps. 38 to 644 KB
  each (median 115 KB; 0.8 to 8.8 times the goal file, median 1.7). All 33
  total 4.3 MB, or 0.8 MB with gzip. [Ethos](#ethos) 0.2.2 checked every
  one as `correct` in 0.03 to 0.17 s each (1.6 s total).
- [Alethe](#alethe): only 6 of 33 (the rest failed with "Proof unsupported
  by Alethe: contains operator DUMMY_SKOLEM"), and all 6 had 6 to 61
  unchecked `hole` steps; 46 to 152 KB.
- [LFSC](#lfsc): 32 of 33, all with trusted steps; 30 to 234 KB (median
  60 KB).
- [Z3 proof terms](#z3-proofs): 31 of 33 within 60 s; 2 to 125 KB
  (median 35 KB). Not checked.
- Cost: on the largest proof, cvc5 took 9.4 s without proof production
  and 14.2 s with it (one sample, run standalone without Why3's usual
  options).

So for this kind of code, complete, independently checked certificates
are already practical with cvc5 and Ethos, at a size comparable to the
goals.

### Certificate sizes

Broad ranges, from our data and published reports:

- **Result caches**: tens of bytes per goal (WP's entries are about 60
  bytes).
- **Sessions and scripts**: kilobytes per function.
- **SMT certificates for small functions**: tens to hundreds of KB per
  goal, around 1 to 10 times the goal's size ([ours](#our-measurements)).
  They compress well (about 5 times with gzip).
- **SAT certificates for hard problems**: gigabytes to terabytes. A 2022
  SAT Competition instance had a 21 GB DRAT proof (70 GB as LRAT)
  ([Pollitt, Fleury, and Biere, 2023](https://cca.informatik.uni-freiburg.de/papers/PollittFleuryBiere-MBMV23.pdf)),
  and the proof that the packing chromatic number of the grid is 15 used
  34 TB of compressed DRAT (122 TB of LRAT)
  ([arXiv 2301.09757](https://arxiv.org/abs/2301.09757)). These are
  extreme math problems, not typical program goals.
- **Proof-assistant libraries**: gigabytes of build files for the largest
  (Mathlib).

### Proofs and the source repository

I found no standard for this, but these practices are well supported:

- **Keep specs and proof sources with the code they verify**, in the same
  repository (or pinned to exact code versions), and recheck them on
  every change in CI. Amazon's s2n TLS library does this: "At each change
  to the code, proofs are automatically re-established with little to no
  interaction from the developers" (Chudnov et al., "Continuous Formal
  Verification of Amazon s2n", CAV 2018,
  [DOI](https://doi.org/10.1007/978-3-319-96142-2_26)). The Rust standard
  library challenge reruns its Kani harnesses on every change too (per
  the [Kani paper](https://arxiv.org/abs/2607.01504), as summarized by a
  search).
- **Commit what humans or AI write; don't commit what tools regenerate.**
  Specs, loop invariants, lemmas, proof scripts, and sessions belong in
  version control: they're small, reviewable, and needed to replay.
  [Result caches](#result-caches), [build files](#proof-assistant-build-files),
  and [certificates](#proof-certificates) are derived artifacts: store
  them outside the source tree, keyed by a hash of their inputs (as WP's
  cache and Mathlib's download cache do), or publish certificates with a
  release so others can check them without rerunning solvers.
- **Pin tool versions**, since a proof that works with one solver version
  may time out with the next. (This repository's `tools/check-tools.sh`
  refuses to run with unexpected versions.) Certificates make this less
  critical: once you have one, it doesn't depend on the solver's
  heuristics.
- **Recheck only what changed, but sometimes recheck everything.**
  Selective rechecking ([result caches](#result-caches), Why3's session
  merging, iCoq) makes CI fast; a periodic full run with no cache catches
  stale or wrong cache entries.
- **Expect proof maintenance to be the real cost.** Ringer et al., "QED
  at Large: A Survey of Engineering of Formally Verified Software", 2019
  ([arXiv 2003.06458](https://arxiv.org/abs/2003.06458)), surveys proof
  engineering and says it is "particularly far behind software engineering
  with respect to maintenance". Lawall et al.'s kernel scheduler work
  (see [Frama-C](#frama-c)) studies exactly this question for the kernel.

## Closed source tools

These are proprietary tools, some widely used in safety-critical
industries. These may be good, but I don't think they're acceptable as a required
dependency for most OSS projects, so I haven't examined them closely.
Descriptions are from vendor or secondary sources.

- **Astrée** (AbsInt): sound abstract interpretation of C (runtime errors,
  data races); industrial avionics heritage.
- **Polyspace Code Prover** (MathWorks): abstract interpretation for C,
  C++, and Ada to prove the absence of runtime errors.
- **TrustInSoft Analyzer**: derived from [Frama-C](#frama-c); its vendor claims sound,
  exhaustive analysis of C, C++, and Rust.
- **CompCert** (AbsInt/INRIA): a verified C compiler, non-commercial
  unless licensed. Not a verifier itself, but [VST](#vst),
  [CLean](#clean-and-leancp), and [Gillian-C](#other-rust-tools)
  build on its front end or semantics, so its license matters.
- **QCP** (Qualified C Programming,
  <https://github.com/QinxiangCao/QualifiedCProgramming>): separation-logic
  C verifier with Rocq and Lean back ends; its core binaries are
  proprietary (free only for non-commercial use by Chinese universities
  and research institutes), though some parts are MIT.

## Documents comparing tools

These are surveys, competitions, and side-by-side experiments that
compare several of the tools above; none is a complete, current
evaluation for our purposes.

- **Le Blanc and Lam, "Surveying the Rust Verification Landscape"**,
  arXiv 2410.01981, 2024 (a research proposal):
  <https://arxiv.org/abs/2410.01981>. Reviews Rust tools and techniques
  (e.g., Prusti's pledges versus Creusot's prophecies; Kani's bounded
  approach versus deductive tools).
- **provers-workshop**: <https://github.com/kalaninja/provers-workshop>.
  The same small Rust program verified with Creusot, Kani, Verus, Flux,
  Aeneas, hax, and VeriFast (Prusti was blocked), compared on trusted
  base, contract legibility, boundedness, repeatability, and how much
  ordinary Rust must change. The closest thing to a hands-on comparison
  I found.
- **Rust standard library verification challenge**:
  <https://github.com/model-checking/verify-rust-std>, with per-tool pages
  and a table of which tool solved which challenge. AWS's announcement
  summarizes Aeneas, Creusot, Kani, Prusti, and Verus:
  <https://aws.amazon.com/blogs/opensource/verify-the-safety-of-the-rust-standard-library/>.
- **Ho and Protzenko, "Aeneas: Rust Verification by Functional
  Translation"**, ICFP 2022, <https://dl.acm.org/doi/10.1145/3547647>.
  Includes a comparison table of Rust verification frameworks.
- **Alastair Reid, "Automatic Rust verification tools (2021)"**:
  <https://alastairreid.github.io/automatic-rust-verification-tools-2021/>.
  Dated, but a useful taxonomy (linters, interpreters, symbolic execution,
  model checkers, abstract interpreters).
- **Rust Formal Methods Interest Group**:
  <https://rust-formal-methods.github.io/>. Monthly talks on Rust tools;
  no tools table, but the meeting list is a good index.
- **SV-COMP** (International Competition on Software Verification):
  <https://sv-comp.sosy-lab.org/>. Annual head-to-head results for
  automatic C verifiers (and some Java) on a public benchmark set; the
  2026 results are published. It's the best comparison of the automatic C
  tools, though its properties (reachability, memory safety, overflow,
  termination, races) are simpler than full specs.
- **Pulte et al., "CN: Verifying Systems C Code with Separation-Logic
  Refinement Types"**, POPL 2023, <https://doi.org/10.1145/3571194>.
  Section 5 compares CN with Frama-C, RefinedC, and VeriFast.
- **Zakharov, Novikov, and Shchepetkov, "Klever: Verification Framework
  for Critical Industrial C Programs"**, arXiv 2309.16427, 2023:
  <https://arxiv.org/abs/2309.16427>. On applying model checkers to large
  C code such as kernels.
- **Kulik et al., "A Survey of Practical Formal Methods for Security"**,
  Formal Aspects of Computing 34(1), 2022,
  <https://doi.org/10.1145/3522582>. Broad (theorem proving, model
  checking, lightweight methods), not specific to C or Rust.

## Observations for an eventual evaluation

These are lessons from this survey that I think a real evaluation should
account for.

- Pick the property first. "No runtime errors" can be largely automatic
  (Eva, CPAchecker/Klever, bounded checkers with full bounds); "does what
  it should" needs deductive or proof-assistant tools and specs.
- Treat "bounded" results as strong testing unless the bound provably
  covers all iterations, and record which it was.
- Check the whole chain's licenses: CompCert-based tools, current
  Alt-Ergo, rocq-of-rust's translator, and some ESBMC solver choices
  each carry restrictions.
- Concurrency narrows the field to VeriFast, VST, Verus, and Iris-based
  tools for proofs.
- For the kernel specifically, CPAchecker/Klever has the longest track
  record for bug finding; Frama-C (with WP, or ISP RAS's AstraVer) has
  the most deductive proofs of kernel C (the parsec security module,
  VerKer, the scheduler work, and this repository); CBMC,
  ESBMC, Goblint, CN, and VeriFast each have kernel case studies; and
  Aeneas/Lean has the one kernel Rust proof I found (Binder). Each
  tool's section cites these, including the problems they reported.
- Plan for [trusting and reusing proofs](#trusting-and-reusing-proofs)
  early: whether a tool emits checkable [certificates](#proof-certificates)
  and supports [caching](#result-caches) and
  [replay](#proof-sessions-and-scripts) matters as much as what it can
  prove, once code changes.
- A fair evaluation would run several candidates on the same functions
  (e.g., this repository's `hex2bin`, `int_sqrt`, and `ihex.h`, plus a
  curl parser) and record setup time, AI and human effort, run time,
  trusted base, and what was actually proved.
