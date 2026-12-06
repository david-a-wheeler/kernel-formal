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
- [C tools](#c-tools)
- [Rust tools](#rust-tools)
- [Back ends: solvers, proof assistants, and intermediate languages](#back-ends-solvers-proof-assistants-and-intermediate-languages)
- [Closed source tools (brief)](#closed-source-tools-brief)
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

- **Deductive verification** (Frama-C/WP, Creusot, Verus, VeriFast,
  Prusti, CN, and others). You write a specification (preconditions and
  postconditions, usually as special comments or attributes), and the tool
  turns the code plus spec into logical formulas ("proof goals") for
  automated solvers or a proof assistant. It proves results for *all*
  inputs and any number of loop iterations, but *every loop needs a loop
  invariant* (a fact that holds on every iteration), which is often the
  hardest part. AI help with specs and invariants is a big part of what
  this repository is testing.
- **Translation to a proof assistant** (VST, AutoCorres2, RefinedC,
  Aeneas, hax, rocq-of-rust, CLean). The code becomes a model in a proof
  assistant (Rocq, Lean, Isabelle, HOL4, or F\*), where you can prove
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

- **Bounded model checking** (CBMC, ESBMC, Kani, SMACK by default).
  Mostly automatic; it unrolls loops and recursion up to a bound, then
  asks a SAT or SMT solver whether any execution can violate a check.
  *Serious limit:* by itself, it only checks executions within the bound.
  That's a complete proof only when the bound covers every possible
  iteration (e.g., a loop over a fixed-size buffer); otherwise, it's very
  thorough bug hunting, not a proof. Some of these tools add k-induction
  or loop contracts to get unbounded proofs. Also, large unrolled
  programs can be too big for the solver.
- **Software model checking with abstraction** (CPAchecker, Ultimate,
  SeaHorn). Automatic. It can prove properties without a loop bound by
  finding invariants itself, but on hard programs it may time out or
  answer "unknown". It usually checks simple properties (reachability of
  an error, memory safety), not full functional specs.
- **Abstract interpretation** (Frama-C Eva, IKOS, MOPSA, Goblint, and the
  closed Astrée). Automatic, and it scales to large code. It runs the
  program on approximate values (e.g., "an integer between 0 and 255")
  and is designed to report *every* possible runtime error of the kinds it
  checks, so a clean result proves their absence. *Limits:* false alarms
  (sometimes many) that someone must triage, and it proves the absence of
  runtime errors, not that the code does the right thing.
- **Symbolic execution for testing** (KLEE, Crux-MIR). It explores many
  paths automatically with symbolic inputs, but it's bug finding, not
  proof, unless every path is covered.

**Concurrency is a limit almost everywhere.** Most tools below handle only
sequential code. The kernel is heavily concurrent (interrupts, RCU,
per-CPU data, lock-free code) and has its own weak memory model, so
practical kernel work means picking sequential pieces (as this repository
does) or using one of the few concurrency-capable tools (VeriFast, VST,
Verus, and the Iris-based tools; ESBMC and Goblint for bug finding and
races). See the notebook's "Limits: concurrent code" section.

**Kernel and curl specifics.** The kernel is GNU C (statement expressions,
`typeof`, inline assembly, attributes) and huge, so a tool must parse GNU C
and work one function or module at a time with stubs for the rest. curl is
portable C, which is easier to parse, but it's also large and full of
callbacks and I/O. Every tool below needs a human (or AI) to decide what
the environment of the code under test looks like.

## C tools

These are front ends that read C source (or the LLVM IR a C compiler
produces) and check it with one or more of the techniques above; VeriFast
handles Rust too, so it's here with a pointer from the Rust section.

### Frama-C (WP, Eva, E-ACSL): what we use

- <https://frama-c.com/>. LGPL-2.1 (opam metadata). Actively maintained;
  we use Frama-C 33.0.
- A platform of plug-ins over one C front end, with specifications in
  ACSL (special comments). The main analyzers:
  - **WP**: deductive proof of ACSL contracts, sending goals to Why3 (and
    hence Alt-Ergo, Z3, cvc5, Rocq, and others).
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
    ([project](https://forge.ispras.ru/projects/astraver)). Their 2018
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
  units; used industrially (e.g., AWS); Kani builds on it.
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

### CPAchecker and Klever (used on the Linux kernel)

- CPAchecker: <https://github.com/sosy-lab/cpachecker>,
  <https://cpachecker.sosy-lab.org/>. Apache-2.0. Active.
  - Configurable software model checker for C: predicate abstraction,
    CEGAR, interpolation, and more.
- Klever: <https://github.com/ldv-klever/klever> (read-only mirror).
  Apache-2.0. Last push 2026-04. Developed by ISP RAS (the same Moscow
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

### Ultimate (Automizer and friends)

- <https://github.com/ultimate-pa/ultimate>. LGPLv3 with a linking
  exception. Active.
- A program analysis framework whose toolchains verify C programs against
  specifications (automata-based software model checking). It regularly
  competes in SV-COMP.
- Pros: automatic, unbounded when it succeeds.
- Cons: aimed at verification-competition-style properties; Java-based
  and research-oriented.

### SeaHorn and SMACK (LLVM-based)

- SeaHorn: <https://github.com/seahorn/seahorn>. BSD-style (CMU). Active.
  Builds on LLVM 14. Abstract interpretation, SMT-based BMC, and
  CHC-based model checking (invariant inference). Its README says it's a
  research framework, not an out-of-the-box tool.
- SMACK: <https://github.com/smackers/smack>. MIT. Active. Translates
  LLVM IR into Boogie. **By default, verification is bounded** in loop
  iterations and recursion depth; unbounded support is "experimental".
- Pros: working on LLVM IR sidesteps C parsing issues.
- Cons: research tools; analyzing IR rather than source makes specs and
  results harder to relate to the source.

### Abstract interpreters: IKOS, MOPSA, Goblint

- IKOS: <https://github.com/NASA-SW-VnV/ikos>. NASA Open Source Agreement
  1.3 (OSI-approved, but the FSF considers it non-free; some projects may
  object). Last push 2026-05. C and C++ via LLVM; proves the absence of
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

### VeriFast (C and Rust)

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

### VST (Verified Software Toolchain)

- <https://github.com/PrincetonUniversity/VST>. BSD 2-clause for VST
  itself. It uses CompCert's C front end and Clight semantics. CompCert as
  a whole is non-commercial (INRIA license), but the front-end files VST
  needs (including `cparser/`, `export/`, and the Clight semantics) are
  dual-licensed LGPL; the repository warns that its `compcert_new`
  subdirectory isn't.
- Separation logic in Rocq, connected to CompCert's semantics, so proofs
  are foundational (checked by Rocq's kernel).
- Pros: very small trusted base; handles concurrency; fvzlib uses it on
  zlib's `adler32.c`.
- Cons: the most labor-intensive option here; `goto` isn't directly
  supported (fvzlib plans a transformation for zlib's inflate).

### CN (with Cerberus)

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
  types, implemented in Rocq on Iris.
- Pros: foundational yet more automated than VST.
- Cons: research tool; requires Rocq/Iris expertise.

### Isabelle: AutoCorres2

- <https://www.isa-afp.org/entries/AutoCorres2.html>. BSD. Fork of the
  AutoCorres tool from the seL4 project, now in the Archive of Formal
  Proofs (Isabelle2025-1 release 2025-12-19).
- Parses C into Isabelle/HOL and produces simpler, proved-equivalent
  abstractions to reason about.
- Pros: seL4's verified-kernel heritage; foundational.
- Cons: supports a C subset (expanding); Isabelle expertise needed.

### Lean-based C verification (very new)

- **CLean** (<https://github.com/Certora/clean>): a CompCert fork that
  emits Lean 4 instead of Rocq, with a Lean port of Clight semantics and a
  separation logic. Certora used it (with LLMs writing most of about
  20,000 lines of proof) to prove memory safety and termination of zlib's
  `inflate_table()`
  ([blog, 2026-09-10](https://www.certora.com/blog/formally-verifying-zlib-memory-safety-with-lean)).
  Its LICENSE is CompCert's, so it's **not fully OSS**.
- **LeanCP**: a progress report (2026) on native C verification in Lean 4;
  I only saw a search summary.
- Why it matters: Lean has strong AI tooling momentum, and Rust tools
  (Aeneas, hax) also target Lean.

### Bug-finding neighbors (not proof)

- KLEE (<https://github.com/klee/klee>, NCSA): symbolic execution that
  generates tests. Useful alongside proofs, but not a proof tool.

## Rust tools

These are front ends that read Rust (usually via the compiler's internal
MIR representation, so they see code after type and borrow checking) and
check it with one of the techniques above; Rust's ownership rules often
make proofs easier than for equivalent C.

The Rust standard library verification challenge
(<https://github.com/model-checking/verify-rust-std>) currently accepts
Flux, ESBMC, Kani, KMIR, and VeriFast, so those have public evidence on
real, unsafe-heavy library code.

### Creusot: the Why3 path we planned for Rust

- <https://github.com/creusot-rs/creusot>. LGPL-2.1. Active (v0.16.0,
  2026-12-02).
- Deductive verifier: translates Rust to Coma, a Why3 intermediate
  language, so it uses the same solvers and Rocq as our C work. By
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
- SMT-based (Z3) verification of a subset of Rust, aimed at low-level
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
- Bit-precise model checker for Rust built on CBMC. Checks undefined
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
  toolchain is nightly-2026-08-15), but its last GitHub release was
  2023-08.
- Deductive verifier built on ETH's Viper infrastructure; proves absence
  of panics and overflows, and contracts with loop invariants.
- Pros: good IDE integration; mature research.
- Cons: aimed at safe Rust (per the AWS blog listed below); one 2026
  comparison couldn't use it because it lacked support for Rust edition
  2024.

### Aeneas (with Charon)

- <https://github.com/AeneasVerif/aeneas>. Apache-2.0. Active.
- Translates Rust (via Charon) into pure functional code for Lean, HOL4,
  F\*, or Rocq, where you prove properties. The README says Lean and HOL4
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
- Translates a large subset of Rust into Lean, F\*, or Rocq (and
  cryptography-specific tools).
- Pros: aimed at high-assurance (e.g., cryptographic) code.
- Cons: subset of Rust; translation-based, so you trust the translation.

### Flux

- <https://github.com/flux-rs/flux>. MIT. Active.
- Refinement type checker for Rust (refinements discharged by
  liquid-fixpoint and Z3, per one comparison).
- Pros: lightweight; accepted for the Rust standard library challenge.
- Cons: refinement types express less than full contracts.

### Other Rust tools

- **VeriFast**: see the C section; it handles Rust too, including unsafe
  code.
- **ESBMC**: see the C section; its README lists Rust.
- **RefinedRust** (<https://gitlab.mpi-sws.org/lgaeher/refinedrust-dev>,
  BSD 3-clause): foundational verification of safe and unsafe Rust in
  Rocq/Iris.
- **rocq-of-rust** (<https://github.com/formal-land/rocq-of-rust>):
  translates Rust to Rocq. Rocq libraries are MIT, but the translator is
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
- **MIRAI**: abstract interpreter for Rust MIR; **archived** in 2024.

## Back ends: solvers, proof assistants, and intermediate languages

Most front ends above don't prove anything themselves: they turn code
and specs into logical formulas and hand those to the general-purpose
provers below. Their licenses matter because a tool's whole chain must be
acceptable.

### Intermediate verification platforms

An intermediate verification language is a simple programming language
with specs, designed to be a translation target: a C or Rust front end
translates into it, and the platform generates the proof goals and sends
them to many solvers, so each front end doesn't have to.

- **Why3** (<https://www.why3.org/>): LGPL-2.1 (opam metadata). Sends
  goals to many automatic provers (Alt-Ergo, cvc5, Z3, Vampire, E, and
  more) and interactive ones (Rocq, Isabelle/HOL, PVS). Front ends include
  Frama-C/WP, SPARK, and Creusot. This is our core.
- **Viper** (<https://github.com/viperproject>, e.g., the Silicon
  verifier, MPL-2.0): separation-logic-style permissions. Used by Prusti
  and by VerCors (C, Java, OpenCL, OpenMP).
- **Boogie** (<https://github.com/boogie-org/boogie>, MIT): used by
  SMACK (and Dafny).

### SMT solvers

An SMT (satisfiability modulo theories) solver is an automatic prover:
given a logical formula over integers, bit vectors, arrays, and so on, it
either finds a counterexample or shows there's none, with no human help
(but it can time out).

- **Z3** (<https://github.com/Z3Prover/z3>): MIT.
- **cvc5** (<https://github.com/cvc5/cvc5>): modified BSD; can emit
  checkable proof certificates (see this repository's README).
- **Alt-Ergo** (<https://github.com/OCamlPro/alt-ergo>): **current
  versions are under the OCamlPro Non-Commercial License**. Version 2.4.x
  is available as `alt-ergo-free` under CeCILL-C, which is what we use.

### Proof assistants

A proof assistant (or interactive theorem prover) checks proofs that a
human or AI writes step by step; it can prove things automated solvers
can't, and every proof is checked by a small, trusted kernel.

- **Rocq** (formerly Coq, <https://github.com/rocq-prover/rocq>):
  LGPL-2.1. Used by Frama-C/WP (interactive goals), VST, RefinedC,
  RefinedRust, and Aeneas/hax back ends. Kernel-adjacent use: proofs
  about the eBPF verifier's tracked numbers (tnums)
  ([repository](https://github.com/OpenSourceVerif/linux-ebpf-verifier-proofs));
  a related paper says its improved tnum multiplication replaced the
  kernel's in Linux 6.18
  ([arXiv 2609.39009](https://arxiv.org/abs/2609.39009); search summary
  only). As I understand it, these prove properties of a Rocq model of
  the algorithms, not of the kernel's C directly.
- **Lean 4** (<https://github.com/leanprover/lean4>): Apache-2.0. Back end
  for Aeneas, hax, and CLean.
- **Isabelle/HOL** (<https://isabelle.in.tum.de/>): BSD-style. Used by
  seL4 and AutoCorres2.

## Closed source tools (brief)

These are proprietary tools, some widely used in safety-critical
industries. These may be good, but I don't think they're acceptable as a required
dependency for most OSS projects, so I haven't examined them closely.
Descriptions are from vendor or secondary sources.

- **Astrée** (AbsInt): sound abstract interpretation of C (runtime errors,
  data races); industrial avionics heritage.
- **Polyspace Code Prover** (MathWorks): abstract interpretation for C,
  C++, and Ada to prove the absence of runtime errors.
- **TrustInSoft Analyzer**: derived from Frama-C; its vendor claims sound,
  exhaustive analysis of C, C++, and Rust.
- **CompCert** (AbsInt/INRIA): a verified C compiler, non-commercial
  unless licensed. Not a verifier itself, but VST, CLean, and Gillian-C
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
- A fair evaluation would run several candidates on the same functions
  (e.g., this repository's `hex2bin`, `int_sqrt`, and `ihex.h`, plus a
  curl parser) and record setup time, AI and human effort, run time,
  trusted base, and what was actually proved.
