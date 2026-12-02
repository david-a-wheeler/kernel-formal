# Can AI Make Formal Methods Practical? A Small Experiment on the Linux Kernel

AI systems have become good at math proofs.
Can AI economically prove claims about *programs*?

I just completed some small experiments suggesting
**yes, at least sometimes**. AI *can* use formal methods tools to
economically prove claims about real-world programs, *without* humans
creating any proofs.

First, a caveat: my experiments were limited.
I tried only a few small Linux kernel functions, and only for
sequential correctness. The tools also need improvements.
Still, the results suggest AI may make formal methods *practical*
in more situations.

## What "proving" means here

In *formal methods* you write a *specification* stating unambiguously
what the code must do. Their real power comes if you then mathematically
prove that the program (or a model) *always* meets the specification.

Formal methods go back to the 1960s and have some successes, such as the
[seL4 operating system kernel](https://sel4.systems/).
The problem has been their astronomical cost.
Developing the original seL4 kernel code and its proofs took
[about 22 person-years](https://sel4.systems/Research/pdfs/comprehensive-formal-verification-os-microkernel.pdf),
for only
[9,300 lines of code](https://www.sigops.org/s/conferences/sosp/2009/papers/klein-sosp09.pdf).
The Linux kernel has *tens of millions* of lines of code.

Researchers have created automated tools that can prove many but *not*
all claims. Historically, a human expert must handle the rest, writing
hints or full proofs, sometimes with an *interactive proof assistant*.
That expertise is rare, slow, and expensive.

## The experiment

I tried to prove two small functions from Linux 7.3.7:
`hex_to_bin()` and `hex2bin()` (convert hexadecimal text to bytes) and
`int_sqrt()` (integer square root).

I used only OSS tools. The core is Why3, which sends claims to prove
(*goals*) to automated tools (Alt-Ergo, Z3, and CVC5) and to the
interactive prover Rocq (née Coq). I chose Why3 partly because it has
front ends for both of the kernel's languages: Frama-C's WP plugin for
C, and Creusot for Rust. The AI was Claude Code with Opus 5.5.

I deliberately limited my role: I reviewed the specifications and gave
general direction on process, but wrote no proofs.

### Step 1: Install tools

AI helped me install the tools.
Newer versions of Alt-Ergo aren't OSS, so we used an older one that is.

Some parts were stale. WP ships Rocq definitions of C's bit operations
(e.g., `&`, `|`, and `<<`), but they no longer built with current Rocq or
matched WP's own changes. Claude Code repaired them: of 88 lemmas needing
proofs, a deterministic script it wrote proved 73, and it wrote the other
15 itself. We also found that WP reports a Rocq proof that ends in
`Admitted` (i.e., "trust me") as *proved*, and that the runtime checking
tool E-ACSL assumed an x86 machine (we were on ARM).

I verified the tools by re-proving `memchr()`. A proof already existed,
but for slightly changed code; ours is for the unchanged kernel code.

**Lesson:** the tools work but some aren't fully mature. AI can help
mature them.

### Step 2: Have AI draft the specification

A proof only shows that code matches its specification; a wrong
specification gets proved just as happily. So the specification is where
human judgment matters most.

Writing specifications is hard work, and the AI sped things
up. Claude Code drafted readable specs in ACSL (Frama-C's specification
language for C), reviewed its own drafts, and flagged decisions for me.
It also *tested* the specifications by running the real kernel code on
millions of inputs and checking each clause, and planted bugs to make
sure those tests could fail. I reviewed and approved the result.

**Lesson:** for existing code, the human role shifts from *writing*
specifications to *reviewing* them. That's still real work, but it's easier.

### Step 3: Use automated tools by themselves

With only the specifications, the automated tools proved 51 of 71 goals
for `hex2bin()`/`hex_to_bin()`, and 19 of 22 for `int_sqrt()`.
That's impressive, but "almost proved" isn't proved.

### Step 4: Have AI write hints

Loops usually need help: tools can't easily reason about "every
iteration" without a *loop invariant*, a useful fact that's true every time
around the loop. Writing them is a hard skill for humans to master.

Claude Code wrote loop invariants, and the totals jumped to 90 of 92 and
28 of 32. (The goal counts grew because each hint is itself a claim that
must be proved.)

### Step 5: The hard part, and a detour

The remaining goals involved bit manipulation and nonlinear arithmetic,
which many automated tools find hard. WP doesn't give
the automated tools C's bit operations directly, so they can't even
confirm simple statements like
`(hi << 4) | lo` equals `hi * 16 + lo` when `lo` is 0..15.
A prior research project
(VerKer, from ISP RAS) had to *change the kernel code* to avoid
that expression.

Claude Code first tried interactive Rocq proofs. That worked for one
goal, then bogged down: a brute-force proof of another took over a
minute per attempt and kept failing. It then proposed proving a general
helper fact first.

I agreed, and suggested breaking the problem into smaller pieces more
generally. That worked far better. It added small, readable assertions
inside the loop, each a short step from the previous one, plus a few
general lemmas. The automated tools then proved nearly everything.

What remained were five small, pure facts, such as the `(hi << 4) | lo`
fact. Claude Code proved them in Rocq, mostly by having Rocq compute
every case (256 for that fact).

The final result: **every goal was proved, with no human-written proofs:
97 of 97 and 50 of 50 goals**, all machine-checked, with the kernel code
*unchanged*.

The proofs found no kernel bugs; these functions meet their
specifications. When code doesn't, the proof fails, as a bug we planted
in `memchr()` demonstrated.

**Lesson:** maximize use of the automated tools, adding hints to help
them, and use an interactive prover only when necessary. The AI's
biggest contribution wasn't interactive proofs; it was writing the
invariants, assertions, and lemmas that let the fast, deterministic
tools do nearly all the work.

### Step 6: Make it repeatable

A proof you can't rerun isn't worth as much: others need to check your
claim, and programs change. So we added a single command that
re-verifies everything. It took about 35 minutes on a modest 2-CPU
virtual machine, with no human involvement.

## Can you trust an AI-written proof?

AIs are fallible, but that's okay. Deterministic tools verify everything
the AI did, and they don't care how confident the AI sounds.

An AI could try to "cheat", e.g., by quietly assuming what it should
prove, adding preconditions, or changing the code. Automated checks
prevent that. Scripts confirm the code is byte-for-byte the kernel's and
that proof files have no axioms, admitted claims, or preconditions
beyond the reviewed specification. Every Rocq proof must depend only on
a known list of basic axioms. WP's "smoke tests" check that no
precondition is contradictory, since you can prove anything from a
contradiction.

What you *do* have to trust is the usual list for formal methods: the
specification, the tools themselves, the hardware (cosmic rays flip
bits!), and some stated assumptions (e.g., 64-bit `long` and the trusted
specification of a compiler built-in).

## Caveats

This was a small experiment: a few small functions, chosen partly because
they seemed tractable. It shows this can be done, not how often it works.
It took about 2.5 hours of wall-clock time, much of it waiting on proof
runs, plus about 1.5 hours the evening before to repair WP's Rocq
definitions (Step 1), not counting tool installation.

More fundamentally, these tools prove *sequential* code. That's a serious
limitation for a kernel, which is full of concurrency. Proving concurrent
code at scale is largely still a research problem; even seL4 is verified
only in single-core configurations. Real kernel code also has other
complications these functions avoid, e.g., inline assembly.

Still, proving sequential parts is *useful*. Many programs, including Linux,
have a lot of
sequential logic between the points where concurrency matters, and many
serious bugs and vulnerabilities live there. A proof ensures *whole
classes* of defects don't exist for *all* inputs; e.g., it can show that
C or unsafe Rust code is memory safe.

## So what?

For decades, formal proof meant "only if it justifies a lot of expert
time". These experiments suggest that, at least in some cases, AI can do
the proving while humans review specifications the AI helps write.
I've posted my [experimental results](https://github.com/david-a-wheeler/kernel-formal).

I think AI makes formal methods worth a fresh look, and that maturing
the tools may be worth the investment. It's not *easy*,
but there's been a shift in what's economically practical.
I'd like to see how far this goes.

I work at the [OpenSSF](https://openssf.org/) on improving OSS security.
See our [courses](https://openssf.org/training/) and
[guides](https://openssf.org/resources/guides/)!
