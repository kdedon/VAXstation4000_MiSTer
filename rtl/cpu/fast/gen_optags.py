#!/usr/bin/env python3
"""Write fast/fe_optags.svh: what the front end must know of each opcode byte
to walk its operands: how many specifiers, the branch displacement after them,
each specifier's data size, and whether the fast pipeline runs it at all."""
import os, sys
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(here, '..', '..', '..', 'tools'))
from vax_optable import OPTABLE
SZ = dict(b=0, w=1, l=2, f=2, q=3, d=3, g=3)
FAST = set()
for s in 'BWL':
    FAST |= {o + s for o in ('MOV', 'CLR', 'TST', 'CMP', 'BIT', 'INC', 'DEC', 'MNEG', 'MCOM')}
    FAST |= {o + s + n for o in ('ADD', 'SUB', 'BIS', 'BIC', 'XOR') for n in '23'}
    FAST |= {o + s for o in ('MOVA', 'PUSHA')}
FAST |= set('''MOVC3 MOVC5 CMPC3 CMPC5 LOCC SKPC CASEB CASEW CASEL MOVZBW MOVZBL MOVZWL CVTBW CVTBL CVTWB CVTWL CVTLB CVTLW PROBER PROBEW PUSHL PUSHR POPR ADWC SBWC ASHL ROTL MULL2 MULL3
 DIVL2 DIVL3 MOVQ CLRQ MOVPSL MOVAQ PUSHAQ NOP BRB BRW BNEQ BEQL BGTR BLEQ BGEQ BLSS BGTRU BLEQU BVC BVS BGEQU BLSSU
 BSBB BSBW RSB JSB JMP SOBGEQ SOBGTR AOBLSS AOBLEQ BLBS BLBC BBS BBC BBSS BBCS BBSC BBCC EXTV EXTZV INSV CMPV CMPZV
 CALLS RET MFPR MTPR ADDF2 ADDF3 SUBF2 SUBF3 MULF2 MULF3 DIVF2 DIVF3 MOVF MNEGF CMPF TSTF ADDD2 ADDD3 SUBD2 SUBD3
 MULD2 MULD3 DIVD2 DIVD3 MOVD CMPD TSTD MNEGD CVTLF CVTLD CVTFD CVTDF CVTFL CVTDL'''.split())
assert FAST <= set(OPTABLE), FAST - set(OPTABLE)
def info(op):
    """-> fast, nspec, bdisp (0 none, 1 byte, 2 word), sizes"""
    for n, (c, sp) in OPTABLE.items():
        if c == op and n in FAST:
            b = [s for s in sp if s[0] == 'b']
            r = [s for s in sp if s[0] != 'b']
            return 1, len(r), {'': 0, 'b': 1, 'w': 2}[b[0][1] if b else ''], [SZ[s[1]] for s in r]
    return 0, 0, 0, []
if __name__ == '__main__':
    o = ['// written by gen_optags.py: { fast, specifiers<2:0>, displacement<1:0> }',
         'function [5:0] optag(input [7:0] op);', '\tcase (op)']
    z = ['// data size of each specifier, first in <1:0>: 0 byte, 1 word, 2 long, 3 quad',
         'function [7:0] opsize(input [7:0] op);', '\tcase (op)']
    for op in range(256):
        f, n, b, s = info(op)
        if f:
            o.append("\t8'h%02x: optag = 6'b1_%s_%s;" % (op, format(n, '03b'), format(b, '02b')))
            v = sum(x << (2 * i) for i, x in enumerate(s))
            z.append("\t8'h%02x: opsize = 8'h%02x;" % (op, v))
    o += ["\tdefault: optag = 6'b0;", '\tendcase', 'endfunction', '']
    z += ["\tdefault: opsize = 8'h00;", '\tendcase', 'endfunction', '']
    open(os.path.join(here, 'fe_optags.svh'), 'w').write('\n'.join(o + z))
