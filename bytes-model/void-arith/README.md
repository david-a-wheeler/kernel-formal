# WP: `void *` steps by 4 bytes, function pointers by 8 (gcc machdeps)

Evidence and fix for the Frama-C report draft
[`frama-c-issue-3-bytes-void-arith.md`](../../frama-c-issue-3-bytes-void-arith.md).

| File | What it is |
|---|---|
| `repro.c` | the report's minimal reproducer |
| `void-arith.c` | P/not-P pairs for all six affected operations, a `\block_length` control, and `oob_read` (an out-of-bounds read WP proves safe); `gcc -DRUN -fsanitize=address` checks which of each pair is true |
| `fnptr.c` | the same bug for function pointers |
| `blen.c` | Typed's `\block_length` of a `void *` (unpatched: 32 for an 8-byte array) |
| `gnu-sizes.c` | what GCC and Clang do: `void *` and function pointers step by 1 byte, and `sizeof` of both is 1 |
| `void_arith.c` | the regression test for Frama-C's `plugins/wp/tests/wp_bytes/`, given in the report: arithmetic, `\block_length`, function size, and a function pointer cast |
| `frama-c-master.patch` | the merge request commit against Frama-C `master` (35~dev, 438c6df4c2): the fix, `void_arith.c` with its default-configuration oracles, and a Changelog line |
| `frama-c-34.0-beta.patch` | the fix, `git format-patch` against 34.0~beta (built and tested with `void_arith.c`) |
| `frama-c-33.0.patch` | the same fix against 33.0 (what we tested fully) |
| `ihex-void.sh` | proves `proofs/ihex-fixed2/ihex.c` with its original `void *` code |
| `../run-wp.sh`, `../pairs.py` | run WP on a pairs file and summarize it |
| `../ops/` | the differential test of 43 types and 15 operations against GCC and Clang |
| `../machdep-sizes/` | a custom machdep with `sizeof_void: 2` and `sizeof_fun: 4` |
| `../object-of-paths/` | finds every caller that gives `Ctypes.object_of` a void or function type, and compares WP's test suite and our proofs with and without a patch |

To rerun (with `,env.sh` from `install.sh`):

```sh
gcc -DRUN -fsanitize=address -g -o ,a.out void-arith.c && ./,a.out
../run-wp.sh void-arith.c Bytes     # unpatched: 6 bad pairs, oob_read proved
../run-wp.sh void-arith.c Typed     # 0 bad pairs
./ihex-void.sh unpatched            # 97 / 98
```

For the patched results, build Frama-C 33.0 with `frama-c-33.0.patch`
in a directory whose path has no commas (Frama-C splits option values
at commas, which breaks its test harness; we used `.tmp/frama-c-33.0`,
a copy of `.opam/frama/.opam-switch/sources/frama-c.33.0`, and ran
`dune build @install` there). Make a wrapper script that runs
`dune exec --no-build --root THAT-DIR -- frama-c "$@"`, and set
`KF_FRAMAC` to it. Results with the patch: 0 bad pairs in both models,
`oob_read`'s access not proved, and `ihex-void.sh` 98 / 98.

Since 2026-12-09 our proofs use Frama-C 34.0~beta with
`frama-c-34.0-beta.patch`, which `install.sh` applies. So the
"unpatched" results above now need an unpatched Frama-C (e.g., a stock
opam switch; see `install.sh`'s `FRAMAC_PATCH`).
