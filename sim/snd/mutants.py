#!/usr/bin/env python3
"""mutants.py OBJ [FROM TO]: plants one bug after the other in a copy of the
sound chip and checks that the bench finds each."""
import os, shutil, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__))
rtl = os.path.join(here, '../../rtl/ka49/snd')
K, M, F, G = 'ka49_snd.sv', 'snd_map.sv', 'snd_fir.sv', 'snd-prog.hex'
BUGS = [
 ('frame of 5 samples', K, "first = ph == 3'd5", "first = ph == 3'd4"),
 ('rate a little off', K, 'nco + 17\'d48', 'nco + 17\'d49'),
 ('IR not cleared by a read', K, "if (g1 && !we && be && a == 3'd0) ir4 <= 1'b0;", ''),
 ('interrupt in idle', K, "fin && ie && pms[0] != pms[1]", "fin && ie"),
 ('INIT bit 2 ignored', K, 'ir4 && !nint', 'ir4'),
 ('MCR4 bit 3 ignored', K, "fin && ie &&", "fin &&"),
 ('INIT2 with one write', K, "(p != INIT2 || arm)", "1'b1"),
 ('pointer runs over the end', K, "if (n != 6'd1) p <= p + 7'd1;", "p <= p + 7'd1;"),
 ('read-only registers written', K, "&& !ro && (p", "&& (p"),
 ('MFSB after a reset', K, "7'd90:   wd = 8'h40;", "7'd90:   wd = 8'h00;"),
 ('a reset clears the coefficients', K, "wk < 7'd40 || wk == 7'd42 || wk == 7'd43", "1'b0"),
 ('half a coefficient used', K, ".wt(mid && ph < 3'd3)", ".wt(1'b0)"),
 ('waits without end', K, ".wt(mid && ph < 3'd3)", ".wt(mid)"),
 ('the CPU does not hold the program', K, "wire              hold = go || pend || g1 || g2 || walk;", "wire              hold = 1'b0;"),
 ('bits not reversed to the ear', M, "f[2:0] == REVA[2:0] ? rv(sa, mcr4)", "f[2:0] == REVA[2:0] ? 1'b0"),
 ('Bb, Bc swapped', K, "{4'hF, !we, 1'b1, a[3]}", "{4'hF, !we, 1'b1, !a[3]}"),
 ('MCR one way only', M, "sb <= src(m[3:0]); else if (m[3:0] == 4'd4) sb <= src(m[7:4]);", "sb <= src(m[3:0]);"),
 ('bits reversed on one side', M, "rv(sc, mcr4) ^ mcr4[5]", "rv(sc, mcr4)"),
 ('A-law first segment', M, "alaw && sh == 3'd7 ? t[7:4] : t[6:3]", "t[6:3]"),
 ('mu-law bias', M, "ABS:     l = alaw ? 20'sd0 : 20'sd132;", "ABS:     l = 20'sd0;"),
 ('no limit', M, "SAT:  if (a[19:15] != {5{a[19]}})", "SAT:  if (1'b0)"),
 ('two generators sound', M, "m[4:2] <= 3'd0;", ";"),
 ('generator wraps early', M, "a[9] && a[8:0] != 9'd0", "a[9]"),
 ('sine half as long', M, "si = f[0] ? a[8:1]", "si = f[0] ? a[7:0]"),
 ('shift one short', M, "if (sh != 3'd0) begin t", "if (sh > 3'd1) begin t"),
 ('filter memory stands', M, "NEXT: head <= head - 3'd1;", "NEXT: ;"),
 ('output filter: phase', F, "ph <= first ? 3'd0", "ph <= first ? 3'd1"),
 ('output filter: a tap missing', F, "if (i >= 7'd90)", "if (i >= 7'd84)"),
 ('output filter: no limit', F, "r[18:15] == {4{r[18]}}", "1'b1"),
 ('second ringer a tick long', K, "sr == 8'h7F ||", "sr == 8'hFE ||"),
 ('second ringer: level', K, "samp[0] ? 15'd32124 : 15'd22715", "15'd32124"),
 ('sum wraps', K, "mix[16] == mix[15] ? mix[15:0]", "1'b1 ? mix[15:0]"),
]
obj = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else 'obj')
lo, hi = (int(x) for x in sys.argv[2:4]) if len(sys.argv) > 3 else (0, len(BUGS))
bad = []
for k in range(lo, min(hi, len(BUGS))):
	name, f, a, b = BUGS[k]
	d = os.path.join(obj, 'mut%d' % k); shutil.rmtree(d, ignore_errors=True); shutil.copytree(rtl, d)
	p = os.path.join(d, f); s = open(p).read()
	if s.count(a) != 1: bad.append(name); print('%-40s NOT PLANTED (%d)' % (name, s.count(a))); continue
	open(p, 'w').write(s.replace(a, b))
	o = os.path.join(d, 'o'); exe = os.path.join(o, 'Vka49_snd')
	r = subprocess.run(['make', '-s', '-C', here, 'R=' + d, 'O=' + o, exe], capture_output=True, text=True)
	if r.returncode: bad.append(name); print('%-40s DOES NOT BUILD' % name); continue
	why = None
	for args in ['+seed=1', '+n=3000'], ['+seed=2', '+n=3000'], []:
		r = subprocess.run([exe, '+coef=' + os.path.join(d, 'snd-fir.hex')] + args, capture_output=True, text=True)
		if r.returncode: why = [x for x in r.stdout.split('\n') if x.startswith('FAIL')][:1]; break
	print('%-40s %s' % (name, why[0] if why else 'NOT CAUGHT'), flush=True)
	if not why: bad.append(name)
	shutil.rmtree(d, ignore_errors=True)
if bad: print('wrong:', ', '.join(bad)); sys.exit(1)
print('all caught')
