"""Where the clocks of a trace go: trace.sh -p prog.bin base | where.py
Each clock that takes no operand at T4 is charged to the reason seen at the
stage that caused it, five clocks earlier for D1."""
import sys, collections, re
rows = []; ins = 0
for l in sys.stdin:
    if l[0] == 'f' and '| t1' in l:
        g = dict(re.findall(r'(\bsst|ilk|dead|\bw|psh|mis|redir|\bim|hz|tbm|miss|ph|role)(\d+)', l)); f = l.split()
        a = l.split('|'); w = a[0].split(); g['wv'] = w[2][1]
        q = a[1].split(); g['t1v'], g['t1ix'] = q[1][0], q[1][1]; g['ilk'] = q[2][3]; g['d2'] = q[4]
        g['t4'] = q[q.index('t4') + 1]; g['ptr'] = 0; rows.append(g)
    elif ' op ' in l: ins += 1
c = collections.Counter()
for i, g in enumerate(rows):
    if i < 8: continue
    if g['sst'] != '0': c['hand-over'] += 1; continue
    if g['t4'] == '1': c['round again' if g['ph'] != '0' else 'at T4'] += 1; continue
    d = rows[i - 5]                             # what D1 was doing then
    if d['sst'] != '0' or any(rows[j]['sst'] == '7' for j in range(max(0, i - 14), i)): c['restart after hand-over'] += 1
    elif d['t1v'] == '1' and d['ilk'] == '1': c['waits for a base or index register'] += 1
    elif d['t1ix'] == '1': c['index prefix'] += 1
    elif any(rows[j]['mis'] == '1' for j in range(max(0, i - 14), i)): c['mispredicted branch'] += 1
    elif d['dead'] == '1' or rows[i - 6]['dead'] == '1' or any(rows[j]['redir'] == '1' for j in range(max(0, i - 13), i - 5)): c['taken branch refill'] += 1
    else: c['walker empty or immediate'] += 1
t = sum(c.values())
for k, v in c.most_common(): print('%-36s %7d %5.2f a completed instruction' % (k, v, v / max(ins, 1)))
