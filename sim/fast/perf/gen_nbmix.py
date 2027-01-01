#!/usr/bin/env python3
"""Write perf/nbmix.s: a program whose completed instructions follow the mix
measured on NetBSD/vax (kernel and user, nine loads, equal weight).

    python3 sim/fast/perf/gen_nbmix.py

Functions call each other as compiled code does. Operand forms are a guess,
only the opcodes were counted: registers, displacements from a record pointer,
AP and FP, short literals. Most branches always go one way, some follow random
data. Left out: exceptions, REI and what is below 0.01 % (0.15 % in all)."""
import os, random
R = random.Random(7)
MIX = '''MOVL 17.995 BNEQ 7.265 CMPL 5.550 BEQL 4.677 PUSHL 4.623 SUBL2 4.154 TSTL 3.713 MOVB 3.591 ADDL2 3.237 ADDL3 2.835
BRW 2.032 MOVZBL 1.879 ROTL 1.693 BICL3 1.651 CMPB 1.527 TSTB 1.339 XORL2 1.293 SUBL3 1.289 MOVAB 1.213 MFPRS 1.209 CLRB 1.193
INCL 1.159 CLRL 1.084 BGTRU 1.022 BICL2 0.852 MCOML 0.831 DECL 0.751 MOVQ 0.701 BLEQU 0.663 ASHL 0.654 MOVZWL 0.642 MOVW 0.616
BBC 0.542 PUSHAB 0.495 XORL3 0.480 EXTZV 0.463 BRB 0.440 BGEQU 0.424 MOVAL 0.385 NOP 0.366 BLSS 0.348 BGEQ 0.345 MTPR 0.270
SUBB3 0.266 BGTR 0.263 BLEQ 0.259 BISL2 0.255 MULL3 0.233 BBS 0.188 BLSSU 0.186 MFPRI 0.176 ADWC 0.169 BISL3 0.162 BSBW 0.152
MULL2 0.151 BICW3 0.151 XORB2 0.144 BITL 0.124 CVTBL 0.111 MOVD 0.111 SOBGTR 0.110 CMPW 0.109 CASEL 0.101 BITW 0.096 CLRW 0.081
BLBC 0.080 CLRQ 0.079 MOVAQ 0.078 BICB2 0.076 SUBW2 0.074 MOVC3 0.054 MNEGL 0.053 TSTW 0.044 BLBS 0.038 INSV 0.037 SBWC 0.029
EMUL 0.028 AOBLSS 0.025 ASHQ 0.023 MOVZBW 0.023 MOVC5 0.021 FFS 0.019 BISW2 0.019 DIVL3 0.018'''.split()
SIZE, PASSES, TOPS, LEAVES = 2620, 8, 20, 40   # instructions a pass; functions
need = {MIX[i]: float(MIX[i + 1]) * SIZE / 100 for i in range(0, len(MIX), 2)}
# A record, 64 bytes: 0, 4 change; 8 the next record; 12, 20, 24 are 1, 5, 0 for ever;
# 16, 28 change; 32 a string; 44 to 63 change.
VAR, CON = (0, 4, 16, 28, 44, 48, 52, 56, 60), {12: 1, 20: 5, 24: 0}
out = []; lab = 0
def new(): global lab; lab += 1; return 'l%d' % lab
def emit(w, op, *a, key=None):
    out.append('\t%s\t%s' % (op.lower(), ', '.join(a)))
    k = key or op
    if k in need: need[k] -= w
def reg(): return 'r%d' % R.choice((0, 1, 2, 3, 4, 5, 9, 9))
def var(step=4):
    b = R.random(); o = R.choice(VAR)
    if b < .55: return '%d(r%d)' % (o, R.choice((6, 6, 7)))
    if b < .75: return '-%d(fp)' % (4 * R.randint(1, 4))
    if b < .9: return '(r%d)' % R.choice((6, 7))
    return '(r6)[r8]' if step == 4 else '%d(r6)' % o
def src(step=4): b = R.random(); return reg() if b < .45 else '#%d' % R.randint(0, 40) if b < .62 else '4(ap)' if b < .68 else var(step)
def dst(step=4): return reg() if R.random() < .7 else var(step)
def con():
    o = R.choice(list(CON)); return '%d(r%d)' % (o, R.choice((6, 6, 7))), CON[o]
TAKEN = dict(BNEQ=lambda a, b: a != b, BEQL=lambda a, b: a == b, BGTRU=lambda a, b: a > b, BLEQU=lambda a, b: a <= b, BGEQU=lambda a, b: a >= b,
             BLSSU=lambda a, b: a < b, BLSS=lambda a, b: a < b, BGEQ=lambda a, b: a >= b, BGTR=lambda a, b: a > b, BLEQ=lambda a, b: a <= b)
def branch(w, op):
    """a compare, a test or a move, and the branch after it"""
    l = new(); taken = R.random() < .5
    if R.random() < .15 and op in ('BNEQ', 'BEQL', 'BLSS', 'BGEQ'):   # random data
        if op in ('BLSS', 'BGEQ'): emit(w, 'TSTL', 'r11')
        elif R.random() < .3: emit(w, 'BITL', '#%d' % (1 << R.randint(0, 5)), 'r11')
        else: emit(w, 'BICL3', '#%d' % (63 - (1 << R.randint(0, 5))), 'r11', 'r0')
        p = .5
    else:
        for _ in range(200):
            a, x = con(); k = max(('CMPL', 'TSTL', 'CMPB', 'TSTB', 'MOVL', 'CMPW', 'TSTW', 'MOVZBL', 'BITW', 'MOVB'), key=lambda o: need[o] * R.random() * (.25 if o in ('MOVL', 'MOVB') else 1))
            y = R.choice((0, 1, 1, 5, 7)) if k[:3] == 'CMP' else 0
            if k == 'BITW': y = 0
            if TAKEN[op](x, y) == taken: break
        t = TAKEN[op](x, y)
        if k[:3] == 'CMP': emit(w, k, a, '#%d' % y)
        elif k[:3] == 'TST': emit(w, k, a)
        elif k == 'BITW': emit(w, k, a, '#63')
        else: emit(w, k, a, reg())
        p = 1. if t else 0.
    emit(w, op, l); skip(w, 1 - p, l)
def skip(w, p, l):
    for _ in range(R.choice((1, 1, 2, 3))): simple(w * p)
    out.append(l + ':')
def simple(w):
    """one instruction without a branch"""
    c = [k for k in need if k in SIMPLE]; n = [max(need[k], 0) + 1e-3 for k in c]
    one(w, R.choices(c, n)[0])
BIN2 = 'SUBL2 ADDL2 XORL2 BICL2 BISL2 ADWC SBWC'.split(); BIN3 = 'ADDL3 BICL3 SUBL3 XORL3 BISL3'.split()
SIMPLE = set(BIN2 + BIN3 + '''MOVL MOVB MOVZBL ROTL MOVAB CLRB INCL CLRL MCOML DECL ASHL MOVZWL MOVW MOVAL NOP SUBB3 MULL3 MULL2 BICW3 XORB2
 CVTBL CLRW CLRQ MOVAQ BICB2 SUBW2 MNEGL MOVZBW BISW2 DIVL3 MOVD MOVQ EXTZV MFPRS INSV EMUL ASHQ FFS'''.split())
def one(w, k):
    if k == 'MOVL':
        b = R.random()
        if b < .15: return emit(w, k, '8(r%d)' % R.choice((6, 7)), 'r7')     # follow a pointer
        if b < .2: return emit(w, k, '4(ap)', 'r7')
        return emit(w, k, src(), dst())
    if k in BIN2: return emit(w, k, src(), R.choice(('r11', reg(), reg(), var())))
    if k in BIN3: return emit(w, k, src(), src(), dst())
    if k in ('MOVB', 'MOVW'): return emit(w, k, src(1), dst(1))
    if k in ('MOVZBL', 'MOVZWL', 'CVTBL', 'MOVZBW'): return emit(w, k, R.choice((reg(), var(1), '33(r6)', '34(r7)')), reg())
    if k in ('ROTL', 'ASHL'): return emit(w, k, '#%d' % R.randint(1, 31), src(), R.choice(('r11', reg())) if k == 'ROTL' else reg())
    if k in ('MOVAB', 'MOVAL', 'MOVAQ'): return emit(w, k, R.choice(('%d(r6)' % (4 * R.randint(0, 9)), 'dat', '-8(fp)', '(r7)[r8]')), reg())
    if k in ('CLRB', 'CLRL', 'CLRW', 'INCL', 'DECL'): return emit(w, k, dst(1))
    if k in ('MCOML', 'MNEGL', 'MOVD'): return emit(w, k, *((src(), dst()) if k != 'MOVD' else R.choice((('dbl', 'r0'), ('dbl+8', '48(r6)'), ('dbl', '-(sp)')))))
    if k == 'NOP': return emit(w, k)
    if k in ('SUBB3', 'BICW3'): return emit(w, k, src(1), src(1), reg())
    if k in ('MULL2', 'XORB2', 'BICB2', 'SUBW2', 'BISW2'): return emit(w, k, src(1), reg())
    if k == 'MULL3': return emit(w, k, src(), src(), reg())
    if k == 'DIVL3': return emit(w, k, '#10', src(), reg())
    if k == 'CLRQ': return emit(w, k, R.choice(('r0', 'r2', '48(r6)', '44(r6)', '-16(fp)')))
    if k == 'MOVQ':
        a, b = R.choice((('48(r6)', 'r0'), ('52(r7)', 'r2'), ('r0', '48(r7)'), ('r2', '52(r6)'), ('48(r6)', '56(r6)'), ('44(r7)', '52(r7)'), ('4(ap)', 'r0'), ('r0', '-16(fp)')))
        return emit(w, k, a, b)
    if k == 'EXTZV':
        p = R.randint(0, 24); s = R.randint(1, 32 - p)
        if R.random() < .3: p = R.choice((0, 8, 16)); s = R.choice((8, 12))
        return emit(w, k, '#%d' % p, '#%d' % s, R.choice((reg(), reg(), '16(r6)', '(r7)')), reg())
    if k == 'INSV': return emit(w, k, src(), '#%d' % R.randint(0, 20), '#%d' % R.randint(1, 11), R.choice((reg(), '16(r6)')))
    if k == 'FFS': return emit(w, k, '#0', '#32', 'r11', 'r0')
    if k == 'EMUL': return emit(w, k, src(), reg(), '#0', 'r2')
    if k == 'ASHQ': return emit(w, k, '#%d' % R.randint(1, 20), 'r0', 'r2')
    if k == 'MFPRS': emit(w, 'MFPR', '#2', 'r0', key='MFPRS'); return emit(w, 'MOVL', '%d(r0)' % R.choice(VAR + (8,)), R.choice(('r1', 'r2')))
    raise KeyError(k)
def special(w, k):
    if k in ('BRW', 'BRB'):
        l = new(); emit(w, k, l); return skip(w, 0, l)
    if k in ('BBC', 'BBS'):
        l = new(); a, x = con(); b = R.choice((0, 0, 2, 3)); t = (x >> b & 1) == (k == 'BBS')
        emit(w, k, '#%d' % b, a, l); return skip(w, 0 if t else 1, l)
    if k in ('BLBC', 'BLBS'): l = new(); emit(w, k, 'r11', l); return skip(w, .5, l)
    if k == 'CASEL':
        t = new(); a, b, c = new(), new(), new(); emit(w, k, 'r8', '#0', '#2'); out.append('%s:\t.word\t%s-%s, %s-%s, %s-%s' % (t, a, t, b, t, c, t))
        out.append(a + ':'); simple(w * .5); out.append(b + ':'); simple(w * .7); out.append(c + ':'); return
    if k == 'SOBGTR':
        l = new(); emit(w, 'MOVL', '#6', 'r3'); out.append(l + ':'); emit(6 * w, 'ADDL2', '(r6)', 'r5'); return emit(6 * w, k, 'r3', l)
    if k == 'AOBLSS':
        l = new(); emit(w, 'CLRL', 'r3'); out.append(l + ':'); emit(4 * w, 'XORL2', '(r6)[r3]', 'r5'); return emit(4 * w, k, '#4', 'r3', l)
    if k == 'MTPR':                                        # splx
        emit(w, 'MFPR', '#18', 'r9', key='MFPRI'); emit(w, k, '#%d' % R.randint(20, 31), '#18'); [simple(w) for _ in range(4)]
        return emit(w, k, '#%d' % R.randint(1, 15), '#18')
    if k == 'BSBW': return emit(w, k, 'sub')
    if k == 'MOVC3': return emit(w, k, '#%d' % R.choice((8, 12, 20, 40, 105)), '(r7)', 'buf+%d' % R.randint(0, 9))
    if k == 'MOVC5': return emit(w, k, '#0', '(sp)', '#0', '#%d' % R.choice((120, 246)), 'buf')
    if k == 'STR':                                         # copy a string: 3 to 7 bytes
        l = new(); emit(w, 'MOVAB', '32(r6)', 'r1'); emit(w, 'MOVAB', '-32(fp)', 'r2'); out.append(l + ':'); emit(5 * w, 'MOVB', '(r1)+', '(r2)+'); return emit(5 * w, 'BNEQ', l)
    if k == 'CMPB':                                        # and compare: the same, 3 to 7
        l, m = new(), new(); emit(w, 'MOVAB', '32(r6)', 'r1'); emit(w, 'MOVAB', '32(r6)', 'r2'); out.append(l + ':'); emit(5 * w, 'CMPB', '(r1)+', '(r2)+')
        emit(5 * w, 'BNEQ', m); emit(5 * w, 'TSTB', '-1(r1)'); emit(5 * w, 'BNEQ', l); out.append(m + ':'); return
    if k in ('PUSHL', 'PUSHAB'): return emit(w, k, src() if k == 'PUSHL' else '32(r6)')
    raise KeyError(k)
def call(w, f):
    n = R.choice((0, 0, 1, 1, 1, 2)); [special(w, 'PUSHAB' if need['PUSHAB'] / (need['PUSHL'] + 1) > R.random() else 'PUSHL') for _ in range(n)]
    emit(w, 'PUSHL', 'r7' if R.random() < .8 else 'r6'); emit(w, 'CALLS', '#%d' % (n + 1), f)
def body(w, n):
    """n instructions, counted as run"""
    e = lambda: sum(need.values()); s = e()
    while s - e() < n * w:
        c = [k for k in need if need[k] > .3 * w and k not in ('PUSHL', 'PUSHAB', 'MFPRI')]
        if not c: break
        k = R.choices(c, [need[x] for x in c])[0]
        if k == 'MOVB' and R.random() < .12: special(w, 'STR')
        elif k == 'CMPB': special(w, k) if R.random() < .1 else branch(w, 'BNEQ')
        elif k in TAKEN: branch(w, k)
        elif k in SIMPLE: simple(w) if need[k] > w else one(w, k)
        elif k in ('CMPL', 'TSTL', 'TSTB', 'BITL', 'CMPW', 'TSTW', 'BITW'): branch(w, max(TAKEN, key=lambda o: need[o] * R.random()))
        else: special(w, k)
def func(name, w, n, calls):
    save = R.sample(range(2, 12), R.choice((2, 3, 4, 6))); save = set(save) | {6, 7}
    out.append('\t.align\t2\n%s:\t.word\t^x%04X' % (name, sum(1 << r for r in save | {8, 9})))
    emit(w, 'SUBL2', '#32', 'sp'); emit(w, 'MOVL', '4(ap)', 'r6'); emit(w, 'MOVL', '8(r6)', 'r7'); emit(w, 'MOVL', '#%d' % R.randint(0, 7), 'r8')
    for i in range(len(calls) + 1):
        body(w, n / (len(calls) + 1))
        if i < len(calls): call(w, calls[i])
    emit(w, 'RET')
def main():
    hdr = open(__file__).read().split('"""')[1].split('\n')[0]
    leaves = ['g%d' % i for i in range(LEAVES)] * 2; R.shuffle(leaves)
    rare = [k for k in ('EMUL', 'ASHQ', 'FFS', 'MOVC5', 'DIVL3')]
    out.append('\tmovl\t#%d, r10\npass:' % PASSES)
    m = new(); out.append('\tblbc\tr10, %s' % m)
    for k in rare: special(.5, k) if k == 'MOVC5' else one(.5, k); need[k] = 0
    out.append(m + ':')
    for i in range(TOPS):
        out.append('\taddl2\t#%d, r9\n\tbicl2\t#^xFFFFC03F, r9\n\taddl3\tr9, #dat, r7\n\tmovl\tr7, r6' % (64 * R.randint(3, 90)))
        need['ADDL2'] -= 1; need['BICL2'] -= 1; need['ADDL3'] -= 1; need['MOVL'] -= 1; call(1, 'f%d' % i)
    out.append('\tdecl\tr10\n\tbeql\tdone\n\tjmp\tpass\ndone:\thalt\nsub:\taddl2\t(r6), r5\n\trsb')
    left = sum(need.values()) - 12
    for i in range(LEAVES): func('g%d' % i, 2, (.62 * left / LEAVES / 2 - 6), [])
    for i in range(TOPS): func('f%d' % i, 1, sum(need.values()) / (TOPS - i) - 14 - 6, leaves[4 * i:4 * i + 4])
    pre = ['; written by gen_nbmix.py. ' + hdr.split(': ', 1)[1], '', '\t.org\t^x1000', 'start:\tmovl\t#^x100000, sp', '\tmovl\tsp, fp', '\tsubl2\t#64, sp', '\tmovl\t#dat, r6', '\tmtpr\t#dat+64, #2', '\tmtpr\t#4, #18',
           '\tmovl\t#^x5A17C3E9, r11', '\tclrl\tr9']
    post = ['\t.align\t8', 'dbl:\t.long\t^x00004080, 0, ^x1234C5A7, ^x55555555', '\t.align\t64', 'dat:']
    for n in range(256):
        v = [R.getrandbits(32) for _ in range(16)]; s = [R.randrange(97, 123) for _ in range(8)]; s[R.randint(3, 7)] = 0
        v[2] = 'dat+%d' % (64 * R.randrange(256)); v[3] = 1; v[5] = 5; v[6] = 0; v[8] = int.from_bytes(bytes(s[:4]), 'little'); v[9] = int.from_bytes(bytes(s[4:]), 'little')
        post.append('\t.long\t' + ', '.join(str(x) for x in v))
    post += ['buf\t= ^x20000']
    open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'nbmix.s'), 'w').write('\n'.join(pre + out + post) + '\n')
if __name__ == '__main__': main()
