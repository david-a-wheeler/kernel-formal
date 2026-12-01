# Can AI Make Formal Methods Practical? A Small Experiment on the Linux Kernel

Can AI make it economically practical to *prove* that programs are correct?
I've done some small experiments that suggest that it can.
Here's the background.

AI systems have recently become remarkably good at math proofs.
Google DeepMind's AlphaProof and AlphaGeometry 2 reached
[silver-medal standard at the 2024 International Mathematical Olympiad](https://deepmind.google/discover/blog/ai-solves-imo-problems-at-silver-medal-level/),
and a year later Gemini
[officially achieved gold-medal standard](https://deepmind.google/blog/advanced-version-of-gemini-with-deep-think-officially-achieves-gold-medal-standard-at-the-international-mathematical-olympiad/).
That made me wonder: can AI also prove claims about *programs*, without
requiring humans to create the proofs?

I recently ran some small experiments to find out.
if today's open source tools could
*completely* prove that some real Linux kernel functions
are correct, without asking a human to create any proofs.
For the functions I tried, the answer was **yes**.
I only tried a small sample, and the tools are rough
in places.

Still, I think it suggests something important: AI may move
formal methods from "humans must write the hard proofs" to "humans review
the specification, and AI with tools does the proving".
This would make it *economically practical* to prove that programs are correct.

Here's what I did, what worked, what turned out to be unnecessary, and what
I learned along the way.

## What "proving" means here

Today we show that software works by testing it.
As Edsger Dijkstra said in the 1970
[*Notes on Structured Programming*](https://www.cs.utexas.edu/users/EWD/ewd02xx/EWD249.PDF),
"Program testing can be used to show the presence of bugs, but never to
show their absence!" A test only checks the inputs you used.

In *formal methods* you at least write a
*specification*, unambiguously stating what the code must do.
You could stop there, but the real power comes from using
formal methods to mathematically prove that the program (or a model of it)
meets the specification for *every* possible input.
That is, that the program always produces correct results,
never triggers undefined behavior, and always terminates.

Formal methods aren't new; they go back to the late 1960s.
There are even some successes, such as the
[seL4 operating system kernel](https://sel4.systems/).
The problem has always been its astronomical cost.
Developing the original seL4 kernel took 2.2 person-years and
its proofs took
[about 20 person-years](https://sel4.systems/Research/pdfs/comprehensive-formal-verification-os-microkernel.pdf),
all for about
[9,300 lines of code](https://www.sigops.org/s/conferences/sosp/2009/papers/klein-sosp09.pdf).
The Linux kernel has *millions* of lines of code.

???

Automated tools (e.g.,
SMT solvers) can prove many claims, but not all, and for the rest a human
expert must write hints or full proofs, sometimes in an *interactive proof
assistant* such as Rocq (formerly Coq). That expertise is rare and slow.
That's a big reason formal methods aren't used more widely.

## Program proofs aren't like math proofs

Proofs about programs differ from mathematical proofs in ways that matter
here. A math proof is meant to be read: people check it, learn from it,
and build on it. A program proof's purpose is narrower: to make sure *this
specific program* meets its specification. Nobody expects humans to read
every line of it. A machine checks it, and humans review the specification,
i.e., *what* was proved.

That doesn't eliminate risk. The specification might be wrong, the tools
might have bugs, and hardware can still fail (cosmic rays do flip bits).
But it removes whole classes of mistakes for all inputs, which is
extraordinarily helpful for reducing risk.

Programs also change, and every change can invalidate a proof. So a
practical approach must make re-proving cheap, not just proving possible
once. If AI plus automated tools can do the proving, proofs can keep up
with the code.

## The experiment

I picked small functions from Linux 7.3.7: `hex_to_bin()` and `hex2bin()`
(convert hexadecimal text to bytes) and `int_sqrt()` (integer square
root), plus `memchr()` as a warm-up. I used only open source software
(OSS) tools. The core is Why3, a platform that sends claims to prove
(called *goals*) to automated solvers (here Alt-Ergo, Z3, and CVC5) and to
Rocq. I chose it partly because it has front ends for both of the kernel's
languages: Frama-C's WP plugin for C, and Creusot for Rust. Since these
functions are C, I used Frama-C/WP, which turns C code plus a specification
into goals for Why3. The AI was Claude Code. The functions were
copied into separate files for proving, and a script mechanically checks
that the code is byte-for-byte what's in the kernel.

I deliberately limited my own role. I reviewed the specifications and gave
direction on process (e.g., "log the effort", "prefer automated tools").
I wrote no proofs, and gave essentially no proof guidance.

## Step 1: Fix the tools first

Before proving anything, we had to get the tools installed and working.
I discovered some parts
were stale. WP ships Rocq definitions of C's bit operations (e.g., `&`,
`|`, and `<<`), which you need to prove claims about them in Rocq, but
they no longer built with current Rocq and hadn't kept up with WP's own
changes. Claude Code repaired them: 88 lemmas needed proofs,
73 of which were proved by a deterministic script it wrote, and the rest by
hand. We also found that WP reports a Rocq proof that ends in `Admitted`
(i.e., "trust me") as *proved*, that the runtime checking tool E-ACSL
assumed an x86 machine (we were on ARM), and that newer versions of
Alt-Ergo aren't OSS, so we used an older version that is.

**Lesson:** the tools work, but they aren't mature, and AI can help mature
them. None of these repairs have been reviewed upstream yet, but they show
it's practical to have an AI develop workarounds so tools can be used.

## Step 2: Let the AI draft and critique the specification

A proof only shows that code matches its specification. A wrong
specification gets proved just as happily. So the specification is where
human judgment matters most.

Writing specifications is also hard work, and here the AI helped a lot.
Claude Code drafted them in ACSL (Frama-C's specification language),
wrote them to be readable by people new to formal methods, and then
critiqued its own drafts before I saw them, flagging decisions for me to
make (e.g., "should we allow the input and output buffers to overlap?").
Before proving anything, it also *tested* the specifications by running
the real kernel code on millions of inputs and checking each clause, and
planted bugs to make sure those tests could fail. I reviewed the result
and approved it without changes.

**Lesson:** the human role shifts from *writing* specifications to
*reviewing* them. That's still real work, and it's the work that gives a
proof its meaning, but it's much easier.

## Step 3: How far do automated tools get alone?

With only the specifications, the automated tools proved 51 of 71 goals
for `hex2bin()`/`hex_to_bin()`, and 19 of 22 for `int_sqrt()`. That's good
but not done, and "almost proved" isn't proved. Historically, closing that
gap is the expensive human part.

## Step 4: AI writes the hints

Loops are where automated tools usually need help. A tool can't easily
reason about "every iteration" unless someone states a *loop invariant*: a
fact that's true every time around the loop. Claude Code wrote them, and
the totals jumped to 90 of 92 and 28 of 32 goals. (The number of goals
grows because each hint is itself a claim that must be proved. The tools
don't take hints on faith.)

## Step 5: The hard part, and a detour

The last few goals involved bit manipulation and nonlinear arithmetic,
which automated tools find hard. Here's an example: WP doesn't give
solvers C's bit operations directly; it describes them with a few axioms,
so a solver can't even show that `(hi << 4) | lo` equals `hi * 16 + lo`
for small values. A prior research project (VerKer, from ISP RAS) had to
*change the kernel code* to avoid exactly that expression.

Claude Code's first instinct was to write interactive Rocq proofs for the
remaining goals. That worked for one goal, then bogged down: a brute-force
proof of another took over a minute per attempt and kept failing. It then
proposed proving a general helper fact first; I suggested going further
and breaking the problem into small pieces generally. That worked far
better. It added small, readable assertions inside the loop, each a short
step from the previous one, plus a few lemmas stating general facts. The
automated tools could then prove nearly everything themselves.

What remained were five small, pure facts (e.g., the `(hi << 4) | lo`
fact above). Claude Code proved those in Rocq, mostly by having Rocq
compute every case (for that fact, there are only 256).

The final result: **97 of 97 and
50 of 50 goals proved**, all machine-checked, with the kernel code
unchanged. That includes the original `(hi << 4) | lo` code that VerKer had
to rewrite.

**Lesson:** the AI's biggest contribution wasn't writing interactive
proofs. It was writing the invariants, assertions, and lemmas that let the
fast, automated tools do the work. Interactive proof was needed only at
the edges. I think that's good news: it means AI makes the cheap,
deterministic tools go much further.

## Step 6: Make it repeatable (and don't overreact)

A proof you can't rerun isn't worth much.
Others need to verify that your claim is true, and
programs change.
So we added a single command that clones the repository and reruns
everything from scratch. (We also kept some helper lemmas the final proof
no longer needs, since they may help re-prove the code after it changes.) That check
promptly found several hidden dependencies, e.g., a configuration file with
absolute paths into the original directory, and a tool that splits
option values at commas (our temporary directory names start with a comma;
it ended well for nobody).

The rerun also flagged one goal that took 28.4 seconds against a 30 second
timeout. Claude Code promptly wrote another Rocq proof to make it faster. I
asked whether that was really necessary, since raising a timeout takes far
less effort than writing a proof. It wasn't even that: when the solvers
time out on that goal, WP's built-in tactics prove it in 0.06 seconds. The
unneeded proof is now in an archive.

**Lesson:** try the cheap fix first. Check for an existing automated
fallback, then a longer timeout, then hints the automated tools can use,
and only then an interactive proof.

## Can you trust an AI-written proof?

You don't have to. That's the beauty of this approach. Every invariant,
assertion, lemma, and Rocq proof the AI wrote is checked by deterministic
tools; if any is wrong, the proof simply fails. The proof checker doesn't
care how confident the AI sounds. We also closed the loopholes we found:
the deterministic
scripts reject `Admitted` proofs, axioms (unproved assumptions), and
similar escape hatches, and they check that the proved code is the
kernel's.

What you *do* have to trust is the usual list for formal methods: the
specification, the tools themselves, and some stated assumptions (e.g.,
64-bit `long`, that the CPU works correctly,
and the trusted specification of a compiler built-in).

## Caveats

This was a small experiment: three small functions, chosen partly because
they seemed tractable. It shows this can be done, not how often it works.
I didn't compare against a human expert's time, though by my measure
(human time) zero hours of proof writing is hard to beat. The whole run
took about 2.5 hours of wall-clock time, much of it waiting on proof runs.

More fundamentally, these tools prove *sequential* code. That's a serious
limitation for a kernel, which is full of concurrency: multiple CPUs,
interrupts, locks, and lock-free tricks. Proving concurrent code is much
harder, and largely still a research problem; even the famously verified
seL4 kernel is verified only in single-core configurations. Real kernel
code also has other complications these functions avoid, e.g., inline
assembly and memory tricks the tools model poorly.

Still, proving the sequential parts is useful. In many cases, kernel code
is sequential logic between the points where concurrency matters, and
many serious bugs and vulnerabilities live in sequential logic: buffer overflows,
out-of-bounds reads, integer overflows, and plain wrong results. A proof
eliminates those *whole classes* of problems in the code it covers, for
all inputs. Isolating concurrency behind a small set of carefully checked
primitives (e.g., locks) and proving the rest would still improve
reliability and reduce vulnerabilities.

## So what?

For a long time the answer to "should we formally prove this?" has been
"only if it's critical enough to justify expensive experts". These
experiments suggest that, at least in some cases, AI can do the proving
while humans review specifications that the AI also helps draft and
critique. The tools need maturing, and AI can help with that too. I think
that makes formal methods worth a fresh look, and that
maturing the tools may be worth
the investment. I'd like to see how far this goes.

*Note: Claude Code helped me draft this article, as well as doing the work
it describes. The conclusions, and any errors, are mine.*
