#!/usr/bin/env python3
"""asm.py SOURCE [-DNAME=VALUE] -p PROG.hex -d DATA.hex [-l LISTING]

Assembler for scsi_cpu. A line: [label:] [op [operand]] [; comment]
  NAME = expr              a constant
  .data expr | .code       where the next lines go; labels in data are addresses
  .byte e, "text", ...     .res n
  ld add adc sub sbc and or xor, cmp (sub, flags only), tst (and, flags only)
      operand: #const   name   name,x   name,x+   in:port   fifo
  st name | name,x | name,x+ | fifo        out port
  jmp jz jnz jc jnc call ret retz retnz retc retnc
  j/jn, call/calln, ret/retn + condition: cmd irq send tc wrap rv wrdy idle sd src full post
"""
import argparse, re, sys
FN = dict(ld=0, add=1, adc=2, sub=3, sbc=4, xor=7, cmp=3, tst=5); FN['and'] = 5; FN['or'] = 6
CC = dict(z=1, c=2, cmd=3, irq=4, send=5, tc=6, wrap=7, rv=8, wrdy=9, idle=10, sd=11, src=12, full=13, post=14)
ap = argparse.ArgumentParser(); ap.add_argument('src'); ap.add_argument('-D', action='append', default=[])
ap.add_argument('-p'); ap.add_argument('-d'); ap.add_argument('-l'); ap.add_argument('-n', type=int, default=4096)
o = ap.parse_args()
sym = {k: int(v, 0) for k, v in (x.split('=') for x in o.D)}
def die(m): sys.exit('%s:%d: %s' % (o.src, ln, m))
def ev(e):
    e = re.sub(r"'(.)'", lambda m: str(ord(m.group(1))), e)
    try: return int(eval(re.sub(r'\$([0-9A-Fa-f]+)', r'0x\1', e), {'__builtins__': {}}, sym))
    except NameError as x: die(x)
def cond(m):
    n = m.startswith('n') and m[1:] in CC
    c = CC.get(m[1:] if n else m) if m else 0
    return None if c is None else (n << 17 | c << 13)
def enc(op, a):
    if op in FN:
        w = FN[op] << 15 | (op in ('cmp', 'tst')) << 12
        if a.startswith('#'): return w | 1 << 13 | ev(a[1:]) & 0xFF
        if a.startswith('in:'): return w | 2 << 13 | ev(a[3:])
        if a == 'fifo': return w | 1 << 11
        return w | mem(a, 3 << 13)
    if op == 'st': return 1 << 18 | (1 << 11 if a == 'fifo' else mem(a, 1 << 13))
    if op == 'out': return 3 << 17 | ev(a)
    for p, k in (('jmp', 2 << 18), ('call', 3 << 18), ('ret', 3 << 18 | 1 << 12), ('j', 2 << 18)):
        if op.startswith(p):
            c = cond(op[len(p):])
            if c is not None and (p != 'j' or c): return k | c | (0 if p == 'ret' else ev(a))
    die('no such instruction: ' + op)
def mem(a, x):
    m = re.fullmatch(r'(.*),x(\+?)', a)
    if m: a = m.group(1)
    v = ev(a)
    if v > 2047: die('address')
    return (v & 1023 | v >> 10 << 11 | x | (1 << 10 if m.group(2) else 0)) if m else v
lines = []; data = {}; used = set(); pc = 0; da = None
for ln, t in enumerate(open(o.src), 1):
    t = re.sub(r';.*', '', t).strip()
    m = re.match(r'(\w+)\s*=\s*(.+)', t)
    if m: sym.setdefault(m.group(1), ev(m.group(2))); continue
    m = re.match(r'(\w+):\s*', t)
    if m:
        if m.group(1) in sym: die('twice: ' + m.group(1))
        sym[m.group(1)] = pc if da is None else da; t = t[m.end():]
    if not t: continue
    op, _, a = t.partition(' '); a = a.strip()
    if op == '.data': da = ev(a)
    elif op == '.code': da = None
    elif op == '.res':
        for da in range(da, da + ev(a)):
            if da in data or da in used: die('data overlap at %X' % da)
            used.add(da)
        da += 1
    elif op == '.byte':
        for e in re.findall(r'"[^"]*"|[^,]+', a):
            e = e.strip()
            for b in (e[1:-1].encode() if e[0] == '"' else [ev(e) & 0xFF]):
                if da in data or da in used: die('data overlap at %X' % da)
                data[da] = b; da += 1
    else: lines.append((ln, op, a)); pc += 1
if pc > o.n: sys.exit('program too long: %d words' % pc)
prog = []
for ln, op, a in lines: prog.append(enc(op, a))
if o.p: open(o.p, 'w').write(''.join('%05x\n' % w for w in prog + [0] * (o.n - pc)))
if o.d: open(o.d, 'w').write(''.join('%02x\n' % data.get(i, 0) for i in range(2048)))
if o.l:
    inv = {}
    for k, v in sym.items(): inv.setdefault(v, k)
    lab = {v: k for k, v in sym.items() if k.islower()}
    open(o.l, 'w').write(''.join('%-8s %03x %05x  %s %s\n' % (lab.get(i, ''), i, w, l[1], l[2]) for i, (w, l) in enumerate(zip(prog, lines))))
print('%d of %d words, %d data bytes set' % (pc, o.n, len(data)))
