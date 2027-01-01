#!/usr/bin/env python3
"""split_ucstep.py uc-step.hex outdir: the step ROM in three parts.
Steps 0-2047, 2048-3071 and 3072-3199 as hex files; and uc-args.hex of the
same directory as uc-args.mif, 24 bits wide."""
import os, sys
src, out = sys.argv[1], sys.argv[2]
w = [l.split('//')[0].strip() for l in open(src)]
w = [l for l in w if l]
if len(w) != 4096 or any(l.startswith('@') for l in w): sys.exit('expected 4096 plain words')
if any(int(l, 16) for l in w[3200:]): sys.exit('steps past 3199 are in use: enlarge the table')
open(out + '/uc-step-lo.hex', 'w').write('\n'.join(w[:2048]) + '\n')
open(out + '/uc-step-mid.hex', 'w').write('\n'.join(w[2048:3072]) + '\n')
open(out + '/uc-step-hi.hex', 'w').write('\n'.join(w[3072:3200]) + '\n')
a = [int(l.split('//')[0], 16) for l in open(os.path.join(os.path.dirname(src), 'uc-args.hex')) if l.split('//')[0].strip()]
if len(a) != 512 or any(v >> 24 for v in a): sys.exit('expected 512 argument words of 24 bits')
with open(out + '/uc-args.mif', 'w') as f:
    f.write('WIDTH=24;\nDEPTH=512;\nADDRESS_RADIX=HEX;\nDATA_RADIX=HEX;\nCONTENT BEGIN\n')
    f.writelines('%03X : %06X;\n' % x for x in enumerate(a))
    f.write('END;\n')
