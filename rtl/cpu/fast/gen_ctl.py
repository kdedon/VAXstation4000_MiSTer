#!/usr/bin/env python3
"""Write fast/fx_ctl.svh: how the pipeline runs each opcode. An opcode with no
entry (run = 0) goes to the microcoded CPU."""
import os, sys
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(here, '..', '..', '..', 'tools'))
from vax_optable import OPTABLE
N, A, B, M, W, AD, J, H = range(8)      # what an operand is used for
F = ['run', 'r0:3', 'r1:3', 'r2:3', 'r3:3', 'size:2', 'za', 'zb', 'nota', 'notb', 'cin:2', 'lgc', 'lop:2', 'lnot',
     'ext:3', 'cc', 'borrow', 'ckeep', 'chold', 'cmp', 'arith', 'push', 'bk:4', 'aob', 'md:3', 'mda', 'mdc', 'bt', 'q', 'vf', 'fd']
W_ = {f.split(':')[0]: int((f + ':1').split(':')[1]) for f in F}
T = {}
def op(name, roles, **k):
    k.update({'r%d' % i: r for i, r in enumerate(roles)}); k['run'] = 1
    T[OPTABLE[name][0]] = k
mov = dict(lgc=1, cc=1, ckeep=1)
add = dict(cc=1, arith=1)
sub = dict(cc=1, arith=1, nota=1, cin=1, borrow=1)
for i, s in enumerate('BWL'):
    z = dict(size=i)
    op('MOV' + s, [A, W], **mov, **z); op('MCOM' + s, [A, W], **mov, lnot=1, **z)
    op('MNEG' + s, [A, W], zb=1, **sub, **z)
    op('CLR' + s, [W], za=1, **mov, **z)
    op('TST' + s, [A], lgc=1, cc=1, **z)
    op('CMP' + s, [A, B], notb=1, cin=1, borrow=1, cmp=1, cc=1, **z)
    op('BIT' + s, [A, B], **mov, lop=2, lnot=1, **z)
    op('INC' + s, [M], za=1, cin=1, **add, **z)
    op('DEC' + s, [M], za=1, nota=1, borrow=1, **add, **z)
    for n, r in (('2', [A, M]), ('3', [A, B, W])):
        op('ADD' + s + n, r, **add, **z); op('SUB' + s + n, r, **sub, **z)
        op('BIS' + s + n, r, **mov, lop=1, **z); op('BIC' + s + n, r, **mov, lop=2, **z)
        op('XOR' + s + n, r, **mov, lop=3, **z)
    op('MOVA' + s, [AD, W], **mov, size=2); op('PUSHA' + s, [AD], **mov, size=2, push=1)
for n, e, i in (('MOVZBW', 1, 1), ('MOVZBL', 1, 2), ('MOVZWL', 2, 2)): op(n, [A, W], **mov, ext=e, size=i)
for n, e, i in (('CVTBW', 5, 1), ('CVTBL', 5, 2), ('CVTWL', 6, 2)): op(n, [A, W], lgc=1, cc=1, ext=e, size=i)
op('MOVAQ', [AD, W], **mov, size=2); op('PUSHAQ', [AD], **mov, size=2, push=1)
# quadwords: a the lower half, b the upper
op('MOVQ', [A, W], **mov, size=2, q=1); op('CLRQ', [W], za=1, zb=1, **mov, size=2, q=1)
# fx_md checks that it is a plain number: a zero with other bits set or a reserved one is handed over
op('MOVD', [A, W], **mov, size=2, q=1, md=7, fd=1)
op('PUSHL', [A], **mov, size=2, push=1)
op('ADWC', [A, M], cin=2, size=2, **add)
op('SBWC', [A, M], **dict(sub, cin=3), size=2)
op('NOP', [])
op('JMP', [J]); op('JSB', [J], push=1, lgc=1, size=2)
op('RSB', []); op('BRB', []); op('BRW', [])
op('BSBB', [], push=1, lgc=1, size=2); op('BSBW', [], push=1, lgc=1, size=2)
# decision: 0 none, 1 condition codes, 2 >= 0, 3 > 0, 4 bit 0 set, 5 bit 0 clear, 6 <, 7 <=
for c in range(16):
    n = [k for k, (o, sp) in OPTABLE.items() if o == 0x10 + c]
    if c not in (0, 1, 6, 7): op(n[0], [], bk=1)
op('SOBGEQ', [M], za=1, nota=1, borrow=1, chold=1, **add, size=2, bk=2)
op('SOBGTR', [M], za=1, nota=1, borrow=1, chold=1, **add, size=2, bk=3)
op('BLBS', [A], lgc=1, size=2, bk=4); op('BLBC', [A], lgc=1, size=2, bk=5)
for n, b in (('AOBLSS', 6), ('AOBLEQ', 7)): op(n, [H, M], za=1, cin=1, chold=1, **add, size=2, bk=b, aob=1)
# bit tests: decision 8 set, 9 clear
op('BBS', [A, B], lgc=1, lop=2, lnot=1, size=2, bk=8, bt=1); op('BBC', [A, B], lgc=1, lop=2, lnot=1, size=2, bk=9, bt=1)
# ... and change it: decision 10 was set, 11 was clear
for n, l, b in (('BBSS', 1, 10), ('BBCS', 1, 11), ('BBSC', 2, 10), ('BBCC', 2, 11)): op(n, [A, M], lgc=1, lop=l, size=2, bk=b, bt=1)
# MOVC5's and CMPC5's fifth operand is known
op('MOVC3', [A, AD, AD], lgc=1, size=2); op('MOVC5', [A, AD, A, A], lgc=1, size=2); op('CMPC5', [A, AD, A, A], lgc=1, size=2); op('CMPC3', [A, AD, AD], lgc=1, size=2)
for n in ('LOCC', 'SKPC'): op(n, [A, A, AD], lgc=1, size=2)
for s in 'BWL': op('CASE' + s, [A, A, A], lgc=1, size=2)
# done by fx_md, then like a move of its result (mda), which may have set all codes (mdc)
for i, n in enumerate(('MULL', 'DIVL')):
    op(n + '2', [A, M], **mov, size=2, arith=1, md=1 + i, mda=1, mdc=1); op(n + '3', [A, B, W], **mov, size=2, arith=1, md=1 + i, mda=1, mdc=1)
op('ASHL', [A, B, W], **mov, size=2, arith=1, md=3, mda=1, mdc=1); op('ROTL', [A, B, W], **mov, size=2, md=4, mda=1)
# bit fields: b takes the position, a the size, then b the base
for i, n in enumerate(('EXTV', 'EXTZV')): op(n, [B, A, B, W], **mov, size=2, md=5, mda=1, vf=1)
for i, n in enumerate(('CMPV', 'CMPZV')): op(n, [B, A, B, B], notb=1, cin=1, borrow=1, cmp=1, cc=1, size=2, md=5, mda=1, vf=1)
# processor registers: fx_core has the list. MTPR has fx_md check that no interrupt is let in
op('MFPR', [A, W], **mov, size=2); op('MTPR', [A, N], **mov, size=2, md=6)
# the answers for the first and the last byte, as BITL's operands
for n in ('PROBER', 'PROBEW'): op(n, [A, A, AD], **mov, lop=2, lnot=1, size=2)
op('PUSHR', [N], lgc=1, size=2); op('POPR', [N], lgc=1, size=2)
op('CALLS', [A, J], lgc=1, size=2); op('RET', [], lgc=1, size=2)
if __name__ == '__main__':
    o = ['// written by gen_ctl.py', 'typedef struct packed {']
    for f in F: o.append('\tlogic %s%s;' % ('' if W_[f.split(':')[0]] == 1 else '[%d:0] ' % (W_[f.split(':')[0]] - 1), f.split(':')[0]))
    o += ['} ctl_t;', 'function automatic ctl_t opctl(input [7:0] op);', '\tcase (op)']
    tot = sum(W_.values())
    for c in sorted(T):
        v = 0
        for f in F: n = f.split(':')[0]; v = v << W_[n] | T[c].get(n, 0)
        o.append("\t8'h%02x: opctl = %d'h%x;" % (c, tot, v))
    o += ["\tdefault: opctl = %d'h0;" % tot, '\tendcase', 'endfunction', '']
    open(os.path.join(here, 'fx_ctl.svh'), 'w').write('\n'.join(o))
