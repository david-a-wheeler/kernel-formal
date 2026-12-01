#!/usr/bin/env python3
"""Run a command, stopping it if it uses too much memory in total.

Usage: tools/memwatch.py COMMAND [ARG...]

Our VM has little memory, and a runaway prover once exhausted it and
crashed the session. WP limits each prover (-wp-memlimit), but not
Frama-C itself, and not every prover may honor the limit. So this runs
COMMAND in its own session, sums the resident memory (RSS) of every
process in the session (Frama-C, Why3's server, the provers, coqc) every
0.2 s, and kills them all if the total passes the limit:
KF_MEM_MB megabytes (default 3000). On exit it prints the peak total to
stderr. Exits with COMMAND's status, or 137 if it was killed.

We track the session, not the process group, because Why3's server puts
each prover in a process group of its own (but in the same session).
"""
import os
import signal
import subprocess
import sys
import time


def session_pids(sid):
    """The ids of the processes in session sid."""
    pids = []
    for pid in os.listdir('/proc'):
        if not pid.isdigit():
            continue
        try:
            with open(f'/proc/{pid}/stat', encoding='utf-8') as f:
                stat = f.read()
            # Field 6 is the session; skip past "(comm)", which can
            # contain spaces.
            if int(stat.rsplit(')', 1)[1].split()[3]) == sid:
                pids.append(int(pid))
        except (OSError, ValueError, IndexError):
            continue  # The process exited while we looked.
    return pids


def rss_kb(pids):
    """Total VmRSS (kB) of the processes pids."""
    total = 0
    for pid in pids:
        try:
            with open(f'/proc/{pid}/status', encoding='utf-8') as f:
                for line in f:
                    if line.startswith('VmRSS:'):
                        total += int(line.split()[1])
                        break
        except (OSError, ValueError, IndexError):
            continue
    return total


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    limit_kb = int(os.environ.get('KF_MEM_MB', '3000')) * 1024
    proc = subprocess.Popen(sys.argv[1:], start_new_session=True)
    sid = proc.pid
    peak = 0
    killed = False
    while proc.poll() is None:
        rss = rss_kb(session_pids(sid))
        peak = max(peak, rss)
        if rss > limit_kb:
            killed = True
            print(f'memwatch: KILLED {sys.argv[1]}: its processes used '
                  f'{rss // 1024} MB, over the {limit_kb // 1024} MB limit '
                  f'(KF_MEM_MB)', file=sys.stderr)
            for sig in (signal.SIGTERM, signal.SIGKILL):
                for pid in session_pids(sid):
                    try:
                        os.kill(pid, sig)
                    except ProcessLookupError:
                        pass
                time.sleep(2)
            break
        time.sleep(0.2)
    status = proc.wait()
    print(f'memwatch: peak memory {peak // 1024} MB (limit '
          f'{limit_kb // 1024} MB)', file=sys.stderr)
    if killed:
        sys.exit(137)
    sys.exit(status if status >= 0 else 128 - status)


if __name__ == '__main__':
    main()
