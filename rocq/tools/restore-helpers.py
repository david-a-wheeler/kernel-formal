"""Rebuild a realized WP file from Why3's merge output and the old port.

Usage: python3 -I restore-helpers.py MERGED OLD OUT

Why3's realize merge keeps proofs of current WP statements but turns
lemmas that are no longer WP statements into "Unused content" comments
(proof only, no statement). The remaining proofs still use them, so we
copy each such lemma (statement and proof) from the old port and insert it
before its first use. These are ordinary proved lemmas, so they add no
assumptions. We also rename Cint.<bitop> to the Cbits operation, since WP
33.0 moved the bit operations from Cint to Cbits, and stub proofs that
Why3 left empty with a marked Admitted.
"""
import re, sys

merged, oldf, out = sys.argv[1:4]
s = open(merged).read()
old = open(oldf).read().split('\n')
is_cbits = merged.endswith('Cbits.v')
bitops = ['lnot', 'land', 'lxor', 'lor', 'lsl', 'lsr', 'bit_testb', 'bit_test']

def block(lines, name):
    """Return the lines of NAME's definition (statement to Qed) or None."""
    head = re.compile(r'^(Lemma|Theorem|Fact|Remark|Corollary|Definition|Fixpoint)\s+'
                      + re.escape(name) + r'\b')
    for i, l in enumerate(lines):
        if head.match(l):
            j = i
            while lines[j].strip() not in ('Qed.', 'Defined.', 'Admitted.'):
                j += 1
            return lines[i:j+1]
    return None

# Drop the "Unused content" comments and remember their names.
unused = re.findall(r'\(\* Unused content named (\S+)', s)
s = re.sub(r'\(\* Unused content named \S+\n.*?\n \*\)\n?', '', s, flags=re.S)
if is_cbits:
    s = re.sub(r'\bCint\.(' + '|'.join(bitops) + r')\b', r'\1', s)
# Stub proofs Why3 left empty.
s, nstub = re.subn(r'(Proof\.\n(?:intros[^\n]*\n)?)\s*\nQed\.',
                   r'\1(* STUB: not yet proved *)\nAdmitted.', s)

lines = s.split('\n')
starts = re.compile(r'^(\(\* Why3 (goal|assumption) \*\)|Lemma |Theorem |Definition |'
                    r'Fixpoint |Ltac |Local Ltac |#\[global\] Hint |Hint |\(\*\* )')

def uses(lines, name):
    pat = re.compile(r'\b' + re.escape(name) + r'\b')
    for i, l in enumerate(lines):
        if pat.search(l) and not re.match(r'^(Lemma|Theorem|Definition|Fact)\s+'
                                          + re.escape(name) + r'\b', l):
            return i
    return None

restored, skipped = [], []
pending = [n for n in unused if not (not is_cbits and n in bitops)]
changed = True
while changed:
    changed = False
    for name in list(pending):
        i = uses(lines, name)
        if i is None:
            continue
        b = block(old, name)
        if b is None:
            skipped.append(name); pending.remove(name); continue
        if is_cbits:
            b = [re.sub(r'\bCint\.(' + '|'.join(bitops) + r')\b', r'\1', l) for l in b]
        k = i
        while not starts.match(lines[k]):
            k -= 1
        if lines[k].startswith(('Lemma', 'Theorem', 'Definition')) and k > 0 \
                and lines[k-1].startswith('(* Why3'):
            k -= 1
        lines[k:k] = ["(* Helper lemma, not one of WP's statements. *)"] + b + ['']
        restored.append(name); pending.remove(name); changed = True

# A helper inserted later may land before an earlier one that it uses, so
# move any restored helper that's used before its definition, until stable.
def helper_span(lines, name):
    head = re.compile(r'^(Lemma|Theorem|Fact|Remark|Corollary|Definition|Fixpoint)\s+'
                      + re.escape(name) + r'\b')
    for i, l in enumerate(lines):
        if head.match(l):
            j = i
            while lines[j].strip() not in ('Qed.', 'Defined.', 'Admitted.'):
                j += 1
            return i - 1, j + 2  # include the comment line and a blank line
    return None


moved = True
while moved:
    moved = False
    for name in restored:
        span = helper_span(lines, name)
        if span is None:
            continue
        i = uses(lines, name)
        if i is not None and i < span[0]:
            block_lines = lines[span[0]:span[1]]
            del lines[span[0]:span[1]]
            k = i
            while not starts.match(lines[k]):
                k -= 1
            if lines[k].startswith(('Lemma', 'Theorem', 'Definition')) and k > 0 \
                    and lines[k-1].startswith('(*'):
                k -= 1
            lines[k:k] = block_lines
            moved = True

open(out, 'w').write('\n'.join(lines))
print(f'{out}: stubbed {nstub} empty proofs; restored {len(restored)}: {" ".join(restored)}')
print(f'{out}: unused and not needed: {" ".join(pending)}')
if skipped:
    print(f'{out}: needed but not in old port: {" ".join(skipped)}')
