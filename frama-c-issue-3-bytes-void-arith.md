<!-- DRAFT for David to review; not posted. See frama-c-upstream.md for where and how to submit. Attach bytes-model/void-arith/frama-c-master.patch. Supporting files: bytes-model/void-arith/, bytes-model/ops/, bytes-model/machdep-sizes/, bytes-model/object-of-paths/. Proposed title: -->
# WP: function pointers (and `void *` on some machdeps) still use the wrong object size; !73 fixes only part of it

## Summary

On gcc machdeps, WP gives `void` the size of an `int` and a function
the size of a pointer, while Frama-C's kernel (and GCC and Clang) give
both size 1. So WP steps a `void *` by 4 bytes and a function pointer
by 8, and proves false goals and out-of-bounds reads safe.

MR !73 (indexed in #2832) fixes the `void *` part on the shipped
machdeps by mapping `void` to `char` in `Ctypes.object_of`. I tested it
on `master` b0bfb5b0fe, and it does. What it doesn't cover:

1. **Function pointers**, which have the same cause (`object_of` maps a
   function type to a pointer): Bytes steps `f + 1` by 8 bytes and
   gives every function 8 bytes, and Typed rejects casts between
   function pointers and `void *` or `char *`.
2. **Machdeps whose `sizeof_void` isn't 1**: !73 uses 1 instead of the
   machdep's value.
3. The "void object" warning stays.

The fix below covers all of these with one 4-line case in `object_of`
(plus a comment), in place of !73's change: give `void` and function
types a `char` array of the machdep's size whenever the machdep defines
one. With it, our regression test, a differential test over 43 types,
and a custom machdep are all right in both models. The attached
`frama-c-master.patch` has the fix, a regression test, its oracles,
and a Changelog line, against `master` b0bfb5b0fe. I also have it as a
branch: I can open a merge request if you'd like one, or you can fold
it into !73.

## Reproducer

Frama-C `master` b0bfb5b0fe (or 34.0~beta), Why3 1.8.2, Alt-Ergo 2.4.3.
The two functions in each pair have the same body, so at most one of
each pair's postconditions can be true.

```c
/*@ assigns \nothing; ensures one: (char *)\result == (char *)p + 1; */
void *f(void *p) { return p + 1; }
/*@ assigns \nothing; ensures four: (char *)\result == (char *)p + 4; */
void *g(void *p) { return p + 1; }

typedef void fn(void);
/*@ assigns \nothing; ensures one: (char *)\result == (char *)p + 1; */
fn *ff(fn *p) { return p + 1; }
/*@ assigns \nothing; ensures eight: (char *)\result == (char *)p + 8; */
fn *gg(fn *p) { return p + 1; }
```

```
$ frama-c t.c -machdep gcc_x86_64 -wp -wp-model Bytes -wp-prover alt-ergo
```

On stock `master`, WP proves `g`'s false `four` and `gg`'s false
`eight` (Qed alone proves them; no prover is involved), and neither
true `one`, with "void object" warnings. With !73, `f` and `g` are
right, but `gg`'s `eight` is still proved and `ff`'s `one` isn't. With
the fix below, all four are right, with no warnings.

Stock WP also proves an out-of-bounds read safe (`-wp-rte`):

```c
/*@ requires \valid_read((const char *)p + (0 .. 3));
    assigns \nothing; */
char oob_read(const void *p)
{
	const char *q = p + 1;
	return q[-3];
}
```

`q[-3]` reads `p[-2]`, before the buffer (ASan reports a
heap-buffer-overflow on a 4-byte `malloc` block), but WP models `q` as
`p + 4` and proves the access. With !73 or the fix below, it doesn't.

## All the symptoms

On `gcc_x86_64`, stock `master`:

1. Bytes: pointer arithmetic on `void *` steps by 4 bytes and on
   function pointers by 8. That's all six places WP translates pointer
   arithmetic: `p + i`, `p - i`, and `p - q`, in C code and in ACSL
   terms (so also `++`, `--`, `+=`, `-=`, and `&p[i]`).
2. Typed: `\block_length` of a `void *` that points to an 8-byte array
   is 32, and WP proves that.
3. Bytes allocates 8 bytes to every function, so it proves
   `\block_length((char *)g) >= 8` for a function `g`. A real function
   can be 1 byte (an x86 `ret`).
4. Typed models a function as a pointer-sized cell, so it rejects casts
   between a function pointer and `void *` or `char *` ("Cast with
   incompatible pointers types") and can't prove anything that depends
   on them. It also doesn't prove true facts about function pointer
   arithmetic.

1 to 3 are unsound; 4 is incomplete. !73 fixes the `void` parts of 1
and 2, leaving 3, 4, and the function pointer part of 1.

## Cause

`Ctypes.object_of` (`plugins/wp/src/ctypes.ml`; line numbers are for
`master`) maps `TVoid` to `C_int IInt` with the "void object" warning
(lines 316 to 318), and `TFun` to `C_pointer void` (line 290). That's
fine where `object_of` describes a value, but WP also calls it to get
the size of the object a pointer points to:

- pointer arithmetic: `CodeSemantics.ml` lines 220, 224, and 228;
  `LogicSemantics.ml` lines 408, 413, and 418 (symptom 1)
- `\block_length`: `LogicSemantics.ml` line 705 (symptom 2)
- the allocation size of a global: `MemBytes.ml` line 638 and
  `MemTyped.ml` line 556 (symptom 3)
- pointer casts: `CodeSemantics.ml` line 254, `LogicSemantics.ml`
  line 476, and `RefUsage.ml` line 240 (symptom 4)

`object_of` already treats a `void *` as a `char *` (line 287); only
`void` itself and function types get the wrong object.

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
- **It uses the size the kernel already uses.** Where the guard holds,
  Frama-C evaluates `sizeof(void)` in C code to the same number. Every
  shipped machdep that defines them (the `gcc_*` ones, `avr_*`,
  `ppc_32`, `macos_arm`) gives 1, matching GCC and Clang, and a custom
  machdep with other sizes works too.
- **It reuses existing code.** `object_of` of a sized `char` array is
  the existing `TArray` case, so all the models already handle the
  result. `object_to` in the same file builds an array type the same
  way (line 417).
- **I checked every caller.** I instrumented `object_of` to print a
  call stack whenever it sees `void` or a function, and ran WP's own
  test suite (default and gcc machdeps), the tests below, and some
  Linux kernel code (on 33.0, whose callers are the same). The callers
  were the ones listed under "Cause", plus `\valid` / `\object_pointer`
  of `\null` (`LogicSemantics.ml` line 787), whose "void object"
  warning goes away. `master` adds `\dangling` (line 808), which works
  the same way as `\valid`. A search of all the `object_of` calls found
  no others that can get `void` or a function type: the rest take the
  types of fields, array elements, lvalues, or values, which C doesn't
  allow to be `void` or functions.

## Testing

On `master` b0bfb5b0fe: stock, with !73's change, and with the fix
above (Alt-Ergo and Z3, 5 s per goal):

| | stock | with !73 | with this fix |
|---|---|---|---|
| Regression test below, Bytes: false `ko_` checks proved / true `ok_` checks not proved | 13 / 12 | 7 / 6 (all function pointers) | 0 / 0 |
| Regression test below, Typed | 1 / 8 | 0 / 7 | 0 / 0 |
| Custom machdep (`sizeof_void: 2`, `sizeof_fun: 4`): false checks proved, Bytes / Typed | 8 / 4 | 8 / 4 | 0 / 0 |
| Differential test (Bytes): wrong, of 803 checks | 44 | 22 (both function types) | 0 |
| `oob_read`'s memory access | proved | not proved | not proved |
| "void object" warnings | yes | yes | none |

- The differential test covers 43 types (all the integer types,
  `_Bool`, floats, enums, typedefs and qualifiers, pointers, arrays,
  structs with padding, packed and aligned structs, unions, bit-fields,
  flexible array members, GNU zero-size structs, `void`, `const void`,
  and two function types; WP doesn't support `long double`), each with
  15 operations (`+`, `-`, `++`, `--`, `+=`, `-=`, `p - q`, `&p[i]`, a
  loop, and ACSL terms). Each check claims the byte offset that GCC
  15.2 and Clang 21.1 both produce (they agreed on all 692
  measurements), or its negation. Stock WP is wrong exactly on `void`,
  `const void`, and the two function types.
- Frama-C's own tests, with and without the fix: `make default-tests`
  gives the same output (the only oracle difference, in both, is
  `wp_bts/bts_2110.0`, whose output lines come out in a different
  order), and `dune runtest tests` passes. WP's tests with
  `FRAMAC_MACHDEP=gcc_x86_64`: the only change is that the "void
  object" warning for `wp_plugin/object_pointer.i` line 23 goes away.
  The same holds on 34.0~beta.
- The new test passes with the fix and fails without it.
- `ocp-indent` 1.10.0 leaves the patched `ctypes.ml` unchanged. There
  are no `qualif` oracles, since I can't generate them without your
  `wp-cache`.
- Real code: the record functions of Linux's `include/linux/ihex.h`
  (`__ihex_next_binrec()` does `p + ALIGN(...)` on a `const void *`)
  with our ACSL spec, unmodified C, Bytes, `-wp-rte`, smoke tests, and
  Alt-Ergo, Z3, and CVC5: 111 of 112 goals stock (a true postcondition
  of `__ihex_next_binrec()` fails), and 112 of 112 with !73 or the
  fix. We run our proofs of other kernel functions (`memchr`,
  `hex2bin`, `int_sqrt`) on 34.0~beta with the fix, and they're all
  still proved.

<details>
<summary>The regression test, <code>plugins/wp/tests/wp_bytes/void_arith.c</code> (27 checks)</summary>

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
`void *` arithmetic widely and is built with `-fno-strict-aliasing`,
so the Bytes model is the one that fits it. We first worked around it by proving a copy with `void *`
changed to `char *`; we now run 34.0~beta with this fix.

The change is 4 lines of code and a one-line factual comment, so I
believe it's trivial in the sense of `TCA.md`; if you disagree, tell
me. An AI system (Anthropic's Claude) wrote the patch and tests under
my direction, and I reviewed them.
