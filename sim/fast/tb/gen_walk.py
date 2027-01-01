#!/usr/bin/env python3
"""Random instruction streams for fe_walk and the components it must find,
built from the instruction formats (not from the RTL's tables)."""
import random, sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', 'rtl', 'cpu', 'fast'))
import gen_optags as G
OPT = G.OPTABLE; SZB = dict(b=1, w=2, l=4, f=4, q=8, d=8, g=8)
R = random.Random(int(sys.argv[1])); N = int(sys.argv[2])
fast = sorted((c, [x for x in sp]) for n, (c, sp) in OPT.items() if n in G.FAST)
slow = [c for c in range(256) if not G.info(c)[0]]
def rb(n): return [R.randrange(256) for _ in range(n)]
def spec(acc, size):
    """-> list of (bytes, spec?, index?, imm?, immq)"""
    out = []; k = R.random()
    if k < .12:
        out.append(([0x40 | R.randrange(15)], 1, 1, 0, 0)); k = .5 + R.random() / 2
    if acc in 'rv' and k < .12 + .1: 
        if R.random() < .5: out.append(([R.randrange(64)], 1, 0, 0, 0))
        else:
            out.append(([0x8F], 1, 0, 0, 0))
            if size == 8: out += [(rb(4), 0, 0, 1, 1), (rb(4), 0, 0, 1, 2)]
            else: out.append((rb(size), 0, 0, 1, 0))
        return out
    if k < .5: out.append(([0x50 | R.randrange(15)], 1, 0, 0, 0)); return out
    m = R.choice([6, 7, 8, 9, 0xA, 0xB, 0xC, 0xD, 0xE, 0xF, 0x9F, 0xAF, 0xCF, 0xEF, 0xA, 0xA])
    if m == 0x9F: b = [0x9F] + rb(4)
    elif m > 15: b = [m] + rb({0xA: 1, 0xC: 2, 0xE: 4}[m >> 4])
    else:
        b = [m << 4 | R.randrange(15)]
        if m >= 0xA: b += rb({5: 1, 6: 2, 7: 4}[m >> 1])
    out.append((b, 1, 0, 0, 0)); return out
f = open(sys.argv[3], 'w')
for prog in range(N):
    pc = start = R.randrange(1 << 28) * 16 + R.randrange(16) & 0xffffffff
    mem = []; comps = []
    for _ in range(R.randrange(1, 60)):
        c, sp = R.choice(fast); num = 0; pend = [c]; first = 1; mine = []
        for s in sp:
            if s[0] == 'b': pend_d = rb(1 if s[1] == 'b' else 2); parts = [(pend_d, 0, 0, 0, 0)]; disp = 1
            else: parts = spec(s[0], SZB[s[1]]); disp = 0
            for b, sb, ix, im, iq in parts:
                mine.append([first, 0, 0, sb, ix, im, disp, iq, num, pend + b, len(pend)]); pend = []; first = 0
            if not disp: num += 1
        if not sp: mine.append([1, 0, 0, 0, 0, 0, 0, 0, 0, pend, 1])
        mine[-1][1] = 1; comps += mine
    comps.append([1, 1, 1, 0, 0, 0, 0, 0, 0, [R.choice(slow)], 1])
    for c in comps: mem += c[9]
    f.write('P %x %d %d\n' % (start, len(mem), len(comps))); f.write(' '.join('%02x' % b for b in mem) + '\n')
    for fi, la, sl, sb, ix, im, di, iq, nu, b, nop in comps:
        rest = b[nop:]; s = rest[0] if sb else 0; d = rest[1:] if sb else rest
        f.write('%d %d %d %d %d %d %d %d %d %x %x %x %d %d\n' % (fi, la, sl, sb, ix, im, di, iq, nu, b[0], s,
                int.from_bytes(bytes(d), 'little'), len(d), len(b)))
