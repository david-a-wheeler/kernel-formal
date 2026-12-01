"""Replace the proof enclosing LINE in FILE with a marked Admitted stub.
The old proof script is kept in a comment for reference.
Usage: python3 -I stub-at.py FILE LINE"""
import sys
f, line = sys.argv[1], int(sys.argv[2])
ls = open(f).read().split('\n')
i = line - 1
s = i
while not ls[s].strip().startswith('Proof'):
    t = ls[s].lstrip()
    if s < i and (t.startswith(('Ltac', 'Local Ltac', 'Lemma', 'Theorem',
                                'Definition', 'Fact'))
                  or t.rstrip() in ('Qed.', 'Defined.', 'Admitted.')):
        sys.exit(f'{f}:{line}: error is not inside a proof')
    s -= 1
e = i
while ls[e].strip() not in ('Qed.', 'Defined.', 'Admitted.'):
    e += 1
if ls[e].strip() == 'Defined.':
    sys.exit(f'{f}:{line}: refusing to stub a Defined (transparent) proof')
old = '\n'.join(ls[s+1:e]).replace('(*', '( *').replace('*)', '* )')
name = next(l for l in reversed(ls[:s]) if l.split()[:1] in (['Lemma'], ['Theorem'], ['Definition'], ['Fact'], ['Remark'], ['Corollary'])).split()[1]
ls[s+1:e+1] = ['(* STUB: old proof fails; old script was:', old, '*)', 'Admitted.']
open(f, 'w').write('\n'.join(ls))
print(f'stubbed {name} ({f}:{line})')
