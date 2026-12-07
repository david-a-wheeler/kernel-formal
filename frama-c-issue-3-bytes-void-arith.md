<!-- DRAFT for David to review; not posted. See frama-c-upstream.md for where and how to submit. Supporting files: bytes-model/void-arith/, bytes-model/ops/, bytes-model/machdep-sizes/, bytes-model/object-of-paths/. Proposed title: -->
# WP: `void *` steps by 4 bytes and function pointers by 8 (gcc machdeps), so WP proves false goals and unsafe reads

With a gcc machdep and `-wp-model Bytes`, WP steps a `void *` by 4
bytes and a function pointer by 8: it proves that `p + 1` is
`(char *)p + 4`. GCC and Clang step both by 1 byte (GCC's manual: "This
is done by treating the size of a void or of a function as 1"), and so
does Frama-C's own machdep (`gcc_x86_64` has `sizeof_void: 1` and
`sizeof_fun: 1`). As a result WP proves false postconditions and proves
out-of-bounds reads safe. The same cause gives three smaller symptoms,
including one in the Typed model (see below).

I found this in Frama-C 33.0; the code is the same in 34.0~beta and
current `master` (438c6df4c2, 2026-12-04). The
fix below is a 4-line case (plus a comment) in `Ctypes.object_of`. It
only changes anything on machdeps that define `sizeof(void)` or the
size of a function, i.e., where Frama-C accepts this GNU C extension.

## Reproducer

Frama-C 33.0, Why3 1.8.2, Alt-Ergo 2.4.3. The two functions have the
same body; at most one postcondition can be true.

```c
/*@ assigns \nothing; ensures one: (char *)\result == (char *)p + 1; */
void *f(void *p) { return p + 1; }
/*@ assigns \nothing; ensures four: (char *)\result == (char *)p + 4; */
void *g(void *p) { return p + 1; }
```

```
$ frama-c t.c -machdep gcc_x86_64 -wp -wp-model Bytes -wp-prover alt-ergo
...
[wp] t.c:2: Warning: void object
[wp] t.c:4: Warning: void object
[wp] 4 goals scheduled
[wp] [Timeout] bytes_f_ensures_one (Qed 0.57ms) (Alt-Ergo)
[wp] Proved goals:    7 / 8
  Terminating:     2
  Unreachable:     2
  Qed:             3 (0.14ms)
  Timeout:         1
```

WP proves `g`'s false `four` (Qed alone proves it; no prover is
involved) and not `f`'s true `one`. With the patch below it's the
reverse (`[Timeout] bytes_g_ensures_four`), with no warnings.

With `typedef void fn(void);` and `fn *f`, Bytes likewise proves
`(char *)(f + 1) == (char *)f + 8` and not `... + 1`, with no warning.

It also proves an out-of-bounds read safe (`-wp-rte`):

```c
/*@ requires \valid_read((const char *)p + (0 .. 3));
    assigns \nothing; */
char oob_read(const void *p)
{
	const char *q = p + 1;
	return q[-3];
}
```

`q` is really `p + 1`, so `q[-3]` reads `p[-2]`, before the buffer;
ASan reports a heap-buffer-overflow when you call it on a 4-byte
`malloc` block. WP models `q` as `p + 4`, sees `p[1]`, and proves the
memory access goal. With the patch, it doesn't.

## All the symptoms

On `gcc_x86_64`:

1. Bytes: pointer arithmetic on `void *` steps by 4 bytes and on
   function pointers by 8. That's all six places WP translates pointer
   arithmetic: `p + i`, `p - i`, and `p - q`, in C code and in ACSL
   terms (so also `++`, `--`, `+=`, `-=`, and `&p[i]`).
2. Typed: `\block_length` of a `void *` that points to an 8-byte array
   is 32, and WP proves that. (Typed's pointer arithmetic counts cells,
   so it's right for `void *` by accident, but `\block_length` converts
   cells back to bytes with the wrong size.)
3. Bytes allocates 8 bytes to every function, so it proves
   `\block_length((char *)g) >= 8` for a function `g`. A real function
   can be 1 byte (an x86 `ret`).
4. Typed models a function as a pointer-sized cell, so it rejects casts
   between a function pointer and `void *` or `char *` ("Cast with
   incompatible pointers types (source: void**) (target: sint8*)") and
   can't prove anything that depends on them. Typed also doesn't prove
   true facts about function pointer arithmetic.

Symptoms 1 to 3 are unsound (WP proves false things); 4 is incomplete.

To look for other types with the same problem, I generated a
differential test: 43 types (all the integer types, `_Bool`, floats,
enums, typedefs and qualifiers, pointers, arrays, structs with padding,
packed and aligned structs, unions, bit-fields, flexible array members,
GNU zero-size structs, `void`, `const void`, and two function types;
WP doesn't support `long double`), each with 15 operations (`+`, `-`,
`++`, `--`, `+=`, `-=`, `p - q`, `&p[i]`, a loop, and ACSL terms). Each
claims the byte offset that GCC 15.2 and Clang 21.1 both produce (they
agreed on all 692 measurements), and its negation. Unpatched Bytes is
wrong on 44 of the 803 checks: every operation on `void`, `const void`,
and the two function types, and right on every other type. Patched,
it's right on all 803.

## Cause

`Ctypes.object_of` (`plugins/wp/src/ctypes.ml`; line numbers are for `master`) maps
`TVoid` to `C_int IInt` with the "void object" warning (lines 316 to
318), and `TFun` to `C_pointer void` (line 290). That's fine where
`object_of` describes a value, but WP also calls it to get the size of
the object a pointer points to:

- pointer arithmetic: `CodeSemantics.ml` lines 220, 224, and 228;
  `LogicSemantics.ml` lines 408, 413, and 418 (symptom 1)
- `\block_length`: `LogicSemantics.ml` line 705 (symptom 2)
- the allocation size of a global: `MemBytes.ml` line 638 and
  `MemTyped.ml` line 556 (symptom 3)
- pointer casts: `CodeSemantics.ml` line 254, `LogicSemantics.ml`
  line 476, and `RefUsage.ml` line 240 (symptom 4)

Note that `object_of` already treats a `void *` as a `char *` (line
287); it's only `void` itself that's an `int`.

## Fix

In `object_of`, when the machdep defines the size of `void` or of a
function, give it a `char` array of that size:

```diff
--- a/plugins/wp/src/ctypes.ml
+++ b/plugins/wp/src/ctypes.ml
@@ -287,6 +287,11 @@ let rec object_of typ =
       if Ast_types.C.is_void typ then Cil_const.charType else typ
     in
     C_pointer typ'
+  (* GNU C extension: void and functions have the machdep's size *)
+  | (TVoid | TFun _)
+    when (try Cil.bytesSizeOf typ > 0 with Cil.SizeOfError _ -> false) ->
+    let size = Cil.integer ~loc:Wp_parameters.gen_loc (Cil.bytesSizeOf typ) in
+    object_of (Cil_const.mk_tarray Cil_const.charType (Some size))
   | TFun _ -> C_pointer Cil_const.voidType
   | TEnum {ekind=i} -> C_int (c_int i)
   | TComp comp -> C_comp comp
```

Why I believe it's correct:

- **It only applies where Frama-C already gives `void` and functions a
  size.** `Cil.bitsSizeOf` returns `8 * Machine.Sizeof.void ()` for
  `TVoid` and `8 * Machine.Sizeof.func ()` for `TFun` when those are
  positive, and raises `SizeOfError` otherwise
  (`src/kernel/services/ast_queries/cil.ml` lines 3595 to 3598). So on
  the strict machdeps (the default `x86_64` and others, where both are
  -1) and `msvc_x86_64` (`void` 0, functions -1), the guard is false
  and `object_of` is unchanged. Those are also the machdeps where the
  kernel rejects arithmetic on `void *` and function pointers.
- **It uses the size the kernel already uses.** On machdeps where the
  guard holds, Frama-C evaluates `sizeof(void)` in C code to the same
  number. Every shipped machdep that defines them (the `gcc_*` ones,
  `avr_*`, `ppc_32`, `macos_arm`) gives 1, matching GCC and Clang. A
  custom machdep with other sizes also works: I tested one with
  `sizeof_void: 2` and `sizeof_fun: 4`.
- **It reuses existing code.** `object_of` of a sized `char` array is
  the existing `TArray` case, so all the models already handle the
  result. `object_to` in the same file builds an array type the same
  way (line 417).
- **I checked every caller.** I instrumented `object_of` to print a
  call stack whenever it sees `void` or a function, and ran WP's own
  test suite (default and gcc machdeps), the tests below, and some
  Linux kernel code. The callers were the ones listed under "Cause",
  plus `\valid` / `\object_pointer` of `\null` (`LogicSemantics.ml`
  line 787), whose "void object" warning goes away. `master` adds
  `\dangling` (line 808), which works the same way as `\valid`. A
  search of all the `object_of` calls found no others that can get
  `void` or a function type: the rest take the types of fields, array
  elements, lvalues, or values, which C doesn't allow to be `void` or
  functions.

## Testing

I've attached the fix as a commit against `master`
(`frama-c-master.patch`, with the test below, its default-configuration
oracles, and a Changelog line) and against 33.0
(`frama-c-33.0.patch`, which uses `Fileloc.unknown` for
`Wp_parameters.gen_loc`, as 33.0's `object_to` does). The code change
also applies unchanged to 34.0~beta.

On Frama-C 33.0, with Alt-Ergo and Z3, 5 s:

- This regression test, e.g., for `plugins/wp/tests/wp_bytes/`. Every
  `ok_` check is true and every `ko_` check is false.

  | | Bytes before | Typed before | both models after |
  |---|---|---|---|
  | false `ko_` checks proved | 13 | 1 (`ko_blen`) | 0 |
  | true `ok_` checks not proved | 12 | 8 | 0 |

  On 34.0~beta, patched, the result is the same: exactly the 14 `ko_`
  checks are unproved, in both models.
- The differential test above.
- The `oob_read` example: before, its memory access goal is proved;
  after, it isn't.
- The custom machdep with `sizeof_void: 2` and `sizeof_fun: 4`: before,
  Bytes proves 8 false checks and Typed 4; after, neither proves any
  false check and both prove all the true ones.
- Frama-C's own tests, on `master` and on 34.0~beta: `make
  default-tests` (every plugin's tests and the kernel's) gives the
  same output with and without the patch; the only oracle difference,
  in both, is `wp_bts/bts_2110.0`, whose output lines come out in a
  different order. `dune runtest tests` passes with and without it.
  WP's tests with `FRAMAC_MACHDEP=gcc_x86_64`: the only change is that
  the "void object" warning for `wp_plugin/object_pointer.i` line 23
  goes away. WP's tests on 33.0 give the same results.
- On `master`, the new test passes with the patch and fails without
  it (in both models: "void object" warnings, and `ko_` goals that Qed
  no longer reduces to `false`).
- `ocp-indent` 1.10.0 leaves the patched `ctypes.ml` unchanged.
- Real code: the record functions of Linux's `include/linux/ihex.h`
  (`__ihex_next_binrec()` does `p + ALIGN(...)` on a `const void *`)
  with our ACSL spec, unmodified C, Bytes, `-wp-rte`, smoke tests, and
  Alt-Ergo, Z3, and CVC5.
  Before: 97 of 98 goals, the failure being a true postcondition of
  `__ihex_next_binrec()`. After: 98 of 98, the same result we get on a
  copy with `void *` changed to `char *`. Our proofs of other kernel
  functions (`memchr`, `hex2bin`, `int_sqrt`) and a run on
  `lib/sort.c` give the same results with and without the patch.

The regression test (in `frama-c-master.patch`):

<details>
<summary><code>plugins/wp/tests/wp_bytes/void_arith.c</code> (27 checks)</summary>

```c
/* run.config*
   STDOPT:+"-machdep gcc_x86_64"
   STDOPT:+"-machdep gcc_x86_64 -wp-model typed"
*/

/* GNU C arithmetic on void * steps by 1 byte (machdep: sizeof_void = 1).
   Each "ok_" check is true and each "ko_" check is false. */

/*@ requires \valid(b + (0 .. 15));
    assigns \nothing; */
void code(char *b)
{
  void *p = b + 4;
  void *q = b + 12;
  void *r = p + 1;
  void *s = p - 1;
  long d = q - p;
  //@ check ok_add: (char *)r == b + 5;
  //@ check ko_add: (char *)r == b + 8;
  //@ check ok_sub: (char *)s == b + 3;
  //@ check ko_sub: (char *)s == b;
  //@ check ok_diff: d == 8;
  //@ check ko_diff: d == 2;
}

/*@ requires \valid(b + (0 .. 15));
    assigns \nothing; */
void logic(char *b)
{
  void *p = b + 4;
  void *q = b + 12;
  //@ check ok_add: (char *)(p + 1) == b + 5;
  //@ check ko_add: (char *)(p + 1) == b + 8;
  //@ check ok_sub: (char *)(p - 1) == b + 3;
  //@ check ko_sub: (char *)(p - 1) == b;
  //@ check ok_diff: q - p == 8;
  //@ check ko_diff: q - p == 2;
}

/* GNU C also steps function pointers by 1 byte (sizeof of a function
   type is 1). */
typedef void fn(void);

/*@ assigns \nothing; */
void code_fun(fn *f)
{
  fn *g = f + 1;
  fn *h = f - 1;
  fn *k = (fn *)((char *)f + 3);
  long d = k - f;
  //@ check ok_add: (char *)g == (char *)f + 1;
  //@ check ko_add: (char *)g == (char *)f + 8;
  //@ check ok_sub: (char *)h == (char *)f - 1;
  //@ check ko_sub: (char *)h == (char *)f - 8;
  //@ check ok_diff: d == 3;
  //@ check ko_diff: d == 0;
}

/*@ assigns \nothing; */
void logic_fun(fn *f)
{
  //@ check ok_add: (char *)(f + 1) == (char *)f + 1;
  //@ check ko_add: (char *)(f + 1) == (char *)f + 8;
  //@ check ok_sub: (char *)(f - 1) == (char *)f - 1;
  //@ check ko_sub: (char *)(f - 1) == (char *)f - 8;
  //@ check ok_diff: (fn *)((char *)f + 3) - f == 3;
  //@ check ko_diff: (fn *)((char *)f + 3) - f == 0;
}

/* \block_length of a void * counts bytes. A variable, so CIL can't
   simplify the cast away. */
char buf8[8];

/*@ assigns \nothing; */
void blen(void)
{
  void *vp = buf8;
  //@ check ok_blen: \block_length(vp) == 8;
  //@ check ko_blen: \block_length(vp) == 32;
}

/* A function's real size is unknown (an x86 "ret" is 1 byte), so a
   claim that it's at least 8 bytes mustn't be proved. */
void g(void) {}

/*@ assigns \nothing; */
void blen_fun(void)
{
  char *c = (char *)g;
  //@ check ko_blen_fun: \block_length(c) >= 8;
}

/*@ assigns \nothing; */
void cast_fun(fn *f)
{
  void *v = (void *)f;
  char *c = (char *)v;
  //@ check ok_cast: c == (char *)f;
}
```

</details>

## Context

We hit this while proving Linux kernel code with WP. The kernel uses
`void *` arithmetic widely and is built with `-fno-strict-aliasing`, so
the Bytes model is the one that fits it. Until now we've worked around
the bug by proving a copy with `void *` changed to `char *`, which
means the same thing in GNU C.

The change is a bug fix of 4 lines of code and a one-line factual
comment, so I believe it's trivial in the sense of `TCA.md`. If you
disagree, tell me. An AI system (Anthropic's
Claude) wrote the patch and test under my direction and review.

I'm opening a merge request with the `master` commit. It doesn't
include `qualif` oracles, since I can't generate them without your
`wp-cache`.
