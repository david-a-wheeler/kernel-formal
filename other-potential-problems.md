# Other potential problems in Frama-C/WP (and Why3)

This collects the problems and pitfalls we've found in Frama-C's WP
plugin and the tools around it (Why3, provers, Rocq), beyond the three
drafted upstream issues. Some are bugs, some documented limitations,
some usability traps, and some may turn out to be our mistakes. I want
them in one place for two reasons: so our Linux kernel proofs can avoid
or guard against them, and so we can decide what to report upstream
(and with what fix).

Versions: Frama-C 33.0 (what experiments A to C used), 34.0~beta (what
we use since 2026-12-09, plus our `void *` patch), and `master`
438c6df4c2 (2026-12-04; 34.0~beta's theories and `coqwp` are identical
to it). Why3 1.8.2, Alt-Ergo 2.4.3-free, Z3 4.13.3, CVC5 1.3.2, Coq
8.20.1. Status is as of 2026-12-09. Re-test before relying on any entry
or reporting it: check `master` first (we drafted two reports of bugs
that `master` had already fixed).

Details and test files for the Bytes-model entries are in
[`bytes-model/hunt/README.md`](bytes-model/hunt/README.md); the lab
notebook has the history.

## Summary

Status: **bug** = WP can prove false goals or report false success;
**limit** = documented limitation; **trap** = behavior that can mislead
you; **incomplete** = true goals not proved (costs effort, not
soundness). "Upstream" says whether we've drafted a report, and "Us"
what our kernel work does about it now.

| # | Problem | Kind | 34.0~beta / `master` | Upstream | Us |
|---|---|---|---|---|---|
| S1 | Bytes: `void *` and function pointer arithmetic use the wrong size | bug | present | issue 3 drafted, with MR | patched locally |
| S2 | Float codec axioms are inconsistent | bug | present | candidate | avoid floats in Bytes |
| S3 | Bit-fields: error, then WP keeps going and proves false goals | bug | present | candidate | none yet (see T1) |
| S4 | Unions in Hoare-routed variables treated as separate fields | limit | present | feature request candidate | none yet: add `unsupported:union=abort` |
| S5 | Entry `framed` hypothesis covers integers, not just pointers | bug | present | candidate | rarely matters |
| S6 | 75 Bytes library lemmas have no recorded proof | potential | present | candidate (question) | none |
| S7 | `Admitted` Rocq proofs count as proved | bug (Why3) | present | issue 2 drafted | `check-assumptions.sh` |
| S8 | `Cbits`' 119 axioms aren't checked; Rocq realizations stale | bug | present | issue 1 drafted | our realization proves them |
| S9 | 33.0: `memcpy` definition contradicts its lemmas | bug | fixed | no (fixed) | we use 34 |
| S10 | 33.0: string literals assumed all zero without `-wp-literals` | bug | fixed | no (fixed) | we use 34 |
| S11 | `-wp-weak-int-model` | limit ("possibly unsound") | present | no | don't use |
| S12 | Bytes `memcpy` copies the wrong bytes when the source offset isn't 0 | bug | present | in someone else's catalog | none yet |
| T1 | Exit status 1, but summary and JSON say the goals passed | trap | present | part of S3 | `prove.sh` stops, silently |
| T2 | An unknown `-wp-warn-key` is only a warning; 33's `union` key is unknown in 34 | trap | present | candidate | use the 34 key |
| T3 | WP 34 renamed the Rocq goal; old proofs ignored with a vague warning | trap | present | candidate (doc) | renamed ours |
| T4 | Option values are split at commas | trap | present | candidate | avoid commas in paths |
| T5 | Empty "Failure:" message for ACSL type errors on `void *` | trap | not rechecked | maybe | none |
| T6 | `frama-c -version` can't show a local patch | trap (ours) | n/a | no | to do |
| T7 | Why3 doesn't recognize `alt-ergo-free`'s or CVC5 1.3.2's version | trap (Why3) | present | Why3 candidate | `install.sh` works around |
| T8 | Manual says Bytes assumes little-endian; it doesn't | doc | present | candidate | none needed |
| T9 | Breaking WP 34 changes aren't in the Changelog | doc | present | candidate | noted here |
| I1 | Bytes: partly overwritten pointers, pointer tagging, some 64-bit reads | incomplete | present (33.0 tested) | maybe | avoid or assert |
| I2 | Bytes: lemmas get no "each cell holds a byte" hypothesis | incomplete | present (33.0 tested) | maybe | state lemmas on values |
| I3 | Typed: function pointer casts rejected | incomplete | fixed by S1's patch | in issue 3 | patched |
| I4 | No bit-vector encoding of C integers | incomplete | present | maybe | Rocq for bit facts |
| P1 | Per-behavior `assigns` goals duplicate the function's | performance | present (34 only) | maybe | none needed |

## Soundness: WP can prove false goals

### S1. `void *` and function pointer arithmetic (Bytes)

With a gcc machdep, Bytes steps a `void *` by 4 bytes and a function
pointer by 8 (GNU C: 1 and 1), and also gives every function 8 bytes
and computes Typed's `\block_length` of a `void *` with the wrong
size. Cause: `Ctypes.object_of` maps `void` to `int` and functions to
pointers. Fully written up, with a fix, a regression test, and a merge
request branch, in
[`frama-c-issue-3-bytes-void-arith.md`](frama-c-issue-3-bytes-void-arith.md).

- **Kernel:** high; `void *` arithmetic is everywhere (e.g.,
  `include/linux/ihex.h`).
- **Us:** our installed Frama-C has the patch (`install.sh` applies
  it). On a stock build, prove a copy with `char *` instead.

### S2. The float codec axioms are inconsistent (Bytes)

`MemBytes.CODEC_FLOAT` gives provers, for `float`:

```
encode_decode_float32: forall i:int. float32_to_int (int_to_float32 i) = i
encode_bounds_float32: forall f. is_uint32 (float32_to_int f)
```

(and the same for `double` with 64 bits). The first holds for every
integer, but the second bounds every encoding; take `i = 2^32`. So any
goal that loads or stores a `float` through Bytes memory is provable.
`bytes-model/hunt/float-axioms.sh` replays a 5-line Rocq proof that,
after `*p = 1.0f`, the bits are 5. SMT solvers didn't find the
contradiction alone in 30 s (it needs the instance `2^32`), so in
practice it shows up only with Rocq or luck.

- **Fix:** guard `encode_decode` with `is_uint32 i` (`is_uint64 i`).
  I believe that's consistent but haven't proved it.
- **Kernel:** low; little floating point (and the kernel avoids FP in
  most contexts).
- **Upstream:** a good, small report; not drafted.

### S3. Bit-fields: an error, but WP carries on (Bytes)

`MemBytes.field_offset` calls `Wp_parameters.error "Bitfields not
allowed in Bytes model"`, which logs and *returns*, so WP continues
with byte offsets truncated from bit offsets; each bit-field store
becomes a whole-word write that clobbers its neighbors.
`bytes-model/hunt/bitfield.c`: WP proves `p->c != 7` right after
`p->c = 7`. Frama-C exits with status 1, but the summary says
"Proved" and the JSON report marks the false goals passed (T1).

- **Fix:** `Wp_parameters.abort` instead of `error` (small), or model a
  bit-field store as a read-modify-write of its bytes (real support).
- **Kernel:** high; bit-fields are common in kernel structs. Until
  there's support, code with bit-fields needs Typed (if it fits) or
  can't be proved with Bytes.
- **Upstream:** a good report with a one-line fix.

### S4. Unions in variables routed to Hoare (documented)

`-wp-model Bytes` means Bytes+Hoare: variables whose address is never
taken go to the Hoare model, which treats union members as separate
variables. After `x.i = 0x01020304; x.c[0] = 9;`, WP proves
`x.i == 0x01020304` (`bytes-model/hunt/union.c`), for locals and
globals. WP warns "Accessing union fields with Hoare model might be
unsound" (warning category `union` in 33.0, `unsupported:union` in
34.0), the manual says so, and the goals still count as proved.
`-wp-model Bytes+raw` is right on all of them.

- **Kernel:** high if not guarded; unions are common.
- **Us:** make the warning fatal with `-wp-warn-key
  unsupported:union=abort` (34; see T2), or use `Bytes+raw` (cost not
  yet measured). Not yet in our `prove.sh` scripts.
- **Upstream:** a feature request, not a bug: in the Bytes model, send
  every variable whose type contains a union to memory (`ByAddr`)
  instead of Hoare ("Bytes+raw_if_needed"). WP already classifies
  variables in `Factory.refusage_param`; `Factory.Var` is shared with
  Typed, so it needs a Bytes-specific wrapper. Unions seem to be the
  only way to reinterpret a variable's bytes without taking its
  address, so this would make plain `Bytes` sound here.

### S5. The entry frame covers integers (Bytes)

At function entry WP assumes `framed(mem)`: every 8 bytes in non-local
memory, read as a pointer, point to non-local memory. Typed assumes
this of pointer values only, but Bytes applies it to all bytes, and
`addr_of_int (int_of_addr p) = p`. So WP proves that no `uintptr_t` in
memory equals `(uintptr_t)&x` for a new local or formal `x`
(`bytes-model/hunt/frame.c`). With gcc it can: an earlier call's local
left that address in memory. Comparing integers is well defined, so
this is unsound, but it needs code that compares a stored integer with
a fresh local's address.

- **Kernel:** low.
- **Upstream:** a candidate; the fix (restrict `framed` to bytes
  written as pointers) is probably not small.

### S6. Unproved lemmas in the Bytes library

`membytes_le/proof.json` (and `_be`) records 75 lemmas with no proof,
e.g., all the `*_copy_sep` and `read_init*_write_init*_sep` lemmas,
and WP gives them to provers as axioms. S9 showed one family was
inconsistent with the definitions in 33.0. Most look true. With the
34.0 `memcpy` fix, the `*_copy_sep` lemmas still didn't prove
automatically (I think they need induction over `bwrite_seq`).

- **Upstream:** ask whether they're meant to be proved; a Rocq or
  Why3 proof of them would be a contribution. Worth more checking
  first.

### S7. `Admitted` Rocq proofs count as proved

`-wp-interactive batch` reports a Rocq script ending in `Admitted.` as
a valid proof, even for a false goal. The cause is in Why3: its Coq
driver counts `coqtop` exit status 0 as valid, and Coq exits 0 after
`Admitted.`. Drafted as
[`frama-c-issue-2-admitted.md`](frama-c-issue-2-admitted.md).

- **Us:** every `prove.sh` with Rocq goals runs
  `rocq/tools/check-assumptions.sh` (`Print Assumptions` on each goal).

### S8. WP's bit axioms are unchecked, and the Rocq realizations are stale

`cbits.mlw` has 119 axioms, and nothing upstream checks they're
consistent; the realizations in `share/coqwp/` that would do that don't
build. Drafted, with a recipe, as
[`frama-c-issue-1-coqwp-realizations.md`](frama-c-issue-1-coqwp-realizations.md).

- **Us:** our realization proves all 119 (and `Cint`'s lemmas) for
  34.0~beta / `master`.

### S9. 33.0 only: struct assignment's `memcpy` contradicts its lemmas

33.0's `membytes_le.mlw` builds the target block of `memcpy` from the
*source* block, so its definition and the `*_copy_sep` lemmas
contradict each other (`bytes-model/hunt/why3/check-copy.sh`: Alt-Ergo
and CVC5 prove one byte is both 0 and 1). Fixed by `0f3147205d`
(2026-08-25), in 34.0~beta. Nothing to report; we use 34.

### S10. 33.0 only: string literals all zero by default

33.0 treats a string literal's global array as having no initializer
unless `-wp-literals`, so WP proves `t[0] != 'a'` for `t = "abc"`
(`bytes-model/hunt/lit.c`; Typed too). Fixed by `0918fea8b4`
(2026-10-29), in 34.0~beta.

### S11. `-wp-weak-int-model` is "possibly unsound"

Its documentation says so. Don't use it.

### S12. Bytes `memcpy` copies the wrong bytes at a non-zero source offset

Found by someone else (Harvester57's
[defect catalog](https://github.com/Harvester57/Frama-C-verification),
`docs/DEFECT_CATALOG.md`, entry `bug_membytes_memcpy_length`; see
"Others' reports" below); I confirmed it by reading `master`. In
`membytes_le.mlw` (and `_be`), `memcpy` builds the copied bytes with
`to_seq msrc[psrc.base] psrc.offset size`, but `to_seq a b e` takes an
*end* index `e`, not a length. So it copies bytes `psrc.offset` up to
`size - 1`: the right bytes only when the source offset is 0, and none
at all when the offset is at least `size`. WP uses `memcpy` for struct
and array assignment (`MemLoader.update`), so copying a struct that
isn't at the start of its block (e.g., an array element or a field)
gets the wrong contents in the model. This is in the same function
that `0f3147205d` fixed in 34 (S9), and it's still in `master`.

- **Fix:** `to_seq msrc[psrc.base] psrc.offset (psrc.offset + size)`.
- **Kernel:** high once we prove code with struct assignment; our
  proofs so far don't have any. Not yet tested with a C example.
- **Upstream:** not filed that I could find; their catalog says they
  have a fix. Check before reporting.

## Traps: things that can hide a problem

### T1. Exit status says failure, the report says success

When WP logs an error and continues (S3), Frama-C exits with status 1,
but the "Proved goals" summary and `-wp-report-json` mark goals
passed. A script that reads only the summary or the JSON accepts
false results.

- **Us:** our `prove.sh` scripts run under `set -e`, so they stop on
  the nonzero exit, but silently, before printing WP's output. They
  should print the output and say why they stopped.
- **Upstream:** part of S3; the general point (a run with errors
  shouldn't report goals as proved) may deserve its own mention.

### T2. Unknown warning keys are accepted

`-wp-warn-key union=abort` works on 33.0. On 34 the category is
`unsupported:union`, and the old name gives only "Warning: Unknown
warning key union"; the run continues with exit status 0 and the
union warning isn't fatal. So a guard written for 33.0 silently stops
guarding.

- **Us:** use `unsupported:union=abort` on 34, and check for "Unknown
  warning key" in output.
- **Upstream:** suggest making an unknown key an error (at least with
  `=abort`), or keeping the old name as an alias.

### T3. WP 34 renamed the Rocq goal, orphaning stored proofs

WP 33 named the goal `wp_goal`; WP 34 names it `wp`
(`ExportWhy3.ml`). Why3 matches stored proofs by name, so every stored
Rocq proof was ignored. WP said only "Missing script(s) for prover Coq
8.20.1", then fell back to its tactics, which timed out (our
`int_sqrt` run took 1,700 s instead of 1,400 s). The fix is to rename
the theorem in each session file. (`Theorem wp_goal :` to `Theorem wp
:`.)

- **Upstream:** mention it in the Changelog or migration notes, or have
  WP recognize the old name.

### T4. Option values are split at commas

Frama-C splits option values at commas, so paths containing a comma
break options like `-wp-out` and `-wp-why3-extra-config`, and Frama-C's
own test harness. Our scratch directories start with `,`, so this bit
us. `tools/setup.sh` refuses such paths.

- **Upstream:** documented behavior for list options, but it applies
  to single-path options too; maybe worth a note.

### T5. Empty "Failure:" messages

`\valid`, `\separated`, and `\initialized` on a `void *` are rejected by
ACSL typing with an empty "Failure:" message (seen on 33.0). Not
rechecked on 34.

### T6. A patched Frama-C looks like a stock one

`frama-c -version` says "34.0~beta (Selenium)" with or without our
patch, so `tools/check-tools.sh` can't tell them apart. It could run
`bytes-model/void-arith/repro.c` (`-machdep gcc_x86_64 -wp -wp-model
Bytes -wp-prover none`): stock proves `g`'s false `four` by Qed alone;
patched doesn't. Our own problem, not upstream's.

### T7. Why3 misreads prover versions

`alt-ergo-free` reports `2.4.3-free`, which Why3 1.8.2's version
pattern doesn't match, so it recorded an empty version and used its
Alt-Ergo 2.6 driver. `install.sh` records `2.4.3` instead. CVC5 1.3.2
is newer than the versions Why3 1.8.2 knows; it uses the generic
driver, which seems to work. Why3 issues, not Frama-C's.

### T8. The manual says Bytes assumes little-endian

It doesn't: `driver.mll` picks `membytes_be` for big-endian machdeps.
A documentation fix. (x86 and ARM are little-endian, so it doesn't
matter for most kernel work.)

### T9. Breaking WP 34 changes aren't in the Changelog

WP 34's Changelog says only "Redesigned Why3/WP drivers" and
"Refactored Qed backend to Why3". It doesn't mention what broke for us:
`qed.mlw` removed (Rocq configurations that realize `Qed` fail with
"Library file not found: frama_c_wp.qed"), the goal rename (T3), the
`union` warning key rename (T2), and the 10 new `Cbits` axioms. The
34 kernel also copies a function's `assigns` into each named behavior,
so goal counts change (P1).

## Incompleteness: true goals WP doesn't prove

### I1. Bytes: partial pointer writes, tagging, some reads

In `bytes-model/hunt/mixed.c` (33.0), WP didn't prove: that changing
one byte of a stored pointer changes the pointer; `rbtree`-style low-bit
pointer tagging; and one 64-bit reassembly claim. Byte order, widths,
signedness, and whole stored pointers were right. The kernel does
pointer tagging (e.g., `rb_parent_color`), so proofs of such code will
need helper lemmas or Rocq.

### I2. Bytes: lemmas don't know memory holds bytes

Goals about code get a hypothesis that each memory cell holds a byte,
but ACSL lemmas don't. So a lemma like "every length read from memory
is 0 .. 65535" is unprovable (and false in WP's model). State such
lemmas about values instead (we used `swab16_range`).

### I3. Typed: function pointer casts rejected

Typed models a function as a pointer-sized cell, so it rejects casts
between function pointers and `void *` or `char *`. Part of S1; the
patch fixes it.

### I4. No bit-vector encoding

WP encodes C integers as mathematical integers with range facts, never
as SMT bit vectors, even though Why3 has `bv.mlw` and Z3/CVC5 support
bit vectors. So bit facts that a bit-vector solver would decide
instantly (e.g., `(hi << 4) | lo == hi * 16 + lo`) need tactics or
Rocq. A Why3 driver mapping WP's bit operations to `bv.mlw` looks
feasible but would be real work.

## Performance

### P1. Duplicate `assigns` goals per behavior (34)

The 34 kernel copies a function's `assigns` into each named behavior,
so WP generates per-behavior `assigns` goals (`hex2bin`: 145 goals on
34, 97 on 33.0). They're identical to the function's after Qed, which
proves them all, so here they cost almost nothing. If such duplicates
ever reached a solver, the cache (`-wp-cache`) helps only after one is
solved; duplicates sent in parallel would both run. I haven't checked
whether WP merges identical goals in flight.

## Others' reports

In November and December 2026 one contributor (Harvester57) opened
about 40 issues and over 100 merge requests on Frama-C's GitLab, found
with an AI-assisted pipeline and a Rocq verification suite; issue
#2836 indexes them and reports 255 defects on `master`. None of their
open merge requests had been merged as of 2026-12-09. Two matter to
us:

- MR !73 fixes part of S1 (see issue 3's draft).
- Their catalog includes S12 and many WP, Qed, and kernel soundness
  bugs we haven't checked (e.g., !122 to !125 for WP's simplifiers and
  memory models). Before reporting anything, search their catalog
  and #2836 too.

Their catalog doesn't mention S2, S3, S5, S6, or the traps above.

## What to do next

For our kernel proofs:

1. Harden `prove.sh`: print WP's output and say why on any nonzero
   exit (T1, S3); add `-wp-warn-key unsupported:union=abort` (S4) and
   fail on "Unknown warning key" (T2).
2. Have `check-tools.sh` check that the `void *` patch is in (T6).
3. Measure `Bytes+raw` on our proofs (S4).
4. Before proving code with floats, bit-fields, or unions, recheck S2,
   S3, and S4.

For upstream, after issues 1 to 3:

1. S3 (bit-fields; one-line fix plus T1).
2. S2 (float axioms; small fix).
3. S4's feature request, and T2.
4. S5, S6, T3, T8, and T9 as smaller reports or one combined
   documentation issue.
