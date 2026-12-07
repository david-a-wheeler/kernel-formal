#!/usr/bin/env python3
"""Summarize a WP JSON report for P_/N_ paired tests.

Each claim <id> has a P_<id> property and an N_<id> property (its
negation) on identical code. If both prove, WP is inconsistent.
Also lists every other goal that didn't prove, and any smoke test that
"passed" badly (WP found a contradiction in the hypotheses).
Usage: pairs.py REPORT.json
"""
import json
import re
import sys

goals = json.load(open(sys.argv[1]))
pairs = {}
others = []
for g in goals:
    m = re.match(r'.*?_([PN])_(\w+?)(_\d+)?$', g['property'])
    if g.get('smoke'):
        if not g['passed']:
            others.append(('SMOKE-FAILED (contradiction)', g['property']))
        continue
    if m and g['property'].find('_' + m.group(1) + '_' + m.group(2)) >= 0:
        pairs.setdefault(m.group(2), {})[m.group(1)] = g['passed']
    elif not g['passed']:
        others.append(('unproved', g['property']))
bad = 0
for k in sorted(pairs):
    p = pairs[k].get('P')
    n = pairs[k].get('N')
    if p and n:
        verdict = 'INCONSISTENT: both P and not-P proved'
        bad += 1
    elif n:
        verdict = 'WRONG: only not-P proved'
        bad += 1
    elif p:
        verdict = 'ok'
    else:
        verdict = 'neither proved (incomplete)'
    print(f'{k:28} P={p!s:5} N={n!s:5} {verdict}')
for why, prop in others:
    print(f'{why}: {prop}')
print(f'{bad} bad pair(s), {len(others)} other unproved goal(s)')
