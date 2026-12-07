#!/usr/bin/env python3
"""Summarize WP's JSON report on ,ops.c (see gen.py).

Check names are t_TYPE_check_{ok,ko}_OP. A proved ko_ check is a wrong
answer (WP contradicts both GCC and Clang); an unproved ok_ check is
only incompleteness. Other unproved goals (e.g., loop invariants,
which WP assumes when proving ok_loop) are listed too. Usage: summarize.py REPORT.json
"""
import collections
import json
import re
import sys

res = collections.defaultdict(dict)
other = collections.defaultdict(list)  # unproved non-check goals
for g in json.load(open(sys.argv[1])):
    m = re.match(r't_(\w+?)_check_(ok|ko)_(\w+)$', g['property'])
    if m:
        res[m.group(1)][(m.group(2), m.group(3))] = g['passed']
    elif not g['passed']:
        # E.g., a loop invariant: WP assumes it when proving ok_loop.
        m = re.match(r'(?:bytes|typed)_t_(\w+?)_(\w+)$', g['goal'])
        other[m.group(1) if m else '?'].append(m.group(2) if m else g['goal'])
wrong = incomplete = pairs = 0
for t in res:
    ops = sorted({o for _, o in res[t]})
    w = [o for o in ops if res[t].get(('ko', o))]
    inc = [o for o in ops if not res[t].get(('ok', o)) and o not in w]
    pairs += len(ops)
    wrong += len(w)
    incomplete += len(inc)
    if w or inc:
        print('%-8s WRONG: %-60s unproved: %s'
              % (t, ' '.join(w) or '-', ' '.join(inc) or '-'))
for t in sorted(other):
    print('%-8s other unproved goals: %s' % (t, ' '.join(other[t])))
print('%d types, %d checks: %d wrong, %d unproved (incomplete), %d right'
      % (len(res), pairs, wrong, incomplete, pairs - wrong - incomplete))
