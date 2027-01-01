"""Clocks between completions by opcode, away from hand-overs: trace.sh ... | byop.py"""
import collections, sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', 'tools'))
from vax_optable import OPTABLE
nm = {}
for k, (c, s) in OPTABLE.items(): nm.setdefault(c, k)
last = None; c = collections.defaultdict(lambda: [0, 0]); ho = False
for l in sys.stdin:
    if l[0] == 'f':
        if 'sst0' not in l: ho = True
    elif ' op ' in l:
        f = l.split(); t = int(f[0]); o = int(f[4], 16)
        if last is not None and not ho: q = c[nm[o]]; q[0] += 1; q[1] += t - last
        last = t; ho = False
tot = sum(v[1] for v in c.values()); n = sum(v[0] for v in c.values())
print('%.2f clocks each' % (tot / n), ' '.join('%s:%dx%.1f' % (k, v[0], v[1] / v[0]) for k, v in sorted(c.items(), key=lambda t: -t[1][1])[:14]))
