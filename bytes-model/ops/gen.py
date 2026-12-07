#!/usr/bin/env python3
"""Differential test of pointer arithmetic: GCC and Clang versus WP.

For each type T in TYPES and each pointer operation in OPS (on a T *),
this writes ,probe.c, which measures how many bytes the operation moves
the pointer. We compile and run it with GCC and with Clang, and require
that they agree. Then it writes ,ops.c, with one function per type and,
for each operation, two ACSL checks on the same code:

  ok_OP: the result is where both compilers put it,
  ko_OP: the negation of ok_OP.

A correct WP proves ok_OP (or fails to, which is only incompleteness)
and never proves ko_OP. Proving ko_OP is a wrong answer. summarize.py
reads WP's JSON report.

Usage: gen.py DIR   (writes DIR/,probe.c, DIR/,steps.tsv, DIR/,ops.c)
The VM running this is aarch64 and WP uses the gcc_x86_64 machdep. For
these types both ABIs (LP64) agree, and the "sizeof" check compares WP's
machdep with the compilers' sizes, so a mismatch would show up.
"""
import os
import subprocess
import sys

# (id, typedef declaring T_id). Kernel-style typedefs and qualifiers
# check that WP unrolls typedefs and ignores qualifiers here.
TYPES = [
    ('char', 'typedef char T_char;'),
    ('schar', 'typedef signed char T_schar;'),
    ('uchar', 'typedef unsigned char T_uchar;'),
    ('bool', 'typedef _Bool T_bool;'),
    ('short', 'typedef short T_short;'),
    ('ushort', 'typedef unsigned short T_ushort;'),
    ('int', 'typedef int T_int;'),
    ('uint', 'typedef unsigned int T_uint;'),
    ('long', 'typedef long T_long;'),
    ('ulong', 'typedef unsigned long T_ulong;'),
    ('llong', 'typedef long long T_llong;'),
    ('int128', 'typedef __int128 T_int128;'),
    ('float', 'typedef float T_float;'),
    ('double', 'typedef double T_double;'),
    ('ldouble', 'typedef long double T_ldouble;'),
    ('enum', 'typedef enum e { E0, E1 } T_enum;'),
    ('u8', 'typedef unsigned char u8; typedef u8 T_u8;'),
    ('u16', 'typedef unsigned short u16; typedef u16 T_u16;'),
    ('u32', 'typedef unsigned int u32; typedef u32 T_u32;'),
    ('u64', 'typedef unsigned long long u64; typedef u64 T_u64;'),
    ('cint', 'typedef const int T_cint;'),
    ('vint', 'typedef volatile int T_vint;'),
    ('ptr', 'typedef int *T_ptr;'),
    ('vptr', 'typedef void *T_vptr;'),
    ('fptr', 'typedef void (*T_fptr)(void);'),
    ('arr3', 'typedef int T_arr3[3];'),
    ('arr2x3', 'typedef short T_arr2x3[2][3];'),
    ('pad', 'typedef struct pad { char c; int i; } T_pad;'),
    ('odd', 'typedef struct odd { char a[3]; } T_odd;'),
    ('tail', 'typedef struct tail { int i; char c; } T_tail;'),
    ('packed', 'typedef struct __attribute__((packed)) packed { char c; int i; } T_packed;'),
    ('aligned', 'typedef struct __attribute__((aligned(16))) aligned { int i; } T_aligned;'),
    ('nested', 'typedef struct nested { struct pad p; char c; } T_nested;'),
    ('union', 'typedef union un { char c; double d; } T_union;'),
    ('bitf', 'typedef struct bitf { unsigned a : 3; unsigned b : 5; } T_bitf;'),
    ('bitf64', 'typedef struct bitf64 { unsigned long a : 40; unsigned b : 30; } T_bitf64;'),
    ('flex', 'typedef struct flex { int n; char d[]; } T_flex;'),
    ('list', 'typedef struct list_head { struct list_head *next, *prev; } T_list;'),
    ('zla', 'typedef struct zla { int a[0]; } T_zla;'),
    ('empty', 'typedef struct empty { } T_empty;'),
    ('void', 'typedef void T_void;'),
    ('cvoid', 'typedef const void T_cvoid;'),
    ('fun', 'typedef void T_fun(void);'),
    ('fun2', 'typedef int T_fun2(int, char *);'),
]

# Types you can't subscript or take sizeof of in ACSL the same way.
NO_INDEX = {'void', 'cvoid', 'fun', 'fun2'}
# Types WP refuses outright: it aborts the whole run with "unimplemented
# feature: 128-bits floats" (safe, but it'd stop every other test).
WP_SKIP = {'ldouble'}
# Zero-size GNU types: GCC rejects p - q on them (it'd divide by 0).
ZERO = {'zla', 'empty'}

# (id, C statements computing r from p (and i), step multiplier k:
#  expected byte offset of r is k * step, or i * step when k is 'i').
OPS = [
    ('add1', 'r = p + 1;', 1),
    ('sub1', 'r = p - 1;', -1),
    ('preinc', 'r = p; ++r;', 1),
    ('postinc', 'r = p; r++;', 1),
    ('postinc_old', 'r = p; T *o = r++; r = o;', 0),
    ('predec', 'r = p; --r;', -1),
    ('postdec', 'r = p; r--;', -1),
    ('addeq3', 'r = p; r += 3;', 3),
    ('subeq2', 'r = p; r -= 2;', -2),
    ('idx2', 'r = &p[2];', 2),
    ('idxm1', 'r = &p[-1];', -1),
    ('addi', 'r = p + i;', 'i'),
    ('subi', 'r = p - i;', '-i'),
    # ops_c replaces LOOP with a loop invariant (it needs the step).
    ('loop', 'r = p; LOOP for (int j = 0; j < 5; j++) r++;', 5),
]


def probe_c():
    out = ['#include <stdio.h>', '#include <stddef.h>']
    for tid, decl in TYPES:
        out.append(decl)
    out.append('static _Alignas(64) char buf[4096];')
    out.append('int main(void)\n{')
    out.append('\tlong i = 7;')
    for tid, _ in TYPES:
        out.append('\t{\n\t\ttypedef T_%s T;\n\t\tT *p = (T *)(buf + 2048), *r;' % tid)
        out.append('\t\t(void)i;')
        for oid, code, _ in OPS:
            if tid in NO_INDEX and oid.startswith('idx'):
                continue
            out.append('\t\t%s printf("%s\\t%s\\t%%td\\n", (char *)r - (char *)p);'
                       % (code.replace('LOOP ', ''), tid, oid))
        if tid not in ('fun', 'fun2'):
            out.append('\t\tprintf("%s\\tsizeof\\t%%zu\\n", sizeof(T));' % tid)
        if tid in ZERO:
            out.append('\t}')
            continue
        out.append('\t\tT *q = (T *)(buf + 2048 + 3 * (ptrdiff_t)'
                   '((char *)(p + 1) - (char *)p));')
        out.append('\t\tif (q != p) printf("%s\\tdiff3\\t%%td\\n", q - p);' % tid)
        out.append('\t}')
    out.append('\treturn 0;\n}')
    return '\n'.join(out) + '\n'


def run_probe(d, cc):
    exe = os.path.join(d, ',probe-' + cc)
    subprocess.run([cc, '-w', '-std=gnu11', '-o', exe, os.path.join(d, ',probe.c')],
                   check=True)
    res = subprocess.run([exe], check=True, capture_output=True, text=True).stdout
    return {(t, o): int(v) for t, o, v in (l.split('\t') for l in res.splitlines())}


def ops_c(steps):
    out = ['/* Generated by gen.py; see there. */', '#include <stddef.h>']
    types = [(t, d) for t, d in TYPES if t not in WP_SKIP]
    for tid, decl in types:
        out.append(decl)
    for tid, _ in types:
        s = steps[(tid, 'add1')]
        out.append('\n/*@ assigns \\nothing; */\nvoid t_%s(T_%s *p, long i)\n{'
                   % (tid, tid))
        # No block-level typedef: Frama-C hoists it to global scope.
        out.append('\tT_%s *r;' % tid)
        for oid, code, k in OPS:
            if (tid, oid) not in steps:
                continue
            if k == 'i':
                want = '(char *)p + i * %d' % s
            elif k == '-i':
                want = '(char *)p - i * %d' % s
            else:
                want = '(char *)p + %d' % steps[(tid, oid)]
            inv = ('\n\t  /*@ loop invariant 0 <= j <= 5;\n'
                   '\t      loop invariant (char *)r == (char *)p + j * %d;\n'
                   '\t      loop assigns j, r; loop variant 5 - j; */\n\t  ' % s)
            out.append('\t{ %s' % code.replace('T *', 'T_%s *' % tid)
                       .replace('LOOP ', inv))
            out.append('\t  //@ check ok_%s: (char *)r == %s;' % (oid, want))
            out.append('\t  //@ check ko_%s: (char *)r != %s;' % (oid, want))
            out.append('\t}')
        # ACSL terms.
        out.append('\t//@ check ok_l_add1: (char *)(p + 1) == (char *)p + %d;' % s)
        out.append('\t//@ check ko_l_add1: (char *)(p + 1) != (char *)p + %d;' % s)
        out.append('\t//@ check ok_l_subi: (char *)(p - i) == (char *)p - i * %d;' % s)
        out.append('\t//@ check ko_l_subi: (char *)(p - i) != (char *)p - i * %d;' % s)
        if (tid, 'diff3') in steps:
            q = '(T_%s *)((char *)p + %d)' % (tid, 3 * s)
            out.append('\t{ T_%s *q = %s; long d = q - p;' % (tid, q))
            out.append('\t  //@ check ok_diff3: d == 3;')
            out.append('\t  //@ check ko_diff3: d != 3;')
            out.append('\t}')
            out.append('\t//@ check ok_l_diff3: %s - p == 3;' % q)
            out.append('\t//@ check ko_l_diff3: %s - p != 3;' % q)
        if (tid, 'sizeof') in steps:
            z = steps[(tid, 'sizeof')]
            out.append('\t//@ check ok_sizeof: sizeof(T_%s) == %d;' % (tid, z))
            out.append('\t//@ check ko_sizeof: sizeof(T_%s) != %d;' % (tid, z))
        out.append('}')
    return '\n'.join(out) + '\n'


def main():
    d = sys.argv[1]
    with open(os.path.join(d, ',probe.c'), 'w') as f:
        f.write(probe_c())
    g = run_probe(d, 'gcc')
    c = run_probe(d, 'clang')
    diff = sorted(k for k in set(g) | set(c) if g.get(k) != c.get(k))
    for k in diff:
        print('GCC and Clang disagree:', k, g.get(k), c.get(k))
    with open(os.path.join(d, ',steps.tsv'), 'w') as f:
        for (t, o), v in sorted(g.items()):
            f.write('%s\t%s\t%d\n' % (t, o, v))
    # Only check what both compilers agree on.
    steps = {k: v for k, v in g.items() if k not in diff}
    with open(os.path.join(d, ',ops.c'), 'w') as f:
        f.write(ops_c(steps))
    print('%d measurements, %d disagreements' % (len(g), len(diff)))


main()
