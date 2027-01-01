# icrloop.py DIR: icrloop.s at the three speeds; the passes must fit the model
import os, subprocess, sys
d = os.path.abspath(sys.argv[1])
for slow, name, lo, hi in (0, '96', 1600, 9999), (1, '90A', 1300, 1599), (2, '90', 0, 1299):
    o = subprocess.run([d + '/Vtb_join', '../icrloop.bin', '1000', '1000', '400000'], cwd=d + '/run',
                       env=dict(os.environ, SLOW=str(slow)), capture_output=True, text=True).stdout
    n = [int(l.split()[1], 16) for l in o.split('\n') if l.startswith('R2 ')]
    ok = n and lo <= n[-1] <= hi and 'FAIL' not in o and 'TIMEOUT' not in o
    print('PASS' if ok else 'FAIL', 'icrloop', name, n[-1] if n else 'no result', 'passes')
    if not ok: sys.exit(1)
