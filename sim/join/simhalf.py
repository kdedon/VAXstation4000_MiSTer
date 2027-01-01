#!/usr/bin/env python3
"""simhalf.py WAY SEED...: programs of tb/gen_half.py on the bench (B) and on the reference
simulator (REFSIM), the data pages compared at the end. WAY: old, fast, rand, as run.sh.

Episodes in kernel mode or with a page that is not read and write for all are left out: the
two may differ there. A difference may still be no fault, for example the count
of a CALLS whose entry mask is reserved, which the pipeline has stored below SP."""
import os, re, subprocess, sys, tempfile
here = os.path.dirname(os.path.abspath(__file__))
exe = os.path.realpath(os.environ.get('B', here + '/obj/nvax/Vtb_join'))
A, N = 0x200000, 200 * 4096
g = lambda d, a: int.from_bytes(d[a:a + 4], 'little')
for s in sys.argv[2:]:
    with tempfile.TemporaryDirectory() as t:
        b, ini = t + '/p.bin', t + '/p.ini'
        subprocess.run([sys.executable, here + '/tb/gen_half.py', s, b, 'map'], check=True); d = open(b, 'rb').read()
        open(ini, 'w').write(f'set cpu 32m\nload -o {b} 0\ndep pc 10000\ndep psl 041F0000\ngo\nex {A:X}/{N:X}\nexit\n')
        o = subprocess.run([os.environ['REFSIM'], ini], capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=120).stdout
        ref = {int(a, 16): int(v, 16) for a, v in re.findall(r'^([0-9A-F]+):\s+([0-9A-F]{8})$', o, re.M)}
        o = subprocess.run([exe, b, '0', '10000', '3000000', f'{A:X}:{N // 4:X}'], capture_output=True, text=True, cwd=os.path.dirname(exe) + '/run', env=dict(os.environ, JOIN=sys.argv[1])).stdout
    m = {int(a, 16): int(v, 16) for a, v in re.findall(r'^M ([0-9A-F]+) ([0-9A-F]{8})$', o, re.M)}
    print('seed', s, (o.splitlines() or ['no output'])[0], '' if len(ref) == len(m) == N // 4 else 'MEMORY NOT READ'); bad = {}
    for a in m:
        if ref.get(a) != m[a]: bad.setdefault((a - A) >> 12, []).append(a)
    for e, l in sorted(bad.items()):
        if g(d, 0x40000 + 64 * e + 60) < 0x10000 or any(g(d, 0x132000 + 4 * (8 * e + i)) >> 27 & 15 != 4 for i in range(6)): continue
        pc = g(d, 0x50000 + 4 * e); print('  episode %d at %x: %s' % (e, pc, d[pc + 0x100000:][:40].hex()))
        for a in l[:4]: print('    %x is %08x, simulator %08x' % (a, m[a], ref[a]))
