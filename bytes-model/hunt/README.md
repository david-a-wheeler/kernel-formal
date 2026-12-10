# More problems in WP's Bytes model (2026-12-09)

After the `void *` bug ([`../void-arith/`](../void-arith/README.md)), I
looked for other ways WP's Bytes model can prove false things. I read
`MemBytes.ml`, `MemAddr.ml`, and the Why3 libraries
(`membytes_le.mlw`, `memaddr.mlw`), then wrote paired tests: each claim
`P_x` is true on x86-64 (checked with gcc where it isn't obvious) and
`N_x` is its negation, so WP proving any `N_x` is a soundness bug.
`../run-wp.sh FILE.c Bytes` runs one file and `../pairs.py` summarizes
it.

Frama-C 33.0 (what we used until 2026-12-09), 34.0~beta (what we use now, plus our `void *` fix), and `master` (438c6df4c2):

| # | Problem | 33.0 | 34.0~beta, `master` | Kernel impact |
|---|---|---|---|---|
| 1 | Float codec axioms are inconsistent | bug | bug (same code) | low (little FP) |
| 2 | Struct assignment: `memcpy` definition contradicts its lemmas | bug | fixed | high on 33.0 |
| 3 | Bit-fields: an error, but WP keeps going and "proves" false goals | bug | bug | high |
| 4 | Unaliased unions use Hoare and prove false goals | documented limitation, warned | same | high unless you use `+raw` or make the warning fatal |
| 5 | String literals assumed all zero by default | bug | fixed | medium on 33.0 |
| 6 | Entry frame: no stored integer equals a new local's address | bug | bug | low |

#2 and #5 were fixed by `0f3147205d` "[wp] membytes: fix memcpy"
(2026-08-25) and `0918fea8b4` "[wp] fix initialization from literal"
(2026-10-29), both before the `34.0-beta` tag, which is an ancestor
of `master`. So we won't report them; we'll avoid them on 33.0.

Things that were right: little-endian byte order, mixed-width reads
and writes, signed/unsigned reinterpretation, struct copies (in these
tests), `\initialized` of partly written words, and pointers stored
and reloaded (`mixed.c`, `misc.c`). Some true claims weren't proved
(changing one byte of a stored pointer; `rbtree`-style low-bit pointer
tagging), which is incomplete but not unsound. The manual's "assumes
little-endian" is stale: `driver.mll` picks `membytes_be` for
big-endian machdeps.

## 1. The float codec axioms are inconsistent

`MemBytes.CODEC_FLOAT` generates, for `float` (and the same for
`double` with 64 bits), three `Admit` lemmas, which provers get as
axioms:

```
encode_decode_float32: forall i:int. float32_to_int (int_to_float32 i) = i
decode_encode_float32: forall f. int_to_float32 (float32_to_int f) = f
encode_bounds_float32: forall f. is_uint32 (float32_to_int f)
```

The first is for *every* integer, but the third says every encoding
fits in 32 bits; take `i = 2^32`. `float-axioms.sh` replays a 5-line
Rocq proof (`wpsess/`) that, after `*p = 1.0f`, the bits
`*(unsigned *)p` equal 5 (they're `0x3f800000`). The proof uses only
those two axioms, so any goal that loads or stores a float through
Bytes memory is provable. Alt-Ergo, Z3, and CVC5 didn't find the
contradiction alone in 30 s; it needs the instance `2^32`.

Fix: guard `encode_decode` with `is_uint32 i` (`is_uint64 i` for
`double`). I believe the result has a model (Why3's float type has
distinct NaNs in its Rocq realization), but I haven't proved that.

## 2. Struct assignment: `memcpy`'s definition contradicts its lemmas (33.0)

In 33.0's `membytes_le.mlw` (and `_be`), `memcpy` builds the target
block from the *source* block:

```
set mtgt ptgt.base (bwrite_seq (get msrc psrc.base) ptgt.offset ...)
```

so after `*d = *s`, every byte of `d`'s block outside `*d` would come
from `s`'s block. The `read_*_copy_sep` lemmas say those bytes are
unchanged. Both can't be true, and WP gives provers both.
`why3/check-copy.sh` shows Alt-Ergo and CVC5 proving that one byte is 0
(`by_lemma`) and also 1 (`by_definition`); with the one-word fix
(`get mtgt ptgt.base`), `by_definition` no longer proves. WP uses this
for struct and array assignment (`MemLoader.update`).

In C programs (`memcpy.c`, `memcpy0.c`), the solvers used the lemmas
and got the right answers; I didn't get WP to prove a false C claim
from the clash. 34.0 already has this exact fix, but the
`*_copy_sep` lemmas are still recorded as unproved, and they didn't
prove automatically with the fix either (I think they need
induction over `bwrite_seq`).

More generally, `membytes_le/proof.json` records 75 of the library's
lemmas with no proof (e.g., all the `*_copy_sep` and
`read_init*_write_init*_sep` lemmas), and WP gives all of them to
provers as axioms. Most look true; #2 shows at least one family wasn't.

## 3. Bit-fields: an error, then false goals

`MemBytes.field_offset` calls `Wp_parameters.error "Bitfields not
allowed in Bytes model"`, which logs the error and returns, so WP
carries on with byte offsets truncated from bit offsets. Each bit-field
store becomes a whole `unsigned` write, which clobbers neighboring
fields. `bitfield.c`: WP proves `p->c != 7` right after `p->c = 7`
(`c` is an ordinary field after two bit-fields), and the false claims
about `p->a` and the first byte. Frama-C exits with status 1, but the
summary says "Proved" and the JSON report marks those goals passed.
The kernel uses bit-fields widely.

Fix: abort (e.g., `Wp_parameters.abort`) instead of `error`, or model
bit-fields as a read-modify-write of the containing bytes.

## 4. Unaliased unions use Hoare (documented; not a bug)

By default `-wp-model Bytes` puts variables whose address is never
taken in the Hoare model, which treats union members as separate
variables. `union.c`: after `x.i = 0x01020304; x.c[0] = 9;` WP proves
`x.i == 0x01020304`, for a local and for a global union; through a
pointer it's right. WP warns "Accessing union fields with Hoare model
might be unsound" (category `union`; `unsupported:union` in 34.0) and
the manual says so, but the goals still count as proved. With
`-wp-model Bytes+raw` all four pairs are right.

This is a documented simplification, not a bug: use it as documented.
Possible feature request: for the Bytes model, send every variable whose type contains a
union to memory (`ByAddr`) instead of Hoare. `Factory.Var` is shared
with Typed, so this needs a Bytes-specific `VarUsage` wrapper.

## 5. String literals assumed all zero by default (33.0)

Since Frama-C 32, a string literal is a global `const char` array with
a `StrInit` initializer. 33.0's `CodeSemantics.init` handles that with
`-wp-literals` off (the default) as if the global had *no*
initializer, i.e., all zero. `lit.c`: WP proves `t[0] != 'a'` for
`t = "abc"`, in both Bytes and Typed, by Qed alone. With
`-wp-literals` it's right. 34.0 rewrote this (`init_string`); there
the claims are unproved without `-wp-literals`, as they should be.

## 6. The entry frame and integers

At function entry, WP assumes `framed(mem)`: for every address in
non-local memory, the 8 bytes there, read as a pointer, point to
non-local memory. Typed makes the same assumption about pointer
values, but Bytes applies it to all bytes, integers included, and
`addr_of_int (int_of_addr p) = p`. So WP proves that no `uintptr_t`
in memory equals `(uintptr_t)&x` for a new local or formal `x`
(`frame.c`, `N_never_equal`). With gcc that's false: `gcc -DRUN -O0
frame.c` shows `*gp == (uintptr_t)&x` at `h`'s entry, left by an
earlier call whose local used the same stack slot. This is well-defined
integer comparison, but rare in practice.

## What this means for our kernel proofs

- Our proofs so far have no floats, bit-fields, unions, or struct
  assignment in proved code, and I found no `wp:union` warnings in
  their logs. They ran on 33.0; we now use 34.0~beta, which fixes #2
  and #5.
- Our `prove.sh` scripts stop on Frama-C's nonzero exit (#3), but
  silently, before printing WP's output. They should print it and say
  why.
- Make the union warning fatal: `-wp-warn-key union=abort` (33.0)
  aborts with exit 1; 34.0 needs `unsupported:union=abort`. Or use
  `Bytes+raw`, at some cost in proof effort.
- Use `-wp-literals` on 33.0.

## Files

| File | What it tests |
|---|---|
| `float-axioms.c`, `float-axioms.sh`, `wpsess/` | #1; the Rocq proof |
| `why3/copy_clash.mlw`, `why3/check-copy.sh` | #2 at the Why3 level, with and without the fix |
| `memcpy.c`, `memcpy0.c` | #2 in C (right answers in practice) |
| `bitfield.c` | #3 |
| `union.c` | #4 (also run with `Bytes+raw`) |
| `lit.c`, `misc.c` | #5; `misc.c` also struct copies and `\initialized` |
| `frame.c` | #6, with a gcc demo |
| `mixed.c` | byte order, signedness, widths, stored pointers, tagging |

Files with `-DRUN` build with `gcc -DRUN -fno-strict-aliasing`. To run a
file on 34.0~beta, point `KF_FRAMAC` at a wrapper running `dune exec
--no-build --root .tmp/frama-c-34.0 -- frama-c "$@"`.
