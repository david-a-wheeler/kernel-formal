#!/usr/bin/env python3
"""Group the object_of call stacks in collect.sh's logs.

For each kind (VOIDOBJ: object_of on void; FUNOBJ: on a function type)
and each distinct caller (the first two frames outside ctypes.ml), print
how many times it occurred and in which logs.
Usage: summarize.py LOGDIR
"""
import collections
import os
import re
import sys

d = sys.argv[1]
hits = collections.defaultdict(collections.Counter)
frame = re.compile(r'Called from (\S+) in file "([^"]+)", line (\d+)')
for name in sorted(os.listdir(d)):
    kind, frames = None, []
    for line in open(os.path.join(d, name), errors='replace'):
        # In the suite logs, the stacks are inside diffs: drop the diff prefix.
        if line[:1] in '+- ' and line[1:].startswith(('@@', 'Called', 'Raised')):
            line = line[1:]
        if line.startswith('@@VOIDOBJ') or line.startswith('@@FUNOBJ'):
            kind, frames = line.strip()[2:], []
        elif line.startswith('@@END') and kind:
            outside = [f for f in frames if not f[1].endswith('ctypes.ml')]
            key = (kind, ' <- '.join('%s:%s' % (os.path.basename(f[1]), f[2])
                                     for f in outside[:2]))
            hits[key][name] += 1
            kind = None
        elif kind:
            m = frame.search(line)
            if m:
                frames.append(m.groups())
for (kind, where), logs in sorted(hits.items()):
    print('%s  %s  (%d times)' % (kind, where, sum(logs.values())))
    print('    in: ' + ', '.join('%s x%d' % (l, n) for l, n in sorted(logs.items())))
