#!/usr/bin/env python3
"""Write join_ops.vh: the opcodes the fast pipeline runs, from its own table."""
import os, sys
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(here, '..', 'fast'))
from gen_ctl import T
bits = sum(1 << op for op in T)
o = ['/* written by gen_ops.py: does the fast pipeline run this opcode? */',
     'localparam [255:0] JN_RUNS = 256\'h%064x;' % bits,
     'function jn_runs;', '\tinput [7:0] op;', '\tjn_runs = JN_RUNS[op];', 'endfunction', '']
open(os.path.join(here, 'join_ops.vh'), 'w').write('\n'.join(o))
