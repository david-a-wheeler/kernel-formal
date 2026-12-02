# Can AI Make Formal Methods Practical? A Small Experiment on the Linux Kernel

AI systems have recently become remarkably good at math proofs.
That made me wonder: can AI economically prove claims about *programs*?

I've just completed some small experiments that suggest that
the answer is **yes, at least sometimes**.
They suggest AI *can* use today's
open source software (OSS) formal methods tools to economically prove
claims about real-world programs.
Most important, AI can manage this *without*
requiring humans to create the proofs.

First, a caveat: my small experiments were very limited.
I only tried a few small functions from the Linux kernel, and
I *only* focused on sequential program correctness.
My experiments also showed that the tools I used are rough in some places.
Still, I think these initial results suggest something important: AI may have
moved formal methods from *uneconomical* to *practical* in more situations.

Here I'll first explain what I mean by proving, and how proofs about
programs differ from math proofs.
Then I'll discuss what I did in my experiment,
including what worked, what turned out to be
unnecessary, and what I learned along the way.

## What "proving" means here

First, context. Today we show that software works by testing it,
but a test *only* checks the specific inputs used.
As Edsger Dijkstra said in
[*Notes on Structured Programming* (page 7)](https://www.cs.utexas.edu/users/EWD/ewd02xx/EWD249.PDF),
"Program testing can be used to show the presence of bugs, but never to
show their absence!"

In *formal methods* you write a
*specification*, unambiguously stating what the code must do.
You could stop there, but their true power is using the specifications
to mathematically prove that the program (or a model of it)
meets the specification for *every* possible input.
This could show that the program *always* produces correct results,
*never* triggers undefined behavior, and *always* terminates when it should.

Formal methods aren't new; they go back to the late 1960s.
There are even some successes, such as the
[seL4 operating system kernel](https://sel4.systems/).
The problem has always been their astronomical cost.
Developing the original seL4 kernel took 2.2 person-years and
its proofs took
[about 20 person-years](https://sel4.systems/Research/pdfs/comprehensive-formal-verification-os-microkernel.pdf),
all for about
[9,300 lines of code](https://www.sigops.org/s/conferences/sosp/2009/papers/klein-sosp09.pdf).
The Linux kernel has *tens of millions* of lines of code.

Historically the solution has been to try to create deterministic
automated tools (such as "SMT solvers") that can prove claims.
These automated tools help, but often they can't prove all the claims.
For the rest, typically a human
expert must write hints or full proofs, sometimes in an *interactive proof
assistant* such as Rocq (formerly named Coq). That expertise is rare, slow,
and expensive.
That's a big reason formal methods aren't used more widely.

## Program proofs aren't like math proofs

Proofs about programs differ from traditional mathematical proofs.
Most math proofs are meant to be read.
Few expect humans to read the detailed proof about a program; we only
need to ensure it's verified by some deterministic program.

Proofs don't eliminate all risk. The specification might be wrong, the tools
might have bugs, and hardware can still fail (cosmic rays flip bits!).
But proofs remove whole classes of defects, which vastly reduces risk.

Programs change, and every change can invalidate a proof. So a
practical approach must make re-proving cheap. If AI plus automated
tools can do the proving, proofs can keep up with the code.

## The experiment

I installed and used the tools
to try to prove two small functions from Linux 7.3.7:
`hex_to_bin()` and `hex2bin()` (convert hexadecimal text to bytes) and
`int_sqrt()` (integer square root).

I intentionally used only open source software
(OSS) tools. The core is Why3, a platform that sends claims to prove
(called *goals*) to automated solvers (such as Alt-Ergo, Z3, and CVC5) and to
an interactive prover (Rocq).
I chose Why3 partly because it has front ends for both of the Linux kernel's
languages: Frama-C's WP plugin for C, and Creusot for Rust. Since these
functions are C, I used Frama-C/WP, which turns C code plus a specification
into goals for Why3. The AI was Claude Code with Opus 5.5. The functions were
copied into separate files for proving, and a script mechanically checked
that the code is byte-for-byte what's in the kernel.

I deliberately limited my own role. I reviewed the specifications and gave
direction on process (e.g., "log the effort", "prefer automated tools").
I wrote no proofs, and gave essentially no proof guidance.

Here are the specific steps I took.

### Step 1: Fix the tools first

Before proving anything, we had to get the tools installed and working.
Newer versions of Alt-Ergo aren't OSS, so we used an older version that is.

I discovered some parts
were stale. WP ships Rocq definitions of C's bit operations (e.g., `&`,
`|`, and `<<`), which you need to prove claims about them in Rocq, but
they no longer built with current Rocq and hadn't kept up with WP's own
changes. Claude Code repaired them: 88 lemmas needed proofs,
73 of which were proved by a deterministic script it wrote, and Claude
Code wrote the other 15 individually. We also found that WP reports a Rocq proof that ends in `Admitted`
(i.e., "trust me") as *proved*, and that the runtime checking tool E-ACSL
assumed an x86 machine (we were on ARM).

I verified that the tools work by re-proving the function
`memchr()`. A proof of it was already public, but for slightly changed
code; ours is for the kernel's code unchanged.

**Lesson:** the tools work, but they aren't necessarily
mature, and AI can help mature
them. None of these repairs have been reviewed upstream yet, but they show
it's practical to have an AI develop workarounds so tools can be used.

### Step 2: Let the AI draft and critique the specification

A proof only shows that code matches its specification. A wrong
specification gets proved just as happily. So the specification is where
human judgment matters most.

Writing specifications is also hard work, and here the AI greatly sped things.
I had
Claude Code craft specs in ACSL (Frama-C's specification language for C),
emphasizing readability, and had it review its own drafts.
I asked it to flag decisions for me to make, speeding specification development.
Before proving anything, it also *tested* the specifications by running
the real kernel code on millions of inputs and checking each clause, and
planted bugs to make sure those tests could fail. I reviewed the result
and approved it.

**Lesson:** the human role in formal methods for existing code
shifts from *writing* specifications to
*reviewing* them. That's still real work, and it's the work that gives a
proof its meaning, but it's much easier.

### Step 3: How far do automated tools get alone?

With only the specifications, the automated tools proved 51 of 71 goals
for `hex2bin()`/`hex_to_bin()`, and 19 of 22 for `int_sqrt()`.

That's the impressive result of decades of effort to automate proofs.
However, "almost proved" isn't proved.
Historically, closing this gap is the expensive human part.

### Step 4: AI writes the hints

Loops are where automated tools usually need help. Most tools can't easily
reason about "every iteration" unless someone states a *loop invariant*: a
fact that's true every time around the loop.
Humans can learn over time to write loop invariants, but this art
can take a long time to learn.

Claude Code wrote loop invariants, and
the totals jumped to 90 of 92 and 28 of 32 goals.
The number of goals grows because each hint is itself a claim that must
be proved. The tools don't take hints on faith!
No human wrote these.

### Step 5: The hard part, and a detour

The last few goals involved bit manipulation and nonlinear arithmetic.
Many automated tools find these difficult to do.
Here's an example: WP doesn't give
solvers C's bit operations directly; it describes them with a few axioms.
As a result,
a solver can't even show that `(hi << 4) | lo` equals `hi * 16 + lo`
for small values, a fact already known by any developer who does
bit manipulation.
A prior research project (VerKer, from ISP RAS) had to
*change the kernel code* to avoid exactly that expression.

Claude Code's first instinct was to write interactive Rocq proofs for the
remaining goals. That worked for one goal, but then got bogged down.
A brute-force
proof of another took over a minute per attempt and kept failing. It then
proposed proving a general helper fact first.

I suggested going further
and breaking the problem into small pieces generally. That worked far
better. It added small, readable assertions inside the loop, each a short
step from the previous one, plus a few lemmas stating general facts. The
automated tools could then prove nearly everything themselves.
This means that the human did suggest some general approaches, but the
human did *not* give any specific proof construct.

What remained were five small, pure facts (e.g., the `(hi << 4) | lo`
fact above). Claude Code proved those in Rocq, mostly by having Rocq
compute every case (for that fact, there are only 256 cases).

The final result: **every goal was proved, with no human-written proofs:
97 of 97 and 50 of 50 goals**, all machine-checked, with the kernel code
unchanged. That includes the original `(hi << 4) | lo` code that VerKer had
to rewrite.
A human did *not* need to create *any* proof.

The proofs found no kernel bugs: these functions do what their
specifications say. That's the expected outcome for small, long-used
functions, but it wasn't a foregone conclusion. When a function doesn't
meet its specification, the proof fails: a bug we planted in `memchr()`
left 3 of its 27 goals unproved, and the specification tests caught every
bug we planted in the other two functions.

**Lesson:** AI *can* create proofs using more sophisticated
interactive provers.  However, the AI's biggest contribution in this
case wasn't writing interactive proofs. It was writing the invariants,
assertions, and lemmas that let the fast, automated, and deterministic
tools do most of the work.
Interactive proof was needed only at the edges. I think that's good
news: it means AI makes the cheap, deterministic tools go *much* further.

### Step 6: Make it repeatable (and don't overreact)

A proof you can't rerun isn't worth as much.
Others need to verify that your claim is true, and
programs change.
So we added a single command that clones the repository and reruns
everything from scratch. We also kept some helper lemmas the final proof
no longer needs, since they may help re-prove the code after it changes.
This helps detect problems in re-verification.
The full rerun takes about 35 minutes on a modest 2-CPU virtual machine,
with no human involvement.

The rerun flagged that one goal took 28.4 seconds against our 30 second
timeout. Claude Code promptly wrote another Rocq proof to make it faster. I
asked whether that was really necessary, since raising a timeout takes far
less effort than writing a proof. It wasn't even that: when the solvers
time out on that goal, WP's built-in tactics prove it in 0.06 seconds. The
unneeded proof is now in an archive.

**Lesson:** try the cheap fix first. Check for an existing automated
fallback, then a longer timeout, then hints the automated tools can use.
Only have the AI use an interactive prover when necessary.

## Can you trust an AI-written proof?

You don't have to trust an AI-written proof;
that's the beauty of this approach. Everything the AI did was
checked by deterministic tools. If anything was wrong, the deterministic
programs reported failures, which the AI could then try to address.
The proof checker doesn't care how confident the AI sounds.

An AI could still try to "cheat", e.g., by quietly assuming what it
should prove, adding preconditions, or changing the code. So automated
checks reject that. A script confirms the code is byte-for-byte the
kernel's. The proof files may not contain axioms, admitted claims, or
preconditions beyond the reviewed specification. Every Rocq proof must
depend only on a known list of basic axioms (we found that WP accepts an
unfinished Rocq proof as proved, so this check matters). And WP's "smoke
tests" check that no precondition is contradictory, since you can prove
anything from a contradiction.

What you *do* have to trust is the usual list for formal methods: the
specification, the tools themselves, and some stated assumptions (e.g.,
64-bit `long`, that the CPU works correctly,
and the trusted specification of a compiler built-in).

## Caveats

This was a small experiment: a few small functions, chosen partly because
they seemed tractable. It shows this can be done, not how often it works.
It took about 2.5 hours of wall-clock time, much of it waiting on proof runs.
That doesn't include the one-time tool work in Step 1: repairing WP's Rocq
definitions took about another 1.5 hours the evening before (not counting
installing the tools).
It took *0* human time to write the proofs; a human reviewed
the specifications and provided abstract recommendations.

More fundamentally, these tools prove *sequential* code. That's a serious
limitation for a kernel, which is full of concurrency.
Proving concurrent code is much
harder; at scale it's largely still a research problem.
Even the famously verified
seL4 kernel is verified only in single-core configurations. Real kernel
code also has other complications these functions avoid, e.g., inline assembly.

However, proving sequential parts is *useful*. Kernel code includes a lot of
sequential logic between the points where concurrency matters, and
many serious bugs and vulnerabilities live in sequential logic.
A proof eliminates *whole classes* of problems in the code it covers, for
all inputs.

## So what?

For a long time the answer to "should we formally prove this?" has been
"only if it's critical enough to justify a lot of time from
expensive experts". These
experiments suggest that, at least in some cases, AI can do the proving
while humans review specifications that the AI also helps draft and
critique. The tools need maturing, and AI can help with that too.

I think this makes formal methods worth a fresh look, and that
maturing the tools may be worth
the investment.
I'm not saying it's *easy* or could prove *anything*, but I think
there's been a fundamental shift in what is economically practical.
I'd like to see how far this goes.

Everything is public: the code, specifications, proofs, scripts, and a
detailed lab notebook of every step (including the dead ends) are at
<https://github.com/david-a-wheeler/kernel-formal>. You can rerun it all yourself.

*Note: Claude Code helped me draft this article, as well as doing the work
it describes. The conclusions, and any errors, are mine.*
