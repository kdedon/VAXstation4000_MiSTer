#!/usr/bin/env python3
"""gen_half.py SEED OUT.bin [map] [EPISODES]: programs for tb_join -l about instructions stopped
half way and begun again; used as gen_rand.py is (rand.sh, GEN=gen_half.py). Always with translation.

Each episode has its own pages: four of data in a row and two of code, some of them not
valid. One to three instructions with several effects lie around the ends of the pages:
target, stack or frame over an end, operands (stepped, deferred, indexed, one register more
than once) inside or next to what the instruction writes. A translation not valid is made
valid and the instruction goes on; every other exception begins the next episode.
KINDS: the instructions that half of all are."""
import os, random, struct, sys
here = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(here, '..', '..', '..', 'tools')]
from vax_optable import OPTABLE
SZ = dict(b=1, w=2, l=4, f=4, q=8, d=8, g=8, h=16, o=16, v=1)
R = random.Random(int(sys.argv[1])); rb = R.randrange; NEP = int(sys.argv[-1]) if sys.argv[-1].isdigit() and len(sys.argv) > 3 else 200
START, SCB, TAB, PCS = 0x10000, 0x30000, 0x40000, 0x50000
K, JV, HSTK, KSTK, ISTK = 0x81000, 0x81004, 0x82000, 0x83000, 0x84000
SPT, P0T, PTV, S0, P0L, SL, FR = 0x138000, 0x130000, 0x80150000, 0x80000000, 0x2000, 0xB00, 0x1000
mem = bytearray(0x200000 + (NEP + 2) * 8 * 512)
def put(a, b): mem[a:a + len(b)] = b
def l(v): return struct.pack('<I', v & 0xFFFFFFFF)
def w(v): return struct.pack('<H', v & 0xFFFF)
abso = lambda a: b'\x9f' + l(a + S0)
imm = lambda v: b'\x8f' + l(v)
simm = lambda v: imm(v + S0)
mtpr = lambda v, n: b'\xda' + imm(v) + bytes([n])
H, H2 = 0x11000, 0x11400
put(START, mtpr(SCB, 17) + b''.join(mtpr(v, n) for v, n in ((SPT, 12), (SL, 13), (PTV, 8), (P0L, 9), (PTV, 10), (0x200000, 11), (1, 56))) + b'\x17' + abso(H))
h = b'\xd0' + simm(HSTK) + b'\x5e\xda\x1f\x12\xd6' + abso(K) + b'\xd0' + abso(K) + b'\x51\xd1\x51' + imm(NEP) + b'\x19\x01\x00'
h += b'\xd0\x41' + abso(PCS) + abso(JV) + b'\x78\x06\x51\x52\xc0' + simm(TAB) + b'\x52\xdd' + imm(0x001F0000)
c1 = H + len(h) + 7; h += b'\xdd' + simm(c1) + b'\x02\xd0' + simm(KSTK) + b'\x5e\xda' + simm(ISTK) + b'\x04\xdd\xa2\x3c'
c2 = H + len(h) + 7; h += b'\xdd' + simm(c2) + b'\x02\xd0\xa2\x38\x5e'
for r in range(4, 14, 2): h += bytes([0x7d, 0xa2, 4 * r, 0x50 + r])
h += b'\xd0\xa2\x0c\x53\x7d\x62\x50\xd0\xa2\x08\x52\x17\xff'; h += l(JV - (H + len(h) + 4))
put(H, h)
# translation not valid: set the bit, go on; not for a page table's page or system space
bod = b'\xef\x09\x15\x50\x51\xc8' + imm(1 << 31) + b'\x41\x9f' + l(PTV) + b'\xba\x03\xc0\x08\x5e\x02'
put(H2, b'\xbb\x03\xd0\xae\x0c\x50' + b'\x19' + bytes([5 + len(bod)]) + b'\xe0\x01\xae\x08' + bytes([len(bod)]) + bod + b'\x17' + abso(H))
for v in range(0, 0x400, 4): put(SCB + v, l(S0 + (H2 if v == 0x24 else H) | (v in (4, 8))))
for v in range(0x800): put(SPT + 4 * v, l(1 << 31 | 14 << 27 | 1 << 26 | v))
for i in range(0x80): put(SPT + 4 * ((PTV >> 9 & 0x1FFFFF) + i), l(1 << 31 | 2 << 27 | 1 << 26 | (P0T >> 9) + i))

class Ep:
    """One episode: v(irtual) address of its pages, registers, memory as it will be at the start."""
    def __init__(s, e):
        s.v = (0x800 + 8 * e) << 9; s.p = (FR + 8 * e) << 9; s.r = {}; s.used = set(); s.code = b''; s.tail = b''
        fr = [0, 1, 2, 3]
        if rb(8) == 0: fr[rb(4)] = rb(4)
        for i in range(4): s.pte(i, fr[i], 35)
        s.pte(4, 4, 15); s.pte(5, 5, 60)
        s.cva = s.v + 5 * 512 - (rb(40) if rb(3) else 200)
        for i in range(0, 2048, 4): s.poke(i, l(s.val()))
        s.b = s.v + 512 * R.choice([1, 2, 3, 2]); s.b2 = s.v + 512 * R.choice([1, 2, 3])
        s.sp = s.b + R.choice([4 * rb(20), 4 * rb(6), rb(40), -4 * rb(20)]); s.r[14] = s.sp; s.r[13] = s.sp + 4 * rb(12)
        s.zone = (s.b - 60, s.b + 60)
    def pte(s, i, f, bad):
        p = R.choice([15, 12, 2, 14]) if rb(30) == 0 else 4
        put(P0T + 4 * ((s.v >> 9) + i), l((rb(100) >= bad) << 31 | p << 27 | (rb(3) > 0) << 26 | (s.p >> 9) + f))
    def val(s):
        k = rb(10); return s.v + 1024 + rb(200) - 100 if k < 5 else rb(120) if k < 8 else R.getrandbits(32)
    def poke(s, o, b): put(s.p + o, b)                    # offset in the pages
    def set(s, a, b):                                     # at a virtual address, unless taken
        o = a - s.v; c = range(o, o + len(b))
        if o < 0 or o + len(b) > 2048 or s.used & set(c): return False
        s.used |= set(c); s.poke(o, b); return True
    def near(s): return s.zone[0] + rb(s.zone[1] - s.zone[0])
    def reg(s, a, step=0):                                # a register that holds a, new or not
        c = [r for r, x in s.r.items() if x == a]
        if not c or rb(3) == 0:
            f = [r for r in range(12) if r not in s.r]
            if not f and not c: return None
            if f: c = [R.choice(f)]; s.r[c[0]] = a; s.init[c[0]] = a
        return R.choice(c)
    def mem(s, a, z):                                     # a specifier for address a
        for _ in range(8):
            k = rb(12)
            if k < 2:
                r = s.reg(a)
                if r is not None: return bytes([0x60 | r])
            elif k < 5:
                r = s.reg(a)
                if r is not None: s.r[r] = a + z; return bytes([0x80 | r])
            elif k < 6:
                r = s.reg(a + z)
                if r is not None: s.r[r] = a; return bytes([0x70 | r])
            elif k < 9:
                c = [r for r, x in s.r.items() if x is not None and -128 <= a - x < 128]
                if c: r = R.choice(c); return bytes([0xa0 | r]) + struct.pack('<b', a - s.r[r])
            elif k < 11:                                  # by a pointer in memory
                q = s.near() & ~3 if rb(4) else s.near()
                if rb(4) == 0 and s.r[14] == s.sp: q = s.sp
                if not s.set(q, l(a)): continue
                r = s.reg(q)
                if r is None: continue
                if rb(2): s.r[r] = q + 4; return bytes([0x90 | r])
                return bytes([0xb0 | r, 0])
            else: return b'\x9f' + l(a)
        return b'\x9f' + l(a)
    def rd(s, v, z, lit=1):                               # an operand with value v
        k = rb(10)
        if k < 2 and lit and 0 <= v < 64: return bytes([v])
        if k < 3: return b'\x8f' + (v & (1 << 8 * z) - 1).to_bytes(z, 'little')
        if k < 4 and z <= 4:
            r = s.reg(v)
            if r is not None and r < 14: return bytes([0x50 | r])
        for _ in range(6):
            a = s.near() & ~3 if rb(3) else s.near()
            if s.set(a, (v & (1 << 8 * z) - 1).to_bytes(z, 'little')): return s.mem(a, z)
        return b'\x8f' + (v & (1 << 8 * z) - 1).to_bytes(z, 'little')
    def wrt(s, z, m=0):
        if rb(4) == 0:
            r = rb(12 if z > 4 else 13)
            for i in range(2 if z > 4 else 1): s.r.pop(r + i, None); s.init.setdefault(r + i, s.val()); s.r[r + i] = None
            return bytes([0x50 | r])
        a = s.near(); return s.mem(a & ~3 if rb(3) else a, z)
    def push(s, n): s.r[14] = s.r[14] - n if s.r.get(14) is not None else None
    def proc(s):
        m = R.getrandbits(12) & R.choice([0, 0x3C, 0xFFF, 0xFFF, 0xFC0]) | (rb(20) == 0) << 12
        t = R.choice([b'\x04', b'\x04', b'\xdd\x01\x04', b'\xd4\x50\x03', b'\x03']); a = len(s.tail); s.tail += w(m) + t + b'\x03'; return a
    def one(s):
        n = R.choice(MORE if MORE and rb(2) else KIND); o = OPTABLE.get(n, (0, ()))[0]; c = bytes([o]); s.zone = (s.b - 60, s.b + 60) if rb(3) else (s.b2 - 60, s.b2 + 60)
        if n in ('CALLS', 'CALLG'):
            s.zone = (s.sp + 8, s.sp + 60) if rb(3) else (s.b2 + 90, s.b2 + 150)    # an operand below SP is lost, by any fault
            sp = s.r[14]; k = rb(8); q = s.near() & ~3
            if n == 'CALLS' and k == 0 and sp is not None and s.set(sp, l(q)): s.set(q, l(rb(6))); c += b'\x9e'; s.r[14] = sp + 4
            elif n == 'CALLS': c += s.rd(rb(6), 4)
            else: c += s.mem(q, 4)
            t = s.proc(); k = rb(8); same = s.r[14] == sp and n == 'CALLS'; sp = s.r[14]; g = [x for x in s.r if x < 14 and s.r[x] is not None]
            # the target by a pointer: @(SP)+ (only CALLS, and SP not stepped by the count), @0(SP), another register
            if k < 2 and same and sp is not None and s.set(sp, l(0)): s.ptr.append((sp, t)); c += b'\x9e' if k else b'\xbe\0'
            elif k == 2 and g and s.set(s.r[g[0]], l(0)): s.ptr.append((s.r[g[0]], t)); c += bytes([0xb0 | g[0], 0])
            else: s.fix.append((len(s.code) + len(c), t)); c += b'\xef' + l(0)
            s.r = {}; s.end = True
        elif n == 'RET':                                  # its frame is there already
            if s.code: return
            f = s.b - 4 * rb(22); m = R.getrandbits(12) & R.choice([0, 0x3C, 0xFFF, 0xFFF, 0xFC0]); g = rb(2); sa = rb(4) if rb(5) == 0 else 0
            v = [0, sa << 30 | g << 29 | m << 16 | rb(16), s.val(), s.val(), None] + [s.val() for i in range(12) if m >> i & 1]
            b = b''.join(l(x) for x in v if x is not None); s.retpc = f + 16
            v[4] = s.cva + 1; b = b''.join(map(l, v)) + bytes(sa) + (l(rb(6)) if g else b'')
            s.set(f, b); s.init[13] = f; s.init[14] = f - 4 * rb(4); s.r = {}; s.end = True
        elif n in ('MOVC3', 'CMPC3', 'MOVC5'):
            ln = 1 + rb(R.choice([20, 100, 250, 250])); t = s.b - rb(ln + 8) + 4; u = s.b2 - rb(ln + 20)
            if abs(t - u) < ln: u = t + ln + rb(9) if rb(2) else t - ln - rb(9)
            s.zone = (t - 8, t + ln + 4) if rb(4) else (u - 8, u + ln + 4)
            for i in range(4): s.pte(i, i, 35)            # not overlapping by way of two addresses of one page
            if n == 'MOVC5':
                z = rb(2); c += b'\0' if z else s.rd(rb(ln + 8), 2); c += s.mem(u, 1); c += b'\0' if z else s.rd(rb(256), 1)
                c += s.rd(ln, 2) + s.mem(t, 1)
            else: c += s.rd(ln, 2) + s.mem(u, 1) + s.mem(t, 1)
            for i in range(6): s.r.pop(i, None); s.init.setdefault(i, 0); s.r[i] = None
        elif n == 'CMPC5':                                # equal but for the bytes that are there
            a, k = 1 + rb(R.choice([12, 100, 250])), 1 + rb(R.choice([12, 100, 250])); t = s.b - rb(a + 8) + 4; u = s.b2 - rb(k + 8) + 4
            s.zone = (t - 8, t + a + 4) if rb(2) else (u - 8, u + k + 4); f = rb(256)
            for x, y in ((t, a), (u, k)): s.set(x, bytes([f]) * y)
            c += s.rd(a, 2) + s.mem(t, 1) + s.rd(f, 1) + s.rd(k, 2) + s.mem(u, 1)
            for i in range(4): s.r.pop(i, None); s.init.setdefault(i, 0); s.r[i] = None
        elif n in ('CASEB', 'CASEW', 'CASEL'):            # each way goes behind the table
            z = dict(B=1, W=2, L=4)[n[4]]; k = rb(4); c += s.rd(k + rb(6), z) + s.rd(k, z) + s.rd(3, z) + w(8) * 4
        elif n in ('PROBER', 'PROBEW'): c += s.rd(rb(4), 1) + s.rd(rb(R.choice([4, 600])), 2) + s.mem(s.near(), 1)
        elif n in ('LOCC', 'SKPC'): ln = rb(300); c += s.rd(rb(3), 1) + s.rd(ln, 2) + s.mem(s.b - rb(ln + 4), 1); [s.init.setdefault(i, 0) or s.r.__setitem__(i, None) for i in (0, 1)]
        elif n in ('PUSHL', 'PUSHAB', 'PUSHAQ'):
            s.zone = (s.sp - 40, s.sp + 20); c += s.rd(s.val(), 4) if n == 'PUSHL' else s.mem(s.near(), 8 if n == 'PUSHAQ' else 1); s.push(4)
        elif n == 'JSB':
            q = len(s.code)
            if s.set(s.sp, l(0)) and s.r[14] == s.sp and rb(2): s.jsb = s.sp; c += b'\x9e'; s.end = True
            else: s.fix.append((q + 1, s.proc() + 2)); c += b'\xef' + l(0); s.r = {}; s.end = True
        elif n == 'BSBW': c += w(0); s.push(4)
        elif n == 'RSB': s.jsb = s.sp; s.set(s.sp, l(0)); s.end = True
        elif n == 'PUSHR': c += imm(R.getrandbits(15))[:3]; s.r = {}; s.end = True
        elif n == 'POPR': c += s.rd(R.getrandbits(12), 2); s.r = {}; s.end = True
        elif n in ('SOBGEQ', 'SOBGTR', 'AOBLSS', 'AOBLEQ', 'ACBL', 'BBS', 'BBC', 'BBSS', 'BBCS', 'BBSC', 'BBCC', 'BLBS', 'BLBC'):
            if n[0] == 'A': c += s.rd(rb(100), 4)
            if n == 'ACBL': c += s.rd(rb(3) - 1, 4)
            if n[:2] == 'BB': c += bytes([rb(32)]) if rb(2) else s.rd(rb(64), 4)
            c += s.wrt(1 if n[:2] == 'BB' else 4) + (w(0) if n == 'ACBL' else b'\0')
        elif n in ('EXTV', 'EXTZV', 'CMPV', 'CMPZV', 'INSV'):
            f = [s.rd(rb(40), 4) if rb(2) else bytes([rb(32)]), s.rd(rb(33), 1) if rb(2) else bytes([1 + rb(20)]), s.wrt(1)]
            c += s.rd(s.val(), 4) + b''.join(f) if n == 'INSV' else b''.join(f) + (s.wrt(4) if n[0] == 'E' else s.rd(s.val(), 4))
        elif n in ('DIVL2', 'DIVL3', 'EDIV'):
            c += s.rd(R.choice([0, 3, 7, -5]), 4)
            c += {'DIVL2': lambda: s.wrt(4), 'DIVL3': lambda: s.rd(s.val(), 4) + s.wrt(4), 'EDIV': lambda: s.rd(s.val(), 8) + s.wrt(4) + s.wrt(4)}[n]()
        else:
            for q in OPTABLE[n][1]:
                z = SZ[q[1]]; c += s.rd(s.val(), z) if q[0] == 'r' else s.mem(s.near(), z) if q[0] == 'a' else s.wrt(z)
        s.code += c
    def build(s, e):
        s.init = {13: s.r[13], 14: s.r[14]}; s.fix = []; s.ptr = []; s.end = False; s.jsb = s.retpc = None
        for _ in range(1 + rb(3)):
            if not s.end: s.one()
        for i in range(rb(3)): s.code = s.code                        # nothing in front: PC is at cva
        body = s.code or b'\x04'; warm = b''
        for i in range(4):
            if rb(4) == 0: warm += b'\x95\x9f' + l(s.v + 512 * i + rb(512))
        base = s.cva; at = len(warm) + len(body) + 1; body = bytearray(body)
        for o, t in s.fix: body[o + 1:o + 5] = l(at + t - (len(warm) + o + 5))
        prog = warm + bytes(body) + b'\x03' + s.tail + b'\x03'
        assert len(prog) < 700, len(prog)
        if base + len(prog) > s.v + 6 * 512: base = s.v + 6 * 512 - len(prog)
        put(s.p + base - s.v, prog); end = base + len(warm) + len(body)
        for a, t in s.ptr: s.poke(a - s.v, l(base + at + t))
        for a in (s.jsb, s.retpc):
            if a is not None and 0 <= a - s.v <= 2044: s.poke(a - s.v, l(end))
        for r in range(12, -1, -1): s.init.setdefault(r, s.val())
        for r in range(15): put(TAB + 64 * e + 4 * r, l(s.init[r]))
        k = rb(10); psl = 0x03C00000 if k < 6 else 0 if k < 8 else rb(4) * 0x01400000
        put(TAB + 64 * e + 60, l(psl | rb(16) | (rb(12) == 0) << 5)); put(PCS + 4 * e, l(base))
KIND = '''CALLS CALLS CALLS CALLG RET RET RET MOVC3 MOVC3 MOVC3 MOVC5 MOVC5 MOVC5 CMPC3 LOCC SKPC MOVQ MOVQ MOVQ CLRQ CLRQ MOVD PUSHL PUSHAB PUSHAQ
 JSB JSB BSBW RSB PUSHR POPR SOBGEQ SOBGTR AOBLSS AOBLEQ ACBL BBS BBC BBSS BBCC BLBS EXTV EXTZV CMPV CMPZV INSV DIVL2 DIVL3 EDIV EMUL MULL2 MULL3 ASHL ASHQ
 ROTL ADDL2 ADDL3 SUBL2 ADWC SBWC ADDB3 ADDW2 INCL DECW MOVL MOVW MOVB MOVZBL CVTBW MCOML CLRL MOVAB CMPL BITW ADDD3 ADDF2 INSQUE REMQUE'''.split()
KIND = [k for k in KIND if k in OPTABLE or k == 'RET']
MORE = os.environ.get('KINDS', '').split()                # of these half of all
for e in range(NEP + 1): Ep(e).build(e)
open(sys.argv[2], 'wb').write(mem)
