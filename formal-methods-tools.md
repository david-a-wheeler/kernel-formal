# Formal methods tools for existing large C and Rust open source software

David A. Wheeler (with Claude Code's help)

*Formal methods* use mathematics to specify what software should do and
to show that it does it. Formal methods tools apply this to code (or to
a model of it) and check the reasoning mechanically, so a result covers
*every* possible input and execution, not just the ones a test happened
to try. As Rushby put it in a report for the FAA and NASA, formal methods
let "complex behaviors" be "analyzed (by means of proofs), rather than
merely reviewed", and "in their totality, rather than merely sampled as
by testing or simulation" ("Formal Methods and the Certification of
Critical Systems", 1993,
[report page](https://www.csl.sri.com/papers/csl-93-7/)).

This document surveys formal methods tools that could plausibly be used
to prove properties of parts of large open source software (OSS)
programs written in C and Rust, such as the Linux kernel and curl. The
focus is on the *existing* code: tools that can work with it as it is,
not ones that assume you'll rewrite it from scratch in a verification
language or dialect. It's meant to help you choose: it describes the viable options and their key
pros and cons, and it says where the evidence is thin. It's *not* a
hands-on evaluation; that would need running the candidates on the
same code.

It also draws on the experiments in this repository, which used
Frama-C/WP for C, with Why3, the SMT solvers Alt-Ergo, Z3, and cvc5, and
the Rocq proof assistant underneath (see the [lab notebook](lab-notebook.md)).
Where this document says "we" or "our", it means those experiments; I
include that experience where it's relevant.

I emphasize OSS tools. Many OSS projects won't accept a proprietary tool
as a required dependency, so
[closed source tools get only a short section](#closed-source-tools).
Some "open" tools have licensing catches, and I note those.

**This is about proving, not general bug finding.** Most static
analyzers are *bug finders*: they report likely defects but can miss
real ones, so a clean report proves nothing. They're valuable, but
they're out of scope here; a few tools often used to find bugs are
included because they can also prove properties in some settings. See
[Bug finders](#bug-finders) for why, and for lists of bug finders.

[About this document](#about-this-document) explains how this was
checked.

## Contents

- [Summary](#summary)
- [Top candidates](#top-candidates-for-large-existing-code):
  [C](#top-candidates-for-c), [Rust](#top-candidates-for-rust),
  [which for which code](#which-candidate-for-which-code),
  [incompatible contract languages](#their-contract-languages-are-incompatible)
- [What kind of tool is it?](#what-kind-of-tool-is-it)
- [Maturity](#maturity): [more amenable](#more-amenable-to-real-world-use),
  [promising](#promising-and-maintained-but-younger-or-narrower),
  [research](#research-tools), [inactive](#inactive-or-archived),
  [activity snapshot](#activity-snapshot)
- [C tools](#c-tools)
  - [Deductive verifiers](#c-deductive-verifiers): [Frama-C](#frama-c),
    [VeriFast](#verifast), [CN](#cn)
  - [Proof-assistant based](#c-proof-assistant-based): [VST](#vst),
    [RefinedC](#refinedc), [AutoCorres2](#autocorres2), [CLean](#clean)
  - [Model checkers](#c-model-checkers): [CBMC](#cbmc), [ESBMC](#esbmc),
    [CPAchecker and Klever](#cpachecker-and-klever),
    [Ultimate](#ultimate), [SeaHorn and SMACK](#seahorn-and-smack),
    [GenMC and Dartagnan](#genmc-and-dartagnan)
  - [Abstract interpreters](#c-abstract-interpreters):
    [IKOS, MOPSA, and Goblint](#ikos-mopsa-and-goblint),
    [CodeHawk](#codehawk)
  - [Symbolic execution](#c-symbolic-execution): [SAW](#saw), [KLEE](#klee)
- [Rust tools](#rust-tools)
  - [Formal foundations](#rust-formal-foundations): [RustBelt](#rustbelt)
  - [Deductive verifiers](#rust-deductive-verifiers):
    [Creusot](#creusot), [Verus](#verus), [Prusti](#prusti),
    [Flux](#flux)
  - [Proof-assistant based](#rust-proof-assistant-based):
    [Aeneas](#aeneas), [Anneal](#anneal), [hax](#hax),
    [RefinedRust and rocq-of-rust](#refinedrust-and-rocq-of-rust)
  - [Model checkers](#rust-model-checkers): [Kani](#kani)
  - [Other Rust tools](#other-rust-tools)
- [Back ends](#back-ends)
  - [Verification platforms](#verification-platforms): [Why3](#why3),
    [Viper](#viper), [Boogie](#boogie)
  - [SMT solvers](#smt-solvers): [Z3](#z3), [cvc5](#cvc5),
    [Alt-Ergo](#alt-ergo), [veriT](#verit)
  - [Automated theorem provers](#automated-theorem-provers)
  - [SAT, Horn-clause, and specialized
    solvers](#sat-horn-clause-and-specialized-solvers)
  - [Interactive proof assistants](#interactive-proof-assistants):
    [Rocq](#rocq), [Lean](#lean), [Isabelle](#isabelle),
    [HOL4 and HOL Light](#hol4-and-hol-light), [F\*](#f)
- [Design-level tools](#design-level-tools): [TLA+](#tla),
  [SPIN](#spin), [P](#p), [Alloy](#alloy),
  [kernel memory model](#the-linux-kernel-memory-model-and-herd7)
- [Proving compiled code](#proving-compiled-code)
- [Generating verified code](#generating-verified-code)
- [Asking an AI for specs that capture intent](#asking-an-ai-for-specs-that-capture-intent)
- [Trusting proofs](#trusting-proofs):
  [not a perfect guarantee](#not-a-perfect-guarantee),
  [tool bugs and how to counter them](#tool-bugs-and-how-to-counter-them),
  [certificates](#proof-certificates) ([CPC](#cpc), [Alethe](#alethe),
  [LFSC](#lfsc), [Z3 proofs](#z3-proofs), [DRAT and LRAT](#drat-and-lrat);
  checkers [Ethos](#ethos), [Logos](#logos), [Carcara](#carcara), and
  [proof assistants](#reconstruction-in-proof-assistants);
  [summary](#format-support-summary)),
  [our measurements](#our-measurements), [sizes](#certificate-sizes),
  [compiling proofs for small, fast checkers](#compiling-proofs-for-small-fast-checkers),
  [future idea: Metamath](#future-idea-metamath)
- [Maintaining proofs](#maintaining-proofs):
  [why keep proof records](#why-keep-proof-records),
  [kinds of information](#kinds-of-proof-information),
  [result caches](#result-caches),
  [sessions and scripts](#proof-sessions-and-scripts), [hints](#hints),
  [build files](#proof-assistant-build-files),
  [what goes in the repository](#what-goes-in-the-main-repository)
- [Closed source tools](#closed-source-tools)
- [Large-scale efforts](#large-scale-efforts): [&Atlas](#atlas)
- [Proofs about zlib](#proofs-about-zlib)
- [Converting between C contract languages](#converting-between-c-contract-languages)
- [Other tools, briefly](#other-tools-briefly)
- [Bug finders](#bug-finders): [Infer](#infer)
- [Possible direction: Metamath as a proof target](#possible-direction-metamath-as-a-proof-target)
- [Related documents](#related-documents):
  [hands-on comparisons](#hands-on-comparisons),
  [competitions and challenges](#competitions-and-shared-challenges),
  [surveys](#surveys-and-comparison-tables),
  [experience reports](#experience-reports),
  [broader background](#broader-background)
- [Next steps for a real evaluation](#next-steps-for-a-real-evaluation)
- [About this document](#about-this-document)

## Summary

These are my main conclusions; the rest of the document gives the
evidence.

- **Decide what you need to prove first.** "Does the right thing"
  (functional correctness) needs [deductive verification or a proof
  assistant](#what-kind-of-tool-is-it), plus specifications (precise
  statements of what the code must do) and loop invariants (facts that
  hold on every loop iteration). "Has no runtime errors of these kinds"
  can often be shown much more automatically by abstract interpretation
  or model checking. Combining them is reasonable: automatic tools
  broadly, proofs where correctness matters. Even narrow proofs (e.g.,
  memory safety and no undefined behavior) counter whole classes of
  vulnerabilities; [&Atlas](#atlas) is attempting exactly that across
  open source C.
- **For C, I think [Frama-C](#frama-c) is the most practical base
  today.** It's been publicly released since 2008, its WP and Eva plug-ins are
  labeled "industrialized" by their developers, it parses GNU C, and it
  has the most deductive proofs of Linux kernel code. Expect occasional
  bugs and workarounds; we hit two. The other top candidates are
  [VeriFast](#verifast) (for concurrent and pointer-heavy code),
  [CBMC](#cbmc) (mature for bounded checks; it can also do unbounded
  proofs with loop contracts, though that mode is less tested), and the
  foundational routes [RefinedC](#refinedc) and
  [AutoCorres2](#autocorres2). [VST](#vst) and [CLean](#clean) are
  excluded, though not because of their own code: VST is BSD, and CLean's
  additions are LGPL. But both have a mandatory non-OSS component,
  CompCert's `clightgen`, which you need to translate your own C; see
  [top candidates](#top-candidates-for-large-existing-code). (Apart from
  Frama-C/WP and CBMC, I judged these from documentation and published
  uses, not hands-on comparison.) The candidates' contract languages are
  incompatible, but I don't think starting with ACSL is a
  mistake for sequential code; see
  [converting](#converting-between-c-contract-languages).
- **For Rust, [Verus](#verus) is the most active deductive verifier,
  [Creusot](#creusot) shares Frama-C/WP's Why3 back end (so one setup
  can cover C and Rust), and [Kani](#kani) is the easiest bounded
  checker.** The one Linux kernel Rust proof I found used
  [Aeneas](#aeneas) and Lean. [RustBelt](#rustbelt) is the machine-checked
  foundation for trusting safe Rust built on verified `unsafe` libraries.
- **"Bounded" isn't "proved".** Bounded model checkers only cover loop
  iterations up to a bound unless you add contracts (stated pre- and
  postconditions for functions or loops) or the bound provably
  covers every iteration. Record which kind of result you have.
- **Concurrency is the hardest gap.** Most tools are sequential only. A
  2025 study found that *sound* race-freedom verifiers (ones meant to
  report every possible data race) mostly couldn't analyze real-world C
  programs at all, and found *unsoundness* (missed races) in leading
  ones (see [Goblint](#ikos-mopsa-and-goblint)). Practical kernel work
  means picking sequential pieces and stating assumptions about
  concurrency. For concurrent *designs*, model checkers such as TLA+ and
  SPIN, and the kernel's own memory model, can help (see
  [design-level tools](#design-level-tools)).
- **Tools have bugs, and specs have mistakes.** Proof tools, even proof
  assistant kernels, have had *soundness* bugs (bugs that let them
  "prove" something false), yet in the studies I found, verified code
  held up far better than unverified code; see [not a perfect
  guarantee](#not-a-perfect-guarantee) and [tool bugs and how to counter
  them](#tool-bugs-and-how-to-counter-them). Plan for
  independent rechecking ([proof certificates](#proof-certificates),
  records of every proof step that a separate, simpler program can
  check; with [cvc5](#cvc5) and [Ethos](#ethos) this was already cheap
  for our goals), cross-checking with a second tool (which exposed many
  specification errors in AWS's CBMC proofs; see [CBMC](#cbmc)), and
  human review of specs.
- **Plan for change, and decide where proof material lives.** Recheck
  proofs in CI and cache results. Rather than freezing prover versions so
  proofs stay proved, I think you should record proofs in a form you can
  check without the prover (e.g., [certificates](#proof-certificates)),
  so you can keep upgrading provers; see [practices that apply wherever
  the proofs live](#what-goes-in-the-main-repository). Verification teams usually keep
  everything in the code's repository, but most retrofits (seL4's proofs,
  Rust std, and all the kernel proofs I found) live elsewhere. I think
  many projects would accept specs in their main repository but not
  proof aids or generated records; see [what goes in the main
  repository](#what-goes-in-the-main-repository).
  Keep proof records for two reasons: so a separate tool can recheck
  each proof, and so re-proving is fast, both for unchanged goals and
  for goals that changed a little; see [why keep proof
  records](#why-keep-proof-records).
  Proof maintenance, not first proof, is likely the main long-term cost:
  a kernel scheduler study found small code changes cheap to re-prove but
  algorithmic changes took months (see [Frama-C](#frama-c)).
- **Proofs about compiled code are becoming practical.** In 2026,
  AI-written proofs covered libsignal's AArch64 binary, RISC-V builds of
  123 OSS-Fuzz libraries, and the Linux kernel's zlib as compiled for
  x86, without trusting the compiler; see
  [Proving compiled code](#proving-compiled-code).
- **Check the whole chain's licenses.** CompCert-based tools (VST and
  CLean need CompCert's non-OSS `clightgen` to translate your C), current
  Alt-Ergo versions (the free version lags by years, and Creusot's
  installer fetches a non-free one; see [Alt-Ergo](#alt-ergo)),
  rocq-of-rust's translator, and some of ESBMC's optional solvers carry
  restrictions.

## Top candidates for large existing code

The point of this survey is to pick tools that can prove properties of
large, existing OSS programs such as the Linux kernel and curl. Being
able to prove anything in principle isn't enough (pencil and paper can
do that); a tool must work on the code you already have, at a cost you
can pay. A tool that's weaker in practice is weaker. By that test, I
think these are the plausible approaches today. Purely bounded or
automatic tools (e.g., [ESBMC](#esbmc) and Frama-C's Eva) complement
them, but they don't replace them for unbounded proofs of functional
correctness.

**These are judgments from documentation, papers, and published uses,
not from hands-on comparison.** Of the candidates below, we've only run
Frama-C/WP and CBMC ourselves. Comparing them on the same code would
take much more work, so it's left for later (see [next
steps](#next-steps-for-a-real-evaluation)).

### Top candidates for C

- **[Frama-C](#frama-c)/WP**: ACSL contracts and loop invariants in
  comments, proved mostly automatically by SMT solvers through
  [Why3](#why3), with [Rocq](#rocq) for what's left.
  - Strengths: parses GNU C; publicly released since 2008, with WP
    labeled "industrialized"; the most deductive proofs of Linux kernel
    code; the same spec language drives Eva (automatic runtime-error
    analysis) and E-ACSL (runtime checks).
  - Weaknesses: sequential only; no separation logic, so linked
    structures need many annotations; its byte-level memory model is
    experimental; we hit two bugs. You trust WP and the solvers, though
    you can recheck solver results (see [trusting
    proofs](#trusting-proofs)).
- **[VeriFast](#verifast)**: separation-logic annotations in comments,
  checked with little search.
  - Strengths: MIT; regular releases; handles **concurrency** and
    pointer ownership, which WP doesn't; one tool for C and Rust; a
    memory-safety and thread-safety proof of the Linux USB boot protocol
    keyboard driver; verification time its README calls "predictable and
    low".
  - Weaknesses: heavy annotation (the price of little search); its
    README calls it a "research prototype"; an ad hoc C semantics, per
    the CN paper; [Lawall et al.](https://doi.org/10.1007/978-3-031-74776-2_8)'s first attempt on kernel scheduler code
    "was unsuccessful due to parsing errors", though they "were quickly
    solved" (SAS 2024, §5, p. 212).
- **[CBMC](#cbmc)**: a model checker that's bounded by default, but with
  contracts (`__CPROVER_requires`, `__CPROVER_loop_invariant`, and
  related macros) it does unbounded proofs too.
  - Strengths: mature and widely used for bounded checks; parses GNU C;
    AWS keeps CBMC proofs in its repositories and checks them in CI; its
    usual pointer, bounds, and overflow checks stay on with loop
    contracts (in my tests); it has checked concurrent kernel code (Tree
    RCU), though only bounded and after heavy simplification; it shares
    its engine with [Kani](#kani) for Rust.
  - Weaknesses: its unbounded mode is less tested than its bounded one:
    its own 2023 tool paper lists "limited support for unbounded
    verification", loop contracts are rarely used in practice, and there
    are open soundness issues (see [CBMC](#cbmc)). Unbounded proof needs
    an extra `goto-instrument` step. No separation logic.
- **Foundational routes**: these translate C into a proof assistant's
  logic, so a small proof kernel checks every step and you trust much
  less code. They're the most labor-intensive, which is exactly where AI
  may help most. The top candidates:
  - **[RefinedC](#refinedc)** (Rocq and Iris):
    - Strengths: foundational yet automated; after translation its
      automation "takes over to prove user-defined function specs".
    - Weaknesses: research tool; its C semantics omits some C details,
      per the CN paper.
  - **[AutoCorres2](#autocorres2)** ([Isabelle](#isabelle)):
    - Strengths: BSD; maintained in the Archive of Formal Proofs (with a
      release for Isabelle2026); it produces
      simpler, proved-equivalent abstractions of the C code to reason
      about.
    - Weaknesses: a C subset that's still expanding.
  - **Lean:** I found no OSS route ready yet. The most promising OSS
    base I found is cerberus-lean, a Lean port of the Cerberus C
    semantics, but it has no program logic yet (see [other C and Lean
    options](#clean)).
  - **[VST](#vst), [CLean](#clean), and [&Atlas](#atlas) are omitted
    because they can't be used with only OSS,** for two different
    reasons. VST's and CLean's own code is OSS (BSD and LGPL), but both
    have a mandatory non-OSS dependency: translating your own C needs
    CompCert's `clightgen`, which uses passes available only under
    CompCert's non-commercial license. &Atlas's engine itself is
    proprietary. See [closed source tools](#closed-source-tools), which
    also covers ways out.
- **Worth watching: [CN](#cn).** It's designed for existing systems C and
  has verified pKVM's buddy allocator, which lives in the kernel tree,
  but it doesn't support concurrency, and [Lawall et al.](https://doi.org/10.1007/978-3-031-74776-2_8) found that "CN is
  not yet mature" (e.g., "it does not yet support specification formulas
  that contain multiple quantifiers"; SAS 2024, §5, p. 212).

### Top candidates for Rust

- **[Verus](#verus)**:
  - Strengths: the most active and most systems-oriented Rust verifier;
    verified OS components; users at AWS and Microsoft.
  - Weaknesses: you write code in its dialect, it supports a subset of
    Rust, and I found no use on kernel code. So using it on existing
    Rust means adapting the code, not just annotating it.
- **[Aeneas](#aeneas) with Lean**:
  - Strengths: the only Linux kernel Rust proof I found (Binder's
    deserializer); proofs are checked by Lean's kernel.
  - Weaknesses: a subset of safe Rust; no unsafe code or concurrency
    yet; its translation isn't proved sound.
- **[Creusot](#creusot)**:
  - Strengths: the same Why3 back end as Frama-C/WP, so one solver setup
    serves C and Rust.
  - Weaknesses: mainly safe Rust; a smaller user base; no documented
    concurrency support; its installer fetches non-free Alt-Ergo by
    default (see the license check below).
- **[Kani](#kani)**:
  - Strengths: the easiest checker to start with; backed by AWS; the main
    tool of the Rust standard library verification challenge.
  - Weaknesses: bounded by default; its loop contracts (for unbounded
    proofs) are still unstable; no concurrency.
- **[VeriFast](#verifast)** also covers Rust, including `unsafe` code.

**License check of the Rust candidates' toolchains** (2026-12-06). I
checked each tool's license and the solvers and translators it needs:

- **[Verus](#verus):** MIT; it uses [Z3](#z3) (MIT), and optionally
  Singular (GPL) for nonlinear arithmetic. All OSS.
- **[Aeneas](#aeneas):** Apache-2.0, as is
  [Charon](https://github.com/AeneasVerif/charon), its Rust front end;
  Lean is Apache-2.0. All OSS.
- **[Kani](#kani):** "distributed under the terms of both the MIT license
  and the Apache License (Version 2.0)"
  ([README](https://github.com/model-checking/kani), "License"); it runs
  [CBMC](#cbmc), whose
  [license](https://github.com/diffblue/cbmc/blob/develop/LICENSE) is
  4-clause BSD with an advertising clause. The FSF says that clause "does
  not render the software nonfree" but causes "practical problems,
  including incompatibility with the GNU GPL"
  ([FSF](https://www.gnu.org/licenses/license-list.html#OriginalBSD)).
  Kani runs CBMC as a separate program, so I don't think that matters
  here. All OSS.
- **[VeriFast](#verifast):** MIT. **[Flux](#flux):** MIT.
- **[Creusot](#creusot):** LGPL-2.1, with [Why3](#why3) (LGPL), but
  **its installer downloads Alt-Ergo 2.6.4**, which is under the OCamlPro
  Non-Commercial License (see [Alt-Ergo](#alt-ergo)). It has no option
  to leave out just Alt-Ergo: you can skip its whole prover-installation
  step, or use `--external alt-ergo` to substitute a binary you supply
  ([installer](https://github.com/creusot-rs/creusot/blob/4e12205061cec171306be512d6241f0a7b9a5f73/creusot-install/src/main.rs),
  [versions](https://github.com/creusot-rs/creusot/blob/4e12205061cec171306be512d6241f0a7b9a5f73/creusot-setup/src/tools_versions_urls.rs)).
  Its default Why3 strategy tries Alt-Ergo first, before Z3 and cvc5
  ([`creusot_why3.conf`](https://github.com/creusot-rs/creusot/blob/4e12205061cec171306be512d6241f0a7b9a5f73/creusot-install/creusot_why3.conf)).
  It also installs cvc5's GPL build and Colibri2 (LGPL-2.1), which are
  OSS. I think an OSS-only setup is possible (supply `alt-ergo-free` via
  `--external`, or install the provers yourself and drop Alt-Ergo from
  the strategy), but I haven't
  tested it, and its configuration expects Alt-Ergo 2.6's driver.
- **Others:** [rocq-of-rust](#refinedrust-and-rocq-of-rust)'s translator
  is AGPL-3.0, and I couldn't confirm RefinedRust's license (see their
  entry). Neither is a top candidate.

So every Rust top candidate is OSS; only Creusot needs care to avoid a
non-free solver.

### Which candidate for which code

This is my guidance from the evidence in this document, not from
hands-on comparison. Most real code mixes these kinds, so you may use
more than one tool, and the [contract languages differ](#their-contract-languages-are-incompatible).

| If the code is... | For C, I'd start with | For Rust, I'd start with | Evidence |
| ----------------- | --------------------- | ------------------------ | -------- |
| Sequential and mostly about values (parsers, encoders, string and arithmetic functions) | [Frama-C](#frama-c)/WP | [Verus](#verus) or [Creusot](#creusot); [Aeneas](#aeneas) if it fits its safe subset | our `hex2bin()`, `int_sqrt()`, and `ihex.h`; VerKer's kernel `lib/string.c`; Binder's deserializer (Aeneas) |
| Anywhere you want quick, broad checks for runtime errors, first | [CBMC](#cbmc) (bounded), or Frama-C's Eva | [Kani](#kani) (bounded) | AWS C Common and mlkem-native (CBMC); the Rust standard library challenge (Kani) |
| Memory safety and no undefined behavior, proved for all inputs | Frama-C/WP with `-wp-rte`, or CBMC with loop contracts | Verus, or Kani with (unstable) loop contracts | mlkem-native's CBMC contracts and invariants |
| Pointer-heavy data structures (lists, trees) | [VeriFast](#verifast); [RefinedC](#refinedc) if you want a foundational proof | VeriFast | Contiki's list module took about 1,700 lines of WP annotations for about 176 lines of C, because WP lacks separation logic |
| Concurrent (locks, shared state, interrupts) | VeriFast; CBMC on small, simplified models | VeriFast | VeriFast's keyboard driver proof ("memory safety and thread safety"); CBMC on Tree RCU (bounded, heavily simplified); WP, Eva, and CN are sequential only |
| Concurrent *designs* and memory ordering | the kernel memory model and herd7, TLA+, or SPIN | the same | see [design-level tools](#design-level-tools) |
| Where the smallest trusted base matters most | [AutoCorres2](#autocorres2) or RefinedC | Aeneas with Lean | foundational routes check every step in a proof assistant's kernel |

Some caveats. Frama-C/WP is the default for sequential C only because
it's the most mature; it gets expensive as soon as code manipulates
linked structures. For kernel code, that matters: much of the kernel is
pointer-heavy and concurrent, which points toward VeriFast, a tool we
haven't tried. And whichever you pick, start with narrow properties
(memory safety and no undefined behavior) before functional
correctness, since they need much less specification.

### Their contract languages are incompatible

Yes, it's annoying. Each tool has its own language for preconditions,
postconditions, and loop invariants, so specs written for one don't run
in another:

| Tool | Where specs go | A precondition |
| ---- | -------------- | -------------- |
| Frama-C ([ACSL](https://frama-c.com/html/acsl.html)) | `/*@ ... */` comments | `requires \valid_read(p);` ([our ihex proof](proofs/ihex-fixed2/ihex.c)) |
| VeriFast | `/*@ ... @*/` comments | `requires usb_kbd_alloc_mem_result(...) &*& ...` ([usbkbd](https://github.com/verifast/verifast/blob/master/examples/usbkbd/src/usbkbd_verified.c)) |
| CN | `/*@ ... @*/` comments | `requires rem(x, 2) == 0;` ([tutorial](https://rems-project.github.io/cn-tutorial/getting-started/tutorials/first-taste/)) |
| RefinedC | C attributes | `[[rc::args("int<u32>", ...)]]` ([README](https://gitlab.mpi-sws.org/iris/refinedc)) |
| CBMC | built-in macros | `__CPROVER_requires(cond)` ([docs](https://diffblue.github.io/cbmc/contracts-requires-ensures.html)) |
| VST | separate Rocq files | `PRE [ ... ] PROP (0 <= len <= ...)` ([fvzlib](https://github.com/peterallenwebb/fvzlib/blob/main/proofs/adler32/Contract.v)) |
| AutoCorres2, CLean | separate Isabelle or Lean files | |
| Verus | its dialect | `requires` clauses ([guide](https://verus-lang.github.io/verus/guide/requires_ensures.html)) |
| Creusot | Rust attributes | `#[requires(...)]` ([guide](https://guide.creusot.rs/)) |
| Kani | Rust attributes | `#[kani::requires]` ([attributes](https://github.com/model-checking/kani/blob/main/docs/src/reference/attributes.md)) |

Even the shared `/*@` comment syntax of ACSL, VeriFast, and CN hides
different logics: VeriFast and CN use separation logic (e.g., VeriFast's
`&*&` joins separately owned pieces of memory), and ACSL doesn't. So
switching tools means rewriting the specs, though the hard part (working
out what each function must do) carries over. I found no common contract
language for C. Rust has an experiment: the compiler's unstable
`contracts` feature aims to let verification and validation tools
"extract those formal specifications" from one set of annotations
([MCP 759](https://github.com/rust-lang/compiler-team/issues/759)), but
its "interface for external tools to retrieve the contract
specification" isn't done yet
([tracking issue](https://github.com/rust-lang/rust/issues/128044)). I
think AI makes translating specs between languages cheaper, but each
translation still needs review; see [converting between C contract
languages](#converting-between-c-contract-languages).

## What kind of tool is it?

Formal methods tools for code all aim to show that a program has a
property for every possible input and execution, but they use very
different techniques, and the technique largely determines the serious
limits.

The first two kinds are the ones I'm most interested in, because they
can prove *arbitrary* properties (including "it computes the right
answer") of code with loops:

- **Deductive verification** ([Frama-C](#frama-c)/WP,
  [VeriFast](#verifast), [CN](#cn), [Creusot](#creusot),
  [Verus](#verus), [Prusti](#prusti), and others). You write a
  specification (*preconditions*, what must be true when a function is
  called, and *postconditions*, what it guarantees when it returns;
  usually as special comments or attributes), and the tool turns the
  code plus spec into logical formulas ("proof goals") for automated
  solvers or a proof assistant. It proves results for *all* inputs and
  any number of loop iterations, but *every loop needs a loop invariant*
  (a fact that holds on every iteration), which is often the hardest
  part. AI help with specs and invariants is a big part of what this
  repository is testing.
- **Translation to a proof assistant** ([VST](#vst),
  [RefinedC](#refinedc), [AutoCorres2](#autocorres2), [CLean](#clean),
  [Aeneas](#aeneas), [Anneal](#anneal), [hax](#hax),
  [RefinedRust and rocq-of-rust](#refinedrust-and-rocq-of-rust)). The code
  becomes a model in a proof assistant ([Rocq](#rocq), [Lean](#lean),
  [Isabelle](#isabelle), [HOL4](#hol4-and-hol-light), or [F\*](#f)),
  where you can prove anything you
  can state, with each step checked by a small trusted kernel. It's the
  most expressive, and some of these tools are "foundational" (the
  program *semantics*, the precise meaning of each language construct,
  is itself defined in the proof assistant), giving the smallest
  *trusted base* (the code you must assume is correct for a proof to
  mean anything). Historically it's been the most expensive in
  human time; AI may change that (the Binder and zlib `inflate_table()`
  proofs cited below were largely AI-written).

The other kinds can't prove arbitrary properties (or can't handle
unbounded loops), but they're often far more automatic, and many
functions only need what they offer (e.g., "no buffer overflows"):

- **Bounded model checking** ([CBMC](#cbmc), [ESBMC](#esbmc),
  [Kani](#kani), and [SMACK](#seahorn-and-smack) by default). Mostly
  automatic; it unrolls loops and recursion up to a bound, then asks a
  SAT or SMT solver whether any execution can violate a check. *Serious
  limit:* by itself, it only checks executions within the bound. That's
  a complete proof only when the bound covers every possible iteration
  (e.g., a loop over a fixed-size buffer); otherwise, it's very thorough
  bug hunting. Some of these tools add *k-induction* (showing that if
  the checks hold for k consecutive iterations, they hold for the next
  one too) or *loop contracts* (stated loop invariants, so a loop
  needn't be unrolled) to get unbounded proofs. Large unrolled programs
  can be too big for the solver.
- **Software model checking with abstraction**
  ([CPAchecker](#cpachecker-and-klever), [Ultimate](#ultimate),
  [SeaHorn](#seahorn-and-smack)). Automatic. It can prove properties
  without a loop bound by finding invariants itself, but on hard programs
  it may time out or answer "unknown". It usually checks simple properties
  (reachability of an error, memory safety), not full functional specs.
- **Abstract interpretation** ([Frama-C](#frama-c)'s Eva, [IKOS, MOPSA,
  and Goblint](#ikos-mopsa-and-goblint), [CodeHawk](#codehawk), and the
  closed [Astrée and
  Polyspace](#closed-source-tools)). Automatic, and it scales to large
  code. It runs the program on approximate values (e.g., "an integer
  between 0 and 255") and is designed to report *every* possible runtime
  error of the kinds it checks, so a clean result proves their absence.
  *Limits:* *false alarms* (reported errors that can't actually happen;
  sometimes many) that someone must triage, and it proves the absence of
  runtime errors, not that the code does the right thing.
- **Symbolic execution** ([SAW](#saw), [KLEE](#klee),
  [Crux-MIR](#other-rust-tools)). It runs the code on symbolic inputs,
  exploring many paths automatically. Like bounded model checking, it's a
  proof only when it covers every path (SAW, e.g., proves properties for
  fixed input sizes); otherwise it's bug finding.

**Concurrency is a limit almost everywhere.** Most tools here handle only
sequential code. The kernel is heavily concurrent: interrupts, RCU
(read-copy-update, a kernel synchronization method), per-CPU data, and
lock-free code. It also has its own *weak memory model* (rules under
which CPUs can see each other's memory writes in different orders), so
practical kernel work means picking sequential pieces (as this repository
does) or using one of the few concurrency-capable tools: [VeriFast](#verifast),
[VST](#vst), [Verus](#verus), and other tools based on Iris (a Rocq
framework for proving concurrent programs) for proofs;
[CBMC](#cbmc) and [ESBMC](#esbmc) within bounds; and race detectors such
as [Goblint](#ikos-mopsa-and-goblint), whose real-world limits are
discussed there. [Design-level tools](#design-level-tools) can check
concurrent algorithms and memory ordering, though not the code itself.
See also the lab notebook's ["Limits: concurrent code"](lab-notebook.md#limits-concurrent-code) section.

**Kernel and curl specifics.** The kernel is GNU C (statement expressions,
`typeof`, inline assembly, attributes) and huge, so a tool must parse GNU C
and work one function or module at a time, with *stubs* (simplified
stand-ins) for the rest. curl
is portable C, which is easier to parse, but it's also large and full of
callbacks and I/O. Every tool here needs a human (or AI) to decide what
the environment of the code under test looks like, and that model is part
of what you trust.

**You choose how much rigor, and where.** Rushby's report (quoted in
the introduction) sorts formal methods into four levels of rigor: Level 0
is none; Level 1 uses mathematical notation with hand proofs; Level 2
adds formal specification languages with some tool support (e.g.,
parsing and type checking), but proofs are still informal; and Level 3
adds machine-checked proofs ("Mechanized theorem proving is the dividing
line between Level 2 and Level 3"). He also notes that "Higher levels of
rigor in the application of formal methods are not always superior"
(Rushby, "Formal Methods and the Certification of Critical Systems",
SRI CSL-93-7, 1993, §2.1;
[report page](https://www.csl.sri.com/papers/csl-93-7/)). The tools
here are Level 3 in that sense (the machine does the checking), but you still choose which
code and which properties to check. Narrow properties (e.g., "no
runtime errors") are affordable on far more code than full functional
correctness; [SPARK's adoption levels](#other-tools-briefly) are a
worked-out example of grading this.

## Maturity

None of these tools is mature the way a compiler is, but some are much
closer than others. This section is my judgment of which are most
amenable to real-world use today, if you're willing to make occasional
fixes or workarounds (as we've done with [Frama-C](#frama-c) and
[Why3](#why3)). It's a judgment from this survey, not a measurement.

The signals I weighed:

- years of continuous development and releases;
- an institution or company that depends on the tool, not just a research
  group;
- real users on real code, ideally kernel-like C or Rust;
- whether it parses real-world code (e.g., GNU C extensions);
- whether results can be rechecked (see
  [trusting proofs](#trusting-proofs)).

Maturity is per feature, not per tool. Frama-C labels its WP and Eva
plug-ins "industrialized"
([WP](https://frama-c.com/fc-plugins/wp.html),
[Eva](https://frama-c.com/fc-plugins/eva.html)), but within WP, the
`Bytes` memory model (which `ihex.h` needed) is labeled "(experimental)" in
`frama-c -wp-help`, and that's where we found a soundness bug.

### More amenable to real-world use

These have years of development, institutional backing, and real users
on real code:

- **[Frama-C](#frama-c)** (WP, plus Eva).
  - CEA's tutorial slides give its history: first public release
    (Hydrogen) in 2008, WP and E-ACSL in 2012, and the CEA spin-off
    TrustInSoft (a commercial analyzer company) in 2013
    ([Kosmatov et al., FM 2019 tutorial](https://nikolai-kosmatov.eu/publications/tutorial_2019_10_10_fm2019.pdf),
    slide "Frama-C Historical Context").
    It's on version 33, with 34 in beta
    ([versions](https://frama-c.com/html/framac-versions.html)).
  - It parses GNU C, and it offers deductive proof (WP) and automatic
    runtime-error analysis (Eva) under one spec language.
  - It has the best Linux kernel record of any proof tool (see
    [Frama-C](#frama-c)).
  - We hit two real bugs, diagnosed them, and worked around them, which I
    think is the realistic expectation.
- **[CBMC](#cbmc)**.
  - Its license file's copyright runs from 2001
    ([LICENSE](https://github.com/diffblue/cbmc/blob/develop/LICENSE)).
  - AWS uses it in development, with proofs kept in the code's repository
    and checked in CI ([Chong et al., ICSE-SEIP 2020](https://nchong.github.io/papers/icse-seip20.pdf)).
  - **CBMC is mature, but its unbounded verification is less so.** Its
    bounded checking is the mature part. It can also do unbounded proofs
    with written loop invariants (loop contracts), like the other tools
    here, but that support is younger: CBMC's own 2023 tool paper lists
    "limited support for unbounded verification" among its weaknesses
    ([arXiv 2302.02384](https://arxiv.org/abs/2302.02384), Table 1),
    Kani's loop contracts, which use CBMC's contract instrumentation
    (arXiv 2607.01504, "Verification"), are still unstable (see
    [Kani](#kani)), and a 2026 study of 2,005 CBMC and Kani artifacts in
    24 projects found that "loop contracts are rarely specified", with
    loop invariants in only three projects
    ([arXiv 2611.19267](https://arxiv.org/abs/2611.19267)). So most CBMC
    results are bounded; check which kind you have (see [CBMC](#cbmc)).
    A bounded run is a proof only when the bound covers every possible
    iteration.
- **The proof assistants** ([Rocq](#rocq), [Lean](#lean), and
  [Isabelle](#isabelle)) are mature in themselves. What's less mature is
  the C and Rust front ends built on them.

### Promising and maintained, but younger or narrower

These are actively maintained and have real users, but are newer, cover
less of the language, or have smaller communities:

- **[Verus](#verus)**: the most active Rust verifier, with users at AWS
  and Microsoft. You write code in its dialect.
- **[Kani](#kani)**: backed by AWS and the main tool of the Rust standard
  library verification challenge. Bounded, and no concurrency.
- **[Creusot](#creusot)**: active, and it uses the same [Why3](#why3)
  back end as Frama-C/WP, but it has a smaller user base.
- **[Aeneas](#aeneas)**: very active, and the only tool with a Linux
  kernel Rust proof I found, but it covers only a subset of safe Rust.
- **[Anneal](#anneal)**: Google's Rust verifier on [Lean](#lean), with
  a small audited trusted base and continuous semantic grounding
  (refinement proofs against lean-miri and MiniRust, differential
  testing against rustc and Miri), but alpha quality, the public
  repository is two weeks old, and its refinement proofs currently
  cover only a pointer-free subset.
- **[ESBMC](#esbmc)**: active, with frequent releases; bounded, and its
  optional solver licensing needs care.
- **[CPAchecker and Klever](#cpachecker-and-klever)**: CPAchecker is
  actively released, and Klever has the longest kernel record, but for
  checking API rules and memory safety, not functional correctness. Klever
  shows little recent activity on GitHub.
- **[Ultimate](#ultimate)**: research software, but its Automizer has won
  SV-COMP's overall ranking six times.
- **[VeriFast](#verifast)**: regular releases, and it handles concurrency
  in both languages, but its README calls it a "research prototype", and
  it needs heavy annotation.

### Research tools

I wouldn't build a project on these yet, though they're worth watching:
[CN](#cn), [RefinedC](#refinedc), [SeaHorn and SMACK](#seahorn-and-smack),
[CLean](#clean), [Flux](#flux), [CodeHawk](#codehawk) (active, but
mostly one developer), and [Prusti](#prusti) (whose last full
release was 2024-02-28, though it publishes frequent prerelease builds).
[VST](#vst) and [AutoCorres2](#autocorres2) are mature research but very
labor-intensive; AI may change that more for them than for others. VST
and CLean also need a non-OSS tool to translate your C (see [closed
source tools](#closed-source-tools)).

### Inactive or archived

These have stopped or slowed development. Old results from them still
stand, but I wouldn't start new work with them:

- **AstraVer** (ISP RAS's Frama-C/Jessie toolset; see [Frama-C](#frama-c)):
  its GitHub mirror's last push was 2022-03-29
  ([mirror](https://github.com/ldv-klever/framac)), and VerKer's 2026-09-14
  move to stock WP calls it "the unmaintained AstraVer (Jessie) plugin"
  ([VerKer PR #18](https://github.com/evdenis/verker/pull/18)). Its
  project page on ISP RAS's forge
  (<https://forge.ispras.ru/projects/astraver>) describes the goal
  (improving the "Frama-C - Jessie plugin - Why3" tool chain to prove
  properties of Linux kernel code) but its overview shows no dates.
- **MIRAI**: archived on GitHub; last push 2024-08-22
  ([repository](https://github.com/facebookexperimental/MIRAI)).
- **lean4checker**: archived; newer Lean toolchains have a `leanchecker`
  command ([repository](https://github.com/leanprover/lean4checker)).
- **LFSC checker** (`lfscc`): last updated 2023-09-14
  ([repository](https://github.com/cvc5/LFSC)); cvc5 now emphasizes
  [CPC](#cpc).
- **IKOS**: not archived, but slow: last release v3.5 (2024-12-31), last
  push 2026-05-31 ([repository](https://github.com/NASA-SW-VnV/ikos)).

### Activity snapshot

From the GitHub API on 2026-12-06 (Anneal on 2026-12-10). "Contributors"
counts GitHub accounts plus anonymous committers; "Releases, 12 months"
includes prereleases
(e.g., nightly builds). Several repositories are mirrors or were moved, so
GitHub's numbers understate their age, and CPAchecker and Frama-C release
outside GitHub. Treat these as rough signals. Each tool's repository has
`graphs/contributors` and `releases` pages to check these (e.g., for
CBMC, <https://github.com/diffblue/cbmc/graphs/contributors> and
<https://github.com/diffblue/cbmc/releases>).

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
| [CodeHawk-C](#codehawk) | 8 | 0 | none on GitHub |
| [VeriFast](#verifast) | 51 | 4 | 26.10 (2026-10-05) |
| [VST](#vst) | 73 | 2 | v2.17 (2026-09-22) |
| [CN](#cn) | 49 | 0 | none on GitHub |
| [Creusot](#creusot) | 60 | 9 | v0.16.0 (2026-12-02) |
| [Verus](#verus) | 129 | 54 | 2026-11-30 build |
| [Kani](#kani) | 95 | 2 | 0.68.0 (2026-09-16) |
| [Prusti](#prusti) | 74 | 5 (prereleases) | 2024-02-28 (full release) |
| [Aeneas](#aeneas) | 56 | 326 (nightlies) | nightly builds only |
| [Anneal](#anneal) | 4 | 6 (3 alpha, 3 toolchain) | v0.2.0-alpha.17 (2026-12-09) |
| [Flux](#flux) | 39 | 5 (nightlies) | nightly builds only |

## C tools

These read C source (or the LLVM IR, the intermediate representation
that the Clang compiler produces) and check it
with one or more of the techniques above. Each entry gives links and
status, what the tool does, its pros and cons, and uses on the Linux
kernel or similar code where I found them.

### C: deductive verifiers

These prove that annotated C code meets its specification, using
automated solvers for most proof steps (see
[What kind of tool is it?](#what-kind-of-tool-is-it)).

#### Frama-C

Frama-C is a framework of C analyzers, including a deductive verifier
(WP) and an abstract interpreter (Eva). This repository's experiments
used it, so this entry includes our experience.

- **Links and status:** <https://frama-c.com/>. LGPL-2.1 (per its
  metadata in opam, OCaml's package manager). Developed by CEA since
  before its first public release in 2008; we used version 33.0, and
  34.0~beta since 2026-12-09.
  Each major version is also named for the chemical element whose atomic
  number (its number of protons) matches the version: v1 is Hydrogen, v8
  Oxygen, v20 Calcium, v33 (ours) Arsenic, and v34, in beta, Selenium
  ([versions](https://frama-c.com/html/framac-versions.html)). So when
  you see a Frama-C element name, its atomic number is the version. (Why3
  uses plain version numbers, e.g.,
  [1.8.2](https://opam.ocaml.org/packages/why3/why3.1.8.2/).) Early releases had no
  version numbers, just the element and a date; the site numbers them
  now. E.g., the
  [Hydrogen](https://frama-c.com/fc-versions/hydrogen.html) download is
  `frama-c-Hydrogen-20080502.tar.gz` and the
  [Chlorine](https://frama-c.com/fc-versions/chlorine.html) (v17) one
  `frama-c-Chlorine-20180502.tar.gz`; numbers in release names start
  with [Argon](https://frama-c.com/fc-versions/argon.html),
  `frama-c-18.0-Argon.tar.gz`.
- **What it does:** a platform of plug-ins over one C front end, with
  specifications in ACSL (ANSI/ISO C Specification Language), written as
  special comments. The main analyzers:
  - **WP**: deductive proof of ACSL contracts, sending goals to
    [Why3](#why3) (and hence [Alt-Ergo](#alt-ergo), [Z3](#z3),
    [cvc5](#cvc5), [Rocq](#rocq), and others), with a
    [result cache](#result-caches).
  - **Eva**: abstract interpretation. Its page says "alarms are emitted
    for all the operations that could lead to a run-time error", so no
    alarms means no runtime errors of those kinds.
  - **E-ACSL**: turns ACSL specs into runtime checks.
- **Pros:** the most mature open source deductive verifier for C (see
  [maturity](#more-amenable-to-real-world-use)); ACSL is a reasonable spec
  language; it handles GNU C with `-machdep gcc_x86_64`; WP and Eva share
  specs.
- **Cons:** WP and Eva are sequential only (Eva's page: "Only sequential
  code can be analyzed at this time"). Eva also doesn't handle recursion
  ("Recursive calls are currently not supported"), but WP does: you give
  each recursive function a `decreases` clause, and WP proves it for
  "each recursive call" (WP manual for Frama-C 33.0,
  [PDF](https://frama-c.com/download/frama-c-wp-manual.pdf): "decreases:
  1 VC for each recursive call", where a VC is a goal to prove, §2.1,
  PDF p. 15; "WP checks that a decreases clause is available for the
  function", §2.4.4, PDF p. 37). In my test,
  WP proved a small recursive function, including its "Recursion
  variant" goal, and couldn't prove a wrong `decreases` clause. WP needs loop
  invariants. We hit real bugs: WP's experimental
  byte-level memory model has a `void *` arithmetic soundness bug, and
  its Rocq support needed repair (see the lab notebook on the
  [`void *` bug](lab-notebook.md#2026-12-05-1648-to-1731-experiment-c-gregs-fixed-ihexh) and the
  [Rocq repair](lab-notebook.md#2026-11-30-later-the-realization-is-complete-step-2-done)). Linked data
  structures are expensive: WP doesn't use *separation logic* (a logic
  in which each piece of code describes the memory it owns, so separate
  pieces of memory are known not to overlap), so such separation
  properties often must be stated explicitly. Blanchard, Kosmatov, and
  Loulergue verified all of Contiki OS's linked-list module twice. Their
  first approach, using "ghost arrays" (NFM 2018,
  [DOI](https://doi.org/10.1007/978-3-319-77935-5_3)), "helped to detect
  and fix a dangerous bug". Their second, using logic lists, needed
  "about 1700 lines of annotations" for "about 176 lines of C code", but
  that was "37% less annotations" than the first, and the total proof was
  "∼4× faster" (SAC 2019,
  [PDF](https://allan-blanchard.fr/publis/bkl_sac_2019.pdf), Introduction
  and §§4 to 5). Kernel code is full of linked lists, so expect this.
- **Kernel uses** (good starting points):
  - The Ivannikov Institute for System Programming of the Russian
    Academy of Sciences (ISP RAS, Moscow) did the most sustained work.
    Because WP then couldn't handle kernel idioms such as `container_of`
    and pointer type reinterpretation, they built **AstraVer**, a
    Frama-C/Jessie/Why3 toolset
    ([project](https://forge.ispras.ru/projects/astraver)). AstraVer is
    now [inactive](#inactive-or-archived), but the results stand. Their
    2018
    [slides](https://linuxtesting.org/downloads/20180628-ssas-khoroshilov-astraver.pdf)
    describe verifying Astra Linux's custom Linux Security Module
    (parsec, "Small: 3 KLoC") for "Absence of run-time errors" and
    "Compliance to MROSL-DP functional specifications" (MROSL-DP is its
    formal security policy model), with the assumptions "Linux kernel
    core conforms with its specifications" and "No concurrent access to
    data"; under "Bugs in target software" they show a kernel bug their
    work found (`clean_sort_range()` in `kernel/range.c`, fixed by
    commit 834b40380e93 in 2010). Mandrykin and Khoroshilov, ["Towards Deductive
    Verification of Concurrent Linux Kernel Code with
    Jessie"](https://www.ispras.ru/en/publications/towards_deductive_verification_of_concurrent_linux_kernel_code_with_jessie.pdf),
    discusses extending this to concurrent code.
  - VerKer (also ISP RAS): ACSL specs and proofs for kernel library
    functions, mostly `lib/string.c`
    ([repository](https://github.com/evdenis/verker); [Efremov,
    Mandrykin, and Khoroshilov, ISoLA
    2018](https://arxiv.org/abs/1809.00626)). The paper's benchmark was
    26 unmodified functions: 23 were completely proved with AstraVer (11
    of them needed two new ACSL constructs), 2 after minor source
    changes, and 1 couldn't be with the memory model then available.
    VerKer has since moved to stock WP; its README's table (the "WP"
    column) marks 35 of 40 functions "proved".
  - Lawall, Nishimura, and Lozi, "Should We Balance? Towards Formal
    Verification of the Linux Kernel Scheduler", SAS 2024
    ([DOI](https://doi.org/10.1007/978-3-031-74776-2_8); [talk
    page](https://2024.splashcon.org/details/sas-2024-papers/14/Should-We-Balance-Towards-Formal-Verification-of-the-Linux-Kernel-Scheduler-NEAT-pa);
    [artifact](https://zenodo.org/records/13132904)), is the best study
    I found of *maintaining* kernel proofs. They used WP on the
    scheduler's `should_we_balance()` and carried the specs through all
    10 versions of the function since 2013, ignoring concurrency.
    Findings:
    - "minor changes in the code lead to no or minor changes in the
      specifications", often fixed "in a matter of minutes", but
      algorithmic changes "require a major new verification effort"
      ("several months of work" for the latest ones);
    - the algorithmic changes "all reveal opportunities for improvement,
      either to fix bugs or to generalize an optimization", and they found
      a previously unknown bug whose fix "has been part of the Linux
      kernel since v6.8" (Introduction);
    - "None of the authors of this paper had any previous experience with
      Frama-C"; "A recurring challenge was the need to define properties
      of memory regions": validity, *aliasing* (whether two pointers can
      refer to the same memory), and what each function modifies (§4.2).
      Each version's proof took about one minute until a change raised
      that "to 9 minutes or more" (§4.1);
    - with Alt-Ergo, CVC4, cvc5, and Z3, "Within 1000 seconds, Alt-Ergo
      was able to prove all verification conditions for all variants",
      while cvc5 "misses some" after a later change and "CVC4 and Z3 miss
      some for all variants" (§4.1).

    A 2025 follow-up (Lawall, Nishimura, and Lozi, "Understanding Linux
    Kernel Code through Formal Verification: A Case Study of the
    Task-Scheduler Function select_idle_core", OLIVIERFEST '25,
    [DOI](https://doi.org/10.1145/3759427.3760371),
    [open copy on HAL](https://inria.hal.science/hal-05337063),
    [artifact](https://doi.org/10.5281/zenodo.16842821)) verified a 2016
    version of the scheduler's `select_idle_core()` across five versions
    of the CPU-mask iterator macros it uses (`for_each_cpu()` and
    `for_each_cpu_wrap()`). Findings:
    - it took "roughly one month"; an earlier attempt "got stuck" when a
      loop also modified a mask, and they succeeded by starting from
      simplified loops and adding the real structure step by step (§5);
    - they reimplemented the kernel's packed bitmasks as boolean arrays,
      and again ignored concurrency;
    - with Frama-C 29.0 (Alt-Ergo 2.5.4, CVC4, and cvc5), total proof
      time grew from 28 s for the simplest variant to almost 16 minutes,
      with single goals taking up to about 14 minutes (Table 1), and
      later versions needed added assertions;
    - studying the iterators exposed confusing semantics: a 2009 ia64
      refactoring using `cpumask_next(cpuid+1)` skipped a CPU, and the code
      stayed that way until ia64 support was removed in 2022 (commit
      cf8e8658100d);
    - they conclude that "the proof of any snapshot is typically quickly
      out of date, making specification maintenance an important
      problem".

    Their
    [Frama-C Days 2024 talk](https://frama-c.com/download/publications/frama-c-days-2024/07-linux.pdf)
    gives the method: use the original kernel source, "write dummy
    definitions in C for external functions, as needed", and port specs
    and proofs from one kernel release to the next.
  - This repository: `hex2bin()` and `int_sqrt()` (see the lab
    notebook's [conclusions from experiments A and
    B](lab-notebook.md#conclusions-from-experiments-a-and-b-2026-12-01)) and
    `ihex.h` ([experiment
    C](lab-notebook.md#2026-12-05-experiment-c-gregkhs-ihex_validate_fw-challenge)
    and [its proposed
    fix](lab-notebook.md#2026-12-05-1816-to-2035-experiment-c-the-proposed-fix-ihex-fixed2)).

#### VeriFast

- **Links and status:** <https://github.com/verifast/verifast>. MIT.
  Regular releases (26.10, 2026-10-05).
- **What it does:** modular verification of single- and
  **multithreaded** C, Rust, and Java using separation logic. You write
  predicates, *lemma functions* (helper proofs written as functions),
  and loop invariants; its README says
  verification time is "predictable and low" because the tool does little
  search.
- **Pros:** handles concurrency and fine-grained sharing; covers both
  languages; used to solve Rust standard library challenges
  (`linked_list`, `RawVec`;
  [verify-rust-std](https://github.com/model-checking/verify-rust-std)).
- **Cons:** heavy annotation burden; its README calls it a "research
  prototype". The 2023 CN paper
  notes that it uses an ad hoc C semantics, further from ISO C than CN's
  ([CN paper](https://doi.org/10.1145/3571194), §5). Lawall et al.'s first
  attempt to use it on kernel scheduler code failed on parsing errors,
  which its developers "quickly solved"
  ([SAS 2024](https://doi.org/10.1007/978-3-031-74776-2_8), §5, p. 212;
  issues [#500](https://github.com/verifast/verifast/issues/500) and
  [#507](https://github.com/verifast/verifast/issues/507)).
- **Kernel use:** its README lists "A proof of memory safety and thread
  safety of the Linux boot protocol keyboard driver"
  ([example](https://github.com/verifast/verifast/tree/master/examples/usbkbd)).

#### CN

- **Links and status:** <https://github.com/rems-project/cn>. BSD
  2-clause, "Apart from the exceptions" its LICENSE file lists. Active
  research tool, built on the Cerberus C semantics.
- **What it does:** verifies that C code is free of undefined behavior
  and meets separation-logic specifications of *ownership* (which code
  may access which memory) and functional correctness. It can also turn
  specs into runtime assertions for testing (Fulminate; see its README's
  publications list).
- **Pros:** designed for existing systems C, not a clean-slate dialect.
- **Cons:** the 2023 paper says "CN does not currently support
  concurrency" (the authors commented out locks); research tool. Lawall
  et al. couldn't try it on kernel scheduler code because "CN is not yet
  mature", e.g., it didn't support formulas with multiple quantifiers
  ([SAS 2024](https://doi.org/10.1007/978-3-031-74776-2_8), §5).
- **Kernel-adjacent use:** Pulte et al., "CN: Verifying Systems C Code
  with Separation-Logic Refinement Types", POPL 2023
  ([DOI](https://doi.org/10.1145/3571194),
  [PDF](https://www.cl.cam.ac.uk/~nk480/cn.pdf)) verified the buddy
  allocator of pKVM, Android's hypervisor, which "is developed as part of
  the [Linux] kernel tree ... using various Linux kernel header files and
  other code, following normal Linux kernel development methods". Section
  5 compares CN with Frama-C, RefinedC, and VeriFast.

### C: proof-assistant based

These translate C into a proof assistant's logic, where you prove
properties interactively (increasingly with AI help), and the proof
assistant's *kernel* (a small core program that checks every proof step)
does the checking. See also [&Atlas](#atlas), a large
campaign proving memory safety and no undefined behavior for C code in
Lean (it isn't a tool you can run).

#### VST

- **Links and status:** <https://github.com/PrincetonUniversity/VST>
  (Verified Software Toolchain). BSD 2-clause for VST itself; v2.17
  (2026-09-22). It uses CompCert's C front end and Clight semantics.
  CompCert as a whole is non-commercial (INRIA license), but the files
  VST's proofs build on (including `cparser/`, `export/`, and the Clight
  semantics) are dual-licensed LGPL
  ([CompCert LICENSE](https://github.com/AbsInt/CompCert/blob/master/LICENSE));
  VST's license file warns that its `compcert_new` subdirectory isn't.
  **But `clightgen`, which turns your C into Clight for VST, isn't OSS.**
  VST's own guidance says "CompCert clightgen is not open-source. You
  need a license to use it", except for "educational, research,
  personal, or evaluation" use or C that someone else already ran through
  it; for "open-source proofs of open-source software" the cost "may be
  very small, perhaps as low as zero", but you still apply to AbsInt
  ([CLIGHTGEN-LICENSE](https://github.com/PrincetonUniversity/VST/blob/master/CLIGHTGEN-LICENSE);
  also [BUILD_ORGANIZATION.md](https://github.com/PrincetonUniversity/VST/blob/master/BUILD_ORGANIZATION.md):
  "If you want to use VST for your own C code, you need at least
  clightgen, which is *not* free software"). That matches the code:
  `clightgen`'s driver calls `SimplExpr` and `SimplLocals`
  ([ExportDriver.ml](https://github.com/AbsInt/CompCert/blob/master/export/ExportDriver.ml)),
  which aren't on the LGPL list.
- **What it does:** separation logic in [Rocq](#rocq), connected to
  CompCert's semantics, so proofs are foundational (checked by Rocq's
  kernel).
- **Pros:** very small trusted base; supports concurrency (its LICENSE
  lists a `concurrency` component); fvzlib uses it on zlib, where
  "`adler32.c`" is done
  ([fvzlib](https://github.com/peterallenwebb/fvzlib), README "Status").
- **Cons:** the most labor-intensive option here; `goto` isn't directly
  supported: "VST can prove a goto statement only when it is
  unreachable", so fvzlib plans a transformation for zlib's inflate
  (README, "No goto").

#### RefinedC

- **Links and status:** <https://gitlab.mpi-sws.org/iris/refinedc>. BSD
  3-clause: its [LICENSE](https://gitlab.mpi-sws.org/iris/refinedc/-/blob/master/LICENSE)
  says all files are BSD-licensed "except as noted otherwise".
- **What it does:** foundational, semi-automated verification of C via
  refined ownership types, implemented in [Rocq](#rocq) on Iris.
- **Pros:** foundational, yet automated: after translation, "the RefinedC
  automation ... takes over to prove user-defined function specs" (its
  README). I think that makes it less laborious than VST, though I
  haven't measured it.
- **Cons:** research tool. The CN paper
  notes its C semantics (Caesium) omits some C details, such as weak
  sequencing of memory actions.

#### AutoCorres2

- **Links and status:** <https://www.isa-afp.org/entries/AutoCorres2.html>.
  BSD. "a fork of AutoCorres", in the Archive of Formal Proofs; its
  latest release listed there is for Isabelle2026 (2026-10-26).
- **What it does:** "a tool to facilitate the verification of C programs
  within Isabelle" (its AFP abstract): it parses C into
  [Isabelle](#isabelle)/HOL and produces simpler, proved-equivalent
  abstractions to reason about.
- **Pros:** foundational.
- **Cons:** supports a C subset that's still expanding (its AFP history
  lists additions such as "Some support for post increment / decrement in
  expressions").

#### CLean

- **Links and status:** <https://github.com/Certora/clean>. Very new
  (repository created 2026-08-19). Its LICENSE is CompCert's
  (non-commercial, with some files dual-licensed LGPL), so it's **not
  fully OSS**. The nuance is that CLean's repository is a fork of all of
  CompCert, so it carries CompCert's non-free files (e.g., the compiler's
  back end) along with Certora's additions. In detail: its Lean additions (the Lean backend, the Lean
  Clight semantics, and the separation logic) are all under `export/`
  ([README](https://github.com/Certora/clean/blob/123f7f7767e215aceb4821f0d044336d78103ade/README.md)), which CompCert's LICENSE
  dual-licenses as LGPL, so I think *those* are usable as OSS. But its
  `clightgen`, like CompCert's, runs `SimplExpr` and `SimplLocals`
  ([ExportDriver.ml](https://github.com/Certora/clean/blob/123f7f7767e215aceb4821f0d044336d78103ade/export/ExportDriver.ml)), which
  aren't dual-licensed, so translating your own C needs a CompCert
  license for anything beyond "educational, research or evaluation"
  use, as with [VST](#vst). So the blocker isn't CLean's own code; it's
  the mandatory CompCert translator it ships with. I'm not a lawyer;
  check with AbsInt.
- **What it does:** a CompCert fork whose `clightgen` emits [Lean](#lean)
  4 instead of Rocq, with a Lean port of CompCert's Clight semantics and a
  separation logic.
- **Pros:** brings C verification to Lean, which has strong AI-tooling
  momentum and is also a target of Rust tools ([Aeneas](#aeneas),
  [hax](#hax)).
- **Cons:** license; "The Lean semantics is validated by differential
  testing with CompCert as the oracle", not connected to CompCert's Rocq
  proofs as VST's are (Certora's blog, below, "Trusting the proof").
- **Use:** Certora proved memory safety and termination ("not (yet)
  functional correctness") of zlib's `inflate_table()`. "The proofs were
  written almost entirely by LLMs"; the proof was "around 20,000 lines of
  Lean" for "266 lines of C" ([blog,
  2026-09-10](https://www.certora.com/blog/formally-verifying-zlib-memory-safety-with-lean),
  "Trusting the proof" and "Measuring the effort").
- **Other C and Lean options** (as of 2026-12-06). I found none that's
  both OSS and ready to verify real C programs:
  - [cerberus-lean](https://github.com/OathTech/cerberus-lean): a fork of
    the Cerberus C semantics (the basis of [CN](#cn)) that adds "a Lean 4
    port of the semantics", generated from the same model and tested
    against the original. BSD 2-clause "Apart from the exceptions"
    listed. Its README calls it "a research prototype" ("Expect bugs"),
    "developed primarily by AI agents (Claude, Anthropic)". It's an
    executable semantics; I found no program logic in it for proving C
    programs yet. I think it's the most promising OSS base for C in Lean,
    since it avoids CompCert's license entirely. Its predecessor,
    [lean-c-semantics](https://github.com/septract/lean-c-semantics), is
    archived and has no license file.
  - [c2lean](https://github.com/jfhg/c2lean): GPL-3.0, created
    2026-11-27; translates "a small fragment of LLVM IR" from clang into
    Lean, with `//@` specs in the C source. An experiment.
  - [circe](https://github.com/petr-bauch/circe): translates C through
    ClangIR into "pure, memory-free Lean 4", Aeneas-style, so it covers
    code that fits that model; created 2026-09-21, with no license file.
  - [CompCert4Lean](https://github.com/fanlong/compcert4lean): a port of
    CompCert's compiler core to Lean "completed in approximately six
    weeks by one expert directing parallel LLM agents"
    ([arXiv 2611.21084](https://arxiv.org/abs/2611.21084), Abstract). It's
    a compiler, not a way to verify your C, and its LICENSE says
    "Commercial use of the combined compiler requires separate
    permission".
  - [&Atlas](#atlas) translates C to Lean at scale, but its engine is
    proprietary, and QCP has a Lean back end, but its binary tools are
    proprietary (see [other tools](#other-tools-briefly)).
  - Lean proofs about *compiled* code avoid C semantics altogether, e.g.,
    DeepMind's libsignal work and xv6 on RISC-V (see [proving compiled
    code](#proving-compiled-code)).

### C: model checkers

These automatically search a C program's possible executions (its
*state space*) for a violated check, such as an out-of-bounds access or
a failed assertion. *Bounded* model checkers only look at executions up
to a fixed number of loop iterations; others use *abstraction*
(simplified models of the program) to cover every execution (see
[What kind of tool is it?](#what-kind-of-tool-is-it)).

#### CBMC

CBMC is mature as a bounded model checker; its unbounded verification
(loop contracts) works but is less mature, and less used. Its own tool
paper lists "limited support for unbounded verification" among its
weaknesses (Kroening, Schrammel, and Tautschnig, "CBMC: The C Bounded
Model Checker", 2023, [arXiv 2302.02384](https://arxiv.org/abs/2302.02384),
Table 1), and a 2026 study found that in practice "loop contracts are
rarely specified" (details below).

- **Links and status:** <https://github.com/diffblue/cbmc>,
  <https://www.cprover.org/cbmc/>. BSD 4-clause; ESBMC's license notes
  that BSD 4-clause code is GPL-incompatible
  ([ESBMC COPYING](https://github.com/esbmc/esbmc/blob/master/COPYING)).
  Latest release 6.11.0 (2026-08-21).
- **What it does:** bounded model checker for C and C++; its README says
  it "supports C89, C99, most of C11, C17, C23 and most compiler
  extensions provided by gcc and Visual Studio". It checks array bounds,
  pointer safety, other undefined behavior, and user assertions by
  *unwinding* loops (copying a loop's body a fixed number of times) and
  passing the result to a solver. It also supports
  function and loop contracts
  ([docs](https://diffblue.github.io/cbmc/contracts-user.html)), which
  avoid unwinding. Loop contracts have invariant, assigns, and decreases
  clauses and "formally describe an abstraction of a loop for the
  purpose of an unbounded proof"; they're off by default and enabled
  with `goto-instrument --apply-loop-contracts`
  ([loop contracts](https://diffblue.github.io/cbmc/contracts-loops.html)).
  That's part of the standard release (the
  [CBMC 6.11.0](https://github.com/diffblue/cbmc/releases/tag/cbmc-6.11.0)
  packages include `goto-instrument`), but it's an extra step: compile with `goto-cc`,
  transform with `goto-instrument`, then run `cbmc`. In my small tests
  with 6.11.0 (see the [lab
  notebook](lab-notebook.md#2026-12-06-1556-to-1605-cbmc-loop-contracts-hands-on)), enabling loop
  contracts didn't turn off CBMC's usual checks: pointer, bounds, and
  overflow checks still ran inside the loop for any iteration count, and
  CBMC added checks that the invariant holds on entry and is preserved,
  that the decreases clause decreases, and that the loop writes only what
  its assigns clause allows. As with any deductive tool, after the loop
  it knows only what the invariant says. The support is younger than
  WP's: CBMC's 2023 tool paper lists "limited support for unbounded
  verification" among its weaknesses (Table 1;
  [arXiv 2302.02384](https://arxiv.org/abs/2302.02384)), there are
  opt-in flags marked unsound (e.g., `--disable-loop-contracts-side-effect-check`,
  "UNSOUND OPTION", per its
  [man page](https://github.com/diffblue/cbmc/blob/cbmc-6.11.0/doc/man/goto-instrument.1)), and open issues include an unimplemented inductive
  check of loop assigns clauses
  ([#7208](https://github.com/diffblue/cbmc/issues/7208)) and undocumented
  invariant semantics at `break`
  ([#8812](https://github.com/diffblue/cbmc/issues/8812)).
- **Pros:** highly automatic; bit-precise; strong for memory safety of
  small units; [Kani](#kani) builds on it. Industrial use: AWS specified
  and verified 171 entry points of its AWS C Common library this way, with
  "all specifications, proofs, and related artifacts ... integrated into
  the main AWS C Common repository" and checked in CI
  ([Chong et al., ICSE-SEIP 2020](https://nchong.github.io/papers/icse-seip20.pdf);
  [the proofs](https://github.com/awslabs/aws-c-common/tree/main/verification/cbmc)).
- **Unbounded use in practice:** mlkem-native (a post-quantum
  cryptography library) says its C code "is proved memory-safe (no
  memory overflow) and type-safe (no integer overflow) using CBMC"
  ([README](https://github.com/pq-code-package/mlkem-native)), and it's
  one of the three projects with loop invariants in the study below.
- **Cons:** **bounded by default**: a result covers only the unwinding
  depth unless the bound covers every iteration or you write contracts,
  and most users don't. An empirical study of "2,005 verification
  artifacts from 24 C and Rust projects" using CBMC and Kani found that
  "54% configure loop bounds" but "loop contracts are rarely specified":
  "only three projects (mlkem-native, mldsa-native, and hifitime) contain
  loop invariant annotations" ("Small Harnesses, Default Checks, Limited
  Coverage", [arXiv 2611.19267](https://arxiv.org/abs/2611.19267)). So
  ask which kind of result a CBMC proof is. Large code can overwhelm the
  solver.
- **A lesson about specs:** Priya et al., "Verifying Verified Code"
  ([arXiv 2107.00723](https://arxiv.org/abs/2107.00723)), ported AWS's
  CBMC proofs to SeaHorn and KLEE. They found no new bugs in the library,
  but "multiple errors in specifications" (one found with their model of
  `malloc`; §3.2), and "reporting them to AWS triggered a massive review of
  existing unit proofs with many similar issues found and fixed". A proof
  is only as good as its spec, and a second tool can expose weak specs.
- **Kernel use:** Liang, McKenney, Kroening, and Melham, "Verification of
  the Tree-Based Hierarchical Read-Copy Update in the Linux Kernel", DATE
  2018 ([arXiv 1610.03052](https://arxiv.org/abs/1610.03052)), applied
  CBMC to a model built from Tree RCU's C source (Linux 4.3.6). It
  verified real concurrent kernel code, including under the weak memory
  models TSO and PSO, but needed heavy simplification: the authors stubbed
  all list-related code, trivialized tree-traversal loops (by limiting the
  number of CPUs), and, "instead of placing the scheduling-clock
  interrupt in its own thread", invoked its functions directly. The basic check
  "took more than 9 hours" and 23 GB of memory; the weak-memory checks
  "more than 11 hours and 33 GB".

#### ESBMC

- **Links and status:** <https://github.com/esbmc/esbmc>,
  <https://esbmc.org/>. Its own code is Apache-2.0, but it's based on
  CBMC (BSD 4-clause), and its
  [COPYING](https://github.com/esbmc/esbmc/blob/master/COPYING) warns that
  several optional SMT solvers it can link against are non-commercial.
  Frequent releases (v8.8, 2026-11-23).
- **What it does:** bounded model checker for single- and multithreaded C,
  C++, CUDA, Python, Rust, Solidity, and more, per its README. It
  implements incremental BMC and k-induction, and explores thread
  interleavings for pthread programs.
- **Pros:** k-induction can give unbounded proofs for some loops; handles
  some concurrency; accepted as a tool for the Rust standard library
  challenge.
- **Cons:** still bounded for most programs, including the interleaving
  exploration; license needs care if you pick a solver.
- **Kernel use:** an ICCE 2026 paper from ESBMC's group checks memory
  safety of Linux device drivers (kernels 4.19, 5.10, and 6.1) with an
  ESBMC-based framework; it "uncovered three vulnerabilities, including
  out-of-bounds writes, out-of-bounds reads, and null pointer
  dereferences", and
  lists "concurrency effects, interrupt-driven executions, and driver
  life-cycles" as future work
  ([PDF](https://ssvlab.github.io/lucasccordeiro/papers/icce2026.pdf)).

#### CPAchecker and Klever

- **Links and status:**
  - CPAchecker: <https://github.com/sosy-lab/cpachecker>,
    <https://cpachecker.sosy-lab.org/>. Apache-2.0. Release 4.3 in
    November 2026 ([download](https://cpachecker.sosy-lab.org/download.php)).
  - Klever: <https://github.com/ldv-klever/klever> (read-only mirror).
    Apache-2.0. Developed by ISP RAS (the institute behind AstraVer and
    VerKer) for its Linux Driver Verification work
    (<http://linuxtesting.org/>). **Low recent activity on GitHub: the
    mirror's last push was 2026-04-27, and it has no GitHub releases.**
    Its primary home is ISP RAS's forge
    (<https://forge.ispras.ru/projects/klever>), whose news list (viewed
    2026-12-06) shows Klever 4.0, posted "almost 2 years ago", as the
    latest release, and Klever 3.7 "over 4 years" ago.
- **What it does:** CPAchecker is a configurable software model checker
  for C (predicate abstraction, CEGAR, interpolation, and more;
  [docs](https://cpachecker.sosy-lab.org/doc.php)). Klever is a framework
  for applying such model checkers to large GNU C code. Its
  [forge page](https://forge.ispras.ru/projects/klever) says it supports
  Linux kernel loadable modules, kernel subsystems, and BusyBox applets;
  has requirement specifications for memory safety, data races, and
  correct use of popular kernel APIs; and generates environment models
  (interrupts, timers, device callbacks, and so on) that reach "more than
  50% code coverage" for drivers and subsystems, with "a false alarm rate
  [ranging] from 0% to 80% depending on checked requirements".
- **Pros:** the longest record on the kernel itself; automatic; handles
  the environment problem.
- **Cons:** checks rule-style properties (correct use of kernel APIs,
  memory safety), not functional correctness; results can be "unknown" or
  time out; Klever is a substantial installation. The
  [Klever paper](https://arxiv.org/abs/2309.16427) discusses the problems
  at kernel scale: environment modeling, requirement specification, many
  versions and configurations, and expert assessment of results.
- **Kernel use:** the Klever paper reports "more than 400 faults
  acknowledged by the Linux kernel developers"; ISP RAS lists "problems
  in Linux kernel found within Linux Driver Verification program" (and
  two related projects) at <http://linuxtesting.org/results/ldv>, and
  problems found by CPAchecker at
  <http://linuxtesting.org/results/ldv-cpachecker>.

#### Ultimate

- **Links and status:** <https://github.com/ultimate-pa/ultimate>,
  <https://www.ultimate-pa.org/>. "LGPLv3 with a custom linking
  exception unless noted" ([license
  page](https://github.com/ultimate-pa/ultimate/wiki/License)). Active
  (v0.3.2, 2026-11-18).
- **What it does:** a program analysis framework; its Automizer tool does
  "verification of safety properties based on an automata-theoretic
  approach to software verification" for C and Boogie programs
  ([site](https://www.ultimate-pa.org/)).
- **Pros:** automatic and unbounded when it succeeds; its site says
  Automizer won SV-COMP's overall ranking six times (2016, 2017, and 2023
  through 2026).
- **Cons:** aimed at competition-style properties (reachability, memory
  safety, overflow, termination), not full functional specs;
  research-oriented.

#### SeaHorn and SMACK

- **Links and status:**
  - SeaHorn: <https://github.com/seahorn/seahorn>. BSD-style (CMU).
    Commits continue (last push 2026-11-30), but **its only GitHub release
    is from 2015**, and it builds on LLVM 14.
  - SMACK: <https://github.com/smackers/smack>. MIT. v2.10.0
    (2026-07-08).
- **What they do:** SeaHorn offers abstract interpretation, SMT-based
  bounded model checking, and CHC-based model checking (invariant
  inference); its README says it's "developed primarily as a framework
  for conducting research in automated verification" and "not an
  'out-of-the-box' static analysis tool". SMACK translates LLVM IR into [Boogie](#boogie);
  **by default its verification is bounded** in loop iterations and
  recursion depth, and unbounded support is "experimental".
- **Pros:** working on LLVM IR sidesteps C parsing issues; SeaHorn
  rechecked AWS's CBMC proofs in "Verifying Verified Code" (see
  [CBMC](#cbmc)).
- **Cons:** research tools; analyzing IR rather than source makes specs
  and results harder to relate to the source.

#### GenMC and Dartagnan

These check C code (via LLVM IR) under *weak memory models*, the rules
that say which orderings of memory accesses compilers and CPUs may
produce, so they can find bugs that only show up when another CPU sees
writes in an unexpected order. Most other C tools assume *sequential
consistency* (every thread sees one interleaving of all memory
accesses), which real hardware and the kernel don't promise.

- **Links and status:**
  - GenMC: <https://github.com/MPI-SWS/genmc>. Apache-2.0 or MIT (its
    README). v0.20.0 (2026-10-31, per its
    [CHANGELOG](https://github.com/MPI-SWS/genmc/blob/master/CHANGELOG.md)).
  - Dartagnan: <https://github.com/hernanponcedeleon/Dat3M>. MIT. v4.5.0
    (2026-11-22); its README lists SV-COMP medals from 2023 to 2026.
- **What they do:** GenMC is "a stateless model checker for C/C++ and
  Rust programs that works on the level of LLVM Intermediate
  Representation" (its README; the Rust front end is experimental). It
  explores every execution of a small concurrent test under models such
  as RC11 (the default), IMM, SC, TSO, and RA
  ([CLI manual](https://github.com/MPI-SWS/genmc/blob/master/doc/manual/cli.md)).
  It once had experimental support for the
  [Linux kernel memory model](#the-linux-kernel-memory-model-and-herd7),
  but removed it in v0.10.0 (2023). Dartagnan is a bounded model checker
  that checks programs "relative to any given CAT memory model",
  including the kernel's (an `lkmm` target), and can also compile code to
  ARMv8 or Power and check it under those hardware models
  ([README](https://github.com/hernanponcedeleon/Dat3M)).
- **Kernel use:** Paolillo et al., "Verifying and Optimizing Compact
  NUMA-Aware Locks on Weak Memory Models", 2022
  ([arXiv 2111.15240](https://arxiv.org/abs/2111.15240)), used Dartagnan
  on qspinlock, "the main spinlock in Linux". They found that "According
  to LKMM, qspinlock guarantees neither mutual exclusion nor await
  termination, and it contains a data race", although "all these issues
  disappear when the code is compiled and run on hardware" (they proved
  it correct under ARMv8 and Power, up to the unrolling bound).
  In June 2025, Thomas Haas reported that after extending Dartagnan to
  support *mixed-size accesses* (e.g., a 16-bit store and a 32-bit load
  touching the same lock word), it found "liveness, synchronization, and
  mutex issues" in qspinlock under Arm's model
  ([RFC](https://lore.kernel.org/all/cb83e3e4-9e22-4457-bf61-5614cc4396ad@tu-bs.de/)).
  Arm64 maintainer Will Deacon replied that he was "half inclined to
  think that the Arm memory model should be tightened here"
  ([reply](https://lore.kernel.org/all/20250616142347.GA17781@willie-the-truck/)).
  It was: Arm strengthened the architecture's ordering rules, citing
  feedback from the Linux kernel that "the implementation of qspinlock
  would benefit from stronger ordering guarantees for mixed-size memory
  accesses"
  ([herdtools7 commit](https://github.com/herd/herdtools7/commit/2b7921a44a61766e23a1234767d28af696b436a0),
  2025-11-06). In December 2025, Haas reported that "with the updated
  ARM-MSA model, Dartagnan does no longer find violations in qspinlock.
  No patches needed"
  ([follow-up](https://lore.kernel.org/all/0f7f3317-7a96-44f2-a3e7-a49f75bcd6aa@tu-bs.de/)).
  So a formal tool's finding changed the hardware specification rather
  than the kernel.
- **Cons:** small, bounded tests; the 2022 paper says Dartagnan then did
  "not support mixed-sized accesses" (which qspinlock uses), so they had
  to restructure the lock (the 2025 work above added that support for
  Arm), and its run time "is exponential in the number of
  threads and the size of the code" (checking the Linux CNA lock patch
  with 4 threads "took less than 16 hours under LKMM"; see its Table 2).

### C: abstract interpreters

These automatically analyze every execution using approximate values
(*abstract domains*, e.g., "an integer between 0 and 255"). They aim to
be *sound*, i.e., to report every possible runtime error of the kinds
they check, at the price of some *false alarms* (reported errors that
can't really happen).
Frama-C's Eva is covered under [Frama-C](#frama-c).

#### IKOS, MOPSA, and Goblint

- **IKOS:** <https://github.com/NASA-SW-VnV/ikos>. NASA Open Source
  Agreement 1.3 ([OSI's copy](https://opensource.org/license/nasa1-3-php)),
  which the [SPDX License List](https://spdx.org/licenses/) marks as OSI
  approved (`NASA-1.3`), but which the FSF
  calls nonfree because it requires changes to be your "original
  creation" ([FSF](https://www.gnu.org/licenses/license-list.html#NASA));
  some projects may object. **Slow: last release v3.5 (2024-12-31).** A C
  and C++ analyzer via LLVM that proves the absence of runtime errors, per
  its README.
- **MOPSA:** <https://gitlab.com/mopsa/mopsa-analyzer>,
  <https://mopsa.lip6.fr/>. LGPL-3.0-or-later. A research platform for
  sound static analyzers for C and Python, with relational domains
  (octagons, polyhedra; [user
  manual](https://mopsa.gitlab.io/mopsa-analyzer/user-manual/options/universal.html),
  "Relational Domains").
- **Goblint:** <https://github.com/goblint/analyzer>. MIT. Active (v2.9.0,
  2026-11-20). A static analysis framework for C specializing in data
  races; its [documentation](https://goblint.readthedocs.io/en/latest/)
  notes it ranked first in SV-COMP 2023's race detection category.
- **Pros:** automatic; scale better than deductive tools.
- **Cons:** false alarms; they prove only the absence of certain errors,
  not functional correctness.
- **Kernel use and a reality check on concurrency:**
  - Vojdani et al., "Static race detection for device drivers: the Goblint
    approach", ASE 2016 ([DOI](https://doi.org/10.1145/2970276.2970337)),
    describes an effort "having lasted well over ten years" to handle
    Linux driver locking idioms.
    They analyzed the 26 character device drivers of Linux 4.0 that
    Goblint's front end could parse (96 to 3,184 lines each), each in
    under about 75 s. "On average less than 5% of memory locations" were
    reported as possible races (§6); on inspection they couldn't rule these out, but found
    no races in maintained drivers they were convinced could cause a crash
    or corruption. Goblint didn't support RCU, atomic operations, or some
    per-element locking, and they concluded that "the limiting factor is
    the environment of the module": which threads can really run in
    parallel.
  - The LR-Miner paper (USENIX Security 2024,
    [PDF](https://www.usenix.org/system/files/usenixsecurity24-li-tuo.pdf))
    reports that its authors "encountered too many error[s] when parsing
    Linux 5.17 code" with Goblint. Its introduction groups Goblint (its
    reference [73]) with kernel race detectors that "assume all the
    functions can be concurrently executed or require the user to provide
    guidance", and says "these approaches report many false races".
  - Holter, Saan, Lam, and Vojdani (Goblint's own group), "Sound Static
    Data Race Verification for C: Is the Race Lost?", 2025
    ([PDF](https://patricklam.ca/papers/25.toplas.data-race-empirical.pdf)),
    tested sound race-freedom verifiers on 18 real-world C programs: "Five
    of the 7 tools failed to return any result on any real-world
    benchmarks", the other two verified 2 of the 18, and they "found
    significant unsoundness in leading verifiers, including Goblint and
    Deagle". This is the clearest evidence I found of how far automatic
    concurrency verification is from kernel scale.

#### CodeHawk

- **Links and status:** engine at
  <https://github.com/static-analysis-engineering/codehawk>, C front end
  at <https://github.com/static-analysis-engineering/CodeHawk-C>. Both
  MIT. Active (both pushed 2026-12-06), but no tagged releases.
  Originally developed by Kestrel Technology; older references to it as
  proprietary are out of date.
- **What it does:** CodeHawk-C does "Sound Static Analysis of C for
  Memory Safety (Undefined Behavior)" (its README) using an OCaml
  abstract interpretation engine. It generates a *proof obligation* (a
  condition that must hold) at every construct that could cause
  undefined behavior, and tries to discharge each one using invariants it
  computes. Each obligation ends up safe, "conditionally safe" (proved
  given assumptions about the function's arguments, which become new
  obligations at every call site), a "violation", or "unknown". It can
  analyze a whole project from a `compile_commands.json` file.
- **GNU C:** it parses preprocessed code with goblint-cil, the same
  front end Goblint uses, which "supports C99, C11 as well as most of the
  extensions of the GNU C" ([goblint-cil](https://github.com/goblint/cil)).
  Inline assembly is parsed, and in the engine's source each assembly
  output gets an opaque value named after the assembly text, so the
  analysis doesn't model what the assembly does. I found no reports of it
  being run on Linux kernel code, so expect the same front-end and
  environment problems Goblint met (above).
- **Community:** small. One developer, Henny Sipma (GitHub `sipma`),
  wrote 96 of CodeHawk-C's last 100 commits and all of the engine's last
  100; GitHub lists 7 contributors to the engine and 8 to CodeHawk-C.
  Recent pull requests also come from `mgordon` (Michael Gordon). A 2026
  paper from Aarno Labs, with a Michael Gordon as an author, cites
  "Aarno Labs. CodeHawk Analyzer", calls CodeHawk-C "our
  abstract-interpretation framework", and uses it to verify that guards
  make elided memory-safety checks redundant (PTSan, [arXiv
  2607.19246](https://arxiv.org/abs/2607.19246)), so there's at least
  one organization using and developing it.
- **Results:** a 2015 Kestrel slide deck applied it to six open source
  programs (23 to 225 thousand lines, e.g., lighttpd and dovecot); its
  baseline discharged "Roughly 30-40% of primary obligations" for a
  subset of 37 C memory safety conditions
  ([slides](https://www.sos-vo.org/system/files/sos_files/CodeHawk_Sound_Static_Analysis_for_Proving_the_Absence_of_Memory_Related_Software_Vulnerabilities.pdf)).
  I found no newer published results, so I can't say how much that has
  improved.
- **Pros:** sound by design, aimed squarely at memory safety and
  undefined behavior, and the per-obligation report (with argument
  assumptions pushed to callers) is a useful structure for incremental
  work.
- **Cons:** few developers; no releases; little published evidence on
  current precision; doesn't model inline assembly.

### C: symbolic execution

These run code on *symbolic* inputs (variables standing for any value)
instead of concrete ones, so one run covers many concrete executions. At
each branch they record the condition (a *path condition*) and usually
ask an SMT solver whether that path is possible.

#### SAW

- **Links and status:** <https://github.com/GaloisInc/saw-script>
  (Galois's Software Analysis Workbench). BSD 3-clause. v1.6
  (2026-09-17); actively developed.
- **What it does:** its README says it reasons "about formal models
  describing the denotation of programs written in languages such as C,
  Java, Rust, and Cryptol" (C via LLVM, Rust via MIR). Typically you prove
  that a C function is equivalent to a specification written in Cryptol,
  a language for describing cryptographic algorithms. It uses "bounded
  symbolic execution" and then rewriting, SAT, and SMT
  ([Chudnov et al., CAV 2018](https://doi.org/10.1007/978-3-319-96142-2_26)).
- **Pros:** strong for proving that an implementation matches a reference
  model; industrial use at AWS (see below); handles both C and Rust.
- **Cons:** **bounded**: each proof covers one fixed size for each loop or
  unbounded data structure, and in 2018 SAW had "support for equational
  rewriting ... but not for induction" (CAV 2018 paper below), so the s2n
  team proved some lemmas only for sample sizes ("short of full proof")
  and others in Coq. It always needs [Z3](#z3), per its README.
- **Use:** Amazon's s2n TLS library. The proofs of its HMAC, DRBG, and TLS
  handshake code run in CI on every change, and "in one year of code
  changes only three manual updates to the proof were required"
  ([Chudnov et al., CAV 2018](https://doi.org/10.1007/978-3-319-96142-2_26)).

#### KLEE

- **Links and status:** <https://github.com/klee/klee>. NCSA license. v3.3
  (2026-10-15).
- **What it does:** symbolic execution that generates tests.
- **Pros and cons:** useful alongside proofs (e.g., it rechecked AWS's
  CBMC proofs in "Verifying Verified Code"), but it's not a proof tool.

## Rust tools

These read Rust, usually via the compiler's internal MIR (Mid-level
Intermediate Representation),
so they see code after type and borrow checking. Rust's ownership rules
often make proofs easier than for equivalent C.

The [Rust standard library verification challenge](https://github.com/model-checking/verify-rust-std)
currently accepts Flux, ESBMC, Kani, KMIR, and VeriFast, so those have
public evidence on real, unsafe-heavy library code. AWS's announcement
(Rahul Kumar, 2024-11-20,
[blog](https://aws.amazon.com/blogs/opensource/verify-the-safety-of-the-rust-standard-library/))
summarizes several Rust tools.

### Rust: formal foundations

This is the theory that explains why Rust's safety guarantees hold, and
what `unsafe` code must do to preserve them; several Rust tools build on
it.

#### RustBelt

RustBelt isn't a tool you run on your code; it's the mathematical
foundation for trusting Rust's safety guarantees, and several tools build
on it.

- **What it is:** Jung, Jourdan, Krebbers, and Dreyer, "RustBelt: Securing
  the Foundations of the Rust Programming Language", POPL 2018
  ([DOI](https://doi.org/10.1145/3158154);
  [PDF](https://plv.mpi-sws.org/rustbelt/popl18/paper.pdf);
  [project](https://plv.mpi-sws.org/rustbelt/)), gave "the first formal
  (and machine-checked) safety proof for a language representing a
  realistic subset of Rust", in Coq (now [Rocq](#rocq)) using the Iris
  separation logic framework.
- **Why it matters:** Rust's guarantees rest on standard libraries that
  use `unsafe` code internally. RustBelt says what each such library must
  satisfy to be "a safe extension to the language", and proved that for
  (models of) `Arc`, `Rc`, `Cell`, `RefCell`, `Mutex`, `RwLock`,
  `mem::swap`, `thread::spawn`, `rayon::join`, and `take_mut`. Studying the
  model uncovered "a previously unknown soundness bug in Rust itself". I
  think this is the best answer to "why trust that safe Rust is safe?",
  and it's the natural method for kernel Rust's own `unsafe` abstractions.
- **Limits:** it covers λRust, a core language modeled on MIR, not full
  Rust or the actual compiler; it omits traits; and it originally assumed
  sequentially consistent memory. Dang et al., "RustBelt Meets Relaxed
  Memory", POPL 2020 ([DOI](https://doi.org/10.1145/3371102);
  [PDF](https://plv.mpi-sws.org/rustbelt/rbrlx/paper.pdf)), extended it to
  the relaxed-memory operations concurrent Rust libraries really use, "in
  the process uncovering a data race in the Arc library". The funded
  project formally ended in April 2021 but "continues in spirit", per its
  page.
- **What builds on it:** Matsushita, Denis, Jourdan, and Dreyer,
  "RustHornBelt", PLDI 2022 ([DOI](https://doi.org/10.1145/3519939.3523704);
  [PDF](https://people.mpi-sws.org/~dreyer/papers/rusthornbelt/paper.pdf)),
  extended RustBelt from safety to functional correctness, giving a
  machine-checked soundness proof for the verification method
  [Creusot](#creusot) uses, including safe APIs implemented with unsafe
  code. Its stated limits: Creusot itself stays in the trusted base, there
  is "a formal gap between RustHornBelt and Creusot" (surface Rust versus
  λRust, and WhyML, Why3's programming and specification language, versus its
  model), and it gives no specs for `Rc`,
  `Arc`, `RefCell`, or `RwLock`. [RefinedRust](#refinedrust-and-rocq-of-rust)
  is also Rocq/Iris-based foundational verification.

### Rust: deductive verifiers

These prove that annotated Rust code meets its specification, using
automated solvers; Rust's ownership rules let them avoid much of the
memory reasoning that C needs.

#### Creusot

Creusot is a deductive verifier for Rust built on [Why3](#why3), the
same platform Frama-C/WP uses.

- **Links and status:** <https://github.com/creusot-rs/creusot>. LGPL-2.1.
  Active (v0.16.0, 2026-12-02).
- **What it does:** translates Rust to Coma, a [Why3](#why3) intermediate
  language, so it uses the same solvers and Rocq as Frama-C/WP. By default
  it proves absence of panics, overflows, and assertion failures; with
  Pearlite (Creusot's specification language) specs, functional
  correctness.
- **Pros:** shares Frama-C/WP's back end, so one solver setup can serve
  both C and Rust; uses Rust's ownership to simplify proofs;
  used for a verified [SAT solver](#sat-horn-clause-and-specialized-solvers)
  (its README's "Projects built with Creusot" lists CreuSAT, "a verified
  SAT solver written in Rust and verified with Creusot").
- **Cons:** AWS's 2024 post describes it as verifying "safe Rust code". It
  now handles some raw-pointer code via *ghost* permission tokens
  (values that exist only for the proof, not in the compiled program)
  (Golfouse, Guéneau, and Jourdan, CPP 2026,
  [PDF](https://armael.deuxfleurs.page/publis/golfouse-gueneau-jourdan-ghost-ownership.pdf)).
  That paper says Creusot's core method was proved sound in
  [RustHornBelt](#rustbelt) (with the limits noted there), but the newer
  ghost features aren't covered yet ("This work misses important recent
  features of Creusot presented in this paper"),
  and extending the proof "requires a lot of work" (§7.2). Needs loop
  invariants. I found no documented concurrency support.

#### Verus

- **Links and status:** <https://github.com/verus-lang/verus>. MIT. Very
  active (54 GitHub releases in the past 12 months).
- **What it does:** SMT-based ([Z3](#z3)) verification of a subset of
  Rust, aimed at low-level systems code. Its
  [feature list](https://verus-lang.github.io/verus/guide/features.html)
  marks `loop`/`while` supported, `for` partial, unsafe blocks supported,
  raw pointers partial, thread spawn and join supported (via its own
  library), std `Mutex` not supported (verified locks instead), and async
  not supported.
- **Pros:** the most systems-oriented Rust verifier; its
  [projects list](https://verus-lang.github.io/verus/publications-and-projects/)
  includes verified OS components (Atmosphere, Asterinas OSTD, "An OS Page
  Table Management Implementation", "A Concurrent Memory Allocator") and
  posts from AWS ("Formal Verification with Verus at Amazon") and the
  Microsoft Research Blog.
- **Cons:** you write code in Verus's dialect and use its library in place
  of some std types; its README says it "currently supports a subset of
  Rust (which we are working to expand)". I found no use on Linux kernel code.

#### Prusti

- **Links and status:** <https://github.com/prusti/prusti>. MPL-2.0.
  Development continues (its `rust-toolchain` file pins
  nightly-2026-08-15, and it
  publishes prerelease builds, most recently 2026-11-27), but **its last
  full release was 2024-02-28** (v-2024-02-28-1817)
  ([releases](https://github.com/prusti/prusti/releases)).
- **What it does:** deductive verifier built on ETH's [Viper](#viper)
  infrastructure; proves absence of panics and overflows, and contracts
  with loop invariants.
- **Pros:** IDE integration (a VS Code extension); long research history.
- **Cons:** AWS's 2024 post describes it as proving "functional
  correctness of safe Rust code"; a 2026 comparison couldn't use it
  because it was "blocked by edition 2024 and resolver 3"
  ([provers-workshop](https://github.com/kalaninja/provers-workshop),
  README table).

#### Flux

- **Links and status:** <https://github.com/flux-rs/flux>. MIT. Active
  (nightly builds).
- **What it does:** refinement type checking for Rust (types annotated
  with logical constraints), discharged by liquid-fixpoint and [Z3](#z3),
  per [provers-workshop](https://github.com/kalaninja/provers-workshop).
- **Pros:** lightweight; one of the "currently accepted tools" of the
  [Rust standard library verification challenge](https://github.com/model-checking/verify-rust-std).
- **Cons:** refinement types express less than full contracts.

### Rust: proof-assistant based

These translate Rust into a proof assistant's logic for interactive (or
AI-assisted) proof.

#### Aeneas

- **Links and status:** <https://github.com/AeneasVerif/aeneas>.
  Apache-2.0. Very active (nightly builds).
- **What it does:** translates Rust (via Charon) into pure functional code
  for [Lean](#lean), [HOL4](#hol4-and-hol-light), [F\*](#f), or
  [Rocq](#rocq), where you prove
  properties. Its README says "Our most mature backends are Lean and
  HOL4".
- **Pros:** proofs in a full proof assistant; no memory reasoning needed
  for supported code.
- **Cons:** its README ("Targeted Subset And Current Limitations") says it
  handles "a subset of safe Rust"; **no unsafe code or concurrency yet**;
  some loop forms (`break`/`continue` to an outer loop, `return` in
  nested loops) aren't supported yet. The Corten authors'
  comparison says the Lean, F\*, or Rocq proofs are kernel-checked, but
  "a soundness argument connecting the translation to Rust's actual
  semantics is, per the authors, still future work"
  ([Farka et al., arXiv 2609.04372](https://arxiv.org/abs/2609.04372),
  Table 3); I haven't checked that against the Aeneas authors' own papers.
- **Kernel use:** Runtime Verification, ["Verifying Linux's Rust Code:
  From Binder To Lean
  4"](https://runtimeverification.com/blog/verifying-linux-rust-code-from-binder-to-lean4)
  (2026-08-05). Using Charon and Aeneas into Lean 4, with AI provers,
  they proved that the deserializer of Binder (Android's IPC driver, in
  mainline Linux) returns a valid object or `EINVAL` and never panics,
  for all userspace input ("a valid object or EINVAL, never a panic").
  Problems they hit: "Aeneas does not support union types", so the union
  was re-modeled as a byte array pinned to the real layout by
  compile-time assertions, and `size_of` is "an opaque axiom" (assumed
  without proof). They also ran "all of the kernel's Rust through the
  extraction stage" (92k lines); "27 of 28 whole-crate failures" came
  from "the unstubbed kernel crate surface". Since they also report
  "Zero failures on language features" despite the union problem, I
  think that stage means Charon's extraction, not the full translation
  to Lean.
  Repositories:
  [proofs](https://github.com/runtimeverification/kernel-rust-verification-spike),
  [coverage
  map](https://github.com/runtimeverification/kernel-rust-coverage-map).
  This is the most direct starting point I found for kernel Rust.

#### Anneal

- **Links and status:** <https://github.com/google/anneal> (project
  site <https://anneal.rs>). BSD-2-Clause OR Apache-2.0 OR MIT. Active
  (3,550 GitHub stars, 1,136 commits on `main`, 4 contributors, and a
  public history since 2026-11-24, as of 2026-12-10), with alpha
  releases (v0.2.0-alpha.17, 2026-12-09). Its README calls it **alpha
  quality software in rapid development**, "not yet a trustworthy
  oracle for program correctness" but "a useful oracle for program
  bugginess".
- **What it does:** a formal verifier for Rust built on
  [Lean](#lean). You supply the program, a specification of intended
  behavior (out-of-line in Lean modules in the current alpha; first-class
  inline Rust specification syntax is roadmap work), and a proof that
  the program conforms, and Anneal validates them against each other
  and emits a human-readable receipt of what has been proven, what is
  assumed, and what isn't. It captures rustc's MIR (recording the exact
  compilation flags and target layout), states the verification
  obligations in Lean, and lets untrusted tactics do the proof work
  while Lean's small kernel checks the proof terms. Its stated goal is
  to extend Rust's compile-time promise beyond safe Rust (to `unsafe`
  code) and beyond memory safety to developer-defined contracts.
- **Pros:** a small, audited trusted base: the soundness-critical code
  is four components under `trusted/` (MIR capture, boundary and
  specification auditing, receipt integrity, and mechanized MIR
  semantics); it grounds that MIR semantics in CI with kernel-checked
  refinement and fault-equivalence proofs against a pinned lean-miri
  model, correspondence proofs against a pinned MiniRust specification,
  and differential testing and fuzzing against real rustc and Miri;
  permissive OSS license; it bundles AI agent skills for spec authoring
  and proof work.
- **Cons:** alpha quality, and its own README says so; in the current
  alpha, the universal refinement proofs cover only the default
  pointer-free scalar profile (its "Profile v1"), with raw pointers and
  aliasing (Profile v2) still active work; code outside the Rust
  Abstract Machine (FFI, inline asm) is unchecked and must be
  axiomatized; and its guarantee is conditional on the TCB audit log,
  the stated assumptions, and an uncompromised environment.

#### hax

- **Links and status:** <https://github.com/cryspen/hax> (now redirects
  to <https://github.com/pereq-dev/hax>). Apache-2.0. cargo-hax v0.5.0
  (2026-11-09).
- **What it does:** translates a large subset of Rust into Lean, [F\*](#f), or
  Rocq, and into cryptography and protocol tools (ProVerif, SSProve, and
  EasyCrypt), per its README.
- **Pros:** aimed at high-assurance (e.g., cryptographic) code.
- **Cons:** a subset of Rust; translation-based, so you trust the
  translation.

#### RefinedRust and rocq-of-rust

- **RefinedRust:** <https://gitlab.mpi-sws.org/lgaeher/refinedrust-dev>.
  Its LICENSE says the front end and the Rocq code have separate license
  files and that it reuses MIT, BSD 3-clause, and MPL 2.0 code; I
  couldn't retrieve those separate files to confirm their terms. Its PLDI
  2024 paper aims at "foundational semi-automated functional correctness
  verification of both safe and unsafe Rust code" in
  [Rocq](#rocq)/Iris (Abstract,
  [PDF](https://plv.mpi-sws.org/refinedrust/paper-refinedrust.pdf)); it
  calls the tool a "prototype".
- **rocq-of-rust:** <https://github.com/formal-land/rocq-of-rust>.
  Translates Rust to [Rocq](#rocq). Its README ("License") says its Rocq
  libraries are MIT, but the translator is **AGPL-3.0**, which some users
  avoid.

### Rust: model checkers

These automatically search a Rust program's executions, usually up to a
bound, for panics, overflows, undefined behavior in `unsafe` code, and
failed assertions.

#### Kani

- **Links and status:** <https://github.com/model-checking/kani>. MIT or
  Apache-2.0. 0.68.0 (2026-09-16).
- **What it does:** bit-precise model checker for Rust built on
  [CBMC](#cbmc). Checks undefined behavior, panics, overflows,
  assertions, and function contracts, using *harnesses*
  (small functions, much like tests, that set up inputs and call the
  code).
- **Pros:** very easy to start; good for unsafe code; the Rust standard
  library effort's "initial plan relied almost exclusively on Kani", and
  its results "are dominated by model checking via Autoharness" (Cook et
  al., below, §§5.3 and 4.3), and the challenge's README table lists Kani
  as the proof for 7 of its 10 resolved challenges (checked 2026-12-06).
  Kani's own paper reports it "operates
  at scale in production CI, with over 16,000 harnesses verified per code
  change" in that effort ([arXiv 2607.01504](https://arxiv.org/abs/2607.01504)).
  The effort's own paper (Cook et al., "Verifying the Rust Standard
  Library", [arXiv 2606.17374](https://arxiv.org/abs/2606.17374)) reports
  that its Autoharness tool generated 16,748 Kani harnesses (4,645 for
  unsafe functions), of which 11,970 verified, and that 989 functions were
  verified against formal contracts (Introduction). Without loop
  contracts, Kani checks that its unwinding bound is sufficient ("If the
  bound is insufficient, Kani reports an unwinding assertion failure",
  arXiv 2607.01504),
  so a passing harness is a bounded proof, not just a test. AWS's Firecracker
  team "used a tool called Kani ... to prove key properties" of its
  emulated device boundary between untrusted guest and trusted host
  (Brooker and Desai, CACM 2025; see [P](#p)).
- **Cons:** Cook et al. say manually written contracts "plateaued"
  around October 2025, "a fundamental scalability limitation" (§3.2), and list
  generic functions, compiler intrinsics, and concurrency as open
  problems. **Bounded**: loops are unwound unless you use loop contracts,
  which are unstable (`-Z loop-contracts`) and have documented soundness
  caveats (e.g., "Kani does not verify that decreases clause expressions
  are side-effect free", and without a decreases clause proofs "are sound
  assuming the loop terminates";
  [docs](https://model-checking.github.io/kani/reference/experimental/loop-contracts.html)).
  **No concurrency**: its docs say concurrent code is compiled "as if it
  was sequential code"
  ([feature support](https://model-checking.github.io/kani/rust-feature-support.html)).
  No inline assembly ("Kani does not support assembly code for now",
  same page).

[ESBMC](#esbmc) also lists Rust support.

### Other Rust tools

These also handle Rust, but are covered elsewhere, don't fit the
categories above, or are inactive:

- **[VeriFast](#verifast):** covered under C; it handles Rust too,
  including unsafe code.
- **KMIR** (<https://github.com/runtimeverification/mir-semantics>, BSD
  3-clause): its README says it "models the semantics of Rust Stable MIR
  in K" (the K Framework); one of the challenge's
  [accepted tools](#rust-tools).
- **[SAW](#saw)**: covered under C; it verifies Rust via MIR too.
- **Crux-MIR** (part of <https://github.com/GaloisInc/crucible>, BSD
  3-clause): its
  [README](https://github.com/GaloisInc/crucible/blob/master/crux-mir/README.md)
  calls it "a static simulator for Rust programs"
  that "runs a set of test cases and attempts to prove that all assertions
  pass on all valid inputs".
- **Gillian** (<https://github.com/GillianPlatform/Gillian>, BSD
  3-clause): a symbolic-execution platform whose README lists
  "Gillian-C   # Instantiation of Gillian for CompCert-C"; Gillian-Rust is a research extension
  ([arXiv 2403.15122](https://arxiv.org/abs/2403.15122)). **Gillian-C
  has the same license problem as [VST](#vst):** its
  [opam file](https://github.com/GillianPlatform/Gillian/blob/9f4297c6fc9b4abb8f92d74308bb543bf392f642/gillian-c.opam) depends on a CompCert fork,
  and its front end calls `SimplExpr.transl_program`
  ([cParserAndCompiler.ml](https://github.com/GillianPlatform/Gillian/blob/9f4297c6fc9b4abb8f92d74308bb543bf392f642/Gillian-C/lib/cParserAndCompiler.ml)),
  one of the passes only under CompCert's non-commercial license (see
  [closed source tools](#closed-source-tools)). A newer instantiation,
  Gillian-C2, is "based on CBMC as front-end"
  ([opam file](https://github.com/GillianPlatform/Gillian/blob/9f4297c6fc9b4abb8f92d74308bb543bf392f642/gillian-c2.opam)), which avoids CompCert.
- **MIRAI**: an abstract interpreter for Rust MIR. **Inactive: archived
  on GitHub** (see [inactive](#inactive-or-archived)).

## Back ends

Most front ends above don't prove anything themselves: they turn code
and specs into logical formulas and hand those to the general-purpose
provers below. Verification platforms sit in between and generate the
formulas; automatic provers (SMT solvers, automated theorem provers, and
other solvers) try to prove them with no human help; and interactive
proof assistants check proofs that a human or AI writes. Their licenses
matter because a tool's whole chain must be acceptable.

### Verification platforms

An intermediate verification language is a simple programming language
with specs, designed to be a translation target: a C or Rust front end
translates into it, and the platform generates the proof goals and sends
them to solvers, so each front end doesn't have to.

#### Why3

- <https://www.why3.org/>. LGPL-2.1
  ([opam metadata](https://opam.ocaml.org/packages/why3/why3.1.8.2/):
  `LGPL-2.1-only`). Both [Frama-C](#frama-c)/WP and
  [Creusot](#creusot) use it.
- Sends goals to many automatic provers ([Alt-Ergo](#alt-ergo),
  [cvc5](#cvc5), [Z3](#z3), Vampire, E, and more) and interactive ones
  ([Rocq](#rocq), [Isabelle](#isabelle), PVS), per its
  [prover detection file](https://gitlab.inria.fr/why3/why3/-/blob/master/share/provers-detection-data.conf).
  Front ends include [Frama-C](#frama-c)/WP, SPARK (Ada), and
  [Creusot](#creusot) (all listed under "Projects using Why3" on its
  home page).
- Records what proved each goal in a [session](#proof-sessions-and-scripts).

#### Viper

- <https://github.com/viperproject> (e.g., the Silicon verifier, MPL-2.0).
  Built around separation-logic-style permissions. Its developers built
  [Prusti](#prusti) (Rust), Gobra (Go), and Nagini (Python) on it, and
  it's used by others, including the VerCors project
  ([Viper](https://www.pm.inf.ethz.ch/research/viper.html)).

#### Boogie

- <https://github.com/boogie-org/boogie>. MIT. Its default solver is
  [Z3](#z3). Used by Dafny's verifier (per Boogie's README) and by
  [SMACK](#seahorn-and-smack); it has
  [fine-grained result caching](#result-caches).

### SMT solvers

An SMT (satisfiability modulo theories) solver decides *satisfiability*:
it answers "is there any set of values that makes this formula true?"
The "theories" are the kinds of values and operations it has built-in,
specialized algorithms (*decision procedures*) for, such as integer
arithmetic, *bit vectors* (fixed-size machine integers), and arrays.
Verification tools use that to prove claims: they ask whether any values
make the claim *false* (i.e., whether its negation is satisfiable). If
the solver shows there are none (the negation is *unsatisfiable*), the
claim is proved; if it finds some, that's a *counterexample*. It needs
no human help, but it can time out.

#### Z3

- <https://github.com/Z3Prover/z3>. MIT. We used 4.13.3 (5.5.0 is
  current; [releases](https://github.com/Z3Prover/z3/releases)).
- Writes [Z3 proofs](#z3-proofs) in two forms (legacy proof terms and
  newer proof logs), and *unsat cores* (the subset of assumptions a
  proof actually needed; see [hints](#hints)).

#### cvc5

- <https://github.com/cvc5/cvc5>. Modified BSD. We used 1.3.2 (1.4.2 is
  current; [releases](https://github.com/cvc5/cvc5/releases)).
- The most complete [proof certificate](#proof-certificates) support I
  found: writes [CPC](#cpc), [Alethe](#alethe), and [LFSC](#lfsc).

#### Alt-Ergo

- <https://github.com/OCamlPro/alt-ergo>. **Current versions are under
  the OCamlPro Non-Commercial License.** Version 2.4.x is available as
  `alt-ergo-free` under CeCILL-C, which is what we used (its README: "We
  also publish a free release of Alt-Ergo under the terms of
  [CeCILL-C License v1]"); the FSF calls CeCILL-C a free license that is
  incompatible with the GPL
  ([FSF](https://www.gnu.org/licenses/license-list.html#CeCILL-C)).
- **Is the free version maintained?** Only as delayed re-releases by
  OCamlPro, and the delay is long. Its
  [releases](https://github.com/OCamlPro/alt-ergo/releases) show
  `v2.4.3-free` published 2026-02-05, nearly three years after 2.4.3
  itself (2023-04-27); the previous free release was `2.3.3-free`
  (2022-05-20). Meanwhile the non-free line reached 2.6.5 (2026-11-10).
  There's no separate free branch receiving fixes between those
  re-releases. I found no maintained community fork of the free code:
  GitHub's 39 forks of the repository (checked 2026-12-06) are copies of
  the current (non-commercial) tree, and the only one with releases
  holds what look like 2024 release-process tests. So if
  you need an OSS-only chain, plan on Alt-Ergo lagging by years, and
  lean more on [cvc5](#cvc5) and [Z3](#z3).
- Doesn't write proof certificates, but can save [hints](#hints) for
  replay (unsat cores and the axioms it used).
- It can matter a lot: in [Lawall et al.](https://doi.org/10.1007/978-3-031-74776-2_8)'s kernel scheduler study, Alt-Ergo
  2.5.3 (newer than `alt-ergo-free`) was the only one of four solvers that
  proved every goal ("Within 1000 seconds, Alt-Ergo was able to prove all
  verification conditions for all variants", §4.1, p. 210; see
  [Frama-C](#frama-c)), so the license question
  isn't academic. I haven't measured how much `alt-ergo-free` 2.4 loses
  compared to current versions.

#### veriT

- <https://www.verit-solver.org/>. BSD (its home page: "veriT is
  open-source and distributed under the BSD license"). It's the original
  producer of [Alethe](#alethe) proofs, and [Isabelle](#isabelle) can
  replay them (the home page says Isabelle/HOL "reconstructs the proofs
  generated by veriT inside the trusted kernel").

### Automated theorem provers

Automated theorem provers (ATPs) and [SMT solvers](#smt-solvers) both
prove things with no human help, but they're built for different kinds
of problems:

- **ATPs are best at general logical reasoning.** You give one some
  facts (*axioms*, e.g., definitions of your data structures) and a
  claim (the *conjecture*), and it searches for a chain of logical steps
  from the axioms to the conjecture. They're especially good with
  *quantifiers*: "for every x" (universal) and "there is some x"
  (existential), which come up when reasoning from general rules. Most
  handle *first-order logic*, where quantifiers range over values but
  not over functions or properties. Some newer ones, such as
  Zipperposition, handle *higher-order logic*, where you can also say
  "for every function f" or "for every property P".
- **SMT solvers are best at concrete computation,** such as integer
  arithmetic, bit operations, and arrays, using a fast decision
  procedure for each theory (see [SMT solvers](#smt-solvers)).

The line isn't sharp. Both kinds usually prove a claim by *refutation*:
they assume it's false and show that leads to a contradiction. And many
ATPs also handle theories such as arithmetic: Vampire's site
says it can reason "in combinations of theories, such as arithmetic,
arrays, and datatypes", and it accepts the SMT solvers' input format
([Vampire](https://vprover.github.io/)).

**Terminology varies, so watch for it.** Some tools call every automatic
prover an "ATP", including SMT solvers: Why3's prover configuration
labels all of them that way. Others treat them as separate kinds:
Isabelle's Sledgehammer manual lists "automatic theorem provers (ATPs)"
and "satisfiability-modulo-theories (SMT) solvers" separately. This
document uses the narrower meaning, as Sledgehammer does.

**In practice,** code verification goals are full of arithmetic and bit
operations, so SMT solvers usually do most of the work; I think that's
why the deductive verification work cited here used them (e.g., Lawall et
al.'s kernel studies; see [Frama-C](#frama-c)). ATPs help most on goals
that are mostly quantified reasoning from axioms you've defined. They share
a standard problem format and benchmark library,
[TPTP](https://www.tptp.org/).

- **Where they're used:** [Why3](#why3) can call Vampire, E (as
  "Eprover"), SPASS, iProver, Princess, Beagle, Zenon, Zenon Modulo, and
  Metis, among others
  ([Why3's prover list](https://gitlab.inria.fr/why3/why3/-/blob/master/share/provers-detection-data.conf)).
  [Isabelle](#isabelle)'s Sledgehammer runs ATPs (e.g., E, SPASS,
  Vampire, and Zipperposition) and SMT solvers in parallel on a goal;
  "For each successful prover, Sledgehammer gives a one-line Isabelle
  proof", which Isabelle's kernel then checks
  ([Sledgehammer manual](https://isabelle.in.tum.de/doc/sledgehammer.pdf)).
  That's a good pattern for trust: the ATP finds the proof, but you don't
  have to trust it.
- **Vampire:** <https://github.com/vprover/vampire>. "a (modified) BSD
  3-Clause licence"
  ([LICENCE](https://github.com/vprover/vampire/blob/master/LICENCE)).
  Active.
- **E:** <https://github.com/eprover/eprover>. "licensed under both the
  GNU General Public License (2.0 or later), and the GNU Lesser General
  Public License (2.1 or later)" (its `COPYING` file). Active.
- **Zipperposition:** <https://github.com/sneeuwballen/zipperposition>.
  BSD-2-Clause. A higher-order prover; last push 2026-10-26.

### SAT, Horn-clause, and specialized solvers

Some tools use other kinds of automatic solvers:

- **SAT solvers** decide pure Boolean formulas. Bounded model checkers
  reduce programs to SAT: [Kani](#kani) passes its choice of MiniSat,
  CaDiCaL (the default), or Kissat to its CBMC engine
  ([Kani attributes](https://github.com/model-checking/kani/blob/main/docs/src/reference/attributes.md)).
  CaDiCaL (<https://github.com/arminbiere/cadical>) and Kissat
  (<https://github.com/arminbiere/kissat>) are MIT-licensed and active.
  SAT solvers can write [DRAT and LRAT](#drat-and-lrat) certificates.
- **Constrained Horn clause (CHC) solvers** find loop invariants
  automatically, which is how some model checkers prove unbounded
  properties. [SeaHorn](#seahorn-and-smack)'s "main back-end solver is
  [Spacer](https://github.com/Z3Prover/z3/tree/master/src/muz/spacer)",
  part of [Z3](#z3) ([README](https://github.com/seahorn/seahorn)). Others
  include Eldarica (<https://github.com/uuverifiers/eldarica>, BSD) and
  Golem (<https://github.com/usi-verification-and-security/golem>, MIT;
  Eldarica's LICENSE is BSD 3-clause-style),
  and they're compared annually in [CHC-COMP](https://chc-comp.github.io/).
- **Specialized provers** handle domains general solvers struggle with.
  E.g., Why3 can call Gappa, "a tool intended to help verifying and
  formally proving properties on numerical programs dealing with
  floating-point or fixed-point arithmetic"
  ([Gappa](https://gappa.gitlabpages.inria.fr/)), as well as COLIBRI and
  MetiTarski.

### Interactive proof assistants

A proof assistant (or interactive theorem prover) checks proofs that a
human or AI writes step by step. It's designed for creating proofs
interactively, not for finding them automatically, though most include
some automation and can call automatic provers (e.g., Sledgehammer). It
can prove things automated solvers can't, and every proof is checked by a
small, trusted kernel.

#### Rocq

- Formerly Coq, <https://github.com/rocq-prover/rocq>. LGPL-2.1. Used by
  [Frama-C](#frama-c)/WP (interactive goals), [VST](#vst),
  [RefinedC](#refinedc), RefinedRust, and the [Aeneas](#aeneas) and
  [hax](#hax) back ends. [SMTCoq](#reconstruction-in-proof-assistants)
  replays solver proofs in it.
- **Kernel use:** Edamana et al., "Improved Tristate Multiplication With
  Formalization in Rocq"
  ([arXiv 2609.39009](https://arxiv.org/abs/2609.39009)). The eBPF
  verifier tracks partially known values as "tnums"; the authors say
  their new tnum multiplication "is now part of the upstream Linux
  kernel, starting from Linux 6.18", with Rocq proofs of its soundness and
  of "a modified C implementation" using the kernel's algorithms. They
  note that earlier SMT-based proofs couldn't scale beyond 8 bits, while
  the kernel uses 64. A separate project
  ([linux-ebpf-verifier-proofs](https://github.com/OpenSourceVerif/linux-ebpf-verifier-proofs))
  proves tnum operations sound against Rocq models of them, and watches
  the kernel's `tnum.c` for changes.

#### Lean

- Lean 4, <https://github.com/leanprover/lean4>. Apache-2.0. Back end for
  [Aeneas](#aeneas), [hax](#hax), and [CLean](#clean).
  [Logos](#logos) and [lean-smt](#reconstruction-in-proof-assistants)
  check or replay [CPC](#cpc) proofs in it. [&Atlas](#atlas) is built on
  it.
- **Checking proofs you didn't write:** Lean's reference manual,
  ["Validating a Lean Proof"](https://lean-lang.org/doc/reference/latest/ValidatingProofs/),
  gives an escalating series of checks. Its definition of a possibly
  "malicious" proof explicitly "includes un-reviewed AI-generated proofs
  and programs". The checks are: run `#print axioms` and accept only
  `propext`, `Classical.choice`, and `Quot.sound` (anything with `_native`
  means `native_decide` was used, trusting the compiler); and, for the
  gold standard, `lake comparator --paranoid`, which checks the proofs
  against a separately written, trusted statement file in a sandbox
  using several independently written kernels (the official one,
  con-leche, con-ron, [lean4lean](https://github.com/digama0/lean4lean),
  and [nanoda](https://github.com/ammkrn/nanoda_lib)). It also notes that
  "Lean can establish that a statement has been proven, but not whether
  it is the intended statement". I think the same ideas apply to Rocq:
  check `Print Assumptions`, and recheck compiled proofs with a separate
  checker.

#### Isabelle

- Isabelle/HOL, <https://isabelle.in.tum.de/>. Its site says it's
  distributed under "a conglomerate of open-source licenses", with the
  main code base BSD-style; Isabelle2026 came out in October 2026. Used by
  seL4 and [AutoCorres2](#autocorres2); its `smt` method
  [replays](#reconstruction-in-proof-assistants) Z3 and veriT proofs.

#### HOL4 and HOL Light

- **HOL4**, <https://hol-theorem-prover.org/> (the "HOL Interactive
  Theorem Prover"); source at <https://github.com/HOL-Theorem-Prover/HOL>
  (BSD-style 3-clause license text; latest release Trindemossen-2,
  2025-08-12; active). A proof assistant for higher-order logic and a
  back end for [Aeneas](#aeneas). CakeML, the verified compiler behind
  the [cake_lpr](#drat-and-lrat) checker, is built in it ("HOL4 is a
  proof assistant implementing classical higher-order logic", cake_lpr
  paper, §2.1).
- **HOL Light**, <https://github.com/jrh13/hol-light> (BSD-style license
  text, with some files under other licenses; Release-3.2.0,
  2026-11-14): "an interactive theorem prover / proof checker" written
  in OCaml (its README). AWS uses it for
  [s2n-bignum](#proving-compiled-code)'s machine-code proofs.

#### F\*

- <https://fstar-lang.org/>; source at <https://github.com/FStarLang/FStar>
  (Apache-2.0; release v2026.11.29). "A proof-oriented language &
  verification framework" that "combines functional programming, precise
  specifications, and machine-checked proofs" (its site). Unlike the
  proof assistants above, it relies on an SMT solver for automation: it
  needs a "Particular version of Z3" at run time
  ([INSTALL.md](https://github.com/FStarLang/FStar/blob/master/INSTALL.md)).
  It's a back end for [Aeneas](#aeneas) and [hax](#hax), and
  [HACL\*](#generating-verified-code) is written in its Low\* subset and
  compiled to C.

## Design-level tools

The tools above check code. These instead check a *model*: a separate,
simplified description of an algorithm or protocol, written in the
tool's own language. A model checker then explores every reachable
state of the model (its *state space*), usually for small
configurations (e.g., two or three threads), looking for a violated
assertion or property. This is how people most often verify concurrent
and distributed designs, which code-level tools mostly can't handle (see
[What kind of tool is it?](#what-kind-of-tool-is-it)). The catch: unless
something links the model to the code, a correct model doesn't show
that the code is correct, and the two can drift apart.

### TLA+

- **Links and status:** <https://lamport.azurewebsites.net/tla/tla.html>;
  tools at <https://github.com/tlaplus/tlaplus> (MIT; v1.8.0 prerelease
  2026-12-06; last full release v1.7.4, 2024-08-05). The TLAPS proof system is at
  <https://github.com/tlaplus/tlapm> (BSD-2-Clause; active).
- **What it does:** you write a specification of a system's possible
  behaviors in TLA+ (or in PlusCal, a more code-like language translated
  into TLA+). The TLC model checker exhaustively checks it for small
  configurations, and TLAPS can prove properties for all
  configurations. It has no C or Rust support.
- **Related tools:** Apalache (<https://github.com/apalache-mc/apalache>,
  Apache-2.0, v0.63.0) "translates TLA+ into the logic supported by SMT
  solvers such as Microsoft Z3 and CVC5" and can check inductive
  invariants and bounded executions (its README). Quint
  (<https://github.com/quint-co/quint>, Apache-2.0, v0.35.0) "is inspired
  by TLA+ (the language) but provides an alternative surface syntax",
  which it calls "minimal and regular" (its
  [README](https://github.com/quint-co/quint/blob/main/quint/README.md)).
- **Experience:** Newcombe et al., "How Amazon Web Services Uses Formal
  Methods", CACM 2015 ([DOI](https://doi.org/10.1145/2699417)); quotes
  here are from their 2014
  [preprint](https://lamport.azurewebsites.net/tla/formal-methods-amazon.pdf).
  They used TLA+ on "10 large complex real-world systems", and "in every
  case TLA+ has added significant value". E.g., for DynamoDB's
  replication and group-membership system, their table reads "Found 3
  bugs, some requiring traces of 35 steps". Engineers "have been able to
  learn TLA+ from scratch and get useful results in 2 to 3 weeks". They
  also note its limit: they "would like to verify that the executable
  code correctly implements the high-level specification", but knew of
  no tools that could do that for systems like theirs.

### SPIN

- **Links and status:** <https://spinroot.com/>;
  <https://github.com/nimble-code/Spin> (BSD-3-Clause license text; last
  push 2026-11-03).
- **What it does:** you write a model in Promela, a C-like modeling
  language for concurrent processes, and SPIN exhaustively checks it.
  Its overview says it reports "deadlocks, race conditions" and other
  errors, and can check "all correctness requirements expressible in
  linear time temporal logic" (*LTL*, a way to state properties about
  sequences of events, e.g., "every request eventually gets a reply")
  ([SPIN overview](https://spinroot.com/spin/what.html)). It has two
  links to C: Promela models can embed C code fragments
  ([`c_code`](https://spinroot.com/spin/Man/c_code.html)), and Modex
  "can be used to mechanically extract verification models from
  implementation level C code", guided by a user-written test harness
  ([Modex](https://spinroot.com/modex/)). Modex is old (version 2.10,
  2017; last push 2025-01-03), and its
  [repository](https://github.com/nimble-code/Modex) has no license file.
- **Kernel use:** Paul McKenney's "Using Promela and Spin to verify
  parallel algorithms" ([LWN, 2007](https://lwn.net/Articles/243851/))
  shows how to hand-translate kernel concurrency algorithms into Promela,
  including QRCU (an RCU variant). He calls Promela "a very powerful
  tool for validating small parallel algorithms" but "it should not be
  the only tool": his confidence in QRCU came from the Promela validation, a proof
  of correctness, and stress testing together.

### P

- **Links and status:** <https://github.com/p-org/P>. MIT. Active (last
  push 2026-12-02).
- **What it does:** P lets you "model system designs as communicating
  state machines" and model-check them; its PObserve component checks
  service logs against P monitors, to "validate that production systems
  conform to their formal P specifications" (its
  [README](https://github.com/p-org/P)). That log checking is one way to
  tie a model to running code.
- **Experience:** Brooker and Desai, "Systems Correctness Practices at
  Amazon Web Services", CACM 2025
  ([article](https://cacm.acm.org/practice/systems-correctness-practices-at-amazon-web-services/);
  [archived copy](https://web.archive.org/web/20261203173021/https://cacm.acm.org/practice/systems-correctness-practices-at-amazon-web-services/)),
  say AWS adopted P because "many engineers struggled to learn and become
  productive with TLA+", whose notation "more closely resembles
  mathematics than the imperative programming languages most developers
  are familiar with". Teams across AWS, including S3, EBS, DynamoDB,
  Aurora, and EC2, use it; e.g., "P was used in migrating Simple Storage
  Service (S3) from eventual to strong read-after-write consistency" and
  "helped eliminate several design-level bugs early". They describe
  PObserve (2023) as "bridging the gap between the P specification of the
  system design and the production implementation (typically in
  languages like Rust or Java)".

### Alloy

- **Links and status:** <https://alloytools.org/>;
  <https://github.com/AlloyTools/org.alloytools.alloy> (its `LICENSE`
  file is Apache-2.0 text headed "THIS IS NOT VALID YET! CURRENTLY CODE IS
  UNDER MIT LICENSE"; v6.2.0, 2025-01-09).
- **What it does:** "an open source language and analyzer for software
  modeling" ([home page](https://alloytools.org/)); "the Alloy Analyzer,
  is a solver that takes the constraints of a model and finds structures
  that satisfy them" ([about](https://alloytools.org/about.html)). It's best at structures
  and relations, such as data models and access rules.
- **Experience:** AWS's TLA+ paper (above) says Pamela Zave "used a
  language called Alloy to find serious bugs in the membership protocol"
  of the Chord distributed system, but that AWS "found that Alloy is not
  expressive enough for many of our use cases" (e.g., "dynamic sequences
  containing nested records with multiple fields"), which led them to
  TLA+.

### The Linux kernel memory model and herd7

- **Links and status:** the model is in the kernel tree,
  [`tools/memory-model/`](https://github.com/torvalds/linux/tree/master/tools/memory-model);
  the herd7 tool that runs it is part of
  <https://github.com/herd/herdtools7> (mostly CeCILL-B, per its
  `LICENSE.txt`; active). The model is described in Alglave, Maranget,
  McKenney, Parri, and Stern, "Frightening Small Children and
  Disconcerting Grown-ups: Concurrency in the Linux Kernel", ASPLOS 2018
  ([DOI](https://doi.org/10.1145/3173162.3177156);
  [PDF](http://www0.cs.ucl.ac.uk/staff/j.alglave/papers/asplos18.pdf)).
- **What it does:** the Linux kernel memory model (LKMM) formally defines
  which orderings of memory accesses the kernel's weak memory model
  allows (see [What kind of tool is it?](#what-kind-of-tool-is-it)). You
  write a *litmus test*, a few small threads in "a small fragment of the
  full C language"
  ([litmus-tests.txt](https://github.com/torvalds/linux/blob/master/tools/memory-model/Documentation/litmus-tests.txt))
  using kernel primitives such as `READ_ONCE()` and
  `smp_store_release()`, plus a question about a final state; herd7
  "exhaustively explores the state space of small litmus tests" to say
  whether that state can happen (the model's
  [README](https://github.com/torvalds/linux/blob/master/tools/memory-model/README)).
  Kernel 7.3.7's `tools/memory-model/litmus-tests/` has 35 example
  tests.
- **Why it matters here:** it's the formal tool kernel developers already
  use for memory-ordering questions, such as whether a barrier is
  needed. It checks small extracted snippets, not whole kernel
  functions, and its documentation lists limitations, starting with
  "Compiler optimizations are not accurately modeled"
  ([litmus-tests.txt](https://github.com/torvalds/linux/blob/master/tools/memory-model/Documentation/litmus-tests.txt)).

## Proving compiled code

Most tools above prove properties of source code, so you must also trust
the compiler (and the tool's model of the language) to preserve them.
Another approach is to compile first and prove properties of the
resulting machine code, using a formal *semantics* (precise model) of
the instruction set architecture (*ISA*), e.g., x86-64, AArch64, or
RISC-V. DeepMind's Signal paper (below) states the trade-off: there's
"no need to model the semantics of high-level languages like Rust and
C++ or assume that the compiler is correct", but "proofs at this level
are long"; "a substantial fraction of our proofs concerns registers,
stack frames and memory layout, which source-level abstractions would
hide". It argues that AI now makes such long proofs affordable. You
still trust the ISA model, the model of the operating system, and the
specs.

- **libsignal (Google DeepMind, 2026):** Chaudhuri et al., "AlphaProof
  Code: Verifying Signal's Security at the Machine-Code Level"
  ([PDF](https://storage.googleapis.com/gdm-deepmind-com-prod-public/media/documents/Formal_Verification_of_Signal_4.pdf);
  [Lean development](https://google-deepmind.github.io/code-verification)).
  They compiled unmodified libsignal v0.105.4 "with the standard
  compiler" to an AArch64 Linux binary and proved forward secrecy, authentication,
  post-compromise security, and handshake secrecy for its one-to-one
  sessions (group messaging is out of scope). AI agents "generated about
  6.5 million lines of machine-checked Lean proof code, resting on about
  26,000 lines of trusted specifications and AArch64 semantics", and "the
  Rust compiler is not trusted". The work "was done by a team of five
  over four weeks". Cryptographic primitives are modeled by trusted
  contracts, and as a check, reintroducing two previously fixed libsignal
  bugs made the security theorem provably false.
- **OSS-Fuzz libraries and the kernel's zlib (Anthropic and Theorem,
  2026):** "LLMs are making formal software verification feasible at a
  much larger scale"
  ([article](https://www.anthropic.com/research/formal-verification)).
  Claude turned existing fuzz tests into specs ("this test suite always
  passes") over compiled RISC-V binaries and proved "no crashes on any
  input (up to 64 MB) for 239 entry points across 123 different OSS-Fuzz
  libraries", about 180 million lines of Rocq; the attempt also found and
  fixed bugs. Separately, it proved "that the zlib implementation in the
  Linux kernel" implements a Claude-written spec of RFC 1950, at the
  x86-compiled binary level, using Claude-generated "(and heavily
  tested)" x86 semantics. Limits it states: the proofs assume
  "single-threaded, static RISC-V binaries linked against musl libc", and
  AddressSanitizer "doesn't detect all memory safety bugs". See
  [Proofs about zlib](#proofs-about-zlib) for the zlib parts.
- **xv6 on RISC-V (2026):** Kaashoek and Zeldovich, "Extending concurrent
  separation logic to the hardware level to verify the xv6 OS kernel on
  RISC-V with AI agents"
  ([arXiv 2609.04043](https://arxiv.org/abs/2609.04043)), built MachCSL,
  which adapts Iris-based concurrent separation logic to "the Sail RISC-V
  semantics", and verified the xv6 teaching kernel ("6,657 lines of C and
  assembly code", with multi-core support, fine-grained locking,
  interrupts, and DMA). They "uncovered 11 bugs in the xv6
  implementation, as well as one bug in the Sail RISC-V semantics, and
  one bug in Sail's Lean extraction", and
  the effort "took us 102 days", with LLM-based agents doing much of the
  low-level reasoning. It's the closest result I found to verifying a
  concurrent Unix-like kernel down to the hardware.
- **seL4's binary (2013):** Sewell, Myreen, and Klein, "Translation
  Validation for a Verified OS Kernel", PLDI 2013
  ([DOI](https://doi.org/10.1145/2491956.2462183);
  [PDF](https://www.cse.chalmers.se/~myreen/pldi13.pdf)), extended
  seL4's proofs "from 9 500 lines of C source code to the binary level"
  by proving that each compiled function refines its C semantics, for
  "binaries generated by unmodified gcc 4.5.1 at optimisation level 1"
  (and most of seL4 at level 2), "almost fully" automated with SMT
  solvers. This is a different technique, *translation validation*:
  check each compiler output instead of proving the compiler correct.
- **s2n-bignum (AWS):** <https://github.com/awslabs/s2n-bignum>
  (Apache-2.0, ISC, or MIT-0). Hand-optimized x86-64 and AArch64 assembly
  routines for cryptographic arithmetic, "each function is accompanied by
  a machine-checked formal proof in [HOL-Light](#hol4-and-hol-light) that its mathematical
  result is correct, based on a formal model of the underlying machine"
  (its README). AWS's 2025 CACM article (see [P](#p)) reports using HOL
  Light to prove the correctness of RSA optimizations for its ARM-based
  Graviton 2 processor, which "could improve throughput by up to 94%".
- **ACL2's x86 model:** Goel, Hunt, and Kaufmann's x86isa library
  ([source](https://github.com/acl2/acl2/tree/master/books/projects/x86isa))
  is "a specification of the x86 instruction set architecture" in
  [ACL2](#other-tools-briefly) that also contains "proofs of correctness
  of some x86 machine-code programs" (its
  [README](https://github.com/acl2/acl2/blob/master/books/projects/x86isa/README)).

## Generating verified code

Another way to get verified C is to write and prove the code in a
verification-oriented language, then generate C from it. The Linux
kernel already contains such code: two Curve25519 implementations whose
headers say each is "a machine-generated formally verified
implementation", one from HACL\* and one from fiat-crypto, which "has
been tweaked to be suitable for use in the kernel"
([`curve25519-hacl64.c`](https://github.com/torvalds/linux/blob/master/lib/crypto/curve25519-hacl64.c),
[`curve25519-fiat32.c`](https://github.com/torvalds/linux/blob/master/lib/crypto/curve25519-fiat32.c)).
Those kernel tweaks are outside what was proved.

- **HACL\*:** <https://github.com/hacl-star/hacl-star>. Apache-2.0.
  Cryptographic algorithms "written in a subset of [F\*](#f) called Low\* and
  compiled to C", "formally verified ... for memory safety, functional
  correctness, and secret independence" (its README). It's now "in
  maintenance mode".
- **fiat-crypto:** <https://github.com/mit-plv/fiat-crypto> (MIT,
  Apache-2.0, and BSD-1-Clause license files). "Synthesizing
  Correct-by-Construction Code for Cryptographic Primitives" (its README)
  in [Rocq](#rocq).

This works well for small, self-contained, performance-critical code
like cryptography; it doesn't help verify existing code.

## Asking an AI for specs that capture intent

A proof finds a defect only if the spec says what the code *should*
do. A spec derived from the code lets the code define its own spec, so
the proof succeeds whatever the code does. An AI asked to "write a
spec for this function" may do just that, since the code is the most
detailed description it has. And while proving, it's tempting to
weaken a spec (e.g., add a precondition) until it proves, which can
hide the very defect the proof found.

Our experience is limited, so treat this as a reasonable start, not a
well-tested method. In our `ihex` experiment, the request was to "derive
its correct spec, then try to prove it; if that fails, see if you can
identify why". The AI wrote the intended spec (a record's size is its
6-byte header plus its data length), and the failed proof exposed a
real defect in the Linux kernel's `ihex_binrec_size()`: the size wraps
around in a 16-bit result (see the [lab notebook](lab-notebook.md),
"experiment C"). A spec that followed the code would have proved.

Here's reusable starting text to give an AI. Replace `FUNCTION` with
the function, method, or procedure to specify, and `SPEC-LANGUAGE`
with its specification language (e.g., ACSL for Frama-C). Drop step 7
if you don't want the AI to stop for your review.

```text
Write a formal specification, in SPEC-LANGUAGE, for what FUNCTION is
*meant* to do. Assume the code may have bugs; don't describe what the
code does.

1. Base the spec first on sources other than its body: its name,
   signature, comments, documentation, type definitions, callers, and
   relevant standards. Use the body only for details those leave open
   (e.g., which error code is returned when). Label each clause with
   its source, marking body-derived ones as unconfirmed. If the body
   disagrees with the other sources, report a possible defect; don't
   change the spec to match the body.
2. State the intended results: what it returns and what it may change,
   including for edge cases (zero, maximum values, empty or too-short
   input).
3. For every input it can receive, including malformed or hostile
   input, require that it terminates, stays within memory bounds, and
   has no undefined behavior (e.g., overflow or out-of-range shifts).
4. Add a precondition only if every caller guarantees it or the
   interface documents it, and say which.
5. If the intent is unclear or the sources disagree, ask me; don't
   guess.
6. Make the spec relatively clear to developers new to formal methods:
   use meaningful names, and comment only where the spec isn't already
   clear (e.g., custom definitions, unfamiliar notation, or why a
   clause exists).
7. Show me the spec, with each clause's source, and wait for my review
   before proving.
8. Prove the unmodified code against the spec, enabling the tool's
   checks for undefined behavior and contradictory (vacuous)
   preconditions if it has them. For each unproved goal, decide
   whether it's false or just hard for the provers. If it's hard, you
   may add proof aids that must themselves be proved (loop invariants,
   intermediate facts stated in the code, and lemmas), but no axioms
   or other unproved assumptions. If it's false, report whether you
   think the code or the spec is wrong, with a concrete failing input.
   Don't change the spec unless I agree.
```

Why these steps, with examples in ACSL, the language of
[Frama-C](#frama-c):

- **Step 1:** if practical, give the AI only the other sources at
  first. Body-derived clauses are the ones a reviewer should check
  first.
- **Steps 2 and 3:** in `ihex`, a result clause (ACSL `ensures`) found
  the defect, and the safety requirements are why it matters: a crafted
  image can cause a hang or an out-of-bounds read. In Frama-C, `loop
  variant` clauses let WP prove termination, and `-wp-rte` adds checks
  for undefined behavior.
- **Step 4:** a function that validates untrusted input can't assume
  it's valid. Contradictory preconditions are worse: every goal then
  proves trivially. Frama-C's `-wp-smoke-tests` detects them (our
  [`hex2bin` script](proofs/hex2bin/prove.sh) uses it).
- **Step 7:** human review against intent is the main defense against
  a wrong spec. You can also have one AI session write the spec without
  seeing the body and another do the proof.
- **Step 8:** proof aids (ACSL `loop invariant`, `assert`, and `lemma`)
  don't change what's proved; assumptions (`axiom`, `admit`) are
  trusted, not checked. Changing the spec changes what's proved, so a
  human should agree to it.

## Trusting proofs

A proof is only as trustworthy as the tools that produced it, the specs
it proves, and the assumptions it makes. This section covers how tools
fail and how to recheck their proofs independently, including with
proof certificates. For keeping proofs working as code changes, see
[Maintaining proofs](#maintaining-proofs); for which records serve
which purpose, see [why keep proof records](#why-keep-proof-records).

### Not a perfect guarantee

Formal methods in practice are not a perfect guarantee. Three kinds of
things can go wrong, and this document has evidence for each:

- *Tools fail.* Every proof tool I know of has had bugs, and some are
  soundness bugs, meaning the tool can "prove" something false (see
  [tool bugs and how to counter them](#tool-bugs-and-how-to-counter-them)).
- *Specs are wrong.* The spec may be incomplete, or simply not what you
  meant; a proof of the wrong spec proves nothing useful (see
  [asking an AI for specs that capture
  intent](#asking-an-ai-for-specs-that-capture-intent)).
- *Assumptions are wrong.* Every proof assumes things about its
  environment, e.g., that the hardware behaves the way the model says,
  that nothing else breaks the memory model, and that each trusted
  contract holds. If an assumption is wrong, the proof is right about
  what it assumed and wrong about the world.

None of this makes formal methods useless. A proof covers *every*
execution within its stated scope, not just the ones a test tried, and
in the studies I found, verified parts held up far better than
comparable unverified code (see [tool bugs and how to counter
them](#tool-bugs-and-how-to-counter-them)). The right claim, I think,
is that they greatly improve correctness, but only within their
constraints.

[formalverification.fail](https://formalverification.fail/) is a
timeline (2017 to 2026) of examples where formal verification went
wrong: soundness bugs in solvers and proof kernels, wrong specs, broken
assumptions, and proofs whose scope didn't cover what failed. The
examples are real; I'd read the page as a list of the failure modes to
plan for, and many of its incidents are already documented in this
section's sources. They show where the method goes wrong, but they
don't make it useless.

Every approach has limits. Tests and fuzzing try a small fraction of
the possible executions and miss what you didn't try; code review
misses what the reviewer didn't think to look for; static analysis
trades completeness for coverage. Formal methods counters those limits
by checking every execution in its stated scope, and its own limits
are countered the same way: tests and fuzzing for behavior a spec
leaves out, a second tool or checker for tool bugs (see [tool bugs and
how to counter them](#tool-bugs-and-how-to-counter-them)), and human
review for the spec that isn't what you meant. Each approach's weakness
is another's strength, so I think you combine approaches rather than
pick one.

A good analogy is bridge engineering. The math for bridges has the same
failure modes: wrong load assumptions, material defects, errors in the
design. Bridges still collapse even with math, but much more rarely,
and we require the use of structural analysis for large bridges
*because* it helps; in practice a bridge also gets inspections,
material tests, and load checks. Formal methods is the same for
software: it makes failure much rarer, and where the stakes are high,
it may be worth using.

### Tool bugs and how to counter them

Every proof tool I know of has had bugs, including bugs that let it
"prove" something false. That doesn't make the tools useless; it means
you should treat a proof like any other engineering evidence and check
it in more than one way. Good starting points are Pollack's "How to
Believe a Machine-Checked Proof" (1997,
[BRICS RS-97-18](https://www.brics.dk/RS/97/18/BRICS-RS-97-18.pdf)),
which argues for rechecking proofs with a small, simple, independent
checker, and Lean's
["Validating a Lean Proof"](https://lean-lang.org/doc/reference/latest/ValidatingProofs/)
(see [Lean](#lean)).

**The evidence that tools have bugs:**

- **SMT solvers:** Winterer, Zhang, and Su, "Validating SMT Solvers via
  Semantic Fusion", PLDI 2020
  ([DOI](https://doi.org/10.1145/3385412.3385985)), found 45 confirmed
  bugs in Z3 and CVC4 in four months, 29 of them soundness bugs (wrong
  answers); 41 were fixed. They note that "almost all critical SMT solver
  bugs in Z3 and CVC4 have been uncovered directly by their client
  applications" (§1). Their project page (last modified 2022-12-12, per
  its HTTP header) counts 1,199 Z3 bugs (889 fixed) and 465 CVC4/cvc5 bugs (354
  fixed) found by their fuzzers, including 386 and 77 soundness bugs (256
  and 68 fixed) ([Project Yin-Yang](https://testsmt.github.io/)).
- **Proof assistant kernels:** Rocq keeps a public list of its critical
  (soundness) bugs since version 8.0
  ([critical-bugs.md](https://github.com/rocq-prover/rocq/blob/master/dev/doc/critical-bugs.md),
  updated 2026-12-02). It has 109 entries, 5 of them under "Non fixed
  bugs"; 15
  credit AI tools (Gemini, OpenAI, or Claude) with finding or exploiting
  the bug. Several Lean releases in 2026 fixed kernel soundness bugs that
  could accept a proof of `False`
  ([4.32.1](https://lean-lang.org/doc/reference/latest/releases/v4.32.1/),
  [4.32.2](https://lean-lang.org/doc/reference/latest/releases/v4.32.2/),
  and [4.33.1](https://lean-lang.org/doc/reference/latest/releases/v4.33.1/),
  where one bogus proof "was also accepted by nanoda, an independent
  implementation of the Lean kernel"). Separately, Trail of Bits used a
  Lean bug where compiled code disagreed with the logic to "prove"
  Fermat's Last Theorem via `native_decide`, which "adds the compiler to
  the trusted boundary"; it affected stable Lean through 4.33.1
  ([blog, 2026-09-09](https://blog.trailofbits.com/2026/09/09/a-proof-of-fermats-last-theorem-that-fits-the-margin/)).
- **Checkers too:** a 2026 Z3 pull request fixed a soundness gap in Z3's
  own proof-log checker: in some cases "any logged clause passed as
  `verified-smt`" ([#11248](https://github.com/Z3Prover/z3/pull/11248),
  "Motivation").
- **Front ends and glue:** we found a soundness bug in Frama-C/WP's
  byte-level memory model (`void *` arithmetic), and found that WP reports
  a Rocq proof ending in `Admitted.` (Rocq's command for accepting an
  unfinished proof) as proved (see the lab notebook on the
  [`void *` bug](lab-notebook.md#2026-12-05-1648-to-1731-experiment-c-gregs-fixed-ihexh) and on
  [`Admitted`](lab-notebook.md#protocol-for-a-fair-demonstration), and our draft
  [issue report](frama-c-issue-2-admitted.md)). The 2025
  race-verification study found unsoundness in leading race verifiers (see
  [Goblint](#ikos-mopsa-and-goblint)). Fonseca et al., "An Empirical Study
  on the Correctness of Formally Verified Distributed Systems", EuroSys
  2017 ([DOI](https://doi.org/10.1145/3064176.3064183),
  [PDF](https://homes.cs.washington.edu/~pfonseca/papers/eurosys2017-dsbugs.pdf)),
  found that IronFleet's build tool would "falsely report that any program
  passed verification checks, including programs that asserted false"
  when Z3 crashed, and that Dafny reported files as verified after a user
  interrupted it with SIGINT. They found that "all critical verifier bugs
  were caused by functions that were not part of the core components of
  the verifier".
- **Specs:** the commonest problem may be a spec that doesn't say what you
  meant; see the AWS experience under [CBMC](#cbmc), and [asking an AI
  for specs that capture intent](#asking-an-ai-for-specs-that-capture-intent). A survey of deployed
  verified systems reports that the Ironclad Apps project "found an actual
  bug in the verification tools" and three bugs in its own specs, and that
  22 projects depended on unverified elements such as compilers or proof
  extraction (Huang et al.,
  [arXiv 2301.02206](https://arxiv.org/abs/2301.02206), §8.3).

**Why the tools are still worth using:** a tool bug only matters if it
happens to accept the specific false claim you made, and in the
studies I found, the verified parts held up far better than comparable
unverified code.
Csmith found more than 325 bugs in GCC, LLVM, and other C compilers, but
in CompCert, a verified compiler, it found bugs only in "unproved parts";
after about six CPU-years of trying, CompCert was "the only compiler we
have tested for which Csmith cannot find wrong-code errors" (Yang et al.,
"Finding and Understanding Bugs in C Compilers", PLDI 2011,
[DOI](https://doi.org/10.1145/1993498.1993532),
[PDF](https://users.cs.utah.edu/~regehr/papers/pldi11-preprint.pdf)).
Fonseca et al. found 16 bugs in three verified distributed systems, but
none in the verified protocols despite "more than eight months" of
searching, while mature unverified systems had many protocol bugs. The
bugs they did find came from violated assumptions; "the identified bugs
occur at the interface between verified and other components" (EuroSys
2017, above, Introduction).

**Ways to counter tool bugs**, roughly from cheapest to strongest:

- **Make the tools fail safe, and test that they do.** [Fonseca et
  al.](https://doi.org/10.1145/3064176.3064183) added sanity checks: test cases that "deliberately caused the
  verification process to fail", which detected the NuBuild and Z3 bugs.
  I think every proof CI job should include a few goals that must fail
  (e.g., a false `ensures`) and an `Admitted` proof that must be rejected.
  This repository's [`install.sh`](install.sh) checks that each prover proves a true
  goal, but doesn't yet check that a false one fails.
- **Check for vacuous proofs.** A proof is *vacuous* if its assumptions
  contradict each other, since anything follows from a contradiction.
  Run "smoke tests" that check the assumptions aren't contradictory
  (WP's `-wp-smoke-tests`). Lawall et al. used them "frequently" while
  developing kernel specs; they added about 100 goals and 2 minutes per
  run ([SAS 2024](https://doi.org/10.1007/978-3-031-74776-2_8), §4.1, p. 209).
- **List what a proof assumes.** In Rocq, `Print Assumptions` lists the
  axioms and admitted lemmas a theorem depends on (our workaround for the
  WP `Admitted` bug); in Lean, `#print axioms` does the same.
- **Use several checkers and require them to agree.** The more
  independent they are, the better:
  - several SMT solvers on each goal (e.g., Why3 can run
    [Alt-Ergo](#alt-ergo), [Z3](#z3), and [cvc5](#cvc5) on the same
    goal); that helps against solver bugs, not front-end bugs;
  - a second kernel for proof assistants. Rocq's `rocqchk` is "a
    standalone verifier" for compiled `.vo` files, so *tactics*
    (proof-building commands) or plugins can't taint it ([Rocq
    manual](https://rocq-prover.org/doc/master/refman/practical-tools/coq-commands.html#compiled-libraries-checker-rocqchk)).
    It isn't fully independent: about a third of the entries in Rocq's
    critical-bugs list say `rocqchk` wasn't affected, but many others
    affected both. Lean's `lake comparator --paranoid` runs several
    independently written kernels (see [Lean](#lean));
  - fully independent checkers. Metamath's main database is checked in
    CI by six verifiers: checkmm (C++), metamath.exe (C), smetamath-rs
    and metamath-knife (Rust), mmj2 (Java), and mmverify.py (Python)
    (its jobs whose names start with "Verify"),
    because "using multiple verifiers counters the risk that a verifier
    might have a defect in its implementation"; they're "written by
    different people in different languages", so all of them would have
    to share a defect to accept a bad theorem ([set.mm
    workflow](https://github.com/metamath/set.mm/blob/develop/.github/workflows/verifiers.yml)).
- **Keep [proof certificates](#proof-certificates)** and check them with
  an independent checker, ideally one that is itself verified
  ([Logos](#logos), [cake_lpr](#drat-and-lrat)) or a proof assistant
  kernel. This removes the solver from the trusted base, but not the
  front end that generated the goal.
- **Use foundational tools** (e.g., [VST](#vst), [RefinedC](#refinedc),
  and [AutoCorres2](#autocorres2)), where the program semantics and the
  whole proof are checked by a proof assistant kernel.
- **Track the tools' bug lists, and recheck after soundness fixes.** This
  is where [result caches](#result-caches) matter: a cache entry says a
  particular prover version once accepted a goal, so it also records a
  tool bug's result. Key cache entries by tool version, and when a tool
  fixes a soundness bug, rerun everything with the fixed version and no
  cache (see
  [what goes in the main repository](#what-goes-in-the-main-repository)).
  Caches also make several checkers affordable: each checker's result is
  stored per goal, so only changed goals pay the extra cost.
- **Have someone review the specs.** No checker can tell you that a spec
  says what you meant. One easy trap: "for all x, if x is in S then P(x)"
  is true when S is empty. As I noted in ["The Allsome
  Quantifier"](https://dwheeler.com/essays/allsome.html), "All Martians
  are green" and "All Martians are not green" are "simultaneously true if
  there are no Martians". So a spec such as "every byte read is a hex
  digit" holds trivially when nothing was read; if you mean "and there's
  at least one", say so.

### Proof certificates

A proof certificate records every reasoning step of a solver's proof in a
documented format, so a much simpler, separate *checker* can confirm it
without trusting (or even running) the solver. That's purpose 1 in
[why keep proof records](#why-keep-proof-records); certificates help
speed only for the exact same goal, and then mostly for hard goals. The
terminology varies: "proof certificate", "proof object", "proof log",
and "proof trace" all appear.

#### CPC

- The Cooperating Proof Calculus, cvc5's native and most complete format
  ([docs](https://cvc5.github.io/docs/latest/proofs/output_cpc.html)). Its
  rules are formally defined in Eunoia, a logical framework (under
  `proofs/eo/cpc` in the cvc5 repository, per the docs).
- **Written by:** [cvc5](#cvc5) (`--dump-proofs --proof-format-mode=cpc`;
  `--proof-granularity=dsl-rewrite` for full detail).
- **Read by:** [Ethos](#ethos) and [Logos](#logos); lean-smt
  [replays](#reconstruction-in-proof-assistants) it in Lean.
- Unsupported steps appear as explicit `trust` steps, which checkers
  report: "ethos will return the output incomplete if any trust step is
  used in the proof". The docs say Logos "targets the fragment of CPC
  that is used by safe builds of cvc5" (`./configure.sh safe`); rules
  used by non-safe builds are outside it.
- In our test, it was the only format that was both complete and
  independently checked on all our goals; see
  [our measurements](#our-measurements).

#### Alethe

- A solver-independent proof format based on SMT-LIB (the standard input
  language for SMT solvers), mixing coarse and
  fine-grained steps; first used by veriT
  ([specification](https://github.com/alethe-proofs/specification);
  [Schurr et al., arXiv 2107.02354](https://arxiv.org/abs/2107.02354):
  "The first iteration of the proof format used by the SMT solver veriT
  was presented ten years ago").
- **Written by:** [veriT](#verit) and [cvc5](#cvc5)
  (`--proof-format-mode=alethe`). cvc5's Alethe output supports
  uninterpreted functions, linear arithmetic, bit-vectors, and parts of
  strings; steps it can't translate become `hole` steps, which aren't
  checked
  ([docs](https://cvc5.github.io/docs/latest/proofs/output_alethe.html)).
- **Read by:** [Carcara](#carcara);
  [Isabelle](#reconstruction-in-proof-assistants) replays veriT's Alethe
  proofs.
- In our test, cvc5 couldn't produce Alethe for 27 of 33 goals, and the
  other 6 all had holes.

#### LFSC

- The Logical Framework with Side Conditions, an older cvc5 (and CVC4)
  format, checked by `lfscc` ([repository](https://github.com/cvc5/LFSC),
  BSD). **Inactive: the checker's last commit was 2023-09-14.** cvc5's
  proof documentation now describes [CPC](#cpc) and [Alethe](#alethe),
  so I think LFSC is legacy. In our test, cvc5 wrote LFSC for 32 of 33
  goals, but all contained trusted steps.

#### Z3 proofs

[Z3](#z3) has two kinds
([proof logs guide](https://microsoft.github.io/z3guide/programming/Proof%20Logs/)):

- **Legacy proof terms** (`proof=true`, then `(get-proof)`): a tree of
  inference steps, supported since 2008 and used for
  [Isabelle](#isabelle) replay, per the guide. I know of no standalone
  checker. In our test Z3 produced them for 31 of 33 goals.
- **Proof logs** (Z3 4.12 and later, with its newer `sat.euf` core): a
  sequence of `assume`, `infer`, and `del` clauses with hints. Z3 checks
  them itself (`solver.proof.check=true`, which the guide calls
  "self-validation"), partly by calling the SMT solver
  again, so that isn't independent. A merged 2026 pull request adds
  clause-proof checking in F\* with verified elaboration
  ([#11264](https://github.com/Z3Prover/z3/pull/11264)), and there's a
  small third-party Lean checker
  ([z3-to-lean](https://github.com/pmatos/z3-to-lean)).

#### DRAT and LRAT

- The standard certificate formats for pure SAT (Boolean) solvers. DRAT
  lists derived clauses; LRAT adds hints that make checking fast and
  simple. The SAT Competition doesn't count an "unsatisfiable" answer as
  solved unless a checker accepts its proof, and DRAT was its only
  accepted format until a change announced in 2023
  ([Pollitt, Fleury, and Biere, 2023](https://cca.informatik.uni-freiburg.de/papers/PollittFleuryBiere-MBMV23.pdf),
  Introduction and footnote 1).
- **Written by:** SAT solvers such as CaDiCaL.
- **Read by:** [drat-trim](https://github.com/marijnheule/drat-trim) (MIT;
  checks DRAT and converts it to LRAT) and
  [cake_lpr](https://github.com/tanyongkiam/cake_lpr), a checker whose
  correctness guarantees extend to its machine code, via CakeML (Tan,
  Heule, and Myreen, TACAS 2021,
  [PDF](https://www.cs.cmu.edu/~mheule/publications/LPR-TACAS.pdf)).
- They matter to program verification indirectly: bounded model
  checkers such as [CBMC](#cbmc) and [Kani](#kani) reduce problems to
  SAT, so a SAT certificate could back their results. They can be huge (see
  [sizes](#certificate-sizes)).

#### Ethos

- <https://github.com/cvc5/ethos>. BSD. A C++ checker for proofs in any
  calculus defined in Eunoia, including [CPC](#cpc). Use the Ethos version
  your cvc5 version pins (`contrib/get-ethos-checker` in cvc5's source);
  for cvc5 1.3.2 that's Ethos 0.2.2. We used it in
  [our measurements](#our-measurements).

#### Logos

- <https://github.com/cvc5/logos>. BSD. A [CPC](#cpc) checker written in
  [Lean](#lean) whose soundness is *proved* in Lean against a Lean
  formalization of SMT-LIB semantics; its README says there are "no
  `sorry`s in the soundness proof or its dependencies". It covers proofs
  from cvc5's "safe" builds ([CPC](#cpc) docs); cvc5 1.4.0's release
  notes say it "Added support for checking CPC proofs with **Logos**"
  ([releases](https://github.com/cvc5/cvc5/releases)). Its README
  documents where its semantics differs from full SMT-LIB (e.g., "arrays
  are almost-constant maps"). This is the strongest
  assurance for SMT results I found.

#### Carcara

- <https://github.com/ufmg-smite/carcara>. Apache-2.0. A checker and
  elaborator (it can fill in coarse steps) for [Alethe](#alethe) proofs,
  written in Rust and described in a TACAS 2023 paper.

#### Reconstruction in proof assistants

Instead of a standalone checker, a proof assistant can *replay* a
solver's proof inside its own kernel:

- [Isabelle](#isabelle)'s `smt` method replays [Z3 proofs](#z3-proofs)
  (per the Z3 guide) and veriT's [Alethe](#alethe) proofs (Schurr, Fleury,
  and Desharnais, "Reliable Reconstruction of Fine-grained Proofs in a
  Proof Assistant", CADE 2021,
  [DOI](https://doi.org/10.1007/978-3-030-79876-5_26)). That work halved
  the failure rate of Isabelle's Sledgehammer tool and cut checking time
  by 13%.
- [SMTCoq](https://github.com/smtcoq/smtcoq) (CeCILL-C) checks proof
  witnesses from ZChaff (SAT), veriT, and CVC4 in [Rocq](#rocq), per its
  README.
- [lean-smt](https://github.com/ufmg-smite/lean-smt) (Apache-2.0) replays
  [CPC](#cpc) proofs in [Lean](#lean). Its CAV 2025 paper reports that of
  21,595 cvc5 proofs, lean-smt verified 15,271 (71%), "despite relying
  solely on the Lean kernel for soundness", while [Ethos](#ethos)
  verified 98% ([arXiv 2505.15796](https://arxiv.org/abs/2505.15796)).

#### Format support summary

This table shows which tools write and read each certificate format; a
format is only useful if some checker you trust can read it.

| Format | Written by | Read (checked or replayed) by |
| --- | --- | --- |
| [CPC](#cpc) | [cvc5](#cvc5) | [Ethos](#ethos), [Logos](#logos), lean-smt |
| [Alethe](#alethe) | [veriT](#verit), [cvc5](#cvc5) (partial) | [Carcara](#carcara), Isabelle (veriT's) |
| [LFSC](#lfsc) | [cvc5](#cvc5), CVC4 | lfscc |
| [Z3 proof terms](#z3-proofs) | [Z3](#z3) | Isabelle |
| [Z3 proof logs](#z3-proofs) | [Z3](#z3) 4.12+ | Z3 itself, z3-to-lean, F\* (new) |
| [DRAT, LRAT](#drat-and-lrat) | SAT solvers | drat-trim, cake_lpr |
| veriT, CVC4, ZChaff proofs | [veriT](#verit), CVC4, ZChaff | SMTCoq |
| Unsat cores, `.used` | [cvc5](#cvc5), [Z3](#z3), [Alt-Ergo](#alt-ergo) | the same solvers (as [hints](#hints)) |

### Our measurements

To see whether certificates are practical for real program proofs, I
measured them on code from this repository. On 2026-12-06 I (Claude)
generated and checked them for `hex2bin()` (81 WP goals; WP itself
proved 48, leaving the rest for solvers), keeping the SMT-LIB files Why3
sent to the solvers (`-wp-why3-opt=--debug=call_prover`). cvc5 1.3.2
alone proved 33 of them, and for those:

- **Goal files:** 38 to 75 KB each (median 68 KB), mostly WP's library of
  definitions, not the goal itself.
- **[CPC](#cpc):** 33 of 33 certificates, none with trust steps. 38 to
  644 KB each (median 115 KB; 0.8 to 8.8 times the goal file, median 1.7).
  All 33 total 4.3 MB, or 0.8 MB with gzip. [Ethos](#ethos) 0.2.2 checked
  every one as `correct` in 0.03 to 0.17 s each (1.6 s total).
- **[Alethe](#alethe):** only 6 of 33 (the rest failed with "Proof
  unsupported by Alethe: contains operator DUMMY_SKOLEM"), and all 6 had 6
  to 61 unchecked `hole` steps; 46 to 152 KB.
- **[LFSC](#lfsc):** 32 of 33, all with trusted steps; 30 to 234 KB
  (median 60 KB).
- **[Z3 proof terms](#z3-proofs):** 31 of 33 within 60 s; 2 to 125 KB
  (median 35 KB). Not checked.
- **Cost:** on the largest proof, cvc5 took 9.4 s without proof
  production and 14.2 s with it (one sample, run standalone without Why3's
  usual options).
- **Checking versus solving:** in a later run on the same machine, cvc5
  took 18.8 s in total to solve the 33 goals and Ethos took 1.4 s to
  check their CPC certificates. That's almost all one hard goal (9.5 s to
  solve, 0.10 s to check: 98 times faster). For a typical goal, checking
  took about as long as solving (median 37 ms to solve and 40 ms to
  check), since Ethos reloads the CPC rule definitions for each file.
  So certificates make rechecking much faster only for hard goals, but
  they always remove the solver from what you trust.

So for this kind of code, complete, independently checked certificates
are already practical with cvc5 and Ethos, at a size comparable to the
goals. The lab notebook has the exact commands for the
[certificates](lab-notebook.md#2026-12-06-0540-to-0605-proof-certificates-for-hex2bin)
and the [timing](lab-notebook.md#2026-12-06-1641-to-1648-certificate-timing-and-cleans-license).

### Certificate sizes

Storage cost decides which records you can keep and publish. Broad
ranges, from our data and published reports:

- **Result caches:** tens of bytes per goal (WP's entries are about 60
  bytes in this repository's WP caches).
- **Sessions and scripts:** kilobytes per function.
- **SMT certificates for small functions:** tens to hundreds of KB per
  goal, around 1 to 10 times the goal's size ([ours](#our-measurements)).
  They compress well (about 5 times with gzip).
- **SAT certificates for hard problems:** gigabytes to terabytes. A 2022
  SAT Competition instance had a 21 GB DRAT proof (70 GB as LRAT)
  ([Pollitt, Fleury, and Biere, 2023](https://cca.informatik.uni-freiburg.de/papers/PollittFleuryBiere-MBMV23.pdf),
  Table 1),
  and the proof that the packing chromatic number of the infinite square
  grid is 15 used 34 TB of compressed DRAT (122 TB of uncompressed LRAT;
  §5)
  ([arXiv 2301.09757](https://arxiv.org/abs/2301.09757)). These are
  extreme math problems, not typical program goals.

### Compiling proofs for small, fast checkers

Finding a proof and checking it are different jobs, and they don't need
the same tool. Search is slow and complicated, so a prover is big and
changes often; checking a fully detailed proof can be fast and simple.
So it's worth spending extra effort once, after a proof is found, to
*compile* it into a form that a very small checker can verify in
milliseconds. The checker is then small enough to read, and to verify
itself, so it's easy to trust. This is the de Bruijn criterion:
Barendregt and Wiedijk, "The challenge of computer mathematics" (Phil.
Trans. R. Soc. A 363, 2005,
[DOI](https://doi.org/10.1098/rsta.2005.1650)), p. 2362, say that "the
verifying program can be small" even when a proof is megabytes, and that
a system "satisfying the possibility of independent checking by a small
program is said to satisfy the de Bruijn criterion".

This already works for SAT. A solver writes a [DRAT](#drat-and-lrat)
proof, which takes search to check; `drat-trim` turns it into LRAT,
which adds hints that make checking fast and simple; and
[cake_lpr](#drat-and-lrat), whose correctness guarantees extend to its
machine code, checks the result. The cost is size: one 2022 SAT
Competition proof was 21 GB as DRAT and 70 GB as LRAT (see
[sizes](#certificate-sizes)).

For SMT there are several partial routes:

- **Fine-grained [CPC](#cpc)** (cvc5's `--proof-granularity=dsl-rewrite`)
  checked by [Ethos](#ethos), or by the verified [Logos](#logos). This is
  what we measured: 0.03 to 0.17 s per goal, but mostly Ethos reloading
  the CPC rule definitions for each file (see [our
  measurements](#our-measurements)), so checking many goals in one run
  should be much faster per goal. Ethos isn't small, though: GitHub
  counts about 950 KB of C++ in [its
  repository](https://github.com/cvc5/ethos) (the repository's language
  statistics, 2026-12-07). Logos runs in Lean.
- **Lambdapi** (<https://github.com/Deducteam/lambdapi>, CeCILL 2.1), a
  checker for the λΠ-calculus modulo rewriting (the Dedukti logical
  framework). Coltellacci, Dowek, and Merz (below, §1, p. 1) call it "an
  assembly language for proof assistants, enabling mechanical
  conversions of proofs between different systems", and several projects compile into it (its
  README's "Some users" section lists them):
  - Coltellacci, Dowek, and Merz, "Reconstruction of SMT proofs with
    Lambdapi" (SMT 2024, [CEUR](https://ceur-ws.org/Vol-3725/paper8.pdf)),
    "present an extension of Carcara for translating the Alethe proof
    into Lambdapi" (§1, p. 1), using [Carcara](#carcara)'s elaboration,
    which "transforms coarse-grained steps into more fine-grained ones".
    It's work in progress: §5 (PDF p. 9) says it "is not able to
    reconstruct larger samples (up to 70k steps)" yet. It also shows the
    value of checking: some proofs "had become incorrect after
    elaboration by Carcara", which "revealed multiple bugs in the
    Carcara checker and proof elaborator that have since been
    corrected".
  - Coltellacci and Merz, "Checking Linear Integer Arithmetic Proofs in
    Lambdapi" (FroCoS 2025,
    [DOI](https://doi.org/10.1007/978-3-032-04167-8_20), open access)
    extend that work, which "was limited to SMT theories without
    arithmetic", to "SMT proofs involving linear integer arithmetic"
    (abstract).
  - Garchery, "A Framework for Proof-carrying Logical Transformations"
    (PxTP 2021, [DOI](https://dx.doi.org/10.4204/EPTCS.336.2);
    [arXiv 2107.02352](https://arxiv.org/abs/2107.02352)), has
    [Why3](#why3)'s transformations "produce certificates that are
    checked by a third-party tool" (abstract); one of its two checkers
    uses Lambdapi (§5.3). That matters because "Logical transformations
    are often part of the trusted base of such tools" (abstract), and in
    Why3 they add up "to a total of more than 17 000 lines of OCaml
    code" (§1, p. 1). A solver certificate covers only the goal the
    solver saw.
- **[Reconstruction in proof assistants](#reconstruction-in-proof-assistants)**
  gives a small trusted kernel, but replay takes seconds, not
  milliseconds.

**Metamath** is the extreme of this design: a tiny checker that only
does substitution, extended by proved theorems. Metamath might be a
surprisingly powerful and flexible way to record proofs: they can be
rechecked extremely quickly by independent checkers, and supporting
new provers or theories needs new theorems, not a new checker. This
is a future idea; see [future idea: Metamath](#future-idea-metamath).

In terms of [why keep proof records](#why-keep-proof-records), a
compiled proof serves purpose 1 best, and case 2a: rechecking it in
milliseconds is far cheaper than re-solving. It doesn't help with
changed goals (2b); you recompile after the solver re-finds the proof.

### Future idea: Metamath

**This is a future idea, not something you can use today.** Nobody has
built the translator from solver proofs to Metamath, or the library of
theorems it would need, and we haven't run even the [first
experiment](#a-first-experiment). I include it because, if it works, I
think it could make formal proofs of real-world code more practical.

The *Metamath* proof system is different from most others.
I'm realizing that Metamath might, in the longer run, make it easier to do
two things quickly (purposes 1 and 2a in [why keep proof
records](#why-keep-proof-records)):

1. **Independent verification of each proof.** SMT solvers and other
   provers can have bugs. If a small, separate checker must accept each
   recorded proof, a solver bug can't get a false result accepted.
2. **Fast reverification of already-proven statements.** Once a proof
   is recorded, rechecking it could take milliseconds, so you could
   recheck even a really large program, with huge numbers of proofs,
   quickly, instead of rerunning the solvers or trusting
   [cached results](#result-caches).

The rest of this section explains why Metamath might do both well, and
what it would take.

Metamath (and its variant Metamath Zero) is the extreme of the design
described in [compiling proofs](#compiling-proofs-for-small-fast-checkers).
Carneiro, "Metamath Zero: The Cartesian Theorem Prover" ([arXiv
1910.10703](https://arxiv.org/abs/1910.10703), 2019, revised 2020),
explains why Metamath checking is simple, and other sources show it's
fast:

- Metamath "has only ... the hypothesis rule, and the application of a
  theorem after (direct) admissible substitution" (§2.3, p. 13). That's
  why it's "straightforward to implement (which explains why there are
  17 known Metamath verifiers written in almost as many languages)", and
  substitution "is effectively string interpolation in the sense of
  printf, which can be done very efficiently" (§2.1, p. 7). See also
  `set.mm`'s use of several verifiers under [tool
  bugs](#tool-bugs-and-how-to-counter-them).
- Ordinary Metamath verifiers are fast too.
  [metamath-knife](https://github.com/metamath/metamath-knife) (Rust;
  MIT OR Apache-2.0), a fork of Stefan O'Rear's smetamath-rs, says "over
  28,000 proofs can be proved in less than a second" (README; it
  doesn't say on what hardware). `set.mm`'s CI checks every change with
  six verifiers: checkmm (C++), metamath.exe (C), smetamath-rs (Rust),
  metamath-knife, mmj2 (Java), and mmverify.py (Python) ([workflow
  file](https://github.com/metamath/set.mm/blob/develop/.github/workflows/verifiers.yml),
  the jobs' `name:` lines, rechecked 2026-12-07). So a translation
  into ordinary Metamath could be checked by several independent
  programs, not just one.

Metamath Zero (MM0), from the same paper, is an interesting variant of
Metamath, though as far as I know it isn't widely used:

- "The set.mm Metamath library of
  theorems in ZFC contains over 34000 proofs, and MM0 can check a
  translation of it in 195 ± 5 ms" (§1.2, p. 4; measured on an "Intel i7
  3.9 GHz, single thread", §3, p. 16).
- MM0 is meant as an interchange format: it "doesn't prescribe any
  particular axioms or semantics. This makes it well suited for
  translations to and from other" proof languages (§5, p. 24).
- [Its repository](https://github.com/digama0/mm0) (CC0) says its
  reference verifier, `mm0-c`, "is under 3,000 lines of C". Its goal is
  a proof "that an MM0 verifier is correct, down to the x86 instructions
  it executes". It isn't there yet: the README lists `verifier.mm0` as
  "The goal theorem" and says `verifier.mm1` "will be the proof".

We don't have to use Metamath Zero to get the speed advantages of Metamath.

Other proof records are slow to recheck (e.g., [replaying solver
proofs in Lean](#reconstruction-in-proof-assistants) takes seconds per
goal), or are quick to check but either support only a fixed set of rules
(e.g., [LRAT](#drat-and-lrat)) or are extended by adding rules that
must be completely trusted (e.g., [Ethos](#ethos)).

In contrast, in Metamath, each theorem is *proved* from earlier ones,
and later proofs can use *any* of them, at the cost of one substitution
check per use. Since that lowest-level operation is fast, checking is
fast, yet it's not a fixed set of operations like most alternatives.

I found no translator from SMT proofs into Metamath or MM0. I think one
is feasible, but it needs three things:

1. **A database for the goals' logic:** the integers and bit operations
   WP and Why3 use, with their definitions. Metamath's `set.mm` builds
   integers from ZFC; a smaller custom database might keep proofs
   shorter. `set.mm` already has a start on bits (see
   [below](#what-setmm-has-for-bits)).
2. **A translator** that turns each certificate step into Metamath
   steps: primitive ones, or uses of theorems proved for that rule (see
   [below](#metamath-as-a-target-for-prover-rules)). Big steps, such as
   a linear arithmetic lemma or a fact about a 64-bit constant, could
   expand into many primitive steps, but proving intermediate theorems
   for them keeps proofs short. The translator doesn't need to be
   trusted, since the checker checks its output.
3. **A trustworthy statement translation.** The checker proves whatever
   statement it's given, so the step from the original goal to that
   statement must be simple enough to review (or itself checked).
   Carneiro makes the same point for MM0: "The trusted components in
   this architecture are the verifier, and the .mm0 file containing the
   statements of the theorems" (§1.4, p. 5). The same applies to the front
   end: a checked solver proof covers the goal, not WP's generation of
   that goal from the C code.

I think Metamath fits this job better than it first appears, because
of how it handles higher-level rules. In most checkers, adding a proof
rule means trusting more: e.g., Ethos checks CPC using rule definitions
that you must trust, and a reconstruction tactic adds code. In
Metamath, a new rule is just a theorem: you prove it once in the
database, and every later use costs one substitution.
So a translator can target big steps, such as "this linear combination
of hypotheses gives a contradiction" or "`lsl` by 4 is multiplication
by 16", and the checker never grows. The database grows instead, and
the database is itself checked, by all of `set.mm`'s verifiers if it's
built on `set.mm`.
Metamath also allows adding trusted axioms, but it is not *restricted*
to doing this.

Metamath doesn't compute. Rocq can check
`(hi << 4) | lo == hi * 16 + lo` for all 256 cases by evaluation;
that's the Poincaré principle, which Barendregt and Wiedijk (above,
p. 2363) say "puts some strain on the de Bruijn criterion requiring
that the verifying program be simple". Metamath avoids that strain by
turning computation into proof steps, and I don't think that costs
much. Something else must compute the proof steps, and that's fine.
Whenever proofs threaten to grow, you can define scaffolding
that counters the growth, prove it once, and keep reusing it. `set.mm`
does this for numerals:
[decadd](https://us.metamath.org/mpeuni/decadd.html) adds two numerals
from the sums of their digits, and `set.mm`'s sequences and words
can carry the same idea to many digits or bits. Likewise, one
theorem proving a fact for all values replaces checking each case.
`set.mm` itself suggests this works: it builds from ZFC's axioms up
through many levels of mathematics, yet metamath-knife checks "over
28,000 proofs" in "less than a second" (above). Nobody has built the
translator or the theorems that justify each certificate rule.

#### What `set.mm` has for bits

`set.mm` has a section "Bit sequences" (checked 2026-12-07),
contributed by Mario Carneiro in September 2016. To browse it, start at its first
definition, [df-bits](https://us.metamath.org/mpeuni/df-bits.html), in
the Metamath Proof Explorer, and follow the "Next" links. It
represents an integer by its set of 1 bits: df-bits says "The
expression 𝑀 ∈ (bits‘𝑁) means that the 𝑀-th bit of 𝑁 is 1". It proves:

- [bitsf1o](https://us.metamath.org/mpeuni/bitsf1o.html): bits is a
  bijection between nonnegative integers and finite sets of naturals;
- [bitscmp](https://us.metamath.org/mpeuni/bitscmp.html): "The bit
  complement of 𝑁 is - 𝑁 − 1", which is exactly WP's `lnot`;
- [bitsmod](https://us.metamath.org/mpeuni/bitsmod.html): truncating
  to the low 𝑀 bits "is equivalent to reducing the argument mod 2↑𝑀"
  (i.e., fixed-width wraparound);
- [bitsshft](https://us.metamath.org/mpeuni/bitsshft.html): shifting
  left "causes the number to be multiplied by a power of two";
- [sadadd](https://us.metamath.org/mpeuni/sadadd.html) and
  [smumul](https://us.metamath.org/mpeuni/smumul.html): "effectively a
  proof of the correctness of the ripple carry adder" and of "the
  multiplication process".

That section has no integer AND, OR, or XOR, and no right shift. Those
should be easy to add: on bit sets they're intersection, union, and
symmetric difference, and `bitsf1o` and `bitscmp` turn the results
back into integers (with negative numbers having cofinite bit sets).

#### A first experiment

A first experiment could be small: translate, by hand or with AI help,
the CPC certificate for one small linear-arithmetic goal from
`hex2bin` into a Metamath proof using `set.mm`, then measure its size
and check time with several verifiers. That would show how much a
certificate step expands, before anyone writes a translator.

#### Metamath as a target for prover rules

Taking that further, I think the bigger opportunity is a library of
`set.mm` theorems that match the rules automated provers use, so a
translator maps each
certificate step to one or a few uses of an already-proved theorem,
instead of expanding it down to the axioms. That's how Metamath is
meant to be used. Megill and Wheeler, *Metamath: A Computer Language
for Mathematical Proofs* (2019, CC0,
[PDF](https://us.metamath.org/downloads/metamath.pdf)), §1.1.3 "An Impossible Dream?", p. 15,
reply to the idea that formal proofs must be broken down "into
individual primitive steps that make direct reference to the axioms":
"This is not necessary. There is no reason not to make use of
previously proved theorems rather than proving them over and over."

`set.mm` has much of the base: integers, decimal numerals
([df-dec](https://us.metamath.org/mpeuni/df-dec.html), "used to build
up 'decimal integers'"), the bit theorems [above](#what-setmm-has-for-bits),
and words: [df-word](https://us.metamath.org/mpeuni/df-word.html)
defines "a finite sequence of symbols from a set (alphabet) 𝑆". Words
over {0, 1} of length 𝑛 are a natural model of SMT-LIB's fixed-width
bit vectors. The library would still need:

1. **Theorems for each certificate rule** a prover uses on our goals
   (e.g., for [CPC](#cpc), the propositional rules, the rewrites, and
   the linear arithmetic rules). A rule that takes any number of
   premises (e.g., a linear combination of 𝑛 hypotheses) would become
   a fixed theorem applied repeatedly, since a Metamath theorem has a
   fixed number of hypotheses.
2. **The operations WP's goals use, with their exact meaning:** C's
   truncating division and remainder (Why3's `ComputerDivision`, while
   `set.mm`'s `mod` rounds toward negative infinity), AND, OR, XOR, and
   right shift on integers, and bit-vector operations if a prover uses
   them. If bits are modeled both as words and as bit sets, theorems
   linking the two.
3. **Scaffolding for arithmetic on constants,** since Metamath doesn't
   compute: `set.mm`'s decimal theorems, plus added ones (e.g., for
   hexadecimal, or for bit words), each proved once and reused, so
   proofs about large constants stay short.

The risks: certificate formats change (CPC is still evolving), and
some goals have big proofs no matter what checks them (e.g., a hard SAT
refutation; see [sizes](#certificate-sizes)). Translating such a proof
keeps the solver's own case groupings (each learned clause rules out a
group of assignments), so it shouldn't grow much beyond the solver's
proof, given scaffolding such as theorems that each bit-blasting
circuit matches its operation (`set.mm`'s
[sadadd](https://us.metamath.org/mpeuni/sadadd.html) already does this
for addition). Our goals may not need bit-blasting at all: WP's
`cbits.mlw` declares the bit operations on unbounded integers (e.g.,
`function land int int : int`), and in all 94 SMT-LIB files Why3
generated for [our measurements](#our-measurements) of `hex2bin`, they
reach cvc5 as uninterpreted functions such as
`(declare-fun land (Int Int) Int)`, constrained by `Cbits`' axioms;
none uses SMT bit vectors (checked 2026-12-07, WP 33.0, Why3 1.8.2).
The [first experiment](#a-first-experiment) hasn't been done, so we
don't yet know how much scaffolding it takes.

#### How Metamath compares

A fixed, small checker extended by proved results isn't unique to
Metamath. LCF-style systems (HOL Light, HOL4, Isabelle) build derived
rules on a small kernel without changing it, and Lean and Rocq check a
lemma once and then reuse it by name. I think what's unusual is the
combination:

- **Each step is only substitution.** Lean and Rocq check steps up to
  definitional equality, so their kernels may unfold definitions and
  compute while checking; that's the Poincaré principle, powerful but
  slower and harder to predict, and it makes the kernel bigger. In LCF
  systems, a derived rule is a program that reruns its primitive
  inferences on every use. In Metamath, using a theorem costs one
  substitution check however hard it was to prove, so checking is fast
  and its cost tracks proof size. That's why [reconstruction in proof
  assistants](#reconstruction-in-proof-assistants) takes seconds, while
  a Metamath check could take milliseconds.
- **The logic is data, not code.** The axioms are in the database, so
  the same verifier serves any logic. Adding rules for a new prover, or
  a whole new theory, doesn't touch the verifier. Lean's and Rocq's
  rules are built into their kernels.
- **The checker is tiny, so there are many.** The book's preface
  (p. xi) says "the verification algorithm is relatively simple", and
  that `set.mm` is checked by verifiers "written by different people
  in different programming languages" (four in 2019; six now). Lean
  has independent checkers too, but each must implement a much richer
  type theory.

A bespoke checker for specific operations would lack the second
property: every new rule would mean changing trusted code.

#### What must be trusted

The translator needn't be trusted: if it emits a bad proof, the
verifier rejects it, so a translator bug costs a failed check, not a
false result. What must be right is:

- **The statements.** The theorem Metamath proves must mean what WP's
  goal means (e.g., C's truncating division, not `set.mm`'s `mod`); see
  the third need above.
- **The axioms and definitions.** In Metamath a definition is
  syntactically just another axiom, so a careless one (e.g., a new
  integer AND) could make the database inconsistent. `set.mm`'s CI
  checks this: its mmj2 job runs the `definitionCheck` macro on every
  axiom-like statement except `ax-*` and four listed definitions
  ([workflow
  file](https://github.com/metamath/set.mm/blob/develop/.github/workflows/verifiers.yml),
  the `RunMacro,definitionCheck,ax-*,df-bi,df-clab,df-cleq,df-clel`
  line, checked 2026-12-07). New definitions in our library would need
  the same check.

## Maintaining proofs

Code changes, so proofs must be rechecked and repaired, and that's
likely the main long-term cost. This section covers the records tools
keep so you don't redo work, and how to keep proofs with the code.
Several of these records also matter for trust; see
[Trusting proofs](#trusting-proofs).

### Why keep proof records

A prover's verdict ("valid") is the least you can keep. Keeping more
detail about each proof serves two different purposes, and the second
has two cases:

1. **Independent checking.** A record detailed enough for a different,
   simpler tool to recheck the proof means a bug in the prover that
   found it can't silently give you a false "proved" (see [tool bugs
   and how to counter them](#tool-bugs-and-how-to-counter-them)).
2. **Faster re-proving.**
   - (a) **The same goal again,** e.g., in CI after an unrelated change:
     skip the search, or replay only the step that worked.
   - (b) **A changed but similar goal,** because the code, the spec, or
     a tool changed: start the search from what worked last time,
     instead of from scratch.

The records differ in which of these they serve:

| Record | 1. Independent check | 2a. Same goal | 2b. Changed goal |
| ------ | -------------------- | ------------- | ---------------- |
| [Result cache](#result-caches) | no; you trust whoever wrote it | yes; no prover runs | no; any change is a miss |
| [Session](#proof-sessions-and-scripts) (e.g., Why3's) | no; replay reruns the provers | yes; reruns only what worked | yes; Why3 reattaches proofs to goals that moved or changed slightly |
| [Hints](#hints) (unsat cores, Alt-Ergo's `.used`) | no | yes; smaller problems | often; still valid if only unrelated hypotheses changed |
| [Certificate](#proof-certificates) | yes; a small checker, no prover | sometimes; checking was 98 times faster than solving for our hardest goal, but no faster for a typical one ([measurements](#our-measurements)) | no; it covers only the exact goal |
| [Compiled proof](#compiling-proofs-for-small-fast-checkers) (e.g., LRAT, or a solver proof turned into Lambdapi or Metamath) | yes; a very small checker | yes; milliseconds | no; recompile after re-solving |
| Proof-assistant script ([Rocq](#rocq), [Lean](#lean), or a [reconstructed](#reconstruction-in-proof-assistants) solver proof) | yes; the kernel rechecks it | yes, with [build files](#proof-assistant-build-files) | often; small changes may need only small repairs |

No single record does everything. A certificate gives you independence
but doesn't help when the goal changes; a cache is fast but proves
nothing. So I think you want a cheap speed record (a cache, session,
or hints) for everyday CI and a checkable record (a certificate or
proof-assistant script) for assurance. They also interact: a certificate
lets you upgrade provers without losing proofs (see [record what the
prover did](#what-goes-in-the-main-repository)), and hints help a new
prover version re-find a proof that the old one found.

### Kinds of proof information

Proving code involves several kinds of information. They differ in who
(or what) produces them, how derived they are, and how big they are,
and those differences matter when you decide what goes in a project's
main repository (see [what goes in the main
repository](#what-goes-in-the-main-repository)). From most to least
fundamental:

| Kind | Produced by | Size (examples) | Needed to recheck? |
| ---- | ----------- | --------------- | ------------------ |
| 1. Interface specs: function contracts, data-structure invariants or predicates, and the logic definitions they use | written (human or AI) | small; our `ihex.c` has 34 lines of contracts and 4 of definitions for about 100 lines of C | yes; they define what's proved |
| 2. Loop invariants (with loop assigns and variants) | written | small; 12 lines in `ihex.c` | yes, for unbounded proofs |
| 3. Proof aids: lemmas, assertions as waypoints, ghost code, VeriFast lemma functions, and proof-assistant proof scripts | written, but only to help the prover | often the largest written part; 52 lines of lemmas plus a 48-line Rocq proof for `ihex.c` | yes, unless a tool or AI can re-find them |
| 4. Tool configuration: provers, options, timeouts, versions, and scripts | written | small | yes |
| 5. [Proof sessions](#proof-sessions-and-scripts) | mostly generated | small to moderate | for fast replay |
| 6. [Result caches](#result-caches) | generated | tens of bytes per goal; 9.3 KB for `ihex-fixed2` | no (speed only) |
| 7. [Hints](#hints) | generated | small | no (speed only) |
| 8. [Proof-assistant build files](#proof-assistant-build-files) | generated | rebuildable from 3 | no (speed only) |
| 9. [Proof certificates](#proof-certificates) | generated | large; 4.3 MB for 33 `hex2bin()` goals, and up to tens of TB for hard SAT problems (see [certificate sizes](#certificate-sizes)) | only for checking without trusting the solvers |

Kinds 1 and 2 are the part every deductive tool requires you to state:
a tool can't guess what you mean the code to do, and in general it can't
infer loop invariants either. Kind 3 is what you add when the prover
gets stuck; how much you need depends heavily on the tool (foundational
routes need full proof scripts, while SMT-based tools need far less).
The line between 3 and 5 is blurring: I think cheaper AI proof search
will make more proof aids something you regenerate rather than store.
The published ratios vary widely; e.g., Contiki's linked-list proof
needed "about 1700 lines of annotations" (all kinds mixed) for "about
176 lines of C code" (see [Frama-C](#frama-c)).

### Result caches

A result cache maps a hash of each proof goal to the outcome, so an
unchanged goal isn't sent to a prover again (case 2a in [why keep proof
records](#why-keep-proof-records); it doesn't help with changed goals or
independent checking):

- **[Frama-C](#frama-c)/WP** has a built-in cache (`-wp-cache` with modes
  `none`, `update` (the default), `replay`, `rebuild`, `offline`, and
  `cleanup`, stored in the session directory or `-wp-cache-dir`, per
  `frama-c -wp-help`). Each entry is a small JSON file, e.g., `{
  "prover": "Alt-Ergo:2.4.3", "verdict": "timeout", "time": 30 }`. Our
  `ihex-fixed2` directory holds 147 entries totaling 9.3 KB. We run with
  `-wp-cache none` so every check really reruns the provers; the `offline`
  mode would instead let you confirm results quickly without any prover
  installed, trusting the cache.
- **Boogie and Dafny:** Leino and Wüstholz, "Fine-Grained Caching of
  Verification Results", CAV 2015
  ([DOI](https://doi.org/10.1007/978-3-319-21690-4_22)), use checksums and
  the call graph to reverify only what an edit affected, down to parts of
  a procedure. In eight recorded editing sessions, basic caching cut
  verification time by "more than an order of magnitude for many
  sessions", fine-grained caching cut it further, and caching helped
  responsiveness more than running several solvers in parallel (§5).
- **Proof-assistant projects** do the same at file or declaration level.
  iCoq (Celik, Palmskog, and Gligoric, ASE 2017,
  [IEEE](https://ieeexplore.ieee.org/document/8115630)) tracks
  fine-grained dependencies between Rocq definitions and proofs, and
  rechecks only the proofs affected by a change, for use in CI. On several
  large projects it was "up to 10 times faster" than checking from scratch
  and "up to 3 times faster" than Rocq's own timestamp-based incremental
  build.

A result cache is only as trustworthy as whoever wrote it, so it's for
speed, not assurance.

### Proof sessions and scripts

These record *how* each goal was proved, so it can be replayed (case
2a in [why keep proof records](#why-keep-proof-records)) and re-found
when the code changes slightly (case 2b):

- **[Why3](#why3) sessions** (`why3session.xml` plus a shapes file): the
  transformations and provers used for each goal, with limits and
  results. `why3 replay` reruns them and exits nonzero if anything
  changed. When the source changes, Why3 *merges* the old session with the
  new goals, using goal "shapes" to match them, so proofs can attach to
  goals that only moved or changed slightly; attempts on changed goals are
  marked obsolete and rerun
  ([manual](https://www.why3.org/doc/manpages.html)).
- **[Frama-C](#frama-c)/WP** keeps scripts of its interactive tactics and
  Rocq proofs in its session directory; ours are in
  `proofs/*/wp-session/interactive/` (e.g.,
  [`ihex-fixed2`'s](proofs/ihex-fixed2/wp-session/interactive/)). WP's `-wp-prover script` and `tip`
  modes replay them.
- **Proof assistant sources** (Rocq `.v`, Lean `.lean`, Isabelle `.thy`)
  are themselves the scripts.

### Hints

Hints don't prove anything by themselves, but they make re-proving fast
and robust, both for the same goal and for changed ones (cases 2a and
2b in [why keep proof records](#why-keep-proof-records)):

- **Unsat cores:** the subset of hypotheses a solver actually needed. If
  you keep the core, a later run can give the solver only those, which is
  often much faster, and still works if unrelated hypotheses change.
  [cvc5](#cvc5) and [Z3](#z3) support them through SMT-LIB's standard
  `get-unsat-core` command.
- **[Alt-Ergo](#alt-ergo)** 2.4.3 can save the axioms and predicates it
  used in a `.used` file (`--save-used-context`) and later replay with
  just those (`--replay-used-context`), per `alt-ergo --help`. Its
  unsat-core support is marked "Experimental", and its default Tableaux
  SAT solver "is the only one compatible with model, interpretation and
  unsat-core generation"
  ([Try Alt-Ergo](https://try-alt-ergo.ocamlpro.com/index.html)).

### Proof-assistant build files

Proof assistants compile proof sources into checked binary files: Rocq
`.vo` files and Lean `.olean` files. Large projects share these as a
download cache; e.g., Lean's Mathlib library provides `lake exe cache get`
to download compiled Mathlib files instead of building them
([Mathlib install guide](https://leanprover-community.github.io/install/project.html)).
Lean's `lean4checker` (**archived on GitHub**; its README says it "is
now distributed as `leanchecker` with every Lean toolchain (starting
from v4.28.0)") replays the declarations in `.olean` files
through the kernel to detect tampering; its documentation says it's "not
an external verifier".

### What goes in the main repository

Most formal-methods advice (including an earlier version of this
document) assumes that specs, proofs, and their records all live in the
code's own repository. That works for teams verifying their own code,
but a normal OSS project may not want proof material, much less
megabytes of generated records, in its main repository. Here's what I
found projects actually do, who recommends what, and the trade-offs for
each [kind of information](#kinds-of-proof-information).

**What projects do.**

- *In the main repository, by teams that verify their own code.* AWS C
  Common's CBMC proofs "do not live in a separate repository. Rather, we
  add the proofs to the code base that they apply to, giving the
  developers a sense of ownership", so developers who change APIs must
  keep the proofs working, and proofs aren't "a separate artifact that
  may safely be ignored" (Chong et al., ICSE-SEIP 2020,
  [PDF](https://nchong.github.io/papers/icse-seip20.pdf), §4.4.1).
  s2n-tls keeps its SAW proofs in
  [`tests/saw`](https://github.com/aws/s2n-tls/tree/main/tests/saw).
  mlkem-native puts CBMC contracts and loop invariants in its C source
  (e.g., [`poly.c`](https://github.com/pq-code-package/mlkem-native/blob/main/mlkem/src/poly.c))
  and its proofs under
  [`proofs/`](https://github.com/pq-code-package/mlkem-native/blob/main/proofs/README.md).
- *Outside it, for most retrofits.* seL4's proofs live in a separate
  repository, l4v, "with formal specifications and proofs for the seL4
  microkernel", combined with the code through a multi-repository setup
  ([l4v README](https://github.com/seL4/l4v)), even though the same
  project owns both. The Rust standard library's verification effort is
  "a fork of the official Rust programming language repository, created
  solely to verify the Rust standard library"
  ([verify-rust-std](https://github.com/model-checking/verify-rust-std)).
  Every proof of Linux kernel *code* I found is outside mainline: ISP
  RAS's and [Lawall et al.](https://doi.org/10.1007/978-3-031-74776-2_8)'s Frama-C work, VerKer, VeriFast's keyboard
  driver proof (in VeriFast's own repository), and Runtime Verification's
  Binder proof (see [Frama-C](#frama-c), [VeriFast](#verifast), and
  [Aeneas](#aeneas)). The kernel does carry a formal *design* model in
  tree: its memory model and litmus tests (see [the Linux kernel memory
  model](#the-linux-kernel-memory-model-and-herd7)). All the zlib proofs
  I found are outside zlib (see [proofs about zlib](#proofs-about-zlib)).
- *This repository* splits it: [`proofs/hex2bin/`](proofs/hex2bin/) keeps the contracts in
  a separate `hex2bin.h`, and the loop invariants and assertions in an
  annotated copy of the kernel function, which
  [`check-unmodified.sh`](proofs/hex2bin/check-unmodified.sh)
  confirms is byte-for-byte the kernel's code once the ACSL is removed.

**Who recommends what.**

- *Verification teams for their own code* recommend everything in the
  repository, checked in CI: Chong et al. (above), and the s2n team,
  where "proofs are automatically re-established" "at each change to the
  code" (Chudnov et al., CAV 2018,
  [DOI](https://doi.org/10.1007/978-3-319-96142-2_26)).
- *Some languages decide for you.* In [Verus](#verus), specs and proofs
  are written in the Rust code, in Verus's dialect, so they can't be
  kept apart.
- *Rust's contracts proposal* puts only specs in the source: its author
  wants the standard library "*eventually* to specify its APIs formally",
  with "verification and validation tools" able "to extract those formal
  specifications"
  ([MCP 759](https://github.com/rust-lang/compiler-team/issues/759)).
  Proofs would come from separate tools.
- *Proof-assistant communities* keep generated build files out of
  version control and share them as a download cache (e.g., Mathlib; see
  [build files](#proof-assistant-build-files)).
- I found no recommendation written from the viewpoint of an OSS project
  that's asked to accept proof material from outside.

**Trade-offs by kind.** Where something lives is a separate choice from
whether CI *blocks* on it. In-repository proofs usually mean blocking
(contributors must keep proofs working); out-of-repository proofs mean
advisory checking, where a verification team catches up later.

- *Interface specs (1).* In the repository, they double as precise
  documentation and change with the code; the cost is that maintainers
  must keep them accurate and read a notation they may not know. They
  *can* live outside: in a test with Frama-C 33.0, contracts on function
  prototypes and a lemma in a separate file proved against unmodified C
  (7 of 7 goals), and VST, AutoCorres2, and CLean keep specs in separate
  proof files by design. Outside, though, specs drift and lose their
  value as documentation. I suspect many projects would accept these.
- *Loop invariants (2) and inline proof aids (3).* With annotation-based
  tools ([Frama-C](#frama-c), [VeriFast](#verifast), [CN](#cn), and
  [CBMC](#cbmc)), they go *inside* function bodies. In that same test, a
  function with a loop failed (9 of 13 goals) until I added an invariant
  inside its body (18 of 18). So keeping them out of the repository means
  maintaining an annotated copy or patch set and rebasing it as the code
  changes, as our `hex2bin` proof does. In the repository, they clutter
  the code, and any change to a loop may need an invariant change, which
  burdens contributors if CI blocks. Foundational routes keep invariants
  and proofs in separate files, which I think is a real advantage when
  the proofs must live elsewhere.
- *Separate proof aids (3) and configuration (4).* Lemma files and proof
  scripts can live anywhere the tool can find them, so a companion
  repository pinned to exact code commits works. Configuration goes
  wherever the proofs go.
- *Generated records (5 to 9).* These can be regenerated (sessions and
  hints only cost solver time, certificates cost more), and they're the
  bulk of the data, so I think they rarely belong in a main repository:
  keep them in CI storage or a cache keyed by a hash of their inputs (as
  WP's cache and Mathlib's download cache do), and publish certificates
  with releases if you want others to check without rerunning solvers.
  Sessions are borderline: tool-written and noisy in diffs, but they make
  replay fast and reliable, so they usually go with the proof sources.

**My take.** For a project like the kernel or curl, I think a plausible
middle ground is: interface specs in the main repository, where
maintainers agree, since they're useful documentation; loop invariants
and inline aids in the main repository only for code under active,
CI-checked verification, and otherwise in an annotated copy; proof
scripts, lemmas, and configuration in a companion repository pinned to
commits; and generated records in CI storage. The cost of keeping
material outside is lag: someone must notice and repair breakage after
each change ([Lawall et al.](https://doi.org/10.1007/978-3-031-74776-2_8) carried the specs for one kernel scheduler
function through its 10 versions, p. 196, and "several months of work"
were needed when "the core algorithm does change", p. 213; see
[Frama-C](#frama-c)).

**Practices that apply wherever the proofs live:**

- **Record what the prover did, rather than freezing the prover.** A
  proof that one solver version finds may time out with the next, since
  their search heuristics change. The traditional fix is to pin prover
  versions so that proved results stay proved (this repository's
  [`tools/check-tools.sh`](tools/check-tools.sh) refuses to run with
  unexpected versions). But pinning also locks you out of the provers'
  improvements, which I think is the wrong trade. A better one is to
  keep a record of each proof that can be checked without the prover
  that found it: [proof certificates](#proof-certificates) (checked by
  a small checker), proofs replayed into a proof assistant
  ([reconstruction](#reconstruction-in-proof-assistants)), or at least
  [hints](#hints) that make re-finding the proof easy (see [why keep
  proof records](#why-keep-proof-records)). Then you can use
  the newest prover to search, and fall back to the recorded proof when
  it fails on a goal an older one proved. Two limits: a certificate only
  covers the exact goal it was made for, so code changes still need
  proof search; and certificate formats and checkers are still young
  and versioned too (e.g., each cvc5 version pins its own
  [Ethos](#ethos) version), so you may still pin the *checker*, which is
  small and changes slowly, even if you don't pin the prover.
- **Recheck only what changed, but sometimes recheck everything.**
  Selective rechecking ([result caches](#result-caches), Why3's session
  merging, iCoq) makes CI fast; a periodic full run with no cache catches
  stale or wrong cache entries.
- **Expect proof maintenance to be the real cost.** Ringer et al., "QED at
  Large: A Survey of Engineering of Formally Verified Software", 2019
  ([arXiv 2003.06458](https://arxiv.org/abs/2003.06458)), says "proof
  engineering is particularly far behind software engineering with respect
  to maintenance". For the kernel, [Lawall et al.](https://doi.org/10.1007/978-3-031-74776-2_8) found that small code
  changes needed little or no spec work ("a matter of minutes"), but
  algorithmic changes needed "several months of work" (SAS 2024, p. 213;
  see [Frama-C](#frama-c)); s2n needed three manual
  proof updates in a year (see [SAW](#saw)). In 2025 interviews with 30
  verification practitioners, 12 of the 29 analyzed raised proof
  maintenance ("Proof maintenance is an open issue that a lot of
  interviewees addressed (12/29)") and 8
  complained of proof instability ("you slightly tweak a definition, then
  you have random proofs breaking CI"); the authors found a "consensus
  that verification efforts should target 'frozen' code rather than
  evolving software", and call that a major barrier (Brugger, Denis, and
  Müller, [arXiv 2510.20514](https://arxiv.org/abs/2510.20514)). The more
  hopeful data: several deployed projects report that re-verification
  costs much less than the original (for seL4, "adding a significant
  feature ... would cost 1.5 to 2 p/y", against about 20.5 person-years
  for the functional correctness proof, §7.10; for iFACTS, where "a
  single proof run took 3 hours", "re-verification of small changes can
  take only seconds", §7.22), though the survey's authors say "It has
  been difficult to find information on updates" (§8.1) (Huang et al.,
  [arXiv 2301.02206](https://arxiv.org/abs/2301.02206)).

## Closed source tools

These are proprietary tools, some widely used in safety-critical
industries. They may be good, but I don't think they're acceptable as a
required dependency for most OSS projects, so I haven't examined them
closely. Descriptions are from vendor sources.

Why insist on OSS tools? An OSS project's proofs should be an *open
proof*: one where "all required source code, proofs of that source code,
and all required tools to verify and update the code and proofs are open
source software", so anyone can "legally examine, critique, improve, and
collaborate" on them ([openproofs.org](https://openproofs.org/)). If a
proof needs a proprietary tool, most contributors can't recheck or update
it. Tool source also matters to people who build and evaluate tools:
Biere couldn't match the SAT solver Chaff's performance from its papers
alone, and concluded that "important details are often omitted in
publications and can only be extracted from source code" ("The
Evolution from Limmat to Nanosat", ETH Zürich TR 444, 2004,
[PDF](https://fmv.jku.at/papers/Biere-ETH-TR-444-2004.pdf)).

- **Astrée** (AbsInt, <https://www.absint.com/astree/index.htm>): sound
  abstract interpretation of C and C++, finding runtime errors and data
  races; the vendor says "if no errors are signaled, the absence of errors
  has been formally proved", and lists Airbus as a user since 2003.
- **Polyspace Code Prover** (MathWorks,
  <https://www.mathworks.com/products/polyspace-code-prover.html>): proves
  the absence of certain runtime errors in C and C++ using "abstract
  interpretation based on formal methods", and says it "proves the
  correctness of concurrent access of global variables shared across
  tasks". (MathWorks sells Ada analysis as separate Polyspace products.)
- **TrustInSoft Analyzer** (<https://www.trust-in-soft.com/>): its vendor
  claims "Sound and exhaustive analysis, zero false negatives" for C, C++,
  and Rust. TrustInSoft began
  in 2013 as a spin-off of CEA, Frama-C's developer
  ([FM 2019 tutorial](https://nikolai-kosmatov.eu/publications/tutorial_2019_10_10_fm2019.pdf),
  slide "Frama-C Historical Context": "2013: CEA Spin-off TrustInSoft").
- **CompCert** (AbsInt and INRIA,
  [LICENSE](https://github.com/AbsInt/CompCert/blob/master/LICENSE)): a
  verified C compiler, non-commercial unless licensed (some files are
  dual-licensed LGPL). Not a verifier itself, but [VST](#vst),
  [CLean](#clean), and Gillian-C build on its front end or semantics, so
  its license matters. The INRIA Non-Commercial License Agreement grants
  a "revocable, nonexclusive, nontransferable" license "solely for
  educational, research, or evaluation purposes"; "Any other use is
  commercial use", and you may not use it "in connection with any
  activities which purpose is to procure a commercial gain to you or
  others". Derivative works are allowed only "for academic,
  non-commercial research", and redistribution must be under the same
  terms. It restricts fields of use and modification, so it isn't OSS.
- **[VST](#vst) and [CLean](#clean), through CompCert's `clightgen`**
  (Gillian-C has the same problem; see [other tools](#other-tools-briefly)).
  VST is BSD 2-clause, and CLean's Lean semantics and logic are LGPL, but
  to verify *your own* C, both run CompCert's `clightgen` to translate
  it, and `clightgen` uses CompCert passes (`SimplExpr`, `SimplLocals`,
  and its `Frontend` driver) that are only under the license above. VST
  says "CompCert clightgen is not open-source. You need a license to use
  it" (see [VST](#vst) and [CLean](#clean) for details). Using Clight
  files someone else generated needs no license, but code changes mean
  rerunning `clightgen`, so that doesn't help maintain proofs. Ways out:
  - *Get a license.* VST's guidance says that for "open-source proofs of
    open-source software", the cost "may be very small, perhaps as low as
    zero", but you must apply to AbsInt. That still leaves a non-OSS
    tool in every contributor's toolchain.
  - *Write OSS replacements for the few non-free parts.* The rest of
    what VST and CLean need is already LGPL or BSD, so only the
    translation passes are missing. BSD Unix escaped AT&T's license this
    way: Berkeley removed AT&T-derived code file by file until "there
    were only six remaining kernel files that were still contaminated",
    and "Within six months of the release, Bill Jolitz had written
    replacements for the six missing files"; volunteers had already
    rewritten the utilities "from scratch based solely on their
    published descriptions" (McKusick, "Twenty Years of Berkeley Unix",
    [Open Sources, 1999](https://www.oreilly.com/openbook/opensources/book/kirkmck.html)).
    A replacement would need to be written independently, since the
    INRIA license allows derivative works only for academic research. I
    think it's feasible: VST and CLean prove properties of the Clight
    that `clightgen` produces, so they already trust the translation
    rather than relying on CompCert's proof of it. I haven't estimated
    the effort.
- **QCP** (Qualified C Programming,
  <https://github.com/QinxiangCao/QualifiedCProgramming>): a
  separation-logic C verifier with Rocq and Lean back ends; its license
  file says its binary tools are proprietary (free only for non-commercial
  use by Chinese universities and research institutes), though some parts
  are MIT.
- **UPPAAL** (<https://uppaal.org/>): "an integrated tool environment for
  modeling, validation and verification of real-time systems modeled as
  networks of timed automata"; it's "free for non-commercial
  applications in academia", with commercial licenses sold separately.
- **nuXmv** (<https://nuxmv.fbk.eu/>): "a new symbolic model checker for
  the analysis of synchronous finite-state and infinite-state systems",
  "currently licensed in binary form, for non-commercial or academic
  purposes".
- **FDR** (<https://cocotec.io/fdr/>): "The CSP Refinement Checker", which
  checks designs written in the process algebra CSP. Its download notice
  says it's "only freely available for academic teaching and research
  purposes", and it's otherwise sold commercially
  ([licensing](https://cocotec.io/fdr/licensing.html));
  its front end has been open-sourced.

## Large-scale efforts

These are campaigns that apply verification across many programs. They
aren't tools you can run, and like the closed source tools above, the
one here doesn't let you see its engine or (yet) its proofs, so I can't
check its claims. But its methods and results hold lessons for any
project.

### &Atlas

&Atlas is a public map of a company's campaign to prove narrow safety
properties of open source C with AI agents and Lean. Its engine is
proprietary, but its scale and methods offer lessons.

- **Links and status:** the map is at <https://atlas.andtruth.com/>, with
  a page per project (e.g., <https://atlas.andtruth.com/#/zlib>) and a
  bug list (<https://atlas.andtruth.com/#/~bugs>; details withheld during
  coordinated disclosure). It's run by &Truth, a public benefit
  corporation founded in 2026 whose co-founders include Clark Barrett
  (cvc5) and Ilya Sergey; it launched 2026-11-12
  ([press release](https://andtruth.com/press/andtruth-launches-andatlas/)).
  **The verification engine is proprietary.** &Truth says proofs "will be
  independently checkable using Lean" and plans to open-source
  "semantics, specifications, and proofs for verified code", but I found
  no public specs or proofs yet, so I couldn't check any claims.
- **What it proves:** "Starting with memory safety and the absence of
  undefined behavior", scaling toward functional correctness, with
  properties stated "under explicit assumptions" (press release). That's
  narrow, but it's exactly what counters many vulnerabilities.
- **How, as far as public sources show:**
  - the site's JavaScript labels each project's stages "Copy sources",
    "C-to-Lean translation", "Compile Lean", "Proof setup", "Proof
    campaign", and "Report"; its published per-project progress logs show
    a coordinator agent and many worker agents taking one function at a
    time, and its per-project data includes each project's call graph;
  - Barrett's blog post says &Truth's technology "is built on
    [Lean](#lean)", that "a new version of Iris for Lean is a crucial
    building block", and that its proof automation is inspired by
    SMT-based verifiers such as CN and Verus
    ([blog](https://andtruth.com/blog/shoulders-of-giants/)). An open source
    Lean port of Iris exists
    ([iris-lean](https://github.com/leanprover-community/iris-lean),
    Apache-2.0, active); I don't know whether it's the one they use.
- **Scale and status:** its public data
  ([manifest](https://atlas.andtruth.com/data/manifest.json), read
  2026-12-06) lists 3,459 projects and 5,521,360 functions; 9,298
  functions (128,516 lines) are verified, and it counts 1,767 bugs. The
  most-verified project is libwebp (838 of 1,748 functions); zlib has 39
  of 160 and OpenSSL 160 of 22,770. **The Linux kernel (v7.3, 135,405
  functions) and curl (3,987 functions) show 0 verified**, so it offers no
  kernel or curl evidence yet.
- **Lessons I draw from it:**
  - *Narrow properties scale.* Memory safety and no undefined behavior
    need far less specification than functional correctness, so an
    automated campaign can cover many functions; I think that's the right
    first target for kernel code too.
  - *Work bottom-up over the call graph,* so each function's proof can
    use its callees' specs.
  - *Use separation logic for memory.* Barrett's post explains that flat
    memory models need "a quadratic set of constraints" stating that
    objects are disjoint, while separation logic "ensures disjointness by
    construction". Our Contiki and kernel-list data points (see
    [Frama-C](#frama-c)) show that cost in WP.
  - *The spec is the weak point.* Sergey: "A mathematically correct proof
    of the wrong requirement can create false confidence" (press
    release).
  - *Plan for what proofs find.* &Truth reports bugs through coordinated
    disclosure, aims to "fix defects and prove that corrected code
    satisfies specified safety properties", and says the bottlenecks are
    shifting "toward defect discovery, remediation, and extending
    verification to harder systems" (press release).
  - *AI-written proofs need independent checking;* see [Lean](#lean) for
    Lean's own guidance, which applies to any AI-driven campaign
    (including ours in Rocq).
  - *Open proofs from a closed engine still mean lock-in.* &Truth credits
    its speed to "proprietary proof automation" and says it's moving
    "from open-source to enterprise software" (press release). If the
    semantics, specs, and proofs are published as planned, Lean can check
    them without trusting the engine, so the closed part isn't the
    trusted part. But code changes break proofs (see
    [what goes in the main repository](#what-goes-in-the-main-repository)).
    If only &Truth's engine can repair them at a reasonable cost, a
    project like curl or the kernel can't keep its proofs current by
    itself; published proofs would show a past version was safe, not that
    later ones are. I think a project should ask before relying on it who
    can re-prove a changed function, and with what tools.

## Proofs about zlib

zlib is a useful test case: it's small, widely used, written in C, and
has a precise external specification (RFCs 1950 to 1952). Several groups
have tried to prove things about it. They differ in two ways you should
check before relying on any of them: *what* was proved (memory safety,
crash freedom, or functional correctness), and *about what* (zlib's own
C code, a compiled zlib binary, or a separate implementation written
for proof). As of 2026-12-06, no one has publicly proved functional
correctness of all of zlib's C code.

**Proofs about zlib's own C code (source level):**

- **fvzlib** (VST and CompCert in [Rocq](#rocq); see [VST](#vst)).
  Its README says "One of zlib's fifteen library source files is done:
  `adler32.c`". Its five functions are "proven memory safe, and proven
  to return what the manual promises, for zlib 1.4 with one patch, on
  x86-64 Linux, under CompCert's semantics of C". The README's limits:
  "Not covered by the claim: termination, the rest of what ISO C leaves
  open, and the compiled library", and "No one outside the project has
  reviewed the specification". It found one bug ("`adler32` with a null
  buffer and a length of 1 read through the null pointer, against the
  manual"). Its inflate work so far is a proven Deflate decoder in Rocq,
  differentially tested against zlib; "Nothing is proven of
  `uncompr.c` yet", and VST's `goto` limit blocks a direct proof of
  zlib's inflate ([fvzlib](https://github.com/peterallenwebb/fvzlib),
  README "Status").
- **Certora, `inflate_table()`** ([CLean](#clean), Lean). Memory safety
  and termination of one 266-line function, "not (yet) functional
  correctness. We cannot infer from the proof that the decoding tables
  are correct." The proof is "about the Clight representation of the C
  source, not about compiled machine code", and it assumes five
  conditions about the caller ("its five assumptions are hypotheses
  today")
  ([blog](https://www.certora.com/blog/formally-verifying-zlib-memory-safety-with-lean),
  "Trusting the proof" and "Next steps").
- **[&Atlas](#atlas).** Its map claims 39 of zlib 1.4's 160 functions
  verified for memory safety and absence of undefined behavior, but its
  engine is proprietary and I found no public proofs, so I couldn't
  check what was proved or under which assumptions.

**Proofs about compiled zlib binaries:**

- **Linux kernel zlib (Anthropic).** Claude wrote "a formal spec of RFC
  1950" and proved "that the zlib implementation in the Linux kernel
  correctly implements that spec", on the x86-compiled binary, using
  Claude-generated "(and heavily tested)" x86 semantics
  ([article](https://www.anthropic.com/research/formal-verification)).
  It's the strongest claim here (functional correctness of real C, below
  the compiler), but the article gives few details: it doesn't say which
  functions or what the spec covers, and I didn't find proofs published
  for this part. The x86 semantics and the spec, both AI-written, are
  trusted.
- **OSS-Fuzz zlib (Theorem's OSS Verify).** Rocq proofs for 13 zlib fuzz
  entry points (e.g., `zlib_uncompress_fuzzer`, `compress_fuzzer`,
  `gzio_fuzzer`) that the ASan, UBSan, and combined builds never hit an
  error the sanitizer detects, on every input within the memory budget.
  Its README lists the limits: "It does not say that the library is
  correct", it's "about the code that one entry point reaches", it's
  about "static riscv64 programs, built with clang 20.1.8 against musl"
  (not OSS-Fuzz's x86-64 builds), and its Linux model "is best effort and
  not complete"
  ([oss-verify-proofs](https://github.com/theorem-labs/oss-verify-proofs),
  "What is proved" and "What a proof does not say"). The proofs are
  public.

**Proofs about separate implementations (not zlib's C code):**

- **lean-zip** (Lean 4, Apache-2.0). A reimplementation of Deflate,
  zlib, and gzip in Lean with the round-trip theorem
  `inflate (deflateRaw data level) = .ok data`, backed by "more than
  1,100 theorems across ~32k lines of proof"; "both the implementation,
  and the verification, are written entirely by loosely supervised AIs"
  ([lean-zip](https://github.com/kim-em/lean-zip)). Its sibling
  `lean-zlib` binds to system zlib, which isn't proved. An independent
  fuzzing run found "Zero memory vulnerabilities in the verified Lean
  application code" but a heap buffer overflow in the Lean runtime and a
  denial of service in the unverified archive parser
  ([blog](https://kirancodes.me/posts/log-who-watches-the-watchers.html)),
  a reminder that a proof covers only what it covers.
- **Senjak and Hofmann, ["An implementation of Deflate in Coq"](https://arxiv.org/abs/1609.01220) (2016).**
  A relational specification of raw Deflate, with a compressor and
  decompressor "formally verified against this specification and tested
  against the ZLib", extracted to Haskell
  ([arXiv 1609.01220](https://arxiv.org/abs/1609.01220), Introduction).
  fvzlib's README says it "covers raw Deflate only, was last updated in
  2017, and has no license for the project itself" ("Related work").

**Not a proof:** a 2016 Mozilla-funded audit used TrustInSoft's
tis-interpreter "to identify C undefined behaviors along the execution
traces" that Trail of Bits's tools generated
([TrustInSoft](https://trust-in-soft.com/auditing-zlib/)), and reported
"five areas where code in zlib invokes undefined behavior"
([report](https://wiki.mozilla.org/images/0/09/Zlib-report.pdf)). That
checks the executions it's given, not all inputs, so it's a bug finder
in this document's terms.

## Converting between C contract languages

The C tools' contract languages are
[incompatible](#their-contract-languages-are-incompatible), so you might
ask: is it a mistake to start with ACSL (Frama-C's language) and convert
later? I found no released converter between these languages and no
measurement of what converting costs, so this section is my judgment
from what the languages can express, plus three relevant data points.

**What carries over, and what doesn't.** The hard intellectual work is
deciding what each function must do and finding loop invariants that
work; that carries over to any tool. The syntax is the easy part. Two
things don't carry over:

- *Proofs.* Rocq scripts, VeriFast lemma functions, ghost code, and
  tool-specific workarounds (e.g., WP memory-model options) are tied to
  their tool. You redo them, though AI can help.
- *Memory ownership.* Separation-logic tools ([VeriFast](#verifast),
  [CN](#cn), [VST](#vst), and [RefinedC](#refinedc)) need specs that say
  which code owns which memory, often through predicates describing each
  data structure (e.g., a linked list). ACSL states facts about memory
  (e.g., `\valid`, `\separated`, and `assigns`), but not ownership. The CN
  team says Frama-C's E-ACSL, "(inheriting from ACSL) is not designed for
  a separation-logic view of ownership", which matters for "the critical
  systems software we target"
  ([Fulminate, POPL 2025](https://www.cl.cam.ac.uk/~pes20/cn-testing-popl2025.pdf),
  §6). So converting ACSL to separation logic means *adding*
  information, not just rewriting it.

**How hard each direction looks:**

- **ACSL to CBMC (or ESBMC): easy.** Both are first-order logic (no
  ownership) over C expressions, with requires, ensures, and assigns
  clauses, quantifiers (CBMC's `__CPROVER_forall`), and a way to name the
  result (`__CPROVER_return_value`)
  ([CBMC contracts](https://diffblue.github.io/cbmc/contracts-requires-ensures.html),
  [loop contracts](https://diffblue.github.io/cbmc/contracts-loops.html)).
  ACSL-style expressions are already used to exchange function contracts
  between verifiers: a 2025 extension of SV-COMP's verification
  witness format lets contracts use an "ACSL-inspired" expression format
  that "allows for the exchange of function contracts", and notes that
  this "opens the door to using deductive verifiers for witness
  validation" ([Heizmann et al., arXiv
  2501.12313](https://arxiv.org/abs/2501.12313), §§1 and 4). I think a
  mostly mechanical tool, or an AI with a checker, could do this
  conversion well.
- **Between separation-logic tools: moderate.** The ideas map, but the
  features don't. The CN team ported "a subset of the VeriFast C
  tutorial" to CN, "excluding examples for which CN does not support the
  required features (such as function pointers, polymorphism,
  concurrency)" (Fulminate paper, §5.2). VST's specs (separate Rocq files
  with `PRE`, `POST`, and `SEP` parts) are also separation logic, so I'd
  expect VeriFast or CN specs to move to VST more easily than ACSL ones.
- **ACSL to separation logic: hard.** You must add ownership and
  data-structure predicates, which is where LLMs made most of their
  mistakes in the one study I found. A 2026 study of ten LLMs writing VeriFast specs for 303 C
  functions found "modest verification success (31.4%)", that "most
  errors (94%) come from LLMs' mistakes in the domain-specific knowledge
  of SL verifiers", and that "providing formal contracts" (VeriFast
  pre- and postconditions) led to higher success
  ([Tran et al., arXiv 2606.26490](https://arxiv.org/abs/2606.26490),
  Abstract). An ACSL contract would give an AI the functional half of
  that; the ownership half it would still have to work out. Note that
  study's best model was Gemini 2.5 Pro; I'd expect newer models to do
  better, but I haven't measured it.

  Does that mean specs are harder to write *at all* for
  separation-logic tools? I don't think the evidence shows that. The
  study's authors say SL verifiers "require many complex auxiliary
  specifications to reason about heap structure" (Abstract), e.g., "34
  lines of auxiliary specification code compared to 16 lines of program
  code" for appending to a linked list (§II), but they didn't compare
  against a non-SL tool on the same code. Ownership is information any
  tool needs for pointer code; tools without separation logic just get
  it differently, through explicit facts such as `\valid`,
  `\separated`, and `assigns`, and that can cost more: WP needed about
  10 lines of annotations per line of C for Contiki's list module (see
  [Frama-C](#frama-c)), against about 2 for that VeriFast example,
  though those are different code and properties, so it's not a direct
  comparison. My view: for code that mostly computes on values,
  separation logic adds overhead you wouldn't otherwise pay; for
  pointer-heavy code, it's probably *less* total work, because a tool
  can then assume that memory a function doesn't own is unchanged. And
  "94% of errors were SL-specific knowledge" may say as much about how
  little VeriFast code LLMs have seen as about the logic itself. I know
  of no head-to-head measurement.
- **Separation logic to ACSL: lossy.** You'd replace ownership with
  explicit `\separated` and `assigns` facts, which is workable for
  sequential code but loses what VeriFast says about concurrency.

**So, would starting with ACSL be bad?** I don't think so, for
sequential code whose properties are mostly about values (e.g., parsers,
encoders, and arithmetic): its contracts also drive Eva and E-ACSL, move
easily to CBMC, and already serve as an exchange format. It's riskier
for pointer-heavy or concurrent code (e.g., kernel linked lists and
locking), where WP is weakest anyway and where a later move to a
separation-logic tool would redo the memory half of every spec and all
the proofs. For that code I'd start with [VeriFast](#verifast) or a
[foundational route](#top-candidates-for-c). A cheap way to get real
numbers: have an AI convert our `ihex` ACSL specs to CBMC and to VeriFast
or CN, and record the effort and what it got wrong.

## Other tools, briefly

These are respectable OSS tools that I think are less relevant to
verifying C or Rust programs like the kernel or curl. They're listed so
readers know they weren't forgotten.

- **ACL2** (<https://www.cs.utexas.edu/~moore/acl2/>; BSD-3-Clause for
  the core, per its
  [LICENSE](https://github.com/acl2/acl2/blob/master/LICENSE)): "a logic
  and programming language in which you can model computer systems,
  together with a tool to help you prove properties of those models"
  (its site). See also its x86 model under
  [Proving compiled code](#proving-compiled-code).
- **PVS** (<https://github.com/SRI-CSL/PVS>; BSD-3-Clause; v8.1.5,
  2026-12-04): "a specification language integrated with support tools
  and a theorem prover" from SRI (its README).
- **Event-B and Rodin** (<https://sourceforge.net/projects/rodin-b-sharp/>;
  the project page lists the Common Public License 1.0 and Eclipse Public
  License; last update 2026-07-26): Rodin is a toolset
  for the "Event-B formal method and provides natural support for
  refinement and mathematical proof" (its project page). *Refinement*
  here means proving that each more detailed model preserves the
  properties of the more abstract one.
- **mCRL2** (<https://github.com/mCRL2org/mCRL2>; Boost Software
  License; release 202607.0): "a formal specification language with an
  associated toolset" for "modelling, validation and verification of
  concurrent systems and protocols" (its README).
- **Ivy** (<https://github.com/kenmcmil/ivy>; GitHub reports a
  nonstandard license; last push 2026-11-02): "a
  research tool intended to allow interactive development of protocols
  and their proofs of correctness" (its GitHub description).
- **SPARK** (<https://github.com/AdaCore/spark2014>; GPL-3.0; last push
  2026-12-04): "a programming language and a set of verification tools
  designed to meet the needs of high-assurance software development",
  based on Ada ([SPARK User's
  Guide](https://docs.adacore.com/spark2014-docs/html/ug/en/introduction.html),
  §2).
  It's for Ada, not C or Rust, but Ada is also used for low-level,
  performance-sensitive code, and SPARK's prover is built on the same
  stack as several C and Rust tools here: GNATprove "can call other
  provers, as long as they are supported by the Why3 platform", and its
  FSF version ships Alt-Ergo, cvc5, and Z3 ([Alternative
  Provers](https://docs.adacore.com/spark2014-docs/html/ug/en/appendix/alternative_provers.html)).
  So its experience transfers well. Its most reusable idea for C and Rust
  projects is graded adoption. AdaCore and Thales define five levels,
  each building on the last: Stone (valid SPARK), Bronze (initialization
  and correct data flow), Silver (absence of runtime errors), Gold (proof
  of key integrity properties), and Platinum (full functional proof of
  requirements). They recommend Bronze "for as large
  a part of the code as possible", Silver "as the default target for
  critical software", and Gold "only for a subset of the code"
  ([Implementation Guidance for the Adoption of
  SPARK](https://www.adacore.com/uploads/books/Spark-Guidance-1.2-web.pdf),
  release 1.2, 2020, §2). A C or Rust project could set similar per-module
  targets.

## Bug finders

This document covers tools that can *prove* properties. Most static
analyzers are instead *bug finders*: they report likely defects, but
they're deliberately *unsound* (they can miss real defects) to keep
false alarms down, so a clean report proves nothing. As Rushby put it,
"the main market for static analysis is bug finding in general-purpose
software", whose customers "will not tolerate many false alarms, so
tool vendors give up soundness"; he lists Coverity, CodeSonar, Fortify,
Klocwork, and LDRA as "neither sound nor complete" ("Introduction to
Static Analysis for Assurance", 2009,
[slides](https://www.csl.sri.com/~rushby/slides/static09.pdf)). OSS bug
finders such as cppcheck, whose goal "is to have very few false
positives" ([cppcheck](https://cppcheck.sourceforge.io/)), make the
same trade. Bug finders are valuable, but they're out of scope here,
open or closed.

I do include a few tools that are often used to find bugs (e.g.,
bounded model checkers and [KLEE](#klee)) because they can also prove
properties in some settings or help check proofs; their entries say when
a result isn't a proof.

### Infer

Infer is often listed with verification tools, and it grew out of
separation-logic proof research, but I've concluded it's a bug finder,
so it's here rather than with the provers.

- **Links and status:** <https://github.com/meta/infer> (formerly
  `facebook/infer`). MIT. Active (v1.3.0, 2026-05-12; last push
  2026-12-04). Its README calls it "a static analysis tool for Java,
  C++, Objective-C, and C".
- **Evidence that it's a bug finder:**
  - Its home page calls it "A tool to detect bugs", which "produces a
    list of potential bugs" ([fbinfer.com](https://fbinfer.com/)).
  - Its main memory-safety analysis, Pulse, "replaces the original
    biabduction analysis of Infer", and "Errors are only reported when
    all conditions on the erroneous path are true regardless of input".
    To avoid false alarms, Pulse "makes optimistic assumptions about
    calls to unknown functions", which its documentation says "may cause
    false negatives" (missed bugs), with an example labeled "no memory
    leak reported: false negative!"
    ([Pulse docs](https://fbinfer.com/docs/checker-pulse)).
  - Infer's developers say the same, in a paper by Meta and academic
    authors: Infer's original analysis was based on separation logic,
    whose specifications "prove the absence of bugs", "yet it is used as
    a bug-catcher", relying on "heuristics to determine when its failure
    to prove the absence of bugs gives sufficient cause to merit a bug
    report". They instead built on *incorrectness logic*, which "is
    under-approximate", so its specifications "establish the presence of
    bugs", and that approach went into Pulse at Meta, with a
    "fix rate over 80%" for the bugs it reported (Le et al., "Finding
    Real Bugs in Big Programs with Incorrectness Logic", OOPSLA 2022,
    [DOI](https://doi.org/10.1145/3527325),
    [PDF](https://people.mpi-sws.org/~dreyer/papers/finding-real-bugs/paper.pdf), §1, PDF pp. 2 and 4).
  - So a clean Infer report doesn't prove the absence of errors. It's
    designed to report real bugs with few false alarms, the bug-finder
    trade.
- **Older descriptions differ.** Hähnle and Huisman described Infer as
  supporting "fully automated deductive verification techniques to
  reason about memory safety properties of C programs" using separation
  logic, and listed it with Frama-C and VeriFast as C tools "mature
  enough to verify non-trivial software applications"
  ([2019](https://doi.org/10.1007/978-3-319-91908-9_18)). That describes
  its original biabduction analysis, which Pulse has since replaced, and
  even then its developers used it as a bug catcher.
- **Use:** Hähnle and Huisman note it "is integrated in the Facebook code
  inspection chain"; its About page says it's "running as part of its
  Continuous Integration pipeline to verify select properties of every
  code modification" at Meta
  ([About](https://fbinfer.com/docs/about-Infer)). "Verify" there means
  checking for those kinds of bugs, not proving their absence, per the
  Pulse documentation above.

If you want bug finders, see the [OWASP list of source code analysis
tools](https://owasp.org/www-community/Source_Code_Analysis_Tools),
NIST's [Source Code Security
Analyzers](https://www.nist.gov/itl/csd/secure-systems-and-applications/source-code-security-analyzers)
list, and the [analysis-tools.dev](https://analysis-tools.dev/) list
([GitHub](https://github.com/analysis-tools-dev/static-analysis)).

## Possible direction: Metamath as a proof target

Today, rechecking an unchanged proof means either rerunning the
solvers, which is slow, or trusting [cached results](#result-caches).
I think it's worth investigating Metamath as a target:
translate automated provers' results into Metamath proofs that use a
library of already-proved theorems matching the provers' rules. Then
an unchanged proof could be rechecked in milliseconds, by several
small independent verifiers, without trusting the solvers or the
translator. It's a hypothesis we haven't tested, not something you
can use today; [future idea: Metamath](#future-idea-metamath) covers
why it might work, how Metamath compares
with Lean, Rocq, and LCF-style systems, what must be trusted, and a
small first experiment.

## Related documents

These documents compare several of the tools above or report what it's
like to use them; none is a complete, current evaluation for choosing
tools for large C and Rust programs.

### Hands-on comparisons

These apply several tools to the same programs, which is the most direct
way to compare them:

- **provers-workshop:** <https://github.com/kalaninja/provers-workshop>.
  The same small Rust program verified with Creusot, Kani, Verus, Flux,
  Aeneas, hax, and VeriFast (Prusti was blocked), compared on trusted
  base, contract legibility, boundedness, repeatability, and how much
  ordinary Rust must change. The closest thing to a hands-on Rust
  comparison I found.
- **itp-c-lab:** <https://github.com/ExcitedSpider/itp-c-lab>
  ([site](https://itp-c-lab.qiuyif.org/)). A small, recent (created
  October 2026; no GitHub stars as of 2026-12-06) hands-on comparison of
  VST, RefinedC, Frama-C/WP, and Isabelle with AutoCorres2 on five small
  C programs, with proof sizes,
  manual steps, check times, and trust assumptions. Its README says VST,
  RefinedC, and AutoCorres2 checked all five, while WP left linked-list
  reversal partly unproved (7 of 15 goals).

### Competitions and shared challenges

These run many tools against shared problems, giving public evidence of
what each can do:

- **SV-COMP** (International Competition on Software Verification):
  <https://sv-comp.sosy-lab.org/>. Annual head-to-head results for
  automatic verifiers, mainly for C, on a public benchmark set; the 2026
  results are published (its home page lists the 2026 edition's
  "Verification" and "Validation" results). It's the best comparison of the automatic C
  tools, though its properties (reachability, memory safety, overflow,
  termination, races) are simpler than full specs.
- **Rust standard library verification challenge:**
  <https://github.com/model-checking/verify-rust-std>, with per-tool pages
  and a table of which tool solved which challenge. AWS's
  [announcement](https://aws.amazon.com/blogs/opensource/verify-the-safety-of-the-rust-standard-library/)
  summarizes Aeneas, Creusot, Kani, Prusti, and Verus.
- **Cook et al., "Verifying the Rust Standard Library"**, 2026
  ([arXiv 2606.17374](https://arxiv.org/abs/2606.17374)). The Rust
  standard library effort's own report on running several tools in one CI
  (see [Kani](#kani)).
- **Holter et al., "Sound Static Data Race Verification for C: Is the
  Race Lost?"**, 2025
  ([PDF](https://patricklam.ca/papers/25.toplas.data-race-empirical.pdf)).
  Compares sound race verifiers on real-world C (see
  [Goblint](#ikos-mopsa-and-goblint)).

### Surveys and comparison tables

These review tools from the literature rather than by running them:

- **Hähnle and Huisman, "Deductive Software Verification: From
  Pen-and-Paper Proofs to Industrial Tools"**, 2019
  ([DOI](https://doi.org/10.1007/978-3-319-91908-9_18);
  [open copy](https://ris.utwente.nl/ws/files/147323572/H_hnle2019deductive.pdf)).
  A short history and state of deductive verification, naming Frama-C,
  VeriFast, and Infer as mature C tools (but Infer is now a bug finder;
  see [Infer](#infer)), with a list of open challenges.
  Two are directly ours: "Perhaps the biggest obstacle in functional
  verification is the lack of detailed enough specification annotations",
  and the need for "proof repositories that support incremental and
  evolutionary verification".
- **Le Blanc and Lam, ["Surveying the Rust Verification Landscape"](https://arxiv.org/abs/2410.01981)**,
  arXiv 2410.01981, 2024 (a research proposal):
  <https://arxiv.org/abs/2410.01981>. Reviews Rust tools and techniques.
- **Alastair Reid, "Automatic Rust verification tools (2021)"**:
  <https://alastairreid.github.io/automatic-rust-verification-tools-2021/>.
  Dated, but a useful taxonomy (linters, interpreters, symbolic execution,
  model checkers, abstract interpreters).
- **Pulte et al., "CN: Verifying Systems C Code with Separation-Logic
  Refinement Types"**, POPL 2023 ([DOI](https://doi.org/10.1145/3571194)).
  Section 5 compares CN with Frama-C, RefinedC, and VeriFast.
- **Ho and Protzenko, "Aeneas: Rust Verification by Functional
  Translation"**, ICFP 2022 ([arXiv 2206.07185](https://arxiv.org/abs/2206.07185)).
  Its Fig. 14 compares verification frameworks for safe Rust.
- **Farka, Abate, Linker, and Ertel, "Corten: Foundational Verification of
  Rust Programs"**, 2026 ([arXiv 2609.04372](https://arxiv.org/abs/2609.04372)).
  Its Table 3 compares Miri, Kani, Verus, Prusti, RustHorn(Belt), Creusot,
  Flux, RefinedRust, and Aeneas on input level, whether they're
  foundational, back end, automation, and coverage (unsafe code,
  concurrency). Corten itself is a new Rocq/Iris framework; I found no
  public code linked from the paper.
- **Rust Formal Methods Interest Group:**
  <https://rust-formal-methods.github.io/>. Monthly talks on Rust tools;
  no tools table, but the meeting list is a good index.

### Experience reports

These report what using verification tools in practice was like:

- **Huang, Ebersold, Kogtenkov, Meyer, and Liu, "Lessons from Formally
  Verified Deployed Software Systems"**, extended version, revised 2026
  ([arXiv 2301.02206](https://arxiv.org/abs/2301.02206)). Reviews deployed
  verified systems (seL4, CompCert, s2n, HACL\*, Ironclad, and others):
  the tools, the effort, what was trusted, and lessons. It finds the "key
  obstacle is the high entry level: each project needs one or more
  verification experts".
- **Brugger, Denis, and Müller, "Toward Practical Deductive Verification:
  Insights from a Qualitative Survey in Industry and Academia"**, 2025
  ([arXiv 2510.20514](https://arxiv.org/abs/2510.20514)). Interviews with
  30 practitioners about what helps and hinders deductive verification:
  expertise, proof maintenance, solver instability, and control over
  automation, with recommendations. Eight of 29 looked forward to AI for
  specification and proof generation; one said it could "change the
  cost-benefit landscape".
- **Zakharov, Novikov, and Shchepetkov, "Klever: Verification Framework
  for Critical Industrial C Programs"**, arXiv 2309.16427, 2023:
  <https://arxiv.org/abs/2309.16427>. On applying model checkers to large C
  code such as kernels.

### Broader background

This covers formal methods more broadly than code verification:

- **Kulik et al., "A Survey of Practical Formal Methods for Security"**,
  Formal Aspects of Computing 34(1), 2022
  ([DOI](https://doi.org/10.1145/3522582);
  [open copy](https://eprints.whiterose.ac.uk/id/eprint/194011/)). A broad
  survey of formal methods for security (protocols, hardware, and
  systems), not of tools for verifying C or Rust code.
- **Wheeler, "Secure Software Design & Programming, Lecture 10: Formal
  Methods (with an emphasis on tools you can freely use & improve on)"**,
  2023
  ([PowerPoint](https://dwheeler.com/secure-class/presentations/Secure-Software-10-Formal-Methods.ppt);
  CC BY-SA 3.0). My course lecture introducing formal methods: the logic
  behind them (propositional, first-order, and higher-order logic; Hoare
  logic, weakest preconditions, and separation logic), the main kinds of
  tools with small examples of each (Alloy, Prover9, PVS, Isabelle, Coq,
  SAT and SMT solvers, SPIN, TLA+, ACL2, Frama-C, and SPARK), common
  specification mistakes, and the open proofs idea. Some tool details are
  dated (e.g., Coq is now Rocq, and CVC4's successor is cvc5).
- **Rushby, "Formal Methods and the Certification of Critical
  Systems"**, SRI CSL-93-7, 1993
  ([report page](https://www.csl.sri.com/papers/csl-93-7/)). A long,
  readable report for certifiers on what formal methods can and can't
  deliver, including the levels of rigor described in
  [What kind of tool is it?](#what-kind-of-tool-is-it).
- **Black et al., "Dramatically Reducing Software Vulnerabilities"**,
  NISTIR 8151, 2016 ([DOI](https://doi.org/10.6028/NIST.IR.8151)). A
  report to the White House Office of Science and Technology Policy whose
  §2.1 argues that formal methods are now practical. It says their 1990s
  reputation for "requiring a PhD in computer science and mathematics to
  use them" is "no longer the case".
- **Wiedijk (compiler), "The Seventeen Provers of the World"**
  ([PDF](https://www.cs.ru.nl/~freek/comparison/comparison.pdf)). The
  same small proof (that √2 is irrational) in 17 proof assistants,
  including HOL, PVS, Coq, Isabelle, ACL2, and Metamath; an easy way to
  see how their styles differ. His ["Formalizing 100
  Theorems"](https://www.cs.ru.nl/~freek/100/) tracks how much
  mathematics each system has formalized.

## Next steps for a real evaluation

This survey identifies options; choosing well needs hands-on comparison,
which we haven't done beyond Frama-C/WP and CBMC. I'd suggest:

- **Compare candidates on the same functions** (e.g., this repository's
  `hex2bin()`, `int_sqrt()`, and `ihex.h`, plus a curl parser and a
  kernel linked-list function), at least [Frama-C](#frama-c)/WP,
  [VeriFast](#verifast), [CBMC](#cbmc) with loop contracts, and one
  foundational route ([RefinedC](#refinedc) or
  [AutoCorres2](#autocorres2)) for C, and [Verus](#verus),
  [Aeneas](#aeneas), [Creusot](#creusot), and [Kani](#kani) on Rust
  equivalents.
- **Record, for each:** setup time, AI and human effort, run time, what
  was actually proved (and whether it was bounded), the trusted base,
  the full license chain, whether results can be rechecked
  independently, and how well proofs survive a code change.
- **Recheck results with a second tool** where possible, since that
  exposed spec errors at AWS.

Smaller experiments, each a few hours or less:

- **Convert our `ihex` ACSL specs** to CBMC and to VeriFast or CN with
  AI, and record the effort and what it got wrong (see [converting
  between C contract
  languages](#converting-between-c-contract-languages)).
- **Check certificates in the `prove.sh` scripts** (e.g.,
  [`hex2bin`'s](proofs/hex2bin/prove.sh)): have cvc5 write [CPC](#cpc)
  certificates for the goals it proves and check them with
  [Ethos](#ethos), so our results don't depend on trusting the solver
  (see [our measurements](#our-measurements)).
- **Replay those certificates in Lean** with lean-smt (see
  [reconstruction](#reconstruction-in-proof-assistants)), and measure how
  many replay and how long it takes.
- **Make checking fast and small** (see [compiling proofs for small,
  fast checkers](#compiling-proofs-for-small-fast-checkers)): check all
  of a function's CPC certificates in one [Ethos](#ethos) run to measure
  the real per-goal cost; try Carcara's Lambdapi output on the goals it
  supports; and scope a prototype that turns a few of `hex2bin()`'s
  certificates into Metamath Zero proofs.
- **Try Creusot with only OSS solvers** (see the [Rust license
  check](#top-candidates-for-rust)).
- **Search for existing curl proofs,** as we did for
  [zlib](#proofs-about-zlib).

## About this document

Claude Code (Opus 5.5) drafted and revised this document on 2026-12-06,
checking each claim against the cited source: licenses against each
repository's license file or package metadata, activity via the GitHub
API, and capabilities against each tool's own documentation or a paper
about it. Paywalled papers were read in full from copies David obtained;
the links go to their official pages. Where a claim rests on weaker
evidence, the text says so. Except for Frama-C/WP and CBMC, which we used in
this repository, the tool assessments come from documentation, papers,
and published uses, not hands-on comparison. We keep local copies of every cited source,
plus GitHub release and contributor data recorded on 2026-12-06, so
claims can be rechecked without network access; we can't redistribute
some of them, so they aren't published with this document. Quotes and
section or table numbers are there so you can find each claim in its
source quickly. Tools change quickly, so recheck details before relying
on them.
