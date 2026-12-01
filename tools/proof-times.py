#!/usr/bin/env python3
"""Summarize proof times from WP's JSON report (-wp-report-json FILE).

Usage: tools/proof-times.py REPORT.json TIMEOUT [N]

Prints the N (default 5) slowest *successful* goals: the prover that
proved each and how long it took. A goal's time is that of its fastest
successful prover. WP's report only records the prover that succeeded
(it stops there), so to see how *every* prover does on every goal, e.g.,
to audit timing margins, run WP with -wp-run-all-provers; then any other
provers are shown too, as "also ran".

Then it warns about any goal whose time is over a third of TIMEOUT
(seconds), since on a slower or busier machine it may time out. That's not necessarily a failure: if the solvers time
out, WP's tactics (-wp-auto) may still prove the goal, so check how it
fares when they do (e.g., rerun with a shorter -wp-timeout). Always
exits 0: this is information, not a pass/fail check.
"""
import json
import sys


def name(prover):
    """Short prover name: "Alt-Ergo:2.4.3" -> "Alt-Ergo"; Qed is WP's own
    simplifier (with -wp-auto, it also checks tactic steps)."""
    return 'Qed' if prover == 'qed' else prover.split(':')[0]


def main():
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    path, timeout = sys.argv[1], float(sys.argv[2])
    count = int(sys.argv[3]) if len(sys.argv) == 4 else 5
    with open(path, encoding='utf-8') as f:
        report = json.load(f)
    goals = []
    for goal in report:
        if goal.get('smoke') or not goal.get('passed'):
            continue
        tries = [(p.get('time', 0.0), name(p['prover']), bool(p.get('success')))
                 for p in goal.get('provers', [])]
        wins = [(t, n) for t, n, ok in tries if ok]
        if wins:
            t, winner = min(wins)
            others = [(n, tt, ok) for tt, n, ok in tries
                      if (tt, n) != (t, winner) and not (n == 'Qed' and not ok)]
            goals.append((t, winner, goal['goal'], others))
    goals.sort(key=lambda g: g[0], reverse=True)
    limit = timeout / 3
    print(f'proof-times: {len(goals)} proved goals (not counting smoke '
          f'tests); slowest {count} (timeout {timeout:g} s):')
    for t, winner, goal, others in goals[:count]:
        line = f'  {t:7.2f} s  {winner:9}  {goal}'
        if others:
            line += '  (also ran: ' + ', '.join(
                f'{n} {tt:.1f} s {"ok" if ok else "failed"}'
                for n, tt, ok in others) + ')'
        print(line)
    near = [g for g in goals if g[0] > limit]
    if near:
        print(f'proof-times: WARNING: {len(near)} goal(s) took over a third '
              f'of the timeout ({limit:g} s), so may time out on a slower '
              f'or busier machine; WP\'s tactics (-wp-auto) may still '
              f'prove them then, so check before acting:')
        for t, winner, goal, _ in near:
            print(f'  {t:7.2f} s  {winner:9}  {goal}')
    else:
        print(f'proof-times: OK, every goal took under a third of the '
              f'timeout ({limit:g} s).')


if __name__ == '__main__':
    main()
