<!-- DRAFT for David to review; not posted. Proposed title: -->
# WP Bytes model: `void *` arithmetic steps by 4 bytes, so WP proves false goals

With `-wp-model Bytes`, WP treats arithmetic on a `void *` as if
`sizeof(void)` were 4: for `const void *p`, it proves that `p + 1` is
the same address as `(char *)p + 4`. GNU C defines
`void *` arithmetic as byte arithmetic, and the machdep agrees:
`-machdep gcc_x86_64 -print-machdep` reports `sizeof void = 1`, and
`machdep_gcc_x86_64.yaml` has `sizeof_void: 1`. The
Typed model gets this right. WP prints "Warning: void object" at the
expression, but still proves the wrong goal, so this is unsound rather
than incomplete.

Reproducer (Frama-C 33.0, Why3 1.8.2, Alt-Ergo 2.4.3, Z3 4.13.3):

```c
/*@ assigns \nothing; ensures one: (char *)\result == (char *)p + 1; */
const void *f(const void *p) { return p + 1; }
/*@ assigns \nothing; ensures four: (char *)\result == (char *)p + 4; */
const void *g(const void *p) { return p + 1; }
```

```
$ frama-c t.c -machdep gcc_x86_64 -wp -wp-model Bytes -wp-prover alt-ergo,z3
[wp] t.c:2: Warning: void object
[wp] t.c:4: Warning: void object
[wp] [Timeout] bytes_f_ensures_one ...
[wp] Proved goals:    7 / 8
```

`g`'s false postcondition `four` is proved; `f`'s true postcondition
`one` isn't. With `-wp-model Typed`, it's the reverse (`one` proved,
`four` not), which is correct.

We hit this verifying Linux kernel code (`include/linux/ihex.h`,
`__ihex_next_binrec()` does `p + ALIGN(...)` on a `const void *`). The
kernel uses `void *` arithmetic widely, so it matters for anyone using
the Bytes model on kernel code. Our workaround is to verify a copy with
the `void *` changed to `char *`, which means the same thing in GNU C.

I'd expect either byte arithmetic (when the machdep allows `void *`
arithmetic, as `gcc_*` do), or an error. Is this known? The Bytes
model is documented as experimental, so maybe it's a known gap; if so,
I think an error would be safer than a warning.
