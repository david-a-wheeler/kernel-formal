# Who calls `Ctypes.object_of` on void or a function?

Supports the "I checked every caller" claim in
[`frama-c-issue-3-bytes-void-arith.md`](../../frama-c-issue-3-bytes-void-arith.md).
Both scripts need a Frama-C 33.0 tree in `.tmp/frama-c-33.0` (no
commas in the path).

- `collect.sh`: with `instrument.diff` applied, `object_of` prints a
  call stack whenever it sees void or a function type. Runs WP's test
  suite (default and `gcc_x86_64` machdeps) and our tests and proofs,
  then `summarize.py` groups the stacks by caller.
- `compare.sh LABEL`: runs WP's test suite and our tests and proofs
  with the tree as it is, saving logs in `,cmp/LABEL`, so you can
  compare an unpatched tree with a patched one.
- `fncast.c`: function pointer casts and a function's allocated size,
  the non-arithmetic paths the fix changes.
- `sort-variant.sh` and `kernel-stubs/`: Linux's `lib/sort.c`, with
  the two `return f(...);` statements in void functions (which Frama-C
  rejects even with a gcc machdep) split into a call and a `return;`.
