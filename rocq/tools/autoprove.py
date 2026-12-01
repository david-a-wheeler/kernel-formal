"""Try to prove realization stubs automatically with a fixed tactic portfolio.

Usage: python3 -I autoprove.py COQWP_DIR LOG

For each stub (a proof marked "STUB" ending in Admitted) in Qed.v, Cint.v,
and Cbits.v, build candidate tactics from the templates below. Pass 1
replaces every stub with
    first [ (idtac "AP-TRY|name|k"; timeout T (solve [ cand_k ])) | ...
          | idtac "AP-FAIL|name" ].  Admitted.
and builds once; the last AP-TRY printed for a stub without AP-FAIL is the
candidate that proved it. Pass 2 writes each winner as an ordinary proof
ending in Qed (no timeout, so the result is deterministic), leaves the other
stubs as they were, and builds again to confirm. Results go to LOG.
"""
import atexit, os, re, signal, subprocess, sys, time

coqwp, logf = sys.argv[1], sys.argv[2]
FILES = ['Qed.v', 'Cint.v', 'Cbits.v']
TIMEOUT = 20

# (template, file restriction or None). Placeholders:
#  {fn}    lemma name before "'def" (e.g., eqb for eqb'def)
#  {conv}  Cint conversion/range names in the statement (to_uint8, is_sint8, ...)
#  {ops}   Cbits operations in the statement (land, lor, ...)
#  {base}  for X_closure: the sibling lemma X (must already be defined)
#  {T}     for is_T_*_closure: the integer type (uint8, ...)
# A candidate is skipped if a placeholder is empty or a named Ltac/lemma
# isn't defined before the stub.
CANDIDATES = [
    ('intros; lia', None),
    ('intros; auto with zarith', None),
    ('intros; repeat split; intros; lia', None),
    # Qed: boolean reflections of decision procedures.
    ('intros; unfold {fn}; repeat match goal with |- context [if ?c then _ else _] => destruct c end;'
     ' split; intros; first [reflexivity | exfalso; tauto | tauto]', 'Qed.v'),
    ('intros; unfold {fn}; split; intros; [apply Z.ltb_lt | apply Z.ltb_ge]; lia', 'Qed.v'),
    ('intros; unfold {fn}; split; intros; [apply Z.leb_le | apply Z.leb_gt]; lia', 'Qed.v'),
    # Cint: everything is to_range arithmetic modulo a constant.
    ('intros; unfold {conv} in *; unfold to_range in *; repeat split; intros;'
     ' Z.div_mod_to_equations; lia', 'Cint.v'),
    ('intros; unfold {conv} in *; unfold Cint.to_range in *; repeat split; intros;'
     ' Z.div_mod_to_equations; lia', 'Cbits.v'),
    # Cbits: algebra of the bit operations, via Zbits.
    ('intros; first [apply Zbits.land_assoc | apply Zbits.land_commut | apply Zbits.lor_assoc'
     ' | apply Zbits.lor_commut | apply Zbits.lxor_assoc | apply Zbits.lxor_commut]', 'Cbits.v'),
    ('intros; unfold {ops}; first [rewrite <- Zbits.land_assoc, Zbits.land_idemp'
     ' | rewrite <- Zbits.lor_assoc, Zbits.lor_idemp]; reflexivity', 'Cbits.v'),
    ('intros; unfold {ops}; Zbits.auto_zbits', 'Cbits.v'),
    ('intros; rewrite <- {base} by assumption; apply Cint.is_to_{T}', 'Cbits.v'),
    # Range closures, straight from Zbits' range lemmas (WP states each
    # closure before the sibling lemma, so we can't use the sibling).
    ('intros x y Rx Ry; unfold {ops}; unfold Cint.{IS} in *;'
     ' apply (Zbits.Z_bitwise_in_uint_range {f} {n}%nat x y Rx Ry); reflexivity', 'Cbits.v'),
    ('intros x y Rx Ry; unfold {ops}; unfold Cint.{IS} in *;'
     ' apply (Zbits.Z_bitwise_in_sint_range {f} {nm1}%nat x y Rx Ry)', 'Cbits.v'),
    ('intros x y Ry Rx; unfold {ops}; unfold Cint.{IS} in *;'
     ' split; [apply Zbits.lsr_lower_bound | apply Zbits.lsr_upper_bound]; lia', 'Cbits.v'),
    # Conversions of lnot, which WP 33.0 defines as -x - 1.
    ('intros; unfold {ops} in *; unfold {conv} in *; unfold Cint.to_range in *;'
     ' repeat split; intros; Z.div_mod_to_equations; lia', 'Cbits.v'),
]

CONV = re.compile(r'\b(?:Cint\.)?((?:to|is)_(?:u|s)int\d+|to_bool|is_bool)\b')
OPS = re.compile(r'\b(lnot|land|lor|lxor|lsl|lsr)\b')
STUB = re.compile(r'Proof\.[ ]*\n((?:intros?[^\n]*\n)?)\(\* STUB(?:[^*]|\*(?!\)))*\*\)\nAdmitted\.')
HEAD = re.compile(r'^(?:Lemma|Theorem|Remark|Fact|Corollary) (\S+)', re.M)


def stubs(s):
    """Yield (match, name, statement) for each stub in file text s."""
    for m in STUB.finditer(s):
        h = list(HEAD.finditer(s, 0, m.start()))[-1]
        yield m, h.group(1), s[h.start():m.start()]


def defined_before(s, pos, name):
    pat = r'^(?:Local )?Ltac ' + re.escape(name) + r'\b|^(?:Lemma|Theorem|Remark|Definition) ' + re.escape(name) + r'\b'
    m = re.search(pat, s, re.M)
    return m is not None and m.start() < pos


def candidates(fname, s, pos, name, stmt):
    out = []
    short = name.split('.')[-1]
    conv = sorted(set(CONV.findall(stmt)))
    if fname == 'Cbits.v':
        conv = ['Cint.' + c for c in conv]
    ops = sorted(set(OPS.findall(stmt.split(':', 1)[1] if ':' in stmt else stmt)))
    base, T = '', ''
    m = re.match(r'(is_((?:u|s)int\d+)_\w+)_closure$', short)
    if m and defined_before(s, pos, m.group(1)):
        base, T = m.group(1), m.group(2)
    IS, f, n, nm1 = '', '', '', ''
    m = re.match(r'is_((u|s)int)(\d+)_(land|lor|lxor|lsr|lnot)', short)
    if m:
        IS = f'is_{m.group(1)}{m.group(3)}'
        n, nm1 = m.group(3), str(int(m.group(3)) - 1)
        f = {'land': 'andb', 'lor': 'orb', 'lxor': 'xorb'}.get(m.group(4), '')
    vals = {'fn': short.split("'")[0] if "'" in short else '', 'conv': ', '.join(conv),
            'ops': ', '.join(ops), 'base': base, 'T': T, 'IS': IS, 'f': f,
            'n': n, 'nm1': nm1}
    for tmpl, only in CANDIDATES:
        if only and only != fname:
            continue
        need = re.findall(r'\{(\w+)\}', tmpl)
        if any(not vals[k] for k in need):
            continue
        out.append(tmpl.format(**vals))
    return out


# A normal full build peaks at about 450 MB; AUTOPROVE_MEM_MB overrides.
MEM_LIMIT_KB = int(os.environ.get('AUTOPROVE_MEM_MB', '1200')) * 1024


def coqc_rss():
    """Yield (pid, VmRSS in kB) for this user's coqc processes."""
    for d in os.listdir('/proc'):
        if not d.isdigit():
            continue
        try:
            st = open(f'/proc/{d}/status').read()
        except OSError:
            continue
        if re.search(r'^Name:\s+coqc$', st, re.M) and \
           re.search(r'^Uid:\s+%d\b' % os.getuid(), st, re.M):
            m = re.search(r'^VmRSS:\s+(\d+) kB', st, re.M)
            if m:
                yield int(d), int(m.group(1))


def build():
    """Run make; kill any coqc over MEM_LIMIT_KB (a runaway candidate tactic
    could otherwise exhaust the VM's memory). Returns (rc, output, killed)."""
    outf = f'{coqwp}/,autoprove-build.out'
    killed = False
    with open(outf, 'w') as fh:
        p = subprocess.Popen(['make', '-f', 'Makefile.coq'], cwd=coqwp,
                             stdout=fh, stderr=subprocess.STDOUT)
        while p.poll() is None:
            for pid, rss in coqc_rss():
                if rss > MEM_LIMIT_KB:
                    os.kill(pid, signal.SIGKILL)
                    killed = True
            time.sleep(0.2)
    out = open(outf).read()
    os.remove(outf)
    return p.returncode, out, killed


texts = {f: open(f'{coqwp}/{f}').read() for f in FILES}
if any('AP-TRY' in t for t in texts.values()):
    sys.exit('autoprove: files contain discovery text from an interrupted run; '
             'restore them (e.g., git checkout) first')

# Until pass 2 writes the final proofs, put the original files back on any
# exit (including errors, Ctrl-C, and SIGTERM).
restore_needed = True


def restore():
    if restore_needed:
        for f in FILES:
            open(f'{coqwp}/{f}', 'w').write(texts[f])


atexit.register(restore)
for sig in (signal.SIGINT, signal.SIGTERM):
    signal.signal(sig, lambda *_: sys.exit('autoprove: interrupted'))
cands = {}  # (file, name) -> list of candidate tactics

# Pass 1: discovery. Each branch is on its own line, so if a candidate
# doesn't even parse (e.g., names something unavailable at that point), the
# error's line number tells us which one; drop it and retry.
for f in FILES:
    s = texts[f]
    for m, name, stmt in stubs(s):
        cands[(f, name)] = candidates(f, s, m.start(), name, stmt)


def discovery_text(f):
    s = texts[f]
    parts, last, where = [], 0, {}
    for m, name, stmt in stubs(s):
        cs = cands[(f, name)]
        branches = [f'(idtac "AP-TRY|{name}|{k}"; timeout {TIMEOUT} (solve [ {c} ]))'
                    for k, c in enumerate(cs)] + [f'idtac "AP-FAIL|{name}"']
        parts.append(s[last:m.start()])
        first_line = ''.join(parts).count('\n') + 2  # line of the first branch
        where[name] = (first_line, len(cs))
        parts.append('Proof.\nfirst [ ' + '\n  | '.join(branches) + ' ].\nAdmitted.')
        last = m.end()
    parts.append(s[last:])
    return ''.join(parts), where


t0 = time.time()
dropped = 0
while True:
    wheres = {}
    for f in FILES:
        txt, wheres[f] = discovery_text(f)
        open(f'{coqwp}/{f}', 'w').write(txt)
    rc, out, killed = build()
    if rc == 0:
        break
    if killed:  # drop the candidate that was running (the last one announced)
        tries = re.findall(r'^AP-TRY\|(.*)\|(\d+)$', out, re.M)
        if not tries:
            sys.exit('autoprove: coqc killed for memory before any candidate ran')
        name, k = tries[-1][0], int(tries[-1][1])
        f = next(f for (f, n) in cands if n == name)
        print(f'autoprove: dropping memory-hungry candidate {k} for {name}')
        del cands[(f, name)][k]
        dropped += 1
        continue
    m = re.search(r'File "\./(\w+\.v)", line (\d+)', out)
    hit = None
    if m and m.group(1) in wheres:
        line = int(m.group(2))
        for name, (fl, n) in wheres[m.group(1)].items():
            if fl <= line < fl + n:
                hit = (m.group(1), name, line - fl)
    if hit is None:
        for f in FILES:
            open(f'{coqwp}/{f}', 'w').write(texts[f])
        print(out[-3000:])
        sys.exit('autoprove: discovery build failed outside any candidate')
    del cands[(hit[0], hit[1])][hit[2]]
    dropped += 1
t1 = time.time()
for f in FILES:  # always restore the originals before deciding anything
    open(f'{coqwp}/{f}', 'w').write(texts[f])

tried, failed = {}, set()
for line in out.splitlines():
    if line.startswith('AP-TRY|'):
        _, name, k = line.split('|')
        tried[name] = int(k)
    elif line.startswith('AP-FAIL|'):
        failed.add(line.split('|')[1])
wins = {name: k for name, k in tried.items() if name not in failed}

# Pass 2: write winners as plain proofs.
restore_needed = False
for f in FILES:
    s = texts[f]
    parts, last = [], 0
    for m, name, stmt in stubs(s):
        parts.append(s[last:m.start()])
        if name in wins:
            parts.append('Proof.\n  ' + cands[(f, name)][wins[name]] + '.\nQed.')
        else:
            parts.append(m.group(0))
        last = m.end()
    parts.append(s[last:])
    open(f'{coqwp}/{f}', 'w').write(''.join(parts))
rc2, out2, _ = build()
t2 = time.time()

with open(logf, 'w') as log:
    log.write(f'discovery {t1 - t0:.0f}s ({dropped} unparsable candidates dropped), '
              f'confirm build {t2 - t1:.0f}s, confirm rc={rc2}\n')
    for (f, name), cs in cands.items():
        if name in wins:
            log.write(f'PROVED {f} {name}: {cs[wins[name]]}\n')
        else:
            log.write(f'OPEN   {f} {name} ({len(cs)} candidates)\n')
print(f'autoprove: {len(wins)} of {len(cands)} stubs proved; confirm build rc={rc2}; '
      f'{t2 - t0:.0f}s; details in {logf}')
if rc2 != 0:
    print(out2[-2000:])
    sys.exit(1)
