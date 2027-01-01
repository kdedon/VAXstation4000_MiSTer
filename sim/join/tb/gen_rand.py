#!/usr/bin/env python3
"""gen_rand.py SEED OUT.bin [map] [EPISODES]: a random program for tb_join -l, loaded at 0, started at 10000.

Every exception and interrupt goes to a handler that loads all registers and
the PSL from a table and jumps into the random code again. Registers mostly
point into data; code and tables are from 10000 to 60000 (NOCODE).

map: with translation. The handler runs in system space (80011000), the random
code in P0. The data pages are seen from P0, P1 and system space in different
orders, with random protection, valid and modify bits, the code's from two
copies. Before each episode a longword of the second copy and, one time in
three, a page table entry change; now and then all registers are set again.
KINDS: the instructions that a third of all are."""
import os, random, struct, sys
here = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(here, '..', '..', '..', 'tools'), os.path.join(here, '..', '..', '..', 'rtl', 'cpu', 'fast')]
from vax_optable import OPTABLE
from gen_ctl import T
SZ = dict(b=1, w=2, l=4, f=4, q=8, d=8, g=8, h=16, o=16, v=1)
OPS = {}
for n, (c, s) in OPTABLE.items(): OPS.setdefault(c, s)
START, SCB, CODE, TAB, PCS, DATA, DLEN = 0x10000, 0x30000, 0x12000, 0x40000, 0x50000, 0x100000, 0x20000
K, JV, HSTK, KSTK, ISTK = 0x81000, 0x81004, 0x82000, 0x83000, 0x84000
R = random.Random(int(sys.argv[1])); MAP = 'map' in sys.argv[3:]; NEP = int(sys.argv[-1]) if sys.argv[-1].isdigit() and len(sys.argv) > 3 else 250
rb = R.randrange
CODE2 = 0x62000                                         # the same pages in another order
SPT, P0T, P1T, PTV, MUT, S0 = 0x138000, 0x130000, 0x13C000, 0x80150000, 0x58000, 0x80000000 * MAP
P0L, SL, P1L = 0x900, 0xB00, 0x1FFF00
mem = bytearray(0x140000)
def put(a, b): mem[a:a + len(b)] = b
def l(v): return struct.pack('<I', v & 0xFFFFFFFF)
def w(v): return struct.pack('<H', v & 0xFFFF)
abso = lambda a: b'\x9f' + l(a + S0)
imm = lambda v: b'\x8f' + l(v)
simm = lambda v: imm(v + S0)
H = 0x11000
mtpr = lambda v, n: b'\xda' + imm(v) + bytes([n])
regs = b''.join(mtpr(v, n) for v, n in ((SPT, 12), (SL, 13), (PTV, 8), (P0L, 9), (PTV + P1T - P0T - 4 * P1L, 10), (P1L, 11), (1, 56)))
put(START, mtpr(SCB, 17) + (regs if MAP else b'') + b'\x17' + abso(H))
h = b'\xd0' + simm(HSTK) + b'\x5e'                       # movl #HSTK,sp
h += b'\xda\x1f\x12'                                    # mtpr #31,#ipl
h += b'\xd6' + abso(K) + b'\xd0' + abso(K) + b'\x51'    # incl @#K; movl @#K,r1
h += b'\xd1\x51' + imm(NEP) + b'\x19\x01\x00'           # cmpl r1,#NEP; blss .+3; halt
if MAP:
    h += b'\x78\x05\x51\x53\xc0' + simm(MUT) + b'\x53'   # ashl #5,r1,r3; addl2 #MUT,r3
    pt = b'\xd0\x63\x54\xd0\xa3\x04\x64\xda\xa3\x08\x8f' + l(58)   # movl (r3),r4; movl 4(r3),(r4); mtpr 8(r3),#tbis
    h += b'\xe9\xa3\x18' + bytes([len(pt)]) + pt             # blbc 24(r3),.+
    h += b'\xd0\xa3\x10\x54\xd0\xa3\x14\x64'                 # movl 16(r3),r4; movl 20(r3),(r4)
    h += b'\xe9\xa3\x0c' + bytes([len(regs)]) + regs         # blbc 12(r3),.+
h += b'\xd0\x41' + abso(PCS) + abso(JV)                 # movl @#PCS[r1],@#JV
h += b'\x78\x06\x51\x52\xc0' + simm(TAB) + b'\x52'       # ashl #6,r1,r2; addl2 #TAB,r2
h += b'\xdd' + imm(0x001F0000)                          # pushl #psl: kernel stack, IPL 31
c1 = H + len(h) + 6 + 1; h += b'\xdd' + simm(c1) + b'\x02'
h += b'\xd0' + simm(KSTK) + b'\x5e\xda' + simm(ISTK) + b'\x04'
h += b'\xdd\xa2\x3c'                                    # pushl 60(r2)
c2 = H + len(h) + 6 + 1; h += b'\xdd' + simm(c2) + b'\x02'
h += b'\xd0\xa2\x38\x5e'                                # movl 56(r2),sp: first, an interrupt may come
for r in range(4, 14, 2): h += bytes([0x7d, 0xa2, 4 * r, 0x50 + r])
h += b'\xd0\xa2\x0c\x53\x7d\x62\x50\xd0\xa2\x08\x52\x17\xff' + l(0); jd = H + len(h)
h = h[:-4] + l(JV - jd)                                 # jmp @JV
put(H, h)
for v in range(0, 0x400, 4): put(SCB + v, l(S0 + H | (v in (4, 8))))
def ptr():
    a = DATA + rb(DLEN - 512); k = rb(10) if MAP else 9
    return a if k > 3 else a + S0 if k > 1 else a - DATA + 0x7FFE0000
def val():
    k = rb(40)
    return ptr() & ~3 if k < 20 else ptr() if k < 28 else rb(64) if k < 36 else -rb(64) if k < 37 else R.getrandbits(32) if k < 39 else 1 << R.choice([*range(15), *range(21, 32)])
data = bytearray(R.randbytes(DLEN))
for i in range(0, DLEN, 4):
    if rb(5): data[i:i + 4] = l(val())
put(DATA, data); put(0, data[:0x10000])
fast = [o for o in T if o in OPS and o not in (0xDA, 0xDB, 0x04)]
slow = [o for o in OPS if o not in T and o not in (0, 2, 3, 6, 7, 0xFC, 0xB8, 0xBC, 0xBD, 0xBE, 0xBF) and o < 256]
ext = [o for o in OPS if o > 255]
bias = [[], [0xC4, 0xC5, 0x78, 0x9C, 0xC6, 0x12, 0x13, 0x14, 0xF5, 0xE8, 0xD1], [0xEC, 0xED, 0xEE, 0xEF, 0x2C, 0x7C, 0x7D, 0x70, 0x7E, 0xF0, 0xEA],
        [0xFB, 0xDD, 0x10, 0x30, 0x16, 0x05, 0xD0, 0xBB, 0xBA], [0xD0, 0xC0, 0xD6, 0x90, 0xB0, 0xD4]][int(sys.argv[1]) % 5]
if 'KINDS' in os.environ: bias = [OPTABLE[n][0] for n in os.environ['KINDS'].split()]
pslow = R.choice([2, 10, 30]); code = bytearray(); calls, procs, entry = [], [], []
def spec(s, op, i):
    ac, sz = s[0], SZ[s[1]]; k = rb(100); rn = rb(15) if rb(3) else rb(4)
    if op in (0x28, 0x29, 0x2A, 0x2B, 0x2C, 0x2D, 0x2E, 0x2F, 0x39, 0x3A, 0x3B, 8, 9, 0x0B, *range(0x20, 0x28), *range(0x34, 0x39), 0xF8, 0xF9) and s == 'rw' and rb(25):
        return bytes([rb(64)]) if rb(3) else b'\x8f' + w(rb(300) if rb(10) else rb(4200))
    if op in (0xBA, 0xBB) and rb(4): return b'\x8f' + w(R.getrandbits(14) & R.getrandbits(14) or 1) if rb(3) else bytes([1 + rb(63)])
    if op in (0x2C,) and i in (0, 2) and rb(4): return b'\0'
    if 0xEA <= op <= 0xF0 and s[0] == 'r' and s[1] in 'bl' and i < (3 if op == 0xF0 else 2) and rb(4) and not (op == 0xF0 and i == 0): return bytes([rb(33)])
    if op >= 0xE0 and op < 0xE8 and i == 0 and rb(4): return bytes([rb(32)])
    if ac == 'a' and op in (0x16, 0x17): calls.append((len(code), 0, 1)); return b'\xcf' + w(0)
    if ac == 'a' and op in (0xFA, 0xFB) and i == 1: calls.append((len(code), 1, 1)); return b'\xcf' + w(0)
    if op == 0xFB and i == 0 and rb(6): return bytes([rb(5)])
    if k < 12 and ac == 'r': return bytes([rb(64)])
    if k < 45 and ac != 'a': return bytes([0x50 | min(rn, 13 if sz == 8 else 10 if sz == 16 else 14)])
    if k < 50 and ac == 'r': return b'\x8f' + (l(val()) + R.randbytes(12))[:sz]
    o = b''
    if k < 56: o = bytes([0x40 | rn]); rn = rb(15)
    md = 6 + rb(3) if rb(2) else 6 + rb(10)
    if rb(12) == 0 and md >= 9: rn = 15; md = md if ac == 'r' else R.choice([9, 14])
    o += bytes([md << 4 | rn])
    if md == 9 and rn == 15: o += l(ptr())
    if md >= 10:
        z = 1 if md < 12 else 2 if md < 14 else 4; v = rb(64) if rb(3) else rb(256) - 128
        if rn == 15 and z == 4: v = ptr() - (CODE + len(code) + len(o) + 4)
        o += l(v)[:z]
    return o
while len(code) < 5000:
    if rb(25) == 0:                                     # a procedure
        code += b'\x11\x02'; procs.append(len(code)); code += w(R.getrandbits(16) & R.choice([0, 0xC00F, 0xFFF, 0x3C, 0xFFFF, 0xCFFF]))
    k = rb(200); entry.append(len(code))
    if k < 2: code += b'\xdd' + imm((rb(4) == 0) * rb(16) << 4 | rb(16)); code += b'\xdf\xaf\x01\x02'; continue     # pushl psl; pushal .+1; rei
    if k < 4 : code += bytes([R.choice([0xB8, 0xB9]), rb(64) if rb(3) == 0 else rb(16)]); continue
    if k < 5: code += bytes([R.choice([2, 3, 0xFC, 0xBC, 0xBD, 0xBE, 0xBF]), rb(64)]); continue
    if k < 12:
        if rb(3): code += b'\xda' + (bytes([rb(32)]) if rb(4) else spec('rl', 0, 0)) + bytes([R.choice([18, 18, 18, 18, 20, 20, 2, 1, 3, *([57] * MAP)])])
        else: code += b'\xdb' + bytes([R.choice([18, 18, 2, 2, 1, 3, 0, 17, 21, 62])]) + spec('wl', 0, 1)
        continue
    if MAP and k == 15 and rb(2): code += b'\xda' + spec('rl', 0, 0) + b'\x8f' + l(R.choice([8, 9, 10, 11, 56, 58, 58, 58, 63])); continue
    if k < 15 : code += b'\x04'; continue
    op = R.choice(bias) if bias and rb(3) == 0 else R.choice(slow) if rb(100) < pslow else R.choice(ext) if rb(400) < pslow else R.choice(fast)
    if op > 255: code += bytes([op >> 8])
    code += bytes([op & 255])
    for i, s in enumerate(OPS[op]):
        if s[0] == 'b': d = rb(30) if rb(5) else -rb(60); code += struct.pack('<h', d)[:SZ[s[1]]]
        else:
            code += spec(s, op, i)
    if op in (0x8F, 0xAF, 0xCF): code += b''.join(w(rb(60)) for _ in range(rb(6)))
for a, pr, n in calls:
    t = R.choice(procs) if pr and procs and rb(20) else R.choice(entry); code[a + 1:a + 3] = w(t - (a + 3))
code += b'\x03' * 400
put(CODE, code)
TR = R.choice([30, 30, 2])                              # one episode in TR with T set
for e in range(NEP + 1):
    for r in range(15): put(TAB + 64 * e + 4 * r, l(ptr() & ~3 if r > 12 and rb(20) else val()))
    psl = 0
    if rb(2 if MAP else 6) == 0: m = rb(4); psl = m << 24 | m << 22
    elif rb(3) == 0: psl = rb(32) << 16
    put(TAB + 64 * e + 60, l(psl | rb(16) | (rb(6) == 0) * (rb(8) << 5) | (rb(TR) == 0) * 16)); put(PCS + 4 * e, l(CODE + (R.choice(entry) if rb(10) else rb(4000))))
def pte(pfn, wild=5):
    if rb(200) == 0: pfn = 0x10000 + rb(0x1000)
    v, m, p = 1, rb(3) > 0, 4
    if rb(100) < wild: v = rb(2)
    if rb(100) < wild: p = rb(16)
    return v << 31 | p << 27 | m << 26 | pfn
if MAP:
    data = [0x800 + i for i in range(DLEN >> 9)]
    def perm():
        p = data[:]; R.shuffle(p)
        for _ in range(8): p[rb(len(p))] = R.choice(p)
        return p
    for i in range(12): put(CODE2 + 512 * i, mem[CODE + 512 * ((i + 3) % 12):CODE + 512 * ((i + 3) % 12) + 512])
    def cpte(v):                                        # code: read only, some of it not for all modes, one of two versions
        q = v - (CODE >> 9); e = pte((CODE2 >> 9) + q if 0 <= q < 12 and rb(3) == 0 else v, 2)
        return e & ~(15 << 27) | (R.choice([3, 7, 11]) if rb(4) == 0 else 15) << 27
    p0 = {v: cpte(v) for v in range(0x80, 0x300)}; p0.update({v: pte(v) for v in range(0x80)})
    p0.update({0x800 + i: pte(f, 12) for i, f in enumerate(perm())})
    sp = {v: 1 << 31 | 14 << 27 | 1 << 26 | v for v in range(0x800)}; sp.update({v: 1 << 31 | 2 << 27 | 1 << 26 | v for v in range(0x980, 0xA00)})
    sp.update({0x800 + i: pte(f, 12) for i, f in enumerate(perm())}); sp.update({(PTV >> 9 & 0x1FFFFF) + i: 1 << 31 | 2 << 27 | 1 << 26 | (P0T >> 9) + i for i in range(0x80)})
    p1 = {i: pte(f, 12) for i, f in enumerate(perm())}
    for t, d in ((P0T, p0), (SPT, sp), (P1T, p1)):
        for v, e in d.items(): put(t + 4 * v, l(e))
    for e in range(NEP + 1):
        k = rb(20); f = rb(12) == 0; i = rb(256)
        if k < 6: a, n, t = P0T + 4 * (0x800 + i), pte(0x800 + rb(256), 15), DATA + 512 * i
        elif k < 10: a, n, t = SPT + 4 * (0x800 + i), pte(0x800 + rb(256), 15), S0 + DATA + 512 * i
        elif k < 13: a, n, t = P1T + 4 * i, pte(0x800 + rb(256), 15), 0x7FFE0000 + 512 * i
        elif k < 18: i = rb(12); a, n, t = P0T + 4 * (0x90 + i), cpte(0x90 + i), 512 * (0x90 + i)
        else:                                           # a page of the P0 or P1 table
            i = R.choice([*range(16, 18), *range(0x60, 0x62)]); f = True
            a, n, t = SPT + 4 * ((PTV >> 9 & 0x1FFFFF) + i), rb(3) and 1 << 31 | 2 << 27 | 1 << 26 | (P0T >> 9) + i or 2 << 27 | (P0T >> 9) + i, 0
        # and the second copy of the code, or data, is written
        k = rb(3)
        put(MUT + 32 * e, l(S0 + a) + l(n) + l(t) + l(f) + l(S0 + (CODE2 + rb(6100) & ~3 if k else DATA - 4096)) + (mem[CODE + (q := rb(6000)):][:4]) + l(rb(3) == 0 or f))
open(sys.argv[2], 'wb').write(mem)
