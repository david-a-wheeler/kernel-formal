"""Replace the STUB proof of a lemma with a given proof script.
Usage: python3 -I prove-stub.py FILE NAME < script"""
import re, sys
p, name = sys.argv[1], sys.argv[2]
body = sys.stdin.read().rstrip('\n')
s = open(p).read()
m = re.search(r"(Lemma " + re.escape(name) + r" :.*?Proof\.[ ]*\n)(?:intros[^\n]*\n)?\(\* STUB(?:[^*]|\*(?!\)))*\*\)\nAdmitted\.", s, re.S)
if not m:
    sys.exit(f'no stub for {name} in {p}')
open(p, "w").write(s[:m.start()] + m.group(1).rstrip(" \n") + "\n" + body + "\nQed." + s[m.end():])
