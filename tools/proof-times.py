#!/usr/bin/env python3
"""Summarize proof times from WP's JSON report (-wp-report-json FILE).

Usage: tools/proof-times.py REPORT.json TIMEOUT [N]

Prints the N (default 5) slowest proved goals, with the prover that proved
each and how long it took, and warns about any goal whose time is over a
third of TIMEOUT (seconds), since it may time out on a slower or busier
machine. A goal's time is that of its fastest successful prover. Goals
that WP's tactics split into subgoals are reported as one goal by WP.
Always exits 0: this is information, not a pass/fail check.
"""
import json
import sys


def main():
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    path, timeout = sys.argv[1], float(sys.argv[2])
    count = int(sys.argv[3]) if len(sys.argv) == 4 else 5
    with open(path, encoding="utf-8") as f:
        report = json.load(f)
    times = []
    for goal in report:
        if goal.get("smoke") or not goal.get("passed"):
            continue
        wins = [(p.get("time", 0.0), p["prover"])
                for p in goal.get("provers", []) if p.get("success")]
        if wins:
            t, prover = min(wins)
            times.append((t, prover, goal["goal"]))
    times.sort(reverse=True)
    limit = timeout / 3
    print(f"proof-times: {len(times)} proved goals; slowest {count} "
          f"(timeout {timeout:g} s):")
    for t, prover, name in times[:count]:
        print(f"  {t:7.2f} s  {prover:16}  {name}")
    near = [x for x in times if x[0] > limit]
    if near:
        print(f"proof-times: WARNING: {len(near)} goal(s) took over a third "
              f"of the timeout ({limit:g} s); they may time out elsewhere.")
    else:
        print(f"proof-times: OK, every goal took under a third of the "
              f"timeout ({limit:g} s).")


if __name__ == "__main__":
    main()
