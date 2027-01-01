#!/usr/bin/env python3
"""gen_calls.py SEED: a program of calls that share entries of the call table (PC<7:0>)
and of the instruction cache (PC<12:4>), whose procedures change, and whose lines
are evicted, or fetched ahead and not used, in between."""
import random, sys
R = random.Random(int(sys.argv[1])); seg = {}; used = set()
def put(a, text, size=48):
    if any(x in used for x in range(a, a + size)): return False
    used.update(range(a, a + size)); seg[a] = text; return True
procs = ['p%d' % i for i in range(5)]; body = ''
for p in procs:
    body += '%s:\t.word\t^x%x\n\tmull2\t#3, r0\n\taddl2\t#%d, r0\n%s\tret\n' % (p, R.choice([0, 0, 0, 0x4, 0xc, 0x3c]), R.randrange(1, 60), '\tnop\n' * R.randrange(12))
sites, others = [], []; low = [0x2000 + R.randrange(0x1f00) for _ in range(3)]
for i in range(R.randrange(5, 12)):
    a = R.choice(low) + R.choice([0, 0x100000, 0x200000]) + R.choice([0, 0, 0x2000, 0x4000]) + R.choice([0, 0, 0x100, 0x1000])
    n = 's%d' % i; how = R.random(); cnt = R.choice(['#0', '#0', '#2', 'r1'])
    pre = R.random() < .5                                 # what runs just before it leaves by an RSB
    if not put(a - 16, ('o%d:' % i + '\tnop\n' * 15 + '\trsb\n') if pre else '\t.blkb\t16\n', 16): continue
    if not put(a, '%s:%s\tcalls\t%s, %s\n\trsb\n' % (n, '\tpushl\tr0\n\tpushl\tr0\n' if cnt != '#0' else '', cnt, '(r6)' if how < .7 else '@#' + R.choice(procs) if how < .9 else '@(r8)')): continue
    if pre: others.append('o%d' % i)
    sites.append(n)
    for d in (0x2000, 0x4000):
        if put(a + d & ~15, 'e%d_%x:\trsb\n' % (i, d), 16): others.append('e%d_%x' % (i, d))
main = 'start:\tmovl\t#^x100000, sp\n\tclrl\tr0\n\tmovl\t#2, r1\n\tmoval\ttab, r8\n\tmoval\tp0, r6\n\tmovl\t#3, r11\nagain:\n'
while len(main) < 5000:
    if R.random() < .3: main += '\tmoval\t%s, r6\n' % R.choice(procs)
    if R.random() < .1: main += '\tmoval\t%s, tab\n' % R.choice(procs)
    s = R.choice(sites)
    for _ in range(R.randrange(1, 5)):
        main += '\tjsb\t@#%s\n' % s
        while R.random() < .3: main += '\tjsb\t@#%s\n' % R.choice(others)
main += '\tdecl\tr11\n\tbeql\tdone\n\tbrw\tagain\ndone:\thalt\n'
assert put(0x10000, main + 'tab:\t.long\tp0\n' + body, 0x2000)
print('\t.org\t^x1000\n\tjmp\t@#start')
for a in sorted(seg): print('\t.org\t^x%x\n%s' % (a, seg[a]), end='')
