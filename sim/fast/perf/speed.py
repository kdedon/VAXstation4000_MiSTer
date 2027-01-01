#!/usr/bin/env python3
"""speed.py LOG: a bench run's clocks an instruction with the hand-overs
charged. The bench counts the clocks to empty and refill the pipeline; added
are 26 for the join and twice the other CPU's own clocks (measured, or 40)."""
import re, sys
JOIN = 26
OLD = {0xEE: 44, 0xEF: 44, 0xF0: 46, 0xEC: 42, 0xED: 42, 0xEA: 100, 0x7D: 22, 0x7C: 16, 0x7A: 27, 0x79: 40, 0xDA: 33, 0xDB: 15,
       0x2C: 123, 0x28: 150, 0x29: 150, 0x70: 22, 0x7E: 12, 0x7F: 12, 0xFB: 40, 0x04: 40}
t = open(sys.argv[1]).read()
n = int(re.search(r'(\d+) completed, (\d+) handed', t)[1]); h = {int(a, 16): int(b) for a, b in re.findall(r' ([0-9a-f]{2}):(\d+)', t[t.index('handed over:'):].split('\n')[0])}
h.pop(0, None)                                                  # HALT, the end
m = re.search(r'(\d+) clocks outside hand-overs;', t); c = int(m[1]) if m else float(re.search(r', ([\d.]+) clocks each', t)[1]) * n
k = sum(h.values()); a = sum(v * (JOIN + 2 * OLD.get(o, 40)) for o, v in h.items())
print('  %d instructions, %.2f %% handed over: %.2f clocks each, %.1f M/s at 100 MHz' % (n + k, 100 * k / (n + k), (c + a) / (n + k), 100 * (n + k) / (c + a)))
